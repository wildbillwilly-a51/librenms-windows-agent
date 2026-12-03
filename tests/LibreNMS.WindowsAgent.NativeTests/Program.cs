using System;
using System.Collections.Concurrent;
using System.Diagnostics;
using System.IO;
using System.Net;
using System.Net.Sockets;
using System.Reflection;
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
            public void Debug(string message) { }
            public void Info(string message) { }
            public void Warn(string message) { Warnings.Enqueue(message); }
            public void Error(string message, Exception exception = null) { Errors.Enqueue(message); }
        }
    }
}
