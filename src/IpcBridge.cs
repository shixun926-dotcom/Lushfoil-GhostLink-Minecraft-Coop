using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Text;

namespace GhostLink.Lushfoil
{
    public struct LocalGameState
    {
        public bool Connected;
        public long LastUpdateMs;
        public string MapName;
        public Vec3 Position; // UE 厘米单位 (X, Y, Z)
        public float Pitch;
        public float Yaw;
        public float Roll;
        public Vec3 Velocity;
        public int TeleportAck;
    }

    public sealed class IpcBridge
    {
        public string IpcDir { get; }
        public string SkinsDir { get; }
        private readonly string _localFile;
        private readonly string _remoteFile;
        private readonly string _remoteTmp;
        private DateTime _lastLocalWriteUtc;
        private LocalGameState _cachedLocal;

        public IpcBridge()
        {
            string progData = Environment.GetFolderPath(Environment.SpecialFolder.CommonApplicationData);
            if (string.IsNullOrEmpty(progData)) progData = @"C:\ProgramData";
            IpcDir = Path.Combine(progData, "GhostLinkLushfoil");
            SkinsDir = Path.Combine(IpcDir, "skins");
            Directory.CreateDirectory(IpcDir);
            Directory.CreateDirectory(SkinsDir);

            _localFile = Path.Combine(IpcDir, "local_state.txt");
            _remoteFile = Path.Combine(IpcDir, "remote_state.txt");
            _remoteTmp = Path.Combine(IpcDir, "remote_state.tmp");
        }

        public LocalGameState ReadLocalState()
        {
            try
            {
                if (!File.Exists(_localFile))
                {
                    _cachedLocal.Connected = false;
                    return _cachedLocal;
                }

                DateTime writeUtc = File.GetLastWriteTimeUtc(_localFile);
                double ageSec = (DateTime.UtcNow - writeUtc).TotalSeconds;
                if (ageSec > 4.0)
                {
                    _cachedLocal.Connected = false;
                    return _cachedLocal;
                }

                if (writeUtc != _lastLocalWriteUtc)
                {
                    string line;
                    using (var fs = new FileStream(_localFile, FileMode.Open, FileAccess.Read, FileShare.ReadWrite))
                    using (var sr = new StreamReader(fs, Encoding.UTF8))
                    {
                        line = sr.ReadLine();
                    }

                    if (!string.IsNullOrWhiteSpace(line))
                    {
                        string[] p = line.Split('|');
                        if (p.Length >= 11)
                        {
                            _cachedLocal.MapName = p[1].Trim();
                            _cachedLocal.Position = new Vec3(ParseF(p[2]), ParseF(p[3]), ParseF(p[4]));
                            _cachedLocal.Pitch = ParseF(p[5]);
                            _cachedLocal.Yaw = ParseF(p[6]);
                            _cachedLocal.Roll = ParseF(p[7]);
                            _cachedLocal.Velocity = new Vec3(ParseF(p[8]), ParseF(p[9]), ParseF(p[10]));
                            if (p.Length >= 12) int.TryParse(p[11], out _cachedLocal.TeleportAck);
                            _cachedLocal.LastUpdateMs = Environment.TickCount64;
                            _cachedLocal.Connected = true;
                            _lastLocalWriteUtc = writeUtc;
                        }
                    }
                }
            }
            catch (Exception)
            {
                // 文件正在写入中，沿用上一帧缓存
            }
            return _cachedLocal;
        }

