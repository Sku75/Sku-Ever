using System;
using System.Collections.Generic;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Security.Cryptography;
using System.Text;
using System.Threading.Tasks;

namespace SkuInstaller
{
    /// <summary>
    /// Offline checks for the managed-addon sources, the honest summary and the
    /// run log ("SkuSelfTest unitchecks"). Nothing here touches the network
    /// beyond a loopback test server, the real AddOns folder or the Desktop.
    /// </summary>
    internal static class UnitChecks
    {
        private static int _fails;
        private static string _root;

        private static void Check(string label, bool ok)
        {
            Console.WriteLine($"    [{(ok ? "PASS" : "FAIL")}] {label}");
            if (!ok) _fails++;
        }

        private static void Section(string name, Action body)
        {
            Console.WriteLine($"=== {name} ===");
            try { body(); }
            catch (Exception ex)
            {
                Console.WriteLine($"    [FAIL] {name} threw: {ex.GetType().Name}: {ex.Message}");
                _fails++;
            }
        }

        public static void Run()
        {
            Loc.Init();
            Loc.Set(Lang.De);
            _root = Path.Combine(Path.GetTempPath(), "SkuUnitChecks");
            if (Directory.Exists(_root)) Directory.Delete(_root, true);
            Directory.CreateDirectory(_root);
            Shortcut.DirOverride = Path.Combine(_root, "updater");
            Shortcut.LauncherDirOverride = Path.Combine(_root, "launcher");
            Logger.DesktopOverride = Path.Combine(_root, "desktop");

            try
            {
                Section("summary: failures first, honest heading", SummaryChecks);
                Section("run log", LogChecks);
                Section("new folders in packages", FolderChecks);
                Section("release.json", ReleaseJsonChecks);
                Section("DBM-Vanilla file name", DbmVanillaChecks);
                Section("no downgrade when unchecked", UncheckedChecks);
                Section("WoWInterface (GTFO)", WowInterfaceChecks);
                Section("pin list", PinListChecks);
                Section("pin list from the newest release", PinListFromReleaseChecks);
                Section("optional folders (QuestieTrace)", OptionalFolderChecks);
                Section("install from a test server", InstallChecks);
                Section("cancel inside an entry", CancelInsideEntryChecks);
                Section("review: no downgrade", ReviewDowngradeChecks);
                Section("review: addresses and versions", ReviewAddressChecks);
                Section("review: release.json", ReviewReleaseJsonChecks);
                Section("review: foreign folders", ReviewFolderChecks);
                Section("review: summary", ReviewSummaryChecks);
                Section("accessibility review", AccessibilityChecks);
                Section("login tool: version check", () => LoginToolChecks.Run(Check, _root));
            }
            finally
            {
                ManagedAddons.ResetResolution();
                Shortcut.DirOverride = null;
                Shortcut.LauncherDirOverride = null;
                Logger.DesktopOverride = null;
                try { Directory.Delete(_root, true); } catch { }
            }

            Console.WriteLine();
            Console.WriteLine(_fails == 0 ? "UNITCHECKS: ALL PASS" : $"UNITCHECKS: {_fails} FAILURE(S)");
            if (_fails > 0) Environment.ExitCode = 1;
        }

        // ── 1. summary ─────────────────────────────────────────────────────────

        private static void SummaryChecks()
        {
            var results = new List<PackageResult>
            {
                new PackageResult { DisplayName = "Sku-Ever", Outcome = PackageOutcome.Installed, Version = "0.82" },
                new PackageResult { DisplayName = "Details", Outcome = PackageOutcome.Current, Version = "1" },
                new PackageResult { DisplayName = "AtlasLoot", Outcome = PackageOutcome.Unchecked },
                new PackageResult { DisplayName = "Questie", Outcome = PackageOutcome.Failed, Reason = "Grund A" },
                new PackageResult { DisplayName = "GTFO", Outcome = PackageOutcome.Current, Version = "6.13" },
            };
            var lines = RunSummary.ClientLines("WoW Forever", results);
            string all = string.Join("\n", lines);
            Console.WriteLine("      " + all.Replace("\n", "\n      "));

            Check("failure counts as failed", RunSummary.AnyPackageFailed(results));
            Check("client line does not say successful", !lines[0].StartsWith("Erfolgreich"));
            Check("client line names the client", lines[0].Contains("WoW Forever"));
            Check("first detail line is the failure with its reason",
                  lines.Count > 1 && lines[1].Contains("Questie") && lines[1].Contains("Grund A"));
            int iUnchecked = lines.FindIndex(l => l.Contains("AtlasLoot"));
            int iInstalled = lines.FindIndex(l => l.Contains("Sku-Ever"));
            Check("unchecked comes before installed", iUnchecked > 1 && iInstalled > iUnchecked);
            Check("current addons only as a count", !all.Contains("Details") && !all.Contains("GTFO")
                  && lines.Contains(Loc.Format("summary.othersCurrent", 2)));

            var clean = new List<PackageResult>
            {
                new PackageResult { DisplayName = "Sku-Ever", Outcome = PackageOutcome.Installed, Version = "0.82" },
                new PackageResult { DisplayName = "Details", Outcome = PackageOutcome.Current, Version = "1" },
            };
            var cleanLines = RunSummary.ClientLines("WoW Forever", clean);
            Check("no failure: not failed", !RunSummary.AnyPackageFailed(clean));
            Check("no failure: client line says successful", cleanLines[0].StartsWith("Erfolgreich"));

            var uncheckedOnly = new List<PackageResult>
            {
                new PackageResult { DisplayName = "AtlasLoot", Outcome = PackageOutcome.Unchecked },
            };
            Check("unchecked alone is not a failure", !RunSummary.AnyPackageFailed(uncheckedOnly));
            Check("unchecked alone is not reported as up to date",
                  !string.Join("\n", RunSummary.ClientLines("WoW Forever", uncheckedOnly)).Contains("bereits aktuell"));

            var newFolder = new PackageResult { DisplayName = "Questie", Outcome = PackageOutcome.Installed, Version = "12.20.0" };
            newFolder.NewFolders.Add("QuestieTrace");
            Check("a new folder is named in the summary",
                  string.Join("\n", RunSummary.ClientLines("WoW Forever", new List<PackageResult> { newFolder })).Contains("QuestieTrace"));
        }

        // ── 2. run log ─────────────────────────────────────────────────────────

        private static void LogChecks()
        {
            Logger.Warning("a warning, not a failure");
            string desktopLog = Path.Combine(Logger.DesktopOverride, "Sku-Ever-Installer.log");

            string copy = Logger.FinishRun(failed: false);
            Check("run log written to the updater folder", File.Exists(Path.Combine(Shortcut.DirOverride, "Sku-Ever-Installer.log")));
            Check("no desktop copy after a warning without failure", copy == null && !File.Exists(desktopLog));

            copy = Logger.FinishRun(failed: true);
            Check("desktop copy after a failure", copy != null && File.Exists(desktopLog));
            Check("desktop copy path returned", string.Equals(copy, desktopLog, StringComparison.OrdinalIgnoreCase));
        }

        // ── 3. folder rule ─────────────────────────────────────────────────────

        private static ManagedPackage Pkg(string key) =>
            ManagedAddons.Entries.SelectMany(e => e.Packages).First(p => p.Key == key);

