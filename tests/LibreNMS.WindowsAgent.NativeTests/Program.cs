using System;
using System.Collections.Concurrent;
using System.Diagnostics;
using System.IO;
using System.Net;
using System.Net.Sockets;
using System.Net.NetworkInformation;
using System.Reflection;
using System.Collections.Generic;
using System.Linq;
using System.Security.Cryptography;
using System.Threading;
using System.Threading.Tasks;
using LibreNMS.WindowsAgent.Core;

namespace LibreNMS.WindowsAgent.NativeTests
{
    internal static class Program
    {
        private static int Main(string[] args)
        {
            try
            {
                if (Environment.OSVersion.Platform != PlatformID.Win32NT)
                    throw new PlatformNotSupportedException("These checks require Windows .NET Framework; use the portable suite on other platforms.");
                if (args.Length > 0 && args[0] == "--child")
                {
                    Thread.Sleep(TimeSpan.FromMinutes(2));
                    return 0;
                }
                if (args.Length > 0 && args[0] == "--job-host")
                {
                    // Invoke the shipped service implementation, not a copy of its P/Invoke.
                    var type = Assembly.Load("LibreNMS.WindowsAgent.Service")
                        .GetType("LibreNMS.WindowsAgent.Service.ChildProcessJob", true);
                    type.GetMethod("AttachCurrentProcess").Invoke(null, null);
                    using (var child = StartSelf("--child"))
                    {
                        Console.WriteLine(child.Id);
                        Console.Out.Flush();
                        Thread.Sleep(TimeSpan.FromMinutes(2));
                    }
                    return 0;
                }
                if (args.Length > 0 && (args[0] == "--package-reliability" || args[0] == "--package-write-probe"))
                {
                    if (args.Length != 3) throw new ArgumentException("Supply the MSI-extracted Core and Service SHA256 hashes.");
                    CheckRuntimeAsset(typeof(AgentServer).Assembly, args[1]);
                    CheckRuntimeAsset(Assembly.Load("LibreNMS.WindowsAgent.Service"), args[2]);
                    CheckChildJob();
                    Console.WriteLine("PASS exact-package child job cleanup");
                    if (args[0] == "--package-write-probe") CheckExternalWriter();
                    else CheckBackpressure();
                    return 0;
                }
                CheckChildJob();
                Console.WriteLine("PASS actual service child job terminates a running child on host exit");
                CheckSocketWriter(false);
                Console.WriteLine("PASS actual Framework socket writer serves a complete response");
                CheckSocketWriter(true);
                Console.WriteLine("PASS actual Framework deadline closes a real socket and completes its writer");
                Console.WriteLine("3 native Windows checks passed; no service install or elevation.");
                return 0;
            }
            catch (Exception error)
            {
                Console.Error.WriteLine(error);
                return 1;
            }
        }

        private static Process StartSelf(string arguments)
        {
            return Process.Start(new ProcessStartInfo(Assembly.GetExecutingAssembly().Location, arguments)
            {
                UseShellExecute = false, CreateNoWindow = true,
                RedirectStandardOutput = true, RedirectStandardError = true
            });
        }

        private static void CheckRuntimeAsset(Assembly assembly, string expectedHash)
        {
            var path = Path.GetFullPath(assembly.Location);
            var testDirectory = Path.GetDirectoryName(Assembly.GetExecutingAssembly().Location);
            if (!string.Equals(Path.GetDirectoryName(path), testDirectory, StringComparison.OrdinalIgnoreCase))
                throw new InvalidOperationException("Runtime assembly loaded outside the staged MSI directory: " + path);
            string hash;
            using (var sha = SHA256.Create())
            using (var file = File.OpenRead(path)) hash = BitConverter.ToString(sha.ComputeHash(file)).Replace("-", "").ToLowerInvariant();
            if (!string.Equals(hash, expectedHash, StringComparison.OrdinalIgnoreCase))
                throw new InvalidOperationException("Runtime assembly differs from the pinned package: " + path);
            Console.WriteLine("LOADED " + path + " SHA256=" + hash);
        }

