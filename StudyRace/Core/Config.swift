import Foundation

enum Config {
    // MARK: - Supabase
    /// Project URL (Project Settings > API > Project URL).
    static let supabaseURL = "https://hesrfdvnmpczmtapypeg.supabase.co"

    /// Client-safe publishable key (Project Settings > API keys > Publishable key).
    /// This key is designed to ship in apps; Row Level Security protects the data.
    static let supabaseAnonKey = "sb_publishable_UgjkEmFvpTrDGWPM-sKhNQ_S9YApviz"

    static var isConfigured: Bool {
        guard !supabaseURL.contains("YOUR_PROJECT"),
              !supabaseAnonKey.contains("YOUR_ANON_KEY"),
              !supabaseURL.isEmpty,
              !supabaseAnonKey.isEmpty,
              let url = URL(string: supabaseURL),
              url.scheme == "https" else {
            return false
        }
        return true
    }

    // MARK: - App
    static let appName = "StudyRace"
    static var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.0"
    }
    static var appBuild: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
    }

    /// Deep link used by Supabase email flows (password recovery, email confirmation).
    /// Add this exact URL to Supabase → Authentication → URL Configuration → Redirect URLs.
    static let authRedirectURL = URL(string: "studyrace://auth-callback")!

    // MARK: - Rules
    static let minimumSessionSeconds: Int = 60
    static let maximumSessionSeconds: Int = 12 * 60 * 60
    static let streakMinimumSeconds: Int = 15 * 60
    static let maxMessageLength: Int = 500
    static let messageRateLimitSeconds: TimeInterval = 1.0

    // MARK: - Background refresh
    static let backgroundRefreshID = "com.nexora.studyrace.refresh"
}
