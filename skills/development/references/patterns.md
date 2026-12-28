# Design patterns

Paths are relative to `Sources/`. The rule labels are explained in the [development](../SKILL.md) skill.

## Compatibility with the product SDKs

StreamChat, StreamFeeds and StreamVideo depend on StreamCore with `from: "0.x.0"`, which accepts every later version below 1.0.0. An app can therefore combine a new StreamCore with an SDK version that was released months ago, so a breaking change here breaks SDK versions that cannot be fixed anymore.

- `required` Changes to public API are source compatible:
  - A new initializer or method parameter has a default value.
  - A new requirement on a public protocol has a default implementation.
  - A public enum that the SDKs switch over, such as `WebSocketConnectionState`, gets no new case.
  - Something that is no longer needed is deprecated, not removed.
- `required` Behavior that the SDKs rely on stays the default. The SDKs configure `WebSocketClient` differently, for example `healthCheckBeforeConnected` is on for Chat, and Video's SFU socket has `requiresAuth` off and its own close codes. Add new behavior as an option that is off by default.
- `pitfall` A new public top-level type can clash with a type of the same name in an SDK, most often a generated API model. Nest it in an existing type or choose a specific name. stream-video-swift checks known names in `StreamCoreAmbiguity_Tests`.
- `convention` Before changing public API, search for its call sites in stream-chat-swift, stream-feeds-swift and stream-video-swift, and list them for the user. Then build the affected SDKs against the local checkout, by temporarily replacing the StreamCore dependency with `.package(path:)`. Do not commit that replacement.
- `convention` Code that serves one product stays in that SDK. StreamCore gets what at least two of them share.

## WebSocket (`StreamCore/WebSocket/`)

- `required` Code that checks `connectionState` and then connects or disconnects runs as one block on `WebSocketClient.engineQueue`. The engine callbacks change the state on the same queue. Without this, the client can get stuck in `disconnecting` and never reconnect.
- `convention` `WebSocketClient` creates its collaborators through the builders in `WebSocketClient.Environment`, so tests can replace them. Timers go through `TimerScheduling`.
- Follow: `disconnectIfNeeded` in `StreamCore/WebSocket/Client/ConnectionRecoveryHandler.swift`.

## Shared state and errors

- `convention` Guard shared mutable state with `AllocatedUnfairLock` or `@Atomic`.
- `pitfall` `value += 1` on an `@Atomic` property is a separate read and write. Use `_value.mutate { $0 += 1 }`.
- `convention` A new error is a nested `final class X: ClientError, @unchecked Sendable` in an `extension ClientError`. Make it `public` only when apps or SDKs need to handle it.

## Shared API code (`StreamCore/OpenAPI/`)

- `convention` The models here are maintained by hand and shared by the SDKs, which leave out their own generated copies. Add only models that are the same in every SDK that uses them.
- `required` Filters and sorting also match local models (`Filter+Local.swift`, `Sort.swift`), so SDKs can apply a query to incoming events. A new operator needs the local implementation too, with the same result as the API.
