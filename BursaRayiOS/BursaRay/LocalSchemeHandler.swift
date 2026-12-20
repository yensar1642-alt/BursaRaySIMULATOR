import WebKit

/// `bursaray://game/...` isteklerini uygulama paketindeki `Game` klasöründen yanıtlar.
///
/// Neden file:// değil? WKWebView, file:// altında fetch/XHR ile .wasm ve .data dosyalarını okuyamaz
/// ve Unity yükleyicisi çalışmaz. Özel şema, doğru Content-Type ile (ör. application/wasm) servis etmeyi sağlar;
/// ağ bağlantısı ve yerel HTTP sunucusu gerekmez. Büyük dosyalar parça parça gönderilir (bellek şişmez).
final class LocalSchemeHandler: NSObject, WKURLSchemeHandler {
    private let root: URL
    private let io = DispatchQueue(label: "bursaray.scheme.io", qos: .userInitiated, attributes: .concurrent)
    /// Yalnızca ana iş parçacığından erişilir. `stop` sonrası görevlere yanıt vermemek için tutulur.
    private var active = Set<ObjectIdentifier>()
    private let chunkSize = 1 << 20 // 1 MB

    init(root: URL) {
        self.root = root.standardizedFileURL
        super.init()
    }

    // MARK: WKURLSchemeHandler

    func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
        guard let url = task.request.url, url.scheme == Config.scheme else {
            task.didFailWithError(URLError(.badURL))
            return
        }
        var rel = url.path
        if rel.isEmpty || rel == "/" { rel = "/index.html" }
        let fileURL = root.appendingPathComponent(String(rel.dropFirst())).standardizedFileURL

        // Klasör dışına çıkmayı (../) engelle.
        guard fileURL.path.hasPrefix(root.path + "/") else { respond(task, url, status: 403); return }
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: fileURL.path, isDirectory: &isDir), !isDir.boolValue else {
            respond(task, url, status: 404)
            return
        }

        let id = ObjectIdentifier(task as AnyObject)
        active.insert(id)
        let range = task.request.value(forHTTPHeaderField: "Range")
        io.async { [weak self] in
            self?.serve(task, id: id, url: url, file: fileURL, rangeHeader: range)
        }
    }

    func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {
        active.remove(ObjectIdentifier(task as AnyObject))
    }

    // MARK: Servis

    private func respond(_ task: WKURLSchemeTask, _ url: URL, status: Int) {
        let body = Data("\(status)".utf8)
        let headers = ["Content-Type": "text/plain", "Content-Length": "\(body.count)", "Cache-Control": "no-store"]
        if let r = HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: headers) {
            task.didReceive(r)
            task.didReceive(body)
            task.didFinish()
        } else {
            task.didFailWithError(URLError(.unknown))
        }
    }

    /// Ana iş parçacığında, görev hâlâ aktifse çalıştırır. false dönerse görev iptal edilmiştir.
    private func onMain(_ id: ObjectIdentifier, _ body: () -> Void) -> Bool {
        var ok = false
        DispatchQueue.main.sync {
            if self.active.contains(id) { body(); ok = true }
        }
        return ok
    }

    private func serve(_ task: WKURLSchemeTask, id: ObjectIdentifier, url: URL, file: URL, rangeHeader: String?) {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: file.path),
              let size = (attrs[.size] as? NSNumber)?.int64Value,
              let handle = try? FileHandle(forReadingFrom: file) else {
            _ = onMain(id) { task.didFailWithError(URLError(.fileDoesNotExist)); self.active.remove(id) }
            return
        }
        defer { try? handle.close() }

        var start: Int64 = 0
        var end: Int64 = max(size - 1, 0)
        var status = 200
        if let header = rangeHeader, let r = Self.parseRange(header, size: size) {
            start = r.0; end = r.1; status = 206
        }
        let length = size == 0 ? 0 : end - start + 1

        var headers = [
            "Content-Type": Self.mime(for: file),
            "Content-Length": "\(length)",
            "Cache-Control": "no-store",
            "Accept-Ranges": "bytes"
        ]
        if status == 206 { headers["Content-Range"] = "bytes \(start)-\(end)/\(size)" }
        guard let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: headers) else {
            _ = onMain(id) { task.didFailWithError(URLError(.unknown)); self.active.remove(id) }
            return
        }
        guard onMain(id, { task.didReceive(response) }) else { return }

        try? handle.seek(toOffset: UInt64(start))
        var remaining = length
        while remaining > 0 {
            let n = Int(min(Int64(chunkSize), remaining))
            guard let data = try? handle.read(upToCount: n), !data.isEmpty else { break }
            remaining -= Int64(data.count)
            // Ana iş parçacığı bu parçayı teslim edene kadar beklenir: bellek şişmesini önler.
            guard onMain(id, { task.didReceive(data) }) else { return }
        }
        _ = onMain(id) {
            if remaining > 0 { task.didFailWithError(URLError(.networkConnectionLost)) } else { task.didFinish() }
            self.active.remove(id)
        }
    }

    // MARK: Yardımcılar

    /// "bytes=a-b", "bytes=a-" ve "bytes=-n" biçimlerini destekler.
    private static func parseRange(_ header: String, size: Int64) -> (Int64, Int64)? {
        guard size > 0, header.hasPrefix("bytes=") else { return nil }
        let spec = header.dropFirst(6).split(separator: ",").first.map(String.init) ?? ""
        let parts = spec.split(separator: "-", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 2 else { return nil }
        if parts[0].isEmpty, let n = Int64(parts[1]), n > 0 {
            return (max(size - n, 0), size - 1)
        }
        guard let a = Int64(parts[0]), a < size else { return nil }
        let b = Int64(parts[1]).map { min($0, size - 1) } ?? (size - 1)
        return b >= a ? (a, b) : nil
    }

    static func mime(for file: URL) -> String {
        var name = file.lastPathComponent.lowercased()
        if name.hasSuffix(".unityweb") { name = String(name.dropLast(".unityweb".count)) }
        switch (name as NSString).pathExtension {
        case "html", "htm": return "text/html; charset=utf-8"
        case "js", "mjs":   return "application/javascript; charset=utf-8"
        case "wasm":        return "application/wasm"
        case "json":        return "application/json; charset=utf-8"
        case "css":         return "text/css; charset=utf-8"
        case "txt":         return "text/plain; charset=utf-8"
        case "png":         return "image/png"
        case "jpg", "jpeg": return "image/jpeg"
        case "gif":         return "image/gif"
        case "svg":         return "image/svg+xml"
        case "ico":         return "image/x-icon"
        case "mp3":         return "audio/mpeg"
        case "ogg":         return "audio/ogg"
        case "wav":         return "audio/wav"
        case "mp4":         return "video/mp4"
        default:            return "application/octet-stream"
        }
    }
}
