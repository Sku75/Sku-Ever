using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Text;
using System.Threading;
using System.Threading.Tasks;

namespace SkuInstaller
{
    /// <summary>One file entry of a zip's central directory.</summary>
    public class ZipEntryInfo
    {
        public string Name;
        public uint Crc32;
        public long CompressedSize;
        public long UncompressedSize;
        public long LocalHeaderOffset;
        public long CentralHeaderOffset;
        public int Method;
        public int Flags;
    }

    /// <summary>CRC-32 as used by zip (IEEE 802.3, reflected 0xEDB88320).</summary>
    public static class Crc32
    {
        private static readonly uint[] Table = BuildTable();

        private static uint[] BuildTable()
        {
            var t = new uint[256];
            for (uint i = 0; i < 256; i++)
            {
                uint c = i;
                for (int k = 0; k < 8; k++) c = (c & 1) != 0 ? 0xEDB88320u ^ (c >> 1) : c >> 1;
                t[i] = c;
            }
            return t;
        }

        /// <summary>Continues <paramref name="crc"/> (0 to start) over buf[offset..offset+count).</summary>
        public static uint Update(uint crc, byte[] buf, int offset, int count)
        {
            crc = ~crc;
            for (int i = offset; i < offset + count; i++) crc = Table[(crc ^ buf[i]) & 0xFF] ^ (crc >> 8);
            return ~crc;
        }

        public static uint Compute(byte[] data) => Update(0, data, 0, data.Length);

        public static uint Compute(Stream stream)
        {
            var buf = new byte[1 << 16];
            uint crc = 0;
            int n;
            while ((n = stream.Read(buf, 0, buf.Length)) > 0) crc = Update(crc, buf, 0, n);
            return crc;
        }
    }

    /// <summary>
    /// Reads a zip's central directory from the end of the file. Anything it
    /// does not fully understand — zip64, multi-disk, a directory not right
    /// before the end record, odd sizes — gives null, and the caller downloads
    /// the whole file instead.
    /// </summary>
    public static class ZipDirectory
    {
        /// <summary>Bytes to fetch from the end: the end record (22) plus the longest comment (65535).</summary>
        public const int TailLength = 22 + 65535;
        private const int MaxDirectoryBytes = 32 * 1024 * 1024;

        private static ushort U16(byte[] b, int i) => (ushort)(b[i] | b[i + 1] << 8);
        private static uint U32(byte[] b, int i) => (uint)(b[i] | b[i + 1] << 8 | b[i + 2] << 16 | b[i + 3] << 24);

        /// <param name="tail">The last bytes of the file (up to <see cref="TailLength"/>).</param>
        /// <param name="fileLength">Length of the whole file.</param>
        /// <param name="fetch">Reads (offset, count) of the file, for a directory not inside the tail.</param>
        public static List<ZipEntryInfo> Read(byte[] tail, long fileLength, Func<long, int, byte[]> fetch)
        {
            if (tail == null || tail.Length < 22 || fileLength < tail.Length) return null;
            int eocd = -1;
            for (int i = tail.Length - 22; i >= 0; i--)
            {
                if (U32(tail, i) == 0x06054b50 && i + 22 + U16(tail, i + 20) == tail.Length) { eocd = i; break; }
            }
            if (eocd < 0) return null;
            if (U16(tail, eocd + 4) != 0 || U16(tail, eocd + 6) != 0) return null;      // multi-disk
            int count = U16(tail, eocd + 10);
            if (count == 0xFFFF || U16(tail, eocd + 8) != count) return null;           // zip64 / odd
            long cdSize = U32(tail, eocd + 12), cdOffset = U32(tail, eocd + 16);
            if (cdSize == 0xFFFFFFFF || cdOffset == 0xFFFFFFFF || cdSize > MaxDirectoryBytes) return null;

            long tailStart = fileLength - tail.Length;
            if (cdOffset + cdSize != tailStart + eocd) return null;                     // must end at the end record
            byte[] cd;
            if (cdOffset >= tailStart)
            {
                cd = new byte[cdSize];
                Array.Copy(tail, cdOffset - tailStart, cd, 0, cdSize);
            }
            else
            {
                cd = fetch(cdOffset, (int)cdSize);
                if (cd == null || cd.Length != cdSize) return null;
            }

            var entries = new List<ZipEntryInfo>(count);
            int p = 0;
            for (int n = 0; n < count; n++)
            {
                if (p + 46 > cd.Length || U32(cd, p) != 0x02014b50) return null;
                int nameLen = U16(cd, p + 28), extraLen = U16(cd, p + 30), commentLen = U16(cd, p + 32);
                if (p + 46 + nameLen + extraLen + commentLen > cd.Length) return null;
                // A non-ASCII name without the UTF-8 flag is in some code page; the full
                // download reads it in the system's, so only the full download may handle it.
                if ((U16(cd, p + 8) & 0x800) == 0)
                    for (int b = p + 46; b < p + 46 + nameLen; b++)
                        if (cd[b] >= 0x80) return null;
                var e = new ZipEntryInfo
                {
                    Flags = U16(cd, p + 8),
                    Method = U16(cd, p + 10),
                    Crc32 = U32(cd, p + 16),
                    CompressedSize = U32(cd, p + 20),
                    UncompressedSize = U32(cd, p + 24),
                    LocalHeaderOffset = U32(cd, p + 42),
                    CentralHeaderOffset = cdOffset + p,
                    Name = Encoding.UTF8.GetString(cd, p + 46, nameLen),
                };
                if (e.CompressedSize == 0xFFFFFFFF || e.UncompressedSize == 0xFFFFFFFF ||
                    e.LocalHeaderOffset == 0xFFFFFFFF || e.LocalHeaderOffset >= cdOffset)
                    return null;
                entries.Add(e);
                p += 46 + nameLen + extraLen + commentLen;
            }
            return p == cd.Length ? entries : null;
        }
    }

