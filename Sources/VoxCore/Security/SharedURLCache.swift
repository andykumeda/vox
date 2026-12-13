import Foundation

extension URLCache {
    /// Stops the app from saving its network traffic, and deletes what earlier
    /// versions saved. Provider requests contain API keys, dictated text and
    /// meeting audio, and the default cache stores them unencrypted.
    /// Call before the first request.
    public static func disableShared() {
        shared.removeAllCachedResponses()
        shared = URLCache(memoryCapacity: 0, diskCapacity: 0)
    }
}
