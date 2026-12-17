using System;
using System.Collections.Generic;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Text;

namespace SkuInstaller
{
    /// <summary>
    /// Offline checks for the partial update ("SkuSelfTest deltachecks"): only
    /// changed files of an installed Sku addon are fetched from the release zip
    /// with HTTP range requests, everything else falls back to the full
    /// download. Runs against the loopback <see cref="TestHttpServer"/>.
    /// </summary>
    internal static class DeltaChecks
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
            _root = Path.Combine(Path.GetTempPath(), "SkuDeltaChecks");
            if (Directory.Exists(_root)) Directory.Delete(_root, true);
            Directory.CreateDirectory(_root);
            try
            {
                Section("zip directory", DirectoryChecks);
                Section("only changed files", ChangedOnlyChecks);
                Section("fallbacks", FallbackChecks);
                Section("through the installer", InstallerChecks);
                Section("review findings", ReviewChecks);
            }
            finally
            {
                try { Directory.Delete(_root, true); } catch { }
            }
            Console.WriteLine();
            Console.WriteLine(_fails == 0 ? "DELTACHECKS: ALL PASS" : $"DELTACHECKS: {_fails} FAILURE(S)");
            if (_fails > 0) Environment.ExitCode = 1;
        }

        // ── helpers ────────────────────────────────────────────────────────────

        private static string Big(char c, int n) => new string(c, n);

        /// <summary>Version 1 of a fake addon "SkuTest": code, a sub folder and a large media file.</summary>
        private static Dictionary<string, string> V1() => new Dictionary<string, string>
        {
            ["SkuTest/SkuTest.toc"] = "## Interface: 16001\n## Version: 1\n",
            ["SkuTest/a.lua"] = "-- a v1\n" + Big('a', 3000),
            ["SkuTest/b.lua"] = "-- b v1\n" + Big('b', 3000),
            ["SkuTest/sub/c.lua"] = "-- c v1\n" + Big('c', 3000),
            ["SkuTest/media/big.mp3"] = RandomText(2000000, 1),
        };

        /// <summary>Version 2: a changed, b removed, d new, everything else equal.</summary>
        private static Dictionary<string, string> V2()
        {
            var v = V1();
            v["SkuTest/a.lua"] = "-- a v2\n" + Big('A', 3100);
            v.Remove("SkuTest/b.lua");
            v["SkuTest/sub/d.lua"] = "-- d new\n";
            return v;
        }

        private static string RandomText(int n, int seed)
        {
            var rnd = new Random(seed);
            var sb = new StringBuilder(n);
            for (int i = 0; i < n; i++) sb.Append((char)('a' + rnd.Next(26)));
            return sb.ToString();
        }

        private static byte[] Zip(Dictionary<string, string> files, CompressionLevel level = CompressionLevel.Optimal,
                                  Encoding names = null)
        {
            using (var ms = new MemoryStream())
            {
                using (var zip = new ZipArchive(ms, ZipArchiveMode.Create, true, names))
                    foreach (var kv in files)
                        using (var w = new StreamWriter(zip.CreateEntry(kv.Key, level).Open()))
                            w.Write(kv.Value);
                return ms.ToArray();
            }
        }

        /// <summary>Installs a version the plain way: files written exactly as in the zip.</summary>
        private static string Installed(string name, Dictionary<string, string> files)
        {
            string addons = Path.Combine(_root, name, "AddOns");
            foreach (var kv in files)
            {
                string path = Path.Combine(addons, kv.Key.Replace('/', Path.DirectorySeparatorChar));
                Directory.CreateDirectory(Path.GetDirectoryName(path));
                File.WriteAllText(path, kv.Value);
            }
            return addons;
        }

        private static bool Matches(string addons, Dictionary<string, string> files)
        {
            string dir = Path.Combine(addons, "SkuTest");
            var onDisk = Directory.GetFiles(dir, "*", SearchOption.AllDirectories)
                .Select(f => "SkuTest/" + f.Substring(dir.Length + 1).Replace('\\', '/')).OrderBy(x => x).ToList();
            if (!onDisk.SequenceEqual(files.Keys.OrderBy(x => x))) return false;
            return files.All(kv => File.ReadAllText(Path.Combine(addons, kv.Key.Replace('/', '\\'))) == kv.Value);
        }

        private static DeltaResult Apply(TestHttpServer server, string url, string addons, bool removeOrphans = true)
        {
            using (var gh = new GitHubClient())
                return DeltaUpdate.TryApplyAsync(gh, url, Path.Combine(addons, "SkuTest"), "SkuTest",
                                                 removeOrphans, null, default(System.Threading.CancellationToken))
                                  .GetAwaiter().GetResult();
        }

        // ── 1. zip directory ───────────────────────────────────────────────────

        private static void DirectoryChecks()
        {
            byte[] zip = Zip(V1());
            var entries = ZipDirectory.Read(zip.Skip(zip.Length - Math.Min(zip.Length, 65557)).ToArray(), zip.Length,
                                            (from, count) => zip.Skip((int)from).Take(count).ToArray());
            Check("central directory read", entries != null && entries.Count == 5);
            var a = entries?.FirstOrDefault(e => e.Name == "SkuTest/a.lua");
            byte[] aBytes = Encoding.UTF8.GetBytes(V1()["SkuTest/a.lua"]);
            Check("crc32 and size from the directory", a != null && a.Crc32 == Crc32.Compute(aBytes)
                                                     && a.UncompressedSize == aBytes.Length);
            Check("crc32 of a known text", Crc32.Compute(Encoding.ASCII.GetBytes("123456789")) == 0xCBF43926u);

            byte[] zip64 = (byte[])zip.Clone();
            int eocd = zip64.Length - 22;
            zip64[eocd + 10] = 0xFF; zip64[eocd + 11] = 0xFF;     // total entries 0xFFFF -> zip64
            Check("zip64 marker gives null", ZipDirectory.Read(zip64, zip64.Length, (f, c) => zip64.Skip((int)f).Take(c).ToArray()) == null);
            Check("garbage gives null", ZipDirectory.Read(new byte[100], 100, (f, c) => new byte[c]) == null);
        }

        // ── 2. only changed files ──────────────────────────────────────────────

        private static void ChangedOnlyChecks()
        {
            using (var server = new TestHttpServer())
            {
                byte[] v2 = Zip(V2());
                string url = server.Add("/v2.zip", v2);
                string addons = Installed("changed", V1());

                server.ResetCounters();
                var r = Apply(server, url, addons);
                Check("delta applied", r != null);
                Check("installed files now equal version 2", Matches(addons, V2()));
                Check("two files written (a changed, d new)", r != null && r.FilesChanged == 2);
                Check("one file removed (b)", r != null && r.FilesRemoved == 1);
                Check("far less than the zip downloaded", server.BytesSent < v2.Length / 4);
                Check("only range requests", server.RangeRequests.Count == server.Requests);
                Check("bytes downloaded reported", r != null && r.BytesDownloaded > 0 && r.BytesDownloaded == server.BytesSent);

                server.ResetCounters();
                r = Apply(server, url, addons);
                Check("second run: nothing to write", r != null && r.FilesChanged == 0 && r.FilesRemoved == 0);

                string keep = Installed("orphans", V1());
                r = Apply(server, url, keep, removeOrphans: false);
                Check("game running: removed file left in place", r != null && File.Exists(Path.Combine(keep, "SkuTest", "b.lua")));

                byte[] stored = Zip(V2(), CompressionLevel.NoCompression);
                string surl = server.Add("/stored.zip", stored);
                string st = Installed("stored", V1());
                r = Apply(server, surl, st);
                Check("stored (uncompressed) entries work", r != null && Matches(st, V2()));

                server.Add("/redirected.zip", v2);
                string rurl = server.AddRedirect("/r/v2.zip", "/redirected.zip");
                string red = Installed("redirect", V1());
                r = Apply(server, rurl, red);
                Check("range requests survive a redirect (as GitHub does)", r != null && Matches(red, V2()));
            }
        }

        // ── 3. fallbacks ───────────────────────────────────────────────────────

        private static void FallbackChecks()
        {
            using (var server = new TestHttpServer())
            {
                byte[] v2 = Zip(V2());
                string url = server.Add("/v2.zip", v2);

                server.RangesEnabled = false;
                string a = Installed("noranges", V1());
                Check("server without ranges: no delta", Apply(server, url, a) == null);
                Check("server without ranges: files untouched", Matches(a, V1()));
                server.RangesEnabled = true;

                // Corrupt one changed entry's data while the directory keeps the right CRC.
                byte[] bad = (byte[])v2.Clone();
                var entries = ZipDirectory.Read(bad, bad.Length, (f, c) => bad.Skip((int)f).Take(c).ToArray());
                var e = entries.First(x => x.Name == "SkuTest/a.lua");
                int nameLen = BitConverter.ToUInt16(bad, (int)e.LocalHeaderOffset + 26);
                int extraLen = BitConverter.ToUInt16(bad, (int)e.LocalHeaderOffset + 28);
                bad[(int)e.LocalHeaderOffset + 30 + nameLen + extraLen + 2] ^= 0x55;
                string burl = server.Add("/bad.zip", bad);
                string b = Installed("corrupt", V1());
                Check("damaged entry: no delta", Apply(server, burl, b) == null);
                Check("damaged entry: nothing written", Matches(b, V1()));

                var many = V1();
                foreach (var key in many.Keys.ToList()) many[key] = many[key] + "x";
                string murl = server.Add("/many.zip", Zip(many));
                string m = Installed("many", V1());
                Check("more than half changed: no delta", Apply(server, murl, m) == null);

                var evil = V2();
                evil["SkuTest/../escape.lua"] = "x";
                string eurl = server.Add("/evil.zip", Zip(evil));
                string ev = Installed("evil", V1());
                Check("path outside the folder: no delta", Apply(server, eurl, ev) == null);
                Check("path outside the folder: nothing written", !File.Exists(Path.Combine(ev, "escape.lua")));

                byte[] weird = (byte[])v2.Clone();
                var we = ZipDirectory.Read(weird, weird.Length, (f, c) => weird.Skip((int)f).Take(c).ToArray())
                                     .First(x => x.Name == "SkuTest/a.lua");
                weird[(int)we.LocalHeaderOffset + 8] = 12;           // compression method bzip2
                weird[(int)we.CentralHeaderOffset + 10] = 12;
                string wurl = server.Add("/weird.zip", weird);
                string w = Installed("method", V1());
                Check("unsupported compression: no delta", Apply(server, wurl, w) == null);
                Check("unsupported compression: nothing written", Matches(w, V1()));

                Check("missing folder: no delta", Apply(server, url, Path.Combine(_root, "none", "AddOns")) == null);

                string lockedDir = Installed("locked", V1());
                using (File.Open(Path.Combine(lockedDir, "SkuTest", "a.lua"), FileMode.Open, FileAccess.Read, FileShare.None))
                {
                    var r = Apply(server, url, lockedDir);
                    Check("file in use, game closed: full download instead", r == null);
                }
            }
        }

        // ── 4. through AddonInstaller ──────────────────────────────────────────

        private static void InstallerChecks()
        {
            using (var server = new TestHttpServer())
            {
                var spec = new AddonSpec { FolderName = "SkuTest", AssetName = "SkuTest.zip", Tag = "v1", DisplayName = "Sku-Test" };
                string addons = Path.Combine(_root, "installer", "AddOns");
                Directory.CreateDirectory(addons);
                var manifest = new InstallManifest();
                AddonInstaller installer;

                byte[] v1 = Zip(V1());
                server.ResetCounters();
                using (var gh = new GitHubClient())
                {
                    installer = new AddonInstaller(addons, gh, manifest, _ => { });
                    installer.InstallAddonAsync(spec, new AssetRef { AssetName = "SkuTest.zip", Tag = "v1",
                        DownloadUrl = server.Add("/v1.zip", v1) }, force: false).GetAwaiter().GetResult();
                }
                Check("nothing installed: full download", server.RangeRequests.Count == 0 && Matches(addons, V1()));
                Check("nothing installed: no delta detail", installer.LastDelta == null);

                byte[] v2 = Zip(V2());
                server.ResetCounters();
                using (var gh = new GitHubClient())
                {
                    installer = new AddonInstaller(addons, gh, manifest, _ => { });
                    installer.InstallAddonAsync(spec, new AssetRef { AssetName = "SkuTest.zip", Tag = "v2",
                        DownloadUrl = server.Add("/v2.zip", v2) }, force: false).GetAwaiter().GetResult();
                }
                Check("installed: partial update", server.RangeRequests.Count > 0 && server.BytesSent < v2.Length / 4);
                // With the game running, files the new version dropped stay (as with the full update).
                var expected = V2();
                if (WowLocator.IsGameRunning()) expected["SkuTest/b.lua"] = V1()["SkuTest/b.lua"];
                Check("installed: files equal version 2", Matches(addons, expected));
                Check("installed: version recorded", manifest.GetTag("SkuTest") == "v2");
                Check("installed: delta detail for the summary", installer.LastDelta != null && installer.LastDelta.FilesChanged == 2);

                server.ResetCounters();
                using (var gh = new GitHubClient())
                {
                    installer = new AddonInstaller(addons, gh, manifest, _ => { });
                    installer.InstallAddonAsync(spec, new AssetRef { AssetName = "SkuTest.zip", Tag = "v2",
                        DownloadUrl = server.BaseUrl + "/v2.zip" }, force: true).GetAwaiter().GetResult();
                }
                Check("repair: full download", server.RangeRequests.Count == 0);

                var line = RunSummary.ClientLines("WoW Forever", new List<PackageResult>
                {
                    new PackageResult { DisplayName = "Sku-Ever", Outcome = PackageOutcome.Installed, Version = "0.82",
                                        Detail = DeltaUpdate.Describe(new DeltaResult { FilesChanged = 5, BytesDownloaded = 300000 }) },
                })[1];
                Console.WriteLine("      " + line);
                Check("summary names files and size", line.Contains("5 Dateien") && line.Contains("0,3 MB"));
            }
        }

        private static void ReviewChecks()
        {
            using (var server = new TestHttpServer())
            {
                // A large table of contents lies before the fetched end of the file, as for Sku itself.
                var many = new Dictionary<string, string>();
                for (int i = 0; i < 3000; i++) many[$"SkuTest/data/file{i:0000}_with_a_long_name_to_fill_the_directory.lua"] = "x" + i;
                many["SkuTest/SkuTest.toc"] = "## Version: 1\n";
                many["SkuTest/media/big.mp3"] = RandomText(2000000, 2);
                string a = Installed("bigdir", many);
                var next = new Dictionary<string, string>(many) { ["SkuTest/data/file0001_with_a_long_name_to_fill_the_directory.lua"] = "changed" };
                var r = Apply(server, server.Add("/bigdir.zip", Zip(next)), a);
                Check("table of contents before the fetched end: partial update", r != null && r.FilesChanged == 1 && Matches(a, next));

                // Names without the UTF-8 flag: the full download reads them in the system code page.
                var umlaut = V1();
                umlaut["SkuTest/\u00c4rger.lua"] = "x";
                string u = Installed("codepage", umlaut);
                var umlaut2 = new Dictionary<string, string>(umlaut) { ["SkuTest/a.lua"] = "changed" };
                Check("non-UTF-8 names: no partial update",
                      Apply(server, server.Add("/cp.zip", Zip(umlaut2, CompressionLevel.Optimal, Encoding.GetEncoding(1252))), u) == null);
                Check("non-UTF-8 names: nothing changed", File.Exists(Path.Combine(u, "SkuTest", "\u00c4rger.lua")));

                // A linked sub folder: the partial update must not write through it.
                string j = Installed("junction", V1());
                string outside = Path.Combine(_root, "outside");
                Directory.CreateDirectory(outside);
                File.WriteAllText(Path.Combine(outside, "c.lua"), "outside");
                Directory.Delete(Path.Combine(j, "SkuTest", "sub"), true);
                var psi = new System.Diagnostics.ProcessStartInfo("cmd.exe",
                    $"/c mklink /J \"{Path.Combine(j, "SkuTest", "sub")}\" \"{outside}\"")
                    { CreateNoWindow = true, UseShellExecute = false, RedirectStandardOutput = true };
                using (var proc = System.Diagnostics.Process.Start(psi)) proc.WaitForExit();
                var jv = V1();
                jv["SkuTest/sub/c.lua"] = "changed";
                r = Apply(server, server.Add("/j.zip", Zip(jv)), j);
                Check("linked sub folder: no partial update", r == null);
                Check("linked sub folder: outside file untouched", File.ReadAllText(Path.Combine(outside, "c.lua")) == "outside");
                try { Directory.Delete(Path.Combine(j, "SkuTest", "sub")); } catch { }

                // Read-only file with the game closed: the full download (folder swap) heals it.
                string ro = Installed("readonly", V1());
                File.SetAttributes(Path.Combine(ro, "SkuTest", "a.lua"), FileAttributes.ReadOnly);
                r = Apply(server, server.Add("/v2ro.zip", Zip(V2())), ro, removeOrphans: true);
                Check("unwritable file, game closed: full download instead", r == null);
                File.SetAttributes(Path.Combine(ro, "SkuTest", "a.lua"), FileAttributes.Normal);

                // Game closed, another program holds a later file: nothing may be written at all.
                string mix = Installed("mix", V1());
                var mixV2 = V2();
                mixV2["SkuTest/sub/c.lua"] = "-- c changed\n";
                string mixUrl = server.Add("/mix.zip", Zip(mixV2));
                using (File.Open(Path.Combine(mix, "SkuTest", "sub", "c.lua"), FileMode.Open, FileAccess.Read, FileShare.None))
                {
                    r = Apply(server, mixUrl, mix, removeOrphans: true);
                    Check("held file, game closed: full download instead", r == null);
                }
                Check("held file, game closed: nothing written before", Matches(mix, V1()));

                string orphanHeld = Installed("orphanheld", V1());
                using (File.Open(Path.Combine(orphanHeld, "SkuTest", "b.lua"), FileMode.Open, FileAccess.Read, FileShare.None))
                    Check("removed file held, game closed: full download instead",
                          Apply(server, server.BaseUrl + "/v2ro.zip", orphanHeld, removeOrphans: true) == null);
                Check("removed file held: nothing written before", Matches(orphanHeld, V1()));

                string held = Installed("held", V1());
                using (File.Open(Path.Combine(held, "SkuTest", "a.lua"), FileMode.Open, FileAccess.Read, FileShare.None))
                {
                    r = Apply(server, server.BaseUrl + "/v2ro.zip", held, removeOrphans: false);
                    Check("file in use, game running: reported as in use", r != null && r.Locked == 1);
                }

                // Names that differ only in case from the installed ones are kept, not deleted.
                string cs = Installed("case", V1());
                File.Move(Path.Combine(cs, "SkuTest", "SkuTest.toc"), Path.Combine(cs, "SkuTest", "skutest.toc"));
                r = Apply(server, server.BaseUrl + "/v2ro.zip", cs);
                Check("case differs: the file stays", r != null && Directory.GetFiles(Path.Combine(cs, "SkuTest"), "*.toc").Length == 1);

                var dev = V2();
                dev["SkuTest/CON.lua"] = "x";
                Check("device name: no partial update", Apply(server, server.Add("/dev.zip", Zip(dev)), Installed("device", V1())) == null);

                string slow = Installed("progress", V1());
                int calls = 0, lastTotal = 0;
                using (var gh = new GitHubClient())
                    DeltaUpdate.TryApplyAsync(gh, server.BaseUrl + "/v2ro.zip", Path.Combine(slow, "SkuTest"), "SkuTest", true, null,
                        default(System.Threading.CancellationToken), (done, total) => { calls++; lastTotal = total; })
                        .GetAwaiter().GetResult();
                Check("comparing reports no progress for a handful of files", calls == 0);
                var manyFiles = new Dictionary<string, string>();
                for (int i = 0; i < 1200; i++) manyFiles[$"SkuTest/f{i}.lua"] = "x" + i;
                string mf = Installed("progressmany", manyFiles);
                calls = 0;
                using (var gh = new GitHubClient())
                    DeltaUpdate.TryApplyAsync(gh, server.Add("/many1200.zip", Zip(manyFiles)), Path.Combine(mf, "SkuTest"), "SkuTest", true, null,
                        default(System.Threading.CancellationToken), (done, total) => { calls++; lastTotal = total; })
                        .GetAwaiter().GetResult();
                Check("comparing reports progress every 500 files", calls == 2 && lastTotal == 1200);

                Check("one file in the wording", DeltaUpdate.Describe(new DeltaResult { FilesChanged = 1, BytesDownloaded = 1000 }).StartsWith("1 Datei "));
            }
        }
    }
}