        private static void CheckExternalWriter()
        {
            var config = new AgentConfig();
            var log = new CaptureLogger();
            var server = new AgentServer(config,
                () => new AgentContext(config, "agent.json", DateTimeOffset.UtcNow, "agent.example.test"),
                new CollectorRunner(new IAgentCollector[0], log), new CheckmkRenderer(), log);
            typeof(AgentServer).GetField("_cachedOutput", BindingFlags.Instance | BindingFlags.NonPublic).SetValue(server, new string('x', 16 * 1024 * 1024));
            var listener = new TcpListener(IPAddress.Any, 6556);
            listener.Server.SendBufferSize = 0;
            listener.Start();
            try
            {
                Console.WriteLine("WAITING_FOR_ONE"); Console.Out.Flush();
                using (var writer = listener.AcceptTcpClientAsync().GetAwaiter().GetResult())
                {
                    Console.WriteLine("ACCEPTED default_send_buffer=" + writer.SendBufferSize);
                    writer.SendBufferSize = 0;
                    Console.WriteLine("APPLIED send_buffer=" + writer.SendBufferSize); Console.Out.Flush();
                    var elapsed = Stopwatch.StartNew();
                    var task = (Task)typeof(AgentServer).GetMethod("HandleClientAsync", BindingFlags.Instance | BindingFlags.NonPublic).Invoke(server, new object[] { writer, CancellationToken.None });
                    if (!task.Wait(TimeSpan.FromSeconds(45))) throw new InvalidOperationException("Explicit zero-buffer writer did not complete within its deadline.");
                    Console.WriteLine("ELAPSED " + elapsed.ElapsedMilliseconds + "ms");
                    Console.WriteLine("INFO " + string.Join("; ", log.Messages));
                    Console.WriteLine("WARN " + string.Join("; ", log.Warnings));
                    Console.WriteLine("ERROR " + string.Join("; ", log.Errors));
                    if (log.Warnings.Count != 1 || !log.Errors.IsEmpty) throw new InvalidOperationException("No genuine 30-second pending write was observed.");
                    Console.WriteLine("PASS actual handler interrupts an externally blocked, zero-buffer socket write");
                }
            }
            finally { listener.Stop(); }
        }

