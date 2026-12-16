//
// Copyright © 2026 Stream.io Inc. All rights reserved.
//

@testable import StreamCore
import XCTest

final class WebSocketClient_Tests: XCTestCase, @unchecked Sendable {
    // The longest time WebSocket waits to reconnect.
    let maxReconnectTimeout: VirtualTime.Seconds = 25

    var webSocketClient: WebSocketClient!

    var time: VirtualTime!
    private var decoder: EventDecoder_Mock!
    var engine: WebSocketEngine_Mock? { webSocketClient.engine as? WebSocketEngine_Mock }
    var connectionId: String!
    var user: User!
    var pingController: WebSocketPingController_Mock { webSocketClient.pingController as! WebSocketPingController_Mock }
    var eventsBatcher: EventBatcher_Mock { webSocketClient.eventsBatcher as! EventBatcher_Mock }

    var eventNotificationCenter: EventNotificationCenter_Mock!
    private var eventNotificationCenterMiddleware: EventMiddleware_Mock!
    
    private let connectURL = URL(string: "http://example.com/ws")!
    private let pingInterval: TimeInterval = 5
    
    private let createdAt = Date()
    private lazy var healthCheckInfo = HealthCheckInfo(
        connectionId: connectionId
    )
    
    override func setUp() {
        super.setUp()

        time = VirtualTime()
        VirtualTimeTimer.time = time

        decoder = EventDecoder_Mock()

        eventNotificationCenter = EventNotificationCenter_Mock()
        eventNotificationCenterMiddleware = EventMiddleware_Mock()
        eventNotificationCenter.add(middleware: eventNotificationCenterMiddleware)

        var environment = WebSocketClient.Environment.mock
        environment.timerType = VirtualTimeTimer.self

        webSocketClient = WebSocketClient(
            sessionConfiguration: .ephemeral,
            eventDecoder: decoder,
            eventNotificationCenter: eventNotificationCenter,
            webSocketClientType: .coordinator,
            environment: environment,
            connectRequest: URLRequest(url: connectURL),
            pingInterval: pingInterval
        )

        connectionId = UUID().uuidString
        user = User(id: "test_user_\(UUID().uuidString)")
    }

    override func tearDown() {
        AssertAsync.canBeReleased(&webSocketClient)
        AssertAsync.canBeReleased(&eventNotificationCenter)
        AssertAsync.canBeReleased(&eventNotificationCenterMiddleware)

        webSocketClient = nil
        eventNotificationCenter = nil
        eventNotificationCenterMiddleware = nil
        VirtualTimeTimer.invalidate()
        time = nil
        decoder = nil
        connectionId = nil
        user = nil

        super.tearDown()
    }

    // MARK: - Setup

    func test_webSocketClient_isInstantiatedInCorrectState() {
        XCTAssertNil(webSocketClient.engine)
    }

    func test_engine_isReused_ifRequestIsNotChanged() {
        // Simulate connect to trigger engine creation or reuse.
        webSocketClient.connect()
        // Save currently existed engine.
        let oldEngine = webSocketClient.engine
        // Disconnect the client.
        webSocketClient.disconnect {}

        // Simulate connect to trigger engine creation or reuse.
        webSocketClient.connect()

        // Assert engine is reused since the connect request is not changed.
        XCTAssertTrue(oldEngine === webSocketClient.engine)
    }

    // MARK: - Connection tests

    func test_connectionFlow() {
        assert(webSocketClient.connectionState == .initialized)

        webSocketClient.connect()
        XCTAssertEqual(webSocketClient.connectionState, .connecting)

        AssertAsync {
            Assert.willBeEqual(self.engine!.connect_calledCount, 1)
        }

        // Simulate the engine is connected and check the connection state is updated
        engine!.simulateConnectionSuccess()
        AssertAsync.willBeEqual(webSocketClient.connectionState, .authenticating)

        // Simulate a health check event is received and the connection state is updated
        decoder
            .decodedEvent =
            .success(HealthCheckEvent(connectionId: connectionId, createdAt: createdAt))
        engine!.simulateMessageReceived()

        AssertAsync.willBeEqual(webSocketClient.connectionState, .connected(healthCheckInfo: healthCheckInfo))
    }

