using System;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Windows.Forms;
using GhostLink;

namespace GhostLink.Lushfoil
{
    public sealed class MainForm : Form
    {
        private readonly IpcBridge _ipc = new IpcBridge();
        private readonly HotbarOverlayForm _hotbar = new HotbarOverlayForm();
        private readonly ClientConfig _config;
        private readonly string _configPath;
        private readonly string _profilePath;
        private readonly string _savedSkinPath;
        private NetworkSession _session;

        private McAppearance _appearance = McAppearance.DefaultFor(McModelType.Steve);
        private byte[] _appearanceTlv;
        private string _customSkinPath = "";
        private string _customSkinLabel = "";
        private bool _suppressModelEvent;
        private string _lastMapName = "";
        private ushort _sceneHash;
        private ushort _sceneVisit;
        private int _teleportSeq;
        private Vec3 _teleportPos;
        private float _teleportYaw;

        private TextBox _txtNick, _txtRoomName, _txtIp;
        private Label _lblIp, _lblStatus, _lblGameState, _lblSkinStatus;
        private ComboBox _cmbModel;
        private PictureBox _picPreview;
        private ListBox _lstRooms, _lstPeers;
        private Button _btnCreateOrLeave, _btnJoin, _btnTeleport, _btnLaunchGame;
        private CheckBox _chkIgnoreScene, _chkHotbarAndSelf;
        private Timer _pollTimer;

        public MainForm()
        {
            Text = "GhostLink v1.1 · Lushfoil 摄影模拟 局域网联机 (MC 皮肤 & 物品栏相机)";
            Size = new Size(760, 620);
            FormBorderStyle = FormBorderStyle.FixedSingle;
            MaximizeBox = false;
            StartPosition = FormStartPosition.CenterScreen;
            BackColor = Color.FromArgb(24, 27, 34);
            ForeColor = Color.FromArgb(232, 236, 244);
            Font = new Font("Microsoft YaHei UI", 9.5f);

            _configPath = Path.Combine(_ipc.IpcDir, "ghostlink_lushfoil.json");
            _profilePath = Path.Combine(_ipc.IpcDir, "mc_profile.txt");
            _savedSkinPath = Path.Combine(_ipc.SkinsDir, "saved_skin.png");
            _config = LoadConfig();
            _appearanceTlv = _appearance.ToTlv();

            BuildUi();
            LoadSavedProfile();
            StartNetwork();

            _pollTimer = new Timer { Interval = 33 };
            _pollTimer.Tick += OnPollTick;
            _pollTimer.Start();
        }

