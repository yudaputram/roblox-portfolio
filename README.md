# Coin Simulator (Roblox, Luau, Rojo)

A small coin-collecting game built over fourteen days as a learning project and portfolio piece. Players pick up coins, spend them in a shop, hatch pets that raise what each coin pays, fight with a sword (three-hit combo, block, knockback), take on a boss, and compete in timed rounds. The server decides every coin, purchase, egg roll, hit, and round result; the client only shows state and sends requests.

Status: runs in Roblox Studio (Play solo, and combat and pets with two test clients). Saving was tested against the real Roblox DataStore from Studio in a private experience, not with live players. Robux purchases have never run against Roblox's live services. See [Known gaps](#known-gaps).

## Features

| Feature | How it works | Lesson |
|---|---|---|
| Coins | Five gold discs tagged `Koin`. Touching one pays 1 coin, hides it, and brings it back after 8 seconds. Any part tagged `Koin` in Studio becomes a coin. | [Day 1](docs/hari-01.md), [9](docs/hari-09.md), [10](docs/hari-10.md) |
| Shop | Three items at 5, 15 and 50 coins. The client sends an item id; the server looks up the price, checks the balance and ownership, and replies to that player only. | [Day 2](docs/hari-02.md), [3](docs/hari-03.md) |
| Bought items | Speed Boots (walk speed 16 to 24), Jump Coil (jumps twice as high) and a cosmetic Gold Crown. The server attaches them after a purchase, after the data loads and after a respawn. A kiosk near the spawn shows the items and opens the shop. | [Day 12](docs/hari-12.md) |
| Pets | A 10-coin egg with four pets: 50%, 30%, 15% and 5%. The odds are on the panel before you buy. One pet can be equipped; it multiplies coin pickups by 2 to 6. A duplicate gives 5 coins back. | [Day 14](docs/hari-14.md) |
| Pet follow | Every client draws the pets of all players from an attribute the server sets. Pets walk or hover behind their owner, hide on death and return after a respawn. | [Day 14](docs/hari-14.md) |
| Saving | Coins, inventory, pets and purchase receipts saved per `UserId` with a session lock, retries, autosave and a save on shutdown. Coins, items and the equipped pet came back in a second play session from the real DataStore (Studio, private experience). | [Day 4](docs/hari-04.md), [12](docs/hari-12.md), [14](docs/hari-14.md) |
| Shop and HUD UI | Built from a client script, with a 3D preview per item. Mouse, touch, keyboard (B) and gamepad (Y); touch and gamepad were tested with simulated input only. Layout checked in six Device Simulator presets, from a 359 px wide phone to a 1080p console. | [Day 5](docs/hari-05.md), [12](docs/hari-12.md) |
| Monetization | "2x Coins" game pass and "+100 Coins" developer product. Receipts are idempotent. IDs are 0: no pass or product has been created. | [Day 6](docs/hari-06.md) |
| Rounds | Intermission 15 s, Round 45 s, Result 6 s. Coins collected during a round count as score; the top collectors get +10. Round state reaches clients through attributes, not remotes. | [Day 7](docs/hari-07.md) |
| Sword | Three-hit combo: 25, 25, then 40 damage with a launch. The server counts the combo from hits that landed, and checks range, cooldown, target and whether the sword is equipped. A kill pays 5 coins. | [Day 8](docs/hari-08.md), [11](docs/hari-11.md) |
| Block | Hold F, L2 or an on-screen button (keyboard tested; gamepad and touch hardware not). Stops damage and knockback from a 120 degree cone in front. No attacking while blocking. | [Day 11](docs/hari-11.md) |
| Training dummies | One stands still for combo practice, one attacks so blocking can be tried alone. Both respawn after 5 seconds. | [Day 11](docs/hari-11.md) |
| Combat visuals | A different swing per combo step, damage numbers, a block marker. The sword, dummies and arena are low-poly meshes generated in Blender by a script in this repo. | [Day 11](docs/hari-11.md) |
| Boss fight | The Bellwarden has three attacks, each with a ground warning before it lands: gold can be blocked, red has to be dodged. Hits and blocks drain its stance; at zero it is staggered for 6 seconds. | [Day 13](docs/hari-13.md) |
| Execute cutscene | Within 12 studs of a staggered boss, an EXECUTE button starts an 8-second finisher with its own camera path, sky and synchronized animation. It can be skipped, pays 25 coins, and gives back controls, camera and sky when it ends. | [Day 13](docs/hari-13.md) |
| Lock-on | R or D-pad up keeps the camera on a target. It only affects the camera and which target the client proposes. | [Day 13](docs/hari-13.md) |
| Anti-exploit pass | One per-player rate limiter shared by the shop, pet, sword and boss remotes, per-player state cleared on leave, respawn-safe client connections. | [Day 9](docs/hari-09.md) |