        private static void FolderChecks()
        {
            var questie = Pkg("CurseQuestie");
            Check("required folder is expected", ManagedSources.ClassifyRoot("Questie", questie, true) == RootVerdict.Expected);
            Check("unknown folder with TOC is a new folder", ManagedSources.ClassifyRoot("QuestieTrace", questie, true) == RootVerdict.NewFolder);
            Check("unknown folder without TOC is refused", ManagedSources.ClassifyRoot("QuestieTrace", questie, false) == RootVerdict.Refused);
            Check("required folder without TOC is refused", ManagedSources.ClassifyRoot("Questie", questie, false) == RootVerdict.Refused);
            Check("Sku folder is refused", ManagedSources.ClassifyRoot("SkuFoo", questie, true) == RootVerdict.Refused);
            Check("Sku itself is refused", ManagedSources.ClassifyRoot("Sku", questie, true) == RootVerdict.Refused);
            Check("another package's folder is refused", ManagedSources.ClassifyRoot("DBM-Core", questie, true) == RootVerdict.Refused);
            Check("another package's prefix is refused", ManagedSources.ClassifyRoot("DetailsExtra", questie, true) == RootVerdict.Refused);
            Check("another package's obsolete folder is refused", ManagedSources.ClassifyRoot("AtlasLootClassic", questie, true) == RootVerdict.Refused);
            Check("Blizzard folder is refused", ManagedSources.ClassifyRoot("Blizzard_Foo", questie, true) == RootVerdict.Refused);
            Check("dot names are refused", ManagedSources.ClassifyRoot("..", questie, true) == RootVerdict.Refused);
            Check("own prefix is expected", ManagedSources.ClassifyRoot("DBM-Raids-Vanilla", Pkg("DBMCore"), true) == RootVerdict.Expected);
        }

        // ── 4. release.json ────────────────────────────────────────────────────

        private const string DbmVanillaJson =
            "{\"releases\":[{\"name\":\"DBM - Vanilla and Forever\",\"version\":\"r844\",\"filename\":\"DBM-Vanilla_Forever-r844.zip\",\"nolib\":false," +
            "\"metadata\":[{\"flavor\":\"classic\",\"interface\":11509},{\"flavor\":\"bcc\",\"interface\":20506},{\"flavor\":\"forever\",\"interface\":16001}]}]}";

        private static void ReleaseJsonChecks()
        {
            Check("forever maps to 'forever'", ManagedSources.ReleaseJsonFlavor(Config.ForeverFlavor) == "forever");
            Check("era maps to 'classic'", ManagedSources.ReleaseJsonFlavor(Config.EraFlavor) == "classic");
            Check("anniversary maps to 'bcc'", ManagedSources.ReleaseJsonFlavor(Config.AnniversaryFlavor) == "bcc");
            Check("forever entry picked", ManagedSources.PickReleaseFile(DbmVanillaJson, "forever") == "DBM-Vanilla_Forever-r844.zip");
            Check("missing flavor gives null", ManagedSources.PickReleaseFile(DbmVanillaJson, "mainline") == null);

            string withNolib =
                "{\"releases\":[{\"filename\":\"X-nolib.zip\",\"nolib\":true,\"metadata\":[{\"flavor\":\"forever\",\"interface\":16001}]}," +
                "{\"filename\":\"X-full.zip\",\"nolib\":false,\"metadata\":[{\"flavor\":\"forever\",\"interface\":16001}]}]}";
            Check("nolib entry skipped", ManagedSources.PickReleaseFile(withNolib, "forever") == "X-full.zip");

            string unsafeName = "{\"releases\":[{\"filename\":\"../evil.zip\",\"nolib\":false,\"metadata\":[{\"flavor\":\"forever\"}]}]}";
            Check("unsafe file name refused", ManagedSources.PickReleaseFile(unsafeName, "forever") == null);
            Check("broken json gives null", ManagedSources.PickReleaseFile("{nope", "forever") == null);
            Check("questie-like name accepted", ManagedSources.IsSafeAssetName("Questie-v12.20.0+v1.1.14.zip"));
            Check("name with slash refused", !ManagedSources.IsSafeAssetName("a/b.zip"));
        }

        private static void DbmVanillaChecks()
        {
            ManagedAddons.ResetResolution();
            var pkg = Pkg("DBMRaidsVanilla");
            Check("fallback template is the Forever file", pkg.AssetTemplate == "DBM-Vanilla_Forever-{tag}.zip");

            ManagedAddons.ApplyGitHubTag(pkg, "r844", DbmVanillaJson);
            var r = ManagedAddons.Resolved(pkg, Config.ForeverFlavor);
            Check("resolved via release.json", r.Url.EndsWith("/r844/DBM-Vanilla_Forever-r844.zip") && r.Version == "r844" && r.Checked);

            ManagedAddons.ApplyGitHubTag(pkg, "r845", null);
            r = ManagedAddons.Resolved(pkg, Config.ForeverFlavor);
            Check("without release.json the template applies", r.Url.EndsWith("/r845/DBM-Vanilla_Forever-r845.zip") && r.Checked);
            ManagedAddons.ResetResolution();
        }

        // ── 5. unchecked / no downgrade ────────────────────────────────────────

        private static string NewAddOns(string name)
        {
            string dir = Path.Combine(_root, name, "AddOns");
            Directory.CreateDirectory(dir);
            return dir;
        }

        private static void UncheckedChecks()
        {
            ManagedAddons.ResetResolution();   // nothing resolved: everything unchecked
            var entry = ManagedAddons.Entries.First(e => e.PrefKey == "ManageQuestie");
            string addons = NewAddOns("unchecked");
            var manifest = new InstallManifest();

            Check("missing addon still installs the built-in version",
                  ManagedAddons.EntryNeedsWork(addons, Config.ForeverFlavor, manifest, entry));

            Directory.CreateDirectory(Path.Combine(addons, "Questie"));
            Directory.CreateDirectory(Path.Combine(addons, "QuestieDB"));
            manifest.SetTag("CurseQuestie", "bundle/v12.20.0+v1.1.14");
            Check("installed addon is not replaced when unchecked",
                  !ManagedAddons.EntryNeedsWork(addons, Config.ForeverFlavor, manifest, entry));

            var status = ManagedAddons.EntryStatus(addons, Config.ForeverFlavor, manifest, entry);
            Check("status says unchecked", status.Count == 1 && status[0].Outcome == PackageOutcome.Unchecked);

            var target = new InstallTarget { Product = Config.ForeverFlavor, AddOnsPath = addons };
            var prefs = ManagedAddons.Entries.ToDictionary(e => e.PrefKey, e => e.PrefKey == "ManageQuestie");
            ManagedAddons.PendingWork(target, prefs, out var updates, out var installs, out var uncheckedNames);
            Check("opening screen announces no update for it", updates.Count == 0 && installs.Count == 0);
            Check("opening screen lists it as unchecked", uncheckedNames.Contains("Questie"));

            ManagedAddons.ApplyGitHubTag(Pkg("CurseQuestie"), "bundle/v12.21.0+v1.1.15", null);
            Check("checked and newer: work planned",
                  ManagedAddons.EntryNeedsWork(addons, Config.ForeverFlavor, manifest, entry));
            ManagedAddons.ResetResolution();
        }

        // ── 6. WoWInterface ────────────────────────────────────────────────────

        private const string GtfoJson =
            "[{\"id\":17996,\"version\":\"6.13\",\"checksum\":\"11115954d565fdb7f83e5daff4bb981b\",\"fileName\":\"GTFO-6.13.zip\"," +
            "\"downloadUri\":\"https:\\/\\/cdn.wowinterface.com\\/downloads\\/getfile.php?id=17996&d=1797114412&minion\",\"title\":\"GTFO\"}]";

