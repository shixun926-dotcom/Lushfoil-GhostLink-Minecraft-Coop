using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.IO;

namespace GhostLink.Lushfoil
{
    public enum McModelType : byte
    {
        Steve = 0,
        Alex = 1,
        PhotographerSteve = 2,
        ExplorerAlex = 3
    }

    /// <summary>
    /// 我的世界人物外观数据包（打包在 GhostLink UDP 扩展 TLV type 6 中，总长 24 字节，每帧随位置同步）。
    /// 包含：模型类型（宽臂/窄臂/摄影师/探险家）+ 从导入皮肤 PNG 自动采样的 7 组部位 RGB 颜色。
    /// </summary>
    public struct McAppearance
    {
        public const byte TlvType = 6;
        public const int PayloadBytes = 24;

        public McModelType Model;
        public byte Flags; // bit 0 = customSkinImported
        public Color HeadSkin;
        public Color HairHat;
        public Color Torso;
        public Color Arm;
        public Color Leg;
        public Color Shoe;
        public ushort SkinHash;

        public bool IsSlimArms => Model == McModelType.Alex || Model == McModelType.ExplorerAlex;
        public bool HasCameraProp => Model == McModelType.PhotographerSteve;
        public bool HasBackpackProp => Model == McModelType.ExplorerAlex;

        public static McAppearance DefaultFor(McModelType model)
        {
            switch (model)
            {
                case McModelType.Alex:
                    return new McAppearance
                    {
                        Model = model,
                        HeadSkin = Color.FromArgb(245, 206, 178),
                        HairHat = Color.FromArgb(204, 112, 48),
                        Torso = Color.FromArgb(110, 158, 72),
                        Arm = Color.FromArgb(128, 172, 86),
                        Leg = Color.FromArgb(98, 74, 52),
                        Shoe = Color.FromArgb(72, 72, 76),
                        SkinHash = 2
                    };
                case McModelType.PhotographerSteve:
                    return new McAppearance
                    {
                        Model = model,
                        HeadSkin = Color.FromArgb(228, 178, 142),
                        HairHat = Color.FromArgb(52, 40, 32),
                        Torso = Color.FromArgb(58, 66, 78),
                        Arm = Color.FromArgb(215, 215, 220),
                        Leg = Color.FromArgb(62, 70, 82),
                        Shoe = Color.FromArgb(42, 42, 46),
                        SkinHash = 3
                    };
                case McModelType.ExplorerAlex:
                    return new McAppearance
                    {
                        Model = model,
                        HeadSkin = Color.FromArgb(245, 206, 178),
                        HairHat = Color.FromArgb(182, 134, 72),
                        Torso = Color.FromArgb(168, 146, 102),
                        Arm = Color.FromArgb(156, 134, 92),
                        Leg = Color.FromArgb(78, 86, 68),
                        Shoe = Color.FromArgb(92, 62, 42),
                        SkinHash = 4
                    };
                default: // Steve
                    return new McAppearance
                    {
                        Model = McModelType.Steve,
                        HeadSkin = Color.FromArgb(226, 176, 140),
                        HairHat = Color.FromArgb(72, 48, 30),
                        Torso = Color.FromArgb(34, 172, 178),
                        Arm = Color.FromArgb(46, 180, 186),
                        Leg = Color.FromArgb(54, 64, 148),
                        Shoe = Color.FromArgb(88, 88, 94),
                        SkinHash = 1
                    };
            }
        }

        public byte[] ToTlv()
        {
            byte[] v = new byte[PayloadBytes];
            v[0] = (byte)Model;
            v[1] = Flags;
            WriteRgb(v, 2, HeadSkin);
            WriteRgb(v, 5, HairHat);
            WriteRgb(v, 8, Torso);
            WriteRgb(v, 11, Arm);
            WriteRgb(v, 14, Leg);
            WriteRgb(v, 17, Shoe);
            v[20] = (byte)(SkinHash & 0xFF);
            v[21] = (byte)((SkinHash >> 8) & 0xFF);
            v[22] = 0;
            v[23] = 0;
            return Tlv.Single(TlvType, v);
        }