    func test_callingConnect_whenAlreadyConnected_hasNoEffect() {
        // Simulate connection
        test_connectionFlow()

        assert(webSocketClient.connectionState == .connected(healthCheckInfo: healthCheckInfo))
        assert(engine!.connect_calledCount == 1)

        // Call connect and assert it has no effect
        webSocketClient.connect()
        AssertAsync {
            Assert.staysTrue(self.engine!.connect_calledCount == 1)
            Assert.staysTrue(self.webSocketClient.connectionState == .connected(healthCheckInfo: self.healthCheckInfo))
        }
    }

    func test_disconnect_callsEngine() {
        // Simulate connection
        test_connectionFlow()

        assert(webSocketClient.connectionState == .connected(healthCheckInfo: healthCheckInfo))
        assert(engine!.disconnect_calledCount == 0)

        // Call `disconnect`, it should change connection state and call `disconnect` on the engine
        let source: WebSocketConnectionState.DisconnectionSource = .userInitiated
        webSocketClient.disconnect(source: source) {}

        // Assert disconnect is called
        AssertAsync.willBeEqual(engine!.disconnect_calledCount, 1)
        XCTAssertEqual(engine!.disconnect_closeCode, .normalClosure)
    }

    func test_disconnect_withExplicitCode_usesCloseCodeProviderDecision() {
        let providerCloseCode = URLSessionWebSocketTask.CloseCode(rawValue: 4001)!
        let requestedCloseCode = URLSessionWebSocketTask.CloseCode(rawValue: 4002)!
        let closeCodeProvider = setUpWebSocketClient(closeCode: providerCloseCode)

        webSocketClient.disconnect(
            code: requestedCloseCode,
            source: .userInitiated
        ) {}

        AssertAsync.willBeEqual(engine!.disconnect_calledCount, 1)
        XCTAssertEqual(engine!.disconnect_closeCode, providerCloseCode)
        XCTAssertEqual(
            closeCodeProvider.receivedContext,
            .explicit(code: requestedCloseCode, source: .userInitiated)
        )
    }

    func test_disconnect_withExplicitCode_defaultProviderUsesRequestedCode() {
        let requestedCloseCode = URLSessionWebSocketTask.CloseCode(rawValue: 4002)!
        webSocketClient.connect()
        AssertAsync.willBeEqual(engine!.connect_calledCount, 1)

        webSocketClient.disconnect(
            code: requestedCloseCode,
            source: .userInitiated
        ) {}

        AssertAsync.willBeEqual(engine!.disconnect_calledCount, 1)
        XCTAssertEqual(engine!.disconnect_closeCode, requestedCloseCode)
    }

    func test_disconnect_withReconfigurationContext_usesCloseCodeProviderDecision() {
        let providerCloseCode = URLSessionWebSocketTask.CloseCode(rawValue: 4002)!
        let closeCodeProvider = setUpWebSocketClient(closeCode: providerCloseCode)

        webSocketClient.disconnect(context: .reconfiguration) {}

        AssertAsync.willBeEqual(engine!.disconnect_calledCount, 1)
        XCTAssertEqual(
            webSocketClient.connectionState,
            .disconnecting(source: .userInitiated)
        )
        XCTAssertEqual(engine!.disconnect_closeCode, providerCloseCode)
        XCTAssertEqual(closeCodeProvider.receivedContext, .reconfiguration)
    }