        private void BuildUi()
        {
            // 顶部栏：启动游戏 + 昵称 + 本机 IP
            _btnLaunchGame = MakeBtn("▶ 启动 Lushfoil 游戏", 16, 14, 175, 32, Color.FromArgb(46, 138, 87));
            _btnLaunchGame.Click += (_, __) => LaunchGame();

            Controls.Add(MakeLbl("昵称：", 205, 20, 48, 22));
            _txtNick = MakeTxt(_config.net.playerName == "@auto" ? Environment.MachineName : _config.net.playerName, 252, 16, 135, 26);
            var btnSaveNick = MakeBtn("保存", 392, 16, 56, 26, Color.FromArgb(58, 66, 82));
            btnSaveNick.Click += (_, __) =>
            {
                if (_session != null)
                {
                    _session.SetPlayerName(_txtNick.Text);
                    _txtNick.Text = _session.LocalName;
                    SaveConfig();
                }
            };

            _lblIp = MakeLbl("本机 IP：正在获取...", 460, 19, 275, 22);
            _lblIp.ForeColor = Color.FromArgb(120, 210, 255);

            _lblGameState = MakeLbl("游戏桥接：等待启动 LushfoilSim-Win64-Shipping.exe …", 16, 54, 710, 22);
            _lblGameState.ForeColor = Color.FromArgb(255, 210, 110);

            _lblStatus = MakeLbl("联机状态：请选择创建或加入房间", 16, 78, 710, 22);

            // 左侧：房间与队友管理
            var grpRoom = new GroupBox
            {
                Text = "局域网联机大厅（纯 UDP · 支持 Radmin LAN / ZeroTier）",
                Location = new Point(16, 108),
                Size = new Size(465, 430),
                ForeColor = Color.FromArgb(180, 210, 255)
            };
            Controls.Add(grpRoom);

            grpRoom.Controls.Add(MakeLbl("房间名：", 12, 28, 62, 22));
            _txtRoomName = MakeTxt("摄影联机房间", 74, 24, 215, 26);
            grpRoom.Controls.Add(_txtRoomName);

            _btnCreateOrLeave = MakeBtn("创建房间", 298, 23, 152, 28, Color.FromArgb(46, 110, 196));
            _btnCreateOrLeave.Click += OnCreateOrLeave;
            grpRoom.Controls.Add(_btnCreateOrLeave);

            grpRoom.Controls.Add(MakeLbl("局域网房间列表（自动广播）：", 12, 62, 230, 22));
            var btnRefresh = MakeBtn("刷新列表", 358, 58, 92, 25, Color.FromArgb(58, 66, 82));
            btnRefresh.Click += (_, __) => _session?.SearchRooms();
            grpRoom.Controls.Add(btnRefresh);

            _lstRooms = new ListBox
            {
                Location = new Point(12, 88),
                Size = new Size(340, 86),
                BackColor = Color.FromArgb(34, 38, 48),
                ForeColor = Color.White,
                BorderStyle = BorderStyle.FixedSingle
            };
            grpRoom.Controls.Add(_lstRooms);

            _btnJoin = MakeBtn("加入选中房间", 358, 88, 92, 86, Color.FromArgb(46, 138, 87));
            _btnJoin.Click += OnJoinSelectedRoom;
            grpRoom.Controls.Add(_btnJoin);

            grpRoom.Controls.Add(MakeLbl("异地组网直连（输入房主 Radmin IP）：", 12, 184, 280, 22));
            _txtIp = MakeTxt("", 12, 208, 240, 26);
            grpRoom.Controls.Add(_txtIp);

            var btnPaste = MakeBtn("粘贴", 258, 207, 64, 27, Color.FromArgb(58, 66, 82));
            btnPaste.Click += (_, __) =>
            {
                try { if (Clipboard.ContainsText()) _txtIp.Text = Clipboard.GetText().Trim(); } catch { }
            };
            grpRoom.Controls.Add(btnPaste);

            var btnSearchIp = MakeBtn("搜索此 IP", 328, 207, 122, 27, Color.FromArgb(72, 92, 168));
            btnSearchIp.Click += (_, __) => _session?.SearchRooms(_txtIp.Text);
            grpRoom.Controls.Add(btnSearchIp);

            grpRoom.Controls.Add(MakeLbl("房间内已连接队友：", 12, 246, 180, 22));
            _chkIgnoreScene = new CheckBox
            {
                Text = "跨地图强制显示",
                Location = new Point(220, 244),
                Size = new Size(140, 24),
                Checked = _config.ignoreSceneFilter,
                ForeColor = Color.FromArgb(220, 226, 236)
            };
            _chkIgnoreScene.CheckedChanged += (_, __) =>
            {
                _config.ignoreSceneFilter = _chkIgnoreScene.Checked;
                SaveConfig();
            };
            grpRoom.Controls.Add(_chkIgnoreScene);

            _lstPeers = new ListBox
            {
                Location = new Point(12, 274),
                Size = new Size(340, 140),
                BackColor = Color.FromArgb(34, 38, 48),
                ForeColor = Color.White,
                BorderStyle = BorderStyle.FixedSingle
            };
            grpRoom.Controls.Add(_lstPeers);

            _btnTeleport = MakeBtn("传送到\n选中队友", 358, 274, 92, 66, Color.FromArgb(182, 114, 36));
            _btnTeleport.Click += OnTeleportToPeer;
            grpRoom.Controls.Add(_btnTeleport);

            var btnOpenPhotos = MakeBtn("打开相机\n相册目录", 358, 348, 92, 66, Color.FromArgb(58, 76, 108));
            btnOpenPhotos.Click += (_, __) =>
            {
                try { Process.Start(new ProcessStartInfo(_hotbar.PhotosDir) { UseShellExecute = true }); } catch { }
            };
            grpRoom.Controls.Add(btnOpenPhotos);

            _chkHotbarAndSelf = new CheckBox
            {
                Text = "启用 MC 底部物品栏(1格相机左键拍照) + 蹲跑 + 低头可见自身模型",
                Location = new Point(16, 548),
                Size = new Size(560, 26),
                Checked = true,
                ForeColor = Color.FromArgb(160, 235, 195)
            };
            _chkHotbarAndSelf.CheckedChanged += (_, __) =>
            {
                _hotbar.EnabledOverlay = _chkHotbarAndSelf.Checked;
            };
            Controls.Add(_chkHotbarAndSelf);

            // 右侧：我的世界人物模型与皮肤导入
            var grpSkin = new GroupBox
            {
                Text = "我的世界人物模型 & 皮肤",
                Location = new Point(495, 108),
                Size = new Size(235, 430),
                ForeColor = Color.FromArgb(140, 235, 175)
            };
            Controls.Add(grpSkin);

            grpSkin.Controls.Add(MakeLbl("选择人物模型：", 14, 28, 120, 22));
            _cmbModel = new ComboBox
            {
                Location = new Point(14, 52),
                Size = new Size(206, 28),
                DropDownStyle = ComboBoxStyle.DropDownList,
                BackColor = Color.FromArgb(34, 38, 48),
                ForeColor = Color.White
            };
            _cmbModel.Items.AddRange(new object[]
            {
                McAppearance.ModelDisplayName(McModelType.Steve),
                McAppearance.ModelDisplayName(McModelType.Alex),
                McAppearance.ModelDisplayName(McModelType.PhotographerSteve),
                McAppearance.ModelDisplayName(McModelType.ExplorerAlex)
            });
            _cmbModel.SelectedIndex = 0;
            _cmbModel.SelectedIndexChanged += (_, __) => OnModelChanged();
            grpSkin.Controls.Add(_cmbModel);

            _picPreview = new PictureBox
            {
                Location = new Point(52, 88),
                Size = new Size(128, 224),
                SizeMode = PictureBoxSizeMode.Zoom,
                BackColor = Color.FromArgb(30, 34, 42),
                BorderStyle = BorderStyle.FixedSingle
            };
            grpSkin.Controls.Add(_picPreview);

            var btnImportSkin = MakeBtn("📂 导入皮肤 (.png)", 14, 322, 206, 32, Color.FromArgb(46, 138, 87));
            btnImportSkin.Click += OnImportSkin;
            grpSkin.Controls.Add(btnImportSkin);

            var btnResetSkin = MakeBtn("恢复默认皮肤", 14, 360, 206, 28, Color.FromArgb(64, 70, 84));
            btnResetSkin.Click += (_, __) =>
            {
                _customSkinPath = "";
                _customSkinLabel = "";
                try { if (File.Exists(_savedSkinPath)) File.Delete(_savedSkinPath); } catch { }
                _appearance = McAppearance.DefaultFor((McModelType)_cmbModel.SelectedIndex);
                _appearanceTlv = _appearance.ToTlv();
                _lblSkinStatus.Text = "皮肤：使用默认配色";
                SaveProfile();
                RefreshPreview();
            };
            grpSkin.Controls.Add(btnResetSkin);

            _lblSkinStatus = MakeLbl("皮肤：默认（支持 64x64/64x32 PNG）", 14, 394, 210, 30);
            _lblSkinStatus.ForeColor = Color.FromArgb(180, 190, 205);
            grpSkin.Controls.Add(_lblSkinStatus);
        }