        public static bool TryFromExt(byte[] ext, out McAppearance app)
        {
            app = DefaultFor(McModelType.Steve);
            byte[] v;
            if (!Tlv.TryFind(ext, TlvType, out v) || v.Length < PayloadBytes) return false;
            app.Model = (McModelType)Math.Min((int)v[0], 3);
            app.Flags = v[1];
            app.HeadSkin = Color.FromArgb(v[2], v[3], v[4]);
            app.HairHat = Color.FromArgb(v[5], v[6], v[7]);
            app.Torso = Color.FromArgb(v[8], v[9], v[10]);
            app.Arm = Color.FromArgb(v[11], v[12], v[13]);
            app.Leg = Color.FromArgb(v[14], v[15], v[16]);
            app.Shoe = Color.FromArgb(v[17], v[18], v[19]);
            app.SkinHash = (ushort)(v[20] | (v[21] << 8));
            return true;
        }

        private static void WriteRgb(byte[] buf, int offset, Color c)
        {
            buf[offset] = c.R;
            buf[offset + 1] = c.G;
            buf[offset + 2] = c.B;
        }

        public static string ModelDisplayName(McModelType m)
        {
            switch (m)
            {
                case McModelType.Steve: return "Steve (经典宽臂)";
                case McModelType.Alex: return "Alex (纤细窄臂)";
                case McModelType.PhotographerSteve: return "摄影师 Steve (带相机)";
                case McModelType.ExplorerAlex: return "探险家 Alex (带背包)";
                default: return "Steve";
            }
        }
    }

    /// <summary>
    /// 标准我的世界皮肤 PNG (64x64 / 64x32 / HD) 解析器与预览渲染器：
    /// - 解析面部、头发/帽子、躯干、手臂、腿部与鞋子的主色调，同步给所有局域网队友；
    /// - 生成本地高清像素风预览图，并输出裁切好的面部/身体贴图供 UE5 动态材质加载。
    /// </summary>
    public static class MinecraftSkinService
    {
        public static bool TryLoadSkinPng(string pngPath, McModelType baseModel, string exportDir, out McAppearance appearance, out Bitmap preview, out string error)
        {
            appearance = McAppearance.DefaultFor(baseModel);
            preview = null;
            error = string.Empty;

            try
            {
                if (string.IsNullOrEmpty(pngPath) || !File.Exists(pngPath))
                {
                    error = "找不到指定的皮肤 PNG 文件";
                    return false;
                }

                using (Bitmap raw = new Bitmap(pngPath))
                {
                    if (raw.Width < 32 || raw.Height < 16)
                    {
                        error = "图片尺寸过小，请选择标准我的世界皮肤 PNG（如 64x64 或 64x32）";
                        return false;
                    }

                    // 归一化到 64x64 像素网格（兼容 64x32 旧版与 128x128 高清皮肤）
                    using (Bitmap norm = new Bitmap(64, 64, PixelFormat.Format32bppArgb))
                    {
                        using (Graphics g = Graphics.FromImage(norm))
                        {
                            g.InterpolationMode = InterpolationMode.NearestNeighbor;
                            g.PixelOffsetMode = PixelOffsetMode.Half;
                            g.Clear(Color.Transparent);
                            if (raw.Width == raw.Height * 2)
                            {
                                // 64x32 旧版皮肤放在上半区
                                g.DrawImage(raw, new Rectangle(0, 0, 64, 32));
                            }
                            else
                            {
                                g.DrawImage(raw, new Rectangle(0, 0, 64, 64));
                            }
                        }

                        // 按标准 Minecraft 64x64 UV 区域采样各部位颜色（叠加外层帽子/衣服层）
                        appearance.Model = baseModel;
                        appearance.Flags = 1; // custom skin
                        appearance.HeadSkin = SampleRegion(norm, 8, 8, 8, 8, Color.FromArgb(226, 176, 140));
                        appearance.HairHat = SampleRegionWithOverlay(norm, 8, 0, 8, 8, 40, 0, 8, 8, appearance.HeadSkin);
                        appearance.Torso = SampleRegionWithOverlay(norm, 20, 20, 8, 12, 20, 36, 8, 12, Color.FromArgb(34, 172, 178));
                        appearance.Arm = SampleRegionWithOverlay(norm, 44, 20, 4, 12, 44, 36, 4, 12, appearance.Torso);
                        appearance.Leg = SampleRegionWithOverlay(norm, 4, 20, 4, 9, 4, 36, 4, 9, Color.FromArgb(54, 64, 148));
                        appearance.Shoe = SampleRegionWithOverlay(norm, 4, 29, 4, 3, 4, 45, 4, 3, appearance.Leg);

                        byte[] rawBytes = File.ReadAllBytes(pngPath);
                        appearance.SkinHash = StableHash.Fnv1a16(Convert.ToBase64String(rawBytes, 0, Math.Min(rawBytes.Length, 256)));

                        if (!string.IsNullOrEmpty(exportDir))
                        {
                            Directory.CreateDirectory(exportDir);
                            norm.Save(Path.Combine(exportDir, "local_skin.png"), ImageFormat.Png);
                            SavePart(norm, 8, 8, 8, 8, 40, 8, Path.Combine(exportDir, "local_face.png"));
                        }

                        preview = RenderFrontPreview(norm, appearance.IsSlimArms);
                        return true;
                    }
                }
            }
            catch (Exception e)
            {
                error = "皮肤解析失败：" + e.Message;
                return false;
            }
        }