    func test_whenConnectedAndEngineDisconnectsWithServerError_itIsTreatedAsServerInitiatedDisconnect() {
        // Simulate connection
        test_connectionFlow()

        // Simulate the engine disconnecting with server error
        let errorPayload = APIError(
            code: .unique,
            message: .unique,
            statusCode: .unique
        )
        let engineError = WebSocketEngineError(
            reason: UUID().uuidString,
            code: 0,
            engineError: errorPayload
        )
        engine!.simulateDisconnect(engineError)

        // Assert state is disconnected with `systemInitiated` source
        XCTAssertEqual(
            webSocketClient.connectionState,
            .disconnected(source: .serverInitiated(error: ClientError.WebSocket(with: engineError)))
        )
    }

    func test_disconnect_propagatesDisconnectionSource() {
        // Simulate connection
        test_connectionFlow()

        let testCases: [WebSocketConnectionState.DisconnectionSource] = [
            .userInitiated,
            .systemInitiated,
            .serverInitiated(error: nil),
            .serverInitiated(error: .init(.unique))
        ]

        for source in testCases {
            engine?.disconnect_calledCount = 0

            // Call `disconnect` with the given source
            webSocketClient.disconnect(source: source) {}

            // Assert connection state is changed to disconnecting respecting the source
            XCTAssertEqual(webSocketClient.connectionState, .disconnecting(source: source))

            // Assert disconnect is called
            AssertAsync.willBeEqual(engine!.disconnect_calledCount, 1)

            // Simulate engine disconnection
            engine!.simulateDisconnect()

            // Assert state is `disconnected` with the correct source
            AssertAsync.willBeEqual(webSocketClient.connectionState, .disconnected(source: source))
        }
    }

    func test_disconnect_whenThereIsNoEngine_reachesDisconnected() {
        let completion = expectation(description: "disconnect completion")
        webSocketClient.disconnect(source: .userInitiated) {
            completion.fulfill()
        }
        drainEngineQueue()

        XCTAssertNil(webSocketClient.engine)
        XCTAssertEqual(webSocketClient.connectionState, .disconnected(source: .userInitiated))
        eventsBatcher.mock_processImmediately.calls.last?()
        wait(for: [completion], timeout: defaultTimeout)
    }

    func test_connectionState_afterDecodingError() {
        // Simulate connection
        test_connectionFlow()

        decoder.decodedEvent = .failure(
            ClientError.UnsupportedEventType()
        )
        engine!.simulateMessageReceived()

        AssertAsync.staysEqual(webSocketClient.connectionState, .connected(healthCheckInfo: healthCheckInfo))
    }

    // MARK: - Ping Controller

    func test_webSocketPingController_connectionStateDidChange_calledWhenConnectionChanges() {
        test_connectionFlow()
        AssertAsync.willBeEqual(
            pingController.connectionStateDidChange_connectionStates,
            [
                .connecting,
                .authenticating,
                .connected(healthCheckInfo: healthCheckInfo),
                .connected(healthCheckInfo: healthCheckInfo)
            ]
        )
    }

    func test_webSocketPingController_ping_callsEngineWithPing() {
        // Simulate connection to make sure web socket engine exists
        test_connectionFlow()
        // Reset the counter
        engine!.sendPing_calledCount = 0

        pingController.delegate?.sendPing()
        AssertAsync.willBeEqual(engine!.sendPing_calledCount, 1)
    }

    func test_webSocketPingController_usesConfiguredPingInterval() {
        test_connectionFlow()
        engine!.sendPing_calledCount = 0

        time.run(numberOfSeconds: pingInterval + 1)

        XCTAssertEqual(engine!.sendPing_calledCount, 1)
    }

    func test_pongReceived_callsPingController_pongReceived() {
        // Simulate connection to make sure web socket engine exists
        test_connectionFlow()
        assert(pingController.pongReceivedCount == 1)

        // Simulate a health check (pong) event is received
        decoder.decodedEvent = .success(HealthCheckEvent(connectionId: connectionId, createdAt: createdAt))
        engine!.simulateMessageReceived()

        AssertAsync.willBeEqual(pingController.pongReceivedCount, 2)
    }