        // Sixteen external, non-reading clients create real Windows TCP backpressure.
        // Exercise the shipped accept loop, slot semaphore and 30-second timer.
        // This component check complements installed-service VM fault testing.
        private static void CheckBackpressure()
        {
            var setup = Stopwatch.StartNew();
            ThreadPool.GetMinThreads(out var workers, out var completions);
            ThreadPool.GetAvailableThreads(out var availableWorkers, out var availableCompletions);
            Console.WriteLine("THREADPOOL min=" + workers + "/" + completions + " available=" + availableWorkers + "/" + availableCompletions);
            var config = new AgentConfig();
            config.Listener.Address = "0.0.0.0";
            config.Listener.Port = 6556;
            config.Listener.CacheRefreshSeconds = 240;
            config.Collectors.Enabled.Clear();
            var log = new CaptureLogger { DiagnosticClock = () => setup.ElapsedMilliseconds };
            AgentServer server = null;
            log.OnInfo = message =>
            {
                if (message.StartsWith("Listening on ", StringComparison.Ordinal))
                {
                    // Windows inherits this setting at listen time. Replace the
                    // fixture's still-empty listener before the shipped accept
                    // loop starts; no product assembly or method is changed.
                    var field = typeof(AgentServer).GetField("_listener", BindingFlags.Instance | BindingFlags.NonPublic);
                    var original = (TcpListener)field.GetValue(server);
                    var endpoint = (IPEndPoint)original.LocalEndpoint;
                    original.Stop();
                    var listener = new TcpListener(endpoint);
                    listener.Server.SendBufferSize = 0;
                    listener.Start();
                    field.SetValue(server, listener);
                    Console.WriteLine("FIXTURE zero send buffer configured before listen");
                }
            };
            Action<string> report = stage => { Console.WriteLine("FIXTURE_SETUP elapsed_ms=" + setup.ElapsedMilliseconds + " stage=" + stage); Console.Out.Flush(); };
            server = new AgentServer(config,
                () => { report("refresh_context"); return new AgentContext(config, "agent.json", DateTimeOffset.UtcNow, "agent.example.test"); },
                new CollectorRunner(new[] { new LargeCollector(report) }, log), new CheckmkRenderer(), log);

            using (var cancellation = new CancellationTokenSource())
            {
                var running = server.RunAsync(cancellation.Token);
                var stallStop = new ManualResetEvent(false);
                var stallThread = new Thread(() =>
                {
                    var last = setup.ElapsedMilliseconds;
                    while (!stallStop.WaitOne(50))
                    {
                        var now = setup.ElapsedMilliseconds;
                        if (now - last > 500) log.Diagnostic("STALL", "gap_ms=" + (now - last) + " gc=" + GC.CollectionCount(0) + "/" + GC.CollectionCount(1) + "/" + GC.CollectionCount(2));
                        last = now;
                    }
                }) { IsBackground = true, Name = "FixtureSchedulerProbe" };
                stallThread.Start();
                try
                {
                    Func<bool> published = () => log.Messages.Any(s => s.StartsWith("Refreshed collector cache", StringComparison.Ordinal));
                    try
                    {
                        // Setup includes cold Framework work and several large renders;
                        // this is separate from the shipped 30-second I/O deadline.
                        RequireUntil(published, 60000, "Initial large snapshot missed the 60-second setup gate.");
                    }
                    catch (InvalidOperationException)
                    {
                        // Keep a missed gate failed, but distinguish late from hung.
                        while (!published() && log.Errors.IsEmpty && setup.ElapsedMilliseconds < 180000) Thread.Sleep(100);
                        report("failed_gate_diagnostic published=" + published());
                        throw;
                    }
                    report("published gc0=" + GC.CollectionCount(0) + " gc1=" + GC.CollectionCount(1) + " gc2=" + GC.CollectionCount(2));
                    var slots = (SemaphoreSlim)typeof(AgentServer).GetField("_clientSlots", BindingFlags.Instance | BindingFlags.NonPublic).GetValue(server);
                    var payload = (string)typeof(AgentServer).GetField("_cachedOutput", BindingFlags.Instance | BindingFlags.NonPublic).GetValue(server);
                    using (var process = Process.GetCurrentProcess())
                    {
                        process.Refresh();
                        var handles = process.HandleCount;
                        var privateBytes = process.PrivateMemorySize64;
                        for (var cycle = 0; cycle < 2; cycle++)
                        {
                            var warningBaseline = log.Warnings.Count;
                            var servedBaseline = log.Messages.Count(s => s.StartsWith("Served connection", StringComparison.Ordinal));
                            report("cycle=" + (cycle + 1) + " waiting_for_16");
                            Console.WriteLine("WAITING_FOR_16 cycle=" + (cycle + 1)); Console.Out.Flush();
                            RequireUntil(() => slots.CurrentCount == 0, 60000, "Sixteen external clients were not admitted.");
                            Thread.Sleep(1000);
                            if (slots.CurrentCount != 0 || log.Warnings.Count != warningBaseline ||
                                log.Messages.Count(s => s.StartsWith("Served connection", StringComparison.Ordinal)) != servedBaseline)
                                throw new InvalidOperationException("All sixteen writers must remain pending before testing the extra connection.");
                            var rejectedBaseline = log.DebugMessages.Count;
                            report("cycle=" + (cycle + 1) + " slots_full");
                            Console.WriteLine("SLOTS_FULL cycle=" + (cycle + 1) + " utc=" + DateTime.UtcNow.ToString("o") + " elapsed_ms=" + setup.ElapsedMilliseconds); Console.Out.Flush();
                            var rejectionWait = Stopwatch.StartNew();
                            long nextSample = 0;
                            while (!log.DebugMessages.Skip(rejectedBaseline).Any(s => s.Contains("concurrent client limit")))
                            {
                                if (rejectionWait.ElapsedMilliseconds > 10000) throw new InvalidOperationException("No slot-limit rejection was logged.");
                                if (rejectionWait.ElapsedMilliseconds >= nextSample)
                                {
                                    var connections = IPGlobalProperties.GetIPGlobalProperties().GetActiveTcpConnections().Where(t => t.LocalEndPoint.Port == 6556).ToArray();
                                    Console.WriteLine("FIXTURE_TCP elapsed_ms=" + setup.ElapsedMilliseconds + " cycle=" + (cycle + 1) + " entries=" + string.Join(";", connections.Select(t => t.State + ":" + t.RemoteEndPoint)));
                                    Console.Out.Flush();
                                    nextSample = rejectionWait.ElapsedMilliseconds + 200;
                                }
                                Thread.Sleep(20);
                            }
                            report("cycle=" + (cycle + 1) + " limit_rejected");
                            if (slots.CurrentCount != 0 || log.Warnings.Count != warningBaseline || log.Messages.Count(m => m.StartsWith("Served connection", StringComparison.Ordinal)) != servedBaseline)
                                throw new InvalidOperationException("Rejection must occur while all sixteen writers are still pending.");
                            RequireUntil(() => log.Warnings.Skip(warningBaseline).Count(s => s.StartsWith("Disconnected ", StringComparison.Ordinal) && s.Contains("after 30s without reading the full response.")) == 16,
                                45000, "All sixteen genuinely pending writes must hit the shipped 30-second deadline.");
                            RequireUntil(() => slots.CurrentCount == 16, 5000, "Client slots did not recover.");
                            Console.WriteLine("READY_FOR_NORMAL_READER cycle=" + (cycle + 1) + " bytes=" + System.Text.Encoding.UTF8.GetByteCount(payload)); Console.Out.Flush();
                            RequireUntil(() => log.Messages.Count(s => s.StartsWith("Served connection", StringComparison.Ordinal)) == servedBaseline + 1,
                                30000, "External normal reader did not complete after slot recovery.");
                            if (!log.Errors.IsEmpty) throw new InvalidOperationException("Unexpected server errors: " + string.Join("; ", log.Errors));
                            GC.Collect(); GC.WaitForPendingFinalizers(); Thread.Sleep(1000);
                            process.Refresh();
                            Console.WriteLine("CYCLE " + (cycle + 1) + " warnings=16 rejected=1 recovered_slots=" + slots.CurrentCount + " private_bytes=" + process.PrivateMemorySize64 + " handles=" + process.HandleCount);
                            if (process.HandleCount > handles + 64 || process.PrivateMemorySize64 > privateBytes + 1280L * 1024 * 1024)
                                throw new InvalidOperationException("Resources did not settle within the bounded test budget.");
                        }
                    }
                    Console.WriteLine("PASS exact-package sixteen stalled readers, seventeenth rejection, thirty-second deadlines and full recovery, twice");
                }
                finally
                {
                    Console.WriteLine("FIXTURE_TEARDOWN_BEGIN utc=" + DateTime.UtcNow.ToString("o") + " elapsed_ms=" + setup.ElapsedMilliseconds); Console.Out.Flush();
                    stallStop.Set(); stallThread.Join(1000); stallStop.Dispose();
                    Console.WriteLine("FIXTURE_ACCEPT_TASK completed=" + running.IsCompleted + " faulted=" + running.IsFaulted);
                    if (running.IsFaulted) Console.WriteLine(running.Exception);
                    Console.WriteLine(string.Join(Environment.NewLine, log.DiagnosticEntries));
                    Console.WriteLine("SERVER DEBUG " + string.Join("; ", log.DebugMessages));
                    Console.WriteLine("SERVER INFO " + string.Join("; ", log.Messages));
                    Console.WriteLine("SERVER WARN " + string.Join("; ", log.Warnings));
                    Console.WriteLine("SERVER ERROR " + string.Join("; ", log.Errors));
                    cancellation.Cancel();
                    if (!running.Wait(TimeSpan.FromSeconds(10))) throw new InvalidOperationException("Accept loop did not stop.");
                    Console.WriteLine("FIXTURE_LISTENER_STOPPED utc=" + DateTime.UtcNow.ToString("o") + " elapsed_ms=" + setup.ElapsedMilliseconds); Console.Out.Flush();
                }
            }
        }

