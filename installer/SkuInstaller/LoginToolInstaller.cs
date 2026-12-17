using System;
using System.Collections.Generic;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Globalization;
using System.Reflection;
using System.Text.RegularExpressions;
using System.Threading.Tasks;

namespace SkuInstaller
{
    /// <summary>What a run did with the WoW Login Tool, for the summary.</summary>
    public enum LoginToolOutcome { Installed, Updated, Reinstalled, Current, Unchecked, Failed }

    public sealed class LoginToolResult
    {
        public LoginToolOutcome Outcome;
        /// <summary>The version now in place (after a deploy) or the installed one; null if unknown.</summary>
        public string Version;
        /// <summary>The version before an update; null if unknown or not an update.</summary>
        public string Previous;
        /// <summary>Why it failed, in the user's words.</summary>
        public string Reason;
    }

    /// <summary>
    /// Installs the WoW Login Tool (see <see cref="Config.LoginToolTag"/>). Unlike a
    /// WoW addon, the tool has several moving parts:
    ///   1. its program folder (v2\ driver + helper\SkuLoginSense.exe + data\*),
    ///      placed next to the game as &lt;WoW base&gt;\WoW Login Tool;
    ///   2. a set of login-screen textures that MUST be copied into the client's
    ///      Interface folder — the tool recognises the login/character screens by
    ///      the exact colours of these textures, and data.ini's colour tables match
    ///      THIS texture generation (old textures + new data.ini misclassify);
    ///   3. a readable-font override copied into &lt;flavor&gt;\Fonts;
    ///   4. a portable AutoHotkey v2 runtime (embedded in the installer) — a .ahk
    ///      needs AHK just to launch, so the tool cannot bootstrap this itself. The
    ///      launcher shortcut points that runtime at v2\START.ahk.
    ///
    /// Everything is best-effort: failures are logged and reported in the
    /// summary but never abort the surrounding Sku install. The newest version
    /// is read from WoW-Login-Tool.version.txt in the TBC release; an installed
    /// tool is replaced only when that is newer (or on repair, never by an older
    /// one), preserving the user's data\settings.ini, and only when none of its
    /// files is in use.
    /// </summary>
    internal static class LoginToolInstaller
    {
        /// <summary>The 5 texture folders under CopyTheContentOfThisFolderToInterface\.</summary>
        private const string InterfacePayloadFolder = "CopyTheContentOfThisFolderToInterface";

        /// <summary>
        /// The top-level folders the texture payload writes under the client's
        /// Interface\. Every generation so far has used exactly these five, and
        /// only these are copied to or swept: the zip comes from another
        /// repository, and nothing in it may reach Interface\AddOns.
        /// Shared with <see cref="LogCollector"/>'s texture report.
        /// </summary>
        internal static readonly string[] InterfaceTextureFolders =
            { "BUTTONS", "DialogFrame", "FrameGeneral", "GLUES", "HELPFRAME" };

        /// <summary>
        /// One texture standing in for the whole payload: the recolored
        /// GenericRedButton fiducial that login, charselect and every popup-row
        /// probe key on. Its absence under a client's Interface\ means screen
        /// recognition can only ever answer "unknown" — the log bundle reports
        /// it, and the tool itself checks the same path to announce the repair.
        /// </summary>
        internal const string FiducialMarkerRelPath = "BUTTONS\\128RedButton.BLP";

        /// <summary>Files/dirs in the upstream zip we don't ship (dev cruft / regenerated).</summary>
        private static readonly string[] SkipNames =
            { ".claude", "log.txt", VersionMarkerFile, TextureMarkerFile, SkippedReleaseFile, "AutoHotkeyV2.exe" };

        /// <summary>
        /// True for a path segment the payload should never carry over. Beyond the
        /// exact <see cref="SkipNames"/> this also covers the tool's rotated logs
        /// (log-1.txt … log-5.txt): the tool keeps the last few sessions beside
        /// log.txt so a relaunch cannot destroy the evidence in a bug report, and a
        /// dev machine's copies of those have no business shipping to users.
        ///
        /// Only the PAYLOAD is filtered — an existing install's own logs sit in the
        /// destination and are never touched, so an upgrade still leaves the user's
        /// history intact.
        /// </summary>
        private static bool ShouldSkipSegment(string segment)
        {
            if (SkipNames.Contains(segment, StringComparer.OrdinalIgnoreCase)) return true;
            return segment.StartsWith("log-", StringComparison.OrdinalIgnoreCase) &&
                   segment.EndsWith(".txt", StringComparison.OrdinalIgnoreCase);
        }

        /// <summary>
        /// Marker file in the tool folder recording which tool VERSION is deployed,
        /// so a re-run can tell "current" from "needs upgrade". Installs made by
        /// older installers hold a release tag instead (e.g. "v42.04") or no marker
        /// at all; those count as unknown. While files are being replaced it holds
        /// <see cref="IncompleteMarker"/>, so a copy that broke off is redone.
        /// </summary>
        private const string VersionMarkerFile = "installed-release.txt";

        /// <summary>Marker content while a deploy is under way.</summary>
        internal const string IncompleteMarker = "incomplete";

