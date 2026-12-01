import SwiftUI
import WebKit

struct LoopiScreen: UIViewRepresentable {
    let owner: String
    let active: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let document: String = {
        func resource(_ name: String, _ extension: String) -> String? {
            guard let url = Bundle.main.url(forResource: name, withExtension: `extension`) else { return nil }
            return try? String(contentsOf: url, encoding: .utf8)
        }
        guard let html = resource("index", "html"),
              let css = resource("studio", "css"),
              let art = resource("loopi-art", "js"),
              let studio = resource("studio", "js") else {
            return "<p role='alert'>Loopi’s wardrobe couldn’t load.</p>"
        }
        return html
            .replacingOccurrences(of: "<link rel=\"stylesheet\" href=\"studio.css\">", with: """
                <style>\(css)
                :root {
                    --pact-background: #0a0a08;
                    --pact-text: #f8f4ed;
                    --pact-muted: #cbc1b1;
                    --pact-border: #433a2d;
                    --pact-accent: #e3bd86;
                }
                body, main { max-width: none; background: var(--pact-background); color: var(--pact-text); }
                main { height: 100dvh; min-height: 0; }
                header { grid-template-columns: 1fr auto; padding: 6px 24px; }
                header a { display: none; }
                h1 { font: 400 34px ui-serif, Georgia, serif; letter-spacing: -.025em; }
                header button { color: var(--pact-muted); }
                #stage { background: radial-gradient(ellipse at 50% 60%, #555554 0%, #30302f 46%, var(--pact-background) 76%); }
                #wardrobe { background: var(--pact-background); }
                #wardrobe { border: 0; border-radius: 0; padding-inline: 24px; }
                #handle:after { background: var(--pact-border); }
                nav button { color: var(--pact-muted); }
                nav button[aria-pressed=true] { color: var(--pact-accent); border-color: var(--pact-accent); }
                .tile { background: #171511; border-color: #332c22; border-radius: 13px; }
                .tile[aria-pressed=true] { background: #231d15; border-color: var(--pact-accent); }
                .tile[data-equipped=true]:after { color: var(--pact-accent); }
                footer { border-color: var(--pact-border); }
                footer span { color: var(--pact-muted); }
                footer button { background: #171511; border-color: var(--pact-border); }
                #equip { background: var(--pact-accent); color: var(--pact-background); }
                </style>
                """)
            .replacingOccurrences(of: "<script defer src=\"../loopi-art.js\"></script>", with: "")
            .replacingOccurrences(of: "<script defer src=\"studio.js\"></script>", with: "")
            .replacingOccurrences(of: "</body>", with: "<script>\(art)\n\(studio)</script></body>")
    }()

    final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        var screen: LoopiScreen
        var ready = false

        init(screen: LoopiScreen) { self.screen = screen }

        var storageKey: String { "Pact.Loopi.Studio." + screen.owner }

        func savedLook() -> [String: String] {
            if let saved = UserDefaults.standard.dictionary(forKey: storageKey) as? [String: String] {
                return saved
            }
            let key = "Pact.Loopi." + screen.owner
            guard let data = UserDefaults.standard.data(forKey: key),
                  let previous = try? JSONDecoder().decode(LoopiLook.self, from: data) else { return [:] }
            var choices = ["Colors": previous.color]
            switch previous.accessory {
            case "Beanie", "Baseball cap", "Athletic headband": choices["Headwear"] = previous.accessory
            case "Hoodie": choices["Clothing"] = previous.accessory
            case "Headphones": choices["Accessories"] = previous.accessory
            default: break
            }
            return choices
        }

        func configure(_ view: WKWebView, restore: Bool = false) {
            guard ready else { return }
            let choices: Any = restore ? savedLook() as Any : NSNull()
            let nickname = UserDefaults.standard.string(forKey: "Pact.Loopi.Name." + screen.owner) ?? "Loopi"
            view.callAsyncJavaScript("configurePact(choices, active); document.querySelector(\"h1\").textContent = nickname",
                arguments: ["choices": choices, "nickname": nickname, "active": screen.active && !screen.reduceMotion],
                in: nil, in: .page, completionHandler: nil)
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            ready = true
            configure(webView, restore: true)
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            ready = false
            webView.loadHTMLString(LoopiScreen.document, baseURL: nil)
        }

        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.frameInfo.isMainFrame else { return }
            if let choices = message.body as? [String: String] {
                UserDefaults.standard.set(choices, forKey: storageKey)
            }
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(screen: self) }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        configuration.userContentController.add(context.coordinator, name: "loopi")
        let view = WKWebView(frame: .zero, configuration: configuration)
        view.isOpaque = false
        view.backgroundColor = UIColor(PactPalette.background)
        view.scrollView.contentInsetAdjustmentBehavior = .never
        view.scrollView.bounces = false
        view.navigationDelegate = context.coordinator
        view.loadHTMLString(Self.document, baseURL: nil)
        return view
    }

    func updateUIView(_ view: WKWebView, context: Context) {
        context.coordinator.screen = self
        context.coordinator.configure(view)
    }

    static func dismantleUIView(_ view: WKWebView, coordinator: Coordinator) {
        view.configuration.userContentController.removeScriptMessageHandler(forName: "loopi")
    }
}
