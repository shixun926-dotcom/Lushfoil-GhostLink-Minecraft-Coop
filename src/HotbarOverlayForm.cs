using System;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.IO;
using System.Media;
using System.Runtime.InteropServices;
using System.Text;
using System.Windows.Forms;

namespace GhostLink.Lushfoil
{
    /// <summary>
    /// 透明穿透式「我的世界 9 格底部物品栏」HUD 覆盖层：
    /// - 仅在 LushfoilSim-Win64-Shipping.exe 位于前台时显示，绝不抢焦点、不拦截鼠标；
    /// - 第 1 格放置像素风「相机」道具，按 1~9 切换格位，选中第 1 格时按鼠标左键即可拍照保存；
    /// - 同时采集 Shift（奔跑）、Ctrl/C（蹲起）状态供 UE4SS 同步给本地自身模型与远端队友。
    /// </summary>
    public sealed class HotbarOverlayForm : Form
    {
        private const int GWL_EXSTYLE = -20;
        private const int WS_EX_LAYERED = 0x80000;
        private const int WS_EX_TRANSPARENT = 0x20;
        private const int WS_EX_TOPMOST = 0x8;
        private const int WS_EX_NOACTIVATE = 0x08000000;
        private const int WS_EX_TOOLWINDOW = 0x80;

        private const int VK_LBUTTON = 0x01;
        private const int VK_LSHIFT = 0xA0;
        private const int VK_LCONTROL = 0xA2;
        private const int VK_C = 0x43;

        [DllImport("user32.dll")] private static extern short GetAsyncKeyState(int vKey);
        [DllImport("user32.dll")] private static extern IntPtr GetForegroundWindow();
        [DllImport("user32.dll")] private static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint processId);
        [DllImport("user32.dll")] private static extern bool GetWindowRect(IntPtr hWnd, out RECT lpRect);

        [StructLayout(LayoutKind.Sequential)]
        private struct RECT { public int Left, Top, Right, Bottom; }

        public int SelectedSlot { get; private set; } = 0; // 0..8, 0 = Slot 1 (Camera)
        public bool IsSprinting { get; private set; }
        public bool IsCrouching { get; private set; }
        public bool IsHoldingCamera => SelectedSlot == 0;
        public bool PhotoFlashActive => Environment.TickCount64 < _flashUntilMs;
        public string PhotosDir { get; }
        [System.ComponentModel.DesignerSerializationVisibility(System.ComponentModel.DesignerSerializationVisibility.Hidden)]
        public bool EnabledOverlay { get; set; } = true;

        private bool _prevLeftDown;
        private long _lastPhotoMs;
        private long _flashUntilMs;
        private long _toastUntilMs;
        private string _toastText = "";
        private IntPtr _lastGameHwnd;
        private RECT _gameRect;
        private bool _gameForeground;

        public HotbarOverlayForm()
        {
            FormBorderStyle = FormBorderStyle.None;
            ShowInTaskbar = false;
            TopMost = true;
            DoubleBuffered = true;
            BackColor = Color.Magenta;
            TransparencyKey = Color.Magenta;
            StartPosition = FormStartPosition.Manual;
            Bounds = new Rectangle(0, 0, 520, 120);

            string pics = Environment.GetFolderPath(Environment.SpecialFolder.MyPictures);
            if (string.IsNullOrEmpty(pics)) pics = Environment.GetFolderPath(Environment.SpecialFolder.Desktop);
            PhotosDir = Path.Combine(pics, "Lushfoil_GhostLink_Photos");
            Directory.CreateDirectory(PhotosDir);
        }

        protected override CreateParams CreateParams
        {
            get
            {
                CreateParams cp = base.CreateParams;
                cp.ExStyle |= WS_EX_LAYERED | WS_EX_TRANSPARENT | WS_EX_TOPMOST | WS_EX_NOACTIVATE | WS_EX_TOOLWINDOW;
                return cp;
            }
        }

        protected override bool ShowWithoutActivation => true;