        /// <summary>
        /// Which tool version each client's recognition textures belong to, one
        /// "&lt;Interface folder&gt;|&lt;version&gt;" line per client. The tool folder
        /// is shared by every client under one WoW base, the textures are not: a
        /// tool updated from one client leaves the others' textures one generation
        /// behind, and this file is how the next client's run notices.
        /// </summary>
        private const string TextureMarkerFile = "installed-textures.txt";

        /// <summary>
        /// The published version whose zip turned out not to be newer than the
        /// installed tool (version file ahead of its zip, a withdrawn release, a
        /// tester's newer copy). Until the version file changes, neither the
        /// opening screen nor a run offers or fetches it again.
        /// </summary>
        private const string SkippedReleaseFile = "skipped-release.txt";

        private static string TempRoot => Path.Combine(Path.GetTempPath(), "SkuInstaller_logintool");

        /// <summary>
        /// Where the tool's program folder lives: &lt;WoW base&gt;\WoW Login Tool,
        /// derived from …\&lt;base&gt;\&lt;flavor&gt;\Interface\AddOns. Falls back
        /// sensibly if the path isn't the usual shape.
        /// </summary>
        internal static string ResolveToolDir(string addonsFolder)
        {
            string interfaceDir = Directory.GetParent(addonsFolder)?.FullName;               // …\Interface
            string flavorDir = interfaceDir != null ? Directory.GetParent(interfaceDir)?.FullName : null;
            string baseDir = flavorDir != null ? Directory.GetParent(flavorDir)?.FullName : null;
            string parent = baseDir ?? flavorDir ?? interfaceDir ?? addonsFolder;
            return Path.Combine(parent, Config.LoginToolFolderName);
        }

        /// <summary>True if the tool is deployed (v2\START.ahk present in its folder).</summary>
        internal static bool IsInstalled(string addonsFolder)
        {
            try { return File.Exists(Path.Combine(ResolveToolDir(addonsFolder), "v2", "START.ahk")); }
            catch { return false; }
        }

        // ── where the tool comes from ────────────────────────────────────────

        /// <summary>Test hook for SkuSelfTest: a loopback base instead of the TBC release.</summary>
        internal static string UrlBaseOverride;

        private static string UrlBase => UrlBaseOverride ??
            $"https://github.com/{Config.LoginToolRepo}/releases/download/{Config.LoginToolTag}";

        internal static string ZipUrl => UrlBase + "/" + Config.LoginToolAsset;
        internal static string VersionUrl => UrlBase + "/" + Config.LoginToolVersionAsset;

        private static volatile string _published;
        private static volatile bool _publishedResolved;

        /// <summary>The newest published tool version, or null when it could not be read.</summary>
        internal static string PublishedVersion => _published;

        /// <summary>Test hook: sets the published version as if it had been read.</summary>
        internal static void SetPublished(string version, bool resolved)
        {
            _published = version;
            _publishedResolved = resolved;
        }

        /// <summary>
        /// Reads WoW-Login-Tool.version.txt from the release. Done once at startup
        /// (alongside the other lookups, so the opening screen can name a new tool)
        /// and on demand by <see cref="Install"/> if nothing has read it yet.
        /// Any failure leaves the version unknown.
        /// </summary>
        public static void ResolvePublished(GitHubClient github, TimeSpan timeout)
        {
            string text = github.DownloadTextAsync(VersionUrl, timeout).GetAwaiter().GetResult();
            _published = ParseVersion(text);
            _publishedResolved = true;
            Logger.Info(_published != null
                ? $"WoW Login Tool: newest published version {_published}."
                : "WoW Login Tool: newest published version could not be read.");
        }

        // ── version numbers ──────────────────────────────────────────────────

        // [0-9], not \d: .NET's \d also takes Arabic-Indic or full-width digits,
        // which int.Parse then rejects.
        private static readonly Regex VersionRe = new Regex(@"^[0-9]{1,6}(\.[0-9]{1,6}){0,3}$");
        private static readonly Regex ToolVersionLine = new Regex(@"gToolVersion\s*:=\s*""([^""\r\n]{0,40})""");

        /// <summary>"4.4" from a version file or script line; null for anything else.</summary>
        internal static string ParseVersion(string text)
        {
            if (text == null) return null;
            string t = text.Trim().TrimStart('﻿').Trim();
            return t.Length <= 40 && VersionRe.IsMatch(t) ? t : null;
        }

        /// <summary>Numeric comparison of two valid versions; missing parts count as 0.</summary>
        internal static int CompareVersions(string a, string b)
        {
            var pa = a.Split('.').Select(x => int.Parse(x, CultureInfo.InvariantCulture)).ToArray();
            var pb = b.Split('.').Select(x => int.Parse(x, CultureInfo.InvariantCulture)).ToArray();
            for (int i = 0; i < Math.Max(pa.Length, pb.Length); i++)
            {
                int x = i < pa.Length ? pa[i] : 0, y = i < pb.Length ? pb[i] : 0;
                if (x != y) return x.CompareTo(y);
            }
            return 0;
        }

        /// <summary>True when <paramref name="a"/> is newer; an unknown version is older than any.</summary>
        internal static bool IsNewer(string a, string b) =>
            a != null && (b == null || CompareVersions(a, b) > 0);

        private static string Newer(string a, string b) => IsNewer(b, a) ? b : a;