        private void StartNetwork()
        {
            _config.net.enableDiscovery = true;
            _session = new NetworkSession(_config.net, NullLog.Instance);
            _session.RoomMode = true;
            try
            {
                _session.Start();
                _txtNick.Text = _session.LocalName;
                _lblIp.Text = "本机 IP：" + _session.GetLocalAddressSummary() + " :" + _config.net.port;
            }
            catch (Exception e)
            {
                _lblStatus.Text = "UDP 端口 " + _config.net.port + " 启动失败：" + e.Message;
                _session = null;
            }
        }

        private void OnPollTick(object sender, EventArgs e)
        {
            _hotbar.PollInputAndPosition();

            if (_session == null) return;
            _session.Poll();

            LocalGameState local = _ipc.ReadLocalState();
            bool hasScene = false;
            SceneTag scene = default(SceneTag);

            if (local.Connected)
            {
                string mapKey = string.IsNullOrEmpty(local.MapName) ? "unknown" : local.MapName.ToLowerInvariant();
                if (!string.Equals(mapKey, _lastMapName, StringComparison.Ordinal))
                {
                    _lastMapName = mapKey;
                    _sceneHash = StableHash.Fnv1a16(mapKey);
                    _sceneVisit++;
                }
                scene = new SceneTag(_sceneHash, _sceneVisit);
                hasScene = true;

                PlayerFlags flags = PlayerFlags.Grounded;
                if (_hotbar.IsCrouching) flags |= PlayerFlags.Resting;
                if (_hotbar.IsSprinting) flags |= PlayerFlags.Sprinting;
                if (_hotbar.IsHoldingCamera) flags |= PlayerFlags.Gripping;

                Quat rot = IpcBridge.PackPitchYaw(local.Pitch, local.Yaw);
                _session.SetLocalPose(local.Position, rot, local.Velocity, flags, scene, _appearanceTlv);
                _lblGameState.Text = string.Format("游戏已连接 | 地图: {0} | 坐标: ({1:0}, {2:0}, {3:0}) | {4}",
                    local.MapName, local.Position.X / 100f, local.Position.Y / 100f, local.Position.Z / 100f,
                    _hotbar.IsCrouching ? "蹲下" : (_hotbar.IsSprinting ? "疾跑" : "行走"));
                _lblGameState.ForeColor = Color.FromArgb(120, 235, 155);

                if (_teleportSeq > 0 && local.TeleportAck >= _teleportSeq)
                {
                    _teleportSeq = 0;
                }
            }
            else
            {
                _session.ClearLocalPose();
                _lblGameState.Text = "等待游戏连接… 请点击左上角“启动 Lushfoil 游戏”并进入任意地图";
                _lblGameState.ForeColor = Color.FromArgb(255, 210, 110);
            }

            bool showSelf = _chkHotbarAndSelf != null && _chkHotbarAndSelf.Checked;
            _ipc.WriteRemoteState(
                _session, scene, hasScene, _config.ignoreSceneFilter,
                _teleportSeq, _teleportPos, _teleportYaw,
                _appearance, _hotbar.SelectedSlot, _hotbar.IsCrouching, _hotbar.IsSprinting, _hotbar.PhotoFlashActive, showSelf);

            // 更新 UI 状态
            _lblStatus.Text = "联机状态：" + _session.RoomStatus +
                              (_session.RoomId != Guid.Empty ? (" | 房间：" + _session.RoomName + " (" + (_session.Peers.Count + 1) + "人)") : "");
            _btnCreateOrLeave.Text = _session.RoomId == Guid.Empty
                ? "创建房间"
                : (_session.IsRoomHost ? "关闭房间" : "退出房间");

            SyncRoomList();
            SyncPeerList(scene, hasScene);
        }

