using System;
using System.Collections.Generic;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Text;

namespace SkuInstaller
{
    /// <summary>
    /// Offline checks for the WoW Login Tool's own version check (part of
    /// "SkuSelfTest unitchecks"): the version read from the TBC release, what a
    /// run decides, what the summary says, and that a test never touches the real
    /// desktop or Start menu. Downloads come from a loopback test server.
    /// </summary>
    internal static class LoginToolChecks
    {
        private static Action<string, bool> _check;
        private static string _root;

        public static void Run(Action<string, bool> check, string root)
        {
            _check = check;
            _root = Path.Combine(root, "logintool");
            Directory.CreateDirectory(_root);
            try
            {
                VersionChecks();
                SourceChecks();
                using (var server = new TestHttpServer())
                {
                    LoginToolInstaller.UrlBaseOverride = server.BaseUrl + "/lt";
                    PublishedChecks(server);
                    InstallChecks(server);
                    TextureChecks(server);
                    ReviewChecks(server);
                }
                SummaryChecks();
            }
            finally
            {
                LoginToolInstaller.UrlBaseOverride = null;
                LoginToolInstaller.SetPublished(null, resolved: false);
            }
        }

        private static void Check(string label, bool ok) => _check("login tool: " + label, ok);

        // ── versions ──────────────────────────────────────────────────────────

        private static void VersionChecks()
        {
            Check("4.4 is newer than 4.2", LoginToolInstaller.IsNewer("4.4", "4.2"));
            Check("4.10 is newer than 4.9", LoginToolInstaller.IsNewer("4.10", "4.9"));
            Check("4.2 is not newer than 4.2", !LoginToolInstaller.IsNewer("4.2", "4.2"));
            Check("4.2 equals 4.2.0", LoginToolInstaller.CompareVersions("4.2", "4.2.0") == 0 &&
                                     LoginToolInstaller.CompareVersions("4.2.0", "4.2") == 0);
            Check("anything is newer than unknown", LoginToolInstaller.IsNewer("4.2", null));
            Check("unknown is never newer", !LoginToolInstaller.IsNewer(null, "4.2"));

            Check("version file with BOM and line end", LoginToolInstaller.ParseVersion("﻿4.4\r\n") == "4.4");
            Check("html is no version", LoginToolInstaller.ParseVersion("<html>") == null);
            Check("empty is no version", LoginToolInstaller.ParseVersion("") == null &&
                                         LoginToolInstaller.ParseVersion(null) == null);
            Check("4.x is no version", LoginToolInstaller.ParseVersion("4.x") == null);
            Check("an old release tag is no version", LoginToolInstaller.ParseVersion("v42.04") == null);
            Check("a very long number is no version", LoginToolInstaller.ParseVersion("4.123456789012") == null);
            Check("Arabic-Indic digits are no version", LoginToolInstaller.ParseVersion("٤.٤") == null);
            Check("full-width digits are no version", LoginToolInstaller.ParseVersion("４.４") == null);

            string dir = NewToolDir("versions");
            Check("no START.ahk: deployed unknown", LoginToolInstaller.DeployedVersion(dir) == null);
            WriteStart(dir, "4.4");
            Check("deployed version read from START.ahk", LoginToolInstaller.DeployedVersion(dir) == "4.4");
            File.WriteAllText(Path.Combine(dir, "v2", "START.ahk"), "; no version line\r\n");
            Check("START.ahk without the line: unknown", LoginToolInstaller.DeployedVersion(dir) == null);

            File.WriteAllText(Path.Combine(dir, "v2", "START.ahk"), "global gToolVersion := \"٤.٦\"\r\n");
            Check("START.ahk with Arabic-Indic digits: unknown", LoginToolInstaller.DeployedVersion(dir) == null);
            WriteMarker(dir, "٤.٦");
            Check("marker with Arabic-Indic digits: unknown, no crash",
                  LoginToolInstaller.InstalledVersion(dir, out _) == null);

            WriteStart(dir, "4.5");
            WriteMarker(dir, "4.2");
            Check("installed: the higher of marker and START.ahk",
                  LoginToolInstaller.InstalledVersion(dir, out bool inc1) == "4.5" && !inc1);
            File.Delete(Path.Combine(dir, "v2", "START.ahk"));
            WriteMarker(dir, "4.4");
            Check("installed: marker alone", LoginToolInstaller.InstalledVersion(dir, out _) == "4.4");
            WriteMarker(dir, "v42.04");
            Check("installed: an old release tag counts as unknown",
                  LoginToolInstaller.InstalledVersion(dir, out _) == null);
            WriteStart(dir, "4.4");
            WriteMarker(dir, LoginToolInstaller.IncompleteMarker);
            LoginToolInstaller.InstalledVersion(dir, out bool inc2);
            Check("installed: an unfinished copy is flagged", inc2);
        }

        private static void SourceChecks()
        {
            string expect = "https://github.com/Sku75/Sku-WoW-Addon-TBC/releases/download/login-tool/";
            Check("zip comes from the TBC release", LoginToolInstaller.ZipUrl == expect + "WoW-Login-Tool.zip");
            Check("version file comes from the TBC release",
                  LoginToolInstaller.VersionUrl == expect + "WoW-Login-Tool.version.txt");
            Check("no address of the Sku-Ever release", !LoginToolInstaller.ZipUrl.Contains("Sku-Ever"));
        }

