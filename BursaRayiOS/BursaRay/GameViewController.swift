import UIKit
import WebKit

final class GameViewController: UIViewController {
    private var webView: WKWebView!
    private var schemeHandler: LocalSchemeHandler!
    private let loadingView = UIView()
    private let spinner = UIActivityIndicatorView(style: .large)
    private var loadingHidden = false

    // MARK: Ekran davranışı

    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }
    override var shouldAutorotate: Bool { true }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        Config.landscapeOnly ? .landscape : .allButUpsideDown
    }
    /// Kenar kaydırmaları oyun sırasında kazara ana ekrana dönmesin (iki kez kaydırmak gerekir).
    override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge { .all }

    // MARK: Yaşam döngüsü

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Config.backgroundColor
        view.isMultipleTouchEnabled = true
        setUpWebView()
        setUpLoadingView()
        loadGame()
    }

    private func setUpWebView() {
        guard let gameRoot = Bundle.main.resourceURL?.appendingPathComponent(Config.gameFolder, isDirectory: true),
              FileManager.default.fileExists(atPath: gameRoot.appendingPathComponent("index.html").path) else {
            showFatal("Oyun dosyaları uygulama paketinde bulunamadı (Game/index.html).")
            return
        }
        schemeHandler = LocalSchemeHandler(root: gameRoot)

        let config = WKWebViewConfiguration()
        config.setURLSchemeHandler(schemeHandler, forURLScheme: Config.scheme)
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.preferences.javaScriptCanOpenWindowsAutomatically = false

        let controller = WKUserContentController()
        controller.addUserScript(WKUserScript(source: Self.injectedScript(maxPixelRatio: Config.maxPixelRatio),
                                              injectionTime: .atDocumentStart, forMainFrameOnly: true))
        controller.add(WeakScriptHandler(self), name: "shell")
        config.userContentController = controller

        let web = WKWebView(frame: .zero, configuration: config)
        web.translatesAutoresizingMaskIntoConstraints = false
        web.isOpaque = true
        web.backgroundColor = Config.backgroundColor
        web.scrollView.backgroundColor = Config.backgroundColor
        web.scrollView.isScrollEnabled = false
        web.scrollView.bounces = false
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.scrollView.pinchGestureRecognizer?.isEnabled = false
        web.scrollView.delegate = self
        web.allowsBackForwardNavigationGestures = false
        web.allowsLinkPreview = false
        web.navigationDelegate = self
        web.uiDelegate = self
        #if DEBUG
        if #available(iOS 16.4, *) { web.isInspectable = true } // Safari > Geliştirici menüsünden hata ayıklama
        #endif
        view.addSubview(web)

        if Config.respectSafeArea {
            let guide = view.safeAreaLayoutGuide
            NSLayoutConstraint.activate([
                web.topAnchor.constraint(equalTo: guide.topAnchor),
                web.bottomAnchor.constraint(equalTo: guide.bottomAnchor),
                web.leadingAnchor.constraint(equalTo: guide.leadingAnchor),
                web.trailingAnchor.constraint(equalTo: guide.trailingAnchor)
            ])
        } else {
            NSLayoutConstraint.activate([
                web.topAnchor.constraint(equalTo: view.topAnchor),
                web.bottomAnchor.constraint(equalTo: view.bottomAnchor),
                web.leadingAnchor.constraint(equalTo: view.leadingAnchor),
                web.trailingAnchor.constraint(equalTo: view.trailingAnchor)
            ])
        }
        webView = web
    }

    private func setUpLoadingView() {
        loadingView.frame = view.bounds
        loadingView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        loadingView.backgroundColor = Config.backgroundColor
        loadingView.isUserInteractionEnabled = false // asla dokunmaları engellemez
        spinner.color = .white
        spinner.translatesAutoresizingMaskIntoConstraints = false
        let label = UILabel()
        label.text = "Yükleniyor…"
        label.textColor = UIColor(white: 1, alpha: 0.7)
        label.font = .systemFont(ofSize: 15, weight: .medium)
        label.translatesAutoresizingMaskIntoConstraints = false
        loadingView.addSubview(spinner)
        loadingView.addSubview(label)
        NSLayoutConstraint.activate([
            spinner.centerXAnchor.constraint(equalTo: loadingView.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: loadingView.centerYAnchor, constant: -10),
            label.centerXAnchor.constraint(equalTo: loadingView.centerXAnchor),
            label.topAnchor.constraint(equalTo: spinner.bottomAnchor, constant: 12)
        ])
        view.addSubview(loadingView)
        showLoading()
    }

    private func showLoading() {
        loadingHidden = false
        loadingView.alpha = 1
        spinner.startAnimating()
        DispatchQueue.main.asyncAfter(deadline: .now() + Config.loadingTimeout) { [weak self] in self?.hideLoading() }
    }

    private func hideLoading() {
        guard !loadingHidden else { return }
        loadingHidden = true
        UIView.animate(withDuration: 0.25, animations: { self.loadingView.alpha = 0 }, completion: { _ in
            self.spinner.stopAnimating()
        })
    }

    private func loadGame() {
        guard webView != nil else { return }
        webView.load(URLRequest(url: Config.startURL))
    }

    private func showFatal(_ message: String) {
        let label = UILabel()
        label.text = message
        label.textColor = .white
        label.numberOfLines = 0
        label.textAlignment = .center
        label.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(label)
        NSLayoutConstraint.activate([
            label.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            label.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            label.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24)
        ])
    }

    // MARK: Sayfaya eklenen betik (oyun dosyalarına dokunmaz)

    private static func injectedScript(maxPixelRatio: CGFloat) -> String {
        """
        (function () {
          var post = function (m) { try { window.webkit.messageHandlers.shell.postMessage(m); } catch (e) {} };

          // 1) Performans: render çözünürlüğüne üst sınır (Unity canvas boyutunu devicePixelRatio ile hesaplar).
          try {
            var native = window.devicePixelRatio || 1;
            var ratio = Math.min(native, \(maxPixelRatio));
            Object.defineProperty(window, 'devicePixelRatio', { configurable: true, get: function () { return ratio; } });
          } catch (e) {}

          // 2) Dokunma deneyimi: seçim, büyüteç, uzun basma menüsü, çift dokunma yakınlaştırma kapalı.
          var css = 'html,body{-webkit-touch-callout:none;-webkit-user-select:none;user-select:none;' +
                    '-webkit-tap-highlight-color:transparent;touch-action:none;overscroll-behavior:none;}' +
                    'canvas{touch-action:none;outline:none;}';
          var st = document.createElement('style'); st.textContent = css;
          (document.head || document.documentElement).appendChild(st);
          document.addEventListener('contextmenu', function (e) { e.preventDefault(); });
          ['gesturestart', 'gesturechange', 'gestureend'].forEach(function (t) {
            document.addEventListener(t, function (e) { e.preventDefault(); });
          });

          // 3) Hata günlüğü (Xcode konsoluna).
          window.addEventListener('error', function (e) {
            post({ type: 'error', message: String(e.message), src: String(e.filename || ''), line: e.lineno || 0 });
          });
          window.addEventListener('unhandledrejection', function (e) {
            post({ type: 'error', message: 'unhandledrejection: ' + String(e.reason) });
          });

          // 4) İlk WebGL çizimi görülünce native "Yükleniyor" göstergesini kapat. Yama ilk çizimde kendini geri alır.
          var done = false, saved = [];
          var restore = function () { saved.forEach(function (s) { s.proto[s.name] = s.orig; }); saved = []; };
          [window.WebGLRenderingContext, window.WebGL2RenderingContext].forEach(function (C) {
            if (!C) return;
            ['drawArrays', 'drawElements', 'drawArraysInstanced', 'drawElementsInstanced'].forEach(function (name) {
              var orig = C.prototype[name];
              if (!orig) return;
              saved.push({ proto: C.prototype, name: name, orig: orig });
              C.prototype[name] = function () {
                if (!done) { done = true; restore(); post({ type: 'ready' }); }
                return orig.apply(this, arguments);
              };
            });
          });
        })();
        """
    }
}