        /// <summary>The version the tool itself names (gToolVersion in v2\START.ahk), or null.</summary>
        internal static string DeployedVersion(string toolDir)
        {
            try
            {
                string start = Path.Combine(toolDir, "v2", "START.ahk");
                if (!File.Exists(start) || new FileInfo(start).Length > 1024 * 1024) return null;
                var m = ToolVersionLine.Match(File.ReadAllText(start));
                return m.Success ? ParseVersion(m.Groups[1].Value) : null;
            }
            catch { return null; }
        }

        /// <summary>
        /// The installed version: the higher of the marker and the tool's own
        /// number, so a tester's hand-copied newer tool is never taken for an old
        /// one. <paramref name="incomplete"/> is set when the last copy broke off.
        /// </summary>
        internal static string InstalledVersion(string toolDir, out bool incomplete) =>
            Newer(MarkerVersion(toolDir, out incomplete), DeployedVersion(toolDir));

        /// <summary>The version the installer last deployed (its marker), or null.</summary>
        private static string MarkerVersion(string toolDir, out bool incomplete)
        {
            string marker = null;
            try
            {
                string path = Path.Combine(toolDir, VersionMarkerFile);
                if (File.Exists(path) && new FileInfo(path).Length < 1024) marker = File.ReadAllText(path).Trim();
            }
            catch { }
            incomplete = string.Equals(marker, IncompleteMarker, StringComparison.OrdinalIgnoreCase);
            return incomplete ? null : ParseVersion(marker);
        }

        /// <summary>
        /// For the opening screen: true when the tool is installed and the release
        /// holds a newer version. Unknown published version: false (nothing to say).
        /// </summary>
        internal static bool PendingUpdate(string addonsFolder, out string installed, out string published)
        {
            installed = null;
            published = _published;
            if (published == null || !IsInstalled(addonsFolder)) return false;
            string toolDir = ResolveToolDir(addonsFolder);
            installed = InstalledVersion(toolDir, out _);
            return IsNewer(published, installed) && !IsSkipped(toolDir, published);
        }

        private static bool IsSkipped(string toolDir, string published)
        {
            try
            {
                string path = Path.Combine(toolDir, SkippedReleaseFile);
                return published != null && File.Exists(path) && new FileInfo(path).Length < 1024 &&
                       ParseVersion(File.ReadAllText(path)) is string v && CompareVersions(v, published) == 0;
            }
            catch { return false; }
        }

        // ── recognition textures per client ──────────────────────────────────

        private static string TextureKey(string interfaceDir) =>
            Path.GetFullPath(interfaceDir).TrimEnd('\\', '/').ToLowerInvariant();

        private static Dictionary<string, string> ReadTextureMarkers(string toolDir, out bool exists)
        {
            var map = new Dictionary<string, string>();
            string path = Path.Combine(toolDir, TextureMarkerFile);
            exists = File.Exists(path);
            if (!exists) return map;
            try
            {
                foreach (string line in File.ReadAllLines(path))
                {
                    int bar = line.LastIndexOf('|');
                    if (bar > 0) map[line.Substring(0, bar)] = line.Substring(bar + 1).Trim();
                }
            }
            catch (Exception ex) { Logger.Warning($"Login Tool: could not read {TextureMarkerFile}: {ex.Message}"); }
            return map;
        }

        /// <summary>
        /// Records that <paramref name="interfaceDir"/> (null: a client without
        /// textures) now holds the textures of <paramref name="version"/>, or —
        /// <paramref name="copied"/> false — that this version's zip had none to give. Written
        /// after every deploy, so a client missing from the file after an update
        /// is known to be behind. Entries of other clients keep their old version.
        /// </summary>
        private static void WriteTextureMarker(string toolDir, string interfaceDir, string version, bool copied)
        {
            try
            {
                var map = ReadTextureMarkers(toolDir, out _);
                if (interfaceDir != null && version != null)
                    map[TextureKey(interfaceDir)] = copied ? version : version + NoTexturesSuffix;
                File.WriteAllLines(Path.Combine(toolDir, TextureMarkerFile),
                                   map.Select(kv => kv.Key + "|" + kv.Value));
            }
            catch (Exception ex) { Logger.Warning($"Login Tool: could not write {TextureMarkerFile}: {ex.Message}"); }
        }

        /// <summary>
        /// True when this client needs nothing copied: no textures at all, or the
        /// marker texture present and belonging to the tool version the installer
        /// last deployed (its marker — a tester's hand-copied tool does not count).
        /// An install from before the texture record (no file at all) is taken as
        /// matching — every older installer copied the textures with the tool.
        /// </summary>
        private static bool TexturesCurrent(string toolDir, string interfaceDir)
        {
            if (interfaceDir == null) return true;
            bool fiducial = File.Exists(Path.Combine(interfaceDir, FiducialMarkerRelPath));
            var map = ReadTextureMarkers(toolDir, out bool exists);
            if (!exists) return fiducial;
            map.TryGetValue(TextureKey(interfaceDir), out string entry);
            entry = entry ?? "";
            bool none = entry.EndsWith(NoTexturesSuffix, StringComparison.Ordinal);
            string v = ParseVersion(none ? entry.Substring(0, entry.Length - NoTexturesSuffix.Length) : entry);
            string deployed = MarkerVersion(toolDir, out _);
            bool sameVersion = deployed != null && v != null && CompareVersions(v, deployed) == 0;
            // "none": this version's zip had no textures, so there is nothing to copy.
            return sameVersion && (none || fiducial);
        }