    /// <summary>What a partial update did.</summary>
    public class DeltaResult
    {
        public int FilesChanged;
        public int FilesRemoved;
        public long BytesDownloaded;
        /// <summary>Files that could not be written or removed (in use); the version is then not recorded.</summary>
        public int Locked;
    }

    /// <summary>
    /// Partial update of an installed addon from its release zip: reads the
    /// zip's table of contents with an HTTP range request, compares size and
    /// CRC-32 of every file with the installed one, fetches only the changed or
    /// new entries (again by range), checks each against the CRC-32 of the
    /// table of contents, and only when everything is downloaded and checked
    /// writes them into the addon folder. With the game closed, files the new
    /// version no longer has are removed, as the full update does.
    ///
    /// Returns null whenever this is not safely possible — the caller then does
    /// the full download: no folder yet, no range support, zip64 or unusual zip
    /// features, a path outside the folder, more than half of the data changed,
    /// a damaged entry, any error. Nothing is written before that decision.
    /// </summary>
    public static class DeltaUpdate
    {
        private const int MaxRanges = 400;

        public static string Describe(DeltaResult r)
        {
            var culture = Loc.Current == Lang.De ? new CultureInfo("de-DE")
                        : Loc.Current == Lang.Fr ? new CultureInfo("fr-FR") : CultureInfo.InvariantCulture;
            string mb = (r.BytesDownloaded / 1048576.0).ToString("0.0", culture);
            int files = r.FilesChanged + r.FilesRemoved;
            return Loc.Format(files == 1 ? "delta.detailOne" : "delta.detail", files, mb);
        }

