---
name: development
description: >-
  Implement or fix behavior in Stream Core Swift (StreamCore, StreamCoreUI, StreamAttachments).
  Use for code changes in the WebSocket client, networking, logging, attachments and shared utilities, and for design token changes.
---

# Development

1. Apply the rules in [AGENTS.md](../../AGENTS.md). They take precedence over this skill. Older code does not always follow them, so do not copy a neighbour that breaks one. The common case is doc comments: some internal declarations have `///`, new ones do not get it.
2. Read [patterns](references/patterns.md) before changing public API, the WebSocket client, or code that shares state between threads.
3. When the change touches `Sources/StreamCoreUI/DesignSystem/`, read [design system](references/design-system.md).
4. Verify the change with the [test](../test/SKILL.md) skill before reporting it as done.

## Rule labels

The references label each rule:

- `required`: breaking it fails the build or CI, breaks users, or breaks something the layer's current code relies on.
- `convention`: the team's choice. Follow it unless the task says otherwise.
- `pitfall`: a mistake that has cost time before.
