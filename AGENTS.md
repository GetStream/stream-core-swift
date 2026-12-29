# Repository Guidelines

Guidance for AI coding agents (Copilot, Cursor, Aider, Claude, etc.) working in this repository. Human readers are welcome, but this file is written for tools.

### Repository purpose

This repo hosts StreamCore, the internal Swift SDK that provides shared low-level infrastructure — WebSocket client, retry/backoff logic, logging and monitoring, dependency injection, attachment uploads, user models, and **StreamCoreUI** (shared appearance tokens) — for Stream's product SDKs (StreamFeeds, StreamChat, StreamVideo). It is not designed for direct customer use and does not follow semantic versioning.

### Public repository

This repository is public. Every commit, and every pull request, even a closed one, can be read by anyone, and removing content once it was pushed needs GitHub Support. Never add details of Stream's private backend or internal tooling, in code, docs, scripts, agent instructions or skills:
- database names, schemas, tables and columns;
- service names, ports, topology and internal hostnames;
- names, paths and layout of private repositories, and their binaries and flags;
- internal environment variables, feature flags, test profiles and credentials;
- logs, configs or command output from those systems.

The public API, as the SDK uses it, is fine. Tooling and agent skills that need backend internals, such as running the backend locally, belong in a private repository. If a change needs such details, stop and ask instead of committing them. The few references that already exist, such as the design token source (see [design system](skills/development/references/design-system.md)), stay as they are: don't add detail to them.

### Skills

Skills live in `skills/`. Before changing code, read the development skill. Before writing or running tests, read the test skill. Open `SKILL.md` directly if automatic discovery is unavailable.

| Task | Skill |
| --- | --- |
| Implement or fix behavior, change design tokens | [development](skills/development/SKILL.md) |
| Add tests, run checks, verify a change | [test](skills/test/SKILL.md) |

### Tech & toolchain

- Language: Swift 6.0 (strict concurrency enabled — `swift-tools-version:6.0`)
- Primary distribution: Swift Package Manager (SPM)
- Project file: `StreamCore.xcodeproj` (used for builds and tests)
- Xcode: 16.x or newer (Apple Silicon supported)
- Platforms / deployment targets: iOS 13+ and tvOS 15+ (see `Package.swift`; do not lower targets without approval)
- CI: GitHub Actions + Fastlane (see `.github/workflows/smoke-checks.yml`)
- Linting: SwiftLint (v0.65.1) — config in `.swiftlint.yml`
- Formatting: SwiftFormat (v0.58.2) — config in `.swiftformat`
- Git hooks: lefthook (`lefthook.yml`) fixes lint and format on commit, and runs SwiftLint strict on push
- Tool versions are pinned in `Githubfile`, each with the SHA-256 of its download, which `Scripts/bootstrap.sh` verifies. When changing a version, update its checksums too (`shasum -a 256 <file>`)

### Project layout (high level)

```
Sources/
  StreamCore/
    Concurrency/           # Locks and main actor helpers
    Errors/                # ClientError and APIError
    Logger/
    OpenAPI/               # HTTP transport, shared API models, filters and sorting
    User/
    Utils/
    WebSocket/             # Client, engine, connection recovery, events
  StreamCoreUI/
    CDN/                   # Image CDN helpers
    DesignSystem/          # DesignSystemTokens (colors, layout, fonts)
  StreamAttachments/       # Attachment models, uploads and CDN client
Tests/
  StreamCoreTests/
  StreamCoreUITests/
  StreamAttachmentsTests/
fastlane/                  # Fastlane lanes for CI
Scripts/                   # Helper scripts
```

### New files & target membership

`Sources/StreamCore/`, `Sources/StreamCoreUI/`, `Sources/StreamAttachments/` and `Tests/` are synchronized folders in `StreamCore.xcodeproj`. Adding, moving or deleting a source file, or a test in `Tests/StreamCoreTests/`, needs no `project.pbxproj` change.

The exception is a new file in `Tests/StreamCoreUITests/` or `Tests/StreamAttachmentsTests/`, because `Tests/` belongs to the StreamCoreTests target. Add it to two `membershipExceptions` lists in `project.pbxproj`: the one for StreamCoreTests, which leaves the file out, and the one for its own target, which includes it.

### Schemes

The shared schemes `StreamCore`, `StreamCoreUI` and `StreamAttachments` each build one module and run its tests. The commands are in the [test](skills/test/SKILL.md) skill.

### Linting & formatting

```
swiftlint lint --config .swiftlint.yml --strict
swiftformat --config .swiftformat --lint .
```

Leave out `--lint` to fix the formatting. Do not broadly disable rules. Scope exceptions and justify them in the PR.

### Development guidelines

Code documentation

- Write doc comments (`///`) only for `public` declarations — types, methods, and properties that are part of the SDK's public API.
- Do not add doc comments to `internal`, `private`, or test code.
- Keep doc comments concise: a one-line summary; add parameter/return docs only when they are not obvious from the signature.
- Do not add inline comments narrating what the code or a change does; comment only non-obvious constraints or reasoning.

### Branching & commits

- The default integration branch is `develop`. Feature branches merge into `develop`.
- Name branches with a descriptive kebab-case prefix, e.g. `fix/retry-backoff`.
- Commits: small, focused, imperative subject lines. Start with a capital letter; do not end with a period.
- Do **not** include ticket IDs in commit subjects. Link tickets from the PR instead.
- The repo has no `CHANGELOG.md`. Do not change the release version unless asked.

### Pull Requests

- Use the GitHub CLI to create a PR and use the Linear MCP to link the relevant issue.
- Base branch is `develop`.
- Follow `.github/PULL_REQUEST_TEMPLATE.md`. Do not mention things that were done and then reverted in the same PR.
- Do not add agent attribution, such as "Made with Cursor", to the PR description.

### Review comments

When asked to reply to review comments on GitHub:

- Keep replies clear and concise: state the outcome and the fact that decides it in a sentence or two, without restating the comment.
- A reply that says a change was made must let the reviewer see it without searching a larger diff: link the commit when it holds only this fix; otherwise link the exact lines in the commit's diff as a bare URL, `https://github.com/GetStream/<repo>/commit/<full sha>#diff-<sha256 of the file path>R<start>-R<end>` (`L` instead of `R` for removed lines), or quote the changed lines. Don't mention the plain SHA as well, since GitHub turns it into a link to the whole commit.
- Commit each review fix separately, so its reply can link the whole commit.
- A no-action reply explains the reason with the facts found, and links no commit.
- To correct a posted reply, edit it with `gh api -X PATCH repos/GetStream/<repo>/pulls/comments/<id>` instead of adding another.

### Security & credentials

- Never commit API keys or customer data.
- Never commit details of Stream's private backend or internal tooling (see "Public repository").
- If you add scripts, ensure they fail closed on missing env vars.

### Compatibility

- Keep changes source compatible for the SDKs that use StreamCore. See [patterns](skills/development/references/patterns.md).
- Don't introduce third-party deps without discussion.
- Validate SPM integration when changing module boundaries.

### Maintain the skills

Each rule lives in one place: here, or in one skill when it matters only for that task.

- When a file path, name, command, version or described behavior here or in a skill no longer matches the code, correct it as part of the current change. This includes guidance that your own change makes outdated. Check the correction against the code, keep it to the outdated lines, and mention it in your summary.
- Adding, removing or changing a rule is the team's decision. Tell the user and propose the text. Code that breaks a rule does not make the rule outdated.