        public static async Task<DeltaResult> TryApplyAsync(GitHubClient github, string url, string targetDir,
                                                            string folderName, bool removeOrphans,
                                                            Action<long, long> progress, CancellationToken cancel,
                                                            Action<int, int> comparing = null)
        {
            if (!Directory.Exists(targetDir) || IsReparse(targetDir)) return null;
            string staging = Path.Combine(AddonInstaller.TempRoot, "delta_" + Guid.NewGuid().ToString("N"));
            var result = new DeltaResult();
            var clock = System.Diagnostics.Stopwatch.StartNew();
            try
            {
                // A linked folder or file anywhere inside (a developer's checkout, also
                // special files such as compressed or cloud placeholders): writing could
                // go through it. The full download replaces the folder instead.
                if (AnyReparseBelow(targetDir))
                {
                    Logger.Info($"{folderName}: linked or special file inside — full download.");
                    return null;
                }

                // 1. Table of contents: one byte for the file's length, then its end.
                var first = await github.DownloadRangeAsync(url, 0, 0, cancel);
                if (first == null) { Logger.Info($"{folderName}: no range support — full download."); return null; }
                long length = first.TotalLength;
                var tail = await github.DownloadRangeAsync(url, Math.Max(0, length - ZipDirectory.TailLength), length - 1, cancel);
                if (tail == null || tail.TotalLength != length) return null;
                result.BytesDownloaded += first.Data.Length + tail.Data.Length;
                var entries = ZipDirectory.Read(tail.Data, tail.TotalLength, (offset, count) =>
                {
                    var part = github.DownloadRangeAsync(url, offset, offset + count - 1, cancel).GetAwaiter().GetResult();
                    if (part == null) return null;
                    result.BytesDownloaded += part.Data.Length;
                    return part.Data;
                });
                if (entries == null) { Logger.Info($"{folderName}: zip layout not supported — full download."); return null; }

                // 2. Which entries belong to the addon folder, under which relative path.
                var files = MapEntries(entries, folderName);
                if (files == null) { Logger.Warning($"{folderName}: unsafe path in the zip — full download."); return null; }

                Logger.Info($"{folderName}: table of contents read ({files.Count} files) after {clock.ElapsedMilliseconds} ms.");

                // 3. Compare with what is installed.
                // Reading every installed file can take a while (13,000 files for Sku):
                // report progress, so the window's heartbeat has something to say.
                var changed = new List<KeyValuePair<string, ZipEntryInfo>>();
                int compared = 0;
                foreach (var kv in files)
                {
                    cancel.ThrowIfCancellationRequested();
                    if (!SameFile(Path.Combine(targetDir, kv.Key), kv.Value)) changed.Add(kv);
                    if (++compared % 500 == 0) comparing?.Invoke(compared, files.Count);
                }
                Logger.Info($"{folderName}: compared with the installed files after {clock.ElapsedMilliseconds} ms.");
                long total = files.Values.Sum(e => e.CompressedSize);
                long need = changed.Sum(kv => kv.Value.CompressedSize);
                if (total > 0 && need * 2 > total)
                {
                    Logger.Info($"{folderName}: {changed.Count} of {files.Count} files changed — full download.");
                    return null;
                }

                // 4. Fetch the changed entries: one range per run of neighbouring entries.
                var byOffset = entries.OrderBy(e => e.LocalHeaderOffset).ToList();
                long cdStart = entries.Min(e => e.CentralHeaderOffset);
                var ends = new Dictionary<ZipEntryInfo, long>();
                for (int i = 0; i < byOffset.Count; i++)
                    ends[byOffset[i]] = i + 1 < byOffset.Count ? byOffset[i + 1].LocalHeaderOffset : cdStart;
                var wanted = new HashSet<ZipEntryInfo>(changed.Select(kv => kv.Value));
                var ranges = new List<List<ZipEntryInfo>>();
                foreach (var e in byOffset.Where(wanted.Contains))
                {
                    var last = ranges.LastOrDefault();
                    if (last != null && ends[last[last.Count - 1]] == e.LocalHeaderOffset) last.Add(e);
                    else ranges.Add(new List<ZipEntryInfo> { e });
                }
                if (ranges.Count > MaxRanges) { Logger.Info($"{folderName}: {ranges.Count} ranges — full download."); return null; }

                Directory.CreateDirectory(staging);
                var staged = new Dictionary<ZipEntryInfo, string>();
                long fetched = 0, toFetch = ranges.Sum(r => ends[r[r.Count - 1]] - r[0].LocalHeaderOffset);
                foreach (var run in ranges)
                {
                    long from = run[0].LocalHeaderOffset, to = ends[run[run.Count - 1]];
                    if (to - from > GitHubClient.MaxRangeBytes) { Logger.Info($"{folderName}: large change — full download."); return null; }
                    var part = await github.DownloadRangeAsync(url, from, to - 1, cancel);
                    if (part == null || part.Data.Length != to - from) return null;
                    result.BytesDownloaded += part.Data.Length;
                    fetched += part.Data.Length;
                    progress?.Invoke(fetched, toFetch);
                    foreach (var e in run)
                    {
                        string file = Path.Combine(staging, staged.Count.ToString(CultureInfo.InvariantCulture));
                        if (!Extract(part.Data, (int)(e.LocalHeaderOffset - from), e, file))
                        {
                            Logger.Warning($"{folderName}: entry {e.Name} failed its check — full download.");
                            return null;
                        }
                        staged[e] = file;
                    }
                }

                Logger.Info($"{folderName}: {changed.Count} changed files fetched after {clock.ElapsedMilliseconds} ms.");

                // Game closed: work out the files the new version no longer has, and
                // check that every file to be replaced or removed is writable now —
                // all before anything is written. Otherwise nothing is written and the
                // full download (folder swap) takes over; a failure halfway would
                // leave half old, half new behind.
                var orphans = new List<string>();
                if (removeOrphans)
                {
                    var keep = new HashSet<string>(files.Keys, StringComparer.OrdinalIgnoreCase);
                    foreach (var path in FilesBelow(targetDir))
                        if (!keep.Contains(path.Substring(targetDir.TrimEnd('\\').Length + 1))) orphans.Add(path);
                    foreach (var path in changed.Select(kv => Path.Combine(targetDir, kv.Key)).Where(File.Exists).Concat(orphans))
                        if (!Writable(path))
                        {
                            Logger.Info($"{folderName}: {path} cannot be written now — full download.");
                            return null;
                        }
                }

                // 5. Everything is here and checked: write it, TOC files last, so a
                // run stopped halfway never looks like the new version.
                foreach (var kv in changed.OrderBy(kv => kv.Key.EndsWith(".toc", StringComparison.OrdinalIgnoreCase) ? 1 : 0))
                {
                    string target = Path.Combine(targetDir, kv.Key);
                    try
                    {
                        Directory.CreateDirectory(Path.GetDirectoryName(target));
                        File.Copy(staged[kv.Value], target, overwrite: true);
                        result.FilesChanged++;
                    }
                    catch (Exception ex) when (ex is IOException || ex is UnauthorizedAccessException)
                    {
                        Logger.Warning($"Could not write {target} ({ex.Message})");
                        // Game closed: nothing holds the file, so it is read-only or
                        // blocked otherwise. The full download swaps the whole folder
                        // and heals that; retrying here would fail on every run.
                        if (removeOrphans) return null;
                        result.Locked++;
                    }
                }
                foreach (var path in orphans)
                {
                    try { File.Delete(path); result.FilesRemoved++; }
                    catch (Exception ex) when (ex is IOException || ex is UnauthorizedAccessException)
                    {
                        Logger.Warning($"Could not remove {path} ({ex.Message})");
                        if (removeOrphans) return null;
                        result.Locked++;
                    }
                }
                Logger.Info($"{folderName}: partial update — {result.FilesChanged} written, {result.FilesRemoved} removed, " +
                            $"{result.BytesDownloaded} bytes downloaded, {result.Locked} in use.");
                return result;
            }
            catch (OperationCanceledException) { throw; }
            catch (Exception ex)
            {
                Logger.Warning($"{folderName}: partial update not possible ({ex.GetType().Name}: {ManagedSources.Clip(ex.Message)}) — full download.");
                return null;
            }
            finally
            {
                try { if (Directory.Exists(staging)) Directory.Delete(staging, true); } catch { }
            }
        }

