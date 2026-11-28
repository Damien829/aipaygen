# Crystal Heist

Buy glowing crystals, guard your base, and steal everyone else's.

**Status (2026-11-28):** all code is written. Selene finds no errors and `rojo build` succeeds. **It has never been
played.** Expect a few small fixes after the first playtest.

- Branch: `crystal-heist` (repo `Damien829/aipaygen`)
- Folder: `roblox/crystal-heist/`
- The old game, Crystal Pets, is untouched in `roblox/crystal-pets/`.

---

## How the game plays
1. **Buy.** Crystals ride the market belt in the hub. Hold **E** to buy one, and it lands on a pad in your base.
   Rarer crystals earn more, and Gold, Diamond and Rainbow crystals earn 2x, 3x and 5x.
2. **Earn.** Every crystal adds coins to your base each second. Step on the green **COLLECT** plate to bank them.
   Crystals keep earning at half speed for up to 2 hours while you're offline.
3. **Steal.** Walk into someone else's base and hold **E** on a crystal. You carry it over your head, glow red,
   move slower, and a green beam points home. Reach your base to keep it.
4. **Bonk.** Everyone has a **Bonk Bat**. Click to knock a thief down, and they drop the crystal, which flies home.
5. **Lock.** The **LOCK BASE** button keeps everyone out for 30 seconds, then recharges for 60.
6. **Events** happen every 5 minutes. A **Meteor Shower** drops free rare crystals in the hub, which everyone races
   for. **Golden Hour** makes every market crystal Gold. **Lucky Market** makes rare crystals 3x more common.
7. **Grow.** Buy more pads in the **Base** panel (4 to start, 12 max). **Rebirth** resets your coins and crystals
   for a permanent +50% income and an extra starting pad.

---

## Playtest it (about 15 minutes)

### 1. Start syncing
Open PowerShell in this folder, then run:

```powershell
cd $HOME\Documents\aipaygen\roblox\crystal-heist
```

```powershell
..\crystal-pets\rojo.exe serve
```

If Crystal Pets' `rojo serve` is still running, stop it first (click its window and press **Ctrl+C**).

### 2. Make a new place
1. In Studio: **File > New > Baseplate**.
2. **File > Save to Roblox**, and name it "Crystal Heist".
3. **Home > Game Settings > Security**: turn on **Enable Studio Access to API Services**, then **Save**.
4. **Plugins > Rojo > Connect**.

Before you publish, set the server size to **8** players, because there are 8 bases. Go to the Creator Dashboard,
open the experience, then **Places > Configure Place > Server Size**.

### 3. Play with 2 players (stealing needs two!)
1. Click the **Test** tab.
2. Set **Clients and Servers** to **2 Players**, then click **Start**. Three windows open: a server and two players.
3. Arrange the player windows side by side.

### 4. Checklist (tell Claude about anything that fails)
- [ ] The map appears: a stone hub with a moving belt and 8 walled bases in a ring. Each player spawns in their own base, which has their name over the gate.
- [ ] The "How to play" panel opens on first join.
- [ ] Crystals ride the belt with a name, rarity, income and price. Holding **E** buys one, and it appears on a pad in your base.
- [ ] The base sign shows "+N/s", and the COLLECT plate's number goes up. Stepping on it adds coins.
- [ ] Player 2 walks into Player 1's base, holds **E** on a crystal, and carries it home. A red glow and a green beam appear. Player 1 sees a red flashing **THIEF!** alert.
- [ ] Reaching home shows **SECURED!**, the crystal appears on a pad, and the feed says who stole what.
- [ ] Bonk a thief with the bat. They get knocked back, and the crystal goes back to its owner.
- [ ] **LOCK BASE**: the red laser appears, and the other player gets pushed out of your base.
- [ ] **Base** panel: buying a pad lights up a new pad.
- [ ] Hold **E** on your own crystal to sell it for half its price.
- [ ] After about 2 minutes, an event banner appears. During a Meteor Shower, grab a falling crystal and carry it home.
- [ ] Stop, then Play again: coins and crystals are still there.
- [ ] **View > Output** shows no red errors. Copy any red text to Claude.

---

## Monetization (needs your Roblox account)
Go to https://create.roblox.com/dashboard/creations, open the experience, then **Monetization**. Paste each ID
into `src/shared/Config.luau`. Anything left at `0` is inactive, and the shop just shows a reminder.

| What | Config key | Suggested price |
|---|---|---|
| Game pass | `GamePasses.DoubleIncome` | 299 R$ |
| Game pass | `GamePasses.FastHands` | 249 R$ |
| Game pass | `GamePasses.LongLock` | 199 R$ |
| Game pass | `GamePasses.ExtraPads` | 249 R$ |
| Game pass | `GamePasses.VIP` | 399 R$ |
| Developer product | `Products.StarterPack` | 99 R$ |
| Developer product | `Products.InstantLock` | 25 R$ |
| Developer product | `Products.CoinsSmall` | 49 R$ |
| Developer product | `Products.CoinsMedium` | 199 R$ |
| Developer product | `Products.CoinsLarge` | 799 R$ |
| Developer product | `Products.Boost` | 79 R$ |
| Subscription | `Subscription.Id` (a string like `EXS-...`) | 199 R$/month |

**Instant Lock** is the impulse buy. It's offered the moment someone starts robbing you while your lock is
recharging.

---

## Files
| File | What it does |
|---|---|
| `src/shared/Config.luau` | All balance: crystals, prices, mutations, events, passes and products |
| `src/server/World.luau` | Builds the map: hub, belt and the 8 bases |
| `src/server/Plots.luau` | Bases: crystals on pads, vault, collect plate, lock |
| `src/server/Heist.luau` | Stealing, carrying, securing, selling, meteor crystals |
| `src/server/Combat.luau` | The Bonk Bat |
| `src/server/Market.luau` | The market belt |
| `src/server/Events.luau` | Meteor Shower, Golden Hour, Lucky Market |
| `src/server/Economy.luau` | Coins, multipliers, pads, rebirth, daily reward, offers |
| `src/server/DataService.luau` | Saving (session-locked, same design as Crystal Pets) |
| `src/client/UI.client.luau` | All on-screen UI |
| `src/client/Effects.client.luau` | Spinning/rainbow crystals, knockback, the beam home |

## Known limits and ideas for next
- Crystals are glowing blocks. Real 3D models would look much better.
- There's no music, and the sounds are Roblox's built-in basics.
- The bat swing is just a quick flick of the grip, with no real animation.
- Balance numbers are first guesses. Tune them in `Config.luau` after watching players.
- **Next ideas:** guard pets that patrol your base, traps (a banana peel or laser grid), trading, a weekly
  leaderboard of top thieves, more events (Blackout: all locks off for 30 seconds), and seasonal crystals.