        private void SyncRoomList()
        {
            var rooms = _session.Rooms;
            int sel = _lstRooms.SelectedIndex;
            if (_lstRooms.Items.Count != rooms.Count)
            {
                _lstRooms.Items.Clear();
                for (int i = 0; i < rooms.Count; i++)
                {
                    LanRoom r = rooms[i];
                    _lstRooms.Items.Add(r.Name + " (" + r.Players + "/" + r.Capacity + ") - " + r.Host.Address);
                }
                if (sel >= 0 && sel < _lstRooms.Items.Count) _lstRooms.SelectedIndex = sel;
            }
        }

        private void SyncPeerList(SceneTag localScene, bool hasLocalScene)
        {
            var peers = _session.Peers;
            int sel = _lstPeers.SelectedIndex;
            double now = _session.NowMs;
            _lstPeers.BeginUpdate();
            _lstPeers.Items.Clear();
            for (int i = 0; i < peers.Count; i++)
            {
                RemotePeer p = peers[i];
                PeerPose pose = p.SamplePose(now, _session.Config);
                string info;
                if (!pose.HasData || pose.Stale)
                {
                    info = "等待进图";
                }
                else
                {
                    bool same = _config.ignoreSceneFilter || (hasLocalScene && (!pose.HasScene || pose.Scene.SameScene(localScene)));
                    McAppearance app;
                    string modelName = (pose.Ext != null && McAppearance.TryFromExt(pose.Ext, out app))
                        ? McAppearance.ModelDisplayName(app.Model)
                        : "Steve";
                    info = (same ? "同地图" : "其他地图") + " · " + modelName;
                }
                _lstPeers.Items.Add(p.Name + " | " + p.RttMs.ToString("0") + "ms | " + info);
            }
            if (sel >= 0 && sel < _lstPeers.Items.Count) _lstPeers.SelectedIndex = sel;
            _lstPeers.EndUpdate();
        }

        private void OnCreateOrLeave(object sender, EventArgs e)
        {
            if (_session == null) return;
            if (_session.RoomId == Guid.Empty)
            {
                _session.CreateRoom(_txtRoomName.Text);
            }
            else
            {
                _session.LeaveRoom();
            }
        }

