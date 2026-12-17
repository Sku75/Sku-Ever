using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.RegularExpressions;
using System.Web.Script.Serialization;

namespace SkuInstaller
{
    /// <summary>What happened to one managed package (or one Sku addon) in a run.</summary>
    public enum PackageOutcome
    {
        /// <summary>Downloaded and installed this run.</summary>
        Installed,
        /// <summary>Checked against its source and already on that version.</summary>
        Current,
        /// <summary>
        /// The newest version could not be determined (offline, timeout, broken
        /// source) and the installed copy was left alone. Never reported as
        /// "up to date": the installer does not know that.
        /// </summary>
        Unchecked,
        /// <summary>Tried and failed; <see cref="PackageResult.Reason"/> says why.</summary>
        Failed,
    }

    /// <summary>One line of the end-of-run summary, before it is worded.</summary>
    public class PackageResult
    {
        public string DisplayName;
        public string Key;
        public PackageOutcome Outcome;
        public string Version;
        /// <summary>Localized, short; set for <see cref="PackageOutcome.Failed"/>.</summary>
        public string Reason;
        /// <summary>Several results with the same group are read as one line (the Sku data packs).</summary>
        public string Group;
        /// <summary>Optional extra for an installed addon, e.g. "5 Dateien geändert, 0,3 MB geladen".</summary>
        public string Detail;
        /// <summary>Top-level folders this run added that the package did not list in advance.</summary>
        public List<string> NewFolders = new List<string>();
    }

    /// <summary>How a top-level folder found in a managed package's zip is treated.</summary>
    public enum RootVerdict { Expected, NewFolder, Refused }

    /// <summary>One version-list entry: a CurseForge file for one addon and one client.</summary>
    public class PinEntry
    {
        public string Key, Product, Version, Url, Sha256;
    }

    /// <summary>The current file of one WoWInterface project.</summary>
    public class WowInterfaceFile
    {
        public string Version, Url, Md5;
    }

    /// <summary>
    /// Parsing and validation of everything the installer reads about managed
    /// addons from outside its own build: a project's release.json, the version
    /// list in the Sku-Ever repository, and WoWInterface's file details. Every
    /// value that later becomes a download URL, a file name or a folder name is
    /// checked here, so a malformed or hostile document can only ever make an
    /// entry disappear, never redirect a download or a write.
    /// </summary>
    public static class ManagedSources
    {
        /// <summary>Packages the version list may set: the CurseForge-only ones.</summary>
        public static readonly string[] PinListKeys = { "CurseAtlasLootContinued", "CurseDetails", "CurseBugGrabber" };

        /// <summary>CurseForge's download hosts — the only hosts a version-list URL may name.</summary>
        public static readonly string[] PinListHosts = { "edge.forgecdn.net", "mediafilez.forgecdn.net" };

        public const string WowInterfaceHost = "cdn.wowinterface.com";

        // \z, not $: $ would also accept a trailing newline.
        private static readonly Regex SafeName = new Regex(@"^[A-Za-z0-9][A-Za-z0-9._+\-]{0,199}\z");
        private static readonly Regex SafeVersion = new Regex(@"^[A-Za-z0-9][A-Za-z0-9._+\-]{0,79}\z");
        private static readonly Regex Hex64 = new Regex(@"^[0-9a-fA-F]{64}\z");
        private static readonly Regex Hex32 = new Regex(@"^[0-9a-fA-F]{32}\z");
        // Folder names a package may bring: plain characters only ("!" for !BugGrabber),
        // nothing that could break the installer's flat manifest or the file system.
        private static readonly Regex SafeFolder = new Regex(@"^[A-Za-z0-9!_+\-][A-Za-z0-9!_.+\-]{0,99}\z");

        /// <summary>
        /// Text from outside, made fit for one log line: control characters
        /// replaced, at most 80 characters. Foreign documents must not be able to
        /// forge log lines or bloat the log the user may send for support.
        /// </summary>
        public static string Clip(object value)
        {
            string text = value?.ToString() ?? "";
            var chars = text.Take(80).Select(c => char.IsControl(c) ? ' ' : c).ToArray();
            return new string(chars) + (text.Length > 80 ? "…" : "");
        }

        /// <summary>The release.json "flavor" naming one of the installer's clients, or null.</summary>
        public static string ReleaseJsonFlavor(string product) =>
            product == Config.ForeverFlavor ? "forever"
          : product == Config.EraFlavor ? "classic"
          : product == Config.AnniversaryFlavor ? "bcc"
          : null;

