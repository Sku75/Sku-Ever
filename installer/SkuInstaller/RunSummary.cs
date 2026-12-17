using System.Collections.Generic;
using System.Linq;

namespace SkuInstaller
{
    /// <summary>
    /// Words one client's part of the end-of-run summary from what actually
    /// happened, not from what was planned. Read aloud top to bottom, so the
    /// order is by urgency: the client's verdict, then failures with their
    /// reason, then what could not be checked, then what was installed, and the
    /// addons that were already current only as a count.
    /// </summary>
    public static class RunSummary
    {
        public static bool AnyPackageFailed(IEnumerable<PackageResult> results) =>
            results != null && results.Any(r => r.Outcome == PackageOutcome.Failed);

        public static bool AnyUnchecked(IEnumerable<PackageResult> results) =>
            results != null && results.Any(r => r.Outcome == PackageOutcome.Unchecked);

        /// <summary>
        /// One client's verdict as the suffix of its text keys ("summary.client…",
        /// "status.client…"), so the spoken step and the summary always agree.
        /// </summary>
        public static string Verdict(IEnumerable<PackageResult> results, LoginToolResult loginTool = null) =>
            AnyPackageFailed(results) || loginTool?.Outcome == LoginToolOutcome.Failed ? "Problems"
            : AnyUnchecked(results) || loginTool?.Outcome == LoginToolOutcome.Unchecked ? "Unchecked" : "Ok";

        /// <summary>"Deadly Boss Mods (DBM-Core)" -> "Deadly Boss Mods": the addon, not its package.</summary>
        private static string AddonName(string displayName)
        {
            int i = displayName.IndexOf(" (", System.StringComparison.Ordinal);
            return i > 0 ? displayName.Substring(0, i) : displayName;
        }

        /// <summary>The first line of the summary: a failure outranks a cancel, which outranks the rest.</summary>
        public static string Headline(bool failed, bool cancelled, bool hasWork, bool anyUnchecked,
                                      bool anythingDone = true, bool loginToolChanged = false) =>
            Loc.Get(failed ? "summary.headline.problems"
                  : cancelled ? (anythingDone ? "summary.headline.cancelled" : "summary.headline.cancelledNothing")
                  : hasWork || loginToolChanged ? "summary.headline.done"
                  : anyUnchecked ? "summary.headline.unchecked"
                  : "summary.headline.upToDate");

        /// <summary>
        /// A Sku addon that needed no work: current, except Sku itself and the
        /// packs that follow its version when the newest release could not be
        /// read — then the comparison was against the built-in pin only.
        /// </summary>
        public static PackageOutcome UnchangedOutcome(AddonSpec spec, bool mainVersionChecked) =>
            (spec.IsPrimary || spec.FollowsMain) && !mainVersionChecked ? PackageOutcome.Unchecked : PackageOutcome.Current;