        private void OnJoinSelectedRoom(object sender, EventArgs e)
        {
            if (_session == null) return;
            int idx = _lstRooms.SelectedIndex;
            if (idx >= 0 && idx < _session.Rooms.Count)
            {
                _session.JoinRoom(_session.Rooms[idx]);
            }
        }

        private void OnTeleportToPeer(object sender, EventArgs e)
        {
            if (_session == null || _session.Peers.Count == 0) return;
            int idx = _lstPeers.SelectedIndex;
            if (idx < 0 || idx >= _session.Peers.Count) idx = 0;
            RemotePeer peer = _session.Peers[idx];
            PeerPose pose = peer.SamplePose(_session.NowMs, _session.Config);
            if (!pose.HasData || pose.Stale) return;

            IpcBridge.ExtractPitchYaw(pose.Rot, out _, out float yaw);
            _teleportPos = new Vec3(pose.Pos.X, pose.Pos.Y, pose.Pos.Z + 80f);
            _teleportYaw = yaw;
            _teleportSeq = Math.Max(_teleportSeq + 1, 1);
            _lblStatus.Text = "已发送传送指令 -> " + peer.Name;
        }

        private void OnModelChanged()
        {
            if (_suppressModelEvent) return;
            McModelType model = (McModelType)Math.Max(0, _cmbModel.SelectedIndex);
            if (!string.IsNullOrEmpty(_customSkinPath) && File.Exists(_customSkinPath))
            {
                if (MinecraftSkinService.TryLoadSkinPng(_customSkinPath, model, _ipc.SkinsDir, out McAppearance app, out Bitmap prev, out _))
                {
                    _appearance = app;
                    _appearanceTlv = _appearance.ToTlv();
                    SaveProfile();
                    SetPreviewBitmap(prev);
                    return;
                }
            }
            _appearance = McAppearance.DefaultFor(model);
            _appearanceTlv = _appearance.ToTlv();
            SaveProfile();
            RefreshPreview();
        }

        private void OnImportSkin(object sender, EventArgs e)
        {
            using (var ofd = new OpenFileDialog())
            {
                ofd.Title = "选择我的世界皮肤 PNG 文件（支持 64x64 / 64x32）";
                ofd.Filter = "Minecraft Skin PNG (*.png)|*.png|所有文件 (*.*)|*.*";
                if (ofd.ShowDialog() != DialogResult.OK) return;

                McModelType model = (McModelType)Math.Max(0, _cmbModel.SelectedIndex);
                if (MinecraftSkinService.TryLoadSkinPng(ofd.FileName, model, _ipc.SkinsDir, out McAppearance app, out Bitmap preview, out string err))
                {
                    // 持久化复制到 ProgramData\GhostLinkLushfoil\skins\saved_skin.png，下次启动自动恢复
                    try
                    {
                        Directory.CreateDirectory(_ipc.SkinsDir);
                        File.Copy(ofd.FileName, _savedSkinPath, true);
                        _customSkinPath = _savedSkinPath;
                    }
                    catch
                    {
                        _customSkinPath = ofd.FileName;
                    }
                    _customSkinLabel = Path.GetFileName(ofd.FileName);
                    _appearance = app;
                    _appearanceTlv = _appearance.ToTlv();
                    _lblSkinStatus.Text = "已保存皮肤：" + _customSkinLabel;
                    SaveProfile();
                    SetPreviewBitmap(preview);
                }
                else
                {
                    MessageBox.Show(err, "皮肤导入失败", MessageBoxButtons.OK, MessageBoxIcon.Warning);
                }
            }
        }

