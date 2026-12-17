using System;
using System.Collections.Generic;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Security.Cryptography;
using System.Text.RegularExpressions;
using System.Threading;
using System.Threading.Tasks;

namespace SkuInstaller
{
    /// <summary>
    /// One downloadable zip inside a managed entry. A github package tracks the
    /// project's own /releases/latest; a pinned package (CurseForge-only addons)
    /// always installs the baked-in (version, url, sha256) triple. The github
    /// fallback pin covers "redirect unreachable" the same way the main addon's
    /// build-time pin does.
    /// </summary>
    public class ManagedPackage
    {
        /// <summary>Manifest key, e.g. "CurseQuestie". Same key as the macOS installer.</summary>
        public string Key;

        /// <summary>
        /// WoW product tokens this package applies to. Most zips are multi-flavor
        /// (one download serves Anniversary, Classic Era and WoW Forever); the
        /// exceptions are per-flavor release assets like Pawn's
        /// -BurningCrusade/-Classic/-Forever zips, DBM's per-era raid packages,
        /// and the Forever-only Questie/AtlasLoot packages. Null = every managed
        /// client.
        /// </summary>
        public string[] Products;

        /// <summary>Top-level zip folders that must exist and land in AddOns.</summary>
        public string[] RequiredRoots;

        public bool AppliesTo(string product) =>
            Products == null || Array.IndexOf(Products, product) >= 0;

        /// <summary>
        /// Additional top-level folders are accepted and installed when they start
        /// with this prefix (e.g. "DBM-" — a new DBM sub-folder in a future release
        /// must not fail validation). Null = only RequiredRoots are allowed.
        /// </summary>
        public string RootPrefix;

        /// <summary>"owner/repo" whose /releases/latest is tracked, or null for pinned.</summary>
        public string GitHubRepo;

        /// <summary>
        /// Asset filename with the release tag substituted, e.g. "BugSack-{tag}.zip".
        /// "{name}" is the tag without <see cref="TagPrefix"/>.
        /// </summary>
        public string AssetTemplate;

        /// <summary>
        /// Set for a repo whose release tags carry a path prefix, e.g. Questie's
        /// "bundle/v12.1.0+v1.0.6" (asset "Questie-v12.1.0+v1.0.6.zip"). Only such
        /// a package accepts tags with "/" and "+"; null = plain tags.
        /// </summary>
        public string TagPrefix;

        /// <summary>
        /// Folders of an older package of the same addon that clash with this
        /// one (both claim the same globals). Removed by exact name once this
        /// package is installed and current; symlinks are never touched.
        /// </summary>
        public string[] ObsoleteRoots;

        /// <summary>
        /// Top-level zip folders this installer never creates but keeps current
        /// where the user already has them (QuestieTrace, Questie's opt-in data
        /// collector: it opens a consent window Sku cannot read). Checked like
        /// every other folder; never recorded as the package's own, never deleted.
        /// </summary>
        public string[] OptionalRoots;

        /// <summary>Pinned/fallback version label, download URL, and its SHA-256.</summary>
        public string PinVersion;
        public string PinUrl;
        public string PinSha256;

        /// <summary>WoWInterface file id resolved through api.mmoui.com, or 0.</summary>
        public int WowInterfaceId;
    }

    /// <summary>One checkbox on the components page: a named bundle of packages.</summary>
    public class ManagedEntry
    {
        /// <summary>Preference key, e.g. "ManageQuestie". Same key as the macOS installer.</summary>
        public string PrefKey;
        public string DisplayName;
        public bool DefaultEnabled = true;
        public ManagedPackage[] Packages;
    }

    /// <summary>Where one package's download resolved to for this run.</summary>
    public class ResolvedManagedPackage
    {
        public ManagedPackage Package;
        public string Version;   // recorded in the manifest; release tag for github packages
        public string Url;
        public string Sha256;    // null when the source is a live github release (TLS + canonical URL)
        public string Md5;
        public bool Checked;
    }

