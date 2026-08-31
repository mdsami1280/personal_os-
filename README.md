# Personal Life OS

A privacy-first Android AI assistant that runs on-device. This is the working scaffold that
implements the architecture in the [specification](../personal_life_os_spec.html).

## What is real in this scaffold

- **Melos monorepo** with 25 packages, dependency-direction lint, analysis options.
- **Encrypted SQLite database** via `sqflite_sqlcipher` with the full schema from spec §5,
  key material generated in Android Keystore and unwrapped via BiometricPrompt at cold start.
- **Working DAOs and domain services** for Memory, Tasks, Documents, Contacts, Messages,
  Expenses, Goals, Learning, Calendar/Events, Notifications, Graph, Audit, Consent.
- **AI Orchestration pipeline** — intent parse → plan → confirm → execute → verify → audit —
  runnable end-to-end with a `FakeLlmProvider` that returns deterministic JSON so the
  pipeline works without any model file on disk. Swap for a real `LlamaCppProvider` behind
  the same interface.
- **Platform bridges (Kotlin)** — Android `NotificationListenerService`, `BiometricPrompt`,
  `AndroidKeystore` wrapping/unwrapping, foreground data-collector service, exact-alarm
  scheduling. All wired to Flutter via `MethodChannel` / `EventChannel`.
- **UI** — Home Command Center with real cards, Assistant command bar with voice/text
  entry and confirmation gate, Tasks list with create/edit/complete, Documents vault with
  scan-and-store, Settings with consent management and diagnostic bundle export.
- **Audit log & consent gate** — every consequential call is intercepted and recorded;
  every cross-boundary operation is gated on a matching `ConsentRecord`.

## What is stubbed but contract-correct

The interfaces are real; the concrete implementation is a working stand-in that returns
deterministic results, so the rest of the app is exercised. Each stand-in is one file
you replace when you're ready to plug in the real vendor.

- `FakeLlmProvider` — returns deterministic Action Envelopes for the demo intents.
  Replace with `LlamaCppProvider` using `llama_cpp_dart`.
- `FakeEmbeddingProvider` — returns a hashed 384-dim vector so vector storage and
  cosine retrieval work. Replace with an ONNX runtime + `bge-small-en-v1.5` weights.
- `FakeSttProvider` — returns whatever you typed as if you'd said it. Replace with Vosk.
- `FakeOcrProvider` — returns synthetic text. Replace with ML Kit Text Recognition.
- `wa.me` handoff, `upi://` handoff, `mailto:` handoff — implemented as Android intents;
  they will open the target app on a real device.
- **TDLib** for Telegram, **IMAP** for email, **default-SMS-handler** role — the
  interface (`MessagesAdapter`) is defined and used; the WhatsApp `NotificationListener`
  intake is real; the Telegram/IMAP/SMS adapters are the next three real integrations.

## What you must add before shipping

- A signing keystore (`android/key.properties`) and Play Console listing.
- Real LLM weight files (Gemma-2-2B-it Q4 GGUF, ~1.4 GB) downloaded post-install and
  SHA-256 verified against a signed manifest.
- Real embedding model weights (bge-small-en-v1.5 INT8, ~33 MB).
- Vosk offline STT models for the user's language(s).
- Play Data Safety declaration and permissions justification narrative.

## Quick start

    # 1. Prereqs: Flutter 3.22+, Android SDK, JDK 17, Gradle 8+.
    #    Install Melos: `dart pub global activate melos 6.0.0`.

    # 2. Bootstrap the workspace.
    cd personal_life_os
    melos bootstrap

    # 3. Run on a connected device or emulator (API 29+).
    cd apps/app
    flutter run

The first run walks through: create a device-credential fallback → enrol biometric → grant
notifications → optional intake permissions → land on the Command Center.

## Repo tour

    apps/app/                 composition root: DI, routing, theme, main()
    packages/core_kernel/     Result, Envelope, Ids, Clock, Failure — pure Dart primitives
    packages/core_contracts/  every domain interface + model types
    packages/core_events/     typed domain event bus
    packages/core_audit/      audit log writer with structured redaction
    packages/core_consent/    consent grants + capability gate
    packages/core_crypto/     Keystore + biometric wrappers via platform channels
    packages/data_sqlcipher/  concrete DAOs over sqflite_sqlcipher; SQL migrations
    packages/domain_*/        service implementations for each module
    packages/ai_orchestration/ the planner, tool router, verification loop
    packages/ai_llm/          LlmProvider interface + FakeLlmProvider
    packages/ai_embeddings/   embedding provider + fake implementation
    packages/platform_android/ Kotlin bridges (notification listener, biometric, keystore)
    packages/ui_*/            per-module UI packages
    packages/plugin_runtime/  plugin registry + capability gate

## Extending

Adding a feature is always the same shape:

1. Add or extend an interface in `core_contracts`.
2. Add or extend the schema in `data_sqlcipher/lib/src/migrations/` (a new numbered SQL file
   with a matching test).
3. Implement the concrete DAO in `data_sqlcipher/lib/src/dao/`.
4. Add the domain service in a new or existing `domain_*` package that depends only on
   `core_contracts` and `core_kernel`.
5. Register the wiring in `apps/app/lib/di/service_locator.dart`.
6. Register any tools the assistant can use in `ai_orchestration/lib/src/tool_registry.dart`.
7. Add the UI package under `ui_*/`.
8. Add golden and integration tests under `test/`.

No file outside those steps should need to change. If it does, the seam is wrong.

## Non-negotiables (enforced by CI)

- No package outside `data_*` or `platform_*` may import `dart:io` for files, `dart:ffi`,
  or any `sqflite`/`sqlcipher` symbol. Enforced by `tool/deps_lint`.
- Every domain method that has an external effect returns
  `Future<ActionResult<T>>` — never `Future<T>`. Enforced by an analyzer rule.
- Every `Success` returned by a service with external effect carries at least one `Evidence`.
- Every consent-gated call goes through `ConsentGate.check()`; direct DAO calls from a
  UI package fail the dependency lint.

See `specs/PRINCIPLES.md` for the four principles verbatim.

## License

Proprietary — Samyak, 2026.