        private static void RequireUntil(Func<bool> condition, int milliseconds, string message)
        {
            var deadline = Stopwatch.StartNew();
            while (!condition())
            {
                if (deadline.ElapsedMilliseconds > milliseconds) throw new InvalidOperationException(message);
                Thread.Sleep(20);
            }
        }

        private sealed class LargeCollector : IAgentCollector
        {
            private readonly Action<string> _report;
            public LargeCollector(Action<string> report) { _report = report; }
            public string Name => "native_backpressure";
            public Task<IReadOnlyList<AgentSection>> CollectAsync(AgentContext context, CancellationToken cancellationToken)
            {
                _report("large_collector_enter");
                var payload = new string('x', 16 * 1024 * 1024);
                _report("large_collector_allocated");
                return Task.FromResult<IReadOnlyList<AgentSection>>(new[] { new AgentSection("native_backpressure", new[] { payload }) });
            }
        }

        private static void CheckChildJob()
        {
            Process child = null;
            using (var host = StartSelf("--job-host"))
            {
                try
                {
                    var line = host.StandardOutput.ReadLineAsync();
                    if (!line.Wait(TimeSpan.FromSeconds(10)) || !int.TryParse(line.Result, out var childId))
                        throw new InvalidOperationException("Job host did not start its child: " + (host.HasExited ? host.StandardError.ReadToEnd() : "timeout"));
                    child = Process.GetProcessById(childId);
                    if (child.HasExited) throw new InvalidOperationException("Child exited before the host was killed.");
                    host.Kill();
                    if (!host.WaitForExit(5000) || !child.WaitForExit(5000))
                        throw new InvalidOperationException("Job child outlived its host.");
                }
                finally
                {
                    if (!host.HasExited) host.Kill();
                    if (child != null)
                    {
                        if (!child.HasExited) child.Kill();
                        child.Dispose();
                    }
                }
            }
        }

