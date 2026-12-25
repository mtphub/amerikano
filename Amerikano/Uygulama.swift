import UIKit
import WebKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let sahne = scene as? UIWindowScene else { return }
        let pencere = UIWindow(windowScene: sahne)
        pencere.rootViewController = OyunEkrani()
        pencere.makeKeyAndVisible()
        window = pencere
    }
}

/// Oyunlar uygulamanın kendi klasöründe tek bir dosyada durur. Bu klasör cihazın iCloud yedeğine girer.
/// Dosya bozulursa silinmez: kenara alınır ve bir önceki açılıştaki kopyadan devam edilir.
final class Kayit {
    private(set) var veri: [String: String]
    private let dosya: URL
    private let yaziyor: Bool

    init() {
        let fm = FileManager.default
        let klasor = URL.applicationSupportDirectory
        try? fm.createDirectory(at: klasor, withIntermediateDirectories: true)
        let ana = klasor.appendingPathComponent("kayit.json")
        let onceki = klasor.appendingPathComponent("kayit-onceki.json")
        dosya = ana

        #if DEBUG
        if let ornek = Ornek.veri {
            veri = ornek
            yaziyor = false
            return
        }
        #endif
        yaziyor = true

        if let okunan = Kayit.oku(ana) {
            veri = okunan
            if let kopya = try? JSONEncoder().encode(okunan) {
                try? kopya.write(to: onceki, options: .atomic)
            }
        } else {
            if fm.fileExists(atPath: ana.path) {
                let damga = Int(Date().timeIntervalSince1970)
                try? fm.moveItem(at: ana, to: klasor.appendingPathComponent("kayit-bozuk-\(damga).json"))
            }
            veri = Kayit.oku(onceki) ?? [:]
        }
    }

    private static func oku(_ url: URL) -> [String: String]? {
        guard let d = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode([String: String].self, from: d)
    }

    func yaz(_ anahtar: String, _ deger: String) throws {
        veri[anahtar] = deger
        guard yaziyor else { return }
        try JSONEncoder().encode(veri).write(to: dosya, options: .atomic)
    }
}

final class OyunEkrani: UIViewController, WKNavigationDelegate, WKScriptMessageHandlerWithReply {
    private let kayit = Kayit()
    private var web: WKWebView!
    private var sonSira: [String: Int] = [:]

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground

        let ayar = WKWebViewConfiguration()
        ayar.userContentController.addScriptMessageHandler(self, contentWorld: .page, name: "kopru")
        web = WKWebView(frame: .zero, configuration: ayar)
        web.navigationDelegate = self
        web.isOpaque = false
        web.backgroundColor = .clear
        web.allowsLinkPreview = false
        web.scrollView.contentInsetAdjustmentBehavior = .never
        #if DEBUG
        web.isInspectable = true
        #endif

        // Klavye açılınca sayfa klavyenin üstüne kadar kısalır, "Kaydet" düğmesi altında kalmaz.
        view.keyboardLayoutGuide.usesBottomSafeArea = false
        web.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(web)
        NSLayoutConstraint.activate([
            web.topAnchor.constraint(equalTo: view.topAnchor),
            web.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            web.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            web.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor),
        ])
        ac()
    }

    /// Sayfayı güncel kayıtlarla açar.
    private func ac() {
        guard let sayfa = Bundle.main.url(forResource: "index", withExtension: "html", subdirectory: "www") else { return }
        var betik = "window.__kayit={};"
        if let d = try? JSONEncoder().encode(kayit.veri), let json = String(data: d, encoding: .utf8) {
            betik = "window.__kayit=\(json);"
        }
        #if DEBUG
        if let g = Ornek.gorunum { betik += "window.__gorunum='\(g)';" }
        #endif
        sonSira = [:]
        let icerik = web.configuration.userContentController
        icerik.removeAllUserScripts()
        icerik.addUserScript(WKUserScript(source: betik, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        web.loadFileURL(sayfa, allowingReadAccessTo: sayfa.deletingLastPathComponent())
    }

    // iOS bellek açmak için sayfayı kapatırsa oyun kaldığı yerden yeniden açılır.
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { ac() }

    // Uygulama yalnızca kendi sayfasını gösterir.
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
        navigationAction.request.url?.isFileURL == true ? .allow : .cancel
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) async -> (Any?, String?) {
        guard let m = message.body as? [String: Any], let tur = m["tur"] as? String else { return (nil, "bilinmeyen istek") }
        switch tur {
        case "yaz":
            guard let k = m["k"] as? String, let v = m["v"] as? String, let n = m["n"] as? Int else { return (nil, "eksik kayit") }
            // Geç gelen eski bir istek yenisini ezmesin.
            guard n > sonSira[k, default: 0] else { return (true, nil) }
            sonSira[k] = n
            do {
                try kayit.yaz(k, v)
                return (true, nil)
            } catch {
                return (nil, error.localizedDescription)
            }
        case "paylas":
            guard let metin = m["metin"] as? String else { return (nil, "eksik metin") }
            let sayi = { (a: String) -> Double in (m[a] as? NSNumber)?.doubleValue ?? 0 }
            let yer = CGRect(x: sayi("x"), y: sayi("y"), width: sayi("w"), height: sayi("h"))
            do {
                return (try await paylas(metin, yer), nil)
            } catch {
                return (nil, error.localizedDescription)
            }
        case "gorunum":
            let stil: UIUserInterfaceStyle
            switch m["v"] as? String {
            case "koyu": stil = .dark
            case "acik": stil = .light
            default: stil = .unspecified
            }
            overrideUserInterfaceStyle = stil
            setNeedsStatusBarAppearanceUpdate()
            return (true, nil)
        case "titre":
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            return (true, nil)
        default:
            return (nil, "bilinmeyen istek")
        }
    }

    /// Yedeği dosya olarak paylaşım menüsüne verir. Kullanıcı vazgeçerse false döner.
    private func paylas(_ metin: String, _ yer: CGRect) async throws -> Bool {
        let bicim = DateFormatter()
        bicim.locale = Locale(identifier: "en_US_POSIX")
        bicim.dateFormat = "yyyy-MM-dd"
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("Amerikano yedeği \(bicim.string(from: Date())).txt")
        try Data(metin.utf8).write(to: url, options: .atomic)

        let menu = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        // iPad'de menü düğmenin yanında açılır.
        menu.popoverPresentationController?.sourceView = web
        menu.popoverPresentationController?.sourceRect = yer
        return await withCheckedContinuation { devam in
            // iOS bunu birden çok kez çağırabilir, yanıt yalnızca bir kez verilir.
            var bekliyor = true
            menu.completionWithItemsHandler = { _, tamam, _, _ in
                guard bekliyor else { return }
                bekliyor = false
                devam.resume(returning: tamam)
            }
            present(menu, animated: true)
        }
    }
}
