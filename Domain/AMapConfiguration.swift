import Foundation

enum AMapConfiguration {
    static func supports(apiKey: String, registeredBundleID: String?, runningBundleID: String?) -> Bool {
        guard let registeredBundleID, !registeredBundleID.isEmpty else { return false }
        return !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            runningBundleID == registeredBundleID
    }
}
