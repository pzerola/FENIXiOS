import Foundation
import WebKit

/// Lokálny WKURLSchemeHandler, ktorý obsluhuje vstavaný súbor www/index.html
/// cez pevný pôvod `rancfenix://app`, vďaka čomu localStorage a sessionStorage
/// fungujú spoľahlivo a pretrvávajú medzi spusteniami a aktualizáciami aplikácie.
final class LocalSchemeHandler: NSObject, WKURLSchemeHandler {

    static let scheme = "rancfenix"
    static let host = "app"
    static let startURL = URL(string: "rancfenix://app/index.html")!

    private var stoppedTasks = Set<ObjectIdentifier>()

    func webView(_ webView: WKWebView, start urlSchemeTask: WKURLSchemeTask) {
        let taskID = ObjectIdentifier(urlSchemeTask)
        stoppedTasks.remove(taskID)

        guard let url = urlSchemeTask.request.url else {
            finish(urlSchemeTask, id: taskID, withError: URLError(.badURL))
            return
        }

        let rawPath = url.path
        let normalizedPath = (rawPath.isEmpty || rawPath == "/") ? "/index.html" : rawPath
        let relativePath = String(normalizedPath.dropFirst())

        if let fileURL = resolveBundleFile(relativePath: relativePath),
           let data = try? Data(contentsOf: fileURL) {
            let mimeType = Self.mimeType(for: fileURL.pathExtension)
            let headers: [String: String] = [
                "Content-Type": mimeType,
                "Content-Length": String(data.count),
                "Cache-Control": "no-cache"
            ]
            guard let response = HTTPURLResponse(
                url: url,
                statusCode: 200,
                httpVersion: "HTTP/1.1",
                headerFields: headers
            ) else {
                finish(urlSchemeTask, id: taskID, withError: URLError(.cannotParseResponse))
                return
            }
            if !stoppedTasks.contains(taskID) {
                urlSchemeTask.didReceive(response)
            }
            if !stoppedTasks.contains(taskID) {
                urlSchemeTask.didReceive(data)
            }
            if !stoppedTasks.contains(taskID) {
                urlSchemeTask.didFinish()
            }
            stoppedTasks.remove(taskID)
            return
        }

        // Neznámy lokálny súbor (napr. favicon.ico) – korektná 404 bez pádu aplikácie
        let notFoundHeaders = [
            "Content-Type": "text/plain; charset=utf-8",
            "Content-Length": "0"
        ]
        if let response = HTTPURLResponse(
            url: url,
            statusCode: 404,
            httpVersion: "HTTP/1.1",
            headerFields: notFoundHeaders
        ) {
            if !stoppedTasks.contains(taskID) {
                urlSchemeTask.didReceive(response)
            }
            if !stoppedTasks.contains(taskID) {
                urlSchemeTask.didReceive(Data())
            }
            if !stoppedTasks.contains(taskID) {
                urlSchemeTask.didFinish()
            }
        }
        stoppedTasks.remove(taskID)
    }

    func webView(_ webView: WKWebView, stop urlSchemeTask: WKURLSchemeTask) {
        stoppedTasks.insert(ObjectIdentifier(urlSchemeTask))
    }

    private func finish(_ task: WKURLSchemeTask, id: ObjectIdentifier, withError error: Error) {
        if !stoppedTasks.contains(id) {
            task.didFailWithError(error)
        }
        stoppedTasks.remove(id)
    }

    private func resolveBundleFile(relativePath: String) -> URL? {
        // Ochrana pred path traversal
        if relativePath.contains("..") {
            return nil
        }

        let nsPath = relativePath as NSString
        let ext = nsPath.pathExtension
        let nameWithSubdir = nsPath.deletingPathExtension
        let baseName = (nameWithSubdir as NSString).lastPathComponent
        let subdir = (nameWithSubdir as NSString).deletingLastPathComponent

        let wwwSubdir = subdir.isEmpty ? "www" : "www/\(subdir)"
        if let url = Bundle.main.url(forResource: baseName, withExtension: ext, subdirectory: wwwSubdir) {
            return url
        }
        if subdir.isEmpty, let url = Bundle.main.url(forResource: baseName, withExtension: ext) {
            return url
        }
        return nil
    }

    private static func mimeType(for pathExtension: String) -> String {
        switch pathExtension.lowercased() {
        case "html", "htm": return "text/html; charset=utf-8"
        case "js", "mjs":   return "application/javascript; charset=utf-8"
        case "css":         return "text/css; charset=utf-8"
        case "json":        return "application/json; charset=utf-8"
        case "svg":         return "image/svg+xml"
        case "png":         return "image/png"
        case "jpg", "jpeg": return "image/jpeg"
        case "webp":        return "image/webp"
        case "ico":         return "image/x-icon"
        case "woff2":       return "font/woff2"
        case "woff":        return "font/woff"
        case "ttf":         return "font/ttf"
        default:            return "application/octet-stream"
        }
    }
}
