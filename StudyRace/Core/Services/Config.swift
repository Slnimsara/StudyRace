import Foundation

enum Config {
    /// Paste your Supabase project URL here (Project Settings > API > Project URL).
    /// Example: "https://abcdefghijk.supabase.co"
    static let supabaseURL = "https://YOUR_PROJECT_ID.supabase.co"

    /// Paste your Supabase anon/public key here (Project Settings > API > anon public).
    static let supabaseAnonKey = "YOUR_SUPABASE_ANON_KEY"

    /// Demo Mode is ON by default until real Supabase keys are added.
    /// When both values above are replaced with your real keys, the app automatically
    /// switches to live Supabase mode. You can also force demo mode for testing.
    static var isDemoMode: Bool {
        let urlPlaceholder = supabaseURL.contains("YOUR_PROJECT_ID")
        let keyPlaceholder = supabaseAnonKey.contains("YOUR_SUPABASE_ANON_KEY")
        return urlPlaceholder || keyPlaceholder
    }

    static let appName = "StudyRace"
    static let appVersion = "1.0.0"
    static let minimumSessionSeconds: Int = 60
    static let maximumSessionSeconds: Int = 12 * 60 * 60
    static let streakMinimumSeconds: Int = 15 * 60
}