// MARK: - WKNavigationDelegate

extension GameViewController: WKNavigationDelegate {
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        let url = navigationAction.request.url
        // Yalnızca paket içindeki oyun adresine izin ver; dış bağlantılar engellenir (çevrimdışı uygulama).
        if url?.scheme == Config.scheme || url?.absoluteString == "about:blank" {
            decisionHandler(.allow)
        } else {
            decisionHandler(.cancel)
        }
    }

    /// Bellek baskısıyla web içeriği süreci öldürülürse (büyük Unity yapılarında olabilir) oyunu yeniden başlat.
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        NSLog("[BursaRay] Web içeriği süreci sonlandı; yeniden yükleniyor.")
        showLoading()
        loadGame()
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        NSLog("[BursaRay] Gezinme hatası: \(error.localizedDescription)")
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        NSLog("[BursaRay] Yükleme hatası: \(error.localizedDescription)")
    }
}

// MARK: - WKUIDelegate (Unity hata durumunda alert() kullanır)

extension GameViewController: WKUIDelegate {
    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Tamam", style: .default) { _ in completionHandler() })
        if presentedViewController == nil { present(alert, animated: true) } else { completionHandler() }
    }
}

// MARK: - Zoom kapalı

extension GameViewController: UIScrollViewDelegate {
    func viewForZooming(in scrollView: UIScrollView) -> UIView? { nil }
}

// MARK: - Sayfadan gelen iletiler

extension GameViewController: WKScriptMessageHandler {
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let body = message.body as? [String: Any], let type = body["type"] as? String else { return }
        switch type {
        case "ready":
            hideLoading()
        case "error":
            NSLog("[BursaRay][JS] \(body["message"] ?? "") \(body["src"] ?? ""):\(body["line"] ?? "")")
        default:
            break
        }
    }
}

/// WKUserContentController iletici nesneyi güçlü tutar; döngüyü kırmak için zayıf sarmalayıcı.
private final class WeakScriptHandler: NSObject, WKScriptMessageHandler {
    private weak var target: WKScriptMessageHandler?
    init(_ target: WKScriptMessageHandler) { self.target = target }
    func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) {
        target?.userContentController(c, didReceive: m)
    }
}
