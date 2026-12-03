using System;
using System.Diagnostics;
using System.Threading;
using System.Threading.Tasks;

namespace LibreNMS.WindowsAgent.Core
{
    /// <summary>
    /// Shared liveness state read by the service watchdog. Times are monotonic
    /// (Stopwatch ticks), so wall-clock adjustments cannot hide or fake a stall.
    /// </summary>
    public sealed class AgentHealth
    {
        private long _lastSnapshotTimestamp;
        private string _currentCollector = string.Empty;
        private StuckRun _stuck;

        public AgentHealth()
        {
            // The watchdog clock starts at service start: a first snapshot that never
            // completes is treated the same as a later stall.
            _lastSnapshotTimestamp = Stopwatch.GetTimestamp();
        }

        public void MarkSnapshotPublished()
        {
            Interlocked.Exchange(ref _lastSnapshotTimestamp, Stopwatch.GetTimestamp());
        }

        public TimeSpan TimeSinceLastSnapshot
        {
            get
            {
                var elapsed = Stopwatch.GetTimestamp() - Interlocked.Read(ref _lastSnapshotTimestamp);
                return TimeSpan.FromSeconds(Math.Max(0, elapsed) / (double)Stopwatch.Frequency);
            }
        }

        public string CurrentCollector
        {
            get { return Volatile.Read(ref _currentCollector); }
            set { Volatile.Write(ref _currentCollector, value ?? string.Empty); }
        }

        /// <summary>
        /// Records the oldest collector run that timed out but has not finished.
        /// Snapshots keep publishing around it, so the snapshot age alone would not
        /// show that work is stuck in the background.
        /// </summary>
        public void SetStuckCollector(string name, long startedTimestamp, Task run)
        {
            // One immutable record swapped atomically, so name, start and task always match.
            Volatile.Write(ref _stuck, run == null ? null : new StuckRun(name ?? string.Empty, startedTimestamp, run));
        }

        public void ClearStuckCollector()
        {
            Volatile.Write(ref _stuck, null);
        }

        // Both properties re-check the task, so a run that finishes between
        // collections stops counting as stuck immediately.
        public string StuckCollector
        {
            get
            {
                var stuck = Volatile.Read(ref _stuck);
                return stuck != null && !stuck.Run.IsCompleted ? stuck.Name : string.Empty;
            }
        }

        public TimeSpan StuckCollectorAge
        {
            get
            {
                var stuck = Volatile.Read(ref _stuck);
                if (stuck == null || stuck.Run.IsCompleted)
                {
                    return TimeSpan.Zero;
                }

                var elapsed = Stopwatch.GetTimestamp() - stuck.StartedTimestamp;
                return TimeSpan.FromSeconds(Math.Max(0, elapsed) / (double)Stopwatch.Frequency);
            }
        }

        private sealed class StuckRun
        {
            public StuckRun(string name, long startedTimestamp, Task run)
            {
                Name = name;
                StartedTimestamp = startedTimestamp;
                Run = run;
            }

            public string Name { get; }

            public long StartedTimestamp { get; }

            public Task Run { get; }
        }
    }

    public static class AgentWatchdog
    {
        public const int DefaultSeconds = 900;

        /// <summary>
        /// Returns the stall limit, or TimeSpan.Zero when the watchdog is disabled
        /// (listener.watchdogSeconds = 0). The limit is never shorter than three
        /// cache-refresh intervals so a customized slow refresh cannot trip it.
        /// </summary>
        public static TimeSpan EffectiveThreshold(ListenerConfig listener)
        {
            if (listener == null)
            {
                return TimeSpan.FromSeconds(DefaultSeconds);
            }

            if (listener.WatchdogSeconds == 0)
            {
                return TimeSpan.Zero;
            }

            var configured = listener.WatchdogSeconds < 0 ? DefaultSeconds : listener.WatchdogSeconds;
            var floor = (long)Math.Max(0, listener.CacheRefreshSeconds) * 3;
            return TimeSpan.FromSeconds(Math.Max(configured, floor));
        }

        /// <summary>Returns a restart reason, or null while the agent is healthy.</summary>
        public static string Evaluate(TimeSpan sinceLastSnapshot, TimeSpan threshold, bool listenerEnded, string currentCollector)
        {
            return Evaluate(sinceLastSnapshot, threshold, listenerEnded, currentCollector, TimeSpan.Zero, null);
        }

        /// <summary>Returns a restart reason, or null while the agent is healthy.</summary>
        public static string Evaluate(
            TimeSpan sinceLastSnapshot,
            TimeSpan threshold,
            bool listenerEnded,
            string currentCollector,
            TimeSpan stuckCollectorAge,
            string stuckCollector)
        {
            if (listenerEnded)
            {
                return "the TCP listener stopped unexpectedly";
            }

            if (threshold > TimeSpan.Zero && stuckCollectorAge >= threshold)
            {
                var stuck = string.IsNullOrWhiteSpace(stuckCollector) ? "unknown" : stuckCollector;
                return $"collector {stuck} timed out and has still not finished after {(long)stuckCollectorAge.TotalSeconds}s (limit {(long)threshold.TotalSeconds}s)";
            }

            if (threshold > TimeSpan.Zero && sinceLastSnapshot >= threshold)
            {
                var collector = string.IsNullOrWhiteSpace(currentCollector) ? "none" : currentCollector;
                return $"no collector snapshot completed for {(long)sinceLastSnapshot.TotalSeconds}s (limit {(long)threshold.TotalSeconds}s); collector running: {collector}";
            }

            return null;
        }
    }
}
