# Stair Master

The Roblox name is **STAIR MASTER** (it used to be Button Buddies). The folder is still `button-buddies`,
and the save key stays `ButtonBuddies_v1` so players keep their progress. Never change it.

A co-op tower climb for Roblox. One buddy holds a glowing button so the glass bridge turns solid, the
other crosses, then they swap. Built from the Roblox Factory prototype (game_20261202_135055) into a
full game, reusing the SMASH patterns (session-locked DataService with its own key `ButtonBuddies_v1`,
receipt-safe Monetization, rate-limited remotes via Guard, unit tests, selene, rojo).

**This is its own experience. Never publish it over SMASH.** Publish with
File > Publish to Roblox > **Create new experience**.

## What's in it
- Lobby plaza: tower portals, the team-up pad ("stand here together"), leaderboard wall, shop stand.
- Training Hill: a 30-second guided first climb (skippable), one idea at a time.
- Candy (12 stages), Space (13, 3 wins), Jungle (15, 8 wins). Five button types: Hold, Timed,
  Duo (two buddies), Moving, Elevator. Playing alone makes every button more generous.
- Checkpoints, the goo (pop back to your checkpoint), helper Stars (helping pays more), duo bonus.
- Stars + levels with a reward every level, daily reward (forgiving streak), daily quests, weekly
  challenges, a play-10-minutes gift, and a next-goal card.
- Buddies: invite anyone in the server (chat-settings check, rate limits, block), team-up pad,
  auto-pair with another solo player in your tower; the leader brings the team along.
- Quick chat (preset phrases only, no typing) and emotes.
- Shop with Stars: trails, button skins, victory dances. Game passes 49-99 Robux (cosmetic /
  thank-you only, `Id = 0` placeholders in `src/shared/Config.luau`). No random boxes, no skips.
- Leaderboards (OrderedDataStore): top Stars, fastest duo per tower.
- Analytics: onboarding funnel, session funnel (5/10/15 min), economy, TowerDone and Pairing events.

## Build and test
- Build: `rojo build -o StairMaster.rbxl` (open that file in its own Studio window).
- Lint: `selene src tests`. Tests: in Studio, `require(game.ServerStorage.UnitTest.RunUnitTest)()`.
- Studio-only switch: set the workspace attribute `UnlockAll = true` to test every tower.

## Before launch (needs the owner)
- Create the three game passes on the Creator Dashboard and paste their ids into `Config.GamePasses`.
- Turn on Studio API access (Game Settings > Security) to test saving.
- Store art: icon, thumbnails, trailer.