    /// <summary>
    /// The well-known non-Sku addons the installer manages for the Anniversary,
    /// Classic Era and WoW Forever clients — mirror of
    /// installer/shared/addon-catalog.json "managedAnniversaryAddons"
    /// (test_catalog_parity.py holds the two in step). Most zips are multi-flavor
    /// and serve every client from one download; the per-flavor exceptions carry
    /// a Products list. GitHub is used for every
    /// addon that publishes releases there; the CurseForge CDN pins remain only
    /// for addons without GitHub releases (AtlasLoot, Details, BugGrabber); their
    /// newest files come from the version list of the newest Sku-Ever release
    /// (installer/shared/managed-addon-pins.json, see ResolveAll). GTFO comes
    /// from WoWInterface.
    /// </summary>
    public static class ManagedAddons
    {
        public static readonly List<ManagedEntry> Entries = new List<ManagedEntry>
        {
            new ManagedEntry
            {
                PrefKey = "ManageQuestie", DisplayName = "Questie",
                Packages = new[]
                {
                    new ManagedPackage
                    {
                        // Questie 12 (2026-09-23) is one multi-flavor bundle for
                        // every client, WoW Forever included: tags read
                        // "bundle/v12.x+v1.y", the asset "Questie-v12.x+v1.y.zip",
                        // and the quest data moved to a second required folder,
                        // QuestieDB. Until installer 5.5 the plain-tag pattern
                        // rejected those tags and kept every client on 11.37.1.
                        Key = "CurseQuestie", RequiredRoots = new[] { "Questie", "QuestieDB" },
                        OptionalRoots = new[] { "QuestieTrace" },
                        GitHubRepo = "Questie/Questie", TagPrefix = "bundle/", AssetTemplate = "Questie-{name}.zip",
                        PinVersion = "bundle/v12.1.0+v1.0.6",
                        PinUrl = "https://github.com/Questie/Questie/releases/download/bundle%2Fv12.1.0%2Bv1.0.6/Questie-v12.1.0%2Bv1.0.6.zip",
                        PinSha256 = "4ca2fbcbd03e050e8b8295f86bc29c6fe6044ef2db298e724f581c8c5a9a6d68",
                    },
                },
            },
            new ManagedEntry
            {
                // The AtlasLoot CurseForge project (1270310) left the
                // AtlasLootClassic line on 2026-09-17: every file since is
                // "AtlasLootClassic-Continued", one zip with TBC, Vanilla and
                // Camelot TOCs for all three clients. Its folders were renamed on
                // the way (AtlasLoot_* for a few days, AtlasLootContinued_* now),
                // and any older set left beside it collides (both claim the global
                // AtlasLoot), so both older sets are removed after the install.
                // Sku's AtlasLoot support finds the module names at runtime.
                PrefKey = "ManageAtlasLoot", DisplayName = "AtlasLoot Continued",
                Packages = new[]
                {
                    new ManagedPackage
                    {
                        Key = "CurseAtlasLootContinued",
                        RequiredRoots = new[] { "AtlasLootContinued", "AtlasLootContinued_Data" },
                        RootPrefix = "AtlasLootContinued",
                        ObsoleteRoots = new[]
                        {
                            "AtlasLootClassic",
                            "AtlasLootClassic_BiS",
                            "AtlasLootClassic_Collections",
                            "AtlasLootClassic_Crafting",
                            "AtlasLootClassic_Data",
                            "AtlasLootClassic_DungeonsAndRaids",
                            "AtlasLootClassic_Factions",
                            "AtlasLootClassic_Options",
                            "AtlasLootClassic_PvP",
                            "AtlasLoot",
                            "AtlasLoot_BiS",
                            "AtlasLoot_Collections",
                            "AtlasLoot_Crafting",
                            "AtlasLoot_Data",
                            "AtlasLoot_DungeonsAndRaids",
                            "AtlasLoot_Factions",
                            "AtlasLoot_Favourites",
                            "AtlasLoot_Options",
                            "AtlasLoot_PvP",
                        },
                        PinVersion = "12488",
                        PinUrl = "https://edge.forgecdn.net/files/9187/862/AtlasLootClassic-Continued_12488.zip",
                        PinSha256 = "8eaee376a19b26da4a50f4f7f7304f9f41b3eadfd0bd38c4fd98f67495fa82bd",
                    },
                },
            },
            new ManagedEntry
            {
                // Details releases are multi-flavor since mid-2026 (one zip carries
                // Details_TBC.toc, Details_Classic.toc AND Details_Camelot.toc), so
                // one pin serves all three clients.
                PrefKey = "ManageDetails", DisplayName = "Details Damage Meter",
                Packages = new[]
                {
                    new ManagedPackage
                    {
                        Key = "CurseDetails",
                        RequiredRoots = new[] { "Details", "Details_DataStorage" },
                        RootPrefix = "Details",
                        PinVersion = "20261014.15330.172",
                        PinUrl = "https://edge.forgecdn.net/files/9177/176/Details-Details.20261014.15330.172.zip",
                        PinSha256 = "67c4fe6c81e7bc331098e67bce00ee049735d278a7c9d04c9d749930233e5086",
                    },
                },
            },
            new ManagedEntry
            {
                // Off by default: gear-weighting advice is a personal taste, not a
                // baseline accessibility need like the others. Pawn publishes one
                // release asset PER flavor under a "Pawn-x.y.z" tag, hence the
                // "{tag}-<flavor>.zip" templates and one package per client.
                PrefKey = "ManagePawn", DisplayName = "Pawn", DefaultEnabled = false,
                Packages = new[]
                {
                    new ManagedPackage
                    {
                        Key = "CursePawnTBC", RequiredRoots = new[] { "Pawn" },
                        Products = new[] { Config.AnniversaryFlavor },
                        GitHubRepo = "VgerMods/Pawn", AssetTemplate = "{tag}-BurningCrusade.zip",
                        PinVersion = "Pawn-2.13.17",
                        PinUrl = "https://github.com/VgerMods/Pawn/releases/download/Pawn-2.13.17/Pawn-2.13.17-BurningCrusade.zip",
                        PinSha256 = "e0a597b5387001b30278d21817c162c74b84cd26c77ec3d969d65b4aea8c1fd2",
                    },
                    new ManagedPackage
                    {
                        Key = "CursePawnVanilla", RequiredRoots = new[] { "Pawn" },
                        Products = new[] { Config.EraFlavor },
                        GitHubRepo = "VgerMods/Pawn", AssetTemplate = "{tag}-Classic.zip",
                        PinVersion = "Pawn-2.13.17",
                        PinUrl = "https://github.com/VgerMods/Pawn/releases/download/Pawn-2.13.17/Pawn-2.13.17-Classic.zip",
                        PinSha256 = "26ae9f704953417b0898c6950cd64a3cd25f994108e2d052f9929417c0f82cbe",
                    },
                    new ManagedPackage
                    {
                        // First published with 2.13.17. Not the plain Pawn zip:
                        // that one is the retail build.
                        Key = "CursePawnForever", RequiredRoots = new[] { "Pawn" },
                        Products = new[] { Config.ForeverFlavor },
                        GitHubRepo = "VgerMods/Pawn", AssetTemplate = "{tag}-Forever.zip",
                        PinVersion = "Pawn-2.13.17",
                        PinUrl = "https://github.com/VgerMods/Pawn/releases/download/Pawn-2.13.17/Pawn-2.13.17-Forever.zip",
                        PinSha256 = "5b23160af66be3d70a46075eb7073dd43d398a3aea9d8ad29974f4063c30a216",
                    },
                },
            },
            new ManagedEntry
            {
                // ONE entry, three release packages: core alone has no TBC bosses.
                PrefKey = "ManageDBM", DisplayName = "Deadly Boss Mods",
                Packages = new[]
                {
                    new ManagedPackage
                    {
                        Key = "DBMCore",
                        RequiredRoots = new[] { "DBM-Core", "DBM-GUI", "DBM-StatusBarTimers" },
                        RootPrefix = "DBM-",
                        GitHubRepo = "DeadlyBossMods/DeadlyBossMods", AssetTemplate = "DBM-Core-{tag}.zip",
                        PinVersion = "12.1.14",
                        PinUrl = "https://github.com/DeadlyBossMods/DeadlyBossMods/releases/download/12.1.14/DBM-Core-12.1.14.zip",
                        PinSha256 = "d073b8b6e37efa877e4bb18d4dc736206f64868eabd91674c356d0313c21a2e8",
                    },
                    new ManagedPackage
                    {
                        // TBC raid mods; the release declares no Era flavor.
                        Key = "DBMRaidsBC", RequiredRoots = new[] { "DBM-Raids-BC" }, RootPrefix = "DBM-",
                        Products = new[] { Config.AnniversaryFlavor },
                        GitHubRepo = "DeadlyBossMods/DBM-BurningCrusade", AssetTemplate = "DBM-Raids-BC-{tag}.zip",
                        PinVersion = "r21",
                        PinUrl = "https://github.com/DeadlyBossMods/DBM-BurningCrusade/releases/download/r21/DBM-Raids-BC-r21.zip",
                        PinSha256 = "27f58b47e56d7372de8c99c1f3181b6c1a9d5db7644ff09c4bc2aafbf9d6bff0",
                    },
                    new ManagedPackage
                    {
                        // Vanilla/SoD raid mods - the Era counterpart of Raids-BC.
                        // WoW Forever's raids are the vanilla ones (its TOC lists 16001).
                        Key = "DBMRaidsVanilla", RequiredRoots = new[] { "DBM-Raids-Vanilla" }, RootPrefix = "DBM-",
                        Products = new[] { Config.EraFlavor, Config.ForeverFlavor },
                        // r838 (2026-12-10) renamed the asset from DBM-Vanilla_SoD-{tag}.zip
                        // to DBM-Vanilla_Forever-{tag}.zip. The release's release.json
                        // names the file per client; the template is the fallback.
                        GitHubRepo = "DeadlyBossMods/DBM-Vanilla", AssetTemplate = "DBM-Vanilla_Forever-{tag}.zip",
                        PinVersion = "r832",
                        PinUrl = "https://github.com/DeadlyBossMods/DBM-Vanilla/releases/download/r832/DBM-Vanilla_SoD-r832.zip",
                        PinSha256 = "1c02e96a45de723dce1c56c2f9428f767447496434d81dc191d2e8e9a63ed61d",
                    },
                    new ManagedPackage
                    {
                        // One zip carries the BC, Vanilla and Forever dungeon folders.
                        Key = "DBMDungeons", RequiredRoots = new[] { "DBM-Party-BC", "DBM-Party-Vanilla" }, RootPrefix = "DBM-",
                        GitHubRepo = "DeadlyBossMods/DBM-Dungeons", AssetTemplate = "DBM-Dungeons-{tag}.zip",
                        PinVersion = "r266",
                        PinUrl = "https://github.com/DeadlyBossMods/DBM-Dungeons/releases/download/r266/DBM-Dungeons-r266.zip",
                        PinSha256 = "e1684a59a31940af9bf6dfde8a920e8feaf7ba90f439b5916c975d8b64fff96c",
                    },
                },
            },
            new ManagedEntry
            {
                PrefKey = "ManageGTFO", DisplayName = "GTFO",
                Packages = new[]
                {
                    new ManagedPackage
                    {
                        Key = "CurseGTFO", RequiredRoots = new[] { "GTFO" },
                        // 6.11+ ships GTFO_Camelot.toc; older pins would load the
                        // retail GTFO_Mainline.toc on WoW Forever. The newest file
                        // comes from WoWInterface (project 17996, same author),
                        // which publishes it with an MD5 and needs no API key; the
                        // pin below is only installed when GTFO is missing and
                        // WoWInterface cannot be reached.
                        WowInterfaceId = 17996,
                        PinVersion = "6.12.1",
                        PinUrl = "https://edge.forgecdn.net/files/9187/115/GTFO-6.12.1.zip",
                        PinSha256 = "a2dd43bd4c61cc19ba5fb8efbf5953380f9905d3e2cc0a97260eccf5e63ec5d2",
                    },
                },
            },
            new ManagedEntry
            {
                // The pair is one decision: BugSack without BugGrabber does nothing.
                PrefKey = "ManageBugSack", DisplayName = "BugSack + BugGrabber",
                Packages = new[]
                {
                    new ManagedPackage
                    {
                        Key = "BugSack", RequiredRoots = new[] { "BugSack" },
                        GitHubRepo = "funkydude/BugSack", AssetTemplate = "BugSack-{tag}.zip",
                        PinVersion = "v12.1.7",
                        PinUrl = "https://github.com/funkydude/BugSack/releases/download/v12.1.7/BugSack-v12.1.7.zip",
                        PinSha256 = "ff93f1a141c889bdc6da604bae547d1b03e8c9b8fbbea27bf26fdc8c6c735308",
                    },
                    new ManagedPackage
                    {
                        Key = "CurseBugGrabber", RequiredRoots = new[] { "!BugGrabber" },
                        PinVersion = "12.1.0",
                        PinUrl = "https://edge.forgecdn.net/files/8907/587/%21BugGrabber-v12.1.0.zip",
                        PinSha256 = "248fe28b39a9e85bb7ddd23b02ef335715b82fb6d93dd7a3ce568dc51967c1df",
                    },
                },
            },
        };

