using System;
using System.Diagnostics;
using System.IO;
using System.Reflection;

namespace SkuInstaller
{
    /// <summary>
    /// Creates a stable copy of the updater and the shortcuts that point at it.
    ///
    /// Like Arena's persistent uninstaller: the EXE the user downloaded may live
    /// in Downloads and get deleted. So we copy ourselves to a stable, user-
    /// writable spot (%LOCALAPPDATA%\SkuUpdater) and point the shortcuts there.
    /// Re-running that copy later is what does the Arena-style "update available"
    /// check.
    ///
    /// Shortcuts are created via the Windows Script Host COM object through late
    /// binding, so there's no COM reference / extra dependency.
    /// </summary>
    public static class Shortcut
    {
        public const string UpdaterDirName = "SkuEverUpdater";
        public const string UpdaterExeName = "SkuEverUpdater.exe";
        // Sku-Ever 1.6: a neutral name. "Updater" read like something other than
        // the installer the user had downloaded.
        public static string ShortcutName => Loc.Current == Lang.De
            ? "Sku-Ever installieren und aktualisieren.lnk"
            : "Sku-Ever install and update.lnk";

        /// <summary>Names used by earlier versions; removed when the new shortcut is made.</summary>
        private static readonly string[] OldShortcutNames =
            { "Sku-Ever Updater.lnk", "Sku-Ever installieren und aktualisieren.lnk", "Sku-Ever install and update.lnk" };

        /// <summary>Test hook for SkuSelfTest: a throwaway folder instead of %LOCALAPPDATA%.</summary>
        internal static string DirOverride;

        /// <summary>
        /// Test hook for SkuSelfTest: launcher shortcuts (the WoW Login Tool's) go to
        /// &lt;override&gt;\Desktop and &lt;override&gt;\Programs instead of the real
        /// desktop and Start menu, so a test never repoints the user's own shortcut.
        /// </summary>
        internal static string LauncherDirOverride;

        public static string PersistentDir => DirOverride ??
            Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                         UpdaterDirName);

        public static string PersistentExe => Path.Combine(PersistentDir, UpdaterExeName);

        /// <summary>
        /// Copies the running EXE to the stable location. Returns the stable path,
        /// or null on failure. No-op (returns the path) if we're already running
        /// from there.
        ///
        /// NEVER overwrites a NEWER copy. Downloaded exes live in Downloads for
        /// years, and running an old one used to overwrite the persistent copy
        /// unconditionally — which silently downgraded the "Sku Updater" shortcut
        /// to whatever build the user happened to double-click. With
        /// <see cref="SelfUpdater"/> keeping the persistent copy current, that
        /// would also undo a self-update on the next run from Downloads, and the
        /// two mechanisms would fight each other every time.
        /// </summary>
        public static string InstallPersistentCopy()
        {
            try
            {
                string source = Assembly.GetExecutingAssembly().Location;
                string dest = PersistentExe;

                if (string.Equals(source, dest, StringComparison.OrdinalIgnoreCase))
                    return dest;

                if (ExistingCopyIsNewer(dest, out string existingVersion))
                {
                    Logger.Info($"Persistent updater is {existingVersion}, newer than this exe — left in place.");
                    return dest;
                }

                Directory.CreateDirectory(PersistentDir);
                File.Copy(source, dest, overwrite: true);
                Logger.Info($"Persistent updater copied to: {dest}");
                return dest;
            }
            catch (Exception ex)
            {
                Logger.Warning($"Could not place persistent updater copy: {ex.Message}");
                return null;
            }
        }

        /// <summary>
        /// True when a copy already sits at <paramref name="dest"/> and reports a
        /// version above the running one. Anything unreadable counts as older, so
        /// a corrupt or version-less file gets replaced rather than becoming
        /// permanent.
        /// </summary>
        private static bool ExistingCopyIsNewer(string dest, out string existingVersion)
        {
            existingVersion = null;
            try
            {
                if (!File.Exists(dest)) return false;

                existingVersion = FileVersionInfo.GetVersionInfo(dest).FileVersion;
                if (string.IsNullOrEmpty(existingVersion)) return false;

                string running = Assembly.GetExecutingAssembly().GetName().Version?.ToString();
                if (string.IsNullOrEmpty(running)) return false;

                // Same integer-per-component rule as everywhere else in the
                // installer (AddonInstaller.CompareVersions).
                return AddonInstaller.CompareVersions(existingVersion, running) > 0;
            }
            catch (Exception ex)
            {
                Logger.Warning($"Could not read the version of {dest}: {ex.Message}");
                return false;
            }
        }