        private static void WowInterfaceChecks()
        {
            var f = ManagedSources.ParseWowInterfaceDetails(GtfoJson, 17996);
            Check("details parsed", f != null && f.Version == "6.13" && f.Md5 == "11115954d565fdb7f83e5daff4bb981b");
            Check("address built from the project id, not taken from the answer",
                  f != null && f.Url == "https://cdn.wowinterface.com/downloads/getfile.php?id=17996");
            Check("wrong id refused", ManagedSources.ParseWowInterfaceDetails(GtfoJson, 1) == null);
            var foreign = ManagedSources.ParseWowInterfaceDetails(GtfoJson.Replace("cdn.wowinterface.com", "evil.example"), 17996);
            Check("foreign address in the answer is not used", foreign != null && foreign.Url.StartsWith("https://cdn.wowinterface.com/"));
            Check("bad checksum refused", ManagedSources.ParseWowInterfaceDetails(GtfoJson.Replace("11115954d565", "zz"), 17996) == null);
            Check("broken json refused", ManagedSources.ParseWowInterfaceDetails("[", 17996) == null);

            var gtfo = Pkg("CurseGTFO");
            Check("GTFO is a WoWInterface package", gtfo.WowInterfaceId == 17996);
            ManagedAddons.ResetResolution();
            ManagedAddons.ApplyWowInterface(gtfo, f);
            var r = ManagedAddons.Resolved(gtfo, Config.ForeverFlavor);
            Check("GTFO resolved from WoWInterface", r.Checked && r.Version == "6.13" && r.Md5 == f.Md5 && r.Sha256 == null);
            ManagedAddons.ResetResolution();
            r = ManagedAddons.Resolved(gtfo, Config.ForeverFlavor);
            Check("without WoWInterface: built-in, unchecked", !r.Checked && r.Version == gtfo.PinVersion);
        }

        // ── 7. pin list ────────────────────────────────────────────────────────

        private static string PinJson(string body) => "{\"schemaVersion\":1,\"packages\":[" + body + "]}";
        private const string Sha = "8eaee376a19b26da4a50f4f7f7304f9f41b3eadfd0bd38c4fd98f67495fa82bd";

        private static void PinListChecks()
        {
            string forever = "{\"key\":\"CurseAtlasLootContinued\",\"clients\":[\"forever\"],\"version\":\"13105\"," +
                             "\"url\":\"https://edge.forgecdn.net/files/1/2/AtlasLootContinued-Forever-13105.zip\",\"sha256\":\"" + Sha + "\"}";
            string era = "{\"key\":\"CurseAtlasLootContinued\",\"clients\":[\"era\"],\"version\":\"13104\"," +
                         "\"url\":\"https://mediafilez.forgecdn.net/files/1/3/AtlasLootContinued-Classic-13104.zip\",\"sha256\":\"" + Sha + "\"}";
            var list = ManagedSources.ParsePinList(PinJson(forever + "," + era));
            Check("valid list parsed", list != null && list.Count == 2);
            Check("client mapped to product", list != null && list.Any(p => p.Product == Config.ForeverFlavor && p.Version == "13105"));

            Check("broken json: list unusable", ManagedSources.ParsePinList("{") == null);
            Check("wrong schema: list unusable", ManagedSources.ParsePinList("{\"schemaVersion\":2,\"packages\":[]}") == null);
            Check("bad sha256: whole list unusable", ManagedSources.ParsePinList(PinJson(forever.Replace(Sha, "abc"))) == null);
            Check("unknown key: whole list unusable", ManagedSources.ParsePinList(PinJson(forever.Replace("CurseAtlasLootContinued", "CurseQuestie"))) == null);
            Check("foreign host: whole list unusable", ManagedSources.ParsePinList(PinJson(forever.Replace("edge.forgecdn.net", "evil.example"))) == null);
            Check("http: whole list unusable", ManagedSources.ParsePinList(PinJson(forever.Replace("https:", "http:"))) == null);
            Check("unknown client: whole list unusable", ManagedSources.ParsePinList(PinJson(forever.Replace("\"forever\"", "\"retail\""))) == null);

            var atlas = Pkg("CurseAtlasLootContinued");
            ManagedAddons.ResetResolution();
            ManagedAddons.ApplyPinList(list);
            var rf = ManagedAddons.Resolved(atlas, Config.ForeverFlavor);
            var re = ManagedAddons.Resolved(atlas, Config.EraFlavor);
            var ra = ManagedAddons.Resolved(atlas, Config.AnniversaryFlavor);
            Check("forever gets its own file", rf.Checked && rf.Version == "13105" && rf.Url.Contains("Forever"));
            Check("era gets its own file", re.Checked && re.Version == "13104" && re.Url.Contains("Classic"));
            Check("client without entry: built-in version, unchecked", !ra.Checked && ra.Version == atlas.PinVersion);
            Check("details without entry: built-in, unchecked", !ManagedAddons.Resolved(Pkg("CurseDetails"), Config.ForeverFlavor).Checked);
            Check("sha256 from the list is used", rf.Sha256 == Sha);

            ManagedAddons.ResetResolution();
            ManagedAddons.ApplyPinList(null);
            rf = ManagedAddons.Resolved(atlas, Config.ForeverFlavor);
            Check("list unusable: built-in, unchecked", !rf.Checked && rf.Version == atlas.PinVersion);

            string file = Path.Combine(_root, "pins.json");
            File.WriteAllText(file, PinJson(forever));
            Check("test switch file readable", ManagedSources.ParsePinList(ManagedSources.ReadPinListFile(file))?.Count == 1);
            Check("missing test switch file gives null", ManagedSources.ReadPinListFile(Path.Combine(_root, "nope.json")) == null);
            ManagedAddons.ResetResolution();
        }

        // ── pin list from the newest release (plan-installer-nachtrag) ─────────

        private static void PinListFromReleaseChecks()
        {
            string url = ManagedAddons.PinListUrlFor("v0.83");
            Check("address uses the release tag",
                  url == $"https://raw.githubusercontent.com/{Config.RepoOwner}/{Config.RepoName}/refs/tags/v0.83/installer/shared/managed-addon-pins.json");
            Check("address does not use main", url != null && !url.Contains("/main/"));
            foreach (var bad in new[] { null, "", "main", "v0", "v0.83/../x", "bundle/v1.2", "v0.83\n", "v0.83 ", "0.83",
                                        "v0.\u0663", "v0.83?x", "v0.83#x", "V0.83" })
                Check($"tag '{bad?.Replace("\n", "\\n")}' refused", ManagedAddons.PinListUrlFor(bad) == null);

            var asked = new List<string>();
            string text = ManagedAddons.LoadPinListTextAsync(
                () => Task.FromResult("v0.83"),
                u => { asked.Add(u); return Task.FromResult("LIST"); }).GetAwaiter().GetResult();
            Check("list read from the tag", text == "LIST" && asked.Count == 1 && asked[0].Contains("/refs/tags/v0.83/"));
            Check("main never asked", asked.All(u => !u.Contains("/main/")));
            Check("log names the list address",
                  Logger.Lines.Any(l => l.Contains("Version list from " + ManagedAddons.PinListUrlFor("v0.83"))));

            asked.Clear();
            text = ManagedAddons.LoadPinListTextAsync(
                () => Task.FromResult<string>(null),
                u => { asked.Add(u); return Task.FromResult("LIST"); }).GetAwaiter().GetResult();
            Check("no newest release: list unavailable, nothing downloaded", text == null && asked.Count == 0);

            text = ManagedAddons.LoadPinListTextAsync(
                () => Task.FromResult("main"),
                u => { asked.Add(u); return Task.FromResult("LIST"); }).GetAwaiter().GetResult();
            Check("unusable tag: list unavailable, nothing downloaded", text == null && asked.Count == 0);

            text = ManagedAddons.LoadPinListTextAsync(
                () => Task.FromResult("v0.83"),
                u => Task.FromResult<string>(null)).GetAwaiter().GetResult();
            Check("list missing in the release: unavailable", text == null);
        }