        /// <summary>Client token used in the version list ("forever", "era", "anniversary") to product.</summary>
        private static string ProductForClient(string client) =>
            client == "forever" ? Config.ForeverFlavor
          : client == "era" ? Config.EraFlavor
          : client == "anniversary" ? Config.AnniversaryFlavor
          : null;

        /// <summary>A plain asset file name: no path separators, no "..", ends in .zip.</summary>
        public static bool IsSafeAssetName(string name) =>
            !string.IsNullOrEmpty(name) && SafeName.IsMatch(name) && !name.Contains("..") &&
            name.EndsWith(".zip", StringComparison.OrdinalIgnoreCase);

        private static object ParseJson(string json)
        {
            if (string.IsNullOrWhiteSpace(json)) return null;
            try { return new JavaScriptSerializer { MaxJsonLength = 4 * 1024 * 1024 }.DeserializeObject(json); }
            catch (Exception ex)
            {
                // The serializer's message can quote the input at length: log only its kind.
                Logger.Warning($"Unreadable JSON ({ex.GetType().Name}).");
                return null;
            }
        }

        private static string Str(Dictionary<string, object> d, string key) =>
            d != null && d.TryGetValue(key, out var v) ? v as string : null;

        /// <summary>
        /// The file a release.json names for one client flavor, skipping
        /// "nolib" variants (they lack the bundled libraries). Null when the
        /// document is unusable or names no file for the flavor — the caller
        /// then falls back to the package's file-name template.
        /// </summary>
        public static string PickReleaseFile(string json, string flavor)
        {
            if (string.IsNullOrEmpty(flavor)) return null;
            var root = ParseJson(json) as Dictionary<string, object>;
            if (root == null || !(root.TryGetValue("releases", out var rel) && rel is object[] releases)) return null;

            foreach (var item in releases)
            {
                var r = item as Dictionary<string, object>;
                if (r == null) continue;
                // Only a plain false counts as "with libraries"; anything else is skipped.
                if (r.TryGetValue("nolib", out var nolib) && !(nolib is bool b && !b)) continue;
                string file = Str(r, "filename");
                if (!IsSafeAssetName(file)) continue;
                if (!(r.TryGetValue("metadata", out var md) && md is object[] meta)) continue;
                if (meta.OfType<Dictionary<string, object>>().Any(m => Str(m, "flavor") == flavor))
                    return file;
            }
            return null;
        }

        /// <summary>Reads the version list given by the test switch; null when missing or unreadable.</summary>
        public static string ReadPinListFile(string path)
        {
            try
            {
                if (File.Exists(path)) return File.ReadAllText(path);
                Logger.Warning($"Version list test file not found: {path}");
                return null;
            }
            catch (Exception ex)
            {
                Logger.Warning($"Could not read version list {path}: {ex.Message}");
                return null;
            }
        }

        private static bool IsAllowedUrl(string url, IEnumerable<string> hosts)
        {
            return Uri.TryCreate(url, UriKind.Absolute, out var uri) &&
                   uri.Scheme == Uri.UriSchemeHttps && uri.IsDefaultPort &&
                   string.IsNullOrEmpty(uri.UserInfo) &&
                   hosts.Contains(uri.Host, StringComparer.OrdinalIgnoreCase);
        }

        /// <summary>
        /// Parses the version list. Returns null when the document is unusable:
        /// unreadable, wrong schema, or ANY entry that fails the checks (unknown
        /// key or client, a URL that is not https on a CurseForge download host,
        /// a malformed version or SHA-256). Every pinned package then counts as
        /// unchecked and stays as installed. Dropping only the bad entry would
        /// make its client look "checked" on the built-in pin and could
        /// downgrade a newer installed copy.
        /// </summary>
        public static List<PinEntry> ParsePinList(string json)
        {
            var root = ParseJson(json) as Dictionary<string, object>;
            if (root == null) return null;
            if (!(root.TryGetValue("schemaVersion", out var sv) && sv is int schema && schema == 1))
            {
                Logger.Warning("Version list: unknown schemaVersion — ignored.");
                return null;
            }
            if (!(root.TryGetValue("packages", out var p) && p is object[] packages)) return null;

            var result = new List<PinEntry>();
            foreach (var item in packages)
            {
                var d = item as Dictionary<string, object>;
                string key = Str(d, "key"), version = Str(d, "version"), url = Str(d, "url"), sha = Str(d, "sha256");
                bool ok = d != null && PinListKeys.Contains(key) &&
                          version != null && SafeVersion.IsMatch(version) &&
                          IsAllowedUrl(url, PinListHosts) &&
                          sha != null && Hex64.IsMatch(sha) &&
                          d.TryGetValue("clients", out var c) && c is object[];
                if (!ok)
                {
                    Logger.Warning($"Version list: entry '{Clip(key)}' rejected — list not used.");
                    return null;
                }
                foreach (var client in (object[])d["clients"])
                {
                    string product = ProductForClient(client as string);
                    if (product == null)
                    {
                        Logger.Warning($"Version list: entry '{key}' names unknown client '{Clip(client)}' — list not used.");
                        return null;
                    }
                    result.Add(new PinEntry
                    {
                        Key = key, Product = product, Version = version, Url = url, Sha256 = sha.ToLowerInvariant(),
                    });
                }
            }
            return result;
        }

