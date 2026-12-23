# Aegis Mobile: Flutter E2EE Client & Spatial Calling App

A zero-metadata, end-to-end encrypted messaging mobile client built in **Flutter (Dart)** with **Riverpod**, **SQLCipher**, pure-Dart **Signal Protocol Double Ratchet**, and **Spatial WebRTC**.

---

## Key Features

1. **Zero-Knowledge Identity & Proof-of-Work**:
   - No phone numbers or emails. Identity is derived directly from client-generated Ed25519/Curve25519 cryptographic keypairs.
   - Built-in multi-threaded client-side Proof-of-Work solver to prevent Sybil bot registration.

2. **Signal Protocol Double Ratchet**:
   - Pure Dart implementation of Extended Triple Diffie-Hellman (X3DH) and Double Ratchet (KDF chains, skipped keys handling, AES-256-GCM authenticated encryption).
   - Sealed-Sender payload packaging.

3. **Encrypted Local Storage (SQLCipher)**:
   - All messages, contact states, ratchet sessions, and skipped keys are stored in an encrypted SQLite database using SQLCipher.
   - Master key securely stored in iOS Keychain / Android Keystore.

4. **Advanced UX Innovations**:
   - **Fluid 360° Radial Action Wheel**: Popups directly under the thumb with silky animations, angle calculations, and haptic feedback.
   - **Smart Intent Collapsing**: Condenses rapid conversational bursts into expandable cards with client-side summarization.
   - **Air-Gapped Hold Folder**: Sandboxes unknown sender requests; media remains blurred, and zero typing/read receipts are emitted until accepted.
   - **Hold-to-Reveal Ephemeral Media**: Biometric/touch hold-to-reveal gesture with automatic burn-after-reveal.
   - **Client-Initiated Abuse Reporting**: Cryptographically verifies single message chains against sender identity keys.

5. **Spatial Video Calling & WebRTC**:
   - 2D interactive canvas with draggable floating video avatar nodes.
   - Real-time Euclidean distance gain attenuation and stereo panning (Proximity Audio).
   - Whisper Sub-Rooms: Dragging two avatars close automatically triggers private audio isolation.
   - Picture-in-Picture Co-Browsing: Synchronized media playback and collaborative vector drawing.

---

## Running the App

```bash
cd aegis_mobile
flutter pub get
flutter run
```

## Running Client Tests

```bash
flutter test
```