        // ── Resolution ─────────────────────────────────────────────────────────

        /// <summary>What this run learned about one package's newest version.</summary>
        private class PackageState
        {
            public string Tag;               // github: newest release tag
            // github: file per release.json flavor, read once when the release.json arrives
            public Dictionary<string, string> ReleaseFiles = new Dictionary<string, string>();
            public WowInterfaceFile WowFile; // WoWInterface: current file
        }

        private static readonly object _lock = new object();
        private static readonly Dictionary<string, PackageState> _state =
            new Dictionary<string, PackageState>(StringComparer.OrdinalIgnoreCase);
        private static Dictionary<string, PinEntry> _pins = new Dictionary<string, PinEntry>();
        private static readonly Dictionary<string, ResolvedManagedPackage> _testOverrides =
            new Dictionary<string, ResolvedManagedPackage>(StringComparer.OrdinalIgnoreCase);

        /// <summary>Bumped by every resolution pass; late answers of an older pass are dropped.</summary>
        private static int _generation;
        private static bool _accepting;

        /// <summary>
        /// The version list as of the newest Sku-Ever release: only published,
        /// tested lists reach the players, never something merely pushed to main.
        /// Null unless <paramref name="tag"/> is a plain release tag like "v0.83"
        /// (it comes from github.com and becomes part of the address).
        /// </summary>
        internal static string PinListUrlFor(string tag) =>
            tag != null && Regex.IsMatch(tag, @"\Av[0-9]+(\.[0-9]+)+\z")
                ? $"https://raw.githubusercontent.com/{Config.RepoOwner}/{Config.RepoName}/refs/tags/{tag}/installer/shared/managed-addon-pins.json"
                : null;