## Architecture

Rojo maps four folders into the place (`default.project.json`):

```text
src/server  -> ServerScriptService.Server            (init.server.luau wires the modules below)
src/shared  -> ReplicatedStorage.Shared              (Config.luau, read by both sides)
src/client  -> StarterPlayer.StarterPlayerScripts.Client
src/assets  -> ServerStorage.Assets                  (mesh data written by tools/blender/aset.py)
```

| Module | Side | Responsibility |
|---|---|---|
| `Config` | shared | Every tunable number: prices, rewards, cooldowns, round lengths, rate limits, product IDs. Frozen. |
| `PlayerData` | server | Session per player: load, save, session lock, `addCoins`, `purchase`, `buyPet`, `equipPet`. The only place coins and ownership change. |
| `Store` | server | DataStore wrapper with an `UpdateAsync`-style interface, plus an in-memory backend for tests. |
| `Inventory` | server | Owned items as a plain set that can be saved as is. |
| `StatsMirror` | server | Copies server data into `leaderstats`, the `Inventory` and `Pets` folders, and the `EquippedPet` attribute for display. Never read for decisions. |
| `Shop` | server | `BuyItem` remote: rate limit, then validation, then `PlayerData:purchase`. |
| `Equipment` | server | Attaches owned items to the character and applies their `Humanoid` values. Reads `PlayerData` only. |
| `ShopDisplay` | server | Builds the kiosk, its prompt, and the item models used for UI previews. Decoration only. |
| `Pets` | server | `HatchEgg` and `EquipPet` remotes: rate limit, validation, the egg roll, and the coin multiplier of the equipped pet. |
| `PetDisplay` | server | Builds the egg nest, its prompt, and the pet models that clients copy. Decoration only. |
| `CoinPickup` | server | Binds every `Koin`-tagged part, pays through `PlayerData`, hides and respawns coins. |
| `Rounds` | server | Round state machine; writes phase, end time and winners as attributes. |
| `Combat` | server | Gives the sword, validates `Attack` and `Block` requests, counts the combo, applies damage and knockback. Can lock a character so it neither deals nor takes damage. |
| `Boss` | server | Boss state machine: attacks, stance, stagger, EXECUTE, cutscene clock, reward. State reaches clients as attributes. |
| `Dummies` | server | Spawns the training dummies. The attacking one hits through the same `Combat:strike` as players. |
| `Visuals`, `Arena` | server | Build meshes from `src/assets` with `EditableMesh` at startup, so no asset is uploaded. Decoration only. |
| `Monetization` | server | `ProcessReceipt` and game pass ownership, with injectable Roblox calls. |
| `RateLimit` | server | Token bucket per player, shared by `Shop`, `Pets`, `Combat` and `Boss`. |
| `init.client` | client | Reads the mirrored data, sends buy requests, shows replies. |
| `Kit` | client | Colors, buttons and the modal panel shared by the shop and pet UI. |
| `ShopView`, `RoundStatus` | client | Draw the HUD and shop from a view state; no data access, no remotes. |
| `PetMenu`, `PetView`, `HatchScene` | client | Pet panel: requests and focus, drawing, and the hatch animation. |
| `PetFollow` | client | Moves every player's pet on this client. |
| `Sword` | client | On swing, proposes the nearest target to the server. Sends block press and release. |
| `Controls` | client | Binds one action to keyboard, gamepad and a touch button through the Input Action System. |
| `LockOn` | client | Picks a target and turns the camera toward it. |
| `CombatFx` | client | Draws swings, damage numbers and block markers from server events. |
| `BossHud` | client | Boss health and stance bars, and the EXECUTE button. |
| `BossFx`, `Cutscene` | client | Attack warnings, boss animation, and the finisher's camera, sky and sound. |