        // ── optional folders: QuestieTrace is never created, only kept current ─

        private static void OptionalFolderChecks()
        {
            var questie = Pkg("CurseQuestie");
            Check("QuestieTrace is optional for Questie",
                  questie.OptionalRoots != null && questie.OptionalRoots.Contains("QuestieTrace"));
            Check("another package may not bring QuestieTrace",
                  ManagedSources.ClassifyRoot("QuestieTrace", Pkg("DBMCore"), true) == RootVerdict.Refused);

            using (var server = new TestHttpServer())
            {
                var entry = ManagedAddons.Entries.First(e => e.PrefKey == "ManageQuestie");
                byte[] zip = MakeZip(new Dictionary<string, string>
                {
                    ["Questie/Questie.toc"] = "new", ["QuestieDB/QuestieDB.toc"] = "new",
                    ["QuestieTrace/QuestieTrace.toc"] = "new",
                });
                ResolvedManagedPackage Res(string path, byte[] data) => new ResolvedManagedPackage
                {
                    Package = questie, Version = "v1", Url = server.Add(path, data), Sha256 = Sha256Hex(data), Checked = true,
                };

                // 1: not there -> not created, not reported, not recorded
                string a1 = NewAddOns("optional-missing");
                var m1 = new InstallManifest();
                var progress = new List<InstallProgress>();
                var res = InstallOne(a1, entry, questie, Res("/trace.zip", zip), m1, progress.Add);
                Check("missing QuestieTrace: Questie installed", res.Count == 1 && res[0].Outcome == PackageOutcome.Installed);
                Check("missing QuestieTrace: not created", !Directory.Exists(Path.Combine(a1, "QuestieTrace")));
                Check("missing QuestieTrace: not reported as new", res.Count == 1 && res[0].NewFolders.Count == 0);
                Check("missing QuestieTrace: no new-folder message",
                      !progress.Any(p => (p.Message ?? "").Contains("QuestieTrace")));
                Check("missing QuestieTrace: not recorded as own folder",
                      !(m1.GetTag("CurseQuestie/roots") ?? "").Contains("QuestieTrace"));
                Check("missing QuestieTrace: Questie written", File.ReadAllText(Path.Combine(a1, "Questie", "Questie.toc")) == "new");

                // 2: already there -> kept current, still not reported as new
                string a2 = NewAddOns("optional-present");
                Directory.CreateDirectory(Path.Combine(a2, "QuestieTrace"));
                File.WriteAllText(Path.Combine(a2, "QuestieTrace", "QuestieTrace.toc"), "old");
                var m2 = new InstallManifest();
                res = InstallOne(a2, entry, questie, Res("/trace.zip", zip), m2);
                Check("present QuestieTrace: Questie installed", res.Count == 1 && res[0].Outcome == PackageOutcome.Installed);
                Check("present QuestieTrace: updated",
                      File.ReadAllText(Path.Combine(a2, "QuestieTrace", "QuestieTrace.toc")) == "new");
                Check("present QuestieTrace: not reported as new", res.Count == 1 && res[0].NewFolders.Count == 0);
                Check("present QuestieTrace: not recorded as own folder",
                      !(m2.GetTag("CurseQuestie/roots") ?? "").Contains("QuestieTrace"));

                // 3: a junction is left alone (existing rule for every folder)
                string a3 = NewAddOns("optional-junction");
                string real = Path.Combine(_root, "trace-real");
                Directory.CreateDirectory(real);
                File.WriteAllText(Path.Combine(real, "QuestieTrace.toc"), "mine");
                bool linked = MakeJunction(Path.Combine(a3, "QuestieTrace"), real);
                if (linked)
                {
                    res = InstallOne(a3, entry, questie, Res("/trace.zip", zip), new InstallManifest());
                    Check("junction QuestieTrace: untouched", File.ReadAllText(Path.Combine(real, "QuestieTrace.toc")) == "mine");
                    try { Directory.Delete(Path.Combine(a3, "QuestieTrace")); } catch { }
                }
                else Console.WriteLine("    [SKIP] could not create a junction");

                // 4: zip without QuestieTrace, folder present -> left alone, never deleted
                string a4 = NewAddOns("optional-notinzip");
                Directory.CreateDirectory(Path.Combine(a4, "QuestieTrace"));
                File.WriteAllText(Path.Combine(a4, "QuestieTrace", "QuestieTrace.toc"), "old");
                byte[] plain = MakeZip(new Dictionary<string, string>
                {
                    ["Questie/Questie.toc"] = "new", ["QuestieDB/QuestieDB.toc"] = "new",
                });
                res = InstallOne(a4, entry, questie, Res("/plain.zip", plain), new InstallManifest());
                Check("zip without QuestieTrace: installed", res.Count == 1 && res[0].Outcome == PackageOutcome.Installed);
                Check("zip without QuestieTrace: existing folder kept",
                      File.ReadAllText(Path.Combine(a4, "QuestieTrace", "QuestieTrace.toc")) == "old");

                // 4b: other spelling in the zip -> still optional, still not created
                string a4b = NewAddOns("optional-case");
                byte[] lower = MakeZip(new Dictionary<string, string>
                {
                    ["Questie/Questie.toc"] = "new", ["QuestieDB/QuestieDB.toc"] = "new",
                    ["questietrace/questietrace.toc"] = "new",
                });
                var m4b = new InstallManifest();
                res = InstallOne(a4b, entry, questie, Res("/lower.zip", lower), m4b);
                Check("lower-case questietrace: installed, not created",
                      res.Count == 1 && res[0].Outcome == PackageOutcome.Installed
                      && !Directory.Exists(Path.Combine(a4b, "QuestieTrace")) && res[0].NewFolders.Count == 0
                      && !(m4b.GetTag("CurseQuestie/roots") ?? "").ToLowerInvariant().Contains("questietrace"));

                // 5: QuestieTrace without a TOC makes the zip broken -> refused like any folder
                string a5 = NewAddOns("optional-notoc");
                byte[] broken = MakeZip(new Dictionary<string, string>
                {
                    ["Questie/Questie.toc"] = "new", ["QuestieDB/QuestieDB.toc"] = "new",
                    ["QuestieTrace/readme.txt"] = "x",
                });
                res = InstallOne(a5, entry, questie, Res("/broken.zip", broken), new InstallManifest());
                Check("QuestieTrace without TOC: failed", res.Count == 1 && res[0].Outcome == PackageOutcome.Failed);
                Check("QuestieTrace without TOC: nothing written", !Directory.Exists(Path.Combine(a5, "Questie")));
                ManagedAddons.ResetResolution();
            }
        }

        private static bool MakeJunction(string link, string target)
        {
            try
            {
                var psi = new System.Diagnostics.ProcessStartInfo("cmd.exe", $"/c mklink /J \"{link}\" \"{target}\"")
                {
                    CreateNoWindow = true, UseShellExecute = false,
                    RedirectStandardOutput = true, RedirectStandardError = true,
                };
                using (var p = System.Diagnostics.Process.Start(psi))
                {
                    p.StandardOutput.ReadToEnd();
                    p.StandardError.ReadToEnd();
                    p.WaitForExit(10000);
                }
                return Directory.Exists(link);
            }
            catch { return false; }
        }