        /// <summary>Texture record of a client whose zip brought no textures.</summary>
        private const string NoTexturesSuffix = " none";

        // ── the run ──────────────────────────────────────────────────────────

        /// <summary>
        /// Whether this run has to download and deploy the tool. When it does not,
        /// <paramref name="skipOutcome"/> says why: current, or unchecked (the
        /// published version could not be read and the tool stays as it is).
        /// <paramref name="skipped"/>: this published version's zip was already
        /// found not newer than the installed tool (see <see cref="SkippedReleaseFile"/>).
        /// </summary>
        internal static bool NeedsDeploy(bool present, bool incomplete, string installed, string published,
                                         bool texturesCurrent, bool force, bool skipped,
                                         out LoginToolOutcome skipOutcome)
        {
            skipOutcome = LoginToolOutcome.Current;
            if (!present || incomplete) return true;
            if (force)
                return published == null || !IsNewer(installed, published);
            if (published == null)
            {
                // Not even out-of-date textures are worth a download that could
                // not be checked against anything: "not checked", as installed.
                skipOutcome = LoginToolOutcome.Unchecked;
                return false;
            }
            if (skipped) return false;
            return installed == null || IsNewer(published, installed) || !texturesCurrent;
        }

        public static LoginToolResult Install(string addonsFolder, GitHubClient github, Action<string> announce, bool force,
                                              string product = null)
        {
            announce = announce ?? (_ => { });
            LoginToolResult result;
            try
            {
                result = InstallCore(addonsFolder, github, announce, force, product);
            }
            catch (Exception ex)
            {
                Logger.Error("WoW Login Tool install failed", ex);
                result = new LoginToolResult
                {
                    Outcome = LoginToolOutcome.Failed,
                    Reason = Loc.Get("lt.reason.error"),
                };
            }
            announce(RunSummary.LoginToolLine(result));
            Logger.Info($"WoW Login Tool: {result.Outcome} {result.Version} (was {result.Previous ?? "-"}) {result.Reason}");
            return result;
        }