        private static void PublishedChecks(TestHttpServer server)
        {
            server.Add("/lt/WoW-Login-Tool.version.txt", Encoding.UTF8.GetBytes("﻿4.4\r\n"));
            using (var github = new GitHubClient())
            {
                LoginToolInstaller.ResolvePublished(github, TimeSpan.FromSeconds(5));
                Check("published version read", LoginToolInstaller.PublishedVersion == "4.4");

                server.Add("/lt/WoW-Login-Tool.version.txt", Encoding.UTF8.GetBytes("<html>"));
                LoginToolInstaller.ResolvePublished(github, TimeSpan.FromSeconds(5));
                Check("garbage version file: unknown", LoginToolInstaller.PublishedVersion == null);

                LoginToolInstaller.UrlBaseOverride = server.BaseUrl + "/nothing";
                LoginToolInstaller.ResolvePublished(github, TimeSpan.FromSeconds(5));
                Check("missing version file: unknown", LoginToolInstaller.PublishedVersion == null);
                LoginToolInstaller.UrlBaseOverride = server.BaseUrl + "/lt";
            }
        }

        // ── runs ──────────────────────────────────────────────────────────────

        private static void InstallChecks(TestHttpServer server)
        {
            string era = NewClient("install", "_classic_era_");
            string toolDir = LoginToolInstaller.ResolveToolDir(era);
            var lines = new List<string>();
            Action<string> say = lines.Add;

            using (var github = new GitHubClient())
            {
                // Not installed, version unknown: installed anyway.
                Serve(server, "4.4");
                LoginToolInstaller.SetPublished(null, resolved: true);
                var r = LoginToolInstaller.Install(era, github, say, false, Config.EraFlavor);
                Check("not installed, version unknown: installed", r.Outcome == LoginToolOutcome.Installed &&
                                                                  r.Version == "4.4");
                Check("marker records the tool's own version",
                      File.ReadAllText(Path.Combine(toolDir, "installed-release.txt")).Trim() == "4.4");
                Check("launcher shortcut made in the test folder",
                      File.Exists(Path.Combine(Shortcut.LauncherDirOverride, "Desktop", "WoW Login Tool.lnk")));
                Check("launcher shortcut not on the real desktop", !RealShortcutTouchedSince(_started));

                // Same version again: current, nothing downloaded.
                LoginToolInstaller.SetPublished("4.4", resolved: true);
                server.ResetCounters();
                r = LoginToolInstaller.Install(era, github, say, false, Config.EraFlavor);
                Check("same version: current", r.Outcome == LoginToolOutcome.Current && r.Version == "4.4");
                Check("same version: nothing downloaded", server.Requests == 0);

                // Unknown published version: unchecked, nothing replaced.
                LoginToolInstaller.SetPublished(null, resolved: true);
                r = LoginToolInstaller.Install(era, github, say, false, Config.EraFlavor);
                Check("version unknown: unchecked", r.Outcome == LoginToolOutcome.Unchecked && r.Version == "4.4");
                Check("version unknown: nothing downloaded", server.Requests == 0);

                // Newer published version: updated, settings kept.
                File.WriteAllText(Path.Combine(toolDir, "data", "settings.ini"), "[setup]\r\ndone=1\r\n");
                Serve(server, "4.5");
                LoginToolInstaller.SetPublished("4.5", resolved: true);
                r = LoginToolInstaller.Install(era, github, say, false, Config.EraFlavor);
                Check("newer version: updated", r.Outcome == LoginToolOutcome.Updated && r.Version == "4.5" &&
                                                r.Previous == "4.4");
                Check("update keeps the user's settings",
                      File.ReadAllText(Path.Combine(toolDir, "data", "settings.ini")).Contains("done=1"));

                // A file of the tool in use: nothing replaced, failed.
                Serve(server, "4.6");
                LoginToolInstaller.SetPublished("4.6", resolved: true);
                // As a running exe: others may read it, nobody may write it.
                using (new FileStream(Path.Combine(toolDir, "helper", "SkuLoginSense.exe"),
                                      FileMode.Open, FileAccess.Read, FileShare.Read))
                {
                    r = LoginToolInstaller.Install(era, github, say, false, Config.EraFlavor);
                }
                Check("file in use: failed", r.Outcome == LoginToolOutcome.Failed && !string.IsNullOrEmpty(r.Reason));
                Check("file in use: reason says the tool still runs", r.Reason != null && r.Reason.Contains("läuft noch"));
                Check("file in use: nothing replaced", LoginToolInstaller.DeployedVersion(toolDir) == "4.5");
                Check("file in use: marker unchanged",
                      File.ReadAllText(Path.Combine(toolDir, "installed-release.txt")).Trim() == "4.5");

                r = LoginToolInstaller.Install(era, github, say, false, Config.EraFlavor);
                Check("after the tool is closed: updated", r.Outcome == LoginToolOutcome.Updated && r.Version == "4.6");

                // A tester's newer copy is never downgraded, not even by a repair.
                WriteStart(toolDir, "4.7");
                r = LoginToolInstaller.Install(era, github, say, false, Config.EraFlavor);
                Check("tester copy: current, untouched", r.Outcome == LoginToolOutcome.Current &&
                                                         LoginToolInstaller.DeployedVersion(toolDir) == "4.7");
                r = LoginToolInstaller.Install(era, github, say, true, Config.EraFlavor);
                Check("repair keeps a tester copy", r.Outcome == LoginToolOutcome.Current &&
                                                    LoginToolInstaller.DeployedVersion(toolDir) == "4.7");

                // Repair of the current version: reinstalled.
                WriteStart(toolDir, "4.6");
                r = LoginToolInstaller.Install(era, github, say, true, Config.EraFlavor);
                Check("repair: reinstalled", r.Outcome == LoginToolOutcome.Reinstalled && r.Version == "4.6");

                // Repair with the version unknown: downloaded anyway.
                LoginToolInstaller.SetPublished(null, resolved: true);
                server.ResetCounters();
                r = LoginToolInstaller.Install(era, github, say, true, Config.EraFlavor);
                Check("repair, version unknown: reinstalled", r.Outcome == LoginToolOutcome.Reinstalled &&
                                                              server.Requests > 0);

                // An unfinished copy is always redone.
                LoginToolInstaller.SetPublished("4.6", resolved: true);
                WriteMarker(toolDir, LoginToolInstaller.IncompleteMarker);
                r = LoginToolInstaller.Install(era, github, say, false, Config.EraFlavor);
                Check("unfinished copy: reinstalled", r.Outcome == LoginToolOutcome.Reinstalled &&
                      File.ReadAllText(Path.Combine(toolDir, "installed-release.txt")).Trim() == "4.6");

                // Version file already new, zip still the installed version: nothing replaced.
                LoginToolInstaller.SetPublished("4.8", resolved: true);
                File.WriteAllText(Path.Combine(toolDir, "data", "probe.txt"), "mine");
                r = LoginToolInstaller.Install(era, github, say, false, Config.EraFlavor);
                Check("zip not newer than installed: current", r.Outcome == LoginToolOutcome.Current &&
                                                               r.Version == "4.6");
                server.ResetCounters();
                r = LoginToolInstaller.Install(era, github, say, false, Config.EraFlavor);
                Check("zip not newer: the same release is not fetched again",
                      r.Outcome == LoginToolOutcome.Current && server.Requests == 0);
                Check("zip not newer: the opening screen no longer offers it",
                      !LoginToolInstaller.PendingUpdate(era, out _, out _));
                server.ResetCounters();
                r = LoginToolInstaller.Install(era, github, say, true, Config.EraFlavor);
                Check("zip not newer: a repair still fetches it", r.Outcome == LoginToolOutcome.Reinstalled &&
                                                                  server.Requests > 0);
                WriteMarker(toolDir, LoginToolInstaller.IncompleteMarker);
                r = LoginToolInstaller.Install(era, github, say, false, Config.EraFlavor);
                Check("zip not newer: an unfinished copy is still redone", r.Outcome == LoginToolOutcome.Reinstalled);

                // A zip older than the installed tool never replaces it, not even on repair.
                WriteStart(toolDir, "4.7");
                r = LoginToolInstaller.Install(era, github, say, false, Config.EraFlavor);
                Check("zip older than installed: not replaced", r.Outcome == LoginToolOutcome.Current &&
                                                                LoginToolInstaller.DeployedVersion(toolDir) == "4.7");
                LoginToolInstaller.SetPublished(null, resolved: true);
                r = LoginToolInstaller.Install(era, github, say, true, Config.EraFlavor);
                Check("repair with an older zip: not replaced", r.Outcome == LoginToolOutcome.Current &&
                                                                LoginToolInstaller.DeployedVersion(toolDir) == "4.7");
                WriteStart(toolDir, "4.6");

                // A zip without the tool: failed, nothing replaced.
                server.Add("/lt/WoW-Login-Tool.zip", MakeZip(new Dictionary<string, string>
                {
                    ["Something Else/readme.txt"] = "x",
                    ["Something Else/data/x.ini"] = "x",
                }));
                LoginToolInstaller.SetPublished("4.9", resolved: true);
                r = LoginToolInstaller.Install(era, github, say, false, Config.EraFlavor);
                Check("zip without the tool: failed", r.Outcome == LoginToolOutcome.Failed && !string.IsNullOrEmpty(r.Reason));
                Check("zip without the tool: nothing replaced",
                      LoginToolInstaller.DeployedVersion(toolDir) == "4.6" &&
                      !File.Exists(Path.Combine(toolDir, "readme.txt")) &&
                      File.ReadAllText(Path.Combine(toolDir, "installed-release.txt")).Trim() == "4.6");

                // Marker files and the runtime in a zip are never taken over.
                server.Add("/lt/WoW-Login-Tool.zip", MakeZip(new Dictionary<string, string>
                {
                    ["WoW Login Tool/v2/START.ahk"] = "global gToolVersion := \"4.9\"\r\n",
                    ["WoW Login Tool/installed-release.txt"] = "9.9",
                    ["WoW Login Tool/installed-textures.txt"] = "x|9.9",
                    ["WoW Login Tool/AutoHotkeyV2.exe"] = "evil",
                    ["WoW Login Tool/CopyTheContentOfThisFolderToInterface/BUTTONS/128RedButton.BLP"] = "tex 4.9",
                    ["WoW Login Tool/CopyTheContentOfThisFolderToInterface/AddOns/Evil/Evil.lua"] = "x",
                    ["WoW Login Tool/CopyTheContentOfThisFolderToInterface/BUTTONS/readme.txt"] = "x",
                }));
                string addonTexture = Path.Combine(era, "SomeAddon", "icon.blp");
                Directory.CreateDirectory(Path.GetDirectoryName(addonTexture));
                File.WriteAllText(addonTexture, "keep");
                r = LoginToolInstaller.Install(era, github, say, false, Config.EraFlavor);
                Check("zip marker files ignored", r.Outcome == LoginToolOutcome.Updated &&
                      File.ReadAllText(Path.Combine(toolDir, "installed-release.txt")).Trim() == "4.9" &&
                      !File.ReadAllText(Path.Combine(toolDir, "installed-textures.txt")).Contains("9.9"));
                Check("zip runtime not taken over", !File.Exists(Path.Combine(toolDir, "AutoHotkeyV2.exe")) ||
                      File.ReadAllText(Path.Combine(toolDir, "AutoHotkeyV2.exe")) != "evil");
                Check("textures: nothing written to Interface\\AddOns", !Directory.Exists(Path.Combine(era, "Evil")));
                Check("textures: other addons' .blp files kept", File.Exists(addonTexture));
                Check("textures: only .blp files copied",
                      !File.Exists(Path.Combine(Directory.GetParent(era).FullName, "BUTTONS", "readme.txt")));
                Serve(server, "4.9");
                Check("user file in the tool folder kept", File.Exists(Path.Combine(toolDir, "data", "probe.txt")));

                // A zip without a version line: the published number is recorded.
                Serve(server, null);
                LoginToolInstaller.SetPublished("4.10", resolved: true);
                r = LoginToolInstaller.Install(era, github, say, false, Config.EraFlavor);
                Check("zip without a version line: published number recorded",
                      r.Outcome == LoginToolOutcome.Updated && r.Version == "4.10" &&
                      File.ReadAllText(Path.Combine(toolDir, "installed-release.txt")).Trim() == "4.10");

                // A damaged zip: "unexpected format", not "unexpected error".
                server.Add("/lt/WoW-Login-Tool.zip", Encoding.ASCII.GetBytes("PK\u0003\u0004 not a zip"));
                LoginToolInstaller.SetPublished("4.11", resolved: true);
                r = LoginToolInstaller.Install(era, github, say, false, Config.EraFlavor);
                Check("broken zip: failed, unexpected format", r.Outcome == LoginToolOutcome.Failed &&
                                                               r.Reason == Loc.Get("reason.badFormat"));

                // Download fails: failed, reason in German, nothing replaced.
                LoginToolInstaller.UrlBaseOverride = server.BaseUrl + "/nothing";
                LoginToolInstaller.SetPublished("5.0", resolved: true);
                r = LoginToolInstaller.Install(era, github, say, false, Config.EraFlavor);
                LoginToolInstaller.UrlBaseOverride = server.BaseUrl + "/lt";
                Check("download error: failed with reason", r.Outcome == LoginToolOutcome.Failed &&
                                                            !string.IsNullOrEmpty(r.Reason));
                Check("download error: no English exception text",
                      r.Reason != null && !r.Reason.Contains("Response status") && !r.Reason.Contains("404"));
                Check("download error: marker unchanged",
                      File.ReadAllText(Path.Combine(toolDir, "installed-release.txt")).Trim() == "4.10");
                Check("download error: reason is the download", r.Reason == Loc.Get("reason.downloadShort"));
            }

            // An unfinished copy is redone for a client without textures too.
            string forever = NewClient("incomplete", "_forever_");
            string fDir = LoginToolInstaller.ResolveToolDir(forever);
            using (var github = new GitHubClient())
            {
                Serve(server, "4.4");
                LoginToolInstaller.SetPublished("4.4", resolved: true);
                LoginToolInstaller.Install(forever, github, _ => { }, false, Config.ForeverFlavor);
                WriteMarker(fDir, LoginToolInstaller.IncompleteMarker);
                var r = LoginToolInstaller.Install(forever, github, _ => { }, false, Config.ForeverFlavor);
                Check("unfinished copy (WoW Forever): reinstalled", r.Outcome == LoginToolOutcome.Reinstalled &&
                      File.ReadAllText(Path.Combine(fDir, "installed-release.txt")).Trim() == "4.4");
            }
        }

