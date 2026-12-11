//
// Copyright © 2026 Stream.io Inc. All rights reserved.
//

@testable import StreamCore
import XCTest

final class URLSessionWebSocketEngine_Tests: XCTestCase, @unchecked Sendable {
    func test_disconnect_whenThereIsNoTask_callsDelegate() {
        let engine = URLSessionWebSocketEngine(
            request: URLRequest(url: URL(string: "wss://localhost")!),
            sessionConfiguration: .ephemeral,
            callbackQueue: DispatchQueue(label: "URLSessionWebSocketEngine_Tests")
        )
        let delegate = EngineDelegate()
        let didDisconnect = expectation(description: "webSocketDidDisconnect")
        delegate.didDisconnect = didDisconnect
        engine.delegate = delegate

        engine.disconnect(with: .normalClosure)

        wait(for: [didDisconnect], timeout: defaultTimeout)
    }
}

private final class EngineDelegate: WebSocketEngineDelegate, @unchecked Sendable {
    var didDisconnect: XCTestExpectation?

    func webSocketDidConnect() {}

    func webSocketDidDisconnect(error: WebSocketEngineError?) {
        didDisconnect?.fulfill()
    }

    func webSocketDidReceiveMessage(_ data: Data) {}
}