        private static LoginToolResult InstallCore(string addonsFolder, GitHubClient github, Action<string> announce,
                                                   bool force, string product)
        {
            // Program folder at the WoW base; textures into …\Interface
            // (left null for a client that needs none, which skips steps 4 and 5).
            string interfaceDir = ClientNeedsTextures(product)
                ? Directory.GetParent(addonsFolder)?.FullName   // …\Interface
                : null;
            string toolDir = ResolveToolDir(addonsFolder);

            if (!_publishedResolved) ResolvePublished(github, TimeSpan.FromSeconds(15));
            string published = _published;

            bool present = File.Exists(Path.Combine(toolDir, "v2", "START.ahk"));
            bool incomplete = false;
            string installed = present ? InstalledVersion(toolDir, out incomplete) : null;
            bool texturesCurrent = present && TexturesCurrent(toolDir, interfaceDir);

            bool skipped = IsSkipped(toolDir, published);
            if (!NeedsDeploy(present, incomplete, installed, published, texturesCurrent, force, skipped, out var skip))
            {
                Logger.Info($"WoW Login Tool {installed} at {toolDir}: {skip} (published {published ?? "unknown"}" +
                            $"{(skipped ? ", its zip already found not newer" : "")}).");
                EnsureRuntimeAndShortcut(toolDir, announce);   // still make sure AHK + shortcut exist
                return new LoginToolResult { Outcome = skip, Version = installed };
            }
            Logger.Info($"WoW Login Tool at {toolDir}: installed {installed ?? (present ? "unknown" : "none")}, " +
                        $"published {published ?? "unknown"}{(force ? ", repair" : "")}{(incomplete ? ", last copy unfinished" : "")}; deploying.");

            Directory.CreateDirectory(TempRoot);
            DeleteOldDownloads();
            // Unique names: a self-test or a second installer may use the same temp folder.
            string zipPath = Path.Combine(TempRoot, Guid.NewGuid().ToString("N") + "_" + Config.LoginToolAsset);
            string staging = Path.Combine(TempRoot, "extract_" + Guid.NewGuid().ToString("N"));
            string deployed;
            try
            {
                // 1. Download.
                Logger.Info($"WoW Login Tool: downloading {ZipUrl}");
                long lastMb = -1;
                try
                {
                    github.DownloadFileAsync(ZipUrl, zipPath, (done, total) =>
                    {
                        long mb = done / 1048576;
                        if (mb == lastMb) return;                 // throttle to whole-MB steps
                        lastMb = mb;
                        string size = total > 0 ? $"{mb} / {total / 1048576} MB" : $"{mb} MB";
                        announce(Loc.Format("lt.downloading", size));
                    }).GetAwaiter().GetResult();
                }
                catch (Exception ex) when (ex is System.Net.Http.HttpRequestException ||
                                           ex is TaskCanceledException || ex is IOException)
                {
                    Logger.Warning($"WoW Login Tool: download failed: {ex.Message}");
                    return Failed(installed, Loc.Get("reason.downloadShort"));
                }

                // 2. Extract, and make sure it is the tool.
                announce(Loc.Get("lt.extracting"));
                Directory.CreateDirectory(staging);
                try { ZipFile.ExtractToDirectory(zipPath, staging); }
                catch (Exception ex) when (ex is InvalidDataException || ex is NotSupportedException ||
                                           ex is ArgumentException)
                {
                    Logger.Warning($"WoW Login Tool: the zip is damaged: {ex.Message}");
                    return Failed(installed, Loc.Get("reason.badFormat"));
                }

                string source = ResolveToolSource(staging);   // …\WoW Login Tool
                if (!File.Exists(Path.Combine(source, "v2", "START.ahk")))
                {
                    Logger.Warning("WoW Login Tool: the zip holds no v2\\START.ahk; nothing replaced.");
                    return Failed(installed, Loc.Get("reason.badFormat"));
                }
                string zipVersion = DeployedVersion(source);
                deployed = zipVersion ?? published;

                // The zip decides, not the version file: never replace a newer
                // tool (a tester's copy, or a version file ahead of its zip), and
                // do not redo the same version without a reason (repair, an
                // unfinished copy, this client's textures out of date).
                if (!incomplete && installed != null && zipVersion != null &&
                    (IsNewer(installed, zipVersion) ||
                     (!force && texturesCurrent && CompareVersions(installed, zipVersion) == 0)))
                {
                    Logger.Info($"WoW Login Tool: the zip holds {zipVersion}, installed is {installed}; nothing replaced.");
                    if (published != null)
                    {
                        try { File.WriteAllText(Path.Combine(toolDir, SkippedReleaseFile), published); }
                        catch (Exception ex) { Logger.Warning($"Login Tool: could not write {SkippedReleaseFile}: {ex.Message}"); }
                    }
                    EnsureRuntimeAndShortcut(toolDir, announce);
                    return new LoginToolResult { Outcome = LoginToolOutcome.Current, Version = installed };
                }

                // 3. Nothing is replaced while a file of the tool is in use (the
                //    tool running): a half-replaced tool — new scripts beside the
                //    old helper — could fail at the login screen, where the user
                //    has no other way through.
                string blocked = FirstBlockedFile(source, toolDir, out bool denied);
                if (blocked != null)
                    return Failed(installed, denied ? Loc.Format("lt.reason.access", blocked) : Loc.Get("lt.reason.running"));

                // 4. Deploy the program folder (minus dev cruft + the bulky
                //    Interface payload, which we route to the Interface folder
                //    below instead of leaving a duplicate copy behind). The
                //    marker says "incomplete" until every file is in place.
                announce(Loc.Get("lt.deploying"));
                Directory.CreateDirectory(toolDir);
                File.WriteAllText(Path.Combine(toolDir, VersionMarkerFile), IncompleteMarker);
                int failedFiles = CopyTree(source, toolDir, skipInterfacePayload: true);

                // 5. Copy the login-screen textures into the client's Interface.
                //    Stale files first: the copy only ever OVERWRITES, so a
                //    texture that a newer payload renamed or dropped survived
                //    every upgrade — and data.ini's colour tables only match
                //    the CURRENT generation, so a surviving old recolor is
                //    exactly the "old textures + new data.ini misclassify"
                //    case the class comment warns about. After this step the
                //    payload folders hold the current generation and nothing
                //    else.
                string interfacePayload = Path.Combine(source, InterfacePayloadFolder);
                bool texturesCopied = false;
                if (!ClientNeedsTextures(product))
                {
                    Logger.Info($"WoW Login Tool: {product} needs no textures or fonts; tool folder only.");
                }
                else if (interfaceDir == null)
                {
                    announce(Loc.Get("lt.noInterface"));
                    Logger.Warning("WoW Login Tool: Interface folder not found; textures not installed.");
                }
                else if (!Directory.Exists(interfacePayload))
                {
                    Logger.Warning("WoW Login Tool: the zip brings no textures; nothing copied to Interface.");
                }
                else
                {
                    // Anything beyond .blp in the known folders is left out — and
                    // said so in the log, since a changed payload would otherwise
                    // vanish without a trace. With no usable texture at all the
                    // old ones stay: sweeping would only leave the folders empty.
                    var textures = PayloadFiles(interfacePayload, false, texturesOnly: true).ToList();
                    foreach (string rel in PayloadFiles(interfacePayload, false).Except(textures))
                        Logger.Warning($"WoW Login Tool: {rel} in the texture part is not a .blp in a known folder; left out.");
                    if (textures.Count == 0)
                    {
                        Logger.Warning("WoW Login Tool: the texture part holds no usable texture; old textures kept.");
                    }
                    else
                    {
                        announce(Loc.Get("lt.textures"));
                        RemoveStaleFiducialTextures(interfacePayload, interfaceDir);
                        failedFiles += CopyTree(interfacePayload, interfaceDir, skipInterfacePayload: false,
                                                texturesOnly: true);
                        texturesCopied = true;
                    }
                }

                // 6. Font override: copy the readable font (shipped in the
                //    zip's fonts\ folder) into <flavor>\Fonts. The folder
                //    PRE-EXISTS with Blizzard's own *.slug data — only add
                //    our four TTFs, never delete anything.
                InstallFontOverride(source, interfaceDir, announce);

                if (failedFiles > 0)
                    return Failed(installed, Loc.Get("lt.reason.incomplete"));

                // 7. Record which tool version is now deployed (drives the
                //    skip/upgrade decision on the next run), and which version
                //    this client's textures belong to.
                string marker = Path.Combine(toolDir, VersionMarkerFile);
                if (deployed != null) File.WriteAllText(marker, deployed);
                else File.Delete(marker);
                WriteTextureMarker(toolDir, interfaceDir, deployed, texturesCopied);
            }
            finally
            {
                TryDelete(zipPath);
                SafeDeleteDir(staging);
            }

            // 8. AutoHotkey runtimes + launcher shortcut.
            EnsureRuntimeAndShortcut(toolDir, announce);
            Logger.Info($"WoW Login Tool {deployed} installed at {toolDir}.");

            var outcome = !present ? LoginToolOutcome.Installed
                        : installed == null || IsNewer(deployed, installed) ? LoginToolOutcome.Updated
                        : LoginToolOutcome.Reinstalled;
            return new LoginToolResult
            {
                Outcome = outcome, Version = deployed,
                Previous = outcome == LoginToolOutcome.Updated ? installed : null,
            };
        }