    func test_webSocketPingController_disconnectOnNoPongReceived_disconnectsEngine() {
        // Simulate connection to make sure web socket engine exists
        test_connectionFlow()

        assert(engine!.disconnect_calledCount == 0)

        pingController.delegate?.disconnectOnNoPongReceived()

        AssertAsync {
            Assert.willBeEqual(self.webSocketClient.connectionState, .disconnecting(source: .noPongReceived))
            Assert.willBeEqual(self.engine!.disconnect_calledCount, 1)
        }
        XCTAssertEqual(engine!.disconnect_closeCode, .normalClosure)
    }

    func test_webSocketPingController_disconnectOnNoPongReceived_usesCloseCodeProvider() {
        let providerCloseCode = URLSessionWebSocketTask.CloseCode(rawValue: 4001)!
        let closeCodeProvider = setUpWebSocketClient(closeCode: providerCloseCode)

        pingController.delegate?.disconnectOnNoPongReceived()

        AssertAsync {
            Assert.willBeEqual(self.webSocketClient.connectionState, .disconnecting(source: .noPongReceived))
            Assert.willBeEqual(self.engine!.disconnect_calledCount, 1)
        }
        XCTAssertEqual(engine!.disconnect_closeCode, providerCloseCode)
        XCTAssertEqual(
            closeCodeProvider.receivedContext,
            .disconnection(source: .noPongReceived)
        )
    }

    // MARK: - Event handling tests

    func test_whenCoordinatorHealthCheckEventComes_itGetProcessedSilentlyWithoutBatching() throws {
        // Connect the web-socket client
        webSocketClient.connect()

        // Wait for engine to be called
        AssertAsync.willBeEqual(engine!.connect_calledCount, 1)

        // Simulate engine established connection
        engine!.simulateConnectionSuccess()

        // Wait for the connection state to be propagated to web-socket client
        AssertAsync.willBeEqual(webSocketClient.connectionState, .authenticating)

        // Simulate received health check event
        let healthCheckEvent = HealthCheckEvent(connectionId: .unique, createdAt: createdAt)
        decoder.decodedEvent = .success(healthCheckEvent)
        engine!.simulateMessageReceived()

        // Assert healtch check event does not get batched
        let batchedEvents = eventsBatcher.mock_append.calls.map(\.asEquatable)
        XCTAssertFalse(batchedEvents.contains(healthCheckEvent.asEquatable))

        // Assert health check event was processed
        let (_, postNotification, _) = try XCTUnwrap(
            eventNotificationCenter.mock_process.calls.first(where: { events, _, _ in
                events.first?.healthcheck() != nil
            })
        )

        // Assert health check events was not posted
        XCTAssertFalse(postNotification)
    }

    func test_whenNonHealthCheckEventComes_getsBatchedAndPostedAfterProcessing() throws {
        // Simulate connection
        test_connectionFlow()

        // Clear state
        eventsBatcher.mock_append.calls.removeAll()
        eventNotificationCenter.mock_process.calls.removeAll()

        // Simulate incoming event
        let incomingEvent = TestEvent()
        decoder.decodedEvent = .success(incomingEvent)
        engine!.simulateMessageReceived()

        // Assert event gets batched
        XCTAssertEqual(
            eventsBatcher.mock_append.calls.map(\.asEquatable),
            [incomingEvent.asEquatable]
        )

        // Assert incoming event get processed and posted
        let (events, postNotifications, completion) = try XCTUnwrap(eventNotificationCenter.mock_process.calls.first)
        XCTAssertEqual(events.map(\.asEquatable), [incomingEvent.asEquatable])
        XCTAssertTrue(postNotifications)
        XCTAssertNotNil(completion)
    }

