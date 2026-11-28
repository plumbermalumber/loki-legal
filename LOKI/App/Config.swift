import Foundation

/// Connection details for LOKI's Supabase project.
///
/// Both values are designed to be public: they ship inside every copy of the app, and the
/// database's row-level security rules decide what anyone can read or write.
/// NEVER put the `service_role` or `secret` key here, or anywhere in this repository.
enum Config {
    static let supabaseURL = URL(string: "https://YOUR-PROJECT-REF.supabase.co")!
    static let supabasePublishableKey = "YOUR-PUBLISHABLE-OR-ANON-KEY"

    static var isConfigured: Bool {
        !supabaseURL.absoluteString.contains("YOUR-PROJECT-REF") && !supabasePublishableKey.hasPrefix("YOUR-")
    }
}