        /// <summary>Downloads left behind by a run that was killed before it could clean up.</summary>
        private static void DeleteOldDownloads()
        {
            try
            {
                foreach (string f in Directory.GetFiles(TempRoot, "*_" + Config.LoginToolAsset))
                    if (File.GetLastWriteTimeUtc(f) < DateTime.UtcNow.AddDays(-1)) TryDelete(f);
            }
            catch { }
        }

        private static LoginToolResult Failed(string installed, string reason) =>
            new LoginToolResult { Outcome = LoginToolOutcome.Failed, Version = installed, Reason = reason };

        /// <summary>
        /// The first file this deploy would replace that cannot be opened for
        /// writing right now (the running tool holds its helper and runtime), or
        /// null. <paramref name="denied"/>: refused for lack of rights rather than
        /// because it is in use.
        /// </summary>
        private static string FirstBlockedFile(string source, string toolDir, out bool denied)
        {
            denied = false;
            var targets = PayloadFiles(source, skipInterfacePayload: true)
                .Select(rel => Path.Combine(toolDir, rel))
                .Concat(new[] { Path.Combine(toolDir, "AutoHotkeyV2.exe") });
            foreach (string target in targets)
            {
                if (!File.Exists(target)) continue;
                try
                {
                    using (new FileStream(target, FileMode.Open, FileAccess.ReadWrite, FileShare.None)) { }
                }
                catch (IOException ex)
                {
                    Logger.Warning($"Login Tool: {target} is in use ({ex.Message}); nothing replaced.");
                    return target;
                }
                catch (UnauthorizedAccessException ex)
                {
                    Logger.Warning($"Login Tool: no write access to {target} ({ex.Message}); nothing replaced.");
                    denied = true;
                    return target;
                }
            }
            return null;
        }

        /// <summary>
        /// True when the tool needs its recognition textures and font override in
        /// this client. WoW Forever narrates its own login screens (the tool only
        /// moves the mouse there, see the tool's Forever mode) and draws its UI
        /// from atlases, so nothing is copied into a Forever client folder.
        /// </summary>
        internal static bool ClientNeedsTextures(string product) =>
            product != Config.ForeverFlavor;

        /// <summary>
        /// Maps the shipped readable font (fonts\AtkinsonHyperlegible-*.ttf in the
        /// zip) onto WoW's four stock font names in &lt;flavor&gt;\Fonts. Regular
        /// covers the UI/list fonts, Bold the title/large-number fonts. Takes
        /// effect on the next client start; removing the four files reverts it.
        /// </summary>
        private static void InstallFontOverride(string source, string interfaceDir, Action<string> announce)
        {
            try
            {
                string fontsPayload = Path.Combine(source, "fonts");
                string regular = Path.Combine(fontsPayload, "AtkinsonHyperlegible-Regular.ttf");
                string bold = Path.Combine(fontsPayload, "AtkinsonHyperlegible-Bold.ttf");
                if (interfaceDir == null || !File.Exists(regular) || !File.Exists(bold))
                    return;   // old zip without fonts, or no client Interface

                string flavorDir = Directory.GetParent(interfaceDir)?.FullName;
                if (flavorDir == null) return;
                string fontsDir = Path.Combine(flavorDir, "Fonts");

                announce(Loc.Get("lt.fonts"));
                Directory.CreateDirectory(fontsDir);   // pre-exists on Anniversary; created elsewhere
                File.Copy(regular, Path.Combine(fontsDir, "FRIZQT__.TTF"), overwrite: true);
                File.Copy(regular, Path.Combine(fontsDir, "ARIALN.TTF"), overwrite: true);
                File.Copy(bold, Path.Combine(fontsDir, "MORPHEUS.TTF"), overwrite: true);
                File.Copy(bold, Path.Combine(fontsDir, "skurri.ttf"), overwrite: true);
                Logger.Info($"WoW Login Tool: font override installed into {fontsDir}.");
            }
            catch (Exception ex)
            {
                // Best-effort like everything else here (fonts need write access
                // under Program Files; the installer normally runs elevated).
                Logger.Warning($"WoW Login Tool: font override failed: {ex.Message}");
            }
        }

