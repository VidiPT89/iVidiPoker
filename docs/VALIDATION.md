# Validation

## Automated checks

| Check | Command | Result |
|---|---|---|
| Engine, computer opponents, winning chances, stats and saved tables | `scripts/check-native.sh` | About 37,900 passing (some run over random deals, so the count varies slightly) |
| macOS and iOS builds | `xcodebuild … build` (see README) | Passing, no Swift warnings |

The same checks run on every push through GitHub Actions.

### Engine

Every five-card hand (2,598,960) with the textbook count in each of the nine categories, ace-low straights, kickers, best five of seven cards, unique shuffled decks, heads-up blind positions and order of play, the big-blind option, minimum raises, short all-ins that do not reopen raising, no raising into players who are all-in, all-in runouts (and the board size they started from), main and side pots, uncalled bets returned separately, split pots with odd chips going first to the left of the dealer, folds that win without showing cards, the action log, each player's own hand category, rebuys, and rejected moves (out of turn, stale, illegal check, undersized raise). 1,500 complete hands between computer players, with 2 to 6 seats, keep every chip during and after each hand.

The Swift engine is a port of the earlier JavaScript server; its hand evaluator matched the server's on 30,000 random hands.

### Computer opponents

The strategy only receives the same private view a player sees: changing the other player's cards and the remaining deck does not change its decision. Premium hands raise, weak hands fold expensive calls but never fold a free check, strong boards are played and missed boards checked, closed betting and short all-in limits are respected, a shared royal flush is never folded and weak kickers on shared trips are not overvalued. The fast pace moves early, and only then.

### Winning chances and stats

Aces win about 85% and seven-deuce about 35% heads-up, a royal flush always wins and a royal flush on the board splits. Stats count each hand once, at the showdown, and survive a restart. Tables saved by earlier versions still open.

## Manual checks

- Six-player layouts on iPhone, iPad and Mac, VoiceOver and large text sizes.
- Animations with Reduce Motion on and off.
- Motion recorded in the simulator with a Debug build launched with `-autoplay allin` or `-autoplay call` (and `-opponents 1…5`), which plays for you: cards dealt one at a time from the left of the dealer, your cards turning over, bets sliding to the pot, the dealer button moving, an all-in board dealt one street at a time before the result shows, the pot sliding to the winner, and a table that keeps its size while the controls change.
