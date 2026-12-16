# SMASH | First ten minutes on a phone

**2 of 8 rules pass** on the modeled path. The most exposed handoff is the first loss. A player can finish a full match, see several reward lines, then return to a first-win target still at 0/1.

Static review of origin/main at 50252de. References are relative to roblox/faceoff/src. The owner's 15 visits and one favorite give no session durations, concurrency or D1 cohort. Times below illustrate a fresh profile, responsive load, available Dojo, touch controls, no skip, solo Quick Match and two long rounds. They are estimates from join, not device measurements. Assume the player loses the first at timeout, dismisses results, manually queues again and explores after round two. Earlier eliminations shift everything forward.

## Walk-through

| Elapsed | What the player sees and does | Code trail |
|---|---|---|
| 0–1 min | Quick Build shows FIGHTER and COLOR over a live preview. Tap FIGHT or let 15 seconds expire. IntroDone requests the Dojo. Walk toward the Training Robot with the left stick. The first +50 triggers within 9 studs or after moving more than 14 studs horizontally, checked every 0.15 s. | server/Main.server.luau:371,243–258 · client/Intro.client.luau:47–70,201–231 · client/QuickBuild.client.luau:46–56,90–112 · server/Tutorial.luau:87–105,132–145,224–243 |
| 1–2 min | Tap JAB three times (any damaging hit counts), then use the red button to knock off the robot, now at 130 damage. Each step pays 50. Completion adds 100 and 60 XP, bringing 150 starting coins to 400 before other awards. The celebration says to press PLAY. Home follows after 2.5 s. This is **not** the regular results screen. | server/Tutorial.luau:18–31,61–104,108–121,158–166 · shared/Config.luau:5,668 · client/UI.client.luau:2328–2347 |
| 2–3 min | In the walking lobby, follow the gold arrow to PLAY → QUICK MATCH at about 2:00. Alone, wait 12 s for two bots, then a 3 s countdown. Expect action around 2:15 plus setup time. | client/Showcase.client.luau:283–288 · client/UI.client.luau:1434–1436,1610–1628 · server/Match.luau:35–38,815–820,951–969 · shared/Config.luau:14–16,39–41 |
| 3–4 min | Fight with three stocks. A ring-out costs one, then a surviving fighter respawns. Read percent and stocks on the bottom cards. The lobby goal is gone. | server/Match.luau:418–444,761,807 · client/UI.client.luau:2392–2419,2535–2544 |
| 4–5 min | The timer runs down. Both rivals can still be bots. Losing the last human or reaching one survivor can end this round early. No friend interaction is required. | server/Match.luau:795–813,855–874 · client/UI.client.luau:2485–2496 |
| 5–6 min | Around 5:15 the 180 s limit ends play. Results count up earnings, show tomorrow's reward and list quest changes. The server sends the player home after 4.5 s. Dismiss results and choose PLAY → QUICK MATCH again around 5:40. The same solo wait puts round two near 5:55. | server/Match.luau:337–380,820,871 · client/UI.client.luau:1885–1888,1986–2008,2057–2072,2090–2122 |
| 6–7 min | Round two starts with fresh stocks. The first-match arrow has served its purpose. The player sees the arena banner and timer again, with no persistent reminder of the reward being chased. | server/Match.luau:755–762,815–844 · client/UI.client.luau:1617–1629,2491–2495,2558–2568,2692–2694 |
| 7–8 min | Keep fighting. A fall may mean respawn or elimination. The server tracks minutes, but the playtime goal competes with quests and unlocks when the goal card returns. | server/Match.luau:422–444 · server/Main.server.luau:195–205 · shared/Goals.luau:55–128 |
| 8–9 min | Near 8:55 the second clock expires. On an eligible public win, an invite can take the goal's place. On another loss, absent a claimable quest, the first-win card still reads 0/1. | client/UI.client.luau:1994–2008,2103–2112 · shared/Goals.luau:59–77 |
| 9–10 min | Back home, tap the compact goal icon or open MENU to check quests. At nine credited minutes the time gift is nearly earned. At ten it pays automatically and celebrates. There is no scripted exit or guaranteed nearly complete successor. | client/UI.client.luau:374–416,801–834 · server/Profile.luau:1244,1389–1409 · shared/Config.luau:656 · shared/Goals.luau:97–128 |

**Branches that matter.** A busy arena can prevent training. Skip marks it done and returns home in 0.2 s without the completion award (server/Tutorial.luau:61–84,181–203,247–252). PLAY AGAIN bypasses manual mode selection. It waits for home if necessary, delays 0.6 s and drops a still-pending request after 8 s. Replayable results hide after 14 s (client/UI.client.luau:1889–1903,2090–2096,2118–2122,2677–2682).