        // ── cancel inside an entry with several packages ───────────────────────

        private static void CancelInsideEntryChecks()
        {
            using (var server = new TestHttpServer())
            using (var cts = new System.Threading.CancellationTokenSource())
            {
                var dbm = ManagedAddons.Entries.First(e => e.PrefKey == "ManageDBM");
                var packages = ManagedAddons.PackagesFor(dbm, Config.ForeverFlavor).ToList();
                foreach (var pkg in packages)
                {
                    var files = pkg.RequiredRoots.ToDictionary(r => r + "/" + r + ".toc", r => "x");
                    byte[] zip = MakeZip(files);
                    ManagedAddons.OverrideForTest(pkg, new ResolvedManagedPackage
                    {
                        Package = pkg, Version = "v1", Url = server.Add("/" + pkg.Key + ".zip", zip),
                        Sha256 = Sha256Hex(zip), Checked = true,
                    });
                }
                string addons = NewAddOns("cancelentry");
                List<PackageResult> res;
                using (var gh = new GitHubClient())
                    res = ManagedAddonInstaller.InstallEntryAsync(addons, Config.ForeverFlavor, dbm, gh, new InstallManifest(),
                        p => { if (p.Phase == "done") cts.Cancel(); }, force: false, cancel: cts.Token).GetAwaiter().GetResult();
                Check("cancel after the first package: its result is kept",
                      res.Count == 1 && res[0].Outcome == PackageOutcome.Installed && packages.Count > 1);
                ManagedAddons.ResetResolution();
            }
        }

        // ── 8. install from a loopback server ──────────────────────────────────

        internal static byte[] MakeZip(IDictionary<string, string> files)
        {
            using (var ms = new MemoryStream())
            {
                using (var zip = new ZipArchive(ms, ZipArchiveMode.Create, true))
                    foreach (var kv in files)
                        using (var w = new StreamWriter(zip.CreateEntry(kv.Key).Open()))
                            w.Write(kv.Value);
                return ms.ToArray();
            }
        }

        internal static string Sha256Hex(byte[] data)
        {
            using (var sha = SHA256.Create())
                return BitConverter.ToString(sha.ComputeHash(data)).Replace("-", "").ToLowerInvariant();
        }

        private static string Md5Hex(byte[] data)
        {
            using (var md5 = MD5.Create())
                return BitConverter.ToString(md5.ComputeHash(data)).Replace("-", "").ToLowerInvariant();
        }

        private static List<PackageResult> InstallOne(string addons, ManagedEntry entry, ManagedPackage pkg,
                                                      ResolvedManagedPackage resolved, InstallManifest manifest,
                                                      Action<InstallProgress> progress = null)
        {
            ManagedAddons.OverrideForTest(pkg, resolved);
            using (var gh = new GitHubClient())
                return ManagedAddonInstaller.InstallEntryAsync(addons, Config.ForeverFlavor, entry, gh, manifest,
                                                              progress ?? (_ => { }), force: false).GetAwaiter().GetResult();
        }

        private static void InstallChecks()
        {
            using (var server = new TestHttpServer())
            {
                var entry = ManagedAddons.Entries.First(e => e.PrefKey == "ManageQuestie");
                var pkg = Pkg("CurseQuestie");

                byte[] good = MakeZip(new Dictionary<string, string>
                {
                    ["Questie/Questie.toc"] = "## Interface: 16001",
                    ["QuestieDB/QuestieDB.toc"] = "## Interface: 16001",
                    ["QuestieExtra/QuestieExtra.toc"] = "## Interface: 16001",
                });
                string url = server.Add("/questie.zip", good);
                string addons = NewAddOns("install");
                var manifest = new InstallManifest();

                var res = InstallOne(addons, entry, pkg, new ResolvedManagedPackage
                {
                    Package = pkg, Version = "v1", Url = url, Sha256 = Sha256Hex(good), Checked = true,
                }, manifest);
                Check("package with a new folder installs", res.Count == 1 && res[0].Outcome == PackageOutcome.Installed);
                Check("new folder reported", res.Count == 1 && res[0].NewFolders.Contains("QuestieExtra"));
                Check("new folder on disk", File.Exists(Path.Combine(addons, "QuestieExtra", "QuestieExtra.toc")));
                Check("version recorded", manifest.GetTag("CurseQuestie") == "v1");

                res = InstallOne(addons, entry, pkg, new ResolvedManagedPackage
                {
                    Package = pkg, Version = "v2", Url = url, Sha256 = Sha256Hex(good), Checked = true,
                }, manifest);
                Check("existing extra folder is not reported again", res.Count == 1 && res[0].NewFolders.Count == 0);

                res = InstallOne(addons, entry, pkg, new ResolvedManagedPackage
                {
                    Package = pkg, Version = "v2", Url = url, Sha256 = Sha256Hex(good), Checked = true,
                }, manifest);
                Check("same version again: current", res.Count == 1 && res[0].Outcome == PackageOutcome.Current);

                res = InstallOne(addons, entry, pkg, new ResolvedManagedPackage
                {
                    Package = pkg, Version = "v3", Url = url, Sha256 = Sha, Checked = true,
                }, manifest);
                Check("wrong sha256: failed with reason", res.Count == 1 && res[0].Outcome == PackageOutcome.Failed
                                                          && !string.IsNullOrEmpty(res[0].Reason));
                Check("wrong sha256: version not recorded", manifest.GetTag("CurseQuestie") == "v2");

                res = InstallOne(addons, entry, pkg, new ResolvedManagedPackage
                {
                    Package = pkg, Version = "v3", Url = url, Md5 = "00000000000000000000000000000000", Checked = true,
                }, manifest);
                Check("wrong md5: failed", res.Count == 1 && res[0].Outcome == PackageOutcome.Failed);

                res = InstallOne(addons, entry, pkg, new ResolvedManagedPackage
                {
                    Package = pkg, Version = "v3", Url = url, Md5 = Md5Hex(good), Checked = true,
                }, manifest);
                Check("right md5: installed", res.Count == 1 && res[0].Outcome == PackageOutcome.Installed);

                byte[] foreign = MakeZip(new Dictionary<string, string>
                {
                    ["Questie/Questie.toc"] = "x",
                    ["QuestieDB/QuestieDB.toc"] = "x",
                    ["SkuEvil/SkuEvil.toc"] = "x",
                });
                string furl = server.Add("/foreign.zip", foreign);
                res = InstallOne(addons, entry, pkg, new ResolvedManagedPackage
                {
                    Package = pkg, Version = "v4", Url = furl, Sha256 = Sha256Hex(foreign), Checked = true,
                }, manifest);
                Check("Sku folder in a package: failed", res.Count == 1 && res[0].Outcome == PackageOutcome.Failed
                                                         && res[0].Reason.Contains("SkuEvil"));
                Check("Sku folder not written", !Directory.Exists(Path.Combine(addons, "SkuEvil")));

                byte[] noToc = MakeZip(new Dictionary<string, string>
                {
                    ["Questie/Questie.toc"] = "x",
                    ["QuestieDB/QuestieDB.toc"] = "x",
                    ["QuestieExtra/readme.txt"] = "x",
                });
                string nurl = server.Add("/notoc.zip", noToc);
                res = InstallOne(addons, entry, pkg, new ResolvedManagedPackage
                {
                    Package = pkg, Version = "v5", Url = nurl, Sha256 = Sha256Hex(noToc), Checked = true,
                }, manifest);
                Check("folder without TOC: failed", res.Count == 1 && res[0].Outcome == PackageOutcome.Failed);

                res = InstallOne(addons, entry, pkg, new ResolvedManagedPackage
                {
                    Package = pkg, Version = "v6", Url = server.BaseUrl + "/missing.zip", Checked = true,
                }, manifest);
                Check("download error: failed with reason", res.Count == 1 && res[0].Outcome == PackageOutcome.Failed
                                                            && !string.IsNullOrEmpty(res[0].Reason));
                Check("download error: reason without English exception text",
                      res.Count == 1 && res[0].Reason != null && !res[0].Reason.Contains("Response status"));

                res = InstallOne(addons, entry, pkg, new ResolvedManagedPackage
                {
                    Package = pkg, Version = pkg.PinVersion, Url = url, Checked = false,
                }, manifest);
                Check("unchecked and installed: nothing replaced", res.Count == 1 && res[0].Outcome == PackageOutcome.Unchecked
                                                                   && manifest.GetTag("CurseQuestie") == "v3");
                ManagedAddons.ResetResolution();
            }
        }

