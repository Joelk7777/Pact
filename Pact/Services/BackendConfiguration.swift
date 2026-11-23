import Foundation

struct BackendConfiguration {
    let url: URL
    let publishableKey: String

    init?(bundle: Bundle = .main) {
        guard let host = bundle.object(forInfoDictionaryKey: "SupabaseHost") as? String,
              host.contains("."), let url = URL(string: "https://" + host), url.host == host,
              let key = bundle.object(forInfoDictionaryKey: "SupabasePublishableKey") as? String,
              key.hasPrefix("sb_publishable_") else { return nil }
        self.url = url
        publishableKey = key
    }
}
