# Personal Life OS — Principles

These are the four commitments every architectural decision is downstream of.
When they conflict with cleverness or convenience, they win.

## 1. Privacy is the default, not a mode

User data lives on the device, in encrypted storage, and never leaves without an
explicit, per-purpose consent recorded in the audit log. There is no analytics
beacon, no crash reporter that ships user content, and no cloud sync that is on
by default.

## 2. Humans authorise consequence

Any action with a real-world effect — sending a message, sharing a document,
changing an account setting, spending money — passes through a confirmation
step. Payments are never executed by the app in any circumstance.

## 3. Every action is honest

An action returns one of exactly three outcomes: `SUCCESS`, `FAILURE`, or
`PENDING_USER`. There is no fourth outcome and no silent side-effect.
Fabricating an answer to close a loop is a bug, not a feature.

## 4. Modules over monoliths

Features are packaged as first-class modules with declared capabilities,
permissions, and event contracts. Adding a feature never edits the
orchestration layer or the schema layer directly.