        /// <summary>
        /// The current file of WoWInterface project <paramref name="id"/> from
        /// api.mmoui.com's filedetails answer: its version and MD5. The download
        /// address is not taken from the answer but built from the project id
        /// (measured 15.12.2026: it serves the same file), so the answer cannot
        /// point anywhere else. Null unless the id matches and version and MD5
        /// are well-formed.
        /// </summary>
        public static WowInterfaceFile ParseWowInterfaceDetails(string json, int id)
        {
            var arr = ParseJson(json) as object[];
            var d = arr != null && arr.Length > 0 ? arr[0] as Dictionary<string, object> : null;
            if (d == null) return null;
            if (!(d.TryGetValue("id", out var idv) && idv is int got && got == id)) return null;

            string version = Str(d, "version"), md5 = Str(d, "checksum");
            if (version == null || !SafeVersion.IsMatch(version)) return null;
            if (md5 == null || !Hex32.IsMatch(md5)) return null;
            return new WowInterfaceFile
            {
                Version = version, Md5 = md5.ToLowerInvariant(),
                Url = $"https://{WowInterfaceHost}/downloads/getfile.php?id={id}",
            };
        }

        /// <summary>
        /// Decides whether a top-level folder of a managed package may be written
        /// into AddOns. Listed folders (and the package's own prefix) are expected.
        /// Any other folder with a TOC is accepted as new — packages grow helper
        /// folders — unless its name belongs to Sku, to another managed package
        /// (also its obsolete or optional folders), to Blizzard, or is not a plain name.
        /// The package's own optional folders count as new here; the installer then
        /// writes them only where the user already has them.
        /// </summary>
        public static RootVerdict ClassifyRoot(string root, ManagedPackage pkg, bool hasToc)
        {
            if (!hasToc) return RootVerdict.Refused;
            // New folder names end up in the installer's flat manifest: plain names only.
            if (root == null || !SafeFolder.IsMatch(root) || root.EndsWith("."))
                return RootVerdict.Refused;

            if (Claims(pkg, root)) return RootVerdict.Expected;

            if (root.StartsWith("Sku", StringComparison.OrdinalIgnoreCase) ||
                root.StartsWith("Blizzard_", StringComparison.OrdinalIgnoreCase))
                return RootVerdict.Refused;
            foreach (var spec in Config.CoreAddons.Concat(Config.LanguagePacks))
                if (string.Equals(spec.FolderName, root, StringComparison.OrdinalIgnoreCase))
                    return RootVerdict.Refused;

            foreach (var other in ManagedAddons.Entries.SelectMany(e => e.Packages))
            {
                if (other == pkg) continue;
                if (Claims(other, root) || Names(other.ObsoleteRoots, root) || Names(other.OptionalRoots, root))
                    return RootVerdict.Refused;
            }
            if (Names(pkg.ObsoleteRoots, root))
                return RootVerdict.Refused;

            return RootVerdict.NewFolder;
        }

        /// <summary>Whether <paramref name="root"/> is in <paramref name="names"/> (case ignored; null = empty).</summary>
        internal static bool Names(string[] names, string root) =>
            names != null && names.Contains(root, StringComparer.OrdinalIgnoreCase);

        private static bool Claims(ManagedPackage p, string root) =>
            p.RequiredRoots.Contains(root, StringComparer.OrdinalIgnoreCase) ||
            (!string.IsNullOrEmpty(p.RootPrefix) && root.StartsWith(p.RootPrefix, StringComparison.OrdinalIgnoreCase));
    }
}