## HUD count

Count one continuously readable widget per independent status or action in **client/UI.client.luau**, per stable screen. A fighter card is one widget including its meters. Count the goal icon even when collapsed. Exclude other scripts' touch inputs, Roblox controls, transient effects, empty labels, badges within buttons and conditional event/party notices. No widget spans every phase.

| Screen | Count | Evidence in client/UI.client.luau |
|---|---:|---|
| Normal lobby | **4** | Coins, MENU, PLAY, goal. Queue replaces PLAY. Other stat pills hidden (271–282,374–398,1213–1222,2536–2568). |
| Dojo | **4** | Two versus panels, training banner and step card including Skip. Timer blank (2254–2307,2373–2382,2491–2495,2692). |
| Quick Match | **5 solo-filled, 6 full** | Timer + arena banner + one card per fighter. Two fighters instead use two panels for **4**. Phone omits keyboard hint (2243–2251,2369–2400,2491–2495,2568,2692). FFA capacity is four (shared/Config.luau:41). |

## Scorecard

Pass requires the normal flow to deliver the rule. For HUD density include a supported full Quick Match. For return messaging evaluate through first results. Early quitters may never see it.

| Rule | Verdict | Evidence |
|---|---|---|
| Earn a reward before 10 s | FAIL | Starting balance is already owned. Quick Build alone permits 15 s before movement earns anything (client/QuickBuild.client.luau:108–112, server/Tutorial.luau:87–95,139–144). |
| One goal at a time | FAIL | Training gives one instruction, but results can simultaneously ask for a chest claim, show a selected goal and list multiple quest targets (client/UI.client.luau:1996–2007,2063–2067). |
| Next goal always visible | FAIL | After four seconds the lobby card hides its words. Panels and fights suppress it. A win invite can replace it (client/UI.client.luau:375–406,2104–2111,2536–2544). |
| End near a finished goal | FAIL | A 9/10 candidate exists, but claims and first win take priority. At 10/10 it pays out. No exit timing or remaining distance is assured (shared/Goals.luau:59–100, server/Profile.luau:1398–1405). |
| Show a reason to return tomorrow | PASS | First results preview day two's 150 coins whether today's 100 is claimed or pending. The pending branch also directs the player to the chest (server/Profile.luau:1214, shared/Config.luau:713–715, client/UI.client.luau:1998–2008). |
| Friend or human multiplayer by minute five | FAIL | Solo fill supplies two bots. Friends are optional and the results invite depends on a win and eligibility (server/Match.luau:37,965–968, client/UI.client.luau:989–1008,2104–2111). |
| At most five persistent HUD elements | FAIL | The modeled fight meets five exactly. Four-player FFA reaches six by the count above. |
| No text walls | PASS | The required learning path uses short labels and one touch instruction per step. Results are skippable with a separate scrolling detail area, though stacked bonuses risk crowding (client/QuickBuild.client.luau:90–99, server/Tutorial.luau:27–31, client/UI.client.luau:1842–1854,1885–1895,2057–2079). |

## Top five fixes by expected D1 impact

Hypotheses ranked by reach and likelihood of getting a new player to another rewarding round. Sizes describe implementation effort.

1. **M — Give a loss visible progress.** Track two completed public matches for a starter unlock. Show 1/2 after the first regardless of outcome, then surface the nearest remaining earned-progress goal. Touch `src/server/DataService.luau`, `src/server/Profile.luau`, `src/shared/Goals.luau`, `src/shared/Config.luau`.
2. **M — Pay the first 50 earlier.** Move one existing installment to the first server-confirmed build choice or default acceptance. Auto-confirm defaults by five seconds of card time while keeping editing available. Persist once and reconcile the movement payout. Measure join-to-visible-reward including load. Touch `src/client/QuickBuild.client.luau`, `src/server/Main.server.luau`, `src/server/DataService.luau`, `src/server/Tutorial.luau`.
3. **S — Keep one readable objective through replay.** Retain a compact verb and fraction, replace the arena banner with that objective during FFA, and put secondary quest lines behind Details. Combine the timer and objective into one strip for full rooms. Touch `src/client/UI.client.luau`.
4. **S — Show tomorrow's prize before the first queue.** Add a short daily preview to the training celebration using the actual streak state. Distinguish an unclaimed prerequisite from a secured next day. Touch `src/server/Tutorial.luau`, `src/server/Profile.luau`, `src/client/UI.client.luau`.
5. **M — Offer a friend action during the solo wait.** Reuse the invite flow in the queue bar, preserve bot fill and keep the results goal visible. Measure human participation separately from invite taps. Touch `src/client/UI.client.luau`, `src/server/Match.luau`, `src/server/Milestones.luau`.
