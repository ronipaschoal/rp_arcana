# RP Arcana

Companion app for **Magic: The Gathering** games, built with Flutter: life counter, token board, card search, collection and decks. The interface is in Brazilian Portuguese.

> 🚧 **Project in development**
>
> Unofficial fan project, not affiliated with or endorsed by Wizards of the Coast.

## 📱 About the project

The app replaces the paper, dice and token cards on the table. Everything is saved on the device, with no account needed.

**Life**

* 2 to 6 players, with 60 starting life by default, other presets or any typed value
* Panels turned towards each player, on both sides of the device
* Commander damage shown by seat, just like the table, with 21 damage tracked per commander
* Two commanders per player, each with its own damage and casting tax
* Monarch (only one at a time), poison, energy, experience, treasure and storm counters
* Animated dice (D4 to D100) and coin, plus a draw that goes around the players to pick who starts

**Token board**

* Any token from Scryfall, searched in English or by the most common Portuguese names
* Untapped and tapped amounts, total attacking power and "untap all"
* Counters of any type; `+1/+1` and `-1/-1` change power and toughness
* Full screen token, which keeps the display on

**Cards, collection and decks**

* Card search with the [Scryfall syntax](https://scryfall.com/docs/syntax), including the tokens each card creates
* Collection with amounts and filter
* Decks with list import, mana curve and opening hand test with mulligan

## 🖼️ Screenshots

### Life

| Players | Commander damage and counters | Who starts | Dice |
| :-: | :-: | :-: | :-: |
| <img src="docs/images/life.png" width="200" alt="Life totals of four players"> | <img src="docs/images/player_info.png" width="200" alt="Commander damage and counters of a player"> | <img src="docs/images/starting_player.png" width="200" alt="Player picked to start"> | <img src="docs/images/dice.png" width="200" alt="D20 roll"> |

### Tokens

| Board | Full screen | Search |
| :-: | :-: | :-: |
| <img src="docs/images/board.png" width="200" alt="Board with goblin and treasure tokens"> | <img src="docs/images/token_full_screen.png" width="200" alt="Goblin token in full screen"> | <img src="docs/images/token_search.png" width="200" alt="Token search results"> |

### Decks

| Deck and mana curve | Opening hand |
| :-: | :-: |
| <img src="docs/images/deck.png" width="200" alt="Deck list with mana curve"> | <img src="docs/images/opening_hand.png" width="200" alt="Opening hand of seven cards"> |

## 🏗️ Architecture

A small structure, with the game rules kept apart from the interface:

* **Models** (`models.dart`): data and game rules, with no dependency on widgets, so they are easy to test.
* **Store** (`store.dart`): the app state in a single `ChangeNotifier`. Every change goes through `store.update()`, which notifies the screens and saves to the device.
* **Scryfall client** (`scryfall.dart`): the only place that talks to the network.
* **Screens** (`screens/`): only build the interface and listen to the store with `ListenableBuilder`.

## 📂 Project structure

```text
lib/
├── main.dart                     # App, theme and bottom navigation
├── models.dart                   # Cards, tokens, decks, players and game rules
├── store.dart                    # App state and persistence
├── scryfall.dart                 # Scryfall API client
├── widgets.dart                  # Shared widgets (card image, stepper, counters, dialogs)
└── screens/
    ├── life_screen.dart          # Life panels, starting player draw and new game
    ├── player_info.dart          # Commander damage, counters and monarch
    ├── dice_dialog.dart          # Animated dice and coin
    ├── board_screen.dart         # Token board
    ├── token_full_screen.dart    # Token in full screen
    ├── search_screen.dart        # Card and token search
    └── library_screens.dart      # Collection, decks and opening hand
test/
└── app_test.dart                 # Rules, persistence and a walk through the screens
docs/images/                      # README screenshots
```

## 🛠️ Technologies

* **Flutter** and **Dart**
* [`http`](https://pub.dev/packages/http): Scryfall requests
* [`shared_preferences`](https://pub.dev/packages/shared_preferences): local persistence
* [`cached_network_image`](https://pub.dev/packages/cached_network_image): card images kept on the device
* [`wakelock_plus`](https://pub.dev/packages/wakelock_plus): display always on in the full screen token

## 🤖 Artificial Intelligence

The app is developed with [Claude Code](https://claude.com/claude-code). The project rules and conventions it follows are in [`CLAUDE.md`](CLAUDE.md).

## 🚀 Getting started

### Prerequisites

* Flutter 3.44 or later (Dart 3.12)
* Android 7.0 (API 24) or later to run on Android
* A Mac with Xcode to build for iOS

### Running the project

```bash
git clone https://github.com/Roni-Paschoal/rp_arcana.git
cd rp_arcana
flutter pub get
flutter run              # connected device
flutter run -d chrome    # browser
```

### Building the APK

```bash
flutter build apk --release
```

The release build is still signed with the debug key, so it is not ready for the Play Store.

## 🧪 Tests

```bash
flutter analyze
flutter test
```

The tests cover the game rules, reading data saved by older versions, and a walk through the screens at 360x720. They do not use the network.

## 🌐 API and data

Card data and images come from the public [Scryfall API](https://scryfall.com/docs/api), with no key required. Requests are queued 500 ms apart to respect its rate limits.

Life totals, tokens, collection and decks stay only on the device. Searching, and images not seen yet, need internet; the rest works offline.

## 🗺️ Roadmap

* [x] Life counter with commander damage and counters
* [x] Token board with full screen mode
* [x] Card search, collection and decks
* [x] Dice, coin and starting player draw
* [x] Monarch and two commanders
* [ ] Card art as the player panel background
* [ ] App icon
* [ ] Release signing
* [ ] CI/CD

## 📌 Status

**In development 🚧**

## ⚖️ Legal

RP Arcana is unofficial Fan Content permitted under the [Fan Content Policy](https://company.wizards.com/en/legal/fancontentpolicy). Not approved/endorsed by Wizards. Portions of the materials used are property of Wizards of the Coast. ©Wizards of the Coast LLC.

Scryfall is not affiliated with this project.

---

## 👨‍💻 Author

**Roni Paschoal**

Software Developer with experience building applications using Flutter and other software development technologies.

[GitHub](https://github.com/ronipaschoal)

[LinkedIn](https://www.linkedin.com/in/roni-paschoal/)