        public static Bitmap RenderDefaultPreview(McAppearance app)
        {
            Bitmap bmp = new Bitmap(128, 224);
            using (Graphics g = Graphics.FromImage(bmp))
            {
                g.Clear(Color.FromArgb(30, 34, 42));
                int armW = app.IsSlimArms ? 18 : 24;
                int bodyX = 40;
                int bodyW = 48;

                // Head
                using (var b = new SolidBrush(app.HeadSkin)) g.FillRectangle(b, 40, 14, 48, 48);
                using (var b = new SolidBrush(app.HairHat)) g.FillRectangle(b, 40, 14, 48, 14);
                // Eyes
                g.FillRectangle(Brushes.White, 48, 36, 10, 6);
                g.FillRectangle(Brushes.White, 70, 36, 10, 6);
                g.FillRectangle(Brushes.DarkSlateBlue, 52, 36, 6, 6);
                g.FillRectangle(Brushes.DarkSlateBlue, 70, 36, 6, 6);

                // Torso
                using (var b = new SolidBrush(app.Torso)) g.FillRectangle(b, bodyX, 64, bodyW, 72);
                if (app.HasCameraProp)
                {
                    g.FillRectangle(Brushes.Black, bodyX + 12, 82, 24, 16);
                    g.FillEllipse(Brushes.LightSkyBlue, bodyX + 19, 85, 10, 10);
                }

                // Arms
                using (var b = new SolidBrush(app.Arm))
                {
                    g.FillRectangle(b, bodyX - armW - 2, 64, armW, 72);
                    g.FillRectangle(b, bodyX + bodyW + 2, 64, armW, 72);
                }

                // Legs + Shoes
                using (var b = new SolidBrush(app.Leg))
                {
                    g.FillRectangle(b, bodyX, 138, 23, 56);
                    g.FillRectangle(b, bodyX + 25, 138, 23, 56);
                }
                using (var b = new SolidBrush(app.Shoe))
                {
                    g.FillRectangle(b, bodyX, 194, 23, 18);
                    g.FillRectangle(b, bodyX + 25, 194, 23, 18);
                }
            }
            return bmp;
        }