        /// <summary>
        /// Relative path (Windows separators) -> entry, for the entries of the
        /// addon folder: below "folderName/" when the zip has that folder, below
        /// its only top folder, or at the root — as the full install picks its
        /// source folder. Null when any file path is not plainly inside.
        /// </summary>
        internal static Dictionary<string, ZipEntryInfo> MapEntries(List<ZipEntryInfo> entries, string folderName)
        {
            var fileEntries = entries.Where(e => !e.Name.EndsWith("/")).ToList();
            string prefix = "";
            if (fileEntries.Any(e => e.Name.StartsWith(folderName + "/", StringComparison.Ordinal)))
                prefix = folderName + "/";
            else
            {
                var tops = fileEntries.Select(e => e.Name.Contains("/") ? e.Name.Substring(0, e.Name.IndexOf('/') + 1) : "").Distinct().ToList();
                if (tops.Count == 1 && tops[0] != "") prefix = tops[0];
            }

            var map = new Dictionary<string, ZipEntryInfo>(StringComparer.OrdinalIgnoreCase);
            foreach (var e in fileEntries)
            {
                if (!SafePath(e.Name)) return null;
                if (!e.Name.StartsWith(prefix, StringComparison.Ordinal)) continue;
                string rel = e.Name.Substring(prefix.Length);
                if (rel.Length == 0 || map.ContainsKey(rel.Replace('/', '\\'))) return null;
                map[rel.Replace('/', '\\')] = e;
            }
            return map;
        }