        /// <summary>
        /// Creates the desktop and/or Start-menu shortcut pointing at the stable
        /// updater copy. Falls back to the running EXE if the copy failed.
        /// </summary>
        public static void CreateShortcuts(bool desktop, bool startMenu)
        {
            string target = PersistentExe;
            if (!File.Exists(target))
                target = Assembly.GetExecutingAssembly().Location;

            if (desktop)
                TryCreate(Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory), target);

            if (startMenu)
                TryCreate(Environment.GetFolderPath(Environment.SpecialFolder.Programs), target);
        }

        private static void TryCreate(string folder, string target)
        {
            try
            {
                if (string.IsNullOrEmpty(folder)) return;
                Directory.CreateDirectory(folder);
                string lnkPath = Path.Combine(folder, ShortcutName);

                Type shellType = Type.GetTypeFromProgID("WScript.Shell");
                dynamic shell = Activator.CreateInstance(shellType);
                dynamic sc = shell.CreateShortcut(lnkPath);
                sc.TargetPath = target;
                sc.WorkingDirectory = Path.GetDirectoryName(target);
                sc.Description = "Install or update the Sku screen-reader addon";
                sc.Save();

                Logger.Info($"Created shortcut: {lnkPath}");

                // Only shortcuts with one of our own earlier names that point at
                // our own updater copy are removed.
                foreach (var old in OldShortcutNames)
                {
                    string oldPath = Path.Combine(folder, old);
                    if (string.Equals(oldPath, lnkPath, StringComparison.OrdinalIgnoreCase) || !File.Exists(oldPath)) continue;
                    try
                    {
                        dynamic oldSc = shell.CreateShortcut(oldPath);
                        string oldTarget = oldSc.TargetPath;
                        if (string.Equals(oldTarget, target, StringComparison.OrdinalIgnoreCase))
                        {
                            File.Delete(oldPath);
                            Logger.Info($"Removed old shortcut: {oldPath}");
                        }
                    }
                    catch (Exception ex) { Logger.Warning($"Could not remove old shortcut {oldPath}: {ex.Message}"); }
                }
            }
            catch (Exception ex)
            {
                Logger.Warning($"Could not create shortcut in {folder}: {ex.Message}");
            }
        }

        /// <summary>
        /// Creates a general-purpose .lnk (with optional arguments/working dir) on
        /// the desktop and/or in the Start menu. Used for the WoW Login Tool
        /// launcher (target = AutoHotkeyV2.exe, arguments = v2\START.ahk). Each failure
        /// is logged but non-fatal.
        /// </summary>
        public static void CreateLauncher(string lnkName, string target, string arguments,
                                          string workingDir, string description,
                                          bool desktop, bool startMenu)
        {
            string over = LauncherDirOverride;
            if (desktop)
                TryCreateLauncher(over != null ? Path.Combine(over, "Desktop")
                                               : Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory),
                                  lnkName, target, arguments, workingDir, description);
            if (startMenu)
                TryCreateLauncher(over != null ? Path.Combine(over, "Programs")
                                               : Environment.GetFolderPath(Environment.SpecialFolder.Programs),
                                  lnkName, target, arguments, workingDir, description);
        }

        private static void TryCreateLauncher(string folder, string lnkName, string target,
                                              string arguments, string workingDir, string description)
        {
            try
            {
                if (string.IsNullOrEmpty(folder)) return;
                Directory.CreateDirectory(folder);
                string lnkPath = Path.Combine(folder, lnkName);

                Type shellType = Type.GetTypeFromProgID("WScript.Shell");
                dynamic shell = Activator.CreateInstance(shellType);
                dynamic sc = shell.CreateShortcut(lnkPath);
                sc.TargetPath = target;
                if (!string.IsNullOrEmpty(arguments)) sc.Arguments = arguments;
                sc.WorkingDirectory = workingDir ?? Path.GetDirectoryName(target);
                if (!string.IsNullOrEmpty(description)) sc.Description = description;
                sc.Save();

                Logger.Info($"Created launcher shortcut: {lnkPath}");
            }
            catch (Exception ex)
            {
                Logger.Warning($"Could not create launcher shortcut in {folder}: {ex.Message}");
            }
        }
    }
}
