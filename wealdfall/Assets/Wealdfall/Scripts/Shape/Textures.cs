using System;

namespace Wealdfall
{
    /// <summary>
    /// The single detail texture behind every surface: r grain, g cracks and scales, b long streaks, a blotches.
    /// Tiles seamlessly. Computed once at start-up.
    /// </summary>
    public static class Textures
    {
        public const int Size = 512;
        static float H(int x, int y, int px, int py, int s)
        {
            unchecked { x = ((x % px) + px) % px; y = ((y % py) + py) % py; uint h = (uint)(x * 374761393 + y * 668265263 + s * 982451653); h = (h ^ (h >> 13)) * 1274126177u; return ((h ^ (h >> 16)) & 0xffffff) / 16777215f; }
        }
        static float Noise(float u, float v, int px, int py, int seed)
        {
            float x = u * px, y = v * py; int xi = (int)Math.Floor(x), yi = (int)Math.Floor(y); float fx = x - xi, fy = y - yi; fx = fx * fx * (3 - 2 * fx); fy = fy * fy * (3 - 2 * fy);
            float a = H(xi, yi, px, py, seed), b = H(xi + 1, yi, px, py, seed), c = H(xi, yi + 1, px, py, seed), d = H(xi + 1, yi + 1, px, py, seed);
            return (a + (b - a) * fx) * (1 - fy) + (c + (d - c) * fx) * fy;
        }
        static float Fbm(float u, float v, int px, int py, int oct, int seed) { float s = 0, a = .5f, t = 0; for (int i = 0; i < oct; i++) { s += a * Noise(u, v, px, py, seed + i); t += a; a *= .55f; px *= 2; py *= 2; } return s / t; }
        /// <summary>Distance to the nearest cell border: 0 on a crack, rising towards the middle of a plate.</summary>
        static float Cells(float u, float v, int n, int seed)
        {
            float x = u * n, y = v * n; int xi = (int)Math.Floor(x), yi = (int)Math.Floor(y); float f1 = 9, f2 = 9;
            for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++)
            {
                float dx = xi + i + H(xi + i, yi + j, n, n, seed) - x, dy = yi + j + H(xi + i, yi + j, n, n, seed + 7) - y, d = (float)Math.Sqrt(dx * dx + dy * dy);
                if (d < f1) { f2 = f1; f1 = d; } else if (d < f2) f2 = d;
            }
            return f2 - f1;
        }
        static float Push(float v, float k) { v = (v - .5f) * k + .5f; return v < 0 ? 0 : v > 1 ? 1 : v; }

        public static byte[] Detail()
        {
            var o = new byte[Size * Size * 4];
            System.Threading.Tasks.Parallel.For(0, Size, y =>
            {
                for (int x = 0; x < Size; x++)
                {
                    float u = x / (float)Size, v = y / (float)Size, wob = Fbm(u, v, 6, 6, 3, 90) * .05f; int k = (y * Size + x) * 4;
                    o[k] = (byte)(Push(Fbm(u, v, 9, 9, 6, 3), 1.9f) * 255);
                    o[k + 1] = (byte)(Push(Math.Min(1, Cells(u + wob, v + wob, 13, 31) * 1.1f) * .75f + Math.Min(1, Cells(u, v, 37, 57) * 1.2f) * .25f, 1.1f) * 255);
                    o[k + 2] = (byte)(Push(Fbm(u + wob * .35f, v, 40, 3, 4, 11), 1.8f) * 255);
                    o[k + 3] = (byte)(Push(Fbm(u, v, 4, 4, 4, 71), 2.0f) * 255);
                }
            });
            return o;
        }
    }
}