        /// <summary>
        /// Reads the version list of the newest release: <paramref name="latestTag"/>
        /// names it, <paramref name="download"/> fetches the text. Null when either
        /// step fails; the CurseForge addons then stay unchecked.
        /// </summary>
        internal static async Task<string> LoadPinListTextAsync(Func<Task<string>> latestTag,
                                                                Func<string, Task<string>> download)
        {
            string tag = await latestTag();
            string url = PinListUrlFor(tag);
            if (url == null)
            {
                Logger.Warning($"No usable newest release for the version list (tag '{ManagedSources.Clip(tag)}').");
                return null;
            }
            Logger.Info($"Version list from {url}");
            return await download(url);
        }

        /// <summary>
        /// Finds every package's newest version, in parallel, bounded by
        /// <paramref name="timeout"/>:
        ///   * github packages: /releases/latest redirect, then that release's
        ///     release.json (picks the file per client);
        ///   * WoWInterface packages (GTFO): api.mmoui.com file details;
        ///   * CurseForge-only packages: the version list of the newest Sku-Ever
        ///     release, or <paramref name="pinListFile"/> (test switch).
        /// Whatever does not answer in time stays unchecked: its built-in pin is
        /// only used to install a missing addon, never to replace an installed
        /// one. Answers arriving after the deadline are ignored, so planning and
        /// installing see the same picture. Called once at startup.
        /// </summary>
        public static void ResolveAll(GitHubClient github, TimeSpan timeout, string pinListFile = null)
        {
            int gen;
            lock (_lock)
            {
                ResetResolutionLocked();
                gen = ++_generation;
                _accepting = true;
            }

            void Accept(Action apply)
            {
                lock (_lock) { if (_accepting && gen == _generation) apply(); }
            }

            var tasks = new List<Task>();
            foreach (var pkg in Entries.SelectMany(e => e.Packages))
            {
                var p = pkg;
                if (!string.IsNullOrEmpty(p.GitHubRepo))
                {
                    tasks.Add(Task.Run(async () =>
                    {
                        string tag = await github.ResolveLatestTagAsync(p.GitHubRepo, p.TagPrefix);
                        if (string.IsNullOrEmpty(tag)) return;
                        // The tag counts at once (file from the name template); a
                        // release.json that arrives in time then picks the file per client.
                        Accept(() =>
                        {
                            ApplyGitHubTag(p, tag, null);
                            Logger.Info($"{p.Key}: latest release {tag} on {p.GitHubRepo}.");
                        });
                        string json = await github.DownloadTextAsync(ReleaseJsonUrl(p, tag), TimeSpan.FromSeconds(10));
                        if (json != null)
                            Accept(() =>
                            {
                                ApplyGitHubTag(p, tag, json);
                                Logger.Info($"{p.Key}: release.json read.");
                            });
                    }));
                }
                else if (p.WowInterfaceId != 0)
                {
                    tasks.Add(Task.Run(async () =>
                    {
                        string json = await github.DownloadTextAsync(
                            $"https://api.mmoui.com/v4/game/WOW/filedetails/{p.WowInterfaceId}.json",
                            TimeSpan.FromSeconds(10));
                        var file = ManagedSources.ParseWowInterfaceDetails(json, p.WowInterfaceId);
                        if (file == null) { Logger.Warning($"{p.Key}: no usable WoWInterface answer."); return; }
                        Accept(() =>
                        {
                            ApplyWowInterface(p, file);
                            Logger.Info($"{p.Key}: WoWInterface has {file.Version}.");
                        });
                    }));
                }
            }

            tasks.Add(Task.Run(async () =>
            {
                string text = pinListFile != null
                    ? ManagedSources.ReadPinListFile(pinListFile)
                    : await LoadPinListTextAsync(
                        () => github.ResolveLatestTagAsync($"{Config.RepoOwner}/{Config.RepoName}"),
                        url => github.DownloadTextAsync(url, TimeSpan.FromSeconds(10)));
                var list = ManagedSources.ParsePinList(text);
                Accept(() =>
                {
                    ApplyPinList(list);
                    Logger.Info(list == null
                        ? "Version list unavailable; CurseForge addons stay unchecked."
                        : $"Version list: {list.Count} entr{(list.Count == 1 ? "y" : "ies")}" +
                          (pinListFile != null ? $" (test file {pinListFile})." : "."));
                });
            }));

            try { Task.WaitAll(tasks.ToArray(), timeout); }
            catch (Exception ex) { Logger.Warning($"Managed addon resolution: {ex.Message}"); }
            lock (_lock) _accepting = false;
        }

        /// <summary>Forgets everything resolved: every package unchecked, on its built-in pin.</summary>
        public static void ResetResolution()
        {
            lock (_lock) ResetResolutionLocked();
        }

        private static void ResetResolutionLocked()
        {
            _state.Clear();
            _pins = new Dictionary<string, PinEntry>();
            _testOverrides.Clear();
        }

        private static PackageState StateOf(ManagedPackage pkg)
        {
            if (!_state.TryGetValue(pkg.Key, out var s)) _state[pkg.Key] = s = new PackageState();
            return s;
        }

        internal static string ReleaseJsonUrl(ManagedPackage pkg, string tag) =>
            $"https://github.com/{pkg.GitHubRepo}/releases/download/{Uri.EscapeDataString(tag)}/release.json";

        /// <summary>Records a github package's newest tag and its release.json (may be null).</summary>
        public static void ApplyGitHubTag(ManagedPackage pkg, string tag, string releaseJson)
        {
            var files = new Dictionary<string, string>();
            if (releaseJson != null)
                foreach (var product in new[] { Config.ForeverFlavor, Config.EraFlavor, Config.AnniversaryFlavor })
                {
                    string flavor = ManagedSources.ReleaseJsonFlavor(product);
                    string file = ManagedSources.PickReleaseFile(releaseJson, flavor);
                    if (file != null) files[flavor] = file;
                }
            lock (_lock)
            {
                var s = StateOf(pkg);
                s.Tag = tag;
                s.ReleaseFiles = files;
            }
        }

        public static void ApplyWowInterface(ManagedPackage pkg, WowInterfaceFile file)
        {
            lock (_lock) StateOf(pkg).WowFile = file;
        }

