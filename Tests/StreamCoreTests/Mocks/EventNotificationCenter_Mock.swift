//
// Copyright © 2026 Stream.io Inc. All rights reserved.
//

import Foundation
@testable import StreamCore

/// Mock implementation of `EventNotificationCenter`
final class EventNotificationCenter_Mock: DefaultEventNotificationCenter, @unchecked Sendable {
    lazy var mock_process = MockFunc<([Event], Bool, (@Sendable () -> Void)?), Void>.mock(for: process)

    // When `false`, `process` does not call `completion`, so a test can call it later from `mock_process.calls`,
    // as if processing were slow (in Chat, a database write).
    var process_callsCompletion = true

    override func process(
        _ events: [Event],
        postNotifications: Bool = true,
        completion: (@Sendable () -> Void)? = nil
    ) {
        super.process(
            events,
            postNotifications: postNotifications,
            completion: process_callsCompletion ? completion : nil
        )

        mock_process.call(with: (events, postNotifications, completion))
    }
}
