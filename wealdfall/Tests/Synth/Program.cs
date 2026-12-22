// Checks every procedural sound. `dotnet run -c Release` to verify; add `-- wav` to also write wav/*.wav for listening.
using System;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Threading.Tasks;
using Wealdfall;

static class Program
{
    static int Main(string[] args)
    {
        bool wav = args.Contains("wav");
        int bad = 0;
        double total = 0;
        Synth.Make("ui"); // warm the JIT and the wavetables
        Console.WriteLine($"{"id",-16}{"sec",6}{"peak",7}{"rms",7}{"start",9}{"end",9}{"seam",9}{"ms",7}");
        foreach (string id in Synth.Ids)
        {
            var clock = Stopwatch.StartNew();
            float[] a = Synth.Make(id);
            double ms = clock.Elapsed.TotalMilliseconds;
            total += ms;
            var faults = new System.Collections.Generic.List<string>();
            if (a == null || a.Length < Synth.Rate / 20) { Console.WriteLine($"{id}: FAIL empty"); bad++; continue; }

            bool loop = id.EndsWith("_loop") || id.StartsWith("music_");
            double peak = 0, sum = 0, jump = 0;
            foreach (float v in a)
            {
                if (float.IsNaN(v) || float.IsInfinity(v)) { faults.Add("not finite"); break; }
                peak = Math.Max(peak, Math.Abs(v));
                sum += (double)v * v;
            }
            for (int i = 1; i < a.Length; i++) jump = Math.Max(jump, Math.Abs(a[i] - a[i - 1]));
            double seam = Math.Abs(a[0] - a[a.Length - 1]);
            if (!(peak > .1 && peak <= 1)) faults.Add("peak");
            if (loop)
            {
                // The step across the join must look like any other step around it, in value and in slope.
                double near = 0;
                for (int i = 1; i < 400; i++)
                    near = Math.Max(near, Math.Max(Math.Abs(a[i] - a[i - 1]), Math.Abs(a[a.Length - i] - a[a.Length - i - 1])));
                if (seam > near * 1.5 + 1e-4) faults.Add("seam");
                double Rms(int from, int len) => Math.Sqrt(Enumerable.Range(from, len).Sum(i => (double)a[i] * a[i]) / len);
                if (Rms(0, 1600) < 1e-3 || Rms(a.Length - 1600, 1600) < 1e-3) faults.Add("loop has a silent end");
            }
            else
            {
                if (Math.Abs(a[0]) > .002) faults.Add("start");
                if (a.Skip(a.Length - 16).Any(v => Math.Abs(v) > .002)) faults.Add("end");
            }
            if (!a.AsSpan().SequenceEqual(Synth.Make(id))) faults.Add("not deterministic");
            float[] take = Synth.Make(id + "_2");
            if (!loop && (take == null || take.AsSpan().SequenceEqual(a))) faults.Add("no second take");

            Console.WriteLine($"{id,-16}{a.Length / (double)Synth.Rate,6:0.00}{peak,7:0.000}{Math.Sqrt(sum / a.Length),7:0.000}" +
                              $"{a[0],9:0.0000}{a[a.Length - 1],9:0.0000}{(loop ? seam.ToString("0.0000") : "-"),9}{ms,7:0}  " +
                              (faults.Count == 0 ? "ok" : "FAIL " + string.Join(", ", faults)));
            if (faults.Count > 0) bad++;
            if (wav) Write(id, a);
        }
        if (Synth.Make("no_such_sound") != null || Synth.Make(null) != null) { Console.WriteLine("FAIL unknown ids must give null"); bad++; }

        var all = Stopwatch.StartNew();
        Parallel.ForEach(Synth.Ids, new ParallelOptions { MaxDegreeOfParallelism = 2 }, id => Synth.Make(id));
        Console.WriteLine($"{Synth.Ids.Length} ids, {total:0} ms one after another, {all.ElapsedMilliseconds} ms on two threads, {bad} failed");
        return bad == 0 ? 0 : 1;
    }

    static void Write(string id, float[] a)
    {
        Directory.CreateDirectory("wav");
        using var w = new BinaryWriter(File.Create(Path.Combine("wav", id + ".wav")));
        w.Write("RIFF".ToCharArray()); w.Write(36 + a.Length * 2); w.Write("WAVEfmt ".ToCharArray());
        w.Write(16); w.Write((short)1); w.Write((short)1); w.Write(Synth.Rate); w.Write(Synth.Rate * 2);
        w.Write((short)2); w.Write((short)16); w.Write("data".ToCharArray()); w.Write(a.Length * 2);
        foreach (float v in a) w.Write((short)(v * 32767));
    }
}