    func test_whenDisconnectHappens_immidiateBatchedEventsProcessingIsTriggered() {
        // Simulate connection
        test_connectionFlow()

        // Assert `processImmediately` was not triggered
        XCTAssertFalse(eventsBatcher.mock_processImmediately.called)

        // Simulate disconnection
        let expectation = expectation(description: "disconnect completion")
        webSocketClient.disconnect {
            expectation.fulfill()
        }

        // Assert `processImmediately` is triggered
        AssertAsync.willBeTrue(eventsBatcher.mock_processImmediately.called)

        // Simulate batch processing completion
        eventsBatcher.mock_processImmediately.calls.last?()

        // Assert completion called
        wait(for: [expectation], timeout: defaultTimeout)
    }
    
    func test_recreatingEngineConcurrently() {
        DispatchQueue.concurrentPerform(iterations: 10000, execute: { _ in
            guard let url = URL(string: "ws:///\(String.unique)") else { return }
            self.webSocketClient.connectRequest = URLRequest(url: url)
            self.webSocketClient.initialize()
            self.webSocketClient.connect()
        })
    }

    // MARK: - Health check processed after a disconnect

    func test_healthCheckProcessedAfterDisconnected_doesNotChangeState() throws {
        test_connectionFlow()
        drainEngineQueue()
        eventNotificationCenter.process_callsCompletion = false

        // A health check arrives, but its processing is slow.
        decoder.decodedEvent = .success(HealthCheckEvent(connectionId: connectionId, createdAt: createdAt))
        engine!.simulateMessageReceived()

        // The pong timeout fires. The engine's task is still alive, so closing it calls back.
        pingController.delegate?.disconnectOnNoPongReceived()
        drainEngineQueue()
        engine!.simulateDisconnect()
        XCTAssertEqual(webSocketClient.connectionState, .disconnected(source: .noPongReceived))

        // The health check processing completes.
        try completeHealthCheckProcessing()

        XCTAssertEqual(webSocketClient.connectionState, .disconnected(source: .noPongReceived))
    }

    func test_healthCheckProcessedWhileDisconnecting_doesNotChangeState() throws {
        test_connectionFlow()
        drainEngineQueue()
        eventNotificationCenter.process_callsCompletion = false

        // A health check arrives, but its processing is slow.
        decoder.decodedEvent = .success(HealthCheckEvent(connectionId: connectionId, createdAt: createdAt))
        engine!.simulateMessageReceived()

        // The pong timeout fires. The engine has not called back yet.
        pingController.delegate?.disconnectOnNoPongReceived()
        drainEngineQueue()

        // The health check processing completes.
        try completeHealthCheckProcessing()

        XCTAssertEqual(webSocketClient.connectionState, .disconnecting(source: .noPongReceived))
    }

    func test_noPongReceived_afterHealthCheckProcessedAfterDisconnected_reachesDisconnected() throws {
        test_connectionFlow()
        drainEngineQueue()
        eventNotificationCenter.process_callsCompletion = false

        // 1. A health check arrives, but its processing is slow.
        decoder.decodedEvent = .success(HealthCheckEvent(connectionId: connectionId, createdAt: createdAt))
        engine!.simulateMessageReceived()

        // 2. The pong timeout fires. The engine's task is still alive, so closing it calls back.
        pingController.delegate?.disconnectOnNoPongReceived()
        drainEngineQueue()
        engine!.simulateDisconnect()
        XCTAssertEqual(webSocketClient.connectionState, .disconnected(source: .noPongReceived))

        // 3. The health check processing completes.
        try completeHealthCheckProcessing()

        // 4. The next pong timeout. The engine has no task left, so it never calls back again.
        time.run(numberOfSeconds: pingInterval + WebSocketPingController.pongTimeoutTimeInterval)
        drainEngineQueue()

        XCTAssertEqual(webSocketClient.connectionState, .disconnected(source: .noPongReceived))
    }

