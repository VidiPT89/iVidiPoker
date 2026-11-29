# ♠️ iVidiPoker

> Texas Hold’em at the amber table. A native card game for iPhone, iPad and Mac against computer opponents, played with virtual chips, entirely on the device.

[![Report Bug](https://img.shields.io/badge/Report-Bug-red)](https://github.com/VidiPT89/iVidiPoker/issues)
[![Request Feature](https://img.shields.io/badge/Request-Feature-blue)](https://github.com/VidiPT89/iVidiPoker/issues)

<p align="center"><img src="iVidiPoker/Resources/Assets.xcassets/AppIcon.appiconset/icon-1024.png" width="144" alt="iVidiPoker amber spade icon"></p>

## ✨ Features

- ✅ No-limit Texas Hold’em against 1 to 5 computer opponents, with blinds, four betting rounds, all-ins, side pots and split pots
- ✅ Computer opponents that bet, raise, call and fold based on their own cards and the board, seeing only what a player would see
- ✅ Runs entirely on the device: no account, no server and no internet connection needed
- ✅ Oval casino table with the players seated around it, drawn casino chips in real-looking stacks and patterned card backs
- ✅ Cards dealt from the middle, community cards turning over, bets sliding into the pot and the pot sliding to the winner
- ✅ Training aids: your chance of winning against the opponents still in the hand, and the share you need to make a call worthwhile
- ✅ Stats: hands played, hands won, biggest pot and best hand
- ✅ Your table is saved and restored when you reopen the app
- ✅ No time limit on your turn; relaxed (1.5 s) or fast (0.6 s) opponents
- ✅ Half-pot, pot and all-in shortcuts, with a slider for any legal raise
- ✅ Your current hand (pair, two pair, flush…) shown from the flop onwards
- ✅ Haptic turn alert on iPhone and Reduce Motion support
- ✅ VoiceOver names for every card in Portuguese and English
- ✅ Runtime language switch: Português (PT-PT) and English
- ✅ Dark mode, Light mode and System mode
- ✅ Colour identity taken from [ividi.dev](https://ividi.dev/): amber, burnt yellow and near-black

**Virtual chips only.** No deposits, withdrawals, paid chips or cash prizes.

## 🛠️ Tech Stack

| Category | Technology |
|----------|------------|
| Language | Swift 5.9 |
| UI | SwiftUI |
| Platforms | iOS 17+, iPadOS 17+, macOS 14+ |
| Game engine | Swift, on the device (`iVidiPoker/Core/PokerEngine.swift`) |
| Persistence | UserDefaults (the current table and your stats) |
| Project | XcodeGen |
| Tests | Native Swift engine checks, GitHub Actions |

## 🚀 Quick Start

### Prerequisites

- macOS with Xcode 15+

### Installation

```bash
git clone https://github.com/VidiPT89/iVidiPoker.git
cd iVidiPoker
open iVidiPoker.xcodeproj
```

Select `iVidiPoker-iOS` or `iVidiPoker-macOS` and build (`⌘R`). Choose your signing team when running on a physical device.

> The Xcode project is generated with [XcodeGen](https://github.com/yonaskolb/XcodeGen) from `project.yml`. If you add or move Swift files, regenerate it with `xcodegen generate`.

## 📖 Usage

1. Choose how many computer opponents you want (1 to 5) and take a seat
2. Tap **Deal cards**; blinds are 10 and 20 chips and everyone starts with 2,000
3. On your turn, choose **Fold**, **Check**/**Call** or **Bet**/**Raise**; ½ pot, Pot and All-in pick an amount before you confirm
4. After the showdown, deal the next hand or leave the table
5. An empty stack can take another 2,000 virtual chips

Language, appearance, winning chances, the opponents' pace and your stats are in Settings. The **?** button explains hand rankings and the flow of a hand.

Up to version 1.0.0 the game ran on a server with accounts and private online tables; that version is in the Git history.

## 🧪 Testing

```bash
scripts/check-native.sh
xcodebuild -project iVidiPoker.xcodeproj -scheme iVidiPoker-macOS \
  -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO build
xcodebuild -project iVidiPoker.xcodeproj -scheme iVidiPoker-iOS \
  -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
```

`check-native.sh` runs the engine checks, including every one of the 2,598,960 five-card hands. See [Validation](docs/VALIDATION.md) for what is covered.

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