        /// <summary>
        /// Adopts the version list. Null means it could not be used: the
        /// CurseForge packages then stay unchecked. A package counts as checked
        /// only for a client the list has an entry for; any other client keeps
        /// its built-in pin, unchecked (installed only where it is missing).
        /// </summary>
        public static void ApplyPinList(List<PinEntry> list)
        {
            lock (_lock)
            {
                _pins = new Dictionary<string, PinEntry>();
                foreach (var e in list ?? new List<PinEntry>())
                    _pins[e.Key + "|" + e.Product] = e;
            }
        }

        /// <summary>SkuSelfTest: a fixed resolution for one package (e.g. a loopback URL).</summary>
        internal static void OverrideForTest(ManagedPackage pkg, ResolvedManagedPackage r)
        {
            lock (_lock) _testOverrides[pkg.Key] = r;
        }

        /// <summary>Where one package comes from for one client this run, and whether that was checked.</summary>
        public static ResolvedManagedPackage Resolved(ManagedPackage pkg, string product)
        {
            lock (_lock)
            {
                if (_testOverrides.TryGetValue(pkg.Key, out var o)) return o;

                var pin = new ResolvedManagedPackage
                {
                    Package = pkg, Version = pkg.PinVersion, Url = pkg.PinUrl, Sha256 = pkg.PinSha256, Checked = false,
                };
                _state.TryGetValue(pkg.Key, out var s);

                if (!string.IsNullOrEmpty(pkg.GitHubRepo))
                {
                    if (s?.Tag == null) return pin;
                    string flavor = ManagedSources.ReleaseJsonFlavor(product) ?? "";
                    string asset = s.ReleaseFiles.TryGetValue(flavor, out var named) ? named : TemplateAsset(pkg, s.Tag);
                    return new ResolvedManagedPackage
                    {
                        Package = pkg, Version = s.Tag, Sha256 = null, Checked = true,
                        Url = $"https://github.com/{pkg.GitHubRepo}/releases/download/" +
                              $"{Uri.EscapeDataString(s.Tag)}/{Uri.EscapeDataString(asset)}",
                    };
                }

                if (pkg.WowInterfaceId != 0)
                {
                    if (s?.WowFile == null) return pin;
                    return new ResolvedManagedPackage
                    {
                        Package = pkg, Version = s.WowFile.Version, Url = s.WowFile.Url, Md5 = s.WowFile.Md5, Checked = true,
                    };
                }

                if (_pins.TryGetValue(pkg.Key + "|" + product, out var e))
                    return new ResolvedManagedPackage
                    {
                        Package = pkg, Version = e.Version, Url = e.Url, Sha256 = e.Sha256, Checked = true,
                    };
                return pin;
            }
        }

        private static string TemplateAsset(ManagedPackage pkg, string tag)
        {
            string name = pkg.TagPrefix != null && tag.StartsWith(pkg.TagPrefix, StringComparison.Ordinal)
                ? tag.Substring(pkg.TagPrefix.Length) : tag;
            return pkg.AssetTemplate.Replace("{tag}", tag).Replace("{name}", name);
        }

        /// <summary>
        /// The name a package goes by in messages: the entry's name, plus the
        /// package's main folder when the entry has several packages for this
        /// client ("Deadly Boss Mods (DBM-Raids-Vanilla)").
        /// </summary>
        public static string PackageLabel(ManagedEntry entry, ManagedPackage pkg, string product) =>
            PackagesFor(entry, product).Count() > 1 ? $"{entry.DisplayName} ({pkg.RequiredRoots[0]})" : entry.DisplayName;

        // ── State queries ──────────────────────────────────────────────────────

        /// <summary>
        /// A version/tag as shown to the user: leading non-digits stripped, the
        /// same rule the macOS installer applies ("v11.37.1" → "11.37.1",
        /// "Pawn-2.13.15" → "2.13.15", "r261" → "261").
        /// </summary>
        public static string DisplayVersion(string version)
        {
            if (string.IsNullOrEmpty(version)) return "";
            int i = 0;
            while (i < version.Length && !char.IsDigit(version[i])) i++;
            return version.Substring(i);
        }

        /// <summary>The clients this feature manages: Anniversary, Classic Era and WoW Forever.</summary>
        public static bool AppliesTo(InstallTarget target) =>
            target != null && target.ClientFound && target.Installable &&
            (target.Product == Config.AnniversaryFlavor || target.Product == Config.EraFlavor ||
             target.Product == Config.ForeverFlavor);

        /// <summary>The entry's packages that apply to one client.</summary>
        public static IEnumerable<ManagedPackage> PackagesFor(ManagedEntry entry, string product) =>
            entry.Packages.Where(p => p.AppliesTo(product));

        /// <summary>True when every required folder of every applicable package exists on disk.</summary>
        public static bool EntryInstalled(string addonsFolder, string product, ManagedEntry entry) =>
            PackagesFor(entry, product).All(p => p.RequiredRoots.All(
                r => Directory.Exists(Path.Combine(addonsFolder, r))));

        /// <summary>
        /// True when the newest version of a package that is (even partly)
        /// installed could not be determined: it is then left exactly as it is.
        /// The built-in pin only installs where the addon is missing entirely.
        /// </summary>
        internal static bool KeepUnchecked(string addonsFolder, ManagedPackage pkg, ResolvedManagedPackage resolved) =>
            !resolved.Checked && pkg.RequiredRoots.Any(r => Directory.Exists(Path.Combine(addonsFolder, r)));

        internal static bool RootsPresent(string addonsFolder, ManagedPackage pkg) =>
            pkg.RequiredRoots.All(r => Directory.Exists(Path.Combine(addonsFolder, r)));

        /// <summary>
        /// True when the entry needs a download for this client this run: a
        /// required folder is missing, or a checked package's recorded version
        /// differs from its newest one, or an obsolete folder is still there. A
        /// package whose newest version is unknown is never replaced (no
        /// downgrade to the built-in pin); it only installs when it is missing.
        /// </summary>
        public static bool EntryNeedsWork(string addonsFolder, string product,
                                          InstallManifest manifest, ManagedEntry entry)
        {
            foreach (var pkg in PackagesFor(entry, product))
            {
                var resolved = Resolved(pkg, product);
                if (KeepUnchecked(addonsFolder, pkg, resolved)) continue;
                string current = manifest.GetTag(pkg.Key);
                if (!string.Equals(current, resolved.Version, StringComparison.OrdinalIgnoreCase))
                    return true;
                if (!RootsPresent(addonsFolder, pkg))
                    return true;
                if (ObsoleteRootsPresent(addonsFolder, pkg).Any())
                    return true;
            }
            return false;
        }