`tests/` holds the shop, pet, combat and boss test suites. `tests.project.json` builds the game plus that folder; the normal build does not include it.

`src/shared/Hello.luau` is left over from the project template and nothing requires it.

A purchase travels: shop button, `BuyItem:FireServer(itemId)`, `RateLimit`, `Shop` checks, `PlayerData:purchase`, `StatsMirror` updates `leaderstats` and `Equipment` attaches the item, replication shows the new value, `BuyResult` tells the buyer what happened.

Modules take their dependencies (data store, clock, dice, Roblox services) as arguments, so each one can be tested with fakes in an unpublished place.

## Security decisions

Each decision has a test that tries to break it. Results are in section 5 of the linked lesson.

| Decision | Test that tries to break it |
|---|---|
| Remotes carry intent only (item id, sword target), never a price, amount or damage. | Ten malformed calls, sent 1.1 s apart so each one passes the rate limit, including `nil`, `NaN`, a table, an Instance, a 10,000-character string, an unknown item, and `BuyItem("GoldCrown", 0)` with a fake price of 0: one reply, `NotEnoughCoins`, for the only real item id. ([Day 10](docs/hari-10.md), [12](docs/hari-12.md)) |
| `leaderstats` is a mirror. Decisions read `PlayerData`. | The client sets its own coins to 999: purchase refused. The server overwrites the mirror with 999: purchase still refused, and the next pickup restores the real value. ([Day 10](docs/hari-10.md)) |
| Rate limit runs before any validation. | 200 `BuyItem` requests at once: 5 replies, all refused. 51 `Attack` requests: 2 hits. ([Day 9](docs/hari-09.md), [12](docs/hari-12.md)) |
| A purchase never yields between the balance check and the payment. | Two requests for the same item while a save is running: `Ok`, then `AlreadyOwned`, paid once. A version with a yield there buys twice and fails the suite. ([Day 12](docs/hari-12.md)) |
| Items are attached by the server from saved data. There is no remote for it. | A mutant that skips the ownership record or the load fails the suite. ([Day 12](docs/hari-12.md)) |
| The server rolls the egg and charges for it in one step, then tells the client. | Two requests at once with coins for one egg while a save is running: `Ok`, then `NotEnoughCoins`. A fake price and a chosen pet sent along are ignored. A version that yields before paying fails the suite. ([Day 14](docs/hari-14.md)) |
| Only a hatched pet can be equipped, and the bonus reads saved data. | The client asks for a Bell Owl it never hatched and edits its own `EquippedPet` attribute: the server still has the old pet and the old bonus. ([Day 14](docs/hari-14.md)) |
| The odds shown are the odds used. | Both read `Config.Eggs`. All 100 possible rolls give exactly 50, 30, 15 and 5; 100,000 random rolls stay within one percentage point. ([Day 14](docs/hari-14.md)) |
| Sword hits are measured from server positions: range 9 studs, 0.6 s cooldown, allowlisted targets. | 300 `Attack` requests at once from 24 studs: no damage. From 5 studs: one hit. ([Day 8](docs/hari-08.md), [11](docs/hari-11.md)) |
| The combo step is counted on the server from hits that landed. | The client sends step 3 and 9999 damage 300 times: one hit for 25. Two swings into the air, then a hit: still 25. ([Day 11](docs/hari-11.md)) |
| Block state lives on the server and is read when the hit arrives. | The client sets its own `Blocking` attribute: it still takes damage. Attacking while blocking: refused. Blocking with the back turned: 25 damage. ([Day 11](docs/hari-11.md)) |
| EXECUTE carries no arguments. The server checks boss state, range, weapon and health. | 200 requests with junk arguments while the boss still has stance: refused, boss at full health, 0 coins. Requests from 20 studs on a staggered boss (range 12): refused. ([Day 13](docs/hari-13.md)) |
| One execution at a time. The immunity it grants is released on every exit. | Two players ask at once: the second gets `Busy`. Finish, skip, death, respawn and leaving are each tested; mutants that keep the lock or the anchor fail the suite. ([Day 13](docs/hari-13.md)) |
| The server times the finishing blow and the end of the cutscene. | A client that never answers: the boss still falls and returns. Only the executing player can skip, once, and the reward is still paid once. ([Day 13](docs/hari-13.md)) |
| A collected coin is tracked in a server table, not by `CanTouch`. | The client re-enables a hidden coin on its side, then moves its own character in and out of it 10 times in 6 seconds: no coins. ([Day 10](docs/hari-10.md)) |
| Tags set by the client are ignored. | The client tags the Baseplate as a coin: nothing pays. ([Day 9](docs/hari-09.md)) |
| A failed load never saves defaults over real data, and never kicks the player. | 47 checks against a fake store: lock held by another server, lease expiry, retries, permanent errors. In Studio the player plays offline with a notice. ([Day 4](docs/hari-04.md)) |
| Developer product grants are idempotent. | The same `PurchaseId` delivered twice pays once; the receipt is saved before `PurchaseGranted` is returned. Fake receipts only. ([Day 6](docs/hari-06.md)) |