        // ── review findings ────────────────────────────────────────────────────

        private static void ReviewDowngradeChecks()
        {
            ManagedAddons.ResetResolution();
            var questie = ManagedAddons.Entries.First(e => e.PrefKey == "ManageQuestie");
            string addons = NewAddOns("partial");
            Directory.CreateDirectory(Path.Combine(addons, "Questie"));
            var manifest = new InstallManifest();
            manifest.SetTag("CurseQuestie", "bundle/v12.20.0+v1.1.14");
            Check("unchecked, one folder missing: no built-in over a newer install",
                  !ManagedAddons.EntryNeedsWork(addons, Config.ForeverFlavor, manifest, questie));

            string era = "{\"key\":\"CurseDetails\",\"clients\":[\"era\"],\"version\":\"1\"," +
                         "\"url\":\"https://edge.forgecdn.net/files/1/2/D.zip\",\"sha256\":\"" + Sha + "\"}";
            ManagedAddons.ApplyPinList(ManagedSources.ParsePinList(PinJson(era)));
            var details = ManagedAddons.Entries.First(e => e.PrefKey == "ManageDetails");
            Directory.CreateDirectory(Path.Combine(addons, "Details"));
            Directory.CreateDirectory(Path.Combine(addons, "Details_DataStorage"));
            manifest.SetTag("CurseDetails", "20261210.1");
            Check("list without an entry for the client: no downgrade",
                  !ManagedAddons.EntryNeedsWork(addons, Config.ForeverFlavor, manifest, details));

            ManagedAddons.ResetResolution();
            ManagedAddons.ApplyPinList(new List<PinEntry>());
            var gtfo = ManagedAddons.Entries.First(e => e.PrefKey == "ManageGTFO");
            Directory.CreateDirectory(Path.Combine(addons, "GTFO"));
            manifest.SetTag("CurseGTFO", "6.13");
            Check("list loaded but WoWInterface silent: GTFO unchecked",
                  !ManagedAddons.Resolved(Pkg("CurseGTFO"), Config.ForeverFlavor).Checked);
            Check("list loaded but WoWInterface silent: installed GTFO kept",
                  !ManagedAddons.EntryNeedsWork(addons, Config.ForeverFlavor, manifest, gtfo));

            ManagedAddons.ApplyGitHubTag(Pkg("CurseQuestie"), "bundle/v12.20.0+v1.1.14", null);
            Directory.CreateDirectory(Path.Combine(addons, "QuestieDB"));
            var st = ManagedAddons.EntryStatus(addons, Config.ForeverFlavor, manifest, questie);
            Check("checked and current: status current", st.Count == 1 && st[0].Outcome == PackageOutcome.Current);
            ManagedAddons.ResetResolution();
        }

        private static void ReviewAddressChecks()
        {
            string Entry(string url) => PinJson("{\"key\":\"CurseDetails\",\"clients\":[\"forever\"],\"version\":\"1\"," +
                                                "\"url\":\"" + url + "\",\"sha256\":\"" + Sha + "\"}");
            Check("pin list: other port refused", ManagedSources.ParsePinList(Entry("https://edge.forgecdn.net:8443/a.zip")) == null);
            Check("pin list: user info refused", ManagedSources.ParsePinList(Entry("https://x@edge.forgecdn.net/a.zip")) == null);
            Check("pin list: look-alike host refused", ManagedSources.ParsePinList(Entry("https://edge.forgecdn.net.evil.example/a.zip")) == null);
            Check("pin list: version with quote refused", ManagedSources.ParsePinList(
                PinJson("{\"key\":\"CurseDetails\",\"clients\":[\"forever\"],\"version\":\"1\\\",x\",\"url\":\"https://edge.forgecdn.net/a.zip\",\"sha256\":\"" + Sha + "\"}")) == null);

            var other = ManagedSources.ParseWowInterfaceDetails(GtfoJson.Replace("id=17996&", "id=1&").Replace("getfile.php", "other.php"), 17996);
            Check("WoWInterface: another project or path in the answer is not used",
                  other != null && other.Url == "https://cdn.wowinterface.com/downloads/getfile.php?id=17996");
            Check("WoWInterface: id as text refused",
                  ManagedSources.ParseWowInterfaceDetails(GtfoJson.Replace("\"id\":17996", "\"id\":\"17996\""), 17996) == null);
            foreach (var bad in new[] { "6.13\\n", "6 13", "6.13\\\",\\\"Sku", new string('1', 81), "a/../x" })
                Check($"WoWInterface: version '{bad}' refused",
                      ManagedSources.ParseWowInterfaceDetails(GtfoJson.Replace("\"version\":\"6.13\"", "\"version\":\"" + bad + "\""), 17996) == null);
            Check("WoWInterface: checksum with newline refused",
                  ManagedSources.ParseWowInterfaceDetails(GtfoJson.Replace("bb981b\"", "bb981b\\n\""), 17996) == null);
        }