        private static void CheckSocketWriter(bool deadline)
        {
            var config = new AgentConfig();
            var log = new CaptureLogger();
            var server = new AgentServer(config,
                () => new AgentContext(config, "agent.json", DateTimeOffset.UtcNow, "agent.example.test"),
                new CollectorRunner(new IAgentCollector[0], log), new CheckmkRenderer(), log);
            var payload = new string('x', 4 * 1024 * 1024);
            typeof(AgentServer).GetField("_cachedOutput", BindingFlags.Instance | BindingFlags.NonPublic).SetValue(server, payload);
            // Windows can buffer a large loopback response without waiting for a reader.
            // Force an immediate deadline to exercise actual Framework socket closure;
            // this does not certify a sustained 30-second backpressure scenario.
            server.ClientWriteTimeout = deadline ? TimeSpan.Zero : TimeSpan.FromSeconds(10);
            for (var attempt = 0; attempt < (deadline ? 5 : 1); attempt++)
            {
                var listener = new TcpListener(IPAddress.Loopback, 0);
                listener.Start();
                try
                {
                    using (var reader = new TcpClient())
                    {
                        reader.ReceiveBufferSize = 1024;
                        reader.ReceiveTimeout = 10000;
                        reader.Connect(IPAddress.Loopback, ((IPEndPoint)listener.LocalEndpoint).Port);
                        using (var writer = listener.AcceptTcpClient())
                        {
                            writer.SendBufferSize = 1024;
                            var task = (Task)typeof(AgentServer).GetMethod("HandleClientAsync", BindingFlags.Instance | BindingFlags.NonPublic)
                                .Invoke(server, new object[] { writer, CancellationToken.None });
                            if (!deadline)
                            {
                                long received = 0;
                                var bytes = new byte[65536];
                                using (var stream = reader.GetStream())
                                {
                                    int count;
                                    while ((count = stream.Read(bytes, 0, bytes.Length)) != 0) received += count;
                                }
                                if (received != payload.Length) throw new InvalidOperationException("Framework response was truncated.");
                            }
                            if (!task.Wait(TimeSpan.FromSeconds(5)))
                                throw new InvalidOperationException("Framework socket writer did not finish after the deadline.");
                            if (!log.Errors.IsEmpty) throw new InvalidOperationException("Unexpected writer error: " + string.Join("; ", log.Errors));
                            if (!deadline) return;
                            foreach (var warning in log.Warnings)
                                if (warning.StartsWith("Disconnected ", StringComparison.Ordinal)
                                    && warning.EndsWith("without reading the full response.", StringComparison.Ordinal)) return;
                            // A zero deadline callback may race a buffered successful write.
                            // Only an observed timeout counts as coverage; five misses fail.
                        }
                    }
                }
                finally { listener.Stop(); }
            }
            throw new InvalidOperationException("No deadline was observed; the native failure path remains untested.");
        }

        private sealed class CaptureLogger : IAgentLogger
        {
            public readonly ConcurrentQueue<string> Warnings = new ConcurrentQueue<string>();
            public readonly ConcurrentQueue<string> Errors = new ConcurrentQueue<string>();
            public readonly ConcurrentQueue<string> DebugMessages = new ConcurrentQueue<string>();
            public readonly ConcurrentQueue<string> Messages = new ConcurrentQueue<string>();
            public Action<string> OnInfo;
            public Func<long> DiagnosticClock;
            public readonly ConcurrentQueue<string> DiagnosticEntries = new ConcurrentQueue<string>();
            public void Diagnostic(string kind, string message)
            {
                if (DiagnosticClock != null) DiagnosticEntries.Enqueue("FIXTURE_EVENT elapsed_ms=" + DiagnosticClock() + " kind=" + kind + " " + message);
            }
            public void Debug(string message) { DebugMessages.Enqueue(message); Diagnostic("DEBUG", message); }
            public void Info(string message) { Messages.Enqueue(message); Diagnostic("INFO", message); OnInfo?.Invoke(message); }
            public void Warn(string message) { Warnings.Enqueue(message); Diagnostic("WARN", message); }
            public void Error(string message, Exception exception = null) { var detail = message + (exception == null ? string.Empty : Environment.NewLine + exception); Errors.Enqueue(detail); Diagnostic("ERROR", detail); }
        }
    }
}