## Known gaps

- Teleport: character position is owned by the client. A modified client can move next to a target and land a hit about one second later (measured on Day 8). There is no server-side movement check yet; the options and why it was deferred are in [Day 9](docs/hari-09.md).
- Walk speed and jumps are simulated by the owning client, so a modified client can move as if it had Speed Boots without buying them. Coins and owned items are not affected.
- Facing and knockback run on the victim's client, as for any Roblox character. A modified client can always face its attacker while blocking, or delete the knockback constraint. Damage and rewards are not affected.
- The same applies to EXECUTE: a modified client can move next to a staggered boss and finish it. It still pays 25 coins once.
- The boss has not been fought by two real clients at once. The second player in its tests is a real character with a fake player object, and the check that another player's execution leaves your camera alone was simulated on one client.
- The boss and cutscene were not tested under real latency, or with gamepad and touch hardware. Boss sounds are Roblox built-in files and were heard in Studio only.
- The boss can be farmed for at most about 1.5 coins per second (8 hits plus the 12-second return, for 25 coins).
- The server does not check walls between attacker and target.
- A swing is drawn after the server accepts it, so it starts one round trip late. Not measured under real latency.
- Killing both dummies in turn can pay up to about 1.5 coins per second, more than coin pickups without the 2x pass or a pet (1 per second).
- In a published game the meshes need the "Allow Mesh / Image APIs" setting. Without it, combat and the boss run with plain parts and no arena, and the shop runs without previews. The setting is on in the private test experience, where the meshes were seen from Studio only.
- Coin touches have no distance check, so a modified client could report touches from far away. Day 9, exercise 3 adds one.
- A player standing inside a coin is paid each time it reappears (once per 8 seconds).
- The real DataStore was tested with one player in Studio, in a private experience. Session lock conflicts between two servers, outages, failed pet saves and retries were tested with a fake store only.
- Eggs have no PolicyService check. They cost coins, and no coins are sold for Robux today (product IDs are 0). Before turning on the "+100 Coins" product, `Pets:hatch` must refuse players in regions that restrict paid random items.
- Eggs can be bought from the panel anywhere, not only at the nest. This is intended, so there is no distance check.
- Each client places pets itself, so a pet can stand in a slightly different spot on each screen. The cost of drawing many pets was not measured; two players is the most that was tested.
- The pet UI was tested with the Device Simulator and simulated input, not on a phone or with a gamepad.
- Studio prints "Infinite yield possible" warnings at startup while the client waits for models the server builds. They still arrive. Why the wait passes 5 seconds in Studio is not known.
- Bought items are always on. There is no way to take one off.
- Game pass and developer product code has only run against fakes. Product and pass IDs are 0.
- `Config.Round.MinPlayers` is 1 so a round can be tested alone. Raise it to 2 before publishing.
- PvP and pets were tested live with two clients on one machine. Two players on one coin was tested with fake players only. Nothing has been tested with more than two players.