        public void WriteRemoteState(
            NetworkSession session,
            SceneTag localScene,
            bool hasLocalScene,
            bool ignoreSceneFilter,
            int teleportSeq,
            Vec3 teleportPos,
            float teleportYaw,
            McAppearance selfApp,
            int selectedSlot,
            bool selfCrouch,
            bool selfSprint,
            bool selfPhotoFlash,
            bool showSelfBody)
        {
            try
            {
                var sb = new StringBuilder(1536);

                // 本地自身外观与动作状态（用于低头显示自身模型、蹲起、奔跑速度与手持相机）
                sb.Append("SELF|")
                  .Append(selectedSlot).Append('|')
                  .Append(selfCrouch ? 1 : 0).Append('|')
                  .Append(selfSprint ? 1 : 0).Append('|')
                  .Append(selfPhotoFlash ? 1 : 0).Append('|')
                  .Append(showSelfBody ? 1 : 0).Append('|')
                  .Append((int)selfApp.Model).Append('|')
                  .Append(selfApp.HeadSkin.R).Append('|').Append(selfApp.HeadSkin.G).Append('|').Append(selfApp.HeadSkin.B).Append('|')
                  .Append(selfApp.HairHat.R).Append('|').Append(selfApp.HairHat.G).Append('|').Append(selfApp.HairHat.B).Append('|')
                  .Append(selfApp.Torso.R).Append('|').Append(selfApp.Torso.G).Append('|').Append(selfApp.Torso.B).Append('|')
                  .Append(selfApp.Arm.R).Append('|').Append(selfApp.Arm.G).Append('|').Append(selfApp.Arm.B).Append('|')
                  .Append(selfApp.Leg.R).Append('|').Append(selfApp.Leg.G).Append('|').Append(selfApp.Leg.B).Append('|')
                  .Append(selfApp.Shoe.R).Append('|').Append(selfApp.Shoe.G).Append('|').Append(selfApp.Shoe.B).Append('|')
                  .Append(selfApp.SkinHash).Append('\n');

                if (teleportSeq > 0)
                {
                    sb.Append("TP|").Append(teleportSeq).Append('|')
                      .Append(Fmt(teleportPos.X)).Append('|')
                      .Append(Fmt(teleportPos.Y)).Append('|')
                      .Append(Fmt(teleportPos.Z)).Append('|')
                      .Append(Fmt(teleportYaw)).Append('\n');
                }

                if (session != null && session.RoomId != Guid.Empty)
                {
                    double now = session.NowMs;
                    var peers = session.Peers;
                    for (int i = 0; i < peers.Count; i++)
                    {
                        RemotePeer peer = peers[i];
                        PeerPose pose = peer.SamplePose(now, session.Config);
                        if (!pose.HasData || pose.Stale) continue;

                        bool sameScene = ignoreSceneFilter || (hasLocalScene && (!pose.HasScene || pose.Scene.SameScene(localScene)));
                        if (!sameScene) continue;

                        McAppearance app;
                        if (pose.Ext == null || !McAppearance.TryFromExt(pose.Ext, out app))
                        {
                            app = McAppearance.DefaultFor(McModelType.Steve);
                        }

                        ExtractPitchYaw(pose.Rot, out float pitch, out float yaw);
                        float horizSpeed = (float)Math.Sqrt(pose.Vel.X * pose.Vel.X + pose.Vel.Y * pose.Vel.Y);
                        string safeName = (peer.Name ?? "Player").Replace("|", " ").Replace("\r", "").Replace("\n", "");
                        int peerCrouch = (pose.Flags & PlayerFlags.Resting) != 0 ? 1 : 0;
                        int peerSprint = (pose.Flags & PlayerFlags.Sprinting) != 0 ? 1 : 0;
                        int peerCamera = (pose.Flags & PlayerFlags.Gripping) != 0 ? 1 : 0;

                        sb.Append("PEER|").Append(peer.Id).Append('|')
                          .Append(safeName).Append('|')
                          .Append(Fmt(pose.Pos.X)).Append('|')
                          .Append(Fmt(pose.Pos.Y)).Append('|')
                          .Append(Fmt(pose.Pos.Z)).Append('|')
                          .Append(Fmt(pitch)).Append('|')
                          .Append(Fmt(yaw)).Append('|')
                          .Append(Fmt(horizSpeed)).Append('|')
                          .Append((int)app.Model).Append('|')
                          .Append(app.HeadSkin.R).Append('|').Append(app.HeadSkin.G).Append('|').Append(app.HeadSkin.B).Append('|')
                          .Append(app.HairHat.R).Append('|').Append(app.HairHat.G).Append('|').Append(app.HairHat.B).Append('|')
                          .Append(app.Torso.R).Append('|').Append(app.Torso.G).Append('|').Append(app.Torso.B).Append('|')
                          .Append(app.Arm.R).Append('|').Append(app.Arm.G).Append('|').Append(app.Arm.B).Append('|')
                          .Append(app.Leg.R).Append('|').Append(app.Leg.G).Append('|').Append(app.Leg.B).Append('|')
                          .Append(app.Shoe.R).Append('|').Append(app.Shoe.G).Append('|').Append(app.Shoe.B).Append('|')
                          .Append(app.SkinHash).Append('|')
                          .Append(peerCrouch).Append('|')
                          .Append(peerSprint).Append('|')
                          .Append(peerCamera).Append('\n');
                    }
                }

                File.WriteAllText(_remoteTmp, sb.ToString(), new UTF8Encoding(false));
                File.Move(_remoteTmp, _remoteFile, true);
            }
            catch (Exception)
            {
            }
        }

        public static Quat PackPitchYaw(float pitchDeg, float yawDeg)
        {
            // 用标准 Z(Yaw) * Y(Pitch) 欧拉四元数编码，保证 GhostLink.Core 的 Slerp 丝滑插值
            double yr = yawDeg * Math.PI / 180.0 * 0.5;
            double pr = pitchDeg * Math.PI / 180.0 * 0.5;
            double cy = Math.Cos(yr), sy = Math.Sin(yr);
            double cp = Math.Cos(pr), sp = Math.Sin(pr);
            return Quat.Normalize(new Quat(
                (float)(-sy * sp),
                (float)(cy * sp),
                (float)(sy * cp),
                (float)(cy * cp)));
        }

        public static void ExtractPitchYaw(Quat q, out float pitchDeg, out float yawDeg)
        {
            double sinp = 2.0 * (q.W * q.Y - q.Z * q.X);
            if (sinp > 1.0) sinp = 1.0;
            if (sinp < -1.0) sinp = -1.0;
            pitchDeg = (float)(Math.Asin(sinp) * 180.0 / Math.PI);

            double siny = 2.0 * (q.W * q.Z + q.X * q.Y);
            double cosy = 1.0 - 2.0 * (q.Y * q.Y + q.Z * q.Z);
            yawDeg = (float)(Math.Atan2(siny, cosy) * 180.0 / Math.PI);
        }

        private static float ParseF(string s)
        {
            return float.TryParse(s, NumberStyles.Float, CultureInfo.InvariantCulture, out float v) ? v : 0f;
        }

        private static string Fmt(float v)
        {
            if (float.IsNaN(v) || float.IsInfinity(v)) v = 0f;
            return v.ToString("0.##", CultureInfo.InvariantCulture);
        }
    }
}
