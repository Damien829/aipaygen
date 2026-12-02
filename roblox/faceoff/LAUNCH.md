# SMASH launch-readiness plan

This is the plan for the launch round, written before building it. Each item says what we found in the audit and what
this round changes. Steps only you can do in the Creator Dashboard are at the end and in HANDOFF.md (Publish checklist).

## 1. Publish blockers (code)
| Area | Audit finding | This round |
|---|---|---|
| Product and game pass IDs | Every ID is `0`. Offers and the rewarded video already skip unset IDs, but the Shop shows "Not for sale yet" cards and the lobby stall shows "coming soon" | Items with an unset ID are **hidden** everywhere. If nothing is for sale, the Shop says "More coming soon!". The exact IDs to create are listed below |
| Data safety | DataService already has a session lock with takeover after 90s, retries, never overwrites after a failed load, saves and releases on leave, autosaves every 60s, and waits up to 25s in BindToClose | Saves retry with **exponential backoff** (1s, 2s, 4s). A real DataStore test needs the place published with API access on, and that's one of your steps |
| Server authority | Every RemoteEvent and RemoteFunction is rate limited (Guard) and type-checks its arguments. Damage, cooldowns, ownership and prices are all decided on the server | The new remotes (tutorial, challenge, weekly quests) follow the same rules |
| Shop compliance | There are no paid random items, and every card states exactly what you get. Players can't type any text (no TextBoxes), and names shown are Roblox display names, which Roblox already filters | We keep it that way. Unset-ID cards are hidden so nothing looks broken |
| Output errors | Every mode needs one full run | QA covers Tutorial, Ranked, Quick Match (FFA), Private match, Story chapter 1 and Training |

### IDs you must create (Creator Dashboard > Monetization), then paste into `src/shared/Config.luau`
| Name | Type | Config key | Price (R$) | Gives |
|---|---|---|---|---|
| VIP | Game Pass | `GamePasses.VIP` | 199 | +50% coins and Star XP, a gold name and the Royal paint |
| Star Boost | Game Pass | `GamePasses.StarBoost` | 149 | 2x Star XP |
| Handful of Coins | Developer Product | `Products.CoinsXS` | 15 | 150 coins (also the rewarded video reward) |
| Pile of Coins | Developer Product | `Products.CoinsS` | 49 | 600 coins |
| Sack of Coins | Developer Product | `Products.CoinsM` | 129 | 1,800 coins |
| Vault of Coins | Developer Product | `Products.CoinsL` | 349 | 5,500 coins |
| Starter Bundle | Developer Product | `Products.Starter` | 99 | Blaster Head, Turbo Wheels, Chrome paint and 1,000 coins (one per account) |
| Second Wind | Developer Product | `Products.SecondWind` | 25 | Refills your 3 lives in a story fight |
| 24K Gold Paint | Developer Product | `Products.PaintGold` | 79 | Gold paint |
| Galaxy Paint | Developer Product | `Products.PaintGalaxy` | 79 | Galaxy paint |
| Rainbow Paint | Developer Product | `Products.PaintRainbow` | 99 | Rainbow paint |

## 2. First-time experience
- **Audit:** a new player gets a fly-over intro, then a text "How to play" panel, and has to find the battle pads.
  Nothing teaches by doing.
- **This round:** a **guided first fight**. Right after the intro, a new player is in a Dojo arena with a friendly training
  robot, one mechanic at a time, in short kid-friendly words:
  1. Move
  2. Jump, then double jump
  3. Punch 3 times
  4. Heavy hit
  5. Special move
  6. Knock it off the stage

  A big step card shows what to do (keyboard keys or touch buttons) with a progress bar. Finishing gives +100 coins
  and celebrates. A **Skip** button is always on screen. Returning players (anyone who has already played a match or
  story fight) never see it. The help panel no longer pops up on top of it.

## 3. Game feel and content
- **End of match:** results now have **PLAY AGAIN**, which puts you back in the same queue right away, and **LOBBY**.
  This is the biggest flow gap: today you're sent back to the lobby and have to walk to a pad again.
- **New-player bots:** in casual matches, bots go easier on players with fewer than 3 wins (comeback-loop research).
- **Balance pass:** review part, weapon and Super numbers, and fix outliers. Results are in "Balance notes" below.
- **Polish audit:** while playtesting every mode, fix anything that looks broken or amateur, and record each fix in the PR.

## 4. iPad and mobile
- Profile a full match on the iPad emulator (instance and part counts, memory by category, frame time). Fix any hotspot
  found.
- Recheck touch targets (at least 44 pt) and safe areas on the new UI (tutorial card, challenge popup, results buttons).

