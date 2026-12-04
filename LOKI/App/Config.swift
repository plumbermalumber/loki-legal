import Foundation

/// Connection details for LOKI's Supabase project.
///
/// Both values are designed to be public: they ship inside every copy of the app, and the
/// database's row-level security rules decide what anyone can read or write.
/// NEVER put the `service_role` or `secret` key here, or anywhere in this repository.
enum Config {
    static let supabaseURL = URL(string: "https://rcjcasnlvjqqecdkbdtg.supabase.co")!
    static let supabasePublishableKey = "sb_publishable_1Cb7PqzaBhxsBH5itrTEVw_5UJ_1On6"

    /// LOKI's full privacy policy, a public web page (source: site/privacy/index.html).
    static let privacyPolicyURL = URL(string: "https://plumbermalumber.github.io/loki-privacy/")!

    static var isConfigured: Bool {
        !supabaseURL.absoluteString.contains("YOUR-PROJECT-REF") && !supabasePublishableKey.hasPrefix("YOUR-")
    }
}
