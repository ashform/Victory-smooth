// Offline analysis only. Does not attach to, inject into, or modify a game.
using System;
using System.IO;
using System.Linq;
using System.Collections.Generic;
using System.Globalization;
using System.Web.Script.Serialization;
using Microsoft.Windows.EventTracing;
using Microsoft.Windows.EventTracing.Cpu;
using Microsoft.Windows.EventTracing.Graphics;

class DecodeTrace
{
    static string Csv(string text) { return "\"" + (text ?? "").Replace("\"", "\"\"") + "\""; }
    static string Num(decimal value) { return value.ToString(CultureInfo.InvariantCulture); }
    static decimal? Ms(TraceDuration? value) { return value.HasValue && value.Value.HasValue && !value.Value.IsPartial ? value.Value.TotalMilliseconds : (decimal?)null; }
    static int Main(string[] args)
    {
        bool cpuOnly = args.Length == 5 && args[4] == "--cpu-only";
        if (args.Length != 4 && !cpuOnly) { Console.Error.WriteLine("trace.etl PID output-directory toolkit-directory [--cpu-only]"); return 2; }
        try
        {
            int pid = int.Parse(args[1], CultureInfo.InvariantCulture);
            Directory.CreateDirectory(args[2]);
            var settings = new TraceProcessorSettings { AllowLostEvents = false, ToolkitPath = args[3], SuppressFirstTimeSetupMessage = true };
            using (var trace = TraceProcessor.Create(args[0], settings))
            {
                var pendingCpu = trace.UseCpuSchedulingData();
                // Large gameplay traces need only the calibrated scheduler data.
                // Avoid materializing unsupported GPU packet reconstruction in that mode.
                var pendingGpu = cpuOnly ? null : trace.UseDirectXData();
                trace.Process();
                var cpu = pendingCpu.Result;
                var selected = cpu.ThreadActivity.Where(a => a.Process != null && a.Process.Id == pid).ToList();
                using (var writer = new StreamWriter(Path.Combine(args[2], "cpu-activity.csv")))
                {
                    writer.WriteLine("StartRaw,StopRaw,Clock,StartMs,StopMs,TID,Name,RunningMs,ReadyBeforeMs,WaitingBeforeMs,WaitReasonBefore,ReadyingTID");
                    foreach (var a in selected)
                    {
                        if (!a.StartTime.HasValue || !a.StopTime.HasValue || a.StartTime.IsPartial || a.StopTime.IsPartial) continue;
                        writer.WriteLine(string.Join(",", new object[] {
                            a.StartTime.Value.RawValue, a.StopTime.Value.RawValue, a.StartTime.Context.ClockType,
                            Num(a.StartTime.TotalMilliseconds), Num(a.StopTime.TotalMilliseconds), a.Thread.Id, Csv(a.Thread.Name),
                            Ms(a.Duration), Ms(a.ReadyDuration), Ms(a.WaitingDuration),
                            Csv(a.PreviousActivity == null || a.PreviousActivity.SwitchOut == null ? "" : a.PreviousActivity.SwitchOut.WaitReason.ToString()),
                            a.ReadyingThread == null ? "" : a.ReadyingThread.Id.ToString() }));
                    }
                }
                if (cpuOnly)
                {
                    var cpuReport = new {
                        trace_file = Path.GetFullPath(args[0]), pid,
                        decoder_version = typeof(TraceProcessor).Assembly.GetName().Version.ToString(),
                        mode = "cpu-only", total_context_switches = cpu.ContextSwitches.Count,
                        total_ready_events = cpu.ReadyThreadEvents.Count,
                        target_thread_activities = selected.Count,
                        gpu_packet_attribution = "unavailable; not requested",
                        validation = "Clip raw-QPC activity and preceding waits to the selected capture window. CPU time across threads overlaps; it is not frame savings."
                    };
                    var cpuJson = new JavaScriptSerializer().Serialize(cpuReport);
                    File.WriteAllText(Path.Combine(args[2], "summary.json"), cpuJson);
                    Console.WriteLine(cpuJson);
                    return 0;
                }
                var gpu = pendingGpu.Result;
                var allPackets = gpu.DmaPackets.ToList();
                var packets = allPackets.Where(p => p.SubmittingProcess != null && p.SubmittingProcess.Id == pid).ToList();
                using (var writer = new StreamWriter(Path.Combine(args[2], "gpu-packets.csv")))
                {
                    writer.WriteLine("SoftwareSubmitRaw,HardwareSubmitRaw,ExecutionStartRaw,ExecutionEndRaw,Clock,SoftwareQueueMs,HardwareQueueMs,ExecutionMs,Adapter,Node,Engine,Type,SubmittingTID");
                    foreach (var p in packets)
                    {
                        if (!p.SoftwareSubmitTime.HasValue || !p.ExecutionStartTime.HasValue || !p.ExecutionCompleteTime.HasValue || p.ExecutionStartTime.IsPartial || p.ExecutionCompleteTime.IsPartial) continue;
                        writer.WriteLine(string.Join(",", new object[] {
                            p.SoftwareSubmitTime.Value.RawValue, p.HardwareSubmitTime.Value.RawValue,
                            p.ExecutionStartTime.Value.RawValue, p.ExecutionCompleteTime.Value.RawValue, p.ExecutionStartTime.Context.ClockType,
                            Ms(p.SoftwareQueueDuration), Ms(p.HardwareQueueDuration), Ms(p.ExecutionDuration),
                            p.AdapterId, p.NodeId, p.NodeEngineId, p.Type, p.SubmittingThread == null ? "" : p.SubmittingThread.Id.ToString() }));
                    }
                }
                var threads = selected.GroupBy(a => a.Thread.Id).Select(g => new {
                    tid = g.Key, name = g.First().Thread.Name, slices = g.Count(),
                    running_ms = g.Sum(a => Ms(a.Duration) ?? 0),
                    ready_before_ms = g.Sum(a => Ms(a.ReadyDuration) ?? 0),
                    waiting_before_ms = g.Sum(a => Ms(a.WaitingDuration) ?? 0)
                }).OrderByDescending(x => x.running_ms).ToArray();
                var report = new {
                    trace_file = Path.GetFullPath(args[0]), pid, decoder_version = typeof(TraceProcessor).Assembly.GetName().Version.ToString(),
                    total_context_switches = cpu.ContextSwitches.Count, total_ready_events = cpu.ReadyThreadEvents.Count,
                    target_thread_activities = selected.Count, target_dma_packets = packets.Count,
                    total_dma_packets = allPackets.Count,
                    dma_process_groups = allPackets.GroupBy(p => p.SubmittingProcess == null ? -1 : p.SubmittingProcess.Id)
                        .Select(g => new { pid = g.Key, count = g.Count() }).OrderByDescending(g => g.count).Take(16).ToArray(),
                    threads,
                    validation = "Decoder output only; synthetic calibration, clock matching, boundary/loss checks and critical-path attribution required before bottleneck claims.",
                    limitations = new [] { "Thread waits overlap; do not sum them as frame savings.", "DMA packet durations overlap and are not automatically useful shader time.", "Waits before the trace boundary may extend outside it; CSV retains raw timestamps for clipping.", "Zero or missing GPU data is not proof of an idle GPU. total_dma_packets distinguishes a decoder/capture gap from PID attribution failure." }
                };
                var json = new JavaScriptSerializer { MaxJsonLength = 32 * 1024 * 1024 }.Serialize(report);
                File.WriteAllText(Path.Combine(args[2], "summary.json"), json);
                Console.WriteLine(json);
            }
            return 0;
        }
        catch (Exception e) { Console.Error.WriteLine(e.ToString()); return 1; }
    }
}
