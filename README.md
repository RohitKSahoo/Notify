# Notify

**Notify** is a local-first Android notification announcer built with Flutter and native Android services. It reads incoming notifications from selected apps aloud using on-device Text-to-Speech—even when your phone is in Silent or Do Not Disturb mode—without sending any notification data off your device.

---

## 🚀 Key Features

- **Selective App Announcements**: Pick exactly which installed apps should be announced, with per-app modes (**App Name Only**, **App + Title**, **Full Content**, or **Disabled**), priority flags, category exclusions, and custom speech rate/pitch.
- **Smart Notification Parsing**:
  - Resolves group names for WhatsApp/Telegram/Slack groups while keeping 1-on-1 sender names for multi-account DMs like Instagram.
  - Includes email subjects in `App + Title` mode for Gmail, Outlook, and other mail apps, and extracts latest items from `InboxStyle` summaries.
  - Automatically skips self-sent reply echoes, reactions, deleted messages, sync placeholders (`"Checking for new messages"`), and Android sensitive-content redaction strings.
- **Lock-Screen & Silent/DND Support**: Supports **Only Announce When Locked** (bypassing Silent and DND while locked) alongside configurable Silent/DND rules, schedules (including overnight ranges), and duplicate-filter windows.
- **Dynamic Audio & Voice Control**:
  - Choose from installed Android TTS languages and local/high-quality voices with live preview.
  - Temporarily raise muted media volume to a user-selected level (`10%–100%`) during announcements and restore it to `0` afterward.
  - Route audio to any output, prefer Bluetooth, or restrict to private headphones/Bluetooth only.
- **100% Local & Private**: Zero backend, zero cloud sync, zero external analytics. Announcement content history is disabled by default and stored only in local SQLite when enabled.
- **Background Resilience**: Runs natively via `NotificationListenerService` independently of the Flutter UI, with optional Keep-Alive Foreground Service, Boot Receiver, and OEM autostart shortcuts.

---

## ⚙️ How It Works

1. **Detection**: `NotifyListenerService` (`NotificationListenerService`) intercepts incoming notifications in the background.
2. **Extraction**: `NotificationContentExtractor` extracts sender/group/subject/body from `MessagingStyle`, `BigTextStyle`, and `InboxStyle` bundles while ignoring self-replies.
3. **Filtering**: `NotificationFilter` checks master toggle, per-app rules, lock state, Silent/DND policy, active schedules, audio route, reaction/sync noise, and duplicate-filter window.
4. **Speech Queue**: `AnnouncementQueueManager` manages `AudioFocus`, optional temporary volume boost, sequential TTS playback via Android `TextToSpeech`, and local SQLite history logging.

```mermaid
graph TD
    A["Incoming Android Notification"] --> B["NotifyListenerService"]
    B --> C["NotificationContentExtractor"]
    C --> D["NotificationFilter"]
    D -->|Filtered| E["Local History (Status Only)"]
    D -->|Allowed| F["AnnouncementQueueManager"]
    F --> G["AudioFocus & Volume Guard"]
    G --> H["Android TextToSpeech (Selected Voice)"]
    H --> I["Speaker / Bluetooth Output"]
```

---

## 🛠️ Tech Stack

- **Frontend**: Flutter (Dart, Material 3)
- **Native Android**: Java (Android SDK, `minSdk 29` / Android 10+)
- **System APIs**: `NotificationListenerService`, `TextToSpeech`, `AudioManager`, `NotificationManager`, `PackageManager`, `KeyguardManager`
- **Local Storage**: SQLite (`NotifyDbHelper` + `NotifyRepository`)
- **Bridge**: Flutter `MethodChannel` & `EventChannel`

---

## 📂 Project Structure

```text
├── lib/
│   ├── main.dart                     # App root, theme, RootGate, HomeShell & floating dock
│   ├── models/                       # Typed Dart models (GlobalSettings, AppConfig, SystemStatus, etc.)
│   ├── screens/                      # Onboarding, Dashboard, Apps, AppConfig, History, Settings
│   ├── services/native_bridge.dart   # Platform channel client
│   └── theme/                        # Claude-inspired charcoal/cream/coral theme & motion widgets
├── android/app/src/main/java/com/notify/app/
│   ├── MainActivity.java             # FlutterActivity & Method/EventChannel registration
│   ├── NotifyChannelHandler.java     # Native bridge handler & app icon cache
│   ├── data/                         # SQLite schema, migrations, repository, diagnostics store
│   └── service/                      # Listener, content extractor, filter, TTS queue, keep-alive
├── test/widget_test.dart             # Flutter widget & model tests
└── android/app/src/test/             # JUnit tests for filtering & content extraction
```

---

## 📦 Installation & Setup

### Download APK
👉 [Download Latest Release APK](https://github.com/RohitKSahoo/Notify/releases)

### Build From Source

1. **Clone the Repository**:
   ```bash
   git clone https://github.com/RohitKSahoo/Notify.git
   cd Notify
   ```

2. **Install Dependencies & Run Tests**:
   ```bash
   flutter pub get
   flutter analyze
   flutter test
   ```

3. **Build & Install on Android**:
   ```bash
   flutter build apk --release
   adb install -r build/app/outputs/flutter-apk/app-release.apk
   ```

---

## 🗺️ Roadmap

- [ ] **Incoming Call Announcements**: Cellular & VoIP caller-name announcements (currently marked Coming Soon).
- [ ] **Custom Announcement Templates**: Per-app spoken phrasing customization.
- [ ] **App Store / Play Integrity Hardening**: Automated release signing & Play Console policy review.

---

## 👤 Author

**Rohit K Sahoo**  
GitHub: [https://github.com/RohitKSahoo](https://github.com/RohitKSahoo)

---

## 📄 License

This project is licensed under the MIT License.