        /// <summary>
        /// Results for an entry that needed no work this run: each package is
        /// either current or, when its newest version could not be determined,
        /// unchecked — never "current" without having been checked.
        /// </summary>
        public static List<PackageResult> EntryStatus(string addonsFolder, string product,
                                                      InstallManifest manifest, ManagedEntry entry)
        {
            var results = new List<PackageResult>();
            foreach (var pkg in PackagesFor(entry, product))
            {
                var resolved = Resolved(pkg, product);
                results.Add(new PackageResult
                {
                    DisplayName = PackageLabel(entry, pkg, product),
                    Key = pkg.Key,
                    Outcome = KeepUnchecked(addonsFolder, pkg, resolved) ? PackageOutcome.Unchecked : PackageOutcome.Current,
                    Version = DisplayVersion(manifest.GetTag(pkg.Key) ?? ""),
                });
            }
            return results;
        }

        /// <summary>The package's obsolete folders that exist and are real folders (not symlinks).</summary>
        internal static IEnumerable<string> ObsoleteRootsPresent(string addonsFolder, ManagedPackage pkg) =>
            (pkg.ObsoleteRoots ?? new string[0]).Where(r =>
                Directory.Exists(Path.Combine(addonsFolder, r)) && !AddonInstaller.IsSymlinked(addonsFolder, r));

        /// <summary>
        /// Display names for the opening screen among the enabled entries of one
        /// managed client: updates and fresh installs that "Update now" will do,
        /// and installed entries whose newest version could not be checked (so
        /// the screen never promises an update it cannot deliver, nor calls them
        /// current).
        /// </summary>
        public static void PendingWork(InstallTarget target, IDictionary<string, bool> enabled,
                                       out List<string> updates, out List<string> freshInstalls,
                                       out List<string> uncheckedNames)
        {
            updates = new List<string>();
            freshInstalls = new List<string>();
            uncheckedNames = new List<string>();
            if (!AppliesTo(target)) return;

            var manifest = InstallManifest.Load(target.AddOnsPath);
            foreach (var entry in Entries)
            {
                if (!enabled.TryGetValue(entry.PrefKey, out bool on) || !on) continue;
                if (EntryNeedsWork(target.AddOnsPath, target.Product, manifest, entry))
                {
                    if (EntryInstalled(target.AddOnsPath, target.Product, entry)) updates.Add(entry.DisplayName);
                    else freshInstalls.Add(entry.DisplayName);
                }
                else if (EntryStatus(target.AddOnsPath, target.Product, manifest, entry)
                         .Any(r => r.Outcome == PackageOutcome.Unchecked))
                {
                    uncheckedNames.Add(entry.DisplayName);
                }
            }
        }
    }

    /// <summary>
    /// Which managed entries the user wants, persisted across runs in
    /// %LOCALAPPDATA%\SkuUpdater\SkuManagedAddons.txt ("ManageQuestie=1" lines) —
    /// the Windows twin of the macOS defaults domain. One-click updates read the
    /// same store, so an unchecked entry stays unchecked without a wizard visit.
    /// </summary>
    public static class ManagedPrefs
    {
        private static string StorePath => Path.Combine(
            Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
            "SkuUpdater", "SkuManagedAddons.txt");

        /// <summary>The effective choice per PrefKey: stored value, else the entry default.</summary>
        public static Dictionary<string, bool> Load()
        {
            var result = new Dictionary<string, bool>(StringComparer.OrdinalIgnoreCase);
            foreach (var e in ManagedAddons.Entries)
                result[e.PrefKey] = e.DefaultEnabled;
            try
            {
                if (File.Exists(StorePath))
                {
                    foreach (var line in File.ReadAllLines(StorePath))
                    {
                        int eq = line.IndexOf('=');
                        if (eq <= 0) continue;
                        string key = line.Substring(0, eq).Trim();
                        if (result.ContainsKey(key))
                            result[key] = line.Substring(eq + 1).Trim() == "1";
                    }
                }
            }
            catch (Exception ex) { Logger.Warning($"Managed prefs unreadable, using defaults: {ex.Message}"); }
            return result;
        }

        public static void Save(IDictionary<string, bool> enabled)
        {
            try
            {
                Directory.CreateDirectory(Path.GetDirectoryName(StorePath));
                var lines = new List<string>();
                foreach (var e in ManagedAddons.Entries)
                    if (enabled.TryGetValue(e.PrefKey, out bool on))
                        lines.Add($"{e.PrefKey}={(on ? "1" : "0")}");
                File.WriteAllLines(StorePath, lines);
            }
            catch (Exception ex) { Logger.Warning($"Could not save managed prefs: {ex.Message}"); }
        }
    }

    /// <summary>
    /// Downloads and installs one managed package: SHA-256 or MD5 check where
    /// the source publishes one, zip-content validation (listed folders, the
    /// package's prefix, or a new folder that passes
    /// <see cref="ManagedSources.ClassifyRoot"/>; every folder must carry a TOC),
    /// then the same crash-safe folder swap the Sku addons get. The manifest
    /// records the installed version per package key. Every package ends in a
    /// <see cref="PackageResult"/>, so the summary reports what happened rather
    /// than what was planned.
    /// </summary>
    public static class ManagedAddonInstaller
    {
        private static string TempRoot => AddonInstaller.TempRoot;

        /// <summary>Manifest key suffix listing a package's extra folders ("CurseQuestie/roots").</summary>
        private const string RootsSuffix = "/roots";

        /// <summary>
        /// Installs every package of one entry that applies to the given client
        /// and returns one result per package. A failure is recorded and the
        /// remaining packages are still tried — one broken source must not cost
        /// the other addons.
        /// </summary>
        public static async Task<List<PackageResult>> InstallEntryAsync(
            string addonsFolder, string product, ManagedEntry entry, GitHubClient github,
            InstallManifest manifest, Action<InstallProgress> report, bool force,
            CancellationToken cancel = default(CancellationToken))
        {
            var results = new List<PackageResult>();
            foreach (var pkg in ManagedAddons.PackagesFor(entry, product))
            {
                if (cancel.IsCancellationRequested) break;
                string label = ManagedAddons.PackageLabel(entry, pkg, product);
                try
                {
                    results.Add(await InstallPackageAsync(addonsFolder, product, pkg, label, github, manifest,
                                                          report, force, cancel));
                }
                catch (OperationCanceledException)
                {
                    // Stop here but keep what the earlier packages did: the caller
                    // sees the cancel and must still report those packages.
                    break;
                }
                catch (Exception ex)
                {
                    Logger.Error($"{pkg.Key}: install failed", ex);
                    string reason = ex is System.Net.Http.HttpRequestException
                        ? Loc.Get("reason.downloadShort")
                        : ManagedSources.Clip(ex.Message);
                    results.Add(Fail(label, pkg, report, reason));
                }
            }
            return results;
        }