        private static void TextureChecks(TestHttpServer server)
        {
            // One WoW base, two clients: WoW Forever (no textures) and Classic Era.
            string era = NewClient("textures", "_classic_era_");
            string forever = ForeverBeside(era);
            string eraInterface = Directory.GetParent(era).FullName;
            string fiducial = Path.Combine(eraInterface, LoginToolInstaller.FiducialMarkerRelPath);

            using (var github = new GitHubClient())
            {
                Serve(server, "4.4");
                LoginToolInstaller.SetPublished("4.4", resolved: true);
                var r = LoginToolInstaller.Install(era, github, _ => { }, false, Config.EraFlavor);
                Check("textures: Classic Era gets them", r.Outcome == LoginToolOutcome.Installed &&
                                                         File.ReadAllText(fiducial) == "tex 4.4");

                Serve(server, "4.5");
                LoginToolInstaller.SetPublished("4.5", resolved: true);
                r = LoginToolInstaller.Install(forever, github, _ => { }, false, Config.ForeverFlavor);
                Check("textures: tool updated from WoW Forever", r.Outcome == LoginToolOutcome.Updated);
                Check("textures: WoW Forever gets none",
                      !File.Exists(Path.Combine(Directory.GetParent(forever).FullName, LoginToolInstaller.FiducialMarkerRelPath)));

                server.ResetCounters();
                r = LoginToolInstaller.Install(era, github, _ => { }, false, Config.EraFlavor);
                Check("textures: Classic Era renewed in the same run", server.Requests > 0 &&
                                                                       File.ReadAllText(fiducial) == "tex 4.5");
                Check("textures: renewing them is not called an update", r.Outcome == LoginToolOutcome.Reinstalled);

                server.ResetCounters();
                r = LoginToolInstaller.Install(era, github, _ => { }, false, Config.EraFlavor);
                Check("textures: matching textures are not copied again", server.Requests == 0 &&
                                                                         r.Outcome == LoginToolOutcome.Current);
            }
        }