        /// <summary>
        /// Drops the portable AutoHotkey v2 runtime next to the tool and
        /// (re)creates the launcher shortcut pointing it at v2\START.ahk. Also
        /// removes the retired v1 script + runtime from installs upgraded in place.
        /// </summary>
        private static void EnsureRuntimeAndShortcut(string toolDir, Action<string> announce)
        {
            string ahkV2Exe = Path.Combine(toolDir, "AutoHotkeyV2.exe");

            announce(Loc.Get("lt.ahk"));
            ExtractEmbedded("AutoHotkey64_v2.exe", ahkV2Exe);
            ExtractEmbedded("AutoHotkey-license.txt", Path.Combine(toolDir, "AutoHotkey-license.txt"));

            RemoveLegacyV1(toolDir);

            announce(Loc.Get("lt.shortcut"));
            Shortcut.CreateLauncher(
                lnkName: Config.LoginToolFolderName + ".lnk",
                target: ahkV2Exe,
                arguments: "\"v2\\START.ahk\"",
                workingDir: toolDir,
                description: "WoW Login Tool — audio menu for the WoW login and character screens",
                desktop: true,
                startMenu: true);
        }

        /// <summary>
        /// Best-effort removal of the retired v1 tool (top-level START.ahk, the
        /// data\includes\ scripts, and the AutoHotkey v1.1 runtime) so an install
        /// upgraded in place from an older zip does not keep dead files around.
        /// The v1 tool shared data\* with v2, so only these v1-only paths are
        /// removed — data\, v2\, helper\ and the textures stay.
        /// </summary>
        private static void RemoveLegacyV1(string toolDir)
        {
            try
            {
                TryDelete(Path.Combine(toolDir, "START.ahk"));
                TryDelete(Path.Combine(toolDir, "AutoHotkey.exe"));   // v1.1 runtime
                string v1Includes = Path.Combine(toolDir, "data", "includes");
                if (Directory.Exists(v1Includes)) SafeDeleteDir(v1Includes);
            }
            catch (Exception ex) { Logger.Warning($"Login Tool: v1 cleanup skipped: {ex.Message}"); }
        }

        /// <summary>Locate the "WoW Login Tool" folder inside the extracted staging dir.</summary>
        private static string ResolveToolSource(string staging)
        {
            string named = Path.Combine(staging, Config.LoginToolFolderName);
            if (Directory.Exists(named)) return named;

            var dirs = Directory.GetDirectories(staging);
            var files = Directory.GetFiles(staging);
            if (dirs.Length == 1 && files.Length == 0) return dirs[0];   // single wrapped root
            return staging;
        }

        /// <summary>
        /// Deletes every .blp under the payload's Interface folders that the
        /// CURRENT payload does not ship, so after the following copy the client
        /// holds exactly the current texture generation — no leftovers from
        /// older tool releases (whose colours data.ini no longer matches).
        ///
        /// Scope is deliberately tight: only files with a .blp extension, only
        /// inside <see cref="InterfaceTextureFolders"/> (BUTTONS, GLUES, … —
        /// never Interface\AddOns or anything else a user put there), matched
        /// case-insensitively by relative path. Emptied subfolders are removed
        /// too. Best-effort like the rest of this class: every deletion and
        /// every failure is logged, nothing aborts the install.
        ///
        /// Internal, not private: SkuSelfTest links this source file and drives
        /// the sweep against a throwaway folder tree ("texturesweep" mode).
        /// </summary>
        internal static void RemoveStaleFiducialTextures(string interfacePayload, string interfaceDir)
        {
            try
            {
                // The current generation's file set, as Interface-relative paths.
                var current = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
                foreach (string f in Directory.GetFiles(interfacePayload, "*", SearchOption.AllDirectories))
                    current.Add(f.Substring(interfacePayload.Length)
                        .TrimStart(Path.DirectorySeparatorChar, Path.AltDirectorySeparatorChar));

                // Only the known texture folders: a folder the payload brings
                // beyond them (AddOns, say) is neither copied nor swept.
                int removed = 0;
                foreach (string rootName in InterfaceTextureFolders)
                {
                    string root = Path.Combine(interfaceDir, rootName);
                    if (!Directory.Exists(root)) continue;

                    foreach (string file in Directory.GetFiles(root, "*", SearchOption.AllDirectories))
                    {
                        if (!file.EndsWith(".blp", StringComparison.OrdinalIgnoreCase)) continue;
                        string rel = file.Substring(interfaceDir.Length)
                            .TrimStart(Path.DirectorySeparatorChar, Path.AltDirectorySeparatorChar);
                        if (current.Contains(rel)) continue;
                        try
                        {
                            File.Delete(file);
                            removed++;
                            Logger.Info($"Login Tool: removed stale texture {rel}");
                        }
                        catch (Exception ex)
                        {
                            Logger.Warning($"Login Tool: could not remove stale texture {rel}: {ex.Message}");
                        }
                    }
                    DeleteEmptySubdirs(root);
                }
                if (removed > 0)
                    Logger.Info($"Login Tool: removed {removed} stale texture file(s) from {interfaceDir}.");
            }
            catch (Exception ex)
            {
                Logger.Warning($"Login Tool: stale-texture sweep failed: {ex.Message}");
            }
        }