        /// <summary>
        /// One client's lines. <paramref name="completed"/> false (cancelled before
        /// the client finished): it says so and lists what got done, without
        /// calling anything "already current".
        /// </summary>
        public static List<string> ClientLines(string clientName, IList<PackageResult> results, bool completed = true,
                                               LoginToolResult loginTool = null)
        {
            results = results ?? new List<PackageResult>();
            var lines = new List<string>
            {
                Loc.Format(!completed && !AnyPackageFailed(results) ? "summary.clientCancelled"
                         : "summary.client" + Verdict(results, loginTool), clientName),
            };

            foreach (var r in results.Where(r => r.Outcome == PackageOutcome.Failed))
                lines.Add(Loc.Format("summary.failed", r.DisplayName,
                                     (r.Reason ?? Loc.Get("summary.unknownError")).TrimEnd('.', ' ')));
            if (loginTool?.Outcome == LoginToolOutcome.Failed)
                lines.Add(LoginToolLine(loginTool));

            // Everything that could not be checked in ONE line: offline that is most
            // addons, and thirty near-identical lines would take minutes to hear.
            // Each addon once: "Deadly Boss Mods", not each of its packages.
            var notChecked = results.Where(r => r.Outcome == PackageOutcome.Unchecked)
                                    .Select(r => r.Group ?? AddonName(r.DisplayName)).Distinct().ToList();
            if (notChecked.Count > 0)
                lines.Add(Loc.Format("summary.unchecked", string.Join(", ", notChecked)));
            if (loginTool?.Outcome == LoginToolOutcome.Unchecked)
                lines.Add(LoginToolLine(loginTool));

            // Installed, in run order; a group (the Sku data packs) as one line where its first member stands.
            var installed = results.Where(r => r.Outcome == PackageOutcome.Installed).ToList();
            var groupsDone = new HashSet<string>();
            foreach (var r in installed)
            {
                if (r.Group != null)
                {
                    if (groupsDone.Add(r.Group))
                        lines.Add(Loc.Format("summary.updatedGroup", r.Group, r.Version ?? "",
                                             installed.Count(x => x.Group == r.Group)));
                    continue;
                }
                lines.Add(r.Detail == null
                    ? Loc.Format("summary.updated", r.DisplayName, r.Version ?? "")
                    : Loc.Format("summary.updatedDetail", r.DisplayName, r.Version ?? "", r.Detail));
                foreach (var folder in r.NewFolders)
                    lines.Add(Loc.Format("summary.newFolder", r.DisplayName, folder));
            }

            // The tool's own line, then where to start it.
            if (LoginToolChanged(loginTool))
            {
                lines.Add(LoginToolLine(loginTool));
                lines.Add(Loc.Get("summary.loginTool"));
            }

            if (!completed)
            {
                // Nothing done before the cancel: say so instead of a colon with nothing after it.
                if (lines.Count == 1) lines[0] = Loc.Format("summary.clientCancelledEmpty", clientName);
                return lines;
            }

            int current = results.Count(r => r.Outcome == PackageOutcome.Current);
            bool anythingElse = results.Any(r => r.Outcome != PackageOutcome.Current);
            if (!anythingElse)
                lines.Add(Loc.Get("summary.addonsCurrent"));
            else if (current > 0)
                lines.Add(Loc.Format("summary.othersCurrent", current));
            if (loginTool?.Outcome == LoginToolOutcome.Current)
                lines.Add(LoginToolLine(loginTool));

            return lines;
        }

        /// <summary>True when the run put a (new) copy of the WoW Login Tool in place.</summary>
        public static bool LoginToolChanged(LoginToolResult r) =>
            r != null && (r.Outcome == LoginToolOutcome.Installed || r.Outcome == LoginToolOutcome.Updated ||
                          r.Outcome == LoginToolOutcome.Reinstalled);

        /// <summary>The WoW Login Tool's line in the summary and the progress window.</summary>
        public static string LoginToolLine(LoginToolResult r)
        {
            string name = r.Version == null ? "WoW Login Tool" : "WoW Login Tool " + r.Version;
            switch (r.Outcome)
            {
                case LoginToolOutcome.Installed: return Loc.Format("lt.result.installed", name);
                case LoginToolOutcome.Updated:
                    return r.Previous == null ? Loc.Format("lt.result.updatedNoPrev", name)
                                              : Loc.Format("lt.result.updated", name, r.Previous);
                case LoginToolOutcome.Reinstalled: return Loc.Format("lt.result.reinstalled", name);
                case LoginToolOutcome.Current: return Loc.Format("lt.result.current", name);
                case LoginToolOutcome.Unchecked:
                    return r.Version == null ? Loc.Get("lt.result.uncheckedNoVersion")
                                             : Loc.Format("lt.result.unchecked", r.Version);
                default:
                    return Loc.Format("lt.result.failed", (r.Reason ?? Loc.Get("summary.unknownError")).TrimEnd('.', ' '));
            }
        }

        /// <summary>
        /// The text key of the summary's closing step, or null for none. A run
        /// that only changed the WoW Login Tool changed nothing in the game, so a
        /// running game needs no /reload for it.
        /// </summary>
        public static string NextStepKey(bool addonsChanged, bool loginToolChanged, bool gameRunning, bool newAddon)
        {
            if (!addonsChanged && !loginToolChanged) return null;
            if (!gameRunning) return "summary.battlenet";
            if (!addonsChanged) return null;
            return newAddon ? "summary.restartNew" : "summary.reload";
        }
    }
}
