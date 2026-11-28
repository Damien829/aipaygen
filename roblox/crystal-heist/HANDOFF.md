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
5. In the **Explorer** panel, click **Workspace**. In **Properties**, make sure **StreamingEnabled** is unchecked.
   Rojo should set this for you. The minimap and the beam home need the whole map loaded.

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
- [ ] The shop plaza: 8 glowing stalls around the hub. Walk up to a pedestal and press **E**. Coin-priced styles buy or equip, and Robux items show a reminder until their Id is set.
- [ ] In your base: the **+1 PAD** button buys a pad and the red **LOCK** post locks the base. A 🎁 gift appears after 5 minutes.
- [ ] Try to buy something you can't afford. With a Cash Pack Id set, the green "You're missing X cash" pop-up appears.
- [ ] A new player's base shows a blue shield bubble and "NEW PLAYER SHIELD", and can't be robbed.
- [ ] Launch pads fling you toward a base, and speed strips make you faster for a few seconds.
- [ ] Climb the Sky Tower and claim the chest. Spin the Lucky Wheel. Grab a green cash shard.
- [ ] The **Quests** menu shows 3 quests, and the progress goes up as you play.
- [ ] The minimap (top right) shows your base as "YOU". A thief carrying a crystal shows as a red dot.
- [ ] The **Go home** button teleports you to your base, but not while you're carrying a crystal.
- [ ] **Style** menu: buy the Candy Bat with coins (15K), equip it, and the bat changes color. Try a base theme and a trail too.
- [ ] Your name tag shows your title and steal count, and other players can see it.
- [ ] **Shop**: the Featured, Passes and Coins tabs all open.
- [ ] Stop, then Play again: coins, crystals and styles are still there.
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
| Developer product | `Products.GalaxyBundle` | 499 R$ |
| Developer product | `Products.ServerLuck` | 149 R$ |
| Developer product | `Products.InstantLock` | 25 R$ |
| Developer product | `Products.Boost` | 79 R$ |
| Developer product | `Products.Cash1` (Pocket Cash, 1K) | 25 R$ |
| Developer product | `Products.Cash2` (Cash Stack, 5K) | 79 R$ |
| Developer product | `Products.Cash3` (Cash Bag, 25K) | 199 R$ |
| Developer product | `Products.Cash4` (Cash Briefcase, 75K) | 449 R$ |
| Developer product | `Products.Cash5` (Cash Safe, 250K) | 999 R$ |
| Developer product | `Products.Cash6` (Cash Vault, 750K) | 1999 R$ |
| Developer product | `Products.BeltRare` | 19 R$ |
| Developer product | `Products.BeltEpic` | 49 R$ |
| Developer product | `Products.BeltLegendary` | 129 R$ |
| Developer product | `Products.BeltMythic` | 349 R$ |
| Developer product | `Products.BeltSecret` | 899 R$ |
| Developer product | `Styles.Bat.Items.Gold` | 99 R$ |
| Developer product | `Styles.Bat.Items.Neon` | 149 R$ |
| Developer product | `Styles.Bat.Items.Galaxy` | 249 R$ |
| Developer product | `Styles.Theme.Items.Lava` | 199 R$ |
| Developer product | `Styles.Theme.Items.Galaxy` | 299 R$ |
| Developer product | `Styles.Trail.Items.Rainbow` | 149 R$ |
| Developer product | `Styles.Trail.Items.Galaxy` | 249 R$ |
| Subscription | `Subscription.Id` (a string like `EXS-...`) | 199 R$/month |

You don't need all of these on day one. Start with the **Starter Pack, Instant Lock, the six Cash Packs,
the Belt products and VIP**, since those sit at the moments players most want to buy. Add the styles next.

### Everything is in the world, not just behind a button
Eight bright stalls ring the hub between the market and the bases. Each item stands on its own glowing
pedestal, and you walk up and press **E** to buy or equip it:
- 💵 **Cash Stand**: the six Cash Packs, as cash stacks that get taller for bigger packs.
- 🏆 **Pass Hall**: the five game passes.
- 🏏 **Bat Rack**: every bat skin.
- 🏰 **Base Themes**: mini models of each base theme.
- ✨ **Trails**: glowing orbs that sparkle in the trail's colors.
- 🍀 **Power-ups**: Server Luck, 2x Income, Galaxy Bundle, Instant Lock.
- 👑 **VIP Lounge**: Starter Pack, Heist Club, Roblox Premium.
- 🌀 **Rebirth & Daily**: the rebirth altar and the free daily chest.

