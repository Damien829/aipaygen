# SMASH instance streaming pilot

Proposal only. Keep streaming off until the client fixes and transition checks pass.

## Settings and ownership

In default.project.json set Workspace StreamingEnabled=true, ModelStreamingBehavior=Improved, StreamingMinRadius=64, StreamingTargetRadius=256, StreamOutBehavior=Opportunistic and StreamingIntegrityMode=PauseOutsideLoadedArea. The first stage is at (1400,80,0), then every 600 studs (server/Arena.luau:113). Test 256 to avoid requesting adjacent stages by default. The target is a buffer, not a residency guarantee.

- Set Model.ModelStreamingMode=Atomic on each completed Arena model before parenting (:114–212). Include collision, soft platforms and movers. Later additions such as halos need independent guards. Keep Arenas a Folder. Use separate Atomic models for each lobby station, Club activity and Playground obstacle with its landing surface. Keep unrelated scenery Nonatomic.
- No global Persistent models initially. Persistent stays for everyone after initial delivery. Reserve PersistentPerPlayer for a small essential model if tests require pinning it for selected players (AddPersistentPlayer on entry, RemovePersistentPlayer on exit). Others receive it atomically. Neither mode supplies distant physics.
- Optional SLIM beta in a published Team Create place only. Set Model.LevelOfDetail=SLIM on authored static landmarks and Workspace.EnableSLIMAvatars=Enabled for distant R15 players. Skip runtime builds, moving scenery and humanoid models for model SLIM. Stand-ins provide visuals only.

## Transitions

After Arena.Build (server Match:729, Story:196, Tutorial:195, Raid:298), before the first spawn/bench move, have the server call player:RequestStreamAroundAsync(ctx.Origin, 5) concurrently per entrant. Repeat at the destination before distant lobby returns (Match:1069–1087, Main.server:374), remote Club/Lava warps and distant camera cuts. Skip same-stage respawns. For sustained remote viewing add a replication focus on a stage part before switching and remove it on switch, exit or teardown.

Requests yield and can finish incomplete. Hold movement and countdown until the client sees the correct round's model and landing floor. Bound the wait, recheck membership and round ID after yields, retry once then cancel to a verified safe spawn. Keep authority on the server. Send stable fighter IDs and resolve again on arrival since missing remote instance arguments can arrive nil.

## Client audit

References under src/client omit .client.luau. No direct Arenas, Club or Playground child lookup or separate spectator script found.

| Sites | Risk and required handling |
|---|---|
| Intro:196,216,243 · Labels:14–26,36–44,95–113,122–124 · UI:2504–2509 | Lobby can exist before tour scenery, signs or Logo. Skip unloaded shots, refresh labels on arrival/removal alongside the 10s scan, retry logo binding and retain sign revalidation. Rebind head tags after respawn. |
| Effects:613–618,641–646,687–690 | State can precede StarRoad tiles and prompts. Replay current state on descendant arrival. |
| Club:31–48,63–80,305–332 | Trampoline and DanceTile arrays only append. Remove stale entries and deduplicate to prevent phantom bounces or frozen lights. Check booth before camera cut. |
| Playground:45–58,77–82,145 | Missing floor suppresses PlayBounce/PlaySlide. PlayStar already refreshes both ways. Guard late lights. |
| Control:220,615,651–665,686,879 · shared/Movers.luau:31–35 | Missing SoftPlatform or ray hits break landing/drop-through. MovingPlatform rescans each step. Verify attributes, clock phase and collision on re-entry. |
| Control:365–366,954–955,962–999,1058–1059 · OffScreen:32,139–153,213–238 | Missing opponents impair targeting, Super follow, spectator framing and bubbles. Keep origin fallback, discard detached roots and rebuild indicators. |
| Animate:235–242,306–312,484–514,524–552,585 | FX/LocalFX exclusions tolerate absence. Missing ground or Fighter/NpcFighter rigs can cause false airborne poses or lost animations. Retain removal cleanup and rebind complete rigs. |
| Effects:249–252,550–601,725–739,775,871–877,915–944 | Reapply AdSpot and FutureFX idempotently. Clear PopSign state on removal. Spin/Sweep/RainbowPart, AdBlimp and FutureMover already track both directions. Fighter scans cover resident rigs only. |
| Effects:78–103,367,455–475,519–534 · UI:2376–2394,2730,2770 · ShareKO:152 | Missing model/head references lose effects or misidentify events. Skip stale visuals and use IDs for attribution. |
| StoreShots:22–45,95 · Showcase:90–131,261–268 · Perf:26–29 | Fighter photos and opponent clones can be incomplete. Skip absent subjects. Local stage survives streaming. Keep initial scan plus DescendantAdded for returning parts. |

## Acceptance checks and savings

- Compare off/on with identical populated slots on low-memory mobile and simulated slow connections. Record client memory (MB), resident parts, join time and transition stalls before and after repeated round trips.
- Exercise all four entry paths, simultaneous matches, slot reuse, failed loads, KO/bench viewing, camera return and disconnect. Require solid landings, synchronized movers and no stale focus.
- Revisit lobby, Club and Playground twice. Check signs, prompts, stars, bounce, slide, lights, effects and cameras for omissions or duplicates.
- Expect roughly 100–160 fewer resident parts per distant active arena after eviction. With four active and one nearby, that is 300–480 parts (75% of equal-sized arena geometry). Shared assets remain cached. Measure total MB separately. Server arena memory is unchanged by client eviction.

[Instance streaming](https://create.roblox.com/docs/workspace/streaming) · [Player requests](https://create.roblox.com/docs/reference/engine/classes/Player#RequestStreamAroundAsync) · [SLIM](https://create.roblox.com/docs/workspace/streaming/slim)
