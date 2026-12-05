# SMASH

Build your fighter from parts, then smash everyone off the stage.

**Status (2026-11-28):** all code is written. Selene finds no errors and `rojo build` succeeds. An independent code
review was done and its real bugs were fixed. **It has never been played.** Expect a few small fixes after the first
playtest.

- Branch: `claude/faceoff-game-c4cfdb` (repo `Damien829/aipaygen`)
- Folder: `roblox/faceoff/`
- **Live game:** https://www.roblox.com/games/72301916164798/SMASH (Public, audience: ages 16+ and trusted friends until the under-16 steps are done)
  - Place ID: `72301916164798`
  - Universe ID: `10780309214`
  - Ignore the hidden duplicate "SMASH copy - ignore" (universe `10780346135`, place `137447680103876`). Publish with File > Publish As > SMASH > Overwrite.
- Crystal Pets (`roblox/crystal-pets/`) and Crystal Heist (`roblox/crystal-heist/`) are untouched.

---

## How the game plays
1. **Mix your fighter.** Every fighter has 3 parts. The **head** gives your special move (Q), the **arms** give your
   heavy attack (E), and the **legs** set your speed, number of jumps and weight. There are 18 parts (6 per slot), so
   there are 216 combinations, and every part works with every other part.
2. **Smash.** Hits add damage %. The higher someone's %, the farther they fly. Knock them past the glowing pink
   blast walls (left, right, top or bottom) to take one of their 3 lives. Last one standing wins.
3. **Battle from the lobby.** Stand on the **red pad** for 1v1 Ranked or the **blue pad** for Free-for-All (2 to 4
   players). If you wait alone for 12 seconds, a bot joins so nobody sits in an empty queue. Bot matches give 60% of
   the rewards and no trophies.
4. **Story mode: The Scrapyard Saga.** 5 chapters. Each one has comic-style dialogue, waves of Junk Bots, and a boss
   who drops their part the first time you beat them (Hammer Arms, Frost Head, Rocket Boots, Cloud Legs, Thunder King Head).
5. **Come back every day:**
   - **Daily chest** with a 7-day streak (missing a day pauses the streak instead of resetting it: `Calendar.NextStreak`).
   - **3 daily quests**, which are new every day.
   - **Win streaks** add +10% coins per win in a row, up to +50%. A 🔥 shows on your name tag.
   - **Star Road:** a free 30-tier track with coins, parts, paints, titles and Second Winds. It has no end date.
   - **Ranks:** Bronze, Silver, Gold, Platinum, Diamond and Champion, from trophies won in 1v1 Ranked.
6. **Everything is in the world**, not only in menus:
   - The **Part Forge** has a spinning model of every part on a pedestal. Walk up and press **R** to buy or equip.
   - The **Paint Shop** row lets you recolor your parts. Paints are cosmetic only.
   - The **Training Grounds** have 3 dummies to test combos on.
   - The **Star Road** is a path of 30 tiles that light up gold as you progress.
   - The lobby also has a **Daily Chest**, a **Story Portal**, a **leaderboard** and a **Shop stall**.

7. **Fighting styles** (Build menu, STYLE tab): Boxer and Kickboxer are free; Kung Fu and Brawler cost 600 coins, Ninja 1,200. Each has its own stance and 4-hit click combo (punches, kicks, palms, chops). Styles change how you move, never your damage.

8. **Characters** (menu: Fighters): play as your own avatar or as Blaze, Volt (free), Frost, Titan (800 coins), Shade, Nova (1,500), Rex (beat Story Chapter 2) or Mecha (reach Gold rank). Each has its own body, look and signature style. Bots play as these characters too.
9. **Ranked** (menu: Ranked): a tier ladder from Bronze to Champion. 1v1 vs real players gives +25 / -12 trophies. If nobody is online, you fight a ranked bot matched to your trophies for half trophies.
10. **Play screen** (the PLAY button): Ranked, Quick Match, Story and Training cards. In the Training grounds, two bots spar live in a ring.
11. **Super meter** (orange): it fills as you deal and take damage. When it's full, press **R** (or the SUPER button). The camera
    zooms in on you, the screen flashes, and your head special fires as a much stronger Super. Bots use their Super too.