Inside your base there's a gold **+1 PAD** button, a red **LOCK** button by the gate, and a 🎁 **free gift**
every 5 minutes. Only you see your own base's buttons.

### The interactive map (things to do between heists)
- 🚀 **Launch pads** at the hub end of every path fling you toward that base, over the wall too.
- ⚡ **Speed strips** near each gate give +12 speed for 5 seconds. They're great for escaping with a stolen crystal.
- 🏠 **Home portal** in the hub, plus a **Go home** button under the minimap (20 s cooldown, not while carrying).
- 🗼 **Sky Tower**: a 20-step rainbow parkour spiral in the grass between two bases. The chest at the top
  refills every 15 minutes, gives about 2 minutes of income, and has a 25% chance of an Epic crystal.
- 💚 **Cash shards** pop up all over the map every 15 seconds. Run into one to grab it.
- 🎡 **Lucky Wheel** in the hub: a free spin every 20 minutes. The odds are printed right on the wheel, and
  there are no paid spins.
- ✅ **Daily Quests**: three a day (the same for everyone, so friends can do them together), plus a bonus for
  finishing all three.
- 🗺 **Live minimap** (top right): your base, everyone's bases, the tower, players, thieves in red and free
  crystals in gold.

### "You're missing X cash"
When you try to buy something you can't afford, a big green pop-up shows exactly how much you're short and
offers the smallest Cash Pack that covers it. A bar along the bottom shows when the pop-up will close by itself.
The price and offer never change and nothing expires, so the bar is just a visual and it's honest.

### Ratings
Good ratings come from players feeling the game was fair and fun:
- **New-player shield:** a brand-new player's base can't be robbed for their first 5 minutes of play, so nobody
  gets wiped and leaves a 👎 in their first minute.
- **Free gifts** every 5 minutes, a free daily reward and titles you earn, so free players stay too.
- **A friendly "tap 👍" note** after your first successful steal each session, at a happy moment. It gives
  **no reward**, since rewards for ratings break Roblox's rules and get games penalized.
- **Invite friends button:** each friend in the server gives +10% income.

### How the game turns players into payers
Each of these sits at a moment when a player already wants something. None of them uses fake timers, fake
"only 2 left" counts, or paid random boxes. Roblox forbids misleading offers, and most players are kids.

- **Offers at the right moment** (at most one every few minutes):
  - Someone is robbing you and your lock is recharging: **Instant Lock** (25 R$).
  - You can't afford a crystal: the smallest coin pack that covers the exact gap ("You need 1.2K more...").
  - Your base is full and every pad is bought: **+2 Pads**.
  - You got bonked while carrying: **Fast Hands**.
  - You got robbed: **Long Lock**.
  - You just rebirthed: **2x Income**.
  - After 90 seconds: the **Starter Pack**. After 8 minutes: **VIP**, once.
- **Buy it now with Robux:** every Rare-or-better crystal on the belt has an **F** prompt. The crystal is held for
  you while the purchase window is open, so nobody can snipe it. This is the classic Steal-a-Brainrot money maker.
- **Server Luck** doubles rare crystals for the whole server, and the buyer's name is shown to everyone.
  It's good for the server and good for the buyer's status.
- **First coin pack gives double coins.** That's the hardest purchase to get, so it gets the best deal.
- **Honest value badges:** ONE TIME, POPULAR, BEST VALUE, SAVE 37%, and "% more per Robux" worked out from real prices.
- **Showing off:** name tags show a 👑 VIP or 💎 Club badge, a gold name, a title and a steal count. Bats, base
  themes and trails are visible to everyone, and the feed announces new passes and styles. Seeing other players'
  styles is what makes people buy them.
- **Free progress too:** titles are earned by stealing, and some styles cost coins. Free players stay, and a full
  server is what makes paying worth it.
- **Roblox Premium:** Premium members get +10% income, and Roblox pays you for Premium members' playtime.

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
| `src/server/Plaza.luau` | The eight shop stalls in the world |
| `src/server/MapFeatures.luau` | Launch pads, speed strips, home portal, Sky Tower, cash shards, Lucky Wheel |
| `src/server/Quests.luau` | Daily quests |
| `src/server/Cosmetics.luau` | Styles: bat skins, base themes, trails, titles, name tags |
| `src/server/Monetization.luau` | Grants every Robux purchase (receipts are saved and never granted twice) |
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
