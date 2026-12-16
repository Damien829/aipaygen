# SMASH | Session 1 phone audit, v52

**3/8 pass, up from 2/8.** Full Quick Match now fits the HUD limit. The largest improvement for a losing player is visible progress after round one. The remaining break comes after Titan unlocks, when a player with two losses can go straight back to a 0/1 target.

Static review of local origin/main at ae5ef875a3a5. Paths below start in roblox/faceoff/src. As in SESSION1_AUDIT.md, assume a fresh touch profile, responsive load, completed Dojo, solo Quick Match, two long losses and a manual replay. Include normal defaults such as letting Quick Build expire. Times start at join. These are modeled paths, without device timing or retention data.

## Scorecard

| Original rule | v52 | What the player gets |
|---|---|---|
| Earn a reward before 10 s | FAIL | A successful fighter or color tap can pay immediately. FIGHT or timeout also qualifies. Quick Build and Move share one saved 50-coin payment. But the eight seconds start at card display and ignore JoinClock. Two seconds of startup already exhaust the margin before confirmation and display. This is a timing risk, not an observed late payment. client/QuickBuild.client.luau:76–112, shared/QuickBuild.luau:1–6, server/Main.server.luau:146–159,181–183, server/Tutorial.luau:31–35, server/TutorialRewards.luau:3–12, client/UI.client.luau:2737–2745 |
| One goal at a time | FAIL | Results now open with one selected goal. Chest and quest updates sit behind Details. Earlier, the ordinary unclaimed-chest celebration still tells the player both to press PLAY and to claim the lobby chest. server/Tutorial.luau:87–93, shared/DailyPreview.luau:3–7, client/UI.client.luau:1845–1852,2000–2011,2068–2072,2105–2109 |
| Next goal always visible | FAIL | The compact objective survives queue and FFA, and a win invite only uses an empty result slot. Opening MENU after round two still hides the objective, as do celebrations. shared/Goals.luau:149–163, client/UI.client.luau:2111–2115,2509–2516,2554–2565,2619–2628 |
| End near a finished goal | FAIL | The first public loss shows 1/2. The second awards Titan if unowned. A claim or first win then outranks even 9/10 minutes, and the time gift pays automatically at ten. server/StarterGoal.luau:6–19, shared/Config.luau:665, shared/Goals.luau:59–86,108–115, server/Profile.luau:1417–1421 |
| Show a reason to return tomorrow | PASS | Completed training now previews the next coin amount before queueing. The wording changes if today's chest is pending. Results retain the preview in Details. server/Tutorial.luau:87–93, server/Profile.luau:741–744, shared/DailyPreview.luau:3–7, client/UI.client.luau:2004–2012,2105–2109 |
| Friend or human multiplayer by minute five | FAIL | Eligible players can invite during the wait. A tap opens an invite flow. Nobody has to join before the solo queue fills with two bots after 12 seconds. client/UI.client.luau:1611–1632, shared/Config.luau:39–41, server/Match.luau:36–38,965–968 |
| At most five persistent HUD elements | PASS | Four fighter cards plus one clock/objective strip. The separate FFA timer is hidden. client/UI.client.luau:2401–2419,2509–2516,2715, shared/Config.luau:41 |
| No text walls | PASS | Two build rows, one touch cue per training step and optional results detail keep the required reading short. client/QuickBuild.client.luau:91–100, server/Tutorial.luau:41–45, client/UI.client.luau:1835–1852,2068–2072,2105–2109 |

## Ten-minute replay and HUD check

- **0–2 min** Choose a fighter and color, then walk, jab and knock the robot off. An early +50 replaces the movement payment. The return preview appears before PLAY.
- **2–5 min** Queue at about 2:00. With 12 seconds to bot fill and a three-second countdown, play begins around 2:15. The strip shows the clock and Titan target. Both opponents can still be bots at 5:00.
- **5–9 min** A 180-second round ends near 5:15. Results refresh to 1/2 when the server snapshot arrives. Requeue at 5:40 and the second timeout lands near 8:55. See shared/Config.luau:13–16,39 and client/UI.client.luau:2619–2628.
- **9–10 min** Titan is earned. With no claim ready and no wins, the next instruction is to win a first match. Opening MENU removes the strip precisely when the player may want to check that target.

Using the original widget convention in client/UI.client.luau, lobby has four (coins, MENU, PLAY, objective). Queue replaces PLAY with the status/Leave bar and adds one eligible invite for five (271–282,1603–1613,2555–2563,2577–2585). Dojo has four (two panels, banner, step card including Skip, 2291–2353,2391–2401,2504). Solo-filled FFA has four and full FFA five. As before, exclude touch controls, transient effects and conditional event/party notices.

## Top three remaining fixes

1. **Keep the second loss close to another reward.** In shared/Goals.luau, after starter completion and ready claims, prefer an unpaid 9/10 time gift over zero wins. Test 1/2 starter, two losses at 9/10 and the paid state. Keep payouts unchanged.
2. **Separate payment timing from editing time.** In client/QuickBuild.client.luau and server/Main.server.luau, request the existing once-only payment on first accepted choice or by seven seconds from JoinClock, immediately if already late. Preserve eight seconds of editing. Check no-tap, late-load and repeated-tap paths against the visible +50 timestamp and saved balance.
3. **Give the training celebration one action.** In shared/DailyPreview.luau, phrase the pending chest as a condition for tomorrow's amount. Leave PLAY as the only instruction. Test both claim states and streak rollover with the existing preview calculation.
