# Runbook — Building, running, and shipping Personal Life OS

This is a working scaffold. Below is exactly how to get from a fresh clone to a
running app on a physical Android device, and the next real work items after
you're bootstrapped.

## 0. Prerequisites

- Flutter SDK 3.22 or later on your PATH (`flutter --version`)
- Android Studio with the Android SDK, or the command-line SDK tools
- JDK 17
- Melos (`dart pub global activate melos`)
- A physical Android device (API 29+) or emulator

## 1. First-time setup

    cd personal_life_os
    melos bootstrap

    # Point Gradle at your Flutter SDK.
    echo "flutter.sdk=$(dirname $(dirname $(which flutter)))" > apps/app/android/local.properties

    # Enforce the dependency-direction rules (should print "deps_lint: OK").
    dart run tool/deps_lint/bin/deps_lint.dart

## 2. Run on a device

    cd apps/app
    flutter run

The first launch runs the bootstrap sequence:
1. Android Keystore initialises (`plos_master`), StrongBox-backed if available.
2. `plos.db` is created with the SQLCipher key derived through Keystore.
3. Migrations 001 and 002 run.
4. Every DAO and service is registered in GetIt and exposed to Riverpod.
5. The Home Command Center renders. The `FakeLlmProvider` handles assistant
   turns end-to-end.

## 3. What to try immediately

- **Home tab** — see the empty state cards.
- **Assistant tab** — type "remind me to call Rohan tomorrow". Watch the
  intent get parsed and a task created after your confirmation.
- **Tasks tab** — the reminder appears; tap the circle to complete.
- **Vault tab** — tap the plus icon, scan a document (the picker is real), pick a
  kind (say Passport), enter an expiry date. The document is encrypted with the
  vault key and the metadata lands in the encrypted DB.
- **Settings tab** — see the biometric capability, toggle the notification
  listener, review the audit log.

## 4. Next real work items

The scaffold gets you a running app whose seams are already in the right places.
The remaining implementation work is filling in adapters, not architecture.

### 4.1 Plug a real on-device LLM

1. Add `llama_cpp_dart` (or your chosen runtime) to `packages/ai_llm/pubspec.yaml`.
2. Implement `LlamaCppProvider` in `packages/ai_llm/lib/src/llama_cpp_provider.dart`
   with the same `LlmProvider` interface as `FakeLlmProvider`.
3. Bundle the Gemma-2-2B-it Q4 GGUF as a signed download (do not ship weights in
   the APK). Verify the SHA-256 against a manifest before load.
4. Update `bootstrap.dart` to register `LlamaCppProvider` at the `LlmTier.small`
   slot; keep `FakeLlmProvider` as the fallback while the model warms up.

### 4.2 Plug a real embedding model

1. Add an ONNX runtime dependency (e.g. `onnxruntime_flutter` or a custom FFI
   binding).
2. Bundle `bge-small-en-v1.5` INT8 weights via signed download + SHA-256.
3. Implement `BgeEmbeddingProvider` mirroring `FakeEmbeddingProvider`.
4. Consider a background isolate for batched embedding.

### 4.3 Real STT

The `_AssistantScreenState._run` voice path is currently a no-op that shows a
SnackBar. Add a `VoskSttProvider` in a new `ai_stt/` package, download the
Vosk model, wire it via `flutter_vosk` (or a custom FFI binding), and route
the transcript into `orch.run`.

### 4.4 Real message intake

Turn the `NotificationListener` events into `Message` rows:

- `apps/app/lib/di/intake_pipeline.dart` (new): subscribes to
  `AndroidNotificationListenerBridge.stream()`, classifies the source app
  (`com.whatsapp` → Channel.whatsapp, etc.), constructs a `Message` with a
  `raw_hash`, and calls `MessagesService.ingest`.

### 4.5 SMS handler (optional but powerful)

1. Add a `RoleManager` MethodChannel call to request the default-SMS-handler
   role at onboarding.
2. On grant, add a `BroadcastReceiver` for `SMS_RECEIVED` and forward via the
   Notification listener path.

### 4.6 Telegram (via TDLib)

1. Bundle `libtdjson` for each ABI.
2. Add a `TdLibClient` that speaks JSON messages, kicked off from a `TelegramAdapter`.
3. Wire OAuth flow — QR scan or phone-code.

### 4.7 Email (via IMAP)

1. Add `enough_mail` to `packages/ai_llm/`. (Yes, a new domain module in
   `domain_messages` would be cleaner — do that.)
2. Store IMAP creds encrypted (Keystore-wrapped SecureStorage).

### 4.8 Real OCR

- Add ML Kit Text Recognition via a `com.google.mlkit:text-recognition:16.0.0`
  Gradle dependency and a MethodChannel bridge in `platform_android/`.
- Fill `documents.ocr_text` on ingest; add an Aadhaar-specific redactor that
  strips the 12-digit number, keeping only last-4.

### 4.9 Cloud LLM fallback

- Add an `LlmProvider` that talks to Anthropic or OpenAI over HTTPS.
- Gate every call on a fresh `ConsentPurpose.cloudLlm` grant with a payload
  preview modal.
- Redact contact identities and account numbers using `ai_orchestration.Redactor`.

## 5. Shipping

- Set up an Android release keystore. Add `apps/app/android/key.properties`
  with `storeFile`, `storePassword`, `keyAlias`, `keyPassword`.
- Configure the Play Console with the Data Safety declaration mirroring the
  permissions table in the spec.
- Prepare an OAuth-verification + CASA package for Gmail scopes if you plan to
  use them.
- Prepare an Accessibility Services declaration only if you decide to ship any
  in-app accessibility features that need it (recommended: none in v1).

## 6. Troubleshooting

- **`sqflite_sqlcipher` linker error on Android**: ensure `minSdkVersion` is 29
  in `apps/app/android/app/build.gradle` (already set).
- **NotificationListener disconnects on OEM skins**: onboarding walks the user
  through disabling battery optimisation for our app. The
  `IntakeForegroundService` also keeps a persistent low-priority notification.
- **`llama_cpp_dart` OOM**: on 4 GB devices, the S-tier model is the ceiling.
  Fall back to `FakeLlmProvider` and disable summarisation features.

## 7. Tests

    melos run test           # runs every test/ directory
    melos run analyze        # flutter analyze in every package
    melos run deps-lint      # dependency-direction rule