        /// <summary>由主循环每 33ms 调用：轮询前台游戏窗口、按键状态与左键拍照。</summary>
        public void PollInputAndPosition()
        {
            bool fg = CheckGameForeground(out IntPtr hwnd, out RECT rect);
            _gameForeground = fg;
            _lastGameHwnd = hwnd;
            _gameRect = rect;

            if (!fg || !EnabledOverlay)
            {
                IsSprinting = false;
                IsCrouching = false;
                _prevLeftDown = false;
                if (Visible) Hide();
                return;
            }

            // 定位到游戏窗口正下方居中
            int gw = Math.Max(400, rect.Right - rect.Left);
            int gh = Math.Max(300, rect.Bottom - rect.Top);
            int w = 510;
            int h = 112;
            int x = rect.Left + (gw - w) / 2;
            int y = rect.Bottom - h - 18;
            if (Left != x || Top != y || Width != w || Height != h)
            {
                SetBounds(x, y, w, h);
            }
            if (!Visible) Show();

            // 1~9 切换物品栏格位
            for (int i = 0; i < 9; i++)
            {
                if ((GetAsyncKeyState(0x31 + i) & 0x8000) != 0)
                {
                    if (SelectedSlot != i)
                    {
                        SelectedSlot = i;
                        Invalidate();
                    }
                    break;
                }
            }

            bool prevSprint = IsSprinting;
            bool prevCrouch = IsCrouching;
            IsSprinting = (GetAsyncKeyState(VK_LSHIFT) & 0x8000) != 0;
            IsCrouching = ((GetAsyncKeyState(VK_LCONTROL) & 0x8000) != 0) || ((GetAsyncKeyState(VK_C) & 0x8000) != 0);
            if (IsCrouching) IsSprinting = false; // 蹲下时不可奔跑（我的世界原版逻辑）

            // 选中第 1 格（相机）时按鼠标左键拍照
            bool leftDown = (GetAsyncKeyState(VK_LBUTTON) & 0x8000) != 0;
            if (leftDown && !_prevLeftDown && SelectedSlot == 0)
            {
                long now = Environment.TickCount64;
                if (now - _lastPhotoMs >= 650)
                {
                    _lastPhotoMs = now;
                    TakePhoto(rect);
                }
            }
            _prevLeftDown = leftDown;

            if (prevSprint != IsSprinting || prevCrouch != IsCrouching || Environment.TickCount64 < _toastUntilMs + 200)
            {
                Invalidate();
            }
        }

        private void TakePhoto(RECT gameRect)
        {
            try
            {
                int w = gameRect.Right - gameRect.Left;
                int h = gameRect.Bottom - gameRect.Top;
                if (w < 64 || h < 64) return;

                // 拍照瞬间隐藏物品栏，保证成片干净无 HUD
                Hide();
                Application.DoEvents();

                string fileName = "Lushfoil_MC_" + DateTime.Now.ToString("yyyyMMdd_HHmmss_fff") + ".png";
                string fullPath = Path.Combine(PhotosDir, fileName);

                using (Bitmap bmp = new Bitmap(w, h, PixelFormat.Format32bppArgb))
                {
                    using (Graphics g = Graphics.FromImage(bmp))
                    {
                        g.CopyFromScreen(gameRect.Left, gameRect.Top, 0, 0, new Size(w, h), CopyPixelOperation.SourceCopy);
                    }
                    bmp.Save(fullPath, ImageFormat.Png);
                }

                Show();
                _flashUntilMs = Environment.TickCount64 + 180;
                _toastUntilMs = Environment.TickCount64 + 2200;
                _toastText = "📸 已拍照保存：" + fileName;
                try { SystemSounds.Asterisk.Play(); } catch { }
                Invalidate();
            }
            catch (Exception)
            {
                Show();
            }
        }

