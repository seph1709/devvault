<div align="center">
  <img src="assets/images/icon.png" width="96" alt="DevVault logo" />

  <h1>DevVault</h1>
  <p><strong>Your personal developer knowledge base, all in one place.</strong></p>

  <p>
    <img src="https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white" alt="Flutter" />
    <img src="https://img.shields.io/badge/Dart-3.x-0175C2?logo=dart&logoColor=white" alt="Dart" />
    <img src="https://img.shields.io/badge/Platform-Android%20%7C%20iOS-brightgreen?logo=android&logoColor=white" alt="Platform" />
    <img src="https://img.shields.io/badge/Version-1.0.0-6366F1" alt="Version" />
    <img src="https://img.shields.io/badge/License-MIT-yellow" alt="License" />
    <img src="https://img.shields.io/badge/Material-3-blueviolet?logo=material-design&logoColor=white" alt="Material 3" />
    <img src="https://img.shields.io/badge/Contributions-Welcome-brightgreen" alt="Contributions Welcome" />
  </p>

  <p>
    <a href="https://github.com/seph1709/devvault/releases/latest">
      <img src="https://img.shields.io/badge/Download-APK-6366F1?style=for-the-badge&logo=android&logoColor=white" alt="Download APK" />
    </a>
  </p>
</div>

---

## Download

The latest release APK is available on the [Releases](https://github.com/seph1709/devvault/releases/latest) page.

| Platform | Link |
|---|---|
| Android (APK) | [Download latest release](https://github.com/seph1709/devvault/releases/latest) |
| iOS | Build from source (see [Getting Started](#getting-started)) |

> **Android:** Enable *Install unknown apps* for your browser or file manager, then open the downloaded `.apk` to install.

---

## Overview

DevVault is a Flutter mobile app that helps developers organize everything they learn, bookmark, and reference, GitHub repos, notes, links, code snippets, and learning roadmaps, in a single offline-first vault.

No accounts. No cloud sync. Just a clean, fast, local knowledge base that travels with you.

---

## Features

### Repositories
Save and browse GitHub repositories by URL or by browsing any user's starred repos. Each repo stores its name, description, language, stars, forks, topics, license, and a personal category tag.

### Bookmarks
Save URLs with titles, descriptions, categories, and tags. Quickly open links in an in-app browser. Filter and search across your entire bookmark collection.

### Notes
Write rich Markdown notes with live preview and syntax-highlighted code blocks. Link notes directly to a saved repository for context. Supports tags, full-text search, and a Markdown cheatsheet.

### Snippets
Store reusable code snippets with per-snippet language tagging and syntax highlighting across 13 languages, Dart, Python, JavaScript, TypeScript, Rust, Go, Java, Swift, Kotlin, CSS, JSON, YAML, and SQL.

### Box
A flexible collection organizer. Group any mix of repos, bookmarks, notes, and snippets into named boxes. Organize items into nested folders, move them between boxes and subfolders, and select multiple items at once.

### Roadmap
Plan and track personal learning roadmaps with ordered steps. Mark steps as complete and attach relevant resources (repos, notes, snippets, bookmarks) to each step.

### Search
Unified full-text search across every section, repos, bookmarks, notes, and snippets, from a single screen.

---

## Customization

| Setting | Options |
|---|---|
| **Font** | Nunito · Inter · Lora · Merriweather · Poppins · Lato · Default · JetBrains Mono · Fira Code · Source Code Pro |
| **Watermark** | Enable / Disable the DevVault stamp overlay |
| **Backup** | Export vault to JSON · Import from JSON |

---

## Tech Stack

| Layer | Library |
|---|---|
| UI Framework | [Flutter](https://flutter.dev) + Material 3 |
| Local Storage | [shared_preferences](https://pub.dev/packages/shared_preferences) |
| Networking | [http](https://pub.dev/packages/http) |
| Markdown | [flutter_markdown](https://pub.dev/packages/flutter_markdown) |
| Syntax Highlighting | [syntax_highlight](https://pub.dev/packages/syntax_highlight) |
| Typography | [google_fonts](https://pub.dev/packages/google_fonts) |
| Link Launching | [url_launcher](https://pub.dev/packages/url_launcher) |
| File I/O | [file_picker](https://pub.dev/packages/file_picker) · [path_provider](https://pub.dev/packages/path_provider) |
| Sharing | [share_plus](https://pub.dev/packages/share_plus) |

---

## Getting Started

### Prerequisites

- Flutter SDK `>=3.9.2`
- Dart SDK `>=3.0.0`
- Android Studio or Xcode for a connected device or emulator

### Installation

```bash
# Clone the repository
git clone https://github.com/seph1709/devvault.git
cd devvault

# Install dependencies
flutter pub get

# Run on a connected device or emulator
flutter run
```

### Build

```bash
# Android APK
flutter build apk --release

# Android App Bundle
flutter build appbundle --release

# iOS
flutter build ios --release
```

---

## Project Structure

```
lib/
├── main.dart           # App entry point, theme engine, font packs
├── data.dart           # Data models & SharedPreferences storage layer
├── app_colors.dart     # Color constants, global notifiers (font, watermark)
├── anim.dart           # Page transitions & animated nav bar
├── syntax.dart         # Syntax highlighting configuration
├── watermark.dart      # DevVault watermark overlay widget
└── pages/
    ├── repos.dart      # Repositories section + About sheet
    ├── bookmarks.dart  # Bookmarks section
    ├── notes.dart      # Notes section + Markdown editor
    ├── snippets.dart   # Code snippets section
    ├── box.dart        # Box collections + folder management
    ├── roadmap.dart    # Learning roadmap section
    └── search.dart     # Global search
```

---

## Data & Privacy

All data is stored **locally on-device** using `SharedPreferences`. Nothing is sent to any server. The GitHub API is only called when you explicitly fetch a repository by URL or browse starred repos, no credentials are stored or required.

Vault data can be exported to a JSON file and re-imported at any time from the About sheet.

---

## Contributing

Contributions are welcome and appreciated! Whether it's a bug fix, a new feature, or a UI improvement, feel free to get involved.

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/your-feature`)
3. Commit your changes (`git commit -m 'Add your feature'`)
4. Push to the branch (`git push origin feature/your-feature`)
5. Open a Pull Request

For major changes, please open an issue first to discuss what you'd like to change.

> Found a bug or have an idea? [Open an issue](https://github.com/seph1709/devvault/issues), all feedback is welcome.

---

## License

This project is licensed under the [MIT License](LICENSE).

---

<div align="center">
  <p>Built by <a href="https://github.com/seph1709">seph1709</a></p>
</div>