        private static void ReviewReleaseJsonChecks()
        {
            ManagedAddons.ResetResolution();
            var pkg = Pkg("DBMRaidsVanilla");
            string twoFiles =
                "{\"releases\":[{\"filename\":\"X-Forever.zip\",\"nolib\":false,\"metadata\":[{\"flavor\":\"forever\"}]}," +
                "{\"filename\":\"X-Classic.zip\",\"nolib\":false,\"metadata\":[{\"flavor\":\"classic\"}]}]}";
            ManagedAddons.ApplyGitHubTag(pkg, "r900", twoFiles);
            Check("era gets the classic file", ManagedAddons.Resolved(pkg, Config.EraFlavor).Url.EndsWith("/X-Classic.zip"));
            Check("forever gets the forever file", ManagedAddons.Resolved(pkg, Config.ForeverFlavor).Url.EndsWith("/X-Forever.zip"));

            var questie = Pkg("CurseQuestie");
            ManagedAddons.ApplyGitHubTag(questie, "bundle/v12.20.0+v1.1.14",
                "{\"releases\":[{\"filename\":\"Questie-v12.20.0+v1.1.14.zip\",\"nolib\":false,\"metadata\":[{\"flavor\":\"forever\"}]}]}");
            Check("questie address escaped", ManagedAddons.Resolved(questie, Config.ForeverFlavor).Url ==
                  "https://github.com/Questie/Questie/releases/download/bundle%2Fv12.20.0%2Bv1.1.14/Questie-v12.20.0%2Bv1.1.14.zip");
            ManagedAddons.ResetResolution();

            foreach (var bad in new[] { "a.exe", "a%2F..%2Fb.zip", "a\\b.zip", "a.zip\n", new string('a', 197) + ".zip", "a..b.zip" })
                Check($"asset name '{bad.Replace("\n", "\\n")}' refused", !ManagedSources.IsSafeAssetName(bad));

            Check("nolib as text skipped", ManagedSources.PickReleaseFile(
                "{\"releases\":[{\"filename\":\"N.zip\",\"nolib\":\"true\",\"metadata\":[{\"flavor\":\"forever\"}]}]}", "forever") == null);
            Check("metadata as text: null, no exception", ManagedSources.PickReleaseFile(
                "{\"releases\":[{\"filename\":\"N.zip\",\"nolib\":false,\"metadata\":\"x\"}]}", "forever") == null);
            Check("filename as number: null", ManagedSources.PickReleaseFile(
                "{\"releases\":[{\"filename\":5,\"nolib\":false,\"metadata\":[{\"flavor\":\"forever\"}]}]}", "forever") == null);
            Check("releases as object: null", ManagedSources.PickReleaseFile("{\"releases\":{}}", "forever") == null);

            string deep = "{\"releases\":" + new string('[', 150) + new string(']', 150) + "}" + new string('x', 5000);
            Check("deep json: null", ManagedSources.PickReleaseFile(deep, "forever") == null);
            Check("deep json: short log line", Logger.LastLine.Length < 400);
        }

        private static void ReviewFolderChecks()
        {
            var questie = Pkg("CurseQuestie");
            Check("name with comma refused", ManagedSources.ClassifyRoot("A,B", questie, true) == RootVerdict.Refused);
            Check("name with semicolon refused", ManagedSources.ClassifyRoot("A;B", questie, true) == RootVerdict.Refused);
            foreach (var bad in new[] { "A}B", "A{B", "A\"B", "A\tB", "A B", "A.", new string('A', 101) })
                Check($"name '{bad.Replace("\t", "\\t")}' refused", ManagedSources.ClassifyRoot(bad, questie, true) == RootVerdict.Refused);
            Check("name with ! accepted", ManagedSources.ClassifyRoot("!LibFoo", questie, true) == RootVerdict.NewFolder);

            using (var server = new TestHttpServer())
            {
                var entry = ManagedAddons.Entries.First(e => e.PrefKey == "ManageQuestie");
                string addons = NewAddOns("foreign");
                Directory.CreateDirectory(Path.Combine(addons, "Bagnon"));
                File.WriteAllText(Path.Combine(addons, "Bagnon", "Bagnon.toc"), "mine");
                var manifest = new InstallManifest();

                byte[] withBagnon = MakeZip(new Dictionary<string, string>
                {
                    ["Questie/Questie.toc"] = "x", ["QuestieDB/QuestieDB.toc"] = "x", ["Bagnon/Bagnon.toc"] = "theirs",
                });
                var res = InstallOne(addons, entry, questie, new ResolvedManagedPackage
                {
                    Package = questie, Version = "v1", Url = server.Add("/b.zip", withBagnon), Sha256 = Sha256Hex(withBagnon), Checked = true,
                }, manifest);
                Check("existing foreign folder: failed", res.Count == 1 && res[0].Outcome == PackageOutcome.Failed
                                                         && res[0].Reason.Contains("Bagnon"));
                Check("existing foreign folder untouched", File.ReadAllText(Path.Combine(addons, "Bagnon", "Bagnon.toc")) == "mine");

                Directory.CreateDirectory(Path.Combine(addons, "QuestieExtra"));
                byte[] withLib = MakeZip(new Dictionary<string, string>
                {
                    ["Questie/Questie.toc"] = "x", ["QuestieDB/QuestieDB.toc"] = "x",
                    ["QuestieExtra/QuestieExtra.toc"] = "x", ["LibFoo/LibFoo.toc"] = "x",
                });
                string url = server.Add("/lib.zip", withLib);
                res = InstallOne(addons, entry, questie, new ResolvedManagedPackage
                {
                    Package = questie, Version = "v2", Url = url, Sha256 = Sha256Hex(withLib), Checked = true,
                }, manifest);
                Check("existing folder named after the package and new folder: installed",
                      res.Count == 1 && res[0].Outcome == PackageOutcome.Installed && res[0].NewFolders.SequenceEqual(new[] { "LibFoo" }));
                res = InstallOne(addons, entry, questie, new ResolvedManagedPackage
                {
                    Package = questie, Version = "v3", Url = url, Sha256 = Sha256Hex(withLib), Checked = true,
                }, manifest);
                Check("own new folder from an earlier run: installed again",
                      res.Count == 1 && res[0].Outcome == PackageOutcome.Installed);

                // A run that fails after writing a new folder must still record it, on disk.
                string addons2 = NewAddOns("recorded");
                Directory.CreateDirectory(Path.Combine(addons2, "Questie"));
                Directory.CreateDirectory(Path.Combine(addons2, "QuestieDB"));
                var manifest2 = new InstallManifest();
                using (File.Open(Path.Combine(addons2, "Questie", "Questie.toc"), FileMode.Create, FileAccess.ReadWrite, FileShare.None))
                {
                    res = InstallOne(addons2, entry, questie, new ResolvedManagedPackage
                    {
                        Package = questie, Version = "v1", Url = url, Sha256 = Sha256Hex(withLib), Checked = true,
                    }, manifest2);
                }
                Check("failure after writing a new folder: failed", res.Count == 1 && res[0].Outcome == PackageOutcome.Failed);
                Check("failure after writing a new folder: folder recorded on disk",
                      (InstallManifest.Load(addons2).GetTag("CurseQuestie/roots") ?? "").Split(';').Contains("LibFoo"));
                res = InstallOne(addons2, entry, questie, new ResolvedManagedPackage
                {
                    Package = questie, Version = "v1", Url = url, Sha256 = Sha256Hex(withLib), Checked = true,
                }, InstallManifest.Load(addons2));
                Check("next run accepts its own folder", res.Count == 1 && res[0].Outcome == PackageOutcome.Installed);
                ManagedAddons.ResetResolution();
            }
        }