        private static bool CheckGameForeground(out IntPtr hwnd, out RECT rect)
        {
            hwnd = GetForegroundWindow();
            rect = default(RECT);
            if (hwnd == IntPtr.Zero) return false;
            try
            {
                GetWindowThreadProcessId(hwnd, out uint pid);
                if (pid == 0 || pid == (uint)Environment.ProcessId) return false;
                using (Process p = Process.GetProcessById((int)pid))
                {
                    string name = p.ProcessName;
                    // 仅匹配真正的游戏进程（LushfoilSim-Win64-Shipping / LushfoilSim），排除联机控制台 GhostLinkLushfoil
                    if (name.StartsWith("LushfoilSim", StringComparison.OrdinalIgnoreCase))
                    {
                        GetWindowRect(hwnd, out rect);
                        return true;
                    }
                }
            }
            catch (Exception)
            {
            }
            return false;
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            base.OnPaint(e);
            Graphics g = e.Graphics;
            g.InterpolationMode = InterpolationMode.NearestNeighbor;
            g.SmoothingMode = SmoothingMode.None;
            g.Clear(Color.Magenta);

            // 顶部提示条（拍照成功提示 / 物品名称 / 蹲跑状态）
            long now = Environment.TickCount64;
            string topText = "";
            Color topColor = Color.White;
            if (now < _toastUntilMs && !string.IsNullOrEmpty(_toastText))
            {
                topText = _toastText;
                topColor = Color.FromArgb(145, 255, 170);
            }
            else if (SelectedSlot == 0)
            {
                topText = "相机  [左键拍照]  " + (IsCrouching ? "· 潜行蹲下" : (IsSprinting ? "· 疾跑中" : ""));
                topColor = Color.FromArgb(245, 245, 245);
            }
            else if (IsCrouching || IsSprinting)
            {
                topText = IsCrouching ? "潜行蹲下 (Ctrl/C)" : "疾跑中 (Shift)";
                topColor = Color.FromArgb(210, 230, 255);
            }

            if (!string.IsNullOrEmpty(topText))
            {
                g.TextRenderingHint = System.Drawing.Text.TextRenderingHint.AntiAliasGridFit;
                using (var font = new Font("Microsoft YaHei UI", 10f, FontStyle.Bold))
                using (var pillBg = new SolidBrush(Color.FromArgb(24, 26, 32)))
                using (var brush = new SolidBrush(topColor))
                {
                    SizeF sz = g.MeasureString(topText, font);
                    float tx = (Width - sz.Width) * 0.5f;
                    float ty = 10f;
                    // 实色深底衬托文字，彻底消除 TransparencyKey 导致的紫红毛边
                    g.FillRectangle(pillBg, tx - 8f, ty - 2f, sz.Width + 16f, sz.Height + 4f);
                    g.DrawString(topText, font, brush, tx, ty);
                }
            }

            // 绘制我的世界经典 9 格底部物品栏
            const int slotSize = 52;
            const int slots = 9;
            int barW = slots * slotSize + 8;
            int barH = slotSize + 8;
            int barX = (Width - barW) / 2;
            int barY = 44;

            // 外框阴影与底色
            using (var border = new SolidBrush(Color.FromArgb(28, 28, 32)))
                g.FillRectangle(border, barX, barY, barW, barH);

            for (int i = 0; i < slots; i++)
            {
                int sx = barX + 4 + i * slotSize;
                int sy = barY + 4;

                // 槽位底色 + 经典像素凹凸边框
                using (var bg = new SolidBrush(Color.FromArgb(62, 62, 68)))
                    g.FillRectangle(bg, sx + 2, sy + 2, slotSize - 4, slotSize - 4);
                using (var dark = new Pen(Color.FromArgb(34, 34, 38), 2))
                {
                    g.DrawLine(dark, sx + 2, sy + 2, sx + slotSize - 3, sy + 2);
                    g.DrawLine(dark, sx + 2, sy + 2, sx + 2, sy + slotSize - 3);
                }
                using (var light = new Pen(Color.FromArgb(128, 128, 136), 2))
                {
                    g.DrawLine(light, sx + slotSize - 3, sy + 2, sx + slotSize - 3, sy + slotSize - 3);
                    g.DrawLine(light, sx + 2, sy + slotSize - 3, sx + slotSize - 3, sy + slotSize - 3);
                }

                // 格位编号 1..9
                using (var numFont = new Font("Consolas", 8f, FontStyle.Bold))
                using (var numBrush = new SolidBrush(Color.FromArgb(180, 185, 195)))
                {
                    g.DrawString((i + 1).ToString(), numFont, numBrush, sx + 5, sy + 4);
                }

                // 第 1 格：像素风我的世界相机图标
                if (i == 0)
                {
                    DrawPixelCameraIcon(g, sx + 10, sy + 12, now < _flashUntilMs);
                }
            }

            // 当前选中格位的亮白加粗框（Minecraft 标志性选中框）
            int selX = barX + 4 + SelectedSlot * slotSize;
            int selY = barY + 4;
            using (var selOuter = new Pen(Color.FromArgb(245, 248, 255), 3))
                g.DrawRectangle(selOuter, selX - 1, selY - 1, slotSize + 2, slotSize + 2);
            using (var selInner = new Pen(Color.FromArgb(170, 175, 185), 1))
                g.DrawRectangle(selInner, selX + 2, selY + 2, slotSize - 4, slotSize - 4);
        }

        private static void DrawPixelCameraIcon(Graphics g, int x, int y, bool flashing)
        {
            // 像素风单反相机（32x28）
            using (var body = new SolidBrush(Color.FromArgb(42, 46, 54)))
            using (var top = new SolidBrush(Color.FromArgb(74, 80, 92)))
            using (var ring = new SolidBrush(Color.FromArgb(190, 196, 210)))
            using (var lens = new SolidBrush(flashing ? Color.White : Color.FromArgb(56, 168, 232)))
            using (var glint = new SolidBrush(Color.White))
            using (var flash = new SolidBrush(flashing ? Color.Yellow : Color.FromArgb(235, 195, 70)))
            {
                // 顶部取景器突起 + 快门按钮
                g.FillRectangle(top, x + 8, y, 14, 6);
                g.FillRectangle(flash, x + 24, y + 2, 5, 4);
                // 机身
                g.FillRectangle(body, x, y + 6, 32, 22);
                // 镜头外圈 + 蓝色镜片 + 高光
                g.FillRectangle(ring, x + 9, y + 9, 14, 14);
                g.FillRectangle(lens, x + 11, y + 11, 10, 10);
                g.FillRectangle(glint, x + 13, y + 13, 3, 3);
            }
        }
    }
}
