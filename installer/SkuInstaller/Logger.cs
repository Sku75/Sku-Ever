using System;
using System.Collections.Generic;
using System.IO;

namespace SkuInstaller
{
    /// <summary>
    /// Buffered logger. Every run writes its lines to the updater folder
    /// (<see cref="RunLogPath"/>); a Desktop copy is made only when a run
    /// reports a failure, so clean runs don't litter the Desktop.
    /// </summary>
    public static class Logger
    {
        private static readonly List<string> _lines = new List<string>();

        /// <summary>Test hook for SkuSelfTest: a throwaway folder instead of the Desktop.</summary>
        internal static string DesktopOverride;

        private const string LogFileName = "Sku-Ever-Installer.log";

        /// <summary>Where every run leaves its log: next to the persistent updater.</summary>
        public static string RunLogPath => Path.Combine(Shortcut.PersistentDir, LogFileName);

        private static string DesktopLogPath => Path.Combine(
            DesktopOverride ?? Environment.GetFolderPath(Environment.SpecialFolder.Desktop), LogFileName);

        /// <summary>
        /// Writes this run's log to <see cref="RunLogPath"/>, replacing the previous
        /// run's. Every run, success or not, so "what did the installer do last
        /// time" always has an answer. Returns the path, or null if it could not
        /// be written.
        /// </summary>
        public static string SaveRunLog() => WriteTo(RunLogPath);

        /// <summary>
        /// End of an install run: the log always goes to the updater folder; a
        /// copy goes to the Desktop only when the summary reports a failure (not
        /// for mere warnings such as "not running as administrator"). Returns the
        /// Desktop path when a copy was made, else null.
        /// </summary>
        public static string FinishRun(bool failed)
        {
            SaveRunLog();
            return failed ? WriteTo(DesktopLogPath) : null;
        }

        private static string WriteTo(string path)
        {
            try
            {
                Directory.CreateDirectory(Path.GetDirectoryName(path));
                string[] snapshot;
                lock (_lines) snapshot = _lines.ToArray();
                File.WriteAllLines(path, snapshot);
                return path;
            }
            catch
            {
                return null;
            }
        }

        public static string LastLine { get; private set; } = "";

        /// <summary>A copy of the lines so far (SkuSelfTest).</summary>
        internal static string[] Lines { get { lock (_lines) return _lines.ToArray(); } }

        public static void Info(string msg) => Add("INFO", msg);
        public static void Warning(string msg) => Add("WARN", msg);

        public static void Error(string msg, Exception ex = null)
        {
            Add("ERROR", ex == null ? msg : $"{msg}: {ex.Message}\n{ex.StackTrace}");
        }

        private static void Add(string level, string msg)
        {
            // No Date.now in WoW Lua land, but this is plain C# — timestamp freely.
            string line = $"[{DateTime.Now:HH:mm:ss}] {level}: {msg}";
            lock (_lines) _lines.Add(line);
            LastLine = $"{level}: {msg}";
        }
    }
}