        private static Bitmap RenderFrontPreview(Bitmap skin64, bool slimArms)
        {
            Bitmap bmp = new Bitmap(128, 224);
            using (Graphics g = Graphics.FromImage(bmp))
            {
                g.InterpolationMode = InterpolationMode.NearestNeighbor;
                g.PixelOffsetMode = PixelOffsetMode.Half;
                g.Clear(Color.FromArgb(30, 34, 42));

                int armW = slimArms ? 18 : 24;
                int srcArmW = slimArms ? 3 : 4;

                // Head + Hat overlay
                g.DrawImage(skin64, new Rectangle(40, 14, 48, 48), new Rectangle(8, 8, 8, 8), GraphicsUnit.Pixel);
                g.DrawImage(skin64, new Rectangle(40, 14, 48, 48), new Rectangle(40, 8, 8, 8), GraphicsUnit.Pixel);

                // Torso + Jacket overlay
                g.DrawImage(skin64, new Rectangle(40, 64, 48, 72), new Rectangle(20, 20, 8, 12), GraphicsUnit.Pixel);
                g.DrawImage(skin64, new Rectangle(40, 64, 48, 72), new Rectangle(20, 36, 8, 12), GraphicsUnit.Pixel);

                // Right & Left Arms
                g.DrawImage(skin64, new Rectangle(40 - armW - 2, 64, armW, 72), new Rectangle(44, 20, srcArmW, 12), GraphicsUnit.Pixel);
                g.DrawImage(skin64, new Rectangle(40 - armW - 2, 64, armW, 72), new Rectangle(44, 36, srcArmW, 12), GraphicsUnit.Pixel);
                g.DrawImage(skin64, new Rectangle(90, 64, armW, 72), new Rectangle(36, 52, srcArmW, 12), GraphicsUnit.Pixel);
                g.DrawImage(skin64, new Rectangle(90, 64, armW, 72), new Rectangle(52, 52, srcArmW, 12), GraphicsUnit.Pixel);

                // Right & Left Legs
                g.DrawImage(skin64, new Rectangle(40, 138, 23, 74), new Rectangle(4, 20, 4, 12), GraphicsUnit.Pixel);
                g.DrawImage(skin64, new Rectangle(40, 138, 23, 74), new Rectangle(4, 36, 4, 12), GraphicsUnit.Pixel);
                g.DrawImage(skin64, new Rectangle(65, 138, 23, 74), new Rectangle(20, 52, 4, 12), GraphicsUnit.Pixel);
                g.DrawImage(skin64, new Rectangle(65, 138, 23, 74), new Rectangle(4, 52, 4, 12), GraphicsUnit.Pixel);
            }
            return bmp;
        }

        private static void SavePart(Bitmap skin64, int x, int y, int w, int h, int ox, int oy, string path)
        {
            using (Bitmap part = new Bitmap(64, 64, PixelFormat.Format32bppArgb))
            {
                using (Graphics g = Graphics.FromImage(part))
                {
                    g.InterpolationMode = InterpolationMode.NearestNeighbor;
                    g.PixelOffsetMode = PixelOffsetMode.Half;
                    g.DrawImage(skin64, new Rectangle(0, 0, 64, 64), new Rectangle(x, y, w, h), GraphicsUnit.Pixel);
                    g.DrawImage(skin64, new Rectangle(0, 0, 64, 64), new Rectangle(ox, oy, w, h), GraphicsUnit.Pixel);
                }
                part.Save(path, ImageFormat.Png);
            }
        }

        private static Color SampleRegion(Bitmap bmp, int x, int y, int w, int h, Color fallback)
        {
            long r = 0, g = 0, b = 0, n = 0;
            for (int py = y; py < y + h && py < bmp.Height; py++)
            {
                for (int px = x; px < x + w && px < bmp.Width; px++)
                {
                    Color c = bmp.GetPixel(px, py);
                    if (c.A < 128) continue;
                    r += c.R; g += c.G; b += c.B; n++;
                }
            }
            return n > 0 ? Color.FromArgb((int)(r / n), (int)(g / n), (int)(b / n)) : fallback;
        }

        private static Color SampleRegionWithOverlay(Bitmap bmp, int x, int y, int w, int h, int ox, int oy, int ow, int oh, Color fallback)
        {
            long r = 0, g = 0, b = 0, n = 0;
            for (int dy = 0; dy < h; dy++)
            {
                for (int dx = 0; dx < w; dx++)
                {
                    Color baseC = bmp.GetPixel(x + dx, y + dy);
                    Color overC = (ox + dx < bmp.Width && oy + dy < bmp.Height) ? bmp.GetPixel(ox + dx, oy + dy) : Color.Transparent;
                    Color pick = overC.A >= 128 ? overC : baseC;
                    if (pick.A < 128) continue;
                    r += pick.R; g += pick.G; b += pick.B; n++;
                }
            }
            return n > 0 ? Color.FromArgb((int)(r / n), (int)(g / n), (int)(b / n)) : fallback;
        }
    }
}