        private static PackageResult Fail(string label, ManagedPackage pkg, Action<InstallProgress> report, string reason)
        {
            report(new InstallProgress { Addon = label, Phase = "skip", Percent = -1,
                Message = Loc.Format("summary.failed", label, reason) });
            return new PackageResult { DisplayName = label, Key = pkg.Key, Outcome = PackageOutcome.Failed, Reason = reason };
        }

        private static async Task<PackageResult> InstallPackageAsync(
            string addonsFolder, string product, ManagedPackage pkg, string label, GitHubClient github,
            InstallManifest manifest, Action<InstallProgress> report, bool force,
            CancellationToken cancel)
        {
            var resolved = ManagedAddons.Resolved(pkg, product);
            string current = manifest.GetTag(pkg.Key);
            bool rootsPresent = ManagedAddons.RootsPresent(addonsFolder, pkg);

            PackageResult Result(PackageOutcome outcome, string version) => new PackageResult
            {
                DisplayName = label, Key = pkg.Key, Outcome = outcome,
                Version = ManagedAddons.DisplayVersion(version ?? ""),
            };

            // Newest version unknown: leave the installed copy alone, even on a
            // repair run. Installing the built-in pin here could downgrade it.
            if (ManagedAddons.KeepUnchecked(addonsFolder, pkg, resolved))
            {
                Logger.Warning($"{pkg.Key}: newest version unknown — installed copy left as it is.");
                report(new InstallProgress { Addon = label, Phase = "skip", Percent = 100,
                    Message = Loc.Format("summary.unchecked", label) });
                return Result(PackageOutcome.Unchecked, current);
            }

            if (!force && rootsPresent &&
                string.Equals(current, resolved.Version, StringComparison.OrdinalIgnoreCase))
            {
                report(new InstallProgress { Addon = label, Phase = "skip",
                    Percent = 100, Message = Loc.Format("ai.upToDate", label, resolved.Version) });
                string stuck = RemoveObsoleteRoots(addonsFolder, label, pkg, report);
                return stuck == null ? Result(PackageOutcome.Current, current)
                                     : Fail(label, pkg, report, Loc.Format("reason.obsolete", stuck));
            }

            // Never write through a developer's symlink/junction.
            foreach (var root in pkg.RequiredRoots)
            {
                if (AddonInstaller.IsSymlinked(addonsFolder, root))
                {
                    Logger.Warning($"{pkg.Key}: {root} is a symlink/junction — left untouched.");
                    report(new InstallProgress { Addon = label, Phase = "skip",
                        Percent = 100, Message = Loc.Format("ai.symlink", label) });
                    return Result(PackageOutcome.Current, current);
                }
            }

            Directory.CreateDirectory(TempRoot);
            string tempZip = Path.Combine(TempRoot, $"managed_{pkg.Key}.zip");
            string staging = Path.Combine(TempRoot, $"managed_{pkg.Key}_{Guid.NewGuid():N}");
            try
            {
                Logger.Info($"{pkg.Key}: downloading {ManagedSources.Clip(resolved.Url)} ({resolved.Version})");
                int lastPct = -2;
                await github.DownloadFileAsync(resolved.Url, tempZip, (done, total) =>
                {
                    int pct = total > 0 ? (int)(done * 100 / total) : -1;
                    if (pct == lastPct) return;
                    lastPct = pct;
                    string mb = total > 0 ? $"{done / 1048576} / {total / 1048576} MB" : $"{done / 1048576} MB";
                    report(new InstallProgress { Addon = label + " (" + pkg.Key + ")",
                        Phase = "download", Percent = pct,
                        Message = Loc.Format("ai.downloading", label, mb) });
                }, cancel);
                cancel.ThrowIfCancellationRequested();

                // Integrity: pinned and version-list sources carry a SHA-256,
                // WoWInterface publishes an MD5. Live github downloads are the
                // canonical release URL over TLS — the same trust model every Sku
                // download in this installer uses.
                if (!string.IsNullOrEmpty(resolved.Sha256) && !VerifyHash(tempZip, resolved.Sha256, SHA256.Create()))
                {
                    Logger.Warning($"{pkg.Key}: SHA-256 mismatch — refusing the download.");
                    return Fail(label, pkg, report, Loc.Get("reason.badHash"));
                }
                if (!string.IsNullOrEmpty(resolved.Md5) && !VerifyHash(tempZip, resolved.Md5, MD5.Create()))
                {
                    Logger.Warning($"{pkg.Key}: MD5 mismatch — refusing the download.");
                    return Fail(label, pkg, report, Loc.Get("reason.badHash"));
                }

                report(new InstallProgress { Addon = label + " (" + pkg.Key + ")",
                    Phase = "extract", Percent = -1,
                    Message = Loc.Format("ai.extracting", label) });
                Directory.CreateDirectory(staging);
                ZipFile.ExtractToDirectory(tempZip, staging);

                // Validate the zip's shape before touching AddOns: every top-level
                // folder must be expected or an acceptable new folder, each with a
                // TOC; every required folder must actually be in the zip.
                var roots = Directory.GetDirectories(staging).Select(Path.GetFileName).ToList();
                if (Directory.GetFiles(staging).Length > 0)
                {
                    Logger.Warning($"{pkg.Key}: loose files at the zip root — refusing.");
                    return Fail(label, pkg, report, Loc.Get("reason.badFormat"));
                }
                var newRoots = new List<string>();
                foreach (var root in roots)
                {
                    bool hasToc = Directory.GetFiles(Path.Combine(staging, root), "*.toc").Length > 0;
                    switch (ManagedSources.ClassifyRoot(root, pkg, hasToc))
                    {
                        case RootVerdict.Refused:
                            Logger.Warning($"{pkg.Key}: top-level folder '{root}' refused (TOC: {hasToc}).");
                            return Fail(label, pkg, report,
                                Loc.Format(hasToc ? "reason.refusedFolder" : "reason.noToc", root));
                        case RootVerdict.NewFolder:
                            if (ManagedSources.Names(pkg.OptionalRoots, root)) break;
                            newRoots.Add(root);
                            Logger.Info($"{pkg.Key}: new top-level folder '{root}' accepted.");
                            break;
                    }
                }

                // An optional folder (QuestieTrace) is never created: only one the
                // user already has is written. It is not this package's own folder.
                foreach (var root in roots.Where(r => ManagedSources.Names(pkg.OptionalRoots, r)
                                                      && !Directory.Exists(Path.Combine(addonsFolder, r))).ToList())
                {
                    roots.Remove(root);
                    Logger.Info($"{pkg.Key}: optional folder '{root}' not installed (not present).");
                }
                foreach (var required in pkg.RequiredRoots)
                {
                    if (!roots.Contains(required, StringComparer.OrdinalIgnoreCase))
                    {
                        Logger.Warning($"{pkg.Key}: required folder '{required}' missing from the zip — refusing.");
                        return Fail(label, pkg, report, Loc.Format("reason.missingFolder", required));
                    }
                }

                // A new folder never replaces another addon the user already has:
                // an existing one is only written when it carries the package's
                // name (e.g. "QuestieExtra" for Questie) or this package installed it in
                // an earlier run (recorded in the manifest).
                string rootsKey = pkg.Key + RootsSuffix;
                var ownRoots = (manifest.GetTag(rootsKey) ?? "").Split(new[] { ';' }, StringSplitOptions.RemoveEmptyEntries);
                foreach (var root in newRoots)
                {
                    bool exists = Directory.Exists(Path.Combine(addonsFolder, root));
                    bool named = pkg.RequiredRoots.Any(r => root.StartsWith(r, StringComparison.OrdinalIgnoreCase));
                    if (exists && !named && !ownRoots.Contains(root, StringComparer.OrdinalIgnoreCase))
                    {
                        Logger.Warning($"{pkg.Key}: '{root}' already exists and is not this package's — refusing.");
                        return Fail(label, pkg, report, Loc.Format("reason.folderTaken", root));
                    }
                }

                report(new InstallProgress { Addon = label + " (" + pkg.Key + ")",
                    Phase = "install", Percent = -1,
                    Message = Loc.Format("ai.installing", label) });

                var added = newRoots.Where(r => !Directory.Exists(Path.Combine(addonsFolder, r))).ToList();

                // Record the package's extra folders before writing any of them, and
                // on disk at once: a run that stops halfway must not leave a folder
                // the next run would take for another addon's.
                if (newRoots.Count > 0)
                {
                    manifest.SetTag(rootsKey, string.Join(";", ownRoots.Union(newRoots, StringComparer.OrdinalIgnoreCase)));
                    manifest.Save(addonsFolder);
                }
                int locked = 0;
                foreach (var root in roots)
                {
                    if (AddonInstaller.IsSymlinked(addonsFolder, root))
                    {
                        Logger.Warning($"{pkg.Key}: {root} is a symlink/junction — left untouched.");
                        continue;
                    }
                    string source = Path.Combine(staging, root);
                    string target = Path.Combine(addonsFolder, root);
                    if (!WowLocator.IsGameRunning() && Directory.Exists(target))
                        AddonInstaller.CleanReplace(source, target);
                    else
                        locked += AddonInstaller.OverwriteInPlace(source, target);
                }

                if (locked > 0)
                {
                    // Incomplete — leave the old tag so the next run retries.
                    Logger.Warning($"{pkg.Key}: {locked} locked file(s); version NOT recorded.");
                    return Fail(label, pkg, report, Loc.Format("reason.locked", locked));
                }

                manifest.SetTag(pkg.Key, resolved.Version);
                report(new InstallProgress { Addon = label + " (" + pkg.Key + ")",
                    Phase = "done", Percent = 100,
                    Message = Loc.Format("ai.installed", label, ManagedAddons.DisplayVersion(resolved.Version)) });
                foreach (var root in added)
                    report(new InstallProgress { Addon = label + " (" + root + ")", Phase = "done", Percent = 100,
                        Message = Loc.Format("summary.newFolder", label, root) });
                Logger.Info($"{pkg.Key}: installed {resolved.Version}.");

                string stuck = RemoveObsoleteRoots(addonsFolder, label, pkg, report);
                if (stuck != null)
                    return Fail(label, pkg, report, Loc.Format("reason.obsolete", stuck));

                var result = Result(PackageOutcome.Installed, resolved.Version);
                result.NewFolders.AddRange(added);
                return result;
            }
            finally
            {
                try { if (File.Exists(tempZip)) File.Delete(tempZip); } catch { }
                try { if (Directory.Exists(staging)) Directory.Delete(staging, true); } catch { }
            }
        }

