using System;
using System.Diagnostics;
using System.ServiceProcess;
using System.Threading;
using System.Threading.Tasks;
using LibreNMS.WindowsAgent.Core;

namespace LibreNMS.WindowsAgent.Service
{
    internal sealed class AgentWindowsService : ServiceBase
    {
        private static readonly TimeSpan WatchdogInterval = TimeSpan.FromSeconds(15);
        private static readonly TimeSpan ForcedExitGrace = TimeSpan.FromSeconds(30);

        private readonly string _configPath;
        private const int StateRunning = 0;
        private const int StateStopping = 1;
        private const int StateTerminating = 2;

        private readonly ManualResetEvent _stopping = new ManualResetEvent(false);
        private int _state = StateRunning;
        private CancellationTokenSource _cts;
        private Task _serverTask;
        private FileAgentLogger _logger;
        private AgentHealth _health;

        public AgentWindowsService(string configPath)
        {
            _configPath = configPath;
            ServiceName = Program.ServiceName;
            CanStop = true;
            CanShutdown = true;
        }

        protected override void OnStart(string[] args)
        {
            try
            {
                RequestAdditionalTime(60000);
                StartServer(DateTime.UtcNow);
            }
            catch
            {
                // ERROR_EXCEPTION_IN_SERVICE. ServiceBase otherwise reports a
                // normal zero exit for an OnStart exception with this net462 target.
                ExitCode = 1064;
                throw;
            }
        }

        private void StartServer(DateTime enteredUtc)
        {
            var config = ConfigLoader.Load(_configPath);
            var configLoadedUtc = DateTime.UtcNow;
            _logger = new FileAgentLogger(config.Logging);
            DateTime processStartedUtc;
            using (var process = Process.GetCurrentProcess())
            {
                processStartedUtc = process.StartTime.ToUniversalTime();
            }
            _logger.Info($"Service startup: process_started_utc={processStartedUtc:o} onstart_entered_utc={enteredUtc:o} config_loaded_utc={configLoadedUtc:o}.");

            try
            {
                ChildProcessJob.AttachCurrentProcess();
            }
            catch (Exception ex)
            {
                // Not fatal: collection still works; only orphan cleanup on exit is lost.
                _logger.Warn($"Could not place the service in a child-process job; helper processes may outlive a restart. {ex.Message}");
            }

            _health = new AgentHealth();
            _cts = new CancellationTokenSource();
            var host = AgentHost.Create(config, _configPath, _logger, _health);
            _serverTask = host.RunAsync(_cts.Token);
            if (_serverTask.IsCompleted)
            {
                _serverTask.GetAwaiter().GetResult();
            }

            var listenerReadyUtc = DateTime.UtcNow;
            var threshold = AgentWatchdog.EffectiveThreshold(config.Listener);
            // A dedicated thread, not the thread pool: hung collector work must not be
            // able to starve the component that detects it.
            new Thread(() => WatchdogLoop(threshold)) { IsBackground = true, Name = "AgentWatchdog" }.Start();

            _logger.Info(threshold > TimeSpan.Zero
                ? $"Service started. Watchdog restarts the service if no snapshot completes within {(long)threshold.TotalSeconds}s."
                : "Service started. Watchdog disabled by listener.watchdogSeconds = 0.");
            _logger.Info($"Service startup complete: process_started_utc={processStartedUtc:o} onstart_entered_utc={enteredUtc:o} config_loaded_utc={configLoadedUtc:o} listener_ready_utc={listenerReadyUtc:o}.");
        }

        protected override void OnStop()
        {
            StopServer();
        }

        protected override void OnShutdown()
        {
            StopServer();
        }

        private void WatchdogLoop(TimeSpan threshold)
        {
            while (!_stopping.WaitOne(WatchdogInterval))
            {
                var listenerEnded = _serverTask != null && _serverTask.IsCompleted;
                var reason = AgentWatchdog.Evaluate(
                    _health.TimeSinceLastSnapshot,
                    threshold,
                    listenerEnded,
                    _health.CurrentCollector,
                    _health.StuckCollectorAge,
                    _health.StuckCollector);
                if (reason == null)
                {
                    continue;
                }

                // Only one of "service stop" and "watchdog exit" may win.
                if (Interlocked.CompareExchange(ref _state, StateTerminating, StateRunning) != StateRunning)
                {
                    return;
                }

                TerminateForRestart(reason);
                return;
            }
        }

        private void TerminateForRestart(string reason)
        {
            // Arm the backstop first: logging or Environment.Exit could block on a hung
            // disk or a stuck finalizer, and recovery must not depend on either.
            new Thread(() =>
            {
                Thread.Sleep(ForcedExitGrace);
                Environment.FailFast("LibreNMS Windows Agent watchdog: " + reason);
            }) { IsBackground = true }.Start();

            _logger.Error($"Watchdog: {reason}. Exiting so Windows service recovery restarts the agent.");

            // Exiting without reporting SERVICE_STOPPED is what makes the Service Control
            // Manager log event 7031 and apply the MSI-configured restart action.
            Environment.Exit(1);
        }

        private void StopServer()
        {
            if (Interlocked.CompareExchange(ref _state, StateStopping, StateRunning) == StateTerminating)
            {
                // The watchdog is already exiting the process for a restart.
                return;
            }

            _stopping.Set();
            try
            {
                _logger?.Info("Service stopping.");
                _cts?.Cancel();
                _serverTask?.Wait(TimeSpan.FromSeconds(10));
            }
            catch (Exception ex)
            {
                _logger?.Error("Service stop failed.", ex);
            }
            finally
            {
                _cts?.Dispose();
                _logger?.Info("Service stopped.");
            }
        }
    }
}