## Running it

Requirements: Roblox Studio with the [Rojo plugin](https://rojo.space/docs/v7/getting-started/installation/), and [Rokit](https://github.com/rojo-rbx/rokit).

```bash
rokit install        # rojo 7.7.1, selene 0.32.0, StyLua 2.6.0 from rokit.toml
rojo serve           # serves default.project.json on port 34872
```

In Studio, open a new Baseplate place, connect the Rojo plugin, then press Play. The server script creates the coins, remotes, kiosk, egg nest, sword, dummies, boss and both arenas. To get a place file instead:

```bash
rojo build -o coin-simulator.rbxlx
```

The Day 11 to 14 tests ran on built files opened in Studio. Days 1 to 10 were tested through `rojo serve` in a Baseplate place.

To run the tests, build the test place, open it, press Play, and run the other lines in the server command bar:

```text
rojo build tests.project.json -o tests.rbxl
require(game.ServerStorage.Tests.shop)()
require(game.ServerStorage.Tests.pet)()
require(game.ServerStorage.Tests.combat)()
require(game.ServerStorage.Tests.boss)()
```

To regenerate the meshes (Blender 5.3):

```bash
blender -b --factory-startup -P tools/blender/aset.py -- <output folder>
```

Checks run before every commit:

```bash
selene src tests           # 0 errors, 0 warnings
stylua --check src tests
```

## How it was tested

- Unit tests ran inside Studio during Play through the Roblox Studio MCP server, against fresh module instances with a fake data store, a fake clock and fake players. From Day 6 on, suites were also run against deliberately broken versions of the code (mutants) to check that some test fails.
- Live tests used the real Studio test player: UI clicks, remote spam, malformed arguments, client-side tampering, respawns.
- On Day 10 every suite ran again in one Play session after the last code change: Day 3 36/36, Day 4 47/47, Day 5 55/55, Day 6 34/34, Day 7 19/19, Day 8 14/14, Day 9 12/12, Day 10 7/7 plus 2/2 timed. All 26 mutants from Days 7 to 10 were caught.
- Day 11 replaced the Day 8 suite: 90 of 90 checks passed and 19 of 19 mutants were caught. PvP ran with a real server and two real clients through `StudioTestService`: combo, knockback, block, and one 5-coin reward per kill. The suites for Days 3 to 7, 9 and 10 were not run again, because the modules they cover did not change.
- Day 12 added `tests/shop.luau`: 85 of 85 checks passed and 18 of 18 mutants were caught. The Day 11 combat suite ran again (90 of 90), because the sword and dummies use the changed mesh code.
- Day 12 also ran the real DataStore from Studio in a private experience: buy two items, stop, read the raw record, start a new session. Both items and the 16 coins came back, the session lock was taken and released, and fake prices, edited coins and 200 requests at once were all refused.
- Day 13 added `tests/boss.luau`: 173 of 173 checks passed and all 35 deliberately broken versions were caught. The shop (85 of 85) and combat (90 of 90) suites ran again in the same Play session, after the last code change.
- Day 14 added `tests/pet.luau`: 213 of 213 checks passed and 21 of 21 mutants were caught. The shop (85 of 85), combat (90 of 90) and boss (173 of 173) suites ran again in the same Play session, after the last code change.
- Day 14 also ran the real DataStore from Studio: a record from before pets existed loaded with its coins and items intact, then a hatched and equipped pet came back in a new session. Two real clients saw each other's pets, before and after a respawn.
- The shop, pet, combat and boss suites are in `tests/`. The suites for Days 3 to 10 were run from outside this repository and are not committed. Each lesson lists its tests, mutants, and live results in section 5.

## Documentation

The lessons are in Indonesian, one per day: [docs/README.md](docs/README.md). Also: a [security review checklist](docs/keamanan-checklist.md), a [demo video script](docs/rekam-demo.md), a [combat video script](docs/rekam-demo-combat.md), a [shop video script](docs/rekam-demo-toko.md), a [boss video script](docs/rekam-demo-boss.md), and a [pet video script](docs/rekam-demo-pet.md).
