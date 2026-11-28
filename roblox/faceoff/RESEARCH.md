# SMASH: Research Notes (2026-11-28)

How this was done:
- **Tools:** I used [youtube-transcript-api](https://repos.ecosyste.ms/hosts/GitHub/topics/youtube-transcript-api) to read video captions and **yt-dlp** to search YouTube and rank results by views. Nearly every "study YouTube" repo is built on these two ([comparison](https://www.firecrawl.dev/blog/best-youtube-transcript-extractors), [yt-transcripts](https://pypi.org/project/yt-transcripts)).
- **Pulled:** the top videos per topic, ranked by view count, with Shorts skipped. That gave 107 transcripts:
  - 20 on Roblox development and game design
  - 20 on retention
  - 20 on gameplay loops
  - 2 on UI
  - 20 on Smash movement
  - 5 on Smash and Sakurai design
- **Gaps:** YouTube rate-limited the caption downloads before UI, monetization and "what makes a game fun" were done. I covered those three from articles, Roblox's Creator Hub docs and GDC material instead (sources at the end).
- **Process:** each topic was read and summarized, then the techniques that several videos agree on were picked out and mapped onto SMASH.

---

## 1. Smash movement and feel (built in this update)

From 20 Smash movement videos plus "How a Super Smash Bros. Fighter is Designed" ([GMTK](https://www.youtube.com/watch?v=_TjTBE9ii8k)), the [Art of Smash beginner guide](https://www.youtube.com/watch?v=ta3L35wsE6o), [Every Advanced Technique](https://www.youtube.com/watch?v=bZ7PAuRa6N8), and [SmashWiki](https://ssbwiki.com/Jump).

| Smash technique | What SMASH does now |
|---|---|
| Movement is a tuned state machine, not a generic walk | A custom controller with acceleration, traction and air drift |
| Initial dash, with instant reversal inside it (dash dance) | A 0.25s dash at 115% speed; reversing during it is instant |
| Reversing out of a run costs a skid | Skid braking with a lean-back pose |
| 3-frame jumpsquat | A 0.05s crouch before every jump |
| Short hop (tap) vs full hop (hold) | Short hop is 68% of the jump speed |
| Run momentum carries into the air; air speed is lower than ground speed | Air drift capped at 78% of run speed; carried speed fades slowly |
| Heavy, fast falls | Gravity 110 → 140, with a fall speed cap |
| Fast-fall: press down after the peak | Fast-fall to 118 studs/s, with a tuck pose |
| Air jumps steer and get a bit lower | Each air jump changes direction and is 8% lower than the last |
| Hitstop: both freeze and the victim shakes | Hit freeze on both fighters; the victim shakes (added last update) |
| Landing poses, double-jump flips | Landing squash, front flip on air jumps, a real run cycle |
| Input leniency | Attacks pressed up to 0.12s early fire as soon as they're ready |
| Small hits flinch, big hits launch (tumble threshold) | Added last update |

**Still to do from the Smash research**, ranked:
1. Ledge grab, with a short invincible window.
2. Tech roll when hitting the ground while tumbling.
3. Landing lag on aerial attacks.
4. Dodges get slower if spammed.

---

## 2. What the top videos agree on (dev, retention, loops)

Recurring principles across many of the top videos:
1. **The idea and loop come before polish.** Retention beats graphics. ([Why Roblox games blow up](https://www.youtube.com/watch?v=Y93DRfB-Deo), [How to make a popular Roblox game](https://www.youtube.com/watch?v=Le4QhC3dDGk))
2. **Roblox ranks games** on session length, day 1, 7 and 28 retention, and clean monetization. Only players from "Recommended for you" count. ([Roblox changed the algorithm](https://www.youtube.com/watch?v=KtWaBC-bW7E))
3. **The first 30-60 seconds decide everything.** Get players playing immediately, with as little tutorial as possible.
4. **Juice on every action:** sound, visual feedback and camera shake.
5. **Ship small, then iterate on data.** Change one thing, measure for 1-2 weeks, keep it or revert it. ([Improve your game stats](https://www.youtube.com/watch?v=HFcegpPPvpI))
6. **Copy what works, then add a twist.** SMASH is "Smash + build your fighter".
7. **Layered loops:** a seconds-long core (fight), a 10-minute loop (match, coins, parts), and a long loop (Star Road, ranks, story). ([How gameplay loops keep you playing](https://www.youtube.com/watch?v=Sk-nbAtIUko))
8. **Pair snowball loops with comeback loops** so losing never spirals. ([Feedback loops](https://www.youtube.com/watch?v=H4kbJObhcHw))
9. **Collecting needs a visible destination.** ([Loops vs chains](https://www.youtube.com/watch?v=6SYX17NzNqE))
10. **Co-play with friends is a ranking signal** and multiplies growth.
11. **A real gameplay video on the game page** gave +31-39% playtime in Roblox's own test.
12. **Ads seed data but can't save a weak game.** Fix the funnel first.

**UI** ([Roblox cross-platform UI](https://create.roblox.com/docs/ui/cross-platform-design), [DevForum UI tips](https://devforum.roblox.com/t/3074034)):
- Design for mobile first.
- Size with scale and constraints.
- Keep the bottom corners free for the default touch controls.
- Make touch buttons at least 44 px.
- Keep a clean HUD during fights.

**Monetization** ([Roblox monetization](https://create.roblox.com/docs/en-us/production/monetization), [paid random items](https://create.roblox.com/docs/production/monetization/paid-random-items), [Creator Rewards](https://create.roblox.com/docs/creator-rewards)):
- Passes for one-time perks, developer products for repeat buys, plus a starter pack.
- Any paid random item must show its odds. SMASH has none, which is good.
- Daily-engagement rewards pay when spenders play 10+ minutes, so retention also means revenue.

**What makes a game fun:**
- Sakurai's **risk and reward**: every strong move has a cost ([GDC 2004](https://gamedeveloper.com/marketing/postcard-from-the-gdc-2004-masahiro-sakurai-on-risk-and-reward)).
- **Game feel**, or real-time control that feels good ([Swink](https://archive.org/details/game-feel)).
- **MDA:** design the feeling first ([MDA paper](https://users.cs.northwestern.edu/%7Ehunicke/MDA.pdf)).
- Short matches, instant rematches, and surprise.

**Top earners** (TikTok estimate, unverified):
- Steal An Egg, Steal a Brainrot and Grow a Garden: collect, steal and grow loops.
- Murderers VS Sheriffs and Blade Ball: quick PvP rounds.

SMASH sits in the quick-PvP lane, with collecting (parts) on top.

---

## 3. SMASH: what's already right

All of these match what the research recommends:
- physical lobby
- free Star Road
- daily streak and quests
- win streak bonus
- ranks
- bots that join after 12 seconds (no empty queues)
- story mode with part drops
- 216 build combinations
- honest shop with no loot boxes
- starter bundle

## 4. Recommended next changes (ranked by impact)

| # | Change | Why (source) | Effort |
|---|---|---|---|
| 1 | **Play with friends:** invite button, party queue, 2v2, private-match codes, and a coin bonus for playing together | Co-play is a ranking signal and the biggest missing piece | M |
| 2 | **First 60 seconds:** drop new players into a guided bot fight within seconds (one mechanic at a time), with the shop after their first win | Retention videos, Roblox onboarding funnels | M |
| 3 | **Game-page video and thumbnails:** record a real ring-out combo and test 2-3 thumbnails | +31-39% playtime in Roblox's test | S (you do this in the Creator Dashboard) |
| 4 | **A reason to return in week 2 and 4:** rotating weekly challenges, a seasonal Star Road, and a free daily spin with odds shown | 28-day ranking windows | M |
| 5 | **Comeback loop:** more XP and coins for close losses, and gentler bots for brand-new players | Feedback-loop videos | S |
| 6 | **Build goal in the Forge:** "47/216 combos discovered" and set bonuses | Collecting needs a destination | M |
| 7 | **Forgiving daily streak:** a missed day pauses the streak instead of resetting it | The honest-retention video argues against punishing streaks | S |
| 8 | **2x Coins pass at 99-149 R$** and a "double this match's coins" product | Mid-price gap in the shop | S |
| 9 | **Tracking:** day 1/7/28 retention, the onboarding funnel, and time from queue to fight | Change one thing at a time and measure it | S |
| 10 | **Smash extras:** ledge grab, tech roll, landing lag | Smash research | M |

**Excluded on purpose:** advice from some videos to use fake timers, fear of missing out (FOMO), paid spins or crates, confusing currencies, or "whale" targeting. Most players are kids, and Roblox forbids misleading offers.

---

## Sources
Smash: https://ssbwiki.com/Jump · https://www.ssbwiki.com/Short_hop · https://www.youtube.com/watch?v=_TjTBE9ii8k · https://www.youtube.com/watch?v=ta3L35wsE6o · https://www.youtube.com/watch?v=bZ7PAuRa6N8 · https://www.youtube.com/watch?v=YT1917eRGFw · https://www.youtube.com/watch?v=L30sLmV3Dps

Design, retention and loops: https://www.youtube.com/watch?v=HFcegpPPvpI · https://www.youtube.com/watch?v=KtWaBC-bW7E · https://www.youtube.com/watch?v=Y93DRfB-Deo · https://www.youtube.com/watch?v=Le4QhC3dDGk · https://www.youtube.com/watch?v=hbzGO_Qonu0 · https://www.youtube.com/watch?v=Sk-nbAtIUko · https://www.youtube.com/watch?v=H4kbJObhcHw · https://www.youtube.com/watch?v=6SYX17NzNqE · https://www.youtube.com/watch?v=xznspQkSD6c

UI, monetization and fun: https://create.roblox.com/docs/ui/cross-platform-design · https://create.roblox.com/docs/en-us/production/monetization · https://create.roblox.com/docs/production/monetization/paid-random-items · https://create.roblox.com/docs/creator-rewards · https://devforum.roblox.com/t/3074034 · https://users.cs.northwestern.edu/%7Ehunicke/MDA.pdf · https://archive.org/details/game-feel · https://gamedeveloper.com/marketing/postcard-from-the-gdc-2004-masahiro-sakurai-on-risk-and-reward

Tools: https://www.firecrawl.dev/blog/best-youtube-transcript-extractors · https://pypi.org/project/yt-transcripts · https://github.com/dparedesi/YTScribe

## Dev tools study (what pro Roblox teams use, and what SMASH adopted)
Sources: Roblox's official Studio guides (analytics, configs, unit tests); create.roblox.com docs (Configs, Experiments,
AnalyticsService event types); DevForum threads on ProfileStore, Knit, Wally, Blink and Zap; and StyLua, rbxcloud and
Jest-Lua docs.

**Adopted this round**
| Practice | Why top teams use it | In SMASH |
|---|---|---|
| ConfigService live configs and Experiments | Tune balance, run events and kill switches without republishing; A/B test changes | `src/server/LiveConfig.luau`: 14 keys (Super, stamina, weapons, coin multiplier, video ads). Defaults come from Config.luau |
| AnalyticsService funnels, economy and custom events | See where players drop off, and where coins come from and go; it also feeds Experiments | `src/server/Analytics.luau`: Coins economy, a 6-step onboarding funnel, a MatchFlow funnel and 3 custom events |
| Per-player remote rate limits | The standard anti-exploit practice: spam is ignored, not processed | `src/server/Guard.luau`: a token bucket per remote. Every RemoteEvent and RemoteFunction is guarded |
| Unit tests | Catch data typos and logic bugs before players do | `tests/`: Roblox's built-in harness. 28 tests: Guard, LiveConfig, Format and Config integrity |
| CI on every push | Lint and build can't silently break | `.github/workflows/smash-ci.yml`: selene plus rojo build, with versions pinned in aftman.toml |

**Considered, not adopted (yet)**
- **Wally with Trove or Janitor:** worth it once we need outside packages. Today there's no dependency to manage.
- **ProfileStore:** the community standard for saving. Our session-locked DataService already does the same job, so we won't rewrite it.
- **Knit:** considered outdated by the community. Plain modules (what we use) are the current advice.
- **Zap or Blink (typed buffer networking):** for very high remote traffic. Our remotes are small and now rate limited.
- **StyLua:** a formatter. Adding it would reformat every file in one huge diff, so it can come later.
- **rbxcloud:** publishes the place from CI. Useful once the game is published and you're comfortable storing an Open Cloud API key as a GitHub secret.
- **Cmdr:** an admin console. Useful for QA, but it must be locked to your UserId.
- **MicroProfiler habit:** profile on a real old iPad before each release, not on a PC.

