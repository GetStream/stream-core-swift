//
// Copyright © 2026 Stream.io Inc. All rights reserved.
//

import Foundation
@testable import StreamCore

final class BackgroundTaskScheduler_Mock: BackgroundTaskScheduler, @unchecked Sendable {
    private(set) var isAppActive = true
    private var onEnteringBackground: (() -> Void)?
    private var onEnteringForeground: (() -> Void)?

    func beginTask(expirationHandler: (@MainActor () -> Void)?) -> Bool {
        true
    }

    func endTask() {}

    func startListeningForAppStateUpdates(
        onEnteringBackground: @escaping () -> Void,
        onEnteringForeground: @escaping () -> Void
    ) {
        self.onEnteringBackground = onEnteringBackground
        self.onEnteringForeground = onEnteringForeground
    }

    func stopListeningForAppStateUpdates() {
        onEnteringBackground = nil
        onEnteringForeground = nil
    }

    func simulateAppGoingToBackground() {
        isAppActive = false
        onEnteringBackground?()
    }

    func simulateAppGoingToForeground() {
        isAppActive = true
        onEnteringForeground?()
    }
}
