import Foundation

/// A single friendly error type used across the app.
enum AppError: LocalizedError, Equatable {
    case notConfigured
    case notSignedIn
    case offline
    case network
    case auth(String)
    case validation(String)
    case server(String)
    case unknown(String)

    var errorDescription: String? {
        switch self {
        case .notConfigured:
            return "StudyRace is not connected to Supabase yet."
        case .notSignedIn:
            return "Please log in to continue."
        case .offline:
            return "You appear to be offline. We'll try again when you're back."
        case .network:
            return "The network request failed. Please check your connection and try again."
        case .auth(let message), .validation(let message), .server(let message), .unknown(let message):
            return message
        }
    }

    var icon: String {
        switch self {
        case .offline, .network: return "wifi.slash"
        case .auth, .notSignedIn: return "person.crop.circle.badge.exclamationmark"
        case .validation: return "exclamationmark.bubble.fill"
        case .notConfigured: return "gearshape.fill"
        case .server, .unknown: return "exclamationmark.triangle.fill"
        }
    }

    static func from(_ error: Error) -> AppError {
        if let appError = error as? AppError { return appError }
        let message = error.localizedDescription
        let lower = message.lowercased()

        if lower.contains("rate limit") || lower.contains("too many requests") || lower.contains("over_email_send_rate_limit") {
            return .auth("Too many emails were sent. Please wait a few minutes and try again.")
        }
        if lower.contains("invalid login credentials") {
            return .auth("Email or password is incorrect.")
        }
        if lower.contains("email not confirmed") {
            return .auth("Please confirm your email first, then sign in.")
        }
        if lower.contains("user already registered") {
            return .auth("An account with this email already exists. Try signing in.")
        }
        if lower.contains("password should be at least") {
            return .validation("Password must be at least 6 characters.")
        }

        if message.isEmpty {
            return .unknown("Something went wrong. Please try again.")
        }
        return .unknown(message)
    }
}

/// A short-lived glass toast shown at the top of the app.
struct ToastMessage: Identifiable, Equatable {
    let id = UUID()
    let text: String
    let icon: String
    let isError: Bool

    static func success(_ text: String, icon: String = "checkmark.circle.fill") -> ToastMessage {
        ToastMessage(text: text, icon: icon, isError: false)
    }

    static func error(_ text: String, icon: String = "exclamationmark.triangle.fill") -> ToastMessage {
        ToastMessage(text: text, icon: icon, isError: true)
    }
}