        // ── review findings ───────────────────────────────────────────────────

        private static void ReviewChecks(TestHttpServer server)
        {
            using (var github = new GitHubClient())
            {
                // The state installer 1.7 leaves: marker 4.2, textures, no texture record.
                string era = NewClient("after17", "_classic_era_");
                string toolDir = LoginToolInstaller.ResolveToolDir(era);
                WriteStart(toolDir, "4.2");
                WriteMarker(toolDir, "4.2");
                string fiducial = Path.Combine(Directory.GetParent(era).FullName, LoginToolInstaller.FiducialMarkerRelPath);
                Directory.CreateDirectory(Path.GetDirectoryName(fiducial));
                File.WriteAllText(fiducial, "tex 4.2");
                LoginToolInstaller.SetPublished("4.2", resolved: true);
                server.ResetCounters();
                var r = LoginToolInstaller.Install(era, github, _ => { }, false, Config.EraFlavor);
                Check("after installer 1.7: current, nothing downloaded", r.Outcome == LoginToolOutcome.Current &&
                                                                          server.Requests == 0);

                // Textures out of date and a tester's newer copy: the copy stays.
                string forever = ForeverBeside(era);
                Serve(server, "4.5");
                LoginToolInstaller.SetPublished("4.5", resolved: true);
                LoginToolInstaller.Install(forever, github, _ => { }, false, Config.ForeverFlavor);
                WriteStart(toolDir, "4.7");
                r = LoginToolInstaller.Install(era, github, _ => { }, false, Config.EraFlavor);
                Check("old textures and a tester copy: the copy stays", r.Outcome == LoginToolOutcome.Current &&
                                                                         LoginToolInstaller.DeployedVersion(toolDir) == "4.7");
                WriteStart(toolDir, "4.5");

                // Offline with this client's textures out of date: not checked, nothing fetched.
                string eraOff = NewClient("offline", "_classic_era_");
                string foreverOff = ForeverBeside(eraOff);
                Serve(server, "4.4");
                LoginToolInstaller.SetPublished("4.4", resolved: true);
                LoginToolInstaller.Install(eraOff, github, _ => { }, false, Config.EraFlavor);
                Serve(server, "4.5");
                LoginToolInstaller.SetPublished("4.5", resolved: true);
                LoginToolInstaller.Install(foreverOff, github, _ => { }, false, Config.ForeverFlavor);
                LoginToolInstaller.SetPublished(null, resolved: true);
                server.ResetCounters();
                r = LoginToolInstaller.Install(eraOff, github, _ => { }, false, Config.EraFlavor);
                Check("offline, textures out of date: unchecked, nothing fetched",
                      r.Outcome == LoginToolOutcome.Unchecked && server.Requests == 0);

                // A zip without textures is not fetched again on every run.
                string era2 = NewClient("notextures", "_classic_era_");
                server.Add("/lt/WoW-Login-Tool.zip", MakeZip(new Dictionary<string, string>
                {
                    ["WoW Login Tool/v2/START.ahk"] = "global gToolVersion := \"4.5\"\r\n",
                }));
                LoginToolInstaller.SetPublished("4.5", resolved: true);
                LoginToolInstaller.Install(era2, github, _ => { }, false, Config.EraFlavor);
                server.ResetCounters();
                r = LoginToolInstaller.Install(era2, github, _ => { }, false, Config.EraFlavor);
                Check("zip without textures: second run current, nothing downloaded",
                      r.Outcome == LoginToolOutcome.Current && server.Requests == 0);
                Serve(server, "4.6");
                LoginToolInstaller.SetPublished("4.6", resolved: true);
                r = LoginToolInstaller.Install(era2, github, _ => { }, false, Config.EraFlavor);
                Check("zip without textures, then a version with them: textures copied",
                      r.Outcome == LoginToolOutcome.Updated &&
                      File.Exists(Path.Combine(Directory.GetParent(era2).FullName, LoginToolInstaller.FiducialMarkerRelPath)));

                // An install from before the texture record, with the textures gone: fetched again.
                string era6 = NewClient("oldnotex", "_classic_era_");
                string dir6 = LoginToolInstaller.ResolveToolDir(era6);
                WriteStart(dir6, "4.6");
                WriteMarker(dir6, "4.6");
                server.ResetCounters();
                r = LoginToolInstaller.Install(era6, github, _ => { }, false, Config.EraFlavor);
                Check("old install without textures: fetched again", server.Requests > 0 &&
                      r.Outcome == LoginToolOutcome.Reinstalled);

                // A file that cannot be written while copying: failed, redone next run.
                string era3 = NewClient("copyfail", "_classic_era_");
                string dir3 = LoginToolInstaller.ResolveToolDir(era3);
                Serve(server, "4.5");
                LoginToolInstaller.Install(era3, github, _ => { }, false, Config.EraFlavor);
                Serve(server, "4.6");
                LoginToolInstaller.SetPublished("4.6", resolved: true);
                string blockedPath = Path.Combine(dir3, "data", "extra.ini");
                Directory.CreateDirectory(blockedPath);   // a folder where the zip has a file
                server.Add("/lt/WoW-Login-Tool.zip", MakeZip(new Dictionary<string, string>
                {
                    ["WoW Login Tool/v2/START.ahk"] = "global gToolVersion := \"4.6\"\r\n",
                    ["WoW Login Tool/data/extra.ini"] = "x",
                }));
                r = LoginToolInstaller.Install(era3, github, _ => { }, false, Config.EraFlavor);
                Check("copy breaks off: failed", r.Outcome == LoginToolOutcome.Failed &&
                                                 r.Reason == Loc.Get("lt.reason.incomplete"));
                Check("copy breaks off: marker says unfinished",
                      File.ReadAllText(Path.Combine(dir3, "installed-release.txt")).Trim() == LoginToolInstaller.IncompleteMarker);
                Directory.Delete(blockedPath);
                r = LoginToolInstaller.Install(era3, github, _ => { }, false, Config.EraFlavor);
                Check("copy breaks off: next run installs it", r.Outcome != LoginToolOutcome.Failed &&
                      File.ReadAllText(Path.Combine(dir3, "installed-release.txt")).Trim() == "4.6");

                // A read-only file: no write access, nothing replaced.
                Serve(server, "4.7");
                LoginToolInstaller.SetPublished("4.7", resolved: true);
                string helper = Path.Combine(dir3, "v2", "START.ahk");
                File.SetAttributes(helper, FileAttributes.ReadOnly);
                try
                {
                    r = LoginToolInstaller.Install(era3, github, _ => { }, false, Config.EraFlavor);
                }
                finally { File.SetAttributes(helper, FileAttributes.Normal); }
                Check("read-only file: failed, no write access", r.Outcome == LoginToolOutcome.Failed &&
                      r.Reason != null && r.Reason.StartsWith("kein Schreibzugriff"));
                Check("read-only file: nothing replaced", LoginToolInstaller.DeployedVersion(dir3) == "4.6");

                // The recognition texture deleted: the next normal run brings it back.
                string era5 = NewClient("fiducial", "_classic_era_");
                string fid5 = Path.Combine(Directory.GetParent(era5).FullName, LoginToolInstaller.FiducialMarkerRelPath);
                Serve(server, "4.5");
                LoginToolInstaller.SetPublished("4.5", resolved: true);
                LoginToolInstaller.Install(era5, github, _ => { }, false, Config.EraFlavor);
                File.Delete(fid5);
                r = LoginToolInstaller.Install(era5, github, _ => { }, false, Config.EraFlavor);
                Check("recognition texture deleted: brought back", File.Exists(fid5) &&
                                                                   r.Outcome == LoginToolOutcome.Reinstalled);

                // Textures in an unknown format: left out, old textures kept, not fetched again.
                string glues = Path.Combine(Directory.GetParent(era5).FullName, "GLUES", "old.blp");
                Directory.CreateDirectory(Path.GetDirectoryName(glues));
                File.WriteAllText(glues, "old");
                server.Add("/lt/WoW-Login-Tool.zip", MakeZip(new Dictionary<string, string>
                {
                    ["WoW Login Tool/v2/START.ahk"] = "global gToolVersion := \"4.6\"\r\n",
                    ["WoW Login Tool/CopyTheContentOfThisFolderToInterface/GLUES/new.tga"] = "x",
                }));
                LoginToolInstaller.SetPublished("4.6", resolved: true);
                r = LoginToolInstaller.Install(era5, github, _ => { }, false, Config.EraFlavor);
                Check("textures in an unknown format: old ones kept", r.Outcome == LoginToolOutcome.Updated &&
                      File.Exists(glues) && File.Exists(fid5));
                Check("textures in an unknown format: nothing copied",
                      !File.Exists(Path.Combine(Directory.GetParent(era5).FullName, "GLUES", "new.tga")));
                server.ResetCounters();
                r = LoginToolInstaller.Install(era5, github, _ => { }, false, Config.EraFlavor);
                Check("textures in an unknown format: not fetched again", server.Requests == 0 &&
                                                                          r.Outcome == LoginToolOutcome.Current);

                // A zip entry with a name Windows cannot take: unexpected format.
                server.Add("/lt/WoW-Login-Tool.zip", MakeZip(new Dictionary<string, string>
                {
                    ["WoW Login Tool/v2/START.ahk"] = "global gToolVersion := \"4.7\"\r\n",
                    ["WoW Login Tool/data/a:b.txt"] = "x",
                }));
                LoginToolInstaller.SetPublished("4.7", resolved: true);
                r = LoginToolInstaller.Install(era5, github, _ => { }, false, Config.EraFlavor);
                Check("zip with an impossible name: unexpected format", r.Outcome == LoginToolOutcome.Failed &&
                                                                        r.Reason == Loc.Get("reason.badFormat"));
            }
        }

