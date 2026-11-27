# ♠️ iVidiPoker

> Hand Duel: a card game built on Texas Hold'em hands and played for points. Native for iPhone, iPad and Mac. No betting, no chips, no money.

[![Report Bug](https://img.shields.io/badge/Report-Bug-red)](https://github.com/VidiPT89/iVidiPoker/issues)
[![Request Feature](https://img.shields.io/badge/Request-Feature-blue)](https://github.com/VidiPT89/iVidiPoker/issues)

<p align="center"><img src="iVidiPoker/Resources/Assets.xcassets/AppIcon.appiconset/icon-1024.png" width="144" alt="iVidiPoker icon"></p>

## ✨ Features

- ✅ **Hand Duel** against 1 to 5 computer opponents, 5 rounds per duel
- ✅ Two private cards and five community cards revealed as in Texas Hold'em (flop, turn, river)
- ✅ After each stage a **market** of face-up cards opens: in turn, each player may swap one private card for a market card, or keep their own. A card you take is gone for everyone else
- ✅ Points for the hand you finish with (pair 2 … royal flush 100) and a +5 bonus for the best hand at the table
- ✅ Live preview of what each swap would give you before you commit
- ✅ Computer opponents that read the board, chase flush and straight draws and take the cards you need
- ✅ Personal records on the device: duels played, wins, best score and best hand
- ✅ Runtime language switch: Português (PT-PT) and English
- ✅ Dark mode, Light mode and System mode, VoiceOver names for every card, Reduce Motion support
- ✅ Works fully offline: no accounts, no ads, no tracking, no data collected

**No betting of any kind.** There are no chips, wagers, purchases or prizes. Points only count for the duel and your records.

## 🛠️ Tech Stack

| Category | Technology |
|----------|------------|
| Language | Swift 5.9 |
| UI | SwiftUI |
| Platforms | iOS 17+, iPadOS 17+, macOS 14+ |
| Persistence | UserDefaults (preferences and records) |
| Project | XcodeGen |
| Tests | Native Swift checks, GitHub Actions |

## 🚀 Quick Start

### Prerequisites

- macOS with Xcode 15+
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) if you add or move Swift files

### Installation

```bash
git clone https://github.com/VidiPT89/iVidiPoker.git
cd iVidiPoker
open iVidiPoker.xcodeproj
```

Select `iVidiPoker-iOS` or `iVidiPoker-macOS` and build (`⌘R`). Choose your signing team when running on a physical device. After adding or moving files, run `xcodegen generate`.

## 📖 Usage

1. Choose how many opponents (1 to 5) and tap **Play**
2. Check your two private cards against the community cards
3. When it is your turn at the market, tap a market card, then tap the private card it replaces, or tap **Keep my cards**
4. After the river market, every hand is shown and scored
5. After 5 rounds, the most points wins

The **?** button explains the rules and the points table.

## 🧪 Testing

```bash
scripts/check-native.sh
xcodebuild -project iVidiPoker.xcodeproj -scheme iVidiPoker-macOS \
  -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO build
xcodebuild -project iVidiPoker.xcodeproj -scheme iVidiPoker-iOS \
  -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
```

See [Validation](docs/VALIDATION.md) for what the checks cover.

## 📄 License

Distributed under the MIT License. See [LICENSE](LICENSE) for details.

## 👨‍💻 Author

**David Arsénio Martins**

- 🌐 Website: [ividi.dev](https://ividi.dev/)
- 🐙 GitHub: [@VidiPT89](https://github.com/VidiPT89/)

## 🤝 Contributing

Contributions, issues and feature requests are welcome. Feel free to check the [issues page](https://github.com/VidiPT89/iVidiPoker/issues).

---

<p align="center">Developed by <a href="https://ividi.dev">David Arsénio Martins</a></p>
<p align="center">⭐ If you like this project, give it a star!</p>