        private static bool SafePath(string name)
        {
            if (name.Length == 0 || name.StartsWith("/") || name.IndexOf('\\') >= 0 || name.IndexOf(':') >= 0) return false;
            foreach (var seg in name.Split('/'))
            {
                if (seg.Length == 0 || seg == "." || seg == ".." || seg.IndexOfAny(Path.GetInvalidFileNameChars()) >= 0 ||
                    seg.EndsWith(".") || seg.EndsWith(" "))
                    return false;
                string stem = seg.Split('.')[0].TrimEnd(' ').ToUpperInvariant();
                if (DeviceNames.Contains(stem)) return false;
            }
            return true;
        }

        private static bool SameFile(string path, ZipEntryInfo e)
        {
            try
            {
                var info = new FileInfo(path);
                if (!info.Exists || info.Length != e.UncompressedSize) return false;
                using (var s = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete))
                    return Crc32.Compute(s) == e.Crc32;
            }
            catch (Exception ex) when (ex is IOException || ex is UnauthorizedAccessException)
            {
                return false;   // unreadable: treat as changed; writing it will tell if it is in use
            }
        }

        /// <summary>Unpacks one entry from a fetched range into <paramref name="file"/>, checking size and CRC-32.</summary>
        private static bool Extract(byte[] data, int at, ZipEntryInfo e, string file)
        {
            if (at < 0 || at + 30 > data.Length) return false;
            if (BitConverter.ToUInt32(data, at) != 0x04034b50) return false;
            int flags = BitConverter.ToUInt16(data, at + 6), method = BitConverter.ToUInt16(data, at + 8);
            if ((flags & 1) != 0 || (e.Flags & 1) != 0) return false;                      // encrypted
            if (method != e.Method || (method != 0 && method != 8)) return false;
            int start = at + 30 + BitConverter.ToUInt16(data, at + 26) + BitConverter.ToUInt16(data, at + 28);
            if (start + e.CompressedSize > data.Length) return false;

            using (var raw = new MemoryStream(data, start, (int)e.CompressedSize, false))
            using (Stream src = method == 8 ? new DeflateStream(raw, CompressionMode.Decompress) : (Stream)raw)
            using (var dst = new FileStream(file, FileMode.Create, FileAccess.Write))
            {
                var buf = new byte[1 << 16];
                uint crc = 0;
                long length = 0;
                int n;
                while ((n = src.Read(buf, 0, buf.Length)) > 0)
                {
                    length += n;
                    if (length > e.UncompressedSize) return false;
                    crc = Crc32.Update(crc, buf, 0, n);
                    dst.Write(buf, 0, n);
                }
                return length == e.UncompressedSize && crc == e.Crc32;
            }
        }

        private static readonly HashSet<string> DeviceNames = new HashSet<string>(
            new[] { "CON", "PRN", "AUX", "NUL", "CONIN$", "CONOUT$" }
                .Concat(new[] { "0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "\u00b9", "\u00b2", "\u00b3" }
                    .SelectMany(d => new[] { "COM" + d, "LPT" + d })));

        private static bool Writable(string path)
        {
            try
            {
                if ((File.GetAttributes(path) & FileAttributes.ReadOnly) != 0) return false;
                using (new FileStream(path, FileMode.Open, FileAccess.ReadWrite, FileShare.None)) { }
                return true;
            }
            catch (Exception ex) when (ex is IOException || ex is UnauthorizedAccessException) { return false; }
        }

        private static bool AnyReparseBelow(string dir)
        {
            foreach (var f in Directory.GetFiles(dir)) if (IsReparse(f)) return true;
            foreach (var d in Directory.GetDirectories(dir)) if (IsReparse(d) || AnyReparseBelow(d)) return true;
            return false;
        }

        /// <summary>Every file below <paramref name="dir"/>, without following symlinks or junctions.</summary>
        private static IEnumerable<string> FilesBelow(string dir)
        {
            foreach (var f in Directory.GetFiles(dir)) yield return f;
            foreach (var d in Directory.GetDirectories(dir))
            {
                if (IsReparse(d)) continue;
                foreach (var f in FilesBelow(d)) yield return f;
            }
        }

        private static bool IsReparse(string path)
        {
            try { return (File.GetAttributes(path) & FileAttributes.ReparsePoint) != 0; }
            catch { return true; }   // unknown counts as linked: the safe side
        }
    }
}