        // ── summary ───────────────────────────────────────────────────────────

        private static void SummaryChecks()
        {
            string Line(LoginToolOutcome o, string v, string prev = null, string reason = null) =>
                RunSummary.LoginToolLine(new LoginToolResult { Outcome = o, Version = v, Previous = prev, Reason = reason });

            Check("line: updated", Line(LoginToolOutcome.Updated, "4.4", "4.2") == "WoW Login Tool 4.4: aktualisiert (vorher 4.2).");
            Check("line: updated, previous unknown", Line(LoginToolOutcome.Updated, "4.4") == "WoW Login Tool 4.4: aktualisiert.");
            Check("line: current", Line(LoginToolOutcome.Current, "4.4") == "WoW Login Tool 4.4: aktuell.");
            Check("line: installed", Line(LoginToolOutcome.Installed, "4.4") == "WoW Login Tool 4.4: installiert.");
            Check("line: reinstalled", Line(LoginToolOutcome.Reinstalled, "4.2") == "WoW Login Tool 4.2: neu installiert.");
            Check("line: unchecked", Line(LoginToolOutcome.Unchecked, "4.2") ==
                  "WoW Login Tool: nicht geprüft, die neueste Version war nicht abrufbar; installiert ist 4.2.");
            Check("line: failed", Line(LoginToolOutcome.Failed, null, null, "der Download ist fehlgeschlagen") ==
                  "WoW Login Tool: fehlgeschlagen: der Download ist fehlgeschlagen.");

            var addons = new List<PackageResult>
            {
                new PackageResult { DisplayName = "Sku", Key = "Sku", Outcome = PackageOutcome.Current },
            };
            var failed = new LoginToolResult { Outcome = LoginToolOutcome.Failed, Reason = "x" };
            var updated = new LoginToolResult { Outcome = LoginToolOutcome.Updated, Version = "4.4", Previous = "4.2" };
            var current = new LoginToolResult { Outcome = LoginToolOutcome.Current, Version = "4.4" };

            Check("verdict: a failed login tool means problems", RunSummary.Verdict(addons, failed) == "Problems");
            Check("verdict: an unchecked login tool means unchecked",
                  RunSummary.Verdict(addons, new LoginToolResult { Outcome = LoginToolOutcome.Unchecked, Version = "4.2" }) == "Unchecked");
            Check("verdict: login tool current, addons current: ok", RunSummary.Verdict(addons, current) == "Ok");

            var withFailure = RunSummary.ClientLines("Classic Era", addons, true, failed);
            Check("client lines: the failure right after the heading",
                  withFailure[0].StartsWith("Mit Problemen") && withFailure[1].StartsWith("WoW Login Tool: fehlgeschlagen"));
            Check("client lines: no shortcut hint after a failure",
                  !withFailure.Any(l => l.Contains("Verknüpfung")));
            var withUpdate = RunSummary.ClientLines("Classic Era", addons, true, updated);
            Check("client lines: update with the shortcut hint",
                  withUpdate.Contains("WoW Login Tool 4.4: aktualisiert (vorher 4.2).") &&
                  withUpdate.Any(l => l.Contains("Verknüpfung")));
            var withCurrent = RunSummary.ClientLines("Classic Era", addons, true, current);
            Check("client lines: current, no shortcut hint",
                  withCurrent.Contains("WoW Login Tool 4.4: aktuell.") && !withCurrent.Any(l => l.Contains("Verknüpfung")));

            Check("changed: updated counts", RunSummary.LoginToolChanged(updated));
            Check("changed: current does not", !RunSummary.LoginToolChanged(current));
            Check("next step: only the login tool, game running: no /reload",
                  RunSummary.NextStepKey(addonsChanged: false, loginToolChanged: true, gameRunning: true, newAddon: false) == null);
            Check("next step: only the login tool, game closed: start the game",
                  RunSummary.NextStepKey(false, true, false, false) == "summary.battlenet");
            Check("next step: addons changed, game running: /reload",
                  RunSummary.NextStepKey(true, true, true, false) == "summary.reload");
            Check("next step: nothing changed: none", RunSummary.NextStepKey(false, false, true, false) == null);
            Check("headline: only the login tool updated is not 'already current'",
                  RunSummary.Headline(false, false, false, false, true, loginToolChanged: true) ==
                  Loc.Get("summary.headline.done"));

            // Opening screen (E4 A).
            string era = NewClient("pending", "_classic_era_");
            string toolDir = LoginToolInstaller.ResolveToolDir(era);
            LoginToolInstaller.SetPublished("4.4", resolved: true);
            Check("pending: not installed, no line", !LoginToolInstaller.PendingUpdate(era, out _, out _));
            WriteStart(toolDir, "4.2");
            WriteMarker(toolDir, "4.2");
            Check("pending: 4.2 installed, 4.4 published",
                  LoginToolInstaller.PendingUpdate(era, out string inst, out string pub) && inst == "4.2" && pub == "4.4");
            Check("pending: line wording", Loc.Format("update.loginTool", "4.4", "4.2") ==
                  "WoW Login Tool: neue Version 4.4 verfügbar (installiert 4.2).");
            LoginToolInstaller.SetPublished(null, resolved: true);
            Check("pending: version unknown, no line", !LoginToolInstaller.PendingUpdate(era, out _, out _));
            LoginToolInstaller.SetPublished("4.2", resolved: true);
            Check("pending: same version, no line", !LoginToolInstaller.PendingUpdate(era, out _, out _));
        }