        private void LoadSavedProfile()
        {
            int savedModel = 0;
            bool hasSkin = false;
            string skinLabel = "";
            try
            {
                if (File.Exists(_profilePath))
                {
                    string[] parts = File.ReadAllText(_profilePath).Trim().Split('|');
                    if (parts.Length >= 1) int.TryParse(parts[0], out savedModel);
                    if (parts.Length >= 2) hasSkin = parts[1] == "1";
                    if (parts.Length >= 3) skinLabel = parts[2];
                }
            }
            catch { }

            if (savedModel < 0 || savedModel > 3) savedModel = 0;
            _suppressModelEvent = true;
            _cmbModel.SelectedIndex = savedModel;
            _suppressModelEvent = false;

            McModelType model = (McModelType)savedModel;
            if (hasSkin && File.Exists(_savedSkinPath) &&
                MinecraftSkinService.TryLoadSkinPng(_savedSkinPath, model, _ipc.SkinsDir, out McAppearance app, out Bitmap prev, out _))
            {
                _customSkinPath = _savedSkinPath;
                _customSkinLabel = string.IsNullOrEmpty(skinLabel) ? "saved_skin.png" : skinLabel;
                _appearance = app;
                _appearanceTlv = _appearance.ToTlv();
                _lblSkinStatus.Text = "已自动加载：" + _customSkinLabel;
                SetPreviewBitmap(prev);
            }
            else
            {
                _appearance = McAppearance.DefaultFor(model);
                _appearanceTlv = _appearance.ToTlv();
                RefreshPreview();
            }
        }

        private void SaveProfile()
        {
            try
            {
                int modelIdx = Math.Max(0, _cmbModel.SelectedIndex);
                string hasSkin = (!string.IsNullOrEmpty(_customSkinPath) && File.Exists(_customSkinPath)) ? "1" : "0";
                File.WriteAllText(_profilePath, modelIdx + "|" + hasSkin + "|" + (_customSkinLabel ?? ""));
            }
            catch { }
        }

        private void RefreshPreview()
        {
            SetPreviewBitmap(MinecraftSkinService.RenderDefaultPreview(_appearance));
        }

        private void SetPreviewBitmap(Bitmap bmp)
        {
            Image old = _picPreview.Image;
            _picPreview.Image = bmp;
            old?.Dispose();
        }

        private void LaunchGame()
        {
            string baseDir = AppDomain.CurrentDomain.BaseDirectory;
            string[] candidates = new string[]
            {
                Path.Combine(baseDir, "LushfoilSim-Win64-Shipping.exe"),
                Path.Combine(baseDir, "LushfoilSim", "Binaries", "Win64", "LushfoilSim-Win64-Shipping.exe"),
                @"E:\symjmnq\Lushfoil Photography Sim\LushfoilSim\Binaries\Win64\LushfoilSim-Win64-Shipping.exe"
            };
            foreach (string exe in candidates)
            {
                if (File.Exists(exe))
                {
                    Process.Start(new ProcessStartInfo(exe)
                    {
                        WorkingDirectory = Path.GetDirectoryName(exe),
                        UseShellExecute = true
                    });
                    return;
                }
            }
            MessageBox.Show("未在当前目录找到 LushfoilSim-Win64-Shipping.exe，请手动双击游戏启动程序。", "提示", MessageBoxButtons.OK, MessageBoxIcon.Information);
        }

        private ClientConfig LoadConfig()
        {
            var cfg = new ClientConfig();
            try
            {
                if (File.Exists(_configPath))
                {
                    ConfigJson.TryLoad(File.ReadAllText(_configPath), cfg);
                }
                else
                {
                    cfg.Sanitize();
                    File.WriteAllText(_configPath, ConfigJson.Save(cfg));
                }
            }
            catch { }
            return cfg;
        }

        private void SaveConfig()
        {
            try { File.WriteAllText(_configPath, ConfigJson.Save(_config)); } catch { }
        }

        protected override void OnFormClosing(FormClosingEventArgs e)
        {
            _pollTimer?.Stop();
            _hotbar?.Close();
            _hotbar?.Dispose();
            _session?.Dispose();
            base.OnFormClosing(e);
        }

        private static Label MakeLbl(string text, int x, int y, int w, int h)
        {
            return new Label { Text = text, Location = new Point(x, y), MaximumSize = new Size(w + 60, h + 6), AutoSize = true };
        }

        private static TextBox MakeTxt(string text, int x, int y, int w, int h)
        {
            return new TextBox
            {
                Text = text,
                Location = new Point(x, y),
                Size = new Size(w, h),
                BackColor = Color.FromArgb(34, 38, 48),
                ForeColor = Color.White,
                BorderStyle = BorderStyle.FixedSingle
            };
        }

        private static Button MakeBtn(string text, int x, int y, int w, int h, Color bg)
        {
            var b = new Button
            {
                Text = text,
                Location = new Point(x, y),
                Size = new Size(w, h),
                BackColor = bg,
                ForeColor = Color.White,
                FlatStyle = FlatStyle.Flat
            };
            b.FlatAppearance.BorderSize = 0;
            return b;
        }
    }
}
