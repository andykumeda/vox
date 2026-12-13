import Foundation
import XCTest
@testable import VoxCore

final class SharedURLCacheTests: XCTestCase {
    func testDisablingDeletesSavedTrafficAndSavesNothingNew() throws {
        let original = URLCache.shared
        defer { URLCache.shared = original }
        let earlier = URLCache(memoryCapacity: 1_000_000, diskCapacity: 0)
        URLCache.shared = earlier
        let request = URLRequest(url: URL(string: "https://provider.example/v1/chat/completions")!)
        let reply = CachedURLResponse(
            response: try XCTUnwrap(HTTPURLResponse(
                url: request.url!, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: nil
            )),
            data: Data("A private reply.".utf8)
        )
        earlier.storeCachedResponse(reply, for: request)
        XCTAssertNotNil(earlier.cachedResponse(for: request))

        URLCache.disableShared()

        XCTAssertNil(earlier.cachedResponse(for: request))
        URLCache.shared.storeCachedResponse(reply, for: request)
        XCTAssertNil(URLCache.shared.cachedResponse(for: request))
        XCTAssertEqual(URLSessionConfiguration.default.urlCache?.diskCapacity, 0)
    }
}
