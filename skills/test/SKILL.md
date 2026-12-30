---
name: test
description: >-
  Add or change tests and verify a change in Stream Core Swift.
  Use for writing tests, running lint and unit tests, and checking a change before handoff.
---

# Test

Each module has its own test folder, scheme and test plan. The rule labels (`required`, `convention`, `pitfall`) are explained in the [development](../development/SKILL.md) skill.

| Module | Tests | Scheme and test plan |
| --- | --- | --- |
| StreamCore | `Tests/StreamCoreTests/` | `StreamCore` |
| StreamCoreUI | `Tests/StreamCoreUITests/` | `StreamCoreUI` |
| StreamAttachments | `Tests/StreamAttachmentsTests/` | `StreamAttachments` |

- `pitfall` A new file in the last two folders needs a project change, see "New files & target membership" in AGENTS.md. Without it, the test is compiled into StreamCoreTests.

## Test design

- `convention` Name test files `…_Tests.swift`. New tests go into the existing test file of the type.
- `convention` New files use Swift Testing. When extending an XCTest file, keep to XCTest, name the tested object `subject`, and set implicitly unwrapped properties to `nil` in `tearDown`.
- `convention` Test through public behavior, not private methods.
- `convention` Do not add a test that repeats an existing one, or that covers logic-free code or a mock.

## Mocks and waiting

- Mocks live in `Tests/StreamCoreTests/Mocks/`, helpers in `Tests/StreamCoreTests/TestUtils/`. Reuse them before adding new ones. `WebSocketClientEnvironment_Mock.swift` replaces the collaborators of `WebSocketClient`.
- `convention` Properties of a new mock that count calls or capture arguments are `@Atomic`, because the code under test calls the mock from other queues.
- `convention` Use `VirtualTime` for timers and drain the queue for asynchronous work, as `drainEngineQueue()` in `ConnectionRecoveryHandler_Tests.swift` does. Do not use `AssertAsync` or fixed sleeps in new tests.

## Running checks

- Run the tests of the types you changed (`RunSomeTests`, or `-only-testing:` on the command line). Run the module's whole plan when the change touches the WebSocket client, concurrency helpers or a type used across the module. StreamCoreUI and StreamAttachments depend on StreamCore, so build them too after changing its API.
- `required` After a public API change, build the affected product SDKs as described in [patterns](../development/references/patterns.md). CI here does not check them.
- Lint and format the changed Swift files. The commands are in AGENTS.md, and lefthook runs both tools on commit.
- `required` A run that executed 0 tests is not a pass, and a run that was cancelled or timed out is incomplete. Report the executed test count.
- With the Xcode MCP tools, use the project inside the current checkout, because results from another worktree prove nothing about this change. Opening the project can rewrite `project.pbxproj`. Undo changes that the task does not need.

## Commands

Use these when the Xcode MCP tools are not available. Take the device and the OS version from `IOS_SIMULATOR_DEVICE` in `.github/workflows/smoke-checks.yml`, or use another booted simulator.

Build:

```
xcodebuild \
  -project StreamCore.xcodeproj \
  -scheme <scheme> \
  -destination 'platform=iOS Simulator,name=<device>,OS=<version>' \
  -configuration Debug build
```

Run one test type:

```
xcodebuild \
  -project StreamCore.xcodeproj \
  -scheme <scheme> \
  -testPlan <scheme> \
  -destination 'platform=iOS Simulator,name=<device>,OS=<version>' \
  -only-testing:<scheme>Tests/<TestType> test
```
