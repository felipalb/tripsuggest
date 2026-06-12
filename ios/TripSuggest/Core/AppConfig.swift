import Foundation

/// Build-time configuration read from Info.plist (values injected by
/// XcodeGen — see ios/project.yml).
enum AppConfig {
    static var apiBaseURL: URL {
        guard
            let raw = Bundle.main.object(forInfoDictionaryKey: "API_BASE_URL") as? String,
            let url = URL(string: raw)
        else {
            preconditionFailure("API_BASE_URL missing from Info.plist — check ios/project.yml")
        }
        return url
    }
}
