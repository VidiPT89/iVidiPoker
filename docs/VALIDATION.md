# Validation

## Automated checks

| Check | Command | Result |
|---|---|---|
| Hand evaluator, duel rules and computer players | `scripts/check-native.sh` | 58,660 checks passing |
| macOS and iOS builds | `xcodebuild … build` (see README) | Passing, no Swift warnings |

The same checks run on every push through GitHub Actions.

### Hand evaluator

Every hand category including the royal flush, ace-low straights (the wheel is the lowest straight and an ace-low straight flush is not royal), no wrap-around straights, kickers, two pair ordering, equal hands tying, best five of seven cards and partial hands. All 2,598,960 five-card hands are evaluated and the count of each category matches the known totals exactly.

### Duel rules

200 seeded duels with 2 to 6 players: the round starts on the flop with a market of one card more than there are players, the board grows by one card per stage, the first pick rotates by round and stage, every player picks exactly once per stage, no card ever appears twice, three markets per round, five rounds per duel, points follow the final hand, the best-hand bonus goes to every tied player, and standings agree with the winners. Out-of-range picks are ignored and a swap replaces exactly the chosen card.

### Computer players

Trips are valued above a pair, flush draws add value only while cards are still to come, every bot move is legal, and over 401 seeded rounds the bot beats a player who never swaps in most of them.

## Manual checks (2026-11-27)

Full rounds played on macOS: market selection, swap preview, keeping cards, bots taking turns, round results and the next round. Layouts checked on iPhone 17 Pro Max, iPad Pro 13-inch and a 1440×900 Mac window, in Portuguese and English.
