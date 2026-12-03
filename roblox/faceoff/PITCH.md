# SMASH: pitch

**Hook (12 words or fewer):** Build your fighter, smash friends off the stage, climb the Star Road.

**Title:** `SMASH` (5 characters, no IP). Event tag slot: add the running free event to the title while it's live, e.g. `SMASH [🪙 COIN WEEKEND]`, and take it off when it ends. Events live in `Config.Events`.

**Genre tags:** Fighting / Action, platform fighter (Smash-style knockback: the more % you have, the farther you fly).

## Store card (rubric R1.2, R1.3)

- **Icon subject (one sentence):** one chunky toy fighter mid-punch, close-up, with a big gold "POW!" burst behind it on a bright blue background. No text.
- **Money shot (first thumbnail):** two fighters on a sunny floating stage. One is flying off the edge with a big red "150%" over their head, and the other is in the final punch pose.
- **Other thumbnails:** (2) the Part Forge: the same fighter with three different heads, from small to huge. (3) Friends together in the Playground and Social Club. (4) The Star Road, with gold tiles leading to a reward.
- **Description: 3 features that are all in the first session:**
  1. Punch, kick and knock other fighters off the stage. Your damage % shows on screen.
  2. Mix and match heads, arms and legs, and paint your fighter.
  3. Free rewards: a daily chest, quests and the Star Road, plus a playground with hidden stars in the lobby.

The promise matches the first minute: a 7-second tour, then a 3-step first fight (walk, hit, knock it off), then PLAY.

## Free path for every paid item (rubric R5.4)

Nothing is random and nothing is required. Every paid item is a shortcut or a look.

| Paid item | What it gives | How to get it free |
|---|---|---|
| VIP (99 R$) | +50% coins and Star XP, gold name, Royal paint | Coins and XP come from every fight, quest, the daily chest and the Star Road. Royal is one of several paints; the others are bought with coins. |
| Star Boost (75 R$) | 2× Star XP | The Star Road is free for everyone; you just climb it slower. |
| Coin packs (15 to 199 R$) | Coins | Fights, quests, the daily chest, playground stars (50 a day) and Coin Weekend (+50% every Saturday and Sunday). |
| Starter Bundle (49 R$, once) | Blaster Head, Turbo Wheels, Chrome paint, 1,000 coins | Blaster and Wheels are 500 coins each at the Part Forge. Chrome is 400 coins, and the tutorial alone pays enough for it. |
| Second Wind (15 R$) | Refills lives in a story fight | Story fights can be retried for free any time. |
| Gold, Galaxy and Rainbow paint (49 to 59 R$) | Looks only | Lava, Toxic, Chrome and other paints cost coins; no paint changes damage. |

The free daily spin shows its exact odds and costs nothing. No random item is ever sold.

## Size

About 1,700 3D parts in the lobby (measured in play), under 5,000, so `StreamingEnabled` isn't needed yet. Lobby draw calls are about 250 (measured with SceneAnalysisService).