        private static void ReviewSummaryChecks()
        {
            var partial = new List<PackageResult>
            {
                new PackageResult { DisplayName = "Sku-Ever", Outcome = PackageOutcome.Installed, Version = "0.82" },
                new PackageResult { DisplayName = "Details", Outcome = PackageOutcome.Current },
            };
            var lines = RunSummary.ClientLines("WoW Forever", partial, completed: false);
            Check("cancelled client: first line says incomplete", lines[0].StartsWith("Unvollständig"));
            Check("cancelled client: no 'already current' line", !string.Join("\n", lines).Contains("bereits aktuell"));
            var failedAndUnchecked = new List<PackageResult>
            {
                new PackageResult { DisplayName = "Questie", Outcome = PackageOutcome.Failed, Reason = "x" },
                new PackageResult { DisplayName = "GTFO", Outcome = PackageOutcome.Unchecked },
            };
            Check("failure outranks unchecked", RunSummary.ClientLines("WoW Forever", failedAndUnchecked)[0].StartsWith("Mit Problemen"));
            Check("failure outranks cancelled", RunSummary.ClientLines("WoW Forever", failedAndUnchecked, completed: false)[0].StartsWith("Mit Problemen"));
            Check("spoken verdict agrees", RunSummary.Verdict(failedAndUnchecked) == "Problems"
                  && Loc.Format("status.client" + RunSummary.Verdict(failedAndUnchecked), "X").StartsWith("Mit Problemen"));
            Check("cancelled client, nothing done: says nothing changed",
                  RunSummary.ClientLines("WoW Forever", new List<PackageResult>(), completed: false)[0]
                  == Loc.Format("summary.clientCancelledEmpty", "WoW Forever"));
            Check("cancelled client, nothing done: no 'already current'",
                  !string.Join("\n", RunSummary.ClientLines("WoW Forever", new List<PackageResult>(), completed: false)).Contains("bereits aktuell"));

            Check("headline: failure wins", RunSummary.Headline(failed: true, cancelled: true, hasWork: true, anyUnchecked: true)
                  == Loc.Get("summary.headline.problems"));
            Check("headline: cancelled", RunSummary.Headline(false, true, true, false) == Loc.Get("summary.headline.cancelled"));
            Check("headline: cancelled before anything was done",
                  RunSummary.Headline(false, true, true, false, anythingDone: false) == Loc.Get("summary.headline.cancelledNothing"));
            Check("headline: work done", RunSummary.Headline(false, false, true, true) == Loc.Get("summary.headline.done"));
            Check("headline: nothing checked is not 'up to date'",
                  RunSummary.Headline(false, false, false, true) == Loc.Get("summary.headline.unchecked"));
            Check("headline: up to date", RunSummary.Headline(false, false, false, false) == Loc.Get("summary.headline.upToDate"));

            var primary = Config.CoreAddons.First(a => a.IsPrimary);
            var engine = Config.CoreAddons.First(a => a.FollowsMain);
            var companion = Config.CoreAddons.First(a => !a.IsPrimary && !a.FollowsMain);
            Check("Sku without a checked version: unchecked", RunSummary.UnchangedOutcome(primary, false) == PackageOutcome.Unchecked);
            Check("engine without a checked version: unchecked", RunSummary.UnchangedOutcome(engine, false) == PackageOutcome.Unchecked);
            Check("companion on its fixed tag: current", RunSummary.UnchangedOutcome(companion, false) == PackageOutcome.Current);
            Check("Sku with a checked version: current", RunSummary.UnchangedOutcome(primary, true) == PackageOutcome.Current);
        }

        private static void AccessibilityChecks()
        {
            var order = new List<PackageResult>
            {
                new PackageResult { DisplayName = "Sku-Ever (main addon)", Outcome = PackageOutcome.Installed, Version = "0.82" },
                new PackageResult { DisplayName = "Pack A", Group = "Sku-Ever-Datenpakete", Outcome = PackageOutcome.Installed, Version = "0.82" },
                new PackageResult { DisplayName = "Pack B", Group = "Sku-Ever-Datenpakete", Outcome = PackageOutcome.Installed, Version = "0.82" },
                new PackageResult { DisplayName = "Questie", Outcome = PackageOutcome.Installed, Version = "12" },
            };
            var ordered = RunSummary.ClientLines("WoW Forever", order);
            Check("group line where its first pack stands", ordered.Count == 4 && ordered[2].Contains("Sku-Ever-Datenpakete") && ordered[3].Contains("Questie"));

            var parts = new List<PackageResult>
            {
                new PackageResult { DisplayName = "Deadly Boss Mods (DBM-Core)", Outcome = PackageOutcome.Unchecked },
                new PackageResult { DisplayName = "Deadly Boss Mods (DBM-Party-BC)", Outcome = PackageOutcome.Unchecked },
                new PackageResult { DisplayName = "BugSack + BugGrabber (BugSack)", Outcome = PackageOutcome.Unchecked },
            };
            var unchecked1 = RunSummary.ClientLines("WoW Forever", parts)[1];
            Check("unchecked line names each addon once, without package names",
                  !unchecked1.Contains("DBM-Core") && unchecked1.IndexOf("Deadly Boss Mods") == unchecked1.LastIndexOf("Deadly Boss Mods")
                  && unchecked1.Contains("BugSack + BugGrabber"));

            var offline = new List<PackageResult>
            {
                new PackageResult { DisplayName = "Sku-Ever (main addon)", Outcome = PackageOutcome.Unchecked },
            };
            for (int i = 0; i < 20; i++)
                offline.Add(new PackageResult { DisplayName = "Engine " + i, Group = "Sku-Ever-Datenpakete", Outcome = PackageOutcome.Unchecked });
            offline.Add(new PackageResult { DisplayName = "Questie", Outcome = PackageOutcome.Unchecked });
            offline.Add(new PackageResult { DisplayName = "GTFO", Outcome = PackageOutcome.Unchecked });
            var lines = RunSummary.ClientLines("WoW Forever", offline);
            Console.WriteLine("      " + string.Join("\n      ", lines));
            Check("unchecked client is not called successful", !lines[0].StartsWith("Erfolgreich") && lines[0].Contains("WoW Forever"));
            Check("all unchecked addons in one line", lines.Count == 2);
            Check("a group is named once", lines.Count == 2 && lines[1].Contains("Sku-Ever-Datenpakete")
                  && lines[1].IndexOf("Sku-Ever-Datenpakete") == lines[1].LastIndexOf("Sku-Ever-Datenpakete")
                  && !lines[1].Contains("Engine 3"));
            Check("questie and gtfo named", lines.Count == 2 && lines[1].Contains("Questie") && lines[1].Contains("GTFO"));

            var update = new List<PackageResult>
            {
                new PackageResult { DisplayName = "Sku-Ever (main addon)", Outcome = PackageOutcome.Installed, Version = "0.82" },
            };
            for (int i = 0; i < 20; i++)
                update.Add(new PackageResult { DisplayName = "Engine " + i, Group = "Sku-Ever-Datenpakete", Outcome = PackageOutcome.Installed, Version = "0.82" });
            lines = RunSummary.ClientLines("WoW Forever", update);
            Console.WriteLine("      " + string.Join("\n      ", lines));
            Check("installed group in one line with its count", lines.Count == 3 && lines[2].Contains("Sku-Ever-Datenpakete") && lines[2].Contains("20"));

            var failed = new List<PackageResult>
            {
                new PackageResult { DisplayName = "Questie", Outcome = PackageOutcome.Failed, Reason = "Zugriff verweigert." },
            };
            lines = RunSummary.ClientLines("WoW Forever", failed);
            Check("no double full stop after a reason", lines.Count == 2 && !lines[1].Contains(".."));

            // Opening screen: without the newest release Sku is not called up to date.
            string addons = NewAddOns("opening");
            Directory.CreateDirectory(Path.Combine(addons, "Sku"));
            File.WriteAllText(Path.Combine(addons, "Sku", "Sku.toc"), "## Interface: 16001\n## Version: 0.81\n");
            var target = new InstallTarget { Product = Config.ForeverFlavor, AddOnsPath = addons };
            target.RefreshInstalledVersion();
            bool before = Config.MainVersionChecked;
            try
            {
                Config.MainVersionChecked = false;
                string line = target.StatusLine();
                Console.WriteLine("      " + line);
                Check("opening screen: not called up to date when unchecked", !line.StartsWith("Aktuell") && line.Contains("0.81"));
                Config.MainVersionChecked = true;
                Check("opening screen: up to date when checked", target.StatusLine().StartsWith("Aktuell"));
            }
            finally { Config.MainVersionChecked = before; }
        }
    }
}