    func test_healthCheckReceivedBeforePongTimeout_processedAfterIt_doesNotDisconnect() {
        test_connectionFlow()
        drainEngineQueue()
        eventNotificationCenter.process_callsCompletion = false

        // The ping is sent, and a health check arrives right away, but its processing outlasts the pong timeout.
        time.run(numberOfSeconds: pingInterval)
        decoder.decodedEvent = .success(HealthCheckEvent(connectionId: connectionId, createdAt: createdAt))
        engine!.simulateMessageReceived()
        time.run(numberOfSeconds: WebSocketPingController.pongTimeoutTimeInterval)
        drainEngineQueue()

        XCTAssertEqual(webSocketClient.connectionState, .connected(healthCheckInfo: healthCheckInfo))
        XCTAssertEqual(engine!.disconnect_calledCount, 0)
    }

    private func drainEngineQueue() {
        let drained = expectation(description: "engineQueue drained")
        webSocketClient.engineQueue.async { drained.fulfill() }
        wait(for: [drained], timeout: defaultTimeout)
    }

    private func completeHealthCheckProcessing() throws {
        let call = try XCTUnwrap(
            eventNotificationCenter.mock_process.calls.last { events, _, _ in
                events.first?.healthcheck() != nil
            }
        )
        let completion = try XCTUnwrap(call.2)
        completion()
        drainEngineQueue()
    }

    private func setUpWebSocketClient(
        closeCode: URLSessionWebSocketTask.CloseCode
    ) -> WebSocketCloseCodeProvider_Mock {
        let closeCodeProvider = WebSocketCloseCodeProvider_Mock(closeCode: closeCode)
        var environment = WebSocketClient.Environment.mock
        environment.timerType = VirtualTimeTimer.self
        webSocketClient = WebSocketClient(
            sessionConfiguration: .ephemeral,
            eventDecoder: decoder,
            eventNotificationCenter: eventNotificationCenter,
            webSocketClientType: .coordinator,
            environment: environment,
            connectRequest: URLRequest(url: connectURL),
            pingInterval: pingInterval,
            closeCodeProvider: closeCodeProvider
        )
        webSocketClient.connect()
        AssertAsync.willBeEqual(engine!.connect_calledCount, 1)
        return closeCodeProvider
    }
}

private final class WebSocketCloseCodeProvider_Mock: WebSocketCloseCodeProviding, @unchecked Sendable {
    private let closeCode: URLSessionWebSocketTask.CloseCode
    private(set) var receivedContext: WebSocketCloseContext?

    init(closeCode: URLSessionWebSocketTask.CloseCode) {
        self.closeCode = closeCode
    }

    func closeCode(for context: WebSocketCloseContext) -> URLSessionWebSocketTask.CloseCode {
        receivedContext = context
        return closeCode
    }
}

private final class HealthCheckEvent: @unchecked Sendable, Event, Codable, Hashable {
    public var cid: String?
    public var connectionId: String
    public var createdAt: Date
    public var receivedAt: Date?
    public var type: String = "health.check"

    public init(cid: String? = nil, connectionId: String, createdAt: Date, receivedAt: Date? = nil) {
        self.cid = cid
        self.connectionId = connectionId
        self.createdAt = createdAt
        self.receivedAt = receivedAt
    }
    
    public enum CodingKeys: String, CodingKey, CaseIterable {
        case cid
        case connectionId = "connection_id"
        case createdAt = "created_at"
        case receivedAt = "received_at"
        case type
    }
    
    public static func == (lhs: HealthCheckEvent, rhs: HealthCheckEvent) -> Bool {
        lhs.cid == rhs.cid &&
            lhs.connectionId == rhs.connectionId &&
            lhs.createdAt == rhs.createdAt &&
            lhs.receivedAt == rhs.receivedAt &&
            lhs.type == rhs.type
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(cid)
        hasher.combine(connectionId)
        hasher.combine(createdAt)
        hasher.combine(receivedAt)
        hasher.combine(type)
    }
    
    func healthcheck() -> HealthCheckInfo? {
        HealthCheckInfo(connectionId: connectionId)
    }
}