        // ── helpers ───────────────────────────────────────────────────────────

        private static readonly DateTime _started = DateTime.Now;

        /// <summary>True if a "WoW Login Tool" shortcut on the real desktop or Start menu changed during the run.</summary>
        private static bool RealShortcutTouchedSince(DateTime since)
        {
            foreach (var folder in new[] { Environment.SpecialFolder.DesktopDirectory, Environment.SpecialFolder.Programs })
            {
                string lnk = Path.Combine(Environment.GetFolderPath(folder), "WoW Login Tool.lnk");
                if (File.Exists(lnk) && File.GetLastWriteTime(lnk) >= since) return true;
            }
            return false;
        }

        private static int _n;

        /// <summary>A fresh &lt;base&gt;\&lt;flavor&gt;\Interface\AddOns tree; returns the AddOns path.</summary>
        private static string NewClient(string name, string flavor)
        {
            string addons = Path.Combine(_root, name + "_" + (++_n), "World of Warcraft", flavor, "Interface", "AddOns");
            Directory.CreateDirectory(addons);
            return addons;
        }

        private static string NewToolDir(string name)
        {
            string dir = Path.Combine(_root, name + "_" + (++_n), "WoW Login Tool");
            Directory.CreateDirectory(Path.Combine(dir, "v2"));
            return dir;
        }

