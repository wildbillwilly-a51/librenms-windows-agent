using System;
using System.IO;

namespace LibreNMS.WindowsAgent.Core
{
    /// <summary>
    /// Appends to the agent log with a size cap. When the log reaches
    /// <see cref="MaxBytes"/> it is renamed to "&lt;name&gt;.1" (replacing any older
    /// copy), so disk use stays at roughly twice the cap. Logging never throws:
    /// a full or unwritable disk must not stop collection or the listener.
    /// </summary>
    public sealed class FileAgentLogger : IAgentLogger
    {
        public const long DefaultMaxBytes = 10L * 1024 * 1024;

        private readonly string _path;
        private readonly LogLevel _level;
        private readonly long _maxBytes;
        private readonly object _lock = new object();

        public FileAgentLogger(LoggingConfig config)
            : this(config?.Path, config?.Level, DefaultMaxBytes)
        {
        }

        public FileAgentLogger(string path, string level, long maxBytes)
        {
            _path = Environment.ExpandEnvironmentVariables(path ?? string.Empty);
            _level = ParseLevel(level);
            _maxBytes = maxBytes > 0 ? maxBytes : DefaultMaxBytes;
        }

        public string Path => _path;

        public long MaxBytes => _maxBytes;

        public void Debug(string message)
        {
            Write(LogLevel.Debug, message);
        }

        public void Info(string message)
        {
            Write(LogLevel.Info, message);
        }

        public void Warn(string message)
        {
            Write(LogLevel.Warn, message);
        }

        public void Error(string message, Exception exception = null)
        {
            Write(LogLevel.Error, exception == null ? message : $"{message} {exception}");
        }

        private void Write(LogLevel level, string message)
        {
            if (level < _level || string.IsNullOrWhiteSpace(_path))
            {
                return;
            }

            try
            {
                var line = $"{DateTimeOffset.UtcNow:O} [{level.ToString().ToUpperInvariant()}] {message}{Environment.NewLine}";

                lock (_lock)
                {
                    var directory = System.IO.Path.GetDirectoryName(_path);
                    if (!string.IsNullOrWhiteSpace(directory))
                    {
                        Directory.CreateDirectory(directory);
                    }

                    RollIfNeeded();
                    File.AppendAllText(_path, line);
                }
            }
            catch
            {
                // Deliberately swallowed: see class summary.
            }
        }

        private void RollIfNeeded()
        {
            var info = new FileInfo(_path);
            if (!info.Exists || info.Length < _maxBytes)
            {
                return;
            }

            var previous = _path + ".1";
            if (File.Exists(previous))
            {
                File.Delete(previous);
            }

            File.Move(_path, previous);
        }

        private static LogLevel ParseLevel(string value)
        {
            if (Enum.TryParse(value ?? string.Empty, true, out LogLevel level))
            {
                return level;
            }

            return LogLevel.Info;
        }

        private enum LogLevel
        {
            Debug = 0,
            Info = 1,
            Warn = 2,
            Error = 3
        }
    }
}
