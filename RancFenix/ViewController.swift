import UIKit
import WebKit

final class ViewController: UIViewController, WKNavigationDelegate, WKUIDelegate, UIScrollViewDelegate {

    private var webView: WKWebView!
    private let schemeHandler = LocalSchemeHandler()

    // Farby zodpovedajú pôvodnej webovej aplikácii (wood-800 hlavička, parchment-100 pozadie)
    private let wood800 = UIColor(red: 0x42 / 255.0, green: 0x28 / 255.0, blue: 0x17 / 255.0, alpha: 1.0)
    private let parchment100 = UIColor(red: 0xF5 / 255.0, green: 0xEF / 255.0, blue: 0xE1 / 255.0, alpha: 1.0)

    override var preferredStatusBarStyle: UIStatusBarStyle {
        return .lightContent
    }

    override var prefersStatusBarHidden: Bool {
        return false
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        // Horná safe area (pod stavovým riadkom / Dynamic Island) má farbu hlavičky #422817
        view.backgroundColor = wood800

        // Zvyšná oblasť (boky v landscape a spodná oblasť pod Home Indicator) má farbu pozadia #F5EFE1
        let parchmentBackground = UIView()
        parchmentBackground.translatesAutoresizingMaskIntoConstraints = false
        parchmentBackground.backgroundColor = parchment100
        view.addSubview(parchmentBackground)

        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        config.setURLSchemeHandler(schemeHandler, forURLScheme: LocalSchemeHandler.scheme)
        config.defaultWebpagePreferences.allowsContentJavaScript = true
        config.preferences.javaScriptCanOpenWindowsAutomatically = true
        config.allowsInlineMediaPlayback = true

        // Polyfill pre crypto.subtle.digest('SHA-256', ...) potrebný pre PIN zámok,
        // pretože WKWebView pod vlastnou schémou (rancfenix://) nemusí vystaviť Web Crypto API.
        // Pôvodný súbor index.html zostáva úplne nezmenený.
        let sha256Script = WKUserScript(
            source: Self.sha256PolyfillJS,
            injectionTime: .atDocumentStart,
            forMainFrameOnly: true
        )
        config.userContentController.addUserScript(sha256Script)

        webView = WKWebView(frame: .zero, configuration: config)
        webView.translatesAutoresizingMaskIntoConstraints = false
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.scrollView.delegate = self
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.scrollView.bounces = true
        webView.scrollView.minimumZoomScale = 1.0
        webView.scrollView.maximumZoomScale = 1.0
        webView.allowsBackForwardNavigationGestures = false
        webView.isOpaque = false
        webView.backgroundColor = parchment100
        webView.scrollView.backgroundColor = parchment100

        view.addSubview(webView)

        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            parchmentBackground.topAnchor.constraint(equalTo: safe.topAnchor),
            parchmentBackground.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            parchmentBackground.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            parchmentBackground.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            webView.topAnchor.constraint(equalTo: safe.topAnchor),
            webView.leadingAnchor.constraint(equalTo: safe.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: safe.trailingAnchor),
            webView.bottomAnchor.constraint(equalTo: safe.bottomAnchor)
        ])

        let request = URLRequest(url: LocalSchemeHandler.startURL)
        webView.load(request)
    }

    // MARK: - UIScrollViewDelegate

    // Zabraňuje neželanému priblíženiu stránky pri ťuknutí na vstupné polia v iOS WKWebView
    func viewForZooming(in scrollView: UIScrollView) -> UIView? {
        return nil
    }

    // MARK: - WKNavigationDelegate

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        guard let url = navigationAction.request.url else {
            decisionHandler(.allow)
            return
        }

        let scheme = url.scheme?.lowercased() ?? ""
        if scheme == LocalSchemeHandler.scheme || scheme == "about" || scheme == "data" || scheme == "blob" {
            decisionHandler(.allow)
            return
        }

        // Externé odkazy v hlavnom rámci (napr. Google Mapy z poznámok pastvín) otvor mimo aplikácie
        if navigationAction.targetFrame?.isMainFrame == true && isExternalScheme(scheme) {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
            decisionHandler(.cancel)
            return
        }

        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        let nsError = error as NSError
        if nsError.code == NSURLErrorCancelled { return }
        NSLog("RancFenix WebView provisional navigation error: %@", error.localizedDescription)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        let nsError = error as NSError
        if nsError.code == NSURLErrorCancelled { return }
        NSLog("RancFenix WebView navigation error: %@", error.localizedDescription)
    }

    // MARK: - WKUIDelegate

    // Obsluha target="_blank" odkazov (napr. Google Mapy v poznámkach pastvín)
    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        if navigationAction.targetFrame == nil, let url = navigationAction.request.url {
            let scheme = url.scheme?.lowercased() ?? ""
            if isExternalScheme(scheme) {
                UIApplication.shared.open(url, options: [:], completionHandler: nil)
            }
        }
        return nil
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptAlertPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping () -> Void
    ) {
        let alert = UIAlertController(title: "Ranč Fénix", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in
            completionHandler()
        })
        topPresenter().present(alert, animated: true)
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptConfirmPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping (Bool) -> Void
    ) {
        let alert = UIAlertController(title: "Ranč Fénix", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Zrušiť", style: .cancel) { _ in
            completionHandler(false)
        })
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in
            completionHandler(true)
        })
        topPresenter().present(alert, animated: true)
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptTextInputPanelWithPrompt prompt: String,
        defaultText: String?,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping (String?) -> Void
    ) {
        let alert = UIAlertController(title: "Ranč Fénix", message: prompt, preferredStyle: .alert)
        alert.addTextField { textField in
            textField.text = defaultText
        }
        alert.addAction(UIAlertAction(title: "Zrušiť", style: .cancel) { _ in
            completionHandler(nil)
        })
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in
            completionHandler(alert.textFields?.first?.text)
        })
        topPresenter().present(alert, animated: true)
    }

    // MARK: - Helpers

    private func isExternalScheme(_ scheme: String) -> Bool {
        return ["http", "https", "tel", "mailto", "maps", "geo"].contains(scheme)
    }

    private func topPresenter() -> UIViewController {
        var top: UIViewController = self
        while let presented = top.presentedViewController {
            top = presented
        }
        return top
    }

    // MARK: - FIPS 180-4 SHA-256 Polyfill pre non-secure WKWebView kontext

    private static let sha256PolyfillJS = #"""
    (function() {
      if (window.crypto && window.crypto.subtle && typeof window.crypto.subtle.digest === 'function') {
        return;
      }

      var K = new Uint32Array([
        0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
        0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
        0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
        0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
        0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
        0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
        0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
        0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2
      ]);

      function ror(x, n) {
        return (x >>> n) | (x << (32 - n));
      }

      function sha256(bytes) {
        var H0 = 0x6a09e667, H1 = 0xbb67ae85, H2 = 0x3c6ef372, H3 = 0xa54ff53a;
        var H4 = 0x510e527f, H5 = 0x9b05688c, H6 = 0x1f83d9ab, H7 = 0x5be0cd19;

        var len = bytes.length;
        var paddedLen = Math.ceil((len + 9) / 64) * 64;
        var padded = new Uint8Array(paddedLen);
        padded.set(bytes);
        padded[len] = 0x80;

        var view = new DataView(padded.buffer);
        var bitLenHi = Math.floor(len / 0x20000000);
        var bitLenLo = (len << 3) >>> 0;
        view.setUint32(paddedLen - 8, bitLenHi, false);
        view.setUint32(paddedLen - 4, bitLenLo, false);

        var w = new Uint32Array(64);
        for (var i = 0; i < paddedLen; i += 64) {
          for (var j = 0; j < 16; j++) {
            w[j] = view.getUint32(i + j * 4, false);
          }
          for (var j = 16; j < 64; j++) {
            var s0 = ror(w[j - 15], 7) ^ ror(w[j - 15], 18) ^ (w[j - 15] >>> 3);
            var s1 = ror(w[j - 2], 17) ^ ror(w[j - 2], 19) ^ (w[j - 2] >>> 10);
            w[j] = (w[j - 16] + s0 + w[j - 7] + s1) >>> 0;
          }

          var a = H0, b = H1, c = H2, d = H3;
          var e = H4, f = H5, g = H6, h = H7;

          for (var j = 0; j < 64; j++) {
            var S1 = ror(e, 6) ^ ror(e, 11) ^ ror(e, 25);
            var ch = (e & f) ^ ((~e) & g);
            var temp1 = (h + S1 + ch + K[j] + w[j]) >>> 0;
            var S0 = ror(a, 2) ^ ror(a, 13) ^ ror(a, 22);
            var maj = (a & b) ^ (a & c) ^ (b & c);
            var temp2 = (S0 + maj) >>> 0;

            h = g; g = f; f = e;
            e = (d + temp1) >>> 0;
            d = c; c = b; b = a;
            a = (temp1 + temp2) >>> 0;
          }

          H0 = (H0 + a) >>> 0; H1 = (H1 + b) >>> 0;
          H2 = (H2 + c) >>> 0; H3 = (H3 + d) >>> 0;
          H4 = (H4 + e) >>> 0; H5 = (H5 + f) >>> 0;
          H6 = (H6 + g) >>> 0; H7 = (H7 + h) >>> 0;
        }

        var out = new ArrayBuffer(32);
        var outView = new DataView(out);
        outView.setUint32(0, H0, false); outView.setUint32(4, H1, false);
        outView.setUint32(8, H2, false); outView.setUint32(12, H3, false);
        outView.setUint32(16, H4, false); outView.setUint32(20, H5, false);
        outView.setUint32(24, H6, false); outView.setUint32(28, H7, false);
        return out;
      }

      var subtlePolyfill = {
        digest: function(algorithm, data) {
          var name = (typeof algorithm === 'string' ? algorithm : (algorithm && algorithm.name) || '').toUpperCase();
          if (name !== 'SHA-256') {
            return Promise.reject(new DOMException('Unsupported algorithm: ' + name, 'NotSupportedError'));
          }
          var bytes;
          if (data instanceof ArrayBuffer) {
            bytes = new Uint8Array(data);
          } else if (ArrayBuffer.isView(data)) {
            bytes = new Uint8Array(data.buffer, data.byteOffset, data.byteLength);
          } else {
            return Promise.reject(new TypeError('Expected BufferSource'));
          }
          return Promise.resolve(sha256(bytes));
        }
      };

      try {
        if (!window.crypto) {
          Object.defineProperty(window, 'crypto', { value: { subtle: subtlePolyfill }, configurable: true });
        } else {
          Object.defineProperty(window.crypto, 'subtle', { value: subtlePolyfill, configurable: true });
        }
      } catch (err) {
        try {
          window.crypto = Object.assign({}, window.crypto || {}, { subtle: subtlePolyfill });
        } catch (_) {}
      }
    })();
    """#
}