## 5. Social and retention
- **Invite friends:** a button in the Play screen (Roblox's invite prompt).
- **Challenge a player** (private 1v1): pick anyone in your server from the Play screen. They get an Accept/Decline
  popup, and accepting starts a private match: no bots, no trophies, 60% rewards so it can't be farmed.
- **Friend bonus:** +20% coins when you fight a match with a Roblox friend.
- **Forgiving daily streak:** a missed day **pauses** the streak instead of resetting it.
- **Weekly challenges:** 3 bigger goals that reset every Monday, shown in the Quests panel with their own rewards.
- Party queue and 2v2 teams: see 5b below.

## 5b. Retention round ("there's no retention here")
Goal: every session ends with a reason to come back. Honest-for-kids rules still apply: no paid random items,
no fake timers or fake scarcity, real weekly rotations only, and the free daily spin shows its odds and is never sold.
"Level" = Star Road tier (one progression, no second XP bar).

**Status: all 7 steps built, tested in Studio and merged (Dec 2026).** Notes: Chaos FFA is capped at 6 fighters
(the arenas have 6 spawn points). The party flow needs a real 2-player check after publishing (Studio tests here
run one player); the solo parts (party bar, invite pop-up, 2v2 with bots) were checked.

Build order (each step tested in Studio, then merged on its own):
1. **Next goal, always on screen.** One big goal card in the lobby (top center, under coins) and on the results
   screen. The server picks the single closest goal: first win, quest almost done, next level reward, a fighter you
   can almost afford. Results screen: XP bar fills, coins count up, quest ticks animate.
2. **Fast first session.** First win = celebration + free fighter (Frost). Rookie XP: first 5 matches give 2x
   Star XP (shown as "ROOKIE 2x" on the results), so level 2 comes around minute 8. Levels 1-10 each give a
   real reward (emote, title, paint/color, trail, coins), shown with a big reveal card. New: trails (cosmetic),
   emotes 3-6 unlock by level (Wave, Cheer stay free).
3. **Modes card + rotating modes.** A Modes card on the Play screen. Boss Raid first (co-op 1-4 players vs a giant
   boss with 3 phases, moves and a health bar; boss trophy + cosmetic). Then Chaos FFA (items + lava on),
   King of the Hill, 2v2 Team. "Featured mode of the week" (+25% XP) rotates by calendar week (same for everyone).
4. **Party queue** (step 5 in the ask). Invite a player in your server, queue together, +10% XP while partied,
   2v2 with your friend, "play with a friend" bonus quests. Uses the existing safe challenge flow (CanUsersChatAsync,
   rate limits, block list).
5. **Collection book.** "23/80 collected": fighters, color skins per fighter, trails, KO effects, emotes, titles.
   Locked items show as silhouettes with how to get each. All earnable in play.
6. **Come-back hooks.** Results/leave: "Tomorrow: Day 3 = ..." (the real next daily reward). Weekly reset banner.
   Free daily spin with odds shown on the wheel (coins, XP, a cosmetic), earnable only.
7. **Measure it.** Funnel steps: first match, first win, level 2/5/10, first unlock, D1 return, mode picked,
   party formed. HANDOFF.md gets "How to read your retention".

## 6. Store page
- **Store shots:** while playing in Studio, Ctrl+1 to Ctrl+4 frame ready-made camera shots, and Ctrl+0 hides or shows
  all the UI. Capture each one with Studio's screenshot tool:
  1. Lobby hero shot
  2. Fight action
  3. Super moment
  4. Character close-up, for the icon
- **Description and tags** are in "Store page text" below.

## 7. QA
- selene shows 0 errors, rojo build passes, and all unit tests pass (new ones for the weekly week math and the streak).
- Playtest every mode in Studio, with screenshots.
- An independent review of the full diff by a separate reviewer agent. Fix real findings before merging.

## 8. Your publish checklist
See HANDOFF.md, "Publish checklist".

## Store page text
**Name:** SMASH

**Description:**
> Build your fighter and SMASH everyone off the stage!
> Mix heads, arms and legs into your own combo (216 ways!), pick a fighting style, and battle in 1v1 Ranked,
> Free-for-All or the Story Mode against giant bosses.
> - Smash-style fighting: the more damage %, the farther they fly
> - Supers, weapons, moving platforms and 6 real-world maps
> - Play with friends: invite them or challenge anyone in your server
> - Free Star Road, daily chest and weekly challenges
> - Works great on phones and tablets
>
> No random boxes. Every item says exactly what you get.

**Genre:** Fighting. **Suggested tags:** fighting, platform fighter, pvp, smash, battle, robots, story, ranked.

## Balance notes
- **Baseball Bat:** it out-damaged every other weapon per second (44 damage, a 0.6 s cooldown). Now 42 damage, a 0.75 s
  cooldown and slightly less knockback growth (0.95 to 0.92). It's still the best melee pickup, but no longer a
  must-grab.
- **Everything else reviewed and kept:** the other 4 weapons, Supers (1.7x the head special) and the parts showed no
  other outliers. The tutorial gives 100 coins (a third of a
  cheap part), and weekly challenges give 400 to 600 coins each.
- **Gentler bots for newcomers:** casual-match bots use skill 0.32 until a player has 3 wins (never in Ranked).
- **Private matches** pay 60% like bot matches and don't count toward wins, streaks, quests or the friend bonus, so two accounts can't farm each other. The friend bonus is +20% coins.

## QA results (Studio)
- Tutorial: it starts about 10 s after joining, all 6 steps complete, and the reward is paid. Skip sends you home.
- Ranked vs bot, Quick Match (FFA with bots), Story chapter 1 and Training: each played to the results screen with no
  script errors in Output. PLAY AGAIN shows the right label for each mode.
- Unit tests: 40/40 pass. selene shows 0 errors, and rojo build passes.
- Performance during an FFA match: 60 fps, about 950 parts, about 700 UI instances.
- Fixed while playtesting:
  - The panel close button showed an empty box (the font has no "✕").
  - Quest progress numbers were hidden behind the button.
  - The empty shop showed a tiny label.
  - The results screen vanished before kids could press PLAY AGAIN (now 14 s).
  - The tutorial card covered the fighters (now at the bottom).
- **Not testable in Studio:** real DataStore saving (needs publishing with API access), a challenge between 2 real
  players, a real iPad, purchases (need product Ids), and the music by ear.

## Heroes (staying safe from copyright takedowns)

Copyright and trademark protect specific characters: their names, costumes, logos and emblems,
catchphrases and distinctive designs. They don't protect general archetypes or powers. Marvel, DC and
others do file DMCA takedowns against Roblox games, so every SMASH hero is our own.

**Never:**
- Use a real hero's name, or a near-miss of one ("Spider-Dude", "Bat Guy").
- Copy a signature costume. That rules out a red-and-blue web suit, bat ears with a cape and yellow
  emblem, red-and-gold armor with a glowing chest reactor, an "S" shield, a green giant, and a
  star-shield soldier.
- Copy a franchise logo, emblem or catchphrase.

**Fine, with our own look:** flight, super strength, speed with lightning trails, ice, fire, gadgets,
energy shields, stretching, teleporting, armor, ninja stealth and cosmic powers.

**Check before adding any hero:** if a kid would look at it and say "that's ___", change the colors,
silhouette or emblem until they wouldn't.

**Licensed heroes** are only possible through an official license, for example Roblox's own licensing
programs with rights holders. That's a business deal for the owner, not something we do in code.

### Current roster (Config.Characters): all original

All bodies are Roblox-made avatar bundles, recolored, with our own kits. None copies a franchise
character.

| Hero | Look | Style | Notes |
|---|---|---|---|
| Blaze | Red-orange street brawler, fire glow | Brawler | Generic fire power. Keep it away from gold armor plates. |
| Volt | Yellow and black, cyan sparks | Kickboxer | Speed and lightning archetype. No bolt-on-chest emblem. |
| Frost | Ice blue and white | Kung Fu | Ice archetype. Calm martial artist. |
| Titan | Gray armored tank | Boxer | Generic armor. No chest reactor. |
| Shade | Dark purple ninja | Ninja | Stealth archetype. No bat ears or cape. |
| Nova | Pink and purple cosmic | Kickboxer | Cosmic archetype. |
| Rex | Green dino-bot | Brawler | Original junk-robot dinosaur. |
| Mecha | Gold champion robot | Boxer | Keep it a robot (visible joints and visor), never a red-gold human armor suit. |

| Grapple Fox | Orange and cream, fox mask, teal energy rope | Ninja | Signature: Energy Rope (pull). No webs, no red-and-blue suit. |
| Zip | Teal and white, bolt-in-hexagon badge | Kickboxer | Signature: Lightning Dash (multi-hit rush). No red suit or lightning-bolt chest emblem. |
| Comet Kid | White suit, teal cape, orange disc badge | Boxer | Flying-strongman archetype. Signature: Meteor Punch. Never blue-and-red, never a letter shield. |
| Duskwing | Deep teal and copper, copper glider cape, diamond badge | Ninja | Night-guardian archetype. No ears on the mask, no black-and-yellow, no bat shapes. |
| Tidecaller | Aqua and navy, foam-white cape, ring badge | Kung Fu | Water archetype. Signature: Wave Crash. No trident, no orange-and-green. |
| Stoneheart | Sandstone with amber core and twin bars | Brawler | Rock-giant archetype. Not orange, no blue shorts. |
| Gravity Gem | Lilac and silver, silver cape, diamond badge | Kickboxer | Gravity archetype. Signature: Gravity Well. |
| Sparkplug | Lime and charcoal, twin battery bars | Kickboxer | Electric archetype. Signature: Chain Zap. No red suit, no lightning-bolt chest emblem. |
| Snowdrift | White and lilac ice skater | Kung Fu | Signature: Ice Spike (freezing projectile). No ice-princess gown. |

### Ideas for future heroes (original)

- **Volt Runner** (or rename Volt): teal and white speedster with a lightning-in-hexagon emblem.
- **Ironclad Kid**: copper and green gadget armor with a gear emblem.
- **Nova Knight**: purple and gold cosmic sword hero.
- **Shadow Fox**: stealth ninja with a fox mask.
- **Mega Mama**: super-strength boss with a big pink-and-gold apron mech.