        /// <summary>
        /// Deletes the package's obsolete folders (exact names, never a symlink),
        /// only ever after the new package is in place. Returns the first folder
        /// that could not be removed (e.g. locked), or null; the next run retries.
        /// </summary>
        private static string RemoveObsoleteRoots(string addonsFolder, string label,
                                                  ManagedPackage pkg, Action<InstallProgress> report)
        {
            string stuck = null;
            foreach (var root in ManagedAddons.ObsoleteRootsPresent(addonsFolder, pkg).ToList())
            {
                try
                {
                    Directory.Delete(Path.Combine(addonsFolder, root), true);
                    Logger.Info($"{pkg.Key}: removed obsolete folder {root}.");
                    report(new InstallProgress { Addon = label + " (" + pkg.Key + ")",
                        Phase = "cleanup:" + root, Percent = 100,
                        Message = Loc.Format("managed.obsoleteRemoved", label, root) });
                }
                catch (Exception ex)
                {
                    stuck = stuck ?? root;
                    Logger.Warning($"{pkg.Key}: could not remove obsolete folder {root}: {ex.Message}");
                }
            }
            return stuck;
        }

        private static bool VerifyHash(string file, string expected, HashAlgorithm algorithm)
        {
            using (algorithm)
            using (var stream = File.OpenRead(file))
            {
                string actual = BitConverter.ToString(algorithm.ComputeHash(stream))
                                            .Replace("-", "").ToLowerInvariant();
                return string.Equals(actual, expected.Trim().ToLowerInvariant(), StringComparison.Ordinal);
            }
        }
    }
}