        /// <summary>
        /// Removes directories under (and including) <paramref name="root"/> that
        /// hold no files, deepest first, so a folder tree the sweep emptied does
        /// not survive as dead structure. The payload copy recreates anything the
        /// current generation still needs.
        /// </summary>
        private static void DeleteEmptySubdirs(string root)
        {
            try
            {
                foreach (string dir in Directory.GetDirectories(root, "*", SearchOption.AllDirectories)
                         .OrderByDescending(d => d.Length))
                {
                    try { if (!Directory.EnumerateFileSystemEntries(dir).Any()) Directory.Delete(dir); }
                    catch { }
                }
                if (!Directory.EnumerateFileSystemEntries(root).Any())
                    Directory.Delete(root);
            }
            catch { }
        }

        /// <summary>
        /// The payload's files as paths relative to <paramref name="src"/>, minus dev
        /// cruft (see <see cref="SkipNames"/>) and, when
        /// <paramref name="skipInterfacePayload"/>, the CopyTheContentOfThisFolderToInterface
        /// tree (handled separately). <paramref name="texturesOnly"/>: only .blp files
        /// in <see cref="InterfaceTextureFolders"/>.
        /// </summary>
        private static IEnumerable<string> PayloadFiles(string src, bool skipInterfacePayload, bool texturesOnly = false)
        {
            foreach (var file in Directory.GetFiles(src, "*", SearchOption.AllDirectories))
            {
                string rel = file.Substring(src.Length)
                    .TrimStart(Path.DirectorySeparatorChar, Path.AltDirectorySeparatorChar);

                var segments = rel.Split(Path.DirectorySeparatorChar, Path.AltDirectorySeparatorChar);
                if (segments.Any(ShouldSkipSegment))
                    continue;
                if (skipInterfacePayload &&
                    segments.Length > 0 &&
                    string.Equals(segments[0], InterfacePayloadFolder, StringComparison.OrdinalIgnoreCase))
                    continue;
                // Into the game's Interface folder go only .blp textures inside the
                // known texture folders — never into AddOns or anywhere else.
                if (texturesOnly &&
                    (segments.Length < 2 ||
                     !InterfaceTextureFolders.Contains(segments[0], StringComparer.OrdinalIgnoreCase) ||
                     !rel.EndsWith(".blp", StringComparison.OrdinalIgnoreCase)))
                    continue;
                yield return rel;
            }
        }

        /// <summary>
        /// Recursively copies the payload of <paramref name="src"/> into
        /// <paramref name="dst"/>, overwriting. Returns how many files could not be
        /// written (logged each); the caller reports the run as failed then.
        /// </summary>
        private static int CopyTree(string src, string dst, bool skipInterfacePayload, bool texturesOnly = false)
        {
            Directory.CreateDirectory(dst);
            int failed = 0;
            foreach (string rel in PayloadFiles(src, skipInterfacePayload, texturesOnly).ToList())
            {
                string file = Path.Combine(src, rel);
                string target = Path.Combine(dst, rel);

                // Never clobber a completed first-start setup: the zip ships
                // data\settings.ini EMPTY (so the setup wizard runs on fresh
                // installs), but an upgrading user's filled-in settings (game
                // type, region, language, voice) must survive — the v2 driver
                // reads the same schema as v1.
                if (string.Equals(rel, "data" + Path.DirectorySeparatorChar + "settings.ini", StringComparison.OrdinalIgnoreCase))
                {
                    var existing = new FileInfo(target);
                    if (existing.Exists && existing.Length > 0)
                    {
                        Logger.Info("Login Tool: keeping existing data\\settings.ini (user setup).");
                        continue;
                    }
                }

                try
                {
                    Directory.CreateDirectory(Path.GetDirectoryName(target));
                    File.Copy(file, target, overwrite: true);
                }
                catch (IOException ex) { failed++; Logger.Warning($"Login Tool: in use, skipped {target}: {ex.Message}"); }
                catch (UnauthorizedAccessException ex) { failed++; Logger.Warning($"Login Tool: access denied, skipped {target}: {ex.Message}"); }
            }
            return failed;
        }

        /// <summary>Writes an embedded payload resource to <paramref name="destPath"/>.</summary>
        private static void ExtractEmbedded(string resourceSuffix, string destPath)
        {
            var asm = Assembly.GetExecutingAssembly();
            string res = asm.GetManifestResourceNames()
                .FirstOrDefault(n => n.EndsWith(resourceSuffix, StringComparison.OrdinalIgnoreCase));
            if (res == null)
            {
                Logger.Warning($"Login Tool: embedded resource '{resourceSuffix}' not found.");
                return;
            }

            try
            {
                Directory.CreateDirectory(Path.GetDirectoryName(destPath));
                using (var s = asm.GetManifestResourceStream(res))
                using (var f = new FileStream(destPath, FileMode.Create, FileAccess.Write, FileShare.None))
                    s.CopyTo(f);
            }
            catch (Exception ex) when (ex is IOException || ex is UnauthorizedAccessException)
            {
                // e.g. AutoHotkeyV2.exe locked because the tool is currently running,
                // or no rights: the copy already there stays in use.
                Logger.Warning($"Login Tool: could not write {destPath}: {ex.Message}");
            }
        }

        private static void TryDelete(string file)
        {
            try { if (File.Exists(file)) File.Delete(file); } catch { }
        }

        private static void SafeDeleteDir(string dir)
        {
            try { if (Directory.Exists(dir)) Directory.Delete(dir, true); }
            catch (Exception ex) { Logger.Warning($"Login Tool: could not delete {dir}: {ex.Message}"); }
        }
    }
}
