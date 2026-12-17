using System;
using System.Collections.Generic;
using System.IO;
using System.Net;
using System.Net.Sockets;
using System.Text;
using System.Threading;

namespace SkuInstaller
{
    /// <summary>
    /// Minimal HTTP/1.1 file server on 127.0.0.1 for the offline checks. Serves
    /// byte arrays registered under a path, honours single "Range: bytes=a-b"
    /// requests (206) unless <see cref="RangesEnabled"/> is off, and counts the
    /// bytes it sent so a check can prove how much was actually downloaded.
    /// Loopback only and an ephemeral port, so nothing outside this machine can
    /// reach it and no firewall prompt appears.
    /// </summary>
    internal sealed class TestHttpServer : IDisposable
    {
        private readonly TcpListener _listener;
        private readonly Dictionary<string, byte[]> _files = new Dictionary<string, byte[]>(StringComparer.Ordinal);
        private readonly Dictionary<string, string> _redirects = new Dictionary<string, string>(StringComparer.Ordinal);
        private readonly Thread _thread;
        private volatile bool _stopping;

        public bool RangesEnabled = true;
        public long BytesSent;
        public int Requests;
        public readonly List<string> RangeRequests = new List<string>();

        public TestHttpServer()
        {
            _listener = new TcpListener(IPAddress.Loopback, 0);
            _listener.Start();
            _thread = new Thread(Loop) { IsBackground = true };
            _thread.Start();
        }

        public string BaseUrl => $"http://127.0.0.1:{((IPEndPoint)_listener.LocalEndpoint).Port}";

        public string Add(string path, byte[] content)
        {
            lock (_files) _files[path] = content;
            return BaseUrl + path;
        }

        /// <summary>Answers <paramref name="from"/> with a 302 to <paramref name="to"/>, as GitHub's release downloads do.</summary>
        public string AddRedirect(string from, string to)
        {
            lock (_files) _redirects[from] = to;
            return BaseUrl + from;
        }

        public void ResetCounters()
        {
            lock (_files) { BytesSent = 0; Requests = 0; RangeRequests.Clear(); }
        }

        private void Loop()
        {
            while (!_stopping)
            {
                TcpClient client;
                try { client = _listener.AcceptTcpClient(); }
                catch { return; }
                ThreadPool.QueueUserWorkItem(_ => Serve(client));
            }
        }

        private void Serve(TcpClient client)
        {
            using (client)
            {
                try
                {
                    var stream = client.GetStream();
                    var reader = new StreamReader(stream, Encoding.ASCII, false, 4096, true);
                    while (true)
                    {
                        string requestLine = reader.ReadLine();
                        if (string.IsNullOrEmpty(requestLine)) return;
                        string range = null;
                        bool close = false;
                        string line;
                        while (!string.IsNullOrEmpty(line = reader.ReadLine()))
                        {
                            if (line.StartsWith("Range:", StringComparison.OrdinalIgnoreCase))
                                range = line.Substring(6).Trim();
                            if (line.StartsWith("Connection:", StringComparison.OrdinalIgnoreCase) &&
                                line.IndexOf("close", StringComparison.OrdinalIgnoreCase) >= 0)
                                close = true;
                        }

                        string[] parts = requestLine.Split(' ');
                        string path = parts.Length > 1 ? parts[1] : "/";
                        byte[] content;
                        string redirect;
                        lock (_files)
                        {
                            _redirects.TryGetValue(path, out redirect);
                            _files.TryGetValue(path, out content);
                            if (redirect == null)
                            {
                                Requests++;
                                if (range != null) RangeRequests.Add(range);
                            }
                        }

                        if (redirect != null)
                        {
                            Write(stream, $"HTTP/1.1 302 Found\r\nLocation: {BaseUrl}{redirect}\r\nContent-Length: 0\r\n\r\n", null, 0, 0);
                        }
                        else if (content == null)
                        {
                            Write(stream, "HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\n\r\n", null, 0, 0);
                        }
                        else if (range != null && RangesEnabled && range.StartsWith("bytes=-", StringComparison.Ordinal))
                        {
                            Write(stream, "HTTP/1.1 501 Unsupported client range\r\nContent-Length: 0\r\n\r\n", null, 0, 0);
                        }
                        else if (range != null && RangesEnabled && TryParseRange(range, content.Length, out long from, out long to))
                        {
                            Write(stream,
                                $"HTTP/1.1 206 Partial Content\r\nContent-Length: {to - from + 1}\r\n" +
                                $"Content-Range: bytes {from}-{to}/{content.Length}\r\nAccept-Ranges: bytes\r\n\r\n",
                                content, from, to - from + 1);
                        }
                        else
                        {
                            Write(stream,
                                $"HTTP/1.1 200 OK\r\nContent-Length: {content.Length}\r\n" +
                                (RangesEnabled ? "Accept-Ranges: bytes\r\n" : "") + "\r\n",
                                content, 0, content.Length);
                        }
                        if (close) return;
                    }
                }
                catch { }
            }
        }

        private void Write(NetworkStream stream, string head, byte[] body, long offset, long count)
        {
            byte[] h = Encoding.ASCII.GetBytes(head);
            stream.Write(h, 0, h.Length);
            if (body != null && count > 0)
            {
                stream.Write(body, (int)offset, (int)count);
                lock (_files) BytesSent += count;
            }
            stream.Flush();
        }

        private static bool TryParseRange(string header, long length, out long from, out long to)
        {
            from = to = 0;
            if (!header.StartsWith("bytes=", StringComparison.OrdinalIgnoreCase)) return false;
            string spec = header.Substring(6);
            if (spec.IndexOf(',') >= 0) return false;
            int dash = spec.IndexOf('-');
            if (dash < 0) return false;
            string a = spec.Substring(0, dash), b = spec.Substring(dash + 1);
            if (a.Length == 0) return false;   // "last N bytes": refused, as GitHub's storage does
            if (!long.TryParse(a, out from)) return false;
            to = b.Length == 0 ? length - 1 : (long.TryParse(b, out long t) ? Math.Min(t, length - 1) : -1);
            return from <= to && from < length;
        }

        public void Dispose()
        {
            _stopping = true;
            try { _listener.Stop(); } catch { }
        }
    }
}