        /// <summary>The WoW Forever AddOns folder under the same WoW base as <paramref name="otherAddons"/>.</summary>
        private static string ForeverBeside(string otherAddons)
        {
            string wow = Directory.GetParent(Directory.GetParent(Directory.GetParent(otherAddons).FullName).FullName).FullName;
            string forever = Path.Combine(wow, "_forever_", "Interface", "AddOns");
            Directory.CreateDirectory(forever);
            return forever;
        }

        /// <summary>A START.ahk naming <paramref name="version"/> (null: without the version line).</summary>
        private static string StartText(string version) => version == null
            ? "#Requires AutoHotkey v2.0\r\n"
            : "#Requires AutoHotkey v2.0\r\nglobal gToolVersion := \"" + version + "\"\r\n";

        private static void WriteStart(string toolDir, string version)
        {
            Directory.CreateDirectory(Path.Combine(toolDir, "v2"));
            File.WriteAllText(Path.Combine(toolDir, "v2", "START.ahk"), StartText(version));
        }

        private static void WriteMarker(string toolDir, string text) =>
            File.WriteAllText(Path.Combine(toolDir, "installed-release.txt"), text);

        /// <summary>Serves a tool zip of <paramref name="version"/> (null: START.ahk without a version line).</summary>
        private static void Serve(TestHttpServer server, string version)
        {
            server.Add("/lt/WoW-Login-Tool.zip", MakeZip(new Dictionary<string, string>
            {
                ["WoW Login Tool/v2/START.ahk"] = StartText(version),
                ["WoW Login Tool/data/settings.ini"] = "",
                ["WoW Login Tool/helper/SkuLoginSense.exe"] = "helper " + version,
                ["WoW Login Tool/CopyTheContentOfThisFolderToInterface/BUTTONS/128RedButton.BLP"] = "tex " + version,
            }));
        }

        private static byte[] MakeZip(Dictionary<string, string> files)
        {
            using (var ms = new MemoryStream())
            {
                using (var zip = new ZipArchive(ms, ZipArchiveMode.Create, true))
                    foreach (var kv in files)
                    {
                        var e = zip.CreateEntry(kv.Key);
                        using (var w = new StreamWriter(e.Open(), new UTF8Encoding(false)))
                            w.Write(kv.Value);
                    }
                return ms.ToArray();
            }
        }
    }
}