12. **Stamina** (green bar under your damage bar): every attack and dodge uses some, and it refills when you stop for a
    moment. If you run it dry, you're **WINDED** for about a second: slower, sweating, and easier to launch. Spamming loses fights.
13. **Real skins:** each character wears a real Roblox-made body bundle (Blaze = Bec the Fire God, Volt = Cythrex, Frost =
    Aven the Silver Warrior, Titan = Stonetroid Warrior, Shade = Bear Clan Ninja, Nova = The Usagi, Rex = Iguana with a
    Katana, Mecha = Metal Menace Mech). If a bundle can't load, the old robot body is used instead.
14. **Six real-world maps:** City Rooftop, Mountain Dojo, Sunset Harbor, Old Warehouse, Downtown Street and Red Canyon.
    Each one sets its own time of day and haze on your screen. The story chapters keep their own stages.
15. **Fight presentation:** 1v1 fights show versus bars at the top (name, damage bar, %, lives, Super, stamina), "ROUND 1"
    during the countdown, and a director camera. The camera frames both fighters, slowly swings between a side view and
    slight 3/4 angles, punches in on big hits and KOs, and sweeps in during the countdown. Getting hit flashes the screen
    edge red and the fighter white, and fighters smoke at high % and spark near KO range.

### Controls
| Action | PC | Gamepad | Phone |
|---|---|---|---|
| Move | A / D (W/S in the lobby) | Left stick | Thumbstick |
| Jump / air jump | Space | A | Jump button |
| Drop through a platform | Hold S | Stick down | Thumbstick down |
| Jab | Left click | X | 👊 button |
| Heavy (arms) | E (or right click in a fight) | Y | 💪 button |
| Special (head) | Q | B | ✨ button |
| Dodge (can't be hit) | F | R1 | 💨 button |
| Super (when the meter is full) | R | L1 | 🔥 SUPER button |
| Use things in the lobby | R | L3 | Tap the prompt |

---

## Playtest it (about 15 minutes)

### 1. Start syncing
Open PowerShell and go to the game's folder:

```powershell
cd $HOME\Documents\aipaygen\roblox\crystal-pets\.claude\worktrees\faceoff-game-c4cfdb\roblox\faceoff
```

(After this branch is merged into your main folder, the path is `$HOME\Documents\aipaygen\roblox\faceoff` instead.)

Then start Rojo:

```powershell
& "$HOME\Documents\aipaygen\roblox\crystal-pets\rojo.exe" serve
```

If another game's `rojo serve` is still running (Crystal Pets or Crystal Heist), stop it first: click its window
and press **Ctrl+C**.

### 2. Make a new place
1. In Studio: **File > New > Baseplate**.
2. **File > Save to Roblox**, and name it "SMASH".
3. **Home > Game Settings > Security**: turn on **Enable Studio Access to API Services**, then click **Save**.
   Without this, the game still runs, but a red "SAVING IS OFF" line shows and nothing saves.
4. **Home > Game Settings > Avatar**: keep **R15** (the default). Parts attach to R15 hands and feet.
5. **Plugins > Rojo > Connect**.
6. In the **Explorer** panel, click **Workspace**. In **Properties**, check that **StreamingEnabled** is unchecked.
   Rojo should set this for you. The arenas are far from the lobby and must be loaded.

### 3. Play alone first (bots and story)
1. Press **Play** (the big triangle on the Home tab).
2. Walk onto the red pad and wait 12 seconds. A bot joins and the match starts.
3. Afterwards, walk into the purple Story Portal (north, behind the pads), press **R**, then play Chapter 1.

### 4. Play with 2 players (real 1v1)
1. Stop the test. Click the **Test** tab.
2. Set **Clients and Servers** to **2 Players**, then click **Start**. Three windows open: a server and two players.
3. Arrange the player windows side by side. Walk both players onto the red pad.

### 5. Checklist (tell Claude about anything that fails)
**Lobby**
- [ ] A short fly-over intro plays when you join (Skip works). New players see the full tour; returning players see only the title shot.
- [ ] You spawn on a gold plaza. The big "MIX & SMASH" title floats north, and signposts point to Battle, Part Forge, Training and Star Road.
- [ ] The "How to play" panel opens on your first visit. On later days, the Daily panel opens instead.
- [ ] Your character wears its parts: a yellow helmet (Bolt Head), red boxing gloves and white sneakers.
- [ ] The top bar shows coins, Star Road tier, rank and streaks. The left menu has 7 buttons, and each panel opens and closes with ✕.
- [ ] **Part Forge** (east): 18 spinning parts on glowing pedestals. Press R on a Rare part with enough coins (you start with 150, so play a match first). It buys and equips it, your character changes, and the prompt says "Equipped ✓".
- [ ] The **Build menu** shows all parts. Locked ones say where they come from. Equip works, and the Paint tab recolors your parts.
- [ ] **Training Grounds** (west): hitting a dummy shows its % over its head, and it flies farther as % goes up. It walks back home after a few seconds.
- [ ] Try E (heavy) and Q (special) on the dummies. Your fighter really moves: a haymaker with Boxing Gloves, an overhead slam with Hammer Arms, a star-burst pose with Bolt Head, and so on. Each part has its own move. The dummy flinches when hit.
- [ ] Walk up to things: labels pop up when you get close and shrink away when you leave. From a distance you only see the big zone names.
- [ ] **Daily chest** (next to spawn): press R. A celebration pops up with coins. Pressing R again says "Already claimed today".
- [ ] **Star Road** (south): 30 tiles with reward labels. Tiles you've reached turn gold, and the next one turns blue.
- [ ] The Shop stall shows VIP, Star Boost, Starter Bundle and coins. With Ids still 0, each stand says "coming soon". That's expected until you create them.

**Fighting**
- [ ] On the red pad, the sign counts "1/2 waiting · Bot joins in Ns". The bottom bar says "In 1v1 Ranked queue", and **Leave** walks you off the pad.
- [ ] The match starts in a side-view arena. "3, 2, 1, FIGHT!" plays and nobody can move until FIGHT.
- [ ] Movement is left/right only. Space jumps, and pressing Space again in the air air-jumps. You can jump up through the floating platforms, and holding S drops you through.
- [ ] The bottom cards show each fighter's % (white, then yellow, then red) and lives (●●●). The timer counts down from 3:00.
- [ ] Hitting raises % and knocks the other fighter away. At high %, a heavy hit launches them past the pink wall: "KO!", an explosion, and they lose a life.
- [ ] After a KO, the fighter reappears above the stage on a glowing platform and flashes gold (can't be hit) for about 2 seconds.
- [ ] F dodges with a quick dash and a white flash. Hits during it do nothing.
- [ ] In a fight, both fighters hold a boxing guard. Punches swing from the guard, big hits make you cartwheel through the air, and bots are robot characters (5 builds) that keep punching distance.
- [ ] The round move buttons (bottom right) show your moves by name, for example "Zap Burst" and "Big Punch". Clicking them works like the keys, and they darken while recharging.
- [ ] Fighters pass through each other. The bot follows you up onto platforms and drops down after you. Damage numbers pop out of whoever gets hit.
- [ ] When someone loses all 3 lives: "GAME!", then the results card (coins, Star XP, KOs, trophies if ranked), then you're back in the lobby after about 5 seconds.
- [ ] With 2 players in Ranked, the winner gets +25 trophies and the loser -12. The name tag rank updates.
- [ ] The blue pad (Free-for-All) with 2 players starts after a 10-second countdown on the sign.

**New this round**
- [ ] The lobby has real grass (blades sway), rolling hills around the edge, trees, and a pond with rocks (northwest, between Battle and Training).
- [ ] Characters (Fighters menu) look like real Roblox skins, not colored blocks. Bots in matches wear them too.
- [ ] Boxing gloves are padded red gloves with a thumb and a white cuff, sized to the hand. Other arm parts are rounder too.
- [ ] A 1v1 shows the versus bars at the top. The damage bar fills as % rises, and the orange Super bar and green stamina bar move.
- [ ] Press R with a full meter: the camera zooms in, "SUPER! (move name)" appears, and the hit is much stronger.
- [ ] Spam attacks: the stamina bar turns red, "TIRED!" pops up and you slow down for a moment.
- [ ] The camera never loses the fight. It swings gently between side and angled views and punches in on big hits.
- [ ] Each match picks one of the 6 maps, each with its own lighting.
- [ ] Fighters move with weight: punches overshoot slightly and settle, the body leans into speeding up and rocks back when braking, and arms float up when falling.
- [ ] Each style idles differently (Boxer bounces, Kickboxer rocks, Kung Fu flows slowly, Brawler sways, Ninja stays still and watchful).
- [ ] Hits physically rock the victim (head whips, arms fly). Solid hits that don't launch make them stumble back a step.
- [ ] Lobby grass is short, and the zones, paths and sparring ring sit on bare ground (no grass poking through).

**Story**
- [ ] The Story panel shows Chapter 1 to play, with the others locked. Play opens the arena and shows dialogue boxes (portrait, name, typing text). Click or press Space to continue, and Skip works.
- [ ] Junk Bots attack you, and the banner says "Wave 1 of 1". After they're KO'd, the boss dialogue plays, then the big boss (Clank) fights.
- [ ] Beating the boss: victory dialogue, then "CHAPTER CLEARED!" with "NEW PART: Hammer Arms". Chapter 2 unlocks.
- [ ] Losing all lives: "DEFEATED", then back to the lobby. Retrying is always free.

**Saving**
- [ ] Stop and press Play again. Your coins, parts, Star Road tier and story progress are still there.

---

## How to read your retention
Open **Creator Hub > your game (SMASH) > Analytics**. Charts fill in about a day after people play.
- **Retention** page: **D1** = % of new players who come back the next day, **D7** = after a week.
  For a kids' fighting game, D1 around 20-30% is healthy; D7 around 5-10%.
- **Funnels > Onboarding**: each new player's first steps, in order:
  joined, first fight, first hit, first match finished, first win, first coin purchase, then the
  retention milestones: **level 2, level 5, level 10, first unlock, joined a party, came back the next day**.
  Look for the biggest drop between two steps: that is the part to make easier or more fun.
- **Funnels > MatchFlow**: queued, fight started, first hit, match finished. Split by **Mode** to see
  which modes people pick (Boss Raid, Chaos, King of the Hill, 2v2, Quick Match, Ranked) and finish.
- **Custom events > MatchOutcome**: wins and losses by mode and map (are some maps or modes too hard?).
- **Economy**: coins earned (sources) and spent (sinks). If coins pile up with nothing to buy, add things
  to earn; if players run dry, raise match rewards.
- **Engagement**: session length and sessions per day. The daily spin, daily reward and weekly
  challenges are there to raise sessions per day.

## Things to create on the Creator Dashboard
**Done (Dec 2026):** all 11 items below are created, on sale at these prices (managed pricing off), with icons, and their Ids are in `Config.luau`. The art and the scripts that make it are in `store/`.

Open [create.roblox.com](https://create.roblox.com), go to your experience, then **Monetization**.
Create each item, then paste its Id into `src/shared/Config.luau` (find the `Id = 0` next to the name).
Rojo syncs the change while it's connected. Anything left at `Id = 0` is hidden from the shop, the lobby stall and
every offer, so you can publish before creating any of them. With none created, the shop shows a "Coming soon!" card.

| What | Type | Config name | Price (Robux) | What the player gets |
|---|---|---|---|---|
| VIP | Game Pass | `GamePasses.VIP` | 199 | +50% coins and Star XP forever, a gold 👑 name, and the Royal paint |
| Star Boost | Game Pass | `GamePasses.StarBoost` | 149 | 2x Star XP forever |
| Handful of Coins | Developer Product | `Products.CoinsXS` | 15 | 150 coins (also the rewarded-video reward, see Ads) |
| Pile of Coins | Developer Product | `Products.CoinsS` | 49 | 600 coins |
| Sack of Coins | Developer Product | `Products.CoinsM` | 129 | 1,800 coins |
| Vault of Coins | Developer Product | `Products.CoinsL` | 349 | 5,500 coins |
| Starter Bundle | Developer Product | `Products.Starter` | 99 | Blaster Head, Turbo Wheels, Chrome paint and 1,000 coins (one per account) |
| Second Wind | Developer Product | `Products.SecondWind` | 25 | Refills your 3 lives in a story fight, or is saved for next time |
| 24K Gold Paint | Developer Product | `Products.PaintGold` | 79 | Gold paint (cosmetic) |
| Galaxy Paint | Developer Product | `Products.PaintGalaxy` | 79 | Galaxy paint (cosmetic) |
| Rainbow Paint | Developer Product | `Products.PaintRainbow` | 99 | Color-cycling paint (cosmetic) |

**Why it's honest (Roblox rules, and most players are kids):**
- Every item says exactly what you get. There are no random boxes or loot crates.
- There are no countdowns, no "deals" and no fake "only 3 left". The Second Wind pop-up after a story loss shows no timer, and "No thanks" closes it right away.
- Every part can be earned for free: coins from matches, story bosses and the Star Road. Robux only speeds things up or buys cosmetic paints.
- Offers are rare: a VIP suggestion after 7 minutes, a Star Boost suggestion at Star Road tier 3, a coins suggestion when you can't afford a part, and Second Wind after a story loss. Each shows at most once per visit, never during a fight, and has a "No thanks" button.

## Sounds and weapons
- **Every hit has its own sound.** A jab pops, a cross or hook thuds, a haymaker booms, a kick smacks, palms slap, chops snap,
  a headbutt or ground pound thumps, metal parts clang, zaps crackle, lasers zing, ice crackles, fire and bombs blast,
  and the bat cracks. Attacks also whoosh as they swing. The server picks the click-combo move, so the animation and the
  sound always match. The sound IDs are in `Config.Sounds`, mostly Pro Sound Effects (licensed by Roblox for every game).
- **Weapons:** Baseball Bat (8 uses), Beam Sword (14), Big Mallet (5), Ray Gun (10 shots) and Bomb (1 throw).
  - In **Quick Match and Free-for-All**, one drops onto the stage about 5 seconds after FIGHT!, then one every 9 to
    15 seconds (at most 2 on the stage). **Ranked never has weapons.**
  - Walk over a weapon to grab it. Your Jab button then swings or fires it and shows the uses left. It breaks after
    its last use, and you drop it when you're KO'd. Bots grab weapons too.
  - Try them on the **weapon rack** in the Training Grounds (each weapon comes back 4 seconds after it's taken).

## Getting back to the stage, moving platforms, camera
- **Double jump and recovery (like Smash):**
  - Press jump again in the air to double jump.
  - Getting hit gives your air jumps back.
  - Off the side of the stage, jumps are stronger and steer you home by themselves.
  - Once you're out of air jumps, you still get one big **recovery leap**.
  - Reaching just under the stage edge grabs the ledge and pops you up onto the stage.
  - A yellow "⬆ JUMP to get back!" hint shows while you're off the stage.
- **Moving platforms:** on every map, the middle/top platform glides side to side and the side platforms bob up and
  down. You ride them, and bots stand on them too. They're timed by the server clock, so everyone sees the same thing.
- **Calmer camera:** it frames only the area around the stage, so a fighter launched toward the edge (or
  dropping in on a respawn) no longer drags it far out and back. Super close-ups ease in. One steady side view (no angle swings). It zooms only when the fight really spreads out, never
  pushes in on hits, and shakes with a short smooth wobble.
- **Instant attacks:** your own swing animates the moment you press (client-side prediction that mirrors the server's cooldown, busy, stamina and combo rules). The server still decides every hit, and if it picks a different move, its answer wins.
- **Smooth-play fixes (Dec 2026):** a fighter that lands while launched gets straight up (no sliding around on its side);
  bots no longer physically cartwheel and roll; nobody trips, ragdolls or climbs walls; fast-falling can't leave you stuck inside the floor; one-way platforms turn solid in time even at high fall speed; landings touch down without a bounce; a ledge grab pulls you up smoothly instead of teleporting; on touch sticks, only a clear push down (not a diagonal) drops through platforms or fast-falls; attacks get a small reach
  allowance for internet delay so hits that look like they land do land; no ad board floating over fights.

## Music
- A calm playlist plays in the lobby and an energetic one in fights, crossfading between them. The tracks come from
  Roblox's licensed music library (DistroKid official uploads), are listed in `Config.Music`, and are kept quiet so
  hits stay clear.
- The round 🔊 button (top right) mutes the music; sound effects stay on.

## Pro tools (live tuning, analytics, tests, CI)
- **Live configs:** Creator Hub > your experience > **Configs**. Add a key with the exact name, use the same type
  (number or true/false), then click **Publish**. Running servers pick it up within about 5 minutes, with no
  republish. You can also A/B test any key with **Experiments**.
  - Numbers: `superDamage`, `superGainDeal`, `superGainTake`, `staminaRegen`, `staminaCostLight`, `staminaCostHeavy`,
    `staminaCostSpecial`, `staminaCostDodge`, `weaponDropMinSeconds`, `weaponDropMaxSeconds`, `weaponMaxOnStage`, and
    `coinMultiplier` (set it to 2 for a double-coins weekend).
  - Switches: `weaponsEnabled` and `rewardedVideoEnabled`.
  - Wrong types or negative numbers are ignored.
- **Analytics:** Creator Hub > **Analytics** (after publishing; charts fill in after about a day).
  - **Economy:** every coin earned and spent, with its source (match, quest, daily chest, Robux...) and the item bought.
  - **Funnels:** onboarding (joined > first fight > first hit > first match > first win > first purchase) and
    **MatchFlow** (queued > fight > first hit > finished).
  - **Custom events:** MatchOutcome (mode, map, win or loss), WeaponPickup and SuperUsed.
- **Rate limits:** every remote has a per-player limit (`src/server/Guard.luau`), far above what real play needs.
  Exploiters who spam remotes are simply ignored.
- **Unit tests (40):** press Play in Studio, then in the Command Bar (server) run
  `require(game.ServerStorage.UnitTest.RunUnitTest)()`. The results show in Output. The tests live in `tests/`.
- **CI:** every push to GitHub runs selene and rojo build automatically. See the **Actions** tab in the repo.

## Ads
- **Billboards (Roblox immersive ads):** a 32×18 video-ad jumbotron over the Battle zone, three 16×9 signs (Part
  Forge, Star Road, Training Grounds) and one billboard behind each real-world fight map. Each is an `AdGui` on a
  valid-size block with nothing in front of it, named for the dashboard metrics (`Ad_Lobby_Jumbotron`, `Ad_Arena_Dojo`, ...).
- **Game-day blimps:** a colorful blimp with a 16x9 ad banner drifts slowly over the lobby, and a smaller one (12x6.75) drifts high behind every real-world fight stage. The drifting happens on each player's screen, so it's smooth. The names are `Ad_Lobby_Blimp` and `Ad_Arena_<map>`. The old fixed board over fights is gone.
- **Players Roblox won't show ads to** (kids under 13, some countries) see a colorful SMASH poster with a game tip
  instead of an empty Roblox logo. The tips are in `Config.Ads.Posters`.
- **Rewarded video (optional):** a "Free Coins: watch a short video ad for 150 coins" card in the Shop. It only appears
  when Roblox has an ad for that player (never for under-13s), only in the lobby, and says what you get first.
- **To turn ads on** (Roblox's rules):
  1. Make the game public.
  2. Use an ID-verified account that has 2-step verification.
  3. Get the Content/Maturity questionnaire approved.
  4. Reach 2,000 visitors a month.
  5. For the video button: create a developer product "Handful of Coins" (150 coins, R$ 15) and put its Id in
     `Products.CoinsXS`. Then go to Creator Hub > Monetization > Ads > Settings and turn on Rewarded Video serving
     with that product.

  Until then, the billboards show the fallback or the poster, and the video card stays hidden.

## iPads and phones
- **Touch controls:** in a fight, the right thumb gets one cluster of big buttons (Jab, Heavy, Special, Jump, Dodge, SUPER),
  each 68 to 108 points wide (Apple's minimum is 44). Our Jump button replaces Roblox's in fights (hold it for a full
  hop, tap for a short hop), so nothing covers the thumbstick on the left. The buttons hide while a menu is open.
- **Menus:** on touch screens the left menu is 2 columns at the top, clear of the thumbstick. The help text uses short
  words, bigger letters and touch controls. The keyboard hint line is hidden.
- **Speed on older iPads:**
  - Fighters far from the camera or off screen animate a few times a second, and very far ones not at all.
  - Lobby lamps don't cast shadows.
  - Tablets and phones skip depth-of-field and sun rays, use softer bloom, half the hit sparks, fewer smoke
    particles and no glowing trails.
  - StreamingEnabled stays off on purpose: the fight HUD and camera need every fighter in an arena loaded.
- **Test it yourself:** Test tab > Device > iPad 6th Generation (the oldest common kids' iPad), then Play.

## New players, friends and weekly challenges
- **Guided first fight:** a brand-new player lands in the Dojo with a friendly Training Robot about 10 seconds after
  joining. A card at the bottom teaches one thing at a time: walk, jump, punch 3 times, Big Punch, Special, then knock
  the robot off. Each step has PC and touch wording. **Skip** works at any time. Finishing gives 100 coins and
  "YOU'RE READY TO SMASH!". Players who already have wins or story progress never see it.
- **PLAY AGAIN:** the results screen has PLAY AGAIN (same queue right away), NEXT CHAPTER or TRY AGAIN for story, and LOBBY.
- **Gentler first fights:** until a player has 3 wins, the bots in casual matches go easier on them (never in Ranked).
- **Friends:** Play > FRIENDS has **INVITE FRIENDS** (Roblox's invite prompt) and a list of everyone in the server with a
  **Challenge** button. The other player gets ACCEPT or "No thanks" (it expires after 20 seconds). A challenge is a private
  1v1 with no bots and no trophies. It pays 60% like bot matches and doesn't count toward wins, streaks or quests, so two accounts can't farm each other. Each player can challenge the same person once every 15 seconds (90 seconds after a "No thanks").
- **Friend bonus:** +20% coins in any match where a Roblox friend is fighting with you.
- **Daily streak is forgiving:** missing a day no longer resets the streak to 1. It just continues.
- **Weekly challenges:** 3 bigger goals every Monday (UTC), in the Quests panel under THIS WEEK.

## Publish checklist
Do these in order. Each one is a few minutes.
1. **Save to Roblox:** in Studio, **File > Save to Roblox** (or Publish to Roblox). Name it **SMASH**.
2. **API access (saving):** Home > **Game Settings > Security** > turn on **Enable Studio Access to API Services**.
   Then press Play once and check Output has no "SAVING IS OFF" message.
3. **Maturity & Compliance questionnaire:** Creator Hub > your experience > **Audience > Maturity & Compliance**.
   Answer honestly: cartoon fighting with no blood, no realistic weapons, no player chat in the game's own UI.
   It should come out **Mild** (cartoon violence). This is required before the game can be public, and for ads.
4. **Server size:** **Places > Configure Place > Server Size = 12** (there are 12 arena slots).
5. **Products:** create the passes and products in the table above (**Monetization**), paste each Id into
   `src/shared/Config.luau`, rebuild, and publish again. You can skip this and publish first: unset items stay hidden.
6. **Icon and thumbnails:** press Play in Studio. Ctrl+1 to Ctrl+4 set up camera shots (lobby, fight, close-up for the
   icon, training grounds) and Ctrl+0 hides the UI. Take the screenshot (Windows: Win+Shift+S), then upload in
   **Configure > Places > Thumbnails** (1920×1080) and the **icon** (512×512, square crop of the Ctrl+3 shot).
   Ctrl+9 gives the camera back.
7. **Store text:** copy the description, genre and tags from `LAUNCH.md` ("Store page text").
8. **Make it public:** Creator Hub > your experience > **Settings > Public**. Start with a weekend so you can watch it.
9. **Ads (later):** immersive ads and rewarded video need the game public, an ID-verified account with 2-step
   verification, the questionnaire approved and 2,000 visitors a month. Ads only show to players aged 13 and over;
   younger players see the SMASH posters instead. See **Ads** above.
10. **After launch:** check **Analytics** after a day (onboarding funnel: how many finish the tutorial and first match).

## Files
| File | What it does |
|---|---|
| `src/shared/Config.luau` | Every number: parts, moves, arenas, story chapters and dialogue, Star Road, ranks, rewards, products |
| `src/server/Combat.luau` | Damage %, knockback, all move types, dodge, freeze, blast zone KO checks |
| `src/server/Match.luau` | Queue pads, bot fill, 1v1 and FFA rounds, lives, results |
| `src/server/Story.luau` | Story chapters: dialogue, waves, bosses, Second Wind |
| `src/server/Npc.luau` | Bots, bosses and training dummies (their AI) |
| `src/server/Arena.luau` | Builds the fight stages, platforms and blast walls |
| `src/server/Stages.luau` | The real-world map scenery (rooftop, dojo, harbor, warehouse, street, canyon) |
| `src/server/Lobby.luau` | Builds the lobby: pads, portal, Part Forge, Paint Shop, training, Star Road, chest, leaderboard, shop |
| `src/server/Profile.luau` | Coins, Star Road, daily streak, quests, ranks, ownership, name tags, the state sent to the UI |
| `src/server/Visuals.luau` | Builds the parts onto characters and pedestals, signs and name tags |
| `src/server/DataService.luau` | Safe saving (session lock, retries; never overwrites on a failed load) |
| `src/server/Monetization.luau` | Robux purchases (each receipt is granted once and saved right away) |
| `src/client/Control.client.luau` | Controls, air jumps, knockback, side camera, one-way platforms, phone buttons |
| `src/client/UI.client.luau` | All menus, the fight HUD, dialogue, results and pop-ups |
| `src/client/Effects.client.luau` | Hit sparks, KO blasts, spinning displays, rainbow paint, Star Road tiles |
| `src/shared/AnimPack.luau` | The SMASH Animation Pack: keyframed punches (jab, cross, hooks, uppercut), every heavy and special move, dodge and hit reactions, with easing curves |
| `src/client/Animate.client.luau` | Plays the pack in layers (guard, shuffle, air, tumble), with overlapping action and hitlag |
| `src/client/Intro.client.luau` | The fly-over intro with titles when you join |

## Ideas for later
- More story chapters (Config.Chapters is easy to extend: copy one and change the text). Act 2 (chapters 6-8) is in.
- Studio test hooks for story: workspace attribute StoryAll = true unlocks every chapter; StoryTestChapter = n starts chapter n for the first player (Studio only).

