# Model and contributor coordination

The [review tracker](REVIEW_TRACKER.md) is the authoritative issue ledger. This guide defines how humans and models claim work, record fixes, verify results, and leave a usable handoff. It applies to authorized work; the current user's scope and instructions take precedence.

## Start here

1. Read [AGENTS.md](../AGENTS.md), this guide, [the tracker](REVIEW_TRACKER.md), [CONTRACT.md](../CONTRACT.md), and [CODE_BEST_PRACTICES.md](CODE_BEST_PRACTICES.md). Before you change how squads move or fight, read [ARMA_AI_NOTES.md](ARMA_AI_NOTES.md): what the engine does by itself, as measured in the game.
2. Fetch the current default branch and inspect your working tree, branch, and current instructions. The initial review examined `01e0eeda58fbc5e109cd4d31025ac5013d8b14bb`; it does not establish the state of later commits or alternate branches.
3. Search existing F/I/R records and history before creating a finding. Reproduce or revalidate the finding against the branch you intend to change. If it is already fixed elsewhere, record the commit and whether that fix reached the target branch.
4. For review-only or documentation-only requests, record findings without implementing gameplay changes. A tracker entry does not authorize additional work by itself.

## Claims and concurrent work

Use the tracker record's Owner, claim token, UTC claimed-at/expiry, work branch/PR, and history fields. A useful token is `actor/session-or-chat-id`; do not include secrets or private conversation contents.

- Before coding, persist the claim on the shared coordination branch (the repository's current default branch unless the maintainer designates another). A claim only in a private checkout is not visible to other models.
- Record a concrete expiry or next check-in time, and renew it with a history entry during long work. These are advisory coordination records, not a locking service.
- Claim only the scope you are working on. For overlapping source files or dependent findings, identify the overlap and agree on one owner or split responsibilities visibly in the ledger.
- If another unexpired claim exists, choose other work or coordinate with its owner. Do not silently overwrite it. Reclaim an expired/abandoned claim only after checking the latest record/branch/PR and logging why.
- Preserve other contributors' rows and code. Refresh the shared branch immediately before writing tracker updates; use normal conflict resolution or a compare-and-swap/fast-forward update. Never force-push away others' work.
- Parallel topic branches do not automatically synchronize their Markdown copies. Reconcile claims/history from the latest shared tracker when preparing or merging changes.

## Status lifecycle

| Status | Meaning and required evidence |
|---|---|
| OPEN | Actionable bug/improvement; no active implementation claim. |
| NEEDS_REPRO | Investigation or disputed behavior awaiting evidence. |
| IN_PROGRESS | Owner, claim token, work branch, and next check-in/expiry recorded. |
| IN_REVIEW | A concrete patch/PR exists; target branch has not yet received the fix. |
| BLOCKED | State the blocker, attempted work, dependency, and next action; keep or release the claim explicitly. |
| FIXED | Implementation landed on the recorded target branch. Fill Fixed on/by and Fix commit/PR; check implementation. Record tests run and tests still pending. |
| VERIFIED | Acceptance checks passed at the recorded commit. Fill Verified on/by, verified commit, environment and evidence; check verification. |
| DEFERRED | Deliberate scope/priority decision with reason and revisit condition. |
| NOT_A_BUG | Evidence disproves the report or establishes intended behavior; retain the report and rationale. |
| DUPLICATE | Link the canonical record; preserve this ID and discovery date. |

A fix on a topic branch can be tested, but does not make the target branch FIXED. FIXED does not imply runtime verification. A later regression returns the same record to OPEN/NEEDS_REPRO with a dated regression note and affected commit; link a separate record only for a distinct root cause. Preserve earlier fix/verification events in history.

## Dates, evidence, and closing work

Use calendar dates `YYYY-MM-DD` in America/Chicago for discovery, fixes, and verification. Use exact ISO 8601 UTC timestamps for claims and concurrent check-ins. Do not reconstruct an unknown time; record only the date that is known. The original findings were discovered on **2026-11-03**. Unknown/future values stay `—`.

For every attempt:

1. Preserve the original discovery date and source links. Update Last assessed code to the exact commit inspected and explain changed conclusions in history.
2. Record expected versus actual behavior, setup, relevant settings, and the reproduction or test command. Pin source references to commit SHAs; mutable branch line numbers can drift.
3. Use the existing HEMTT project for relevant build checks, for example `hemtt build`. Record the actual HEMTT/Arma version and whether tools were available. Do not label a skipped build as passed.
4. For gameplay, run the relevant acceptance scenarios in Arma with `-showScriptErrors`, inspect the RPT, and record map, mission/scenario revision, server mode, mod list/settings, tested commit, steps, and results. Add a dedicated-server/multiplayer check when ownership/networking is affected.
5. A static trace, delimiter scan, or JavaScript expression model is useful evidence but is not an Arma runtime test. If the fix landed but runtime access is unavailable, leave it FIXED and state exactly what remains.
6. Once landed, fill the fix date/author/commit and check implementation. Once verified, fill the independent verification fields, check the acceptance boxes that actually passed, then mark VERIFIED.
7. Release or renew the claim, update Last updated, and append the transition and evidence to history. Keep code, tracker, CONTRACT/settings docs, and PR descriptions consistent.

Improvements can have documentation/build-specific acceptance checks instead of gameplay checks. For NOT_A_BUG/DUPLICATE/DEFERRED, leave fix fields and implementation checkboxes unset unless a real change landed; put the resolution and supporting evidence in history. Acceptance boxes describe completed checks, not plans.

## Initial documentation handoff — 2026-11-03

- **Author:** Codex.
- **Work completed:** Imported 9 source-supported bugs, 5 improvement proposals, and 2 unconfirmed runtime investigations; preserved the original review and added this workflow.
- **Code reviewed:** `01e0eeda58fbc5e109cd4d31025ac5013d8b14bb` on `claude/arma3-ai-coordination-qilgd4`.
- **Changes in this handoff:** Documentation only. No mod fixes or implemented/verified claims.
- **Validation available:** Original 101 source blobs matched their Git hashes; 90 function registrations and references resolved; a lightweight delimiter scan passed; four small expression counterexamples were exercised.
- **Not run:** HEMTT/PBO build, Arma missions, multiplayer acceptance, or performance benchmark.
- **Claims:** None. Bug/improvement records start OPEN; R01/R02 start NEEDS_REPRO.
- **Suggested next work if fixing is authorized:** Revalidate F01 and F02 first, then coordinate F03/F04 because they share garrison-reservation logic.
- **Next contributor:** Record your actual branch/commit, claim the chosen item, and attach evidence. Do not assume this handoff describes later code.

Append dated handoffs or keep linked session notes below. The tracker records remain authoritative for individual findings.

## New-record template

Use the next unused ID and add an index row in REVIEW_TRACKER.md. Replace placeholders with evidence; keep unknown dates/commits as `—`.

```markdown
<a id="fNN"></a>

### FNN · P2 · Concrete observable problem

| Field | Value |
|---|---|
| Type | BUG / IMPROVEMENT / INVESTIGATION |
| Status | OPEN / NEEDS_REPRO |
| Found on / reported by | YYYY-MM-DD / actor |
| Last updated | YYYY-MM-DD |
| Confidence | Source trace / runtime reproduced / unconfirmed; limitations |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | branch |
| Last assessed code | exact commit link |
| Work branch / PR | — |
| Fixed on / by | — / — |
| Fix commit / PR | — |
| Verified on / by | — / — |
| Verified commit / environment / evidence | — / — / — |
| Related records | — |

- [ ] Implementation or resolution landed and is linked.
- [ ] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** Specific trigger, expected behavior, actual behavior.
**Evidence:** Commit-pinned source link, trace, log, or test result.
**Reproduction:** Setup, settings, steps, and whether actually executed.
**Suggested change:** Direction only; distinguish suggestions from implemented work.

**Acceptance checks for closure:**

- [ ] Observable regression case passes.
- [ ] Relevant existing behavior remains valid.

**Activity and decision history:**

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| YYYY-MM-DD | actor | Created → OPEN | Finding and evidence. |
```

## Handoff template

```markdown
### YYYY-MM-DD — actor/session

- Authorized scope:
- Start branch/commit and resulting branch/commit:
- IDs claimed and claim expiry:
- Work completed and decisions:
- Tests actually run, environment, results, evidence:
- Tests not run / remaining uncertainty:
- Status transitions and fix/PR references:
- Blockers / dependencies:
- Claim released or next check-in:
- Concrete next step:
```

## Historical review policy

The [dated initial review](reviews/2026-11-03-initial-review.md) records what was known then. Keep it as a historical snapshot; record later fixes, corrections, dismissals, and regressions in the live tracker with evidence. Add dated reviews under `docs/reviews/` for future audits and link their findings to existing IDs. Do not rewrite the snapshot to make old findings look verified or fixed.

## Second review handoff — 2026-11-03 (Codex)

- **Authorized scope:** Additional review and documentation of new findings; no mod fixes.
- **Assessed branch/commit:** `claude/arma3-ai-coordination-qilgd4` at `564dd8ce56e7ca1840fde15871d0ccb9cc415985`.
- **Added records:** F10–F13 and I06–I07; all OPEN, found on 2026-11-03. Prior record statuses and histories are preserved.
- **Evidence:** [Dated second review](reviews/2026-11-03-second-review.md), source traces, addon blob comparison, and small arithmetic counterexamples.
- **Validation not run:** HEMTT/PBO, Arma gameplay, multiplayer, and performance checks.
- **Claims:** None active; ownership remains Unassigned.
- **Next step if fixes are authorized:** Revalidate the relevant record at the latest commit, then claim it. F10/I06 share release/restoration code; F13/I07 share objective/base concerns. Existing P1 findings F01/F02 remain higher priority.

## Implementation start — 2026-11-04

Sol coordinates three Luna work packages for F02/F09/F10/F11/F12/F13. [Concrete plan](plans/2026-11-04-ai-reliability.md). Branch `codex/ai-reliability-luna-2026-11-04` builds on PR #4 head 73f2339. Claims expire 2026-11-05T09:15:40Z; status IN_PROGRESS. Runtime validation is pending.

### 2026-11-05 — Claude (Opus 5.5), branch consolidation and AI reliability

- **Authorized scope:** Repository owner asked to conform all branches into one line, then work on the AI; review with a Haiku swarm for lean, fast, correct code; Arma available for testing.
- **Start → result:** `claude/arma3-ai-coordination-qilgd4` @ `2c77dc8` → `claude/conform-branches` (merges PR #4/#6 line `34f48fd` and `claude/dazzling-hypatia-94s12g`; ports `claude/replan-on-contact`).
- **Branches:** `fix/ai-stuck-garrison` and `codex/ai-reliability-luna-2026-11-04` are ancestors of `claude/ecstatic-mayer-ambvf2` (fully merged). `claude/replan-on-contact` and `claude/jev-commander` are prefixes of `claude/jev-general`; their replan feature is ported, their alternative Jev "general" design (PR #3, closed) is superseded by the PR #4 Jev advisor and not merged. `codex/reactive-army` (PR #1) predates the 2026-10 rewrite of the mod and is not mergeable; its observation-expiry idea is covered by F08 and stale-contact handling.
- **Claims:** Luna work packages A–C (F02, F09–F13) had no pushed implementation; taken over on the owner's instruction before the 09:15Z expiry, recorded in the tracker histories. All claims released on hand-off to review.
- **Work completed:** F02, F03 (residual), F04, F07, F08, F09, F10, F11, F12, F13 → IN_REVIEW. F01, F05, F06 revalidated: already fixed on the PR #4 line. Replan-on-contact ported (default `replanMinInterval` 10 s).
- **Reviews:** Haiku correctness swarm (34 bounded checks + 2 refuters each) and lean/fast swarm (51 inspectors + 2 refuters each); every survivor re-checked by hand, fixes in `a399943`, `28b756a`. Recurring false positive: `sleep` inside a `waitUntil` condition — valid, confirmed in-engine.
- **Tests run:** `hemtt check` 0 errors (54 pre-existing style warnings). Arma 3 2.22.154089 dedicated server, VR, `tests/run-arma-tests.sh` (`tests/missions/aic_regression.VR`): 44/44 checks pass on the fix branch, no script errors; the same tests on `34f48fd` fail 13 (F02, F07, F08, F10, F11, F13, replan), so they discriminate. Soak with two live commanders (see PR for the long run).
- **Not run:** F03/F04/F09/F12 scenario tests (covered only by the soak's no-error run), multiplayer/headless-client checks, Jev live API.
- **Next step:** Review and merge the PR into the default branch; then mark records FIXED, and VERIFIED where an independent run of `tests/run-arma-tests.sh` passes. Add scenario tests for F04/F09/F12.

### 2026-11-05 — Claude (Opus 5.5), transport review, paradrops and digging in

- **Authorized scope:** Owner asked to review how troops are moved and transported, add paradrops from transport planes (parachute provided), and make held places realistic: statics, parked vehicles, patrols, garrisons, roadblocks, refuel points.
- **Start → result:** `claude/arma3-ai-coordination-qilgd4` @ `c0b18d9` → `claude/transport-paradrop-fortify`.
- **Reviews:** Haiku swarm over transport / movement / garrison code (144 agents: 8 scenario traces, 28 per-file checks, 2 mappers, 2 refuters per finding; 25 survivors → 16 fixed, 4 refuted, 5 left as design) and over the new code (239 agents; 52 survivors → fixed, refuted or left as listed in the commit messages). Every survivor was checked by hand. No new tracker records: the fixes are listed per item in the commits.
- **Tests:** `hemtt check` 0 errors (54 pre-existing style warnings). Arma 3 2.22.154089 dedicated server: `aic_scenarios.Stratis` 28/28, `aic_regression.VR` 54/54 (see the PR for the final run), no script errors. The Stratis paradrop ride runs with 20 s cycles; in an earlier run with cycle-only checks the jump depended on the test's 5 s cycle (fixed with the 0.5 s drop watcher).
- **Known limits / not run:** multiplayer and headless-client checks; modded transport planes (only the Apex Blackfish was flown; non-VTOL planes use `landAt` the airport, which a VTOL failed to complete in testing); the camo net waits for a vehicle park; left review items: flight-path detour geometry, convoy separation reset, march state of a deleted group, a NAVAL leader standing on land, a drop zone in trees, a gunner who never reaches his gun.
- **Next step:** review and merge the PR; fly a modded fixed-wing transport (C-130 class) to confirm the runway landing; consider scenario tests for F03 / F04 / F09 / F12.


### 2026-11-05 — Claude (Opus 5.5), bug and scale review, headless clients

- **Authorized scope:** Owner asked for another bug review and for commanders that are efficient with large AI counts; then for headless-client support with the commander staying on the server and its orders sent to the headless clients.
- **Start → result:** `5d35408` (default branch) → `claude/scale-review`.
- **Reviews:** Haiku swarm over every SQF file, a bug lens and a large-AI cost lens per file group, 2 refuters per finding (556 agents; 229 findings, 42 survived a skeptic → 23 fixed, 8 refuted or by design, 11 left; 3 more fixed from findings upheld in an earlier partial tally). Haiku review of the new headless-client layer (56 agents; 22 findings, 12 survived → 9 fixed, 2 refuted, 1 left). Every survivor checked by hand.
- **Measured (Arma 3 2.22.154089, Altis, 154 groups / ~880 units, 10 min, `aic_stress.Altis`):** one commander cycle costs ~70–100 ms of CPU per side (unscheduled), 24–27 cycles per side in 600 s; the server's frame rate is bound by the units' own AI, not the commanders. Server FPS with both commanders: 19 with no headless client, 27 with one (146 of 153 groups, 864 units, at 48 FPS), 28 with two (428 / 430 units each at 45–46 FPS).
- **Headless clients:** new `functions/hc` (AIC_fnc_do / execCmd / cmdTable whitelist, hcBalance, hcLoop / hcAttach / hcReport / hcKnown, groupEvent, nearestEnemy, fromHC). Measured in-engine: a remoteExecCall from a headless client arrives with `isRemoteExecuted` false and `remoteExecutedOwner` 0; a fully killed squad stays in its group (no `Empty`).
- **Tests:** `hemtt check` 0 errors. `aic_regression.VR` 54/54 (HC=0) and 63/63 (HC=1, incl. `t_hc` 9/9); `aic_scenarios.Stratis` 28/28 (one earlier run 27/28: the service-point car not served once, not reproduced); `aic_stress.Altis` 9/9 (HC=0) and 11/11 (HC=2: 428 / 430 units per client at 45–46 FPS, server 28 FPS). No script errors on the server or the headless clients. The test server's `maxPlayers` was 1, which kept a second headless client out; now 4.
- **Left open:** convoy separation is not reset after a march (engine default unknown); a plane's landing order is not cancelled on two rearm edge paths (no confirmed engine call); debug markers rebuilt every cycle (debug only); objectives of a deleted module stay; `jevMaxPerMinute` is read mod-wide (shared extension); a group spawned straight onto a headless client is not split into passengers / crew; squads on a headless client are not split into fire teams.
- **Next step:** merge after review; run a mission with 2–3 headless clients on a multi-core PC; test an editor-hosted (Play in Multiplayer) session with a headless client.

### 2026-11-05 — Claude (Opus 5.5), garrison pathfinding, unit caching, assault review

- **Authorized scope:** Owner asked for garrison men without pathfinding until engaged ("make sure if they get engaged pathing enables"), unit caching, and a review of AI assaults on large positions and captures for realism, tactics and the player's view.
- **Start → result:** `fe1a638` (default branch) → `claude/garrison-pathing`.
- **Garrison pathfinding** (`AIC_fnc_garrisonPath`, setting `garrisonHoldPath`): men at their spot hold it with `disableAI "PATH"`, the leader keeps his; back on at every engagement, new order, release, headless-client handover; held again after 120 s calm for the men still at their spot.
- **Unit caching** (`AIC_fnc_cacheCycle` / `cacheGroup` / `uncacheGroup`, setting `cacheDistance` 2500): parked idle or garrisoned infantry far from players and enemies is stored as data, the leader stays (frozen, damage off), the record keeps its power; back at 0.75 x distance, on any wake or order, and by a 5 s watcher for players / hostile aircraft.
- **Assault review:** Haiku trace of 8 scenarios (88 agents; 35 defects survived a skeptic: 6 refuted (exitWith semantics the brief got wrong, vehicle crews counted twice), 6 doc fixes, the rest fixed or left as below; plus realism concerns acted on). Fixed: reserve of a straight-in assault sent to the objective centre; assault squads "done" at the edge (now sweep to the centre); assault prep fire never fired on an unseen garrison; a dropped assault re-planned at once; shaken test diluted by reserve / support groups; prep-fire requests overwriting each other; running attacks not holding cap slots; late riders dropped at the assembly area during GO; squads in an assault merged at their lanes; capturers re-tasked in the capture cycle (now consolidate 180 s); roles re-issued every cycle while infantry rides (own regression from PR #9); armour-only straight-in U-turn; capture by a single scout (now at least 3 men); the sentry alarm now brings the cycle forward; players hear "Assault on X - going in now".
- **Tests (Arma 3 2.22):** new `t_path` 7/7, `t_cache` 6/6, `t_assault` 7/7 (plan → stage → GO → centre sweep → capture → consolidation in 600 s). Altis stress with caching: 266 men passed through the cache, no squad more than twice in 10 min, cacheCycle 2–4 ms per cycle; server FPS 18 (19 before, within noise: parked squads were already cheap and the war keeps calling them up). Full regression: `aic_regression.VR` 74/74, `aic_scenarios.Stratis` 28/28, VR with one headless client 82/83 → the one miss (`nearestEnemy` from a report whose findNearestEnemy lagged its target list) fixed with a fallback to the nearest reported target, `t_hc` 9/9 after. No script errors.
- **Left open:** reserve sized from the whole pool when garrisons are off (default on: the HQ garrison is the reserve); attack sizing in effective power (urban x1.3); a forced final order to cargo still aboard a flying helicopter (goes with the transport review next); squads on a headless client are not cached in place (taken back to the server first).

### 2026-11-05 — Claude (Opus 5.5), transport review and airlift

- **Authorized scope:** Owner asked for a review of vehicle transport (helicopters, cars) — squads carried properly, the vehicle going home to be used again unless it is an armed vehicle the squad fights with — and for commanders to move large numbers of troops by plane (C-130 class, Blackfish) between airfields where it makes sense (Tanoa).
- **Branch:** `claude/garrison-pathing` (same uncommitted branch as the pathfinding / caching / assault work).
- **Review:** Haiku trace of 6 transport scenarios (80 agents; 30 defects survived a skeptic) and a Haiku review of all new code of this branch (60 agents; 19 survived). Fixed, among others: unarmed transport planes always "out of ammunition" (sent to rearm in a loop, never free); forced dismount out of a pilotless aircraft at any height (now a parachute bail-out, or they ride it down); a helicopter hovering forever over an unusable drop; the one LZ move used up by a failed search; armed carriers going home after a DEFEND drop; men re-assigned to their own vehicle never ordered in; no refuelling for transports at their base; a truck fetching from 8 km for a 3 km trip; low-fuel helicopters given long rides; moving trucks emptied by moveOut; damage from falls / collisions counted as enemy fire (it cancelled a helicopter pickup in the test); a helicopter lifting off with half the squad outside (LOAD waypoint now waits for all); `doGetOut` missing from the `AIC_fnc_do` whitelist since PR #9.
- **Airlift** (`AIC_fnc_airliftFor` / `AIC_fnc_airliftCycle`, settings `useAirlift`, `airliftDistance`): squads on long or water-crossing trips between two held airfields board a transport plane at theirs (several squads per plane, joining for 90 s), fly, land (a VTOL on the runway centreline found from the airfield config) and carry on with their orders; the plane gets its turnaround there. Diversion, jump fallback and lost-plane handling as in the function headers.
- **Tests (Arma 3 2.22):** new mission `aic_airlift.Tanoa`: `t_airlift` 8/8 (Blackfish, 32 seats, 3 squads / 24 men, 8 km, delivered, plane turned around). New `t_heli_ride` (Stratis): ride, drop 275 m short of the town, helicopter home and refuelled. Final full run with everything of this round: `aic_regression.VR` 74/74 (HC=0) and 83/83 (HC=1), `aic_scenarios.Stratis` 36/36, `aic_airlift.Tanoa` 8/8; no script errors on the server or the headless client.
- **Left open:** trucks do not react to fire during the drive (they drive through); ground routes do not avoid known threats; a helicopter picks a farther helicopter over a near truck beyond `heliTransportDistance`; crews of a destroyed transport become ordinary infantry.

### 2026-11-05 — Claude (Opus 5.5), helicopter fast landings and fast rope

- **Authorized scope:** Owner asked for helicopters to do fast landings near combat and for fast-roping units in.
- **Start → result:** `924bb77` (default branch, after PR #10) → `claude/heli-insertion`.
- **Built:** every helicopter ride gets a watcher (`AIC_fnc_heliInsert`, 0.5 s; 0.1 s while it steers). HOT (picked by itself when a threat is within 900 m of the LZ, the order is ATTACK or the squad was engaged within 60 s; also for pickups under fire): low AWARE run in at a forced 40 m from 3 km, landing order at 900 m, everybody out (put out after 8 s), the helicopter leaves at once 1.5 km away from the nearest threat; crew AUTOCOMBAT / CARELESS restored after. ROPE (picked where no helicopter can land near the objective and no threat is within 350 m of the rope spot): rope spot search (`AIC_fnc_ropePoint`: clear column, rotor ring, flat, not water), rope points per airframe (`AIC_fnc_ropeOrigins`: known table, else cargo get-in points mirrored, checked against the airframe), heights (`AIC_fnc_ropeHeights`), and the descent (`AIC_fnc_fastRope`: ACE3's `ace_fastroping_fnc_deployAI` when ACE3 fast roping is loaded and enabled, else scripted ropes with the men lowered at 6 m/s). The last 200 m is steered by the watcher with `setVelocity` (the AI pilot holds, MOVE off): an AI helicopter takes its waypoint as reached ~85 m short. No usable spot in 240 s → a normal landing. Settings `heliHotLanding`, `useFastRope`, `fastRopeUseAce`; `AIC_fnc_orderTransport` param 7 forces a mode. The test runner takes `MODS` (e.g. `@CBA_A3;@ace`).
- **Reviews:** Haiku research (5 agents: ACE3 fast-roping API, engine rope commands, AI helicopter landing behaviour); Haiku review of the new code (38 agents; 15 findings kept, 7 distinct real ones, all fixed: the low height kept for good after a fast landing, a rope ride turned hot becoming a landing with no pad, the give-up landing ordered at the rejected spot, the egress while men were on the ropes, and timing edge cases; 1 refuted on `fullCrew` empty seats); second Haiku review of the steering (9 agents; 3 kept: one rested on a misreading of `then`-block scope, but a 4.5 min limit on holding the helicopter for the ropes was added anyway; a 2 m climb on the approach, harmless, comment fixed). Every finding checked by hand.
- **Tests (Arma 3 2.22.154089, dedicated server):** new `t_ropes` 14/14 (rope points on 10 vanilla helicopters, none inside the airframe, none on the Blackfoot; Agia Marina rope spot; open ground; no spot at sea), `t_fastrope` 11/11 vanilla (Ghost Hawk into Agia Marina: hover 21 m, 2 ropes, all 8 down in 10 s within 7 m of the spot, on DEFEND, helicopter gone 19 s after), `t_hot_lz` 8/8 (auto HOT, run in 81 m above the ground on average over Stratis' hills, down 50 s after 900 m, out 9 s after touchdown 8/8, gone 17 s later). Full regression: `aic_regression.VR` 74/74 (HC=0) and 83/83 (HC=1), `aic_scenarios.Stratis` 69/69, `aic_airlift.Tanoa` 8/8; no script errors. With CBA_A3 + ACE3 (`MODS="@CBA_A3;@ace"`): `t_fastrope` 11/11, ACE3 did the descent, all 8 down in 26 s within 3 m of the spot (the landing check first measured the men after the first had walked off, 28 m; it now takes each man's touchdown); vanilla re-run 11/11, 11 s, 3 m. No script errors.
- **Left open:** the hot run in averages ~80 m above the ground over hills, not 40 (the engine climbs over terrain); door gunners did not fire during the test run in (0 shots; the targets may not have been in view); the Taru bench version's rear rope points are dropped (blocked by the airframe, two clear ones left); a man can be lowered onto low clutter if the helicopter drifts after the height check; only the Ghost Hawk was flown (vanilla and ACE3); no modded helicopters (RHS, CUP) tried, they use the get-in point fallback.
- **Next step:** review and merge the PR; fly a modded helicopter (RHS UH-60 / CUP) with and without ACE3.

### 2026-11-07 — Claude (Fable 5.1), layered garrisons of large places

- **Authorized scope:** Owner reported that garrisons of large objectives (Kavala, big airfields) were unrealistic: vehicles all in one bunch on a road, APCs and other armed vehicles unused in defensive positions, men grouped on roads and random spots instead of office buildings, towers and houses, and the garrison piled on the centre.
- **Start → result:** `1398234` (default branch, after PR #11) → branch `claude/layered-garrison` (uncommitted at the time of writing).
- **Cause:** every garrison routine capped the place at 200 m and aimed at the centre (`orderDefend` spot 30–80 m out, `garrisonBuildings` within 240 m, leftover men on a 15–45 m ring round the centre for every group), buildings were ranked by distance only, and a vehicle group drove as one formation to one road-snapped HOLD waypoint.
- **Built:** `AIC_fnc_garrisonLayout` (built-up radius from the houses, approaches = radial roads crossing the ring, outposts on open high ground; cached per objective), `AIC_fnc_garrisonPost` (large place: a post per infantry group, belt 0.55 × built-up radius on its sector, every 4th group in the core at 0.12; small place: as before), `issueOrder` DEFEND bands / posts (record `defendPost` / `defendPostR` / `defendBand`), `monitorOrders` / `monitorGarrison` / `garrisonCycle` around the post, stuck test against the post; `garrisonBuildings` ranks buildings by distance − 6 × height − 1.5 × positions, up to 4 men in a big building, sentries take the highest edge building. Vehicles: `AIC_fnc_garrisonVehicles` (a post per vehicle: approach spots beside the incoming roads, outposts, the core; claims per objective), `orderDefend` param 9 (leader by waypoint, the others doStop + doMove), `AIC_fnc_vehiclePostWatch` (1 s watcher: slows a vehicle on the last 120 m and holds it at the post — a doMove is a drive-through back into the formation that a 30 s cycle never catches), `AIC_fnc_holdVehicle` / `AIC_fnc_releaseVehicle` (forceSpeed 0 is what keeps an AI vehicle still; disableAI "MOVE" on the driver alone does not), `AIC_fnc_monitorVehiclePosts` (retry / timeout posting, dismounts a mechanised squad's men round the APC and places them, done flag for parking, re-sends drifted vehicles once calm), `classifyGroup` keeps a dismounted squad MECH, `clearWaypoints` remounts and releases. Setting `garrisonVehiclePosts`. Docs: CONTRACT.md "Layered garrisons 2026-11-07", README "Bases and garrisons".
- **Reviews:** two Haiku swarms (68 and 47 agents, 2 skeptics per finding). Survivors checked by hand: real and fixed — `clearWaypoints` read `AIC_dismounted` after clearing it, cargo men still aboard counted as placed, a negative defend sector, two `_x` clobbers by nested `select` / `findIf`, `limitSpeed -1` as a reset (caps at 1 km/h, as `setMarch` notes), dead vehicles never pruned from the watcher, the watcher outliving a release / engagement, foreign or player drivers frozen, `doFollow` on top of a remount; refuted — `exitWith` in a `then` block or at the top of a loop body (scope rules), `_y` in a HashMap `forEach`, `sort` on sub-arrays, `doMove` on a vehicle (works in-engine: the cars reached posts 300 m apart).
- **Measured (Arma 3 2.22.154089, dedicated server):** Kavala (radius 750 m, 1023 houses, built up to 686 m, 5 approaches): six squads at posts 207 m+ apart (one in the core), 43–44 of 48 men in buildings, 10–18 more than 4 m up (highest 17 m), 7–8 of 48 within 172 m of the centre, no crowds, 12 sentries; two car pairs and an APC at the approaches 118 m+ apart; the APC's 6 men out and placed within 90 m, back in 23 s after the next order; stand-to turns 4 of 5 posts to the threat's side. Airport: 3 squads 418 m apart, vehicles 927 m apart, nothing on the runway.
- **Tests:** `hemtt check` 0 errors (54 baseline warnings). New `aic_regression.VR` `t_posts` 19/19, new mission `aic_city.Altis` (`t_city` + `t_airfield`) 37/37; full regression `aic_regression.VR` 93/93, `aic_scenarios.Stratis` 69/69, `aic_airlift.Tanoa` 8/8 (run on the build before the hold was changed from `disableAI "MOVE"` to `forceSpeed 0`, a change that touches only vehicle posts; `t_posts` and the city mission re-ran after it); no script errors. One Tanoa run ended with the server exiting cleanly after 3 min in the LOAD phase (not reproduced on the next run; cause unknown).
- **Left open:** vehicle posts in a dense town fall back to the road point at the approach (a checkpoint) when no verge has 2.5 m of room (0–2 of 5 off the road in Kavala); the core road spot is shared by leftover vehicles 15 m apart; a held vehicle freed by an engagement rejoins the leader's formation until the group is calm again; no RHS / CUP vehicles tried; headless-client handover of a held vehicle only tested by reading (garrisonPath releases it first).
- **Next step:** owner's queued requests: broken groups rally 1 km off, wait, get a ride home and refill at base; helicopter LZ deconfliction; armed vehicles in far attacks (the QRF keeps the best MECH of every base out of attacks); several squads per helicopter; a transport that never took off again after its first RTB (reproduce: land at its pad after RTB, then a pickup from the same base).

### 2026-11-07 — Claude (Fable 5.1), broken-group recovery and transport fixes

- **Authorized scope:** Owner asked for five things: broken groups that gather about 1 km away somewhere safe, are picked up by a helicopter or car after two minutes and taken home with their dead replaced; transport helicopters that do not crash into each other at pickups; APCs and other armed vehicles taking part in far attacks; helicopters carrying more than one squad; and a transport (a Chinook-class helicopter) that never took off again after its first RTB with the next squad sitting inside.
- **Start → result:** `420ee1e` (default branch, after PR #12) → branch `claude/recovery`.
- **Recovery:** `AIC_fnc_rallySpot` (a held place behind within 1.5 km, else a spot 1 km from the threat in cover with no threat within 600 m), `AIC_fnc_recoverCycle` (RALLY → WAIT 120 s → a ride home by `findTransport` / `orderTransport` at any distance, retry every 120 s, walk after 30 min → HOME), `AIC_fnc_refillGroup` (new men of the group's registered classes, record `roster`, per-base hourly budget `replaceLossesPerHour`, retried while the group stays at the base), settings `recoverBroken`, `replaceLosses`, `replaceLossesPerHour`; `availableGroups` and `garrisonCycle` (homes, donors, idle-at-home) leave a recovering group alone.
- **Armed vehicles in attacks:** setting `qrfMinVehicleGroups` (2): a base names a QRF only while it has that many fit MOTOR / MECH groups at home, so a lone APC is in the planner's pool for attacks (the QRF rule reserved the best vehicle group of every base).
- **Stuck transport:** reproduced with `t_heli_twice` (two rides from the same base): after the RTB landing (`landAt` / `land "LAND"`) the engine is off and the AI pilot never restarts it for the next ride's waypoints; the squad sat inside with the helicopter landed for four minutes. `orderTransport` and the PICKUP → RIDE step now `engineOn true`; a helicopter still landed far from the drop 30 s into a ride is started and sent on once a minute, three times, then the ride is aborted.
- **Several squads per helicopter:** `AIC_fnc_joinRide` (a rider on a helicopter ride still loading within 300 m for a destination within 800 m, seats permitting, no fast-rope rides), the LOAD waypoint waits for every squad of the ride (`AIC_loadCargo` an array), riders drop with the first squad and keep the helicopter busy until out; `heliInsert` puts them out on a fast landing.
- **LZs apart:** a ride's pickup and drop LZs keep 80 m from the other helicopters' LZs and landed helicopters (moved 120 m out, the pickup within 300 m of the squad, the drop never nearer the target); a landing is held while another transport helicopter is on the LZ (landed, or below 25 m with the lower group hash).
- **Reviews:** three Haiku swarms (33, 56 and 47 agents, 2 skeptics per finding), every survivor checked by hand; fixed among others: a WALK phase that could never end after a stuck re-issue, the lost-base comparison, the setting switched off mid-recovery, garrison transfers taking a gathering squad, refills never retried, spawns without a free spot, a missing mod class dropping a slot, the QRF count including broken groups; the LOAD waypoint releasing on the first squad alone, a rider going to RIDE before the first squad, the take-off kick skipping the detour and repeating forever, two helicopters holding each other, a held landing counted as an unusable LZ, the drop pad made before the LZ was moved.
- **Tests (Arma 3 2.22.154089, dedicated server):** new `aic_regression.VR` `t_recover` 15/15 and `t_lz` 5/5; new `aic_scenarios.Stratis` `t_heli_twice` 7/7 (second ride off the ground 3 s after boarding, was never) and `t_heli_riders` 11/11 (Huron, two squads, 16 of 16 aboard at take-off, a third squad turned away). Full regression on the final build: `aic_regression.VR` 113/0, `aic_scenarios.Stratis` 87/0, `aic_city.Altis` 37/0, `aic_airlift.Tanoa` 8/0, no script errors.
- **Left open:** a rider aboard whose first squad's ride is aborted rides on to the planned drop and gets its order there; an LZ moved by `_fnc_relocateLz` is not checked against the other rides' LZs; HOT landings flown by `heliInsert` do not use the landing hold; replacements are new men out of nothing (gated by the setting and the hourly budget), not drawn from other squads; no modded helicopters tried.
- **Next step:** review and merge the PR; play a mission with several transport helicopters at one base and watch the pickups.

### 2026-11-08 — Claude (Fable 5.1), review pass: fire support with the assault

- **Authorized scope:** Owner asked for a review of the mod, bugs fixed and improvements "as you see fit", with the goal of more realistic and coordinated AI.
- **Start → result:** `0c239d4` (default branch, after PR #13) → branch `claude/review-support`.
- **Review:** a Haiku workflow (18 finders, two per subsystem: defects and realism gaps; two Haiku skeptics per defect claim; a Haiku synthesis of the realism ideas), every survivor read and judged by hand. Of 65 claims 58 were "confirmed" by the skeptics, but two whole classes were wrong and are dismissed: "a nested select / findIf / count clobbers the outer `_x`" (in this engine the inner block has its own `_x` and the outer one is intact afterwards; the real commander loop runs every regression test) and "exitWith in a loop body takes the last match, not the first" (it ends the loop). `str independent` is "GUER", so the base-marker claim was wrong too. Fourteen findings held (see CONTRACT.md "Review fixes 2026-11-08"); the realism synthesis gave six changes worth making (under-fire GO gating, fighting withdrawal, fire weighs on morale, pincers not merged, lanes not spread, replan on a lost place or a fallen attack leader).
- **Found by hand:** the support-by-fire spot lay on the assault's own axis, so the infantry masked it within a minute of GO (moved 55 degrees off the axis, alternating sides); a belt post on flat ground could land inside its band (`t_posts` flaked once at 241 m on a 330 m band, now at least 80 % out). `transportCycle` `_fnc_landAt` compared two `hashValue` strings with `<` (a string in this engine), so the lower-hash tie-break between two helicopters landing near each other never worked (HEMTT L-S12); ordered with `sort` now.
- **Improvements:** support by fire that fires (`AIC_fnc_suppressFor` / `AIC_fnc_suppressWatch`: the overwatch groups put `doSuppressiveFire` on fresh contacts inside the objective, or on its near edge in the first 90 s of GO, with friendly-position and line-of-fire checks; setting `suppressiveFire`), smoke screens on the objective's near edge as an assault goes in and when it stalls (`useSmoke`; `fireMission` / `artilleryMagScore` kinds HE / SMOKE / ILLUM, smoke does not use the HE cooldown), illumination at night for infantry without night vision, both for an assault going in and for a garrison of ours under attack (`useIllumination`). Two engine facts were measured on the dedicated server rather than assumed: `doSuppressiveFire` given to a vehicle's gunner fires nothing while given to the vehicle it fires about 45 cannon rounds a minute (a squad of seven about 200 rifle rounds), and a second `doArtilleryFire` to the same gun replaces the first (three orders in one frame: only the last fires; 30 s apart: all fire), so vehicles are the shooters and `fireMission` keeps a per-gun busy time, laying a smoke screen point by point with one mortar.
- **Tests (Arma 3 2.22.154089, dedicated server):** new `aic_regression.VR` `t_support` 10/10 (night assault with a mortar section and an APC on overwatch: smoke laid 40 s after GO once the gun had fired its HE preparation, illumination at GO and every 75 s, the APC 70 rounds in 88 s from its flank position, the place taken). Three measurement scripts were run once and not kept: suppression fire rates, mortar order queueing, and the vehicle gunner's 75 s silence under doSuppressiveFire (the turret is now worked by the watcher: aim, then forceWeaponFire bursts, the coaxial gun first). Full regression on the installed build: `aic_regression.VR` 123/0, `aic_scenarios.Stratis` 87/0, `aic_city.Altis` 37/0, `aic_airlift.Tanoa` 8/0, no script errors (two earlier full runs each lost one Stratis helicopter to landing damage at its drop and once saw the lone assault squad shaken: the flat-LZ test, the three-group rule for an infantry SBF team and the fast-rope height check came from those).
- **Left open:** suppression targets come from the commander's contact list (shared knowledge), not from what the overwatch group itself can see; no check that the overwatch has a line of sight to a suppressed point (the AI fires where it can); illumination is fired by the first battery with flares whatever its distance, not the nearest; smoke is not checked against the wind.
- **Next step:** review and merge the PR; watch an assault on a town at night with a mortar section in support.

### 2026-12-17 — Antigravity / 32-agent swarm (`swarm/improve-and-fix-bugs`)

- **Authorized scope:** User requested `/swarm 30 agents improve and fix bugs`.
- **Start branch/commit and resulting branch/commit:** `claude/arma3-ai-coordination-qilgd4` @ `b4c6bc6` → `swarm/improve-and-fix-bugs` (local branch, unpushed).
- **Swarm roster (32 agents across 3 waves, ≤ 17 live at once):**
  - Wave 1 (15 read-only subsystem/tracker/CI/hygiene auditors): audited all 147 SQF files, config, Rust extension, tests, CI, tracker, and docs.
  - Wave 2 (12 disjoint fixers): fixed bugs and improvements across `addons/main/config.cpp`, `core/`, `groups/`, `hc/`, `intel/`, `jev/`, `logistics/`, `orders/`, `strategy/`, `support/`, `ui/`, `extension/aic_jev/`, `tests/`, and `.github/workflows/`.
  - Wave 3 (5 independent read-only verifiers): diff-reviewed every Wave 2 slice against briefs, `CONTRACT.md`, and `CODE_BEST_PRACTICES.md` (caught and fixed one regression in `fn_collectObjectives.sqf` before PASS).
- **IDs updated (claims released on hand-off):** `I01` (OPEN → IN_REVIEW), `I03` (OPEN → IN_REVIEW), `I04` (IN_REVIEW → FIXED for PR #9 `fe1a638`, plus marker reuse on this branch), `I06` (OPEN → IN_REVIEW), `I07` (OPEN → FIXED for PR #7 `c0b18d9`, plus module/marker-order residuals on this branch), `R01`/`R02` (NEEDS_REPRO notes appended).
- **Key fixes landed on `swarm/improve-and-fix-bugs`:**
  - `config.cpp` / `core/`: `CfgRemoteExec >> Commands` (`switchMove`, `deleteGroup`, `sideChat`); `removeCommander` watcher invalidation & `"AIC_hc"` cleanup; `moduleCommander` non-clobbering merge; `moduleAttr` numeric validation; `createCommander` concurrent loop guard & setting sanitization; `commanderCycle` `_fnc_prof` replacing macro; `log` literal `%` safety.
  - `hc/` / `groups/`: `fn_do`/`fn_execCmd` `objNull` & `owner <= 0` guards (prevents client `0` broadcast); `fn_cmdTable` backpack & supply cargo commands; `hcKnown`/`hcReport` cache invalidation & disconnected HC pruning; `groupEvent` `"VehicleAdded"` guard & `"Empty"` march cleanup; `registerGroups` post-suspension checks, `"AIC_hc"`/`setMarch` release & shared-helipad protection; `updateGroups` transport-morale deferral & gunner assignment; `teamCycle` recover/broken/task-match & HC size guards; `spreadCycle` overwatch/recover skip; `refillGroup` HC `setSkill` & vehicle seating; `splitGroup`/`splitPassengers` morale copy, leader-veh & group cap; `attachGroupEHs` `EnemyDetected` throttle; `vehicleArmament` GMG & `isAntiAir` magazineWell/sub-muzzles.
  - `intel/` / `jev/`: `gatherIntel` max `lastSeen` & `"err"` preservation; `addObjective` `_samePlace` collision loop; `collectObjectives` `_p<digit>` parser, `IsBase` consolidation & `objNull` prune; `updateObjectives` deleted-module cleanup; incremental `clusterThreats`; `jevAsk` pending-before-callExtension race, `diag_tickTime` alignment across `jev*`, `jevAdvisor` cadence jitter fix, `jevToJSON` cycle depth guard, `jevState` cycle-1 base ranking; Rust `aic_jev` null `noul` skip, NUL byte strip in `escape_string`, capped `Retry-After`, bounded worker pool.
  - `logistics/` / `orders/`: rider/helipad ownership & `_fnc_promoteRider` takeover, `_riderMissed` `_land=false`, `ROPE` & `_fnc_relocateLz` / `_fnc_landOn` deconfliction, `canLeaveGarrison` honored in `orderTransport`, HC straggler split & `paradrop` backpack via `AIC_fnc_do`, `fastRope` `openGround` & `switchMove` timeout cleanup, `airliftCycle` 0.5s drop watcher & `land "NONE"`, `fortifyCycle` captured service-point adoption & `garrisonPath` before static manning, `garrisonCycle` QRF re-validation & supply-truck delay fix, `recoverCycle` lost-base/remote-refill fix, `uncacheGroup` atomic `isNil {}` & `cacheCycle` `cacheWanted` clear, `supplyCycle` RTB & shared-turret/capacity ammo checks, `parkSlot` wreck clearance; `setMarch` I06 pre-march save/restore, `monitorOrders` large-town march end / immobile `RTB` / airborne `HELI` / ambush `RECON` / `_fnc_setIdle`, `clearWaypoints` `!alive _leader` release, `garrisonPath` `_keepVehicles` for dismounted infantry, vehicle-post slot-0 & `_token` cleanup & threat facing, `sentryWatch` local-alarm scope, `suppressWatch` GMG exclusion & live LOF/friendly safety checks.
  - `strategy/` / `support/` / `ui/`: `allocateForces` `"recover"` skip, `reserveRatio=0` preservation, QRF own-base defense, wiped blind recon floor; `assaultCycle` riding-INF `_infDone` fix, `_inside` SBF exclusion, decoupled reserve commit, ARTY range/ammo check, `TRANSPORTED` abort redirect; `supportCycle` `prepTarget` exit, nearest free `AIC_gunBusy` battery, CAS `"Air"` danger-close (F01), `airDefence` `known` filter (F08) & `compatibleMagazines`, `rearmCycle` VTOL invisible pad & `deleteHelipads` & `land "NONE"`; `report` `ordersOut` clear, throttled Jev advice preservation, `"PLANE"` mode, 0-player queue preservation; `updateDebugMarkers` in-place marker reuse.
  - `tests/` / CI / docs: `tests/lint-sqf.py`, `.github/workflows/sqf-and-hemtt.yml`, `run-arma-tests.sh` & `harness.sqf` fixes, `t_support` / `t_fortify` / `t_paradrop` fixes, 6 new VR regression scenarios (`F03/F04`, `F05`, `F06`, `F09`, `F12`, `jev`), `CONTRACT.md` & `README.md` synced.
- **Tests actually run, environment, results:**
  - Linux VM (Ubuntu 24.04): `python3 tests/lint-sqf.py` (`OK: 188 SQF files, CfgFunctions 1:1, 60 cmdTable commands, mission wiring, and bash -n passed.`); `bash -n tests/run-arma-tests.sh` (exit 0); `cargo test --manifest-path extension/aic_jev/Cargo.toml` (`31 passed; 0 failed; 1 ignored` `live_api.rs`).
- **Tests not run / unavailable tools:** `hemtt` and `arma3server` (`arma3server_x64.exe`) are not installed in this VM, so HEMTT PBO build/check and live Arma 3 dedicated-server mission runs (`tests/run-arma-tests.sh`) remain pending.
- **Next step:** Run `hemtt check && hemtt build` and `./tests/run-arma-tests.sh` on a host with Arma 3 + HEMTT, rebuild `aic_jev` release binaries via CI, then merge `swarm/improve-and-fix-bugs` into `claude/arma3-ai-coordination-qilgd4` and promote `IN_REVIEW` / `FIXED` records accordingly.

### 2026-12-17 — Antigravity / review & improvement pass (`swarm/improve-and-fix-bugs`)

- **Authorized scope:** Independent review of `b4c6bc6..e1d80ad`, fixes for confirmed review findings (`#76`, `#77`, `#78`, `#79`, `#80`), targeted improvements (`I01`, `I02` partial, `I03`, `I05`, `R01`), independent verification (`#91`, `#92`), and contract/README/tracker/handoff sync on `swarm/improve-and-fix-bugs` (local only, unpushed).
- **Start branch/commit and resulting branch/commit:** `swarm/improve-and-fix-bugs` @ `e1d80ad` → `swarm/improve-and-fix-bugs` @ next local commit (`Review bugfixes and improvements (I01, I02, I03, I05, R01)`). Note: Phase 4 integration switched models mid-pass due to quota (`claude-opus-5-5-medium` → Gemini).
- **IDs claimed and claim expiry:** `I01`, `I02` (partial), `I03`, `I05`, `R01` (all claims released on hand-off; expiry `—`).
- **Work completed and decisions:**
  - **Review fixes (`#76`, `#77`, `#78`, `#79`, `#80`):**
    - `extension/aic_jev`: clamped `seconds.min(MAX_RETRY_AFTER.as_secs_f64())` before `Duration::from_secs_f64` in `parse_retry_after` (`http.rs`, `#76` item 1 / `#77` item 4) with `parse_retry_after_clamps_and_rejects_invalid` unit test; documented `error:busy` (16-worker cap) and numeric `Retry-After` 10 s cap in `extension/aic_jev/README.md` (`#76` item 3).
    - `hc/` & `core/` (`#77` items 1–2): replaced `AIC_ns set ["hcKnownCache", nil]` with `deleteAt` + type/length guards in `fn_hcReport.sqf` and `fn_hcKnown.sqf`; prevented duplicate `MODULE_*` bases when `IsBase` modules consolidate into `BASE_HQ` and preserved `"logic"` on `MODULE` records in `fn_moduleCommander.sqf` and `fn_moduleObjective.sqf`.
    - `groups/` (`#77` item 3, `#79` item 2): called `AIC_fnc_deleteHelipads` on `"RTB"` stale drops in `fn_registerGroups.sqf` (VTOL `"pickupLz"` cleanup); reordered `fn_teamCycle.sqf` `_fnc_merge` so `setMarch(true)` runs before disabling `AUTOCOMBAT` on remaining HC units.
    - `logistics/` (`#80` items 3–4 & nit): removed 5 s `phaseTime` grace bypass on `_riderMissed` and exited early for boarded riders in `fn_transportCycle.sqf`; synced relocated `pickupPos`/`dropPos`/move flags (`lzMoveState`) in `_promoteRider` and read `_tRec` `dropPos`/`pickupPos` in `fn_heliInsert.sqf` `_fnc_egress`; guarded `_rec set ["parkPad", objNull]` with `count _rec > 0` in `fn_parkSlot.sqf`.
    - `orders/` (`#79` items 1, 3, 5 & server guards; `#79` item 4 `fn_monitorVehiclePosts.sqf` verified false positive): required `canMove` and `fuel >= 0.02` before remounting `AIC_dismounted` in `fn_clearWaypoints.sqf` and cleared `"AIC_dismounted"` + released abandoned vehicles in `fn_monitorOrders.sqf`; added `AIC_vehPost0` fallback for `DEFEND` `vehPosts` in `fn_monitorOrders.sqf`; cleared stale `AIC_gunnerOf` on dead static guns in `fn_garrisonBuildings.sqf` and preserved building stance in `fn_monitorGarrison.sqf`; added server-only `isServer` guards to `fn_clearWaypoints.sqf` and `fn_setMarch.sqf` after verifying all callers are server-only.
    - `tests/` & `.gitignore` (`#78`/`#80` items 1, 2, 7–10, 12–13, 16): fixed BOL `#` lexing, `'...'` string handling, lexical block/`spawn`/`for` scoping, dynamic `AIC_fnc_do` condition filtering, and comment-stripped `check_mission_wiring` in `tests/lint-sqf.py`, and added `AIC_fnc_*` / `getSetting` / `CfgRemoteExec` / `#include` checks (`dont_write_bytecode = True`); added `__pycache__/` and `*.pyc` to `.gitignore`; hardened `tests/run-arma-tests.sh` (`grep -aq`, missing HC RPT `STATUS=1`, `STATUS=2` preservation); fixed `t_f06_hq_capture.sqf` (`"BASE_Alt Base"`), `t_jev.sqf` (`enemyPower=16` / `"TargetBase"`), `t_fortify.sqf` (East HQ alignment), `t_f12_supply_abort.sqf` (`sleep 0.5`), and `t_f09_cas_rearm.sqf` (grounded plane stabilization).
  - **Improvements (`I01`, `I02` partial, `I03`, `I05`, `R01`):**
    - `I05`: added per-vehicle loadout cache `"AIC_weaponCache"` (live `[weaponsTurret, getPylonMagazines]` signature) + invariant `AIC_ns` caches (`"turretPathsClasses"`, `"realWeaponClasses"`, `"weaponArmamentClasses"`, `"weaponAntiAirClasses"`) and `_withPaths` param in `fn_vehicleWeapons.sqf`, updated `fn_vehicleArmament.sqf`, `fn_isAntiAir.sqf`, `fn_supplyCycle.sqf`, and `fn_fortifyCycle.sqf`, and added `tests/missions/aic_regression.VR/tests/t_i05_loadout.sqf`.
    - `R01`: added `AIC_fnc_hasCombatAmmo` (`groups/fn_hasCombatAmmo.sqf`), updated `fn_supportCycle.sqf` and `fn_rearmCycle.sqf` so planes holding only countermeasures yield to rearming instead of CAS, and extended `t_f09_cas_rearm.sqf` with an R01 countermeasure-only plane check.
    - `I02` (partial): added `AIC_fnc_setIdle` (`orders/fn_setIdle.sqf`, registered in `CfgFunctions.hpp`) and replaced inline IDLE resets in `fn_monitorOrders.sqf`, `fn_rearmCycle.sqf`, `fn_supplyCycle.sqf`, `fn_transportCycle.sqf`, and `fn_airliftCycle.sqf`.
    - `I01` & `I03`: expanded linter/test suite and synced `CONTRACT.md`, `README.md`, `extension/aic_jev/README.md`, and `docs/REVIEW_TRACKER.md` (including `#77` item 5, `#79` nits, `#80` item 17 doc drift fixes).
- **Tests actually run, environment, results, evidence:**
  - Linux VM (Ubuntu 24.04), after all final edits (and `tests/__pycache__` absent):
    - `PYTHONDONTWRITEBYTECODE=1 python3 tests/lint-sqf.py` → exit 0: `OK: 191 SQF files, CfgFunctions 1:1 (149 functions), 60 cmdTable commands, 71 settings, 6 CfgRemoteExec entries, mission wiring, and bash -n passed.`
    - `bash -n tests/run-arma-tests.sh` → exit 0
    - `cargo test --manifest-path extension/aic_jev/Cargo.toml` → exit 0 (`32 passed; 0 failed; 0 ignored` unit tests; `tests/live_api.rs`: `0 passed; 0 failed; 1 ignored`; doc-tests: `0 passed; 0 failed`)
    - `cargo clippy --manifest-path extension/aic_jev/Cargo.toml --all-targets` → exit 0 (0 warnings)
- **Tests not run / remaining uncertainty:** Unavailable tools in Linux VM: `hemtt` (`hemtt check`, `hemtt build`) and `arma3server` / `arma3server_x64.exe` (`tests/run-arma-tests.sh` across `aic_regression.VR`, `aic_scenarios.Stratis`, `aic_city.Altis`, `aic_airlift.Tanoa`, `aic_stress.Altis`), plus `tests/live_api.rs` (`#[ignore]`, needs `TYPESAFE_API_KEY` + network). Live Arma 3 runtime verification for all fixes, `I05`, `R01`, and updated VR/Stratis missions remains pending.
- **Status transitions and fix/PR references:** `I05` (`OPEN` → `IN_REVIEW` on `swarm/improve-and-fix-bugs`), `I01` & `I03` (`IN_REVIEW` updated), `I02` (`OPEN` with partial `AIC_fnc_setIdle` note), `R01` (`NEEDS_REPRO` updated with `AIC_fnc_hasCombatAmmo` & `t_f09_cas_rearm.sqf` note), `I04` & `I07` (baseline `FIXED` preserved for PR #9 `fe1a638` and PR #7 `c0b18d9`, clarifying unmerged polish on `swarm/improve-and-fix-bugs` remains in review until PR merge).
- **Blockers / dependencies:** Requires a Windows/Arma 3 + HEMTT host for PBO build and live dedicated-server mission runs.
- **Claim released or next check-in:** All claims released on hand-off (`—`).
- **Concrete next step:** Run `hemtt check && hemtt build` and `./tests/run-arma-tests.sh` (including `HC=1` and `aic_stress.Altis`) on an Arma 3 host, rebuild `aic_jev` release binaries via CI if needed, open/merge a PR from `swarm/improve-and-fix-bugs` to `claude/arma3-ai-coordination-qilgd4`, then mark landed records `FIXED` and `VERIFIED` with recorded RPT evidence.

### 2026-12-17 — Antigravity / 6-agent bottleneck optimization pass (`swarm/improve-and-fix-bugs`)

- **Authorized scope:** Multi-agent bottleneck audit and optimization pass across all mod subsystems (`core/`, `hc/`, `groups/`, `intel/`, `strategy/`, `support/`, `logistics/`, `orders/`, `ui/`, `jev/`, `extension/aic_jev/`), independent read-only verification (`#124`, `#125`), targeted regression fixes (`#128`, `#129`, `#131`), and doc/tracker/handoff integration (`#132`) on `swarm/improve-and-fix-bugs` (local only, unpushed).
- **Start branch/commit and resulting branch/commit:** `swarm/improve-and-fix-bugs` @ `c597af8` → `swarm/improve-and-fix-bugs` @ local commit (`Optimize performance bottlenecks across all subsystems (I04)`).
- **IDs claimed and claim expiry:** `I04` (baseline remains `FIXED` via PR #9 `fe1a638`; unmerged optimization pass recorded in history; all claims released `—`).
- **Work completed and decisions:**
  - **Core & HC (`core/`, `hc/`):** removed `createHashMap` heap allocations in `fn_getSetting.sqf`, `fn_do.sqf`, `fn_execCmd.sqf`, `fn_hcReport.sqf`, `fn_hcBalance.sqf`, and `fn_groupEvent.sqf`; hoisted `replanMinInterval` outside the `0.5 s` poll in `fn_commanderLoop.sqf`; inlined `if (_prof)` guards and stamped `"garrisonsTime"` after `garrisonCycle(false)` in `fn_commanderCycle.sqf`; added `"batch"` RPC command and scalar target wrapping for `orderGetIn`/`allowGetIn` in `fn_cmdTable.sqf`; switched `fn_do.sqf`/`fn_execCmd.sqf` buckets to in-place `pushBack`/single-pass split; skipped `dynamicSimulationEnabled` groups in `fn_hcLoop.sqf`; checked `"hcKnownCache"` before pruning in `fn_hcKnown.sqf`; throttled `AIC_hcHitAt` before `isKindOf`/`getFriend` in `fn_hcAttach.sqf`; counted remote units from `groupData` in `fn_hcBalance.sqf`.
  - **Groups & Intel (`groups/`, `intel/`):** moved `AIC_hitAt` throttle before `isKindOf`/`getFriend` and added same-group + 1 s friendly-firer cache (`AIC_lastFriendlyFirer`/`AIC_firedAt`) in `fn_attachGroupEHs.sqf`; guarded `garrisonPath` call in `fn_groupEngaged.sqf`; filtered/capped `nearTargets` before `targetKnowledge` in `fn_gatherIntel.sqf`; replaced per-objective `nearEntities` with a 500 m `allUnits` spatial grid and `"lastMarkers"` snapshot check in `fn_updateObjectives.sqf`; replaced `O(M * C^2)` merge restart in `fn_clusterThreats.sqf` and added cached 500 m `"threatGrid"` (`"threatGridTime"`/`"threatGridStamp"`) in `fn_nearestThreat.sqf`; hoisted static weights (`"classifyTypeWeights"`, `"groupPowerWeights"`) to `AIC_ns` and skipped empty-`_driven` scans in `fn_classifyGroup.sqf`/`fn_groupPower.sqf`/`fn_updateGroups.sqf`; added `_noCopy` optional 4th param on `AIC_fnc_vehicleWeapons` for `vehicleArmament`/`isAntiAir`; bucketed `spreadCycle` into 70 m grid cells and precomputed sizes/free-seats/remnants in `fn_teamCycle.sqf`.
  - **Strategy & Support (`strategy/`, `support/`):** reused fresh `"garrisons"` via `"garrisonsTime"`, gated Step 7 checks before candidate sorting, tracked running `_releasedPower`, and reused `"objThreats"` from `fn_scoreObjectives.sqf` in `fn_allocateForces.sqf`; bucketed `_attacking`/`_riding` in `fn_assaultCycle.sqf`; checked CAS range/AA before danger-close `nearEntities`, checked artillery HE danger close once per cluster (`_skipDangerClose` 6th param on `AIC_fnc_fireMission`), and pre-checked `ILLUM` ammo in `fn_supportCycle.sqf`; deduplicated `objectParent` in `fn_airDefence.sqf`; cached scores in `AIC_ns` `"artilleryMagScores"` (`fn_artilleryMagScore.sqf`), runway bounding radii in `"runways"` (`fn_onRunway.sqf`), quick-exited empty-plane `rearmCycle`, and added optional 3rd param `_heldAirfields` on `AIC_fnc_heldAirfield`.
  - **Logistics & Orders (`logistics/`, `orders/`):** throttled LZ hold checks and queued fallback `ropePoint` probes in `fn_heliInsert.sqf`; made remote `moveOut` non-blocking, slowed descent loop to 10 Hz, and scoped `switchMove` to nearby players in `fn_fastRope.sqf`; moved slope check before raycasts and used 4-angle rotor ring in `fn_ropePoint.sqf`; cached `compatMagsClasses` and `turretDefMagsClasses` in `AIC_ns` and pre-filtered by `AIC_SUPPLY_RADIUS` in `fn_supplyCycle.sqf`; replaced 20 per-slot `nearEntities` scans in `fn_fortifyCycle.sqf` and used one objective `nearestObjects [..., true]` scan + capped grid probes in `fn_fortifyPlan.sqf`; maintained `"cachedRecs"` and used `entities [["Air"], ...]` in `fn_cacheCycle.sqf`; bucketed QRF candidates and cached step-5 threats in `fn_garrisonCycle.sqf`; combined scans and added `"heliPickupCache"` / `"airliftReadyCache"` in `fn_transportCycle.sqf`/`fn_orderTransport.sqf`/`fn_joinRide.sqf`/`fn_airliftFor.sqf`; folded `allowDamage`/cleanup into single loop and batched remote backpack restores in `fn_paradrop.sqf`; guarded `_sentriesOnly`, proxy-sorted buildings before `buildingPos -1`, isolated `_bpCache` copies, and only wrote `"AIC_claims"` on claim in `fn_garrisonBuildings.sqf`; shared terrain layouts in `AIC_ns` `"garrisonLayouts"` (`fn_garrisonLayout.sqf`) and cached `"vergeSpots"` (`fn_garrisonVehicles.sqf`); converted `fn_suppressWatch.sqf` to non-blocking per-vehicle burst state + `"batch"` INF suppression and corridor-filtered `fn_suppressFor.sqf`; hoisted settings and memoized `nearestThreat`/`alarmPos` in `fn_monitorOrders.sqf`; batched unit commands via `"batch"` in `fn_clearWaypoints.sqf`/`fn_monitorGarrison.sqf`/`fn_monitorVehiclePosts.sqf`; deduplicated vehicles in `fn_vehiclePostWatch.sqf`; checked objective/cooldown before unit scans in `fn_sentryWatch.sqf`; cached 100 m cover cells in `AIC_ns` `"patrolCover"` (`fn_orderPatrol.sqf`).
  - **UI, Jev SQF & Rust `aic_jev` (`ui/`, `jev/`, `extension/aic_jev/`):** switched `fn_updateDebugMarkers.sqf` to stable key-based markers (`"markerMap"`/`"markerState"`) with diffed `*Local` setters and conditional global `setMarkerColor`; added 0-player fast path in `fn_report.sqf` (preserving full `lastReport` baseline sync); cached `"advisorQuestions"` template inside `AIC_ns "jev"` (`fn_jevAdvisor.sqf`), pre-cached active record fields in `fn_jevState.sqf`, and added ASCII key fast path in `fn_jevToJSON.sqf`; cached `aic_jev.key` metadata in `key.rs`, moved `jev::complete_body` to worker thread while keeping zero-alloc RFC 8259 `is_valid_json_object` synchronous validation in `lib.rs`, capped HTTP responses at 512 KiB in `http.rs`, and reduced string allocations in `sqf.rs`/`jev.rs`.
  - **Verifier catches resolved before integration (`#124`, `#125` -> `#128`, `#129`, `#131`):**
    1. `fn_attachGroupEHs.sqf` `FiredNear`: changed global 1 s `AIC_firedAt` cooldown into friendly-firer-only cache (`AIC_lastFriendlyFirer`/`AIC_firedAt`) so real enemy shots are never swallowed.
    2. `fn_hcLoop.sqf` & `fn_gatherIntel.sqf`: removed cross-group `_tkCache` because `targetKnowledge` `lastSeen` is per-observer-group (preserves `AIC_EST_FRESH` and `RECON` `reconSeen`/`reconContacts`).
    3. `fn_cmdTable.sqf`: wrapped scalar `_t` as `[_t]` in `orderGetIn`/`allowGetIn` and ran array-LHS commands once on `_targets` in `"batch"`.
    4. `fn_garrisonBuildings.sqf`: returned shallow copies (`+_bps`) from `_fnc_freePositions` so `_fnc_claim` `deleteAt` never mutates `_freeOf`/`_rank` arrays.
    5. `fn_fortifyPlan.sqf`: switched from `nearEntities` to `nearestObjects [_c, ["AllVehicles", "Static", "Thing"], _ring + 180, true]` so static mission structures/props are detected.
    6. `fn_report.sqf`: synced all `lastReport` baseline keys (`stance`, `owners`, `threatPositions`, `groupState`, `hold`/`holdTime`, `abort`, `commit`, `reserves`, `goes`, `fails`, `recons`, `nightHolds`, `time`) and cleared `pending*`/`ordersOut` on the 0-player fast path to prevent JIP alert floods.
    7. `extension/aic_jev/src/lib.rs`: added zero-allocation strict RFC 8259 `is_valid_json_object` check synchronously in `ask` so `"{bad}"` returns `"error:badjson"` as documented.
- **Tests actually run, environment, results, evidence:**
  - Linux VM (Ubuntu 24.04), after all final edits (with `tests/__pycache__` absent):
    - `PYTHONDONTWRITEBYTECODE=1 python3 tests/lint-sqf.py` → exit 0 (`OK: 191 SQF files, CfgFunctions 1:1 (149 functions), 61 cmdTable commands, 71 settings, 6 CfgRemoteExec entries, mission wiring, and bash -n passed.`)
    - `bash -n tests/run-arma-tests.sh` → exit 0
    - `cargo test --manifest-path extension/aic_jev/Cargo.toml` → exit 0 (`34 passed; 0 failed; 0 ignored` unit tests; `tests/live_api.rs`: `0 passed; 0 failed; 1 ignored`; doc-tests: `0 passed; 0 failed`)
    - `cargo clippy --manifest-path extension/aic_jev/Cargo.toml --all-targets -- -D warnings` → exit 0 (0 warnings)
- **Tests not run / remaining uncertainty:** Unavailable tools in Linux VM: `hemtt` (`hemtt check`, `hemtt build`) and `arma3server` / `arma3server_x64.exe` (`tests/run-arma-tests.sh` across `aic_regression.VR`, `aic_scenarios.Stratis`, `aic_city.Altis`, `aic_airlift.Tanoa`, `aic_stress.Altis`), plus `tests/live_api.rs` (`#[ignore]`, needs `TYPESAFE_API_KEY` + network). All runtime behavior and performance measurements on dedicated server remain pending.
- **Status transitions and fix/PR references:** `I04` remains `FIXED` (from PR #9 `fe1a638`); appended `2026-12-17` note for this unmerged optimization pass on `swarm/improve-and-fix-bugs`.
- **Blockers / dependencies:** Requires a Windows/Arma 3 + HEMTT host for PBO build, functional regression runs, and `aic_stress.Altis` profiling.
- **Claim released or next check-in:** All claims released on hand-off (`—`).
- **Concrete next step:** Run `hemtt check && hemtt build` and `./tests/run-arma-tests.sh` (including `HC=1` and `aic_stress.Altis`) on an Arma 3 host, rebuild `aic_jev` release binaries via CI if needed, open/merge a PR from `swarm/improve-and-fix-bugs` to `claude/arma3-ai-coordination-qilgd4`, and update tracker verification fields with RPT evidence.

### 2026-12-18 — Antigravity / 10-agent code review fixes (`swarm/improve-and-fix-bugs`)

- **Authorized scope:** 10-agent read-only code review of `b4c6bc6..a272a55` / HEAD `a272a55`, Wave 1 fixes across all subsystems, Wave 2 independent read-only verification (3 verifiers), Wave 3 targeted 4-file patch (`patch-final-4` + `verify-final-4` PASS), documentation sync (`CONTRACT.md`, `docs/REVIEW_TRACKER.md`, `docs/MODEL_HANDOFF.md`), commit, and push to `origin swarm/improve-and-fix-bugs` (user explicitly authorized `"yes fix all and push"`).
- **Start branch/commit and resulting branch/commit:** `swarm/improve-and-fix-bugs` @ `a272a55` → `swarm/improve-and-fix-bugs` @ next commit pushed to `origin swarm/improve-and-fix-bugs` (`Fix 10-agent code review findings across all subsystems (I01, I02, I03, I04, I05, R01)`). Unmerged; PR not yet created.
- **IDs claimed and claim expiry:** `I01`, `I02` (partial), `I03`, `I04` (baseline `FIXED` via PR #9 `fe1a638`), `I05`, `R01` (all claims released on hand-off; expiry `—`).
- **Work completed and decisions:**
  - **Core, HC & Config (`config.cpp`, `core/`, `hc/`):** added `jip = 0` to `CfgRemoteExec >> Commands`; strict `isEqualTo true` `"enabled"` checks in `fn_commanderLoop.sqf` / `fn_requestReplan.sqf`; cleared `"markerMap"`/`"markerState"` in `fn_commanderCycle.sqf` / `fn_removeCommander.sqf`; `BASE_HQ` `IsBase` consolidation (`AIC_autoName` + radius expansion) and `"logics"` array in `fn_moduleCommander.sqf` / `fn_moduleObjective.sqf`; `fn_cmdTable.sqf` (66 commands) added `removeBackpack`, `addBackpack`, `addMagazineTurret`, `setVehicleAmmoDef`, `marchAutoCombat`, `GROUP` target guards on `orderGetIn`/`allowGetIn` and `_arrCmds`, and `_unaryCmds` validation in `"batch"`; `fn_hcKnown.sqf` stores `[time, HashMap, +_hcs]` and invalidates on `AIC_fnc_hcOwners` mismatch; `fn_hcBalance.sqf` sums load across all commanders, sets `AIC_hc` / releases `garrisonPath` before `setGroupOwner`, and replicates `AIC_noDynSim` once when `true` so `fn_hcLoop.sqf` bypasses the `dynamicSimulationEnabled` skip; `fn_groupEvent.sqf` handles `isNull _group` in leader-killed replan reason.
  - **Groups (`groups/`):** `fn_attachGroupEHs.sqf` `!isPlayer` guard; `fn_classifyGroup.sqf` exact `AIC_gunnerOf` vehicle match; `fn_hasCombatAmmo.sqf` pylon ordnance check + `[]` turret path fallback; `fn_vehicleArmament.sqf` `magazineWell` / `muzzles` / `"grenade launcher"` (excluding smoke) checks; `fn_vehicleWeapons.sqf` / `fn_vehicleArmament.sqf` / `fn_isAntiAir.sqf` guarded write-only class caches against custom-pylon poisoning; `fn_refillGroup.sqf` pruned only non-object/null/dead `ownVehicles` entries (keeping `_fnc_vehUsable` for local selection only); `fn_registerGroups.sqf` exact `AIC_hc` tuple check; `fn_splitGroup.sqf` copied `brokenPos`; `fn_teamCycle.sqf` owner-local `marchAutoCombat` + deferred `DEFEND`; `fn_updateGroups.sqf` `!alive` check on `assignedDriver`/`assignedGunner`.
  - **Intel (`intel/`):** `fn_clusterThreats.sqf` guarded non-numeric `"power"` sum; `fn_collectObjectives.sqf` snapshotted `allMapMarkers` once (`lastMarkers` set from same snapshot), aligned `BASE_HQ` `IsBase` consolidation (`AIC_autoName` + radius expansion + `"logics"` dedup), and guarded base-marker `owner` write; `fn_gatherIntel.sqf` prioritized recon-objective targets before `AIC_HC_ROWS` cap and set `threatGridTime = -1`; `fn_nearestThreat.sqf` copied boundary positions and built per-entry `[x, y, power]` signature; `fn_updateObjectives.sqf` pruned dead `collectedMarkers`, checked `"logics"` array (writing `_kept` whenever `count _kept < count _objectives`), and added `isNull (isVehicleCargo _veh)`.
  - **Strategy & Support (`strategy/`, `support/`):** `fn_allocateForces.sqf` invalidated `garrisonsTime` on `commit_reserve` and hardened `_threatSig`; `fn_assaultCycle.sqf` guarded direct-GO `rolesTried`, `_reserveCommittedNow`, and airborne `TRANSPORTED` abort redirect; `fn_scoreObjectives.sqf` consistency; `fn_fireMission.sqf` `toUpperANSI _kind` + water-aware AGL danger-close height (also in `fn_supportCycle.sqf`); `fn_rearmCycle.sqf` `isClass` check on `SecondaryAirports`, `AIC_fnc_do` `"landAt"`, `land "NONE"` / `clearWaypoints` consistency; `fn_tasksAir.sqf` VTOL `land "NONE"`, `alive _x`, and `_veh isKindOf "Air"`.
  - **Logistics (`logistics/`):** `fn_supplyCycle.sqf` & `fn_fortifyCycle.sqf` live-`_weps` `_defMags` via `compatMagsClasses`, case-insensitive missing-mag count diff, `setVehicleAmmoDef 1` (stock non-pylon) vs `addMagazineTurret` + `setVehicleAmmo 1`, `fortifyCycle` 3D `ATLToASL` `_maxDist` + `distance2D < 4` park alignment; `fn_fortifyPlan.sqf` skipped airborne aircraft and expanded `_fnc_inside` fallback probes; `fn_cacheCycle.sqf` & `fn_uncacheGroup.sqf` switched `"cachedRecs"` to a `hashValue _grp` -> `_rec` HashMap (`deleteAt` race-free cleanup; `entities [["Air"], [], false, true]` + side guard); `fn_parkSlot.sqf` kept wrecks blocking slots via `nearestObjects`; `fn_garrisonCycle.sqf` guarded `garrisonStatus` with `if (!_homesOnly)`; `fn_airliftFor.sqf` / `fn_airliftCycle.sqf` `"exiting"` late-squad tracking, `jumped = true` ordering, and `airliftReadyCache` invalidation; `fn_fastRope.sqf` `_animRecip` cleanup tracking; `fn_ropePoint.sqf` 8-angle check; `fn_paradrop.sqf` single HC `"batch"` backpack restore and `_timedOut`/`_forceDone` chute cleanup; `fn_heliInsert.sqf` included `_stragglers` in `ropeDone` fallback and deduplicated `_toRope` into `AIC_fnc_fastRope`; `fn_isLanded.sqf`, `fn_dismountCarrier.sqf`, `fn_findTransport.sqf`.
  - **Orders, UI, Jev & Rust (`orders/`, `ui/`, `jev/`, `extension/aic_jev/`):** `fn_setIdle.sqf` also clears `"rallyObj"`, `"rallyHq"`, `"reconArrive"`; `fn_setMarch.sqf` & `fn_splitForAttack.sqf` owner-local `"marchAutoCombat"` via `AIC_fnc_do`; `fn_garrisonVehicles.sqf` stored `"vergeSpots"` on per-objective `_obj` instead of shared `garrisonLayouts`; `fn_garrisonBuildings.sqf` gunner release check + wider search thresholds; `fn_monitorOrders.sqf` `reconFails`/`reconFailTime`, `_alarmId` fallback, and `landAt` locality guard; `fn_suppressWatch.sqf` / `fn_suppressFor.sqf` / `fn_vehiclePostWatch.sqf` / `fn_monitorGarrison.sqf` / `fn_orderPatrol.sqf` / `fn_orderRecon.sqf` / `fn_rallySpot.sqf` / `fn_sentryWatch.sqf`; `fn_report.sqf` skipped stamping `"time"` on 0-player fast path and checked `!_sent` before committing baseline/`ordersOut`; `fn_jevToJSON.sqf` removed redundant `\n`/`\r`/`\t` checks; `http.rs` non-retryable `BodyExceedsLimit` + status-based read-error retryability (removed duplicate `parse_retry_after_caps_and_rejects_invalid` test); `key.rs` added 2 s `KEY_CACHE_TTL` against same-tick/same-length key-file replacement.
  - **CI, Tests & Docs (`.github/workflows/`, `tests/`, `CONTRACT.md`, `docs/`):** added `pull_request:` trigger to `build-extension.yml`; pinned `arma-actions/hemtt` to `a0570ddd80d2b7be9c0f052494c0f700b42668dd # v1` in `sqf-and-hemtt.yml`; added `_pair_closes_at_end` brace-depth check in `tests/lint-sqf.py`; guarded self-kills in `t_support.sqf`; saved/restored `lastError`/`failLogTime` in `t_jev.sqf`; protected `_eg` in `t_fortify.sqf`; synced `CONTRACT.md` (cmdTable 66 commands, `hcKnownCache`, `AIC_noDynSim`, `cachedRecs`, `vergeSpots`, `logics`, legacy write-only caches, `err`, `AIC_gunBusy` 45 s clamp, `timeToNight == 0`, Jev `diag_tickTime`/`+_tpl`/`_assault`/`ask` error handling, `supplyCycle` RTB & refill, `setIdle` fields) and `docs/REVIEW_TRACKER.md`.
- **Tests actually run, environment, results, evidence:**
  - Linux VM (Ubuntu 24.04), after all edits (no `tests/__pycache__`):
    - `PYTHONDONTWRITEBYTECODE=1 python3 tests/lint-sqf.py` → exit 0 (`OK: 191 SQF files, CfgFunctions 1:1 (149 functions), 66 cmdTable commands, 71 settings, 6 CfgRemoteExec entries, mission wiring, and bash -n passed.`)
    - `bash -n tests/run-arma-tests.sh` → exit 0 (`bash -n OK`)
    - `cargo test --manifest-path extension/aic_jev/Cargo.toml` → exit 0 (`35 passed; 0 failed; 0 ignored` unit tests; `tests/live_api.rs`: `0 passed; 0 failed; 1 ignored`; doc-tests: `0 passed; 0 failed`)
    - `cargo clippy --manifest-path extension/aic_jev/Cargo.toml --all-targets -- -D warnings` → exit 0 (0 warnings)
- **Tests not run / remaining uncertainty:** `hemtt` and `arma3server` / `arma3server_x64.exe` are not installed in this Linux VM, so HEMTT PBO check/build and live Arma 3 dedicated-server mission runs (`tests/run-arma-tests.sh`, `HC=1`, `aic_stress.Altis`) remain pending; `tests/live_api.rs` (`#[ignore]`) requires `TYPESAFE_API_KEY` + network.
- **Status transitions and fix/PR references:** No unmerged record promoted to `FIXED`/`VERIFIED`. Updated `I01`, `I02` (remains `OPEN`, partial `AIC_fnc_setIdle`), `I03` (unchecked closure boxes while `IN_REVIEW`), `I04` (baseline `FIXED` via PR #9 `fe1a638`), `I05`, and `R01` (`NEEDS_REPRO` updated) with `2026-12-18` history rows. Commit pushed to `origin swarm/improve-and-fix-bugs` (unmerged; PR pending).
- **Blockers / dependencies:** Requires a host with Arma 3 + HEMTT for PBO build and live runtime verification.
- **Claim released or next check-in:** All claims released on hand-off (`—`).
- **Concrete next step:** Open a PR from `swarm/improve-and-fix-bugs` to `claude/arma3-ai-coordination-qilgd4`, confirm GitHub Actions (`sqf-and-hemtt.yml`, `build-extension.yml`), run `./tests/run-arma-tests.sh` on an Arma 3 host, and merge/promote records with RPT evidence.

### 2026-12-19 — Antigravity / 5-agent continuous improvement Rounds 1–5 (swarm/improve-and-fix-bugs)

- **Authorized scope:** 5-agent continuous improvement Rounds 1–5 (audit → fix → independent Round 3 verification → Round 4 patches + 3 `I02` helper extractions → Round 5 5/5 PASS read-only verification), `CONTRACT.md` / `README.md` / `docs/REVIEW_TRACKER.md` / `docs/MODEL_HANDOFF.md` sync, 4-check validation, and **local git commit only** (**unpushed**) on `swarm/improve-and-fix-bugs`.
- **Start branch/commit and resulting branch/commit:** `swarm/improve-and-fix-bugs` @ `39eab64` → local unpushed commit on `swarm/improve-and-fix-bugs` (`Fix Rounds 1-5 audit bugs, harden extension/tests/CI, and extract shared helpers (I01, I02, I03, I04, I05, R01)`).
- **IDs claimed and claim expiry:** `I01`, `I02` (partial; remains `OPEN`), `I03`, `I04` (baseline remains `FIXED` via PR #9 `fe1a638`), `I05`, `R01` (remains `NEEDS_REPRO`). All claims released on hand-off (`—`).
- **Work completed across Rounds 1–5:**
  - **Round 1–2 (audit & fix) + Round 3 (independent verification):** audited all SQF subsystems, `extension/aic_jev/`, `.github/workflows/`, and `tests/`, applied targeted fixes, and ran 5 read-only verifiers (`#210`, `#211`, `#212`, `#213`, `#214`).
  - **Round 4 (patches + 3 `I02` helpers) + Round 5 (5/5 PASS verification: `#230`, `#231`, `#232`, `#233`, `#234`):**
    - **New helpers (152 total functions in `CfgFunctions.hpp`):**
      - `AIC_fnc_isCombatMag` (`addons/main/functions/groups/fn_isCombatMag.sqf`): countermeasure exclusion + `CfgAmmo` `hit`/`indirectHit`/`submunitionAmmo` depth-2 cycle-safe check.
      - `AIC_fnc_rearmVehicle` (`addons/main/functions/logistics/fn_rearmVehicle.sqf`): unified stock-vs-pylon refill (`TransportPylonsComponent` slot subtraction, never calling `addMagazineTurret` on live pylon classes) used by `supplyCycle`, `fortifyCycle`, and `rearmCycle`.
      - `AIC_fnc_clearRideFields` (`addons/main/functions/orders/fn_clearRideFields.sqf`): centralizes clearing all 47 transient ride/transport/airlift/paradrop/fast-rope/LZ fields (5 reset + 42 deleted), used by `setIdle` and `issueOrder`.
    - **Core, HC & Groups:** fixed `fn_teamCycle.sqf` `_rObj in ["", _oObj]` tautology regression; added `addVehicle` (`GROUP` + `OBJECT` guards) and `landAt` array-form fallback (`[_pad, _mode]` preserves valid `LAND`/`GET IN`/`GET OUT`/`NONE`; `[_pad, _mode, _fbId]` falls back to `_fbId >= 0`) in `fn_cmdTable.sqf` (67 commands); removed dead `turretWeaponsClasses`/`armamentClasses`/`antiAirClasses` caches and deep-copied `[+turretPath, +weapons]` in `fn_vehicleWeapons.sqf`; updated `fn_hasCombatAmmo.sqf` to use `AIC_fnc_isCombatMag`; added `_allLocal` guard before `deleteGroup` in `fn_splitGroup.sqf`; hardened `BASE_HQ` `"logics"` pruning/guards in `fn_moduleObjective.sqf`/`fn_moduleCommander.sqf`; excluded `RECON` and called `setMarch false` before handover in `fn_hcBalance.sqf`; converted HC sighting timestamps to age in seconds (`-1` if never) in `fn_hcLoop.sqf` and back to server `time` in `fn_hcReport.sqf`; preserved `AIC_hc` key/side on invalid `side _group` in `fn_groupEvent.sqf`.
    - **Intel, Strategy, Support & Logistics:** merged confirmed `RECON` scout keys via `_confirmed` in `fn_gatherIntel.sqf`; always pruned dead `"collectedMarkers"` and invalidated `"garrisonsTime" = -1e6` in `fn_updateObjectives.sqf`; hardened `"garrisonsSig"` (and `deleteAt "garrisonsSig"` in `fn_garrisonCycle.sqf`) and `_fnc_reconScout` sorting in `fn_allocateForces.sqf`; added optional 7th param `_maxGuns` on `fn_fireMission.sqf`; updated `fn_rearmCycle.sqf` to use `AIC_fnc_rearmVehicle`, `AIC_fnc_isCombatMag`, remote 3-elem `landAt [_pad, "LAND", _fId]`, `TRANSPORT`/`TRANSPORTED` pad preservation, and turnaround airfield-loss cancel; switched under-fire checks to `"lastHit"` in `fn_orderTransport.sqf`, `fn_heliInsert.sqf`, and `fn_transportCycle.sqf`; fixed `fn_heliInsert.sqf` `flyInHeight`/`setMarch` restore on `RTB` and mirrored/cleared `_tRec` `ropeBusy`/`ropeTime`; added `UNLOAD` cap in `fn_airliftCycle.sqf` and `lockedTurret` fallback in `fn_transportCycle.sqf`.
    - **Orders, UI & Jev:** routed `IDLE` through `setIdle` with caller-owned `deleteHelipads` if `"airfield" >= 0` in `fn_issueOrder.sqf` and `fn_monitorOrders.sqf` (dead/immobile `RTB`); cleared `staged`/`overwatch`/`assaultRole` on early `TRANSPORTED`, `reconPos`/`reconArrive` on new/failed `RECON`, and `reconStart`/`Limit`/`Pos` in `fn_setIdle.sqf`; added `vergeSpotsRadius` and `getCargoIndex _leader < 0` in `fn_garrisonVehicles.sqf`; updated `fn_suppressFor.sqf`/`fn_suppressWatch.sqf` (`Air < 35 m` AGL/ASL over water, foot-vs-foot 30 m own-group exemption); matched `fn_report.sqf` player filter to `sideMessage` and gated first-call baseline on return; added type guards and updated header in `fn_updateDebugMarkers.sqf`; switched `lastAdviceAsked` to `diag_tickTime` and deleted `adviceTime` when cleared/empty in `fn_jevAdvisor.sqf`, sent `_id toFixed 0` in `fn_jevAsk.sqf`, validated exact positive finite integers and set `"lastError"` on empty usable answers in `fn_jevCallback.sqf`, and used `AIC_OBJ_THREAT_RANGE`/`AIC_NIGHT_SUN` in `fn_jevState.sqf`.
    - **Extension, CI & Tests:** hardened `extension/aic_jev` (`http.rs`, `key.rs`, `jev.rs`, `lib.rs`, `sqf.rs`, `README.md`, 47 unit tests); hardened `.github/workflows/build-extension.yml` (`objdump` error check + `GLIBC <= 2.31` gate, `--locked`, `clippy`) and `sqf-and-hemtt.yml`; expanded `tests/lint-sqf.py` (strict `CONTRACT.md` `AIC_ns` table parser, multi-statement `check_jev_clock_hygiene`); added `AIC_T_deepCopy` in `tests/missions/common/harness.sqf`; fixed `INT`/`TERM` exit traps (`130`/`143`) and `$HPIDS` pruning in `tests/run-arma-tests.sh`; added `tests/missions/aic_regression.VR/tests/t_setidle.sqf` and updated `t_f09_cas_rearm.sqf` (using `AIC_fnc_isCombatMag`), `t_jev.sqf`, `t_f06_hq_capture.sqf`, `t_assault.sqf`, `t_posts.sqf`, `t_city.sqf`, `t_support.sqf`, `t_heli_twice.sqf`. `extension/aic_jev/dist/` untouched.
    - **Docs synced:** `CONTRACT.md`, `README.md`, `docs/REVIEW_TRACKER.md`, `docs/MODEL_HANDOFF.md`.
- **Tests actually run, environment, results (Linux VM, Ubuntu 24.04):**
  - `PYTHONDONTWRITEBYTECODE=1 python3 tests/lint-sqf.py` → exit 0: `OK: 195 SQF files, CfgFunctions 1:1 (152 functions), 67 cmdTable commands (6 unary), 71 settings, 6 CfgRemoteExec entries, module/macro/CONTRACT/version/clock checks, mission wiring, and bash -n passed.`
  - `bash -n tests/run-arma-tests.sh` → exit 0 (no output)
  - `cargo test --locked --manifest-path extension/aic_jev/Cargo.toml` → exit 0: `test result: ok. 47 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out` (`tests/live_api.rs`: `0 passed; 0 failed; 1 ignored`; doc-tests: `0 passed; 0 failed`)
  - `cargo clippy --locked --manifest-path extension/aic_jev/Cargo.toml --all-targets -- -D warnings` → exit 0 (`Finished dev profile [unoptimized + debuginfo] target(s) in 0.15s`)
- **Tests not run / unavailable tools:** `hemtt` (`hemtt check`, `hemtt build`) and `arma3server` / `arma3server_x64.exe` (`tests/run-arma-tests.sh` across all 5 missions, `HC=1`, `aic_stress.Altis`) are unavailable in this Linux VM; `tests/live_api.rs` (`#[ignore]`) requires `TYPESAFE_API_KEY` + network.
- **Status transitions:** None promoted to `FIXED`/`VERIFIED` (local unmerged commit). `I01`, `I03`, `I05` remain `IN_REVIEW`; `I02` remains `OPEN`; `I04` baseline remains `FIXED` (PR #9 `fe1a638`); `R01` remains `NEEDS_REPRO`.
- **Deferred LOW items queued for Round 6 (from Round 5 verifiers `#230`, `#231`, `#232`, `#233`, `#234`):**
  - `orders/`: `fn_monitorOrders.sqf:428` `RECON` completion lacks `airfield >= 0` `deleteHelipads` guard; `fn_suppressWatch.sqf:26,75-76` header wording vs shooter/crew target-radius exclusion.
  - `core/` & `groups/`: `fn_splitGroup.sqf:97-103` skips registering remote-only empty child before async `joinSilent` completes; `fn_moduleCommander.sqf:110-116` skips `BASE_HQ` null pruning when `_mod` is already present.
  - `strategy/` & `support/`: `fn_rearmCycle.sqf` vs `fn_rearmVehicle.sqf:45-46` empty `_armedTurrets` with combat pylons + `isEqualType 0` guard on `_field >= 0`; `fn_allocateForces.sqf:314,317,320` non-uniform `_gSigGroups` subarray shape (`sort` contract); `fn_garrisonCycle.sqf:494-496,522` QRF clear `_status` refresh.
  - `logistics/`: `fn_rearmVehicle.sqf` (`getAmmoOnPylon` partial check, single-pass slot subtraction tie-break, lazy `allTurrets` on cache hit); `fn_heliInsert.sqf:520-529` `_roping` stays `true` until timeout if `fastRope` returns `scriptNull`; `fn_transportCycle.sqf:1435` redundant `cargoOutTime = -1`; `fn_supplyCycle.sqf:105-164` `_fnc_needs` default-pylon subtraction.
  - `tests/`: `harness.sqf` `AIC_T_deepCopy` visited/depth guard + redundant cleanup copy + `AIC_ns = nil` pre-test handling; `run-arma-tests.sh:140-141` `HP`/`HPIDS` signal race window; `lint-sqf.py` `check_jev_clock_hygiene` arithmetic taint / `isEqualType` in `cmp_bool_re` / branch-local taint clear; `t_jev.sqf:13-17` type guards on saved `pending`/`answered`/`stats`/`askTimes`.
- **Concrete next step:** Push `swarm/improve-and-fix-bugs` when authorized, open a PR to `claude/arma3-ai-coordination-qilgd4`, run CI (`sqf-and-hemtt.yml`, `build-extension.yml`) and Arma 3 dedicated-server regression tests (`tests/run-arma-tests.sh`), or tackle the Round 6 LOW queue and larger `I02` extractions (`allocateForces`, `transportCycle`).

### 2026-12-19 — Antigravity / 5-agent 2-pass improvement & +1 online research (swarm/improve-and-fix-bugs)

- **Authorized scope:** 5-agent 2-pass improvement swarm plus `+1` online research worker (`research-online`), independent verification (`v2-*`), targeted 9-file final patch (`patch-pass2-final` + `verify-pass2-9` PASS), documentation sync (`CONTRACT.md`, `README.md`, `docs/REVIEW_TRACKER.md`, `docs/MODEL_HANDOFF.md`), 4-check validation, and **local git commit only** (**unpushed**) on `swarm/improve-and-fix-bugs`.
- **Start branch/commit and resulting branch/commit:** `swarm/improve-and-fix-bugs` @ `04c019a` → local unpushed commit on `swarm/improve-and-fix-bugs` (`Complete 2-pass 5-agent + online-research improvements and fixes (I01, I02, I03, I04, I05, R01)`).
- **IDs claimed and claim expiry:** `I01`, `I02` (partial; remains `OPEN`), `I03`, `I04` (baseline remains `FIXED` via PR #9 `fe1a638`), `I05`, `R01` (remains `NEEDS_REPRO`). All claims released on hand-off (`—`).
- **Work completed across Pass 1, online research, Pass 2, and final 9-file patch:**
  - **Pass 1 (`r6-*`):** closed Round 5 deferred LOW items and extracted 3 new `I02` helpers registered in `CfgFunctions.hpp` (155 total functions, 198 SQF files) — `AIC_fnc_artyGuns` (`support/fn_artyGuns.sqf`, used by `fireMission`, `supportCycle`, `assaultCycle`, `jevState`), `AIC_fnc_landAtAirfield` (`support/fn_landAtAirfield.sqf`, used by `rearmCycle`, `transportCycle`, `airliftCycle`, centralizing `local` `assignToAirport`, VTOL runway `pickupLz` reuse/cleanup with aliasing guard against `"lz"`, and remote 3-elem `landAt [_pad, _mode, _fId]`), and `AIC_fnc_checkAttackFeasibility` (`strategy/fn_checkAttackFeasibility.sqf`, pure F04 shared-surplus check used by `allocateForces`).
  - **`+1` Online research (`research-online`):** caught nonexistent `getAmmoOnPylon` vs 1-based `ammoOnPylon` (`Number | false`, skip `""`), confirmed BI Wiki Arma 3 v2.18–2.22 gotchas (`targetKnowledge` index 7 `ignoreTarget`, `isFlatEmpty` gradient-only `[-1, -1, 0.3, 10, 0, false, objNull]` AGL→ASL return, `findEmptyPosition` `<= 50 m` stall risk, `turretLocal`, `landAt` 2.18 vs 2.20, `enableDynamicSimulation` 2.20, `AIThinkOnlyLocal` 2.20, `setBehaviourStrong`/`setCombatBehaviour` 2.04+, `doSuppressiveFire` uninterruptible burst, `setGroupOwner` rapid-transfer caveat), tactical doctrine/vocabulary (ATP 3-09.30 `FFE`/`OBSCURATION`/`COORD ILLUM`/`DANGER CLOSE`, Air Assault `PZ`/`hot LZ`/`cold LZ`/`alternate LZ`, HQ report prose), MASMP/SAGE Jev state/prompt alignment, and `ureq 3.5.1` crate-source verification (`Cargo.lock`, `config.rs:1073,1090` `Proxy::try_from_env()` and `max_idle_age = 15s`, `proxy.rs:233-240,575` exact upper/lowercase env var names, `timeout_resolve` helper thread).
  - **Pass 2 (`p2-*`):**
    - **Core, HC, Groups, Intel:** `fn_gatherIntel.sqf` & `fn_hcLoop.sqf` defensive 2.18+ `targetKnowledge` index 7 `ignoreTarget` check (`_tk param [7, false, [false]]`); `fn_isAntiAir.sqf` combat pylon ordnance check via `AIC_fnc_isCombatMag`; `fn_moduleCommander.sqf` stale `objNull`/non-object `"logics"` pruning even when `_mod` is present; comment notes in `fn_createCommander.sqf`, `fn_splitGroup.sqf`, `fn_cmdTable.sqf`, `fn_hcBalance.sqf`.
    - **Strategy, Support & Logistics:** `fn_rearmVehicle.sqf` combat-pylon-only aircraft support, 1-based `ammoOnPylon` check, 2-pass slot-turret subtraction, lazy `turretPathsClasses` cache fill, BI Wiki `turretLocal` caveat; `fn_supplyCycle.sqf` `_fnc_needs` default pylon attachment subtraction; `fn_cacheCycle.sqf` `setMarch false` + `garrisonPath true` before `setGroupOwner 2` capped at `AIC_HC_MOVES` successful pull-backs; `fn_orderTransport.sqf` `findEmptyPosition` capped at `_r min 50` + gradient-only `isFlatEmpty` `-1` fallback; `fn_transportCycle.sqf` `riders`/`AIC_loadCargo` `isEqualType []` guards, `lzMoveState` sync on hot-LZ `ROPE` fallback, Air Assault log wording, `AIC_fnc_landAtAirfield`; `fn_airliftCycle.sqf` `AIC_fnc_landAtAirfield` + stale pad cleanup on divert/jump; `fn_airliftFor.sqf` `isEqualType 0` guard; `fn_garrisonStatus.sqf` `_taskPos` numeric guards; `fn_heliInsert.sqf` commits `_roping`/log/`ropeBusy` only when `AIC_fnc_fastRope` returns non-null handle; `fn_setGroupSim.sqf` 2.20 caveat; `fn_supportCycle.sqf` & `fn_fireMission.sqf` ATP 3-09.30 log labels, `_fnc_hasGroundTarget` (air-only skipped unless grounded; HE `err <= 500 m`), `AIC_fnc_artyGuns`; `fn_rearmCycle.sqf` `isEqualType 0` `_field` guard + `AIC_fnc_landAtAirfield`; `fn_allocateForces.sqf` `DEFENSIVE` counter-attack filter (no air-only/stale/`err > 500 m`), uniform 10-element `_gSigGroups` fallback, `AIC_fnc_checkAttackFeasibility`; `fn_assaultCycle.sqf` `AIC_fnc_artyGuns`.
    - **Orders, UI & Jev:** `fn_orderRetreat.sqf` moved redundant `CARELESS`/`GREEN` into no-leg-1 branch; `fn_orderAttack.sqf` `allowFleeing 0` on naval land-target; `fn_orderDefend.sqf` 3D `_parkPos`; `fn_monitorOrders.sqf` `deleteHelipads` on recon finish when `airfield >= 0`; `fn_suppressWatch.sqf` `{isPlayer _g}` in `FIRING` + `doSuppressiveFire` burst caveat; `fn_report.sqf` updated tactical HQ report prose + type guards; `fn_jevState.sqf` added `baseline_stance`, `arty_ready`, `cas_ready`, `opp_trend` (persisting `lastEnemyPow_<side>` in `AIC_ns "jev"` using `diag_tickTime`), `lossLog` timestamp guards, `TRANSPORTED` `final` HashMap check, `_hasSeen` intel age, `daytime mod 24`; `fn_jevAdvisor.sqf` updated tactical prompts/criteria.
    - **Extension, Tests & Best Practices:** `extension/aic_jev/src/lib.rs` lone low-surrogate test (`\uDC00`), `src/http.rs` `ureq 3.5.1`/timeout/retry/proxy doc comments; `tests/lint-sqf.py` check 14 `AIC_ModuleObjective` parity, check 19 `getAmmoOnPylon` ban, check 20 `findEmptyPosition > 50 m` error in `addons/` + warning in `tests/`; `tests/missions/common/harness.sqf` `AIC_T_deepCopy` depth guard; `t_f03_f04_surplus.sqf` direct `AIC_fnc_checkAttackFeasibility` assertions; `t_f09_cas_rearm.sqf`, `t_setidle.sqf`, `t_jev.sqf`; `docs/CODE_BEST_PRACTICES.md` new `## 10. Engine & AI Gotchas (BI Wiki)`.
  - **Independent Verification (`v2-*`) & Final 9-File Patch (`patch-pass2-final` + `verify-pass2-9` PASS):**
    - Verifiers: `v2-core-groups-intel` PASS (`#271`), `v2-ext-ci-tests` PASS (`#272`), `v2-logistics` caught MED `fn_orderTransport.sqf:265-268` nested `exitWith` (`#273`), `v2-strategy-support` PASS (`#274`), `v2-orders-ui-jev` caught MED `CONTRACT.md` sync drift (`#275`).
    - `patch-pass2-final` (`#277`) fixed all 9 code/test/doc items (`fn_orderTransport.sqf`, `fn_landAtAirfield.sqf` aliasing guard, `fn_supportCycle.sqf` `AIC_gunBusy` type guard, `fn_moduleCommander.sqf` `[_mod]` preservation, `fn_jevAdvisor.sqf` `prep_fires` wording, `tests/lint-sqf.py` regex anchor / `code_only` / `_unwrap_outer_parens`, `extension/aic_jev/src/http.rs` exact upper/lowercase proxy names & `jevInterval` default `0` → `30 s`, `docs/CODE_BEST_PRACTICES.md` `_tk param [7, false, [false]]`, `t_jev.sqf` explicit `lastEnemyPow_WEST` save/restore). `verify-pass2-9` (`#279`) returned **PASS** on all 9 hunks.
  - **Docs synced:** `CONTRACT.md` (155 functions, 3 new helpers, all Pass 1/2 behavior changes, `v2-orders-ui-jev` MED `fn_report`/`jevState`/`jevAdvisor`/`lastEnemyPow_<side>`), `README.md` (lines 70-71, 466, 1016/1025, 1186-1187, 1211, 1247-1248), `docs/REVIEW_TRACKER.md` (`I01`, `I02`, `I03`, `I04`, `I05`, `R01`), and `docs/MODEL_HANDOFF.md`.
- **Tests actually run, environment, exact results (Linux VM, Ubuntu 24.04):**
  - `PYTHONDONTWRITEBYTECODE=1 python3 tests/lint-sqf.py` → exit 0: `OK: 198 SQF files, CfgFunctions 1:1 (155 functions), 67 cmdTable commands (6 unary), 71 settings, 6 CfgRemoteExec entries, module/macro/CONTRACT/version/clock checks, mission wiring, and bash -n passed.` (7 advisory `WARN:` lines on stderr for `tests/missions/` `findEmptyPosition` radii > 50 m: `t_airlift.sqf:29` 500 m, and `t_fastrope.sqf:18`, `t_heli_ride.sqf:23`, `t_heli_riders.sqf:23`, `t_heli_twice.sqf:21`, `t_hot_lz.sqf:26`, `t_para_flow.sqf:25` 400 m; 0 in `addons/`.)
  - `bash -n tests/run-arma-tests.sh` → exit 0 (`bash -n exit=0`).
  - `cargo test --locked --manifest-path extension/aic_jev/Cargo.toml` → exit 0: `test result: ok. 47 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 1.02s` (`tests/live_api.rs`: `0 passed; 0 failed; 1 ignored`, needs `TYPESAFE_API_KEY` and network access; doc-tests: `0 passed; 0 failed; 0 ignored`).
  - `cargo clippy --locked --manifest-path extension/aic_jev/Cargo.toml --all-targets -- -D warnings` → exit 0 (`Finished dev profile [unoptimized + debuginfo] target(s) in 0.13s`).
- **Untouched artifacts & unavailable tools:**
  - `extension/aic_jev/dist/`: untouched (clean vs `04c019a`).
  - Unavailable in this Linux VM: `hemtt` (`hemtt check`, `hemtt build`), `arma3server`, and `arma3server_x64.exe` (`tests/run-arma-tests.sh` across all 5 missions, `HC=1`, `aic_stress.Altis`); `tests/live_api.rs` (`#[ignore]`) requires `TYPESAFE_API_KEY` + network.
- **Status transitions:** None promoted to `FIXED`/`VERIFIED` (local unpushed commit only). `I01`, `I03`, `I05` remain `IN_REVIEW`; `I02` remains `OPEN` (6 helpers extracted across the two 2026-12-19 checkpoints after `AIC_fnc_setIdle`); `I04` baseline remains `FIXED` (PR #9 `fe1a638`); `R01` remains `NEEDS_REPRO`.
- **Concrete next step:** Push `swarm/improve-and-fix-bugs` when authorized, open a PR to `claude/arma3-ai-coordination-qilgd4`, confirm CI (`sqf-and-hemtt.yml`, `build-extension.yml`), and run `./tests/run-arma-tests.sh` on an Arma 3 host (plus `t_f03_f04_surplus`, `t_f09_cas_rearm`, `t_jev`, `t_setidle`, `HC=1`, and `aic_stress.Altis`) before promoting records with RPT evidence. Remaining `I02` work covers larger `allocateForces`/`transportCycle` phase-handler extractions.

### 2026-12-20 — Antigravity / PR #17 review, CI fix & merge (swarm/improve-and-fix-bugs)

- **Authorized scope:** Fix bugs across PR #17, resolve the Linux CI failure, clean targeted HEMTT warnings/hints, sync `CONTRACT.md`/`docs/REVIEW_TRACKER.md`/`docs/MODEL_HANDOFF.md`, verify locally and on GitHub Actions, review/comment on PR #17, and merge PR #17 into `claude/arma3-ai-coordination-qilgd4`.
- **Start branch/commit:** `swarm/improve-and-fix-bugs` @ `d9135b1` (PR #17 head; base `claude/arma3-ai-coordination-qilgd4` @ `aae9b50`).
- **IDs touched and status transitions:** `I01`, `I03`, `I05` remain `IN_REVIEW` (unmerged until PR #17 merges); `I02` remains `OPEN`; `I04` baseline remains `FIXED` (PR #9 `fe1a638`); `R01` remains `NEEDS_REPRO`; `I06` promoted `IN_REVIEW` → `FIXED` (implementation already landed on `claude/arma3-ai-coordination-qilgd4` via merged PR #15 `ac620b6`, 2026-12-17; acceptance remains unchecked pending Arma 3 runtime). All claims released (`—`).
- **Changes applied on `swarm/improve-and-fix-bugs`:**
  - **Linux CI fix:** `.github/workflows/build-extension.yml` — added `shell: bash` under `jobs.linux.defaults.run` so `set -euo pipefail` in `Check glibc requirement` runs under `bash` rather than `sh`/`dash` inside `ubuntu:20.04`.
  - **SQF bug fixes:**
    - `addons/main/functions/support/fn_supportCycle.sqf` & `addons/main/functions/strategy/fn_allocateForces.sqf`: guarded `_rawContacts isEqualType []` and `_x isEqualType objNull` inside `_known findIf`.
    - `addons/main/functions/logistics/fn_supplyCycle.sqf`: hoisted `_magCfg`, added combat-pylon ammo check in `_fnc_needs` (`getPylonMagazines` filtered by `AIC_fnc_isCombatMag`, 1-based `ammoOnPylon` guarded with `_cur isEqualType 0 && { _cur >= 0 }`), and updated header.
    - `addons/main/functions/jev/fn_jevState.sqf`: aligned `cas_ready` with `fn_supportCycle.sqf` (`AIC_fnc_flyingWeather` for plane/heli, strength `> retreatThreshold`, `_veh isKindOf "Plane"` guard) and updated header.
  - **Targeted HEMTT warning/hint cleanup (0 changes to `L-S05`/`L-S19`):**
    - `L-C14`: removed unused `Default`, `CheckboxNumber`, `Units`, and `AnyBrain` forward declarations in `addons/main/CfgVehicles.hpp`.
    - `L-S07`: replaced `[0, 1]`/`[1, 0] select` with `parseNumber` in `fn_allocateForces.sqf` (L311, L1039, L1042; unflagged L1041 left untouched), `fn_assaultCycle.sqf` (L286), `fn_ropeOrigins.sqf` (L98), and `fn_drainOrders.sqf` (L134, predicate inverted to `isNotEqualTo "INF"`).
    - `L-S04`: fixed `daytime` → `dayTime` in `fn_jevState.sqf` and `fn_timeToNight.sqf`.
    - `L-S25`: replaced `count > 0` / `count == 0` with `isNotEqualTo []` / `isEqualTo []` in `fn_createCommander.sqf` and `fn_monitorOrders.sqf`.
    - `L-S27`: replaced `select (count _x - 1)` with `select -1` in `fn_orderRecon.sqf` and `fn_suppressFor.sqf`.
  - **Docs synced:** `CONTRACT.md` (`AIC_fnc_supplyCycle`, `AIC_fnc_jevState`), `docs/REVIEW_TRACKER.md` (`I01`, `I03`, `I05`, `I06`, `R01`), and `docs/MODEL_HANDOFF.md`.
- **Tests run locally (Linux VM, Ubuntu 24.04):**
  - `ruby -ryaml -e 'YAML.load_file(".github/workflows/build-extension.yml"); puts "YAML OK"'` → `YAML OK` (exit 0)
  - `PYTHONDONTWRITEBYTECODE=1 python3 tests/lint-sqf.py` → exit 0 (`OK: 198 SQF files, CfgFunctions 1:1 (155 functions), 67 cmdTable commands (6 unary), 71 settings, 6 CfgRemoteExec entries, module/macro/CONTRACT/version/clock checks, mission wiring, and bash -n passed.`; 7 advisory `tests/missions/` `findEmptyPosition` warnings)
  - `bash -n tests/run-arma-tests.sh` → exit 0
  - `cargo test --locked --manifest-path extension/aic_jev/Cargo.toml` → exit 0 (`47 passed; 0 failed; 0 ignored`; `tests/live_api.rs`: `1 ignored`)
  - `cargo clippy --locked --manifest-path extension/aic_jev/Cargo.toml --all-targets -- -D warnings` → exit 0
- **Untouched artifacts & unavailable tools:** `extension/aic_jev/dist/` untouched. `hemtt` locally (runs in GitHub Actions), `arma3server` / `arma3server_x64.exe`, and `shellcheck` are unavailable in this Linux VM; `tests/live_api.rs` (`#[ignore]`) requires `TYPESAFE_API_KEY` + network.
- **Concrete next step:** Commit and push to `origin swarm/improve-and-fix-bugs`, verify all 4 GitHub Actions jobs (`SQF lint & runner syntax`, `HEMTT check & build`, `Windows (aic_jev_x64.dll)`, `Linux (aic_jev_x64.so)`) pass including `GLIBC <= 2.31` and 0 targeted HEMTT diagnostics, post review comment on PR #17, and merge PR #17 via `gh pr merge 17 --merge`. Live Arma 3 dedicated-server mission runs remain pending afterward.

### 2026-12-20 — Antigravity / Bug review, fixes, AI improvements, I02 extractions & Wave 5 audit (goal/bugfixes-and-ai-improvements)

- **Authorized scope:** Multi-wave `/goal Bug review and fixes. and AI IMPROVEMENT` campaign on local branch `goal/bugfixes-and-ai-improvements` branched from merged PR #17 (`497c193bebae366045009535d094662c42e78dd5` on `claude/arma3-ai-coordination-qilgd4`). Local commits only (unpushed).
- **Start branch/commit → resulting branch/commit:** `claude/arma3-ai-coordination-qilgd4` @ `497c193` (PR #17 merge) → `goal/bugfixes-and-ai-improvements` (`6210ba8` Waves 1–2, `66046d0` Wave 3, `da0efdc` Wave 4, plus this Wave 5 commit).
- **IDs touched and status transitions:**
  - `I01`, `I03`, `I05`: promoted `IN_REVIEW` → `FIXED` (PR #17 merged at `497c193` on `2026-12-20`; Arma runtime acceptance remains unchecked).
  - `I02`: transitioned `OPEN` → `IN_REVIEW` (unmerged on `goal/bugfixes-and-ai-improvements`; 6 state-machine helpers + 2 shared helpers extracted across Waves 3–4, audited and fixed in Wave 5).
  - `I04`: remains `FIXED` (baseline PR #9 `fe1a638`; PR #17 merged follow-up marker reuse and optimizations).
  - `R01`: remains `NEEDS_REPRO` (PR #17 merged source fixes; Arma runtime `t_f09_cas_rearm.sqf` pending).
  - Note on commit message typo: commit `6210ba8`'s message erroneously referenced nonexistent tracker IDs `(F17, F18, I08)`; `docs/REVIEW_TRACKER.md` contains no invented IDs.
  - All claims released (`—`).
- **Work completed across Waves 1–5:**
  - **Waves 1–2 (`6210ba8`, 29 files, +1093/-309):** Core/HC/Groups/Intel & Support/Airpower bug fixes and AI upgrades, including `"replanUrgent"` / `urgent` param on `AIC_fnc_requestReplan`, `AIC_fnc_hcBalance` moved to cycle step `2b`, `"antiArmor"` on group records (`AIC_ns` `"atLauncherClasses"`), `"aaLevel"` (`0`/`1`/`2`), `"airborne"`, and `"vel"` on contacts, `"groundPower"` / `"armorPower"` / `"aaLevel"` / `"hasArty"` / `"vel"` / `"newestSeen"` / `"minErr"` + `"threatRev"` on threat clusters, `aaZones` radii (`1100 m` / `2200 m` helis, `1400 m` planes), `AIC_ns` `"aaMagClasses"`, optional `groundOnly` param on `AIC_fnc_hasCombatAmmo`/`AIC_fnc_isCombatMag`, and `AIC_CAS_IP_HELI` `1200 → 850`.
  - **Wave 3 (`66046d0`, 37 files, +1342/-492):** Strategy/Jev/UI & Orders/Combat bug fixes and AI upgrades; registered `AIC_fnc_groupLeader`, `AIC_fnc_effectiveEnemyPower`, `AIC_fnc_allocateRetreats` (`I02`), and `AIC_fnc_buildTargets` (`I02`) (159 total functions); synced `CONTRACT.md`.
  - **Wave 4 (`da0efdc`, 23 files, +1705/-893):** Logistics, Tests & Docs sync; registered 4 `I02` logistics helpers in `addons/main/CfgFunctions.hpp` (163 total functions, 206 SQF files): `AIC_fnc_transportRelocateLz`, `AIC_fnc_transportReturn`, `AIC_fnc_garrisonQrf`, `AIC_fnc_garrisonStandTo`; extended `AIC_fnc_clearRideFields` (`"aborting"`, `"abortTime"`, 44 deleted + 5 reset); fixed `fn_heliInsert`, `fn_paradrop`, `fn_flightPath`, `fn_findTransport`, `fn_orderTransport`, `fn_joinRide`, `fn_transportCycle`, `fn_airliftCycle`, `fn_fortifyCycle`, `fn_fortifyPlan`, `fn_supplyCycle`, `fn_recoverCycle`, `fn_garrisonCycle`, and `t_stress.sqf`; synced `CONTRACT.md`, `docs/REVIEW_TRACKER.md`, and `docs/MODEL_HANDOFF.md`.
  - **Wave 5 (this commit, independent 4-auditor pass + fixes & docs sync):**
    - 4 parallel read-only `research` audits reviewed `497c193..da0efdc` across Core/HC/Groups/Intel/Support, Strategy/Jev/UI/Orders, Logistics/Extension/Tests, and Docs/Contract/Cross-Wave callers.
    - Fixed all confirmed bugs across 26 SQF files: `fn_supportCycle` (`apply`/`_forEachIndex` crash, `GROUP` ETA sort tie crash, hoisted `_hasAirTarget`/`_fnc_isAaMag` for heli maintenance AA deferral, `compatibleMagazines`, CAP `_maxRange` + `_aaZones` veto), `fn_rearmCycle` (`compatibleMagazines`), `fn_landAtAirfield` (5-element `inArea` blacklist), `fn_tasksAir` (`_isPlane` on all 3 `flightPath` calls), `fn_updateGroups` (persisted `"smokeRequests"`, AT `submunitionAmmo` penetrators), `fn_refillGroup` (removed dead `_gunnerSlot` / `[0]` exclusion), `fn_gatherIntel` & `fn_setIdle` (`"reconFirstSeen"` vs `"reconStart"` + deletion), `fn_orderPatrol` & `fn_orderAttack` (`clearWaypoints` after `NAVAL` water check; fallback `HOLD` returns `true`), `fn_issueOrder` (`RECON` and assault-field rollback on `!_ok`), `fn_assaultCycle` (hoisted `_reserveCommittedNow`), `fn_assaultFor` (hoisted `AIC_fnc_groupLeader`), `fn_allocateForces` (`_reserveId = _hqObjId` when HQ owned; `_fnc_onTargetQ` mirror), `fn_report` (silent baseline `"wasOurs"`), `fn_monitorVehiclePosts` (`setMarch false` on deploy), `fn_garrisonVehicles` (nested `exitWith`), `fn_jevState` (`cas_ready` `groundOnly = true`), `fn_supplyCycle` (nested `exitWith` chaining), `fn_heliInsert` (exclude `aborting` from `_fnc_isRiding`), `fn_transportCycle` (nested `exitWith`, duplicate paradrop clash, transport-ownership gating of `land`/`flyInHeight`/`clearWaypoints`), `fn_flightPath` (`"newestSeen"` + endpoint `_effR = _r min _dEnd`), `fn_findTransport` & `fn_orderTransport` (`"newestSeen"`), `fn_garrisonStandTo` (`defendSector` shift + stand-down reset), and `fn_recoverCycle` (protect any active `TRANSPORTED` ride).
    - Synced `CONTRACT.md` (163 functions, Waves 1–2 & Wave 5 sections, `effectiveEnemyPower` 1-param signature, `hcBalance` step `2b`, `clearRideFields` 44+5, Wave 1–4 keys/params, CST dates) and `docs/REVIEW_TRACKER.md` (`I02`, `I03`, CST dates).
- **Tests actually run, environment, results, evidence (Linux VM, Ubuntu 24.04):**
  - `PYTHONDONTWRITEBYTECODE=1 python3 tests/lint-sqf.py` → exit 0 (`OK: 206 SQF files, CfgFunctions 1:1 (163 functions), 67 cmdTable commands (6 unary), 71 settings, 6 CfgRemoteExec entries, module/macro/CONTRACT/version/clock checks, mission wiring, and bash -n passed.`; 7 pre-existing advisory `tests/missions/` `findEmptyPosition` warnings).
  - `bash -n tests/run-arma-tests.sh` → exit 0.
  - `cargo test --locked --manifest-path extension/aic_jev/Cargo.toml` → exit 0 (`47 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 1.01s`; `tests/live_api.rs`: `1 ignored`).
  - `cargo clippy --locked --manifest-path extension/aic_jev/Cargo.toml --all-targets -- -D warnings` → exit 0.
  - `git diff 497c193..HEAD -- extension/aic_jev/dist/` → `0` bytes (untouched).
- **Untouched artifacts & unavailable tools:** `extension/aic_jev/dist/` untouched. `hemtt`, `arma3server` / `arma3server_x64.exe`, and `shellcheck` are unavailable in this Linux VM; `tests/live_api.rs` (`#[ignore]`) requires `TYPESAFE_API_KEY` + network.
- **Concrete next step:** Commit Wave 5 locally on `goal/bugfixes-and-ai-improvements` (do not push). Ready for user review, push/PR creation, GitHub Actions (`HEMTT check & build`, extension builds), and live Arma 3 dedicated-server mission verification (`t_support`, `t_f09_cas_rearm`, `t_para_flow`, `t_hot_lz`, `t_airlift`, `t_stress`, `t_posts`, `t_city`).

### 2026-12-20 — Antigravity / Deep Pass 2 Waves 6–9 (goal/bugfixes-and-ai-improvements)

- **Authorized scope:** Second `/goal Bug review and fixes. and AI IMPROVEMENT` campaign covering all untouched SQF files, Rust `aic_jev` extension, static linter `tests/lint-sqf.py`, mission test harness/suites, and docs sync. Local commits only on `goal/bugfixes-and-ai-improvements` (unpushed).
- **Start branch/commit → resulting branch/commit:** `goal/bugfixes-and-ai-improvements` @ `eac0c54` (Wave 5) → `9e382f6` (Wave 6), `fd66e82` (Wave 7), `092ef17` (Wave 8), plus this Wave 9 commit.
- **IDs touched and status transitions:**
  - `I01`, `I03`: remain `FIXED` (PR #17 merged at `497c193`); dated Wave 9 follow-up notes appended.
  - `I02`: remains `IN_REVIEW` (unmerged on `goal/bugfixes-and-ai-improvements`); Waves 6–9 history appended.
  - All claims released (`—`).
- **Work completed across Waves 6–9:**
  - **Wave 6 (`9e382f6`, 22 files, +244/-118):** Core, HC, Groups, and Orders fixes + tactical AI upgrades (`config.cpp`, `fn_moduleAttr`, `fn_removeCommander`, `fn_hcBalance`, `fn_registerGroups`, `fn_splitGroup`, `fn_splitForAttack`, `fn_groupEngaged`, `fn_attachGroupEHs`, `fn_availableGroups`, `fn_drainOrders`, `fn_issueOrder`, `fn_queueOrder`, `fn_garrisonBuildings`, `fn_garrisonLayout`, `fn_garrisonPath`, `fn_monitorOrders`, `fn_rallyPoint`, `fn_rallySpot`, `fn_sentryWatch`, `fn_spreadCycle`, `fn_teamCycle`).
  - **Wave 7 (`fd66e82`, 23 files, +569/-244):** Logistics, Fast-Rope, Cache, DynSim, Parks, Support, and Intel fixes + tactical AI upgrades (`fn_createCommander` `"lastCapTime"`, `fn_collectObjectives` parallel numeric sort, `fn_updateObjectives` `heliPads`/`parkBase`/`parkPad` prune + `groupLeader`, `fn_cacheGroup` atomic `isNil`, `fn_cacheCycle` `setGroupOwner 2`, `fn_dynSimCycle` anti-air/alert/airborne wake grid, `fn_parkSlot` offset layouts + clearance, `fn_fortifyPlan` numeric sort, `fn_canLeaveGarrison`, `fn_cleanupCycle`, `fn_rearmVehicle`, `fn_orderTransport`/`fn_joinRide`/`fn_airliftFor`, `fn_heliInsert`/`fn_ropeOrigins`/`fn_fastRope`/`fn_ropePoint`, `fn_airfields`/`fn_onRunway`, `fn_fireMission` optional 8th `_sheaf` + ETA checks, `fn_tasksAir` `"lastCapTime"`, `fn_supportCycle` counter-battery, ballistic lead, sheaf dispersion, urgent CAP scramble).
  - **Wave 8 (`092ef17`, 16 files, +704/-200):** Jev SQF client (`fn_jevAsk` atomic `isNil` + JSON outside `isNil`, `fn_jevCallback` `_asked` out-of-order guard, `fn_jevState` commander-scoped `"lastEnemyPow"` + `enemy_est`/`cap_ready`/`at`/`threats_ca`/`urban`/`aa`/`arm`, `fn_jevAdvisor` actionable `main_effort` + `artyGuns` range check), Strategy (`fn_effectiveEnemyPower` unobserved-garrison prior, `fn_determineStance`, `fn_checkAttackFeasibility` `eff/raw` density sort, `fn_scoreObjectives` 4-tuple `objThreats` + corridor/encirclement/salient/counter-attack urgency, `fn_buildTargets` cache reuse + water/`NAVAL` exclusion, `fn_allocateForces`, `fn_assaultCycle`), UI (`fn_updateDebugMarkers` quantized diff + AA ellipses + `ARM`/`ARTY`/`STG`/`OVR`/`ABRT`/`AT` tags), and Rust `extension/aic_jev/src/{jev,http,lib,sqf}.rs` (object + non-empty `"type"`, `score.abs() <= f32::MAX`, `Retry-After` on HTTP 503, 10 new tests).
  - **Wave 9 (this commit):** Removed terminal nested `exitWith` in `fn_allocateForces.sqf:1511`; strengthened `tests/lint-sqf.py` (`CfgFunctions` cross-category dupes & `file` path match, direct binary `AIC_fnc_do` arg check, `CfgRemoteExec` Functions/Commands separation, and checks 21–25: `_forEachIndex` outside `forEach`, terminal nested `exitWith`, detached `getOrDefault` mutation, `L-S04`/`L-S07`, and 2-element `BIS_fnc_findSafePos` blacklists); hardened `tests/missions/common/harness.sqf` (`AIC_T_squad` bounds, `AIC_T_cleanup` `west`/`east`/`independent` + non-player/non-HC guard + `allDead`/`Land_HelipadEmpty_F` cleanup); eliminated all 7 `findEmptyPosition > 50 m` warnings (`t_airlift`, `t_para_flow`, `t_fastrope`, `t_heli_ride`, `t_heli_riders`, `t_heli_twice`, `t_hot_lz`); guarded empty `_rp`/`_dz` (`t_ropes`, `t_para_flow`); fixed `t_jev.sqf` float32 literal (`12345678`) and expanded `t_jev`, `t_setidle`, `t_f09_cas_rearm`, `t_replan`, `t_f03_f04_surplus`, and `t_f08_power`; synced `CONTRACT.md`, `docs/REVIEW_TRACKER.md`, and `docs/MODEL_HANDOFF.md`.
- **Tests actually run, environment, exact results (Linux VM, Ubuntu 24.04):**
  - `PYTHONDONTWRITEBYTECODE=1 python3 tests/lint-sqf.py` → exit 0, **0 errors, 0 warnings**: `OK: 206 SQF files, CfgFunctions 1:1 (163 functions), 67 cmdTable commands (6 unary), 71 settings, 6 CfgRemoteExec entries, module/macro/CONTRACT/version/clock/scope/style/blacklist checks, mission wiring, and bash -n passed.`
  - `bash -n tests/run-arma-tests.sh` → exit 0 (`bash -n OK`).
  - `cargo test --locked --manifest-path extension/aic_jev/Cargo.toml` → exit 0: `test result: ok. 57 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 1.02s` (`tests/live_api.rs`: `0 passed; 0 failed; 1 ignored`, needs `TYPESAFE_API_KEY` and network access; doc-tests: `0 passed; 0 failed; 0 ignored`).
  - `cargo clippy --locked --manifest-path extension/aic_jev/Cargo.toml --all-targets -- -D warnings` → exit 0 (`Finished dev profile [unoptimized + debuginfo] target(s) in 0.14s`).
  - `git diff 497c193..HEAD -- extension/aic_jev/dist/` → `0` bytes (untouched).
- **Untouched artifacts & unavailable tools:** `extension/aic_jev/dist/` untouched. `hemtt`, `arma3server` / `arma3server_x64.exe`, and `shellcheck` are unavailable in this Linux VM; `tests/live_api.rs` (`#[ignore]`) requires `TYPESAFE_API_KEY` + network.
- **Concrete next step:** Commit Wave 9 locally on `goal/bugfixes-and-ai-improvements` (do not push), then run Wave 10 independent parallel read-only audit across `eac0c54..HEAD` and final verification.

### 2026-12-20 — Antigravity / Wave 10 Independent Audit Fixes & Final Verification (goal/bugfixes-and-ai-improvements)

- **Authorized scope:** Wave 10 independent 3-auditor read-only review across `eac0c54..a58d859` (Waves 6–9), applying all confirmed fixes, syncing docs, running final 4-check local verification, and committing locally (**unpushed**).
- **Start branch/commit → resulting branch/commit:** `goal/bugfixes-and-ai-improvements` @ `a58d859` (Wave 9; preceded by `9e382f6` Wave 6, `fd66e82` Wave 7, `092ef17` Wave 8, `eac0c54` Wave 5, `da0efdc` Wave 4, `66046d0` Wave 3, `6210ba8` Waves 1–2 on top of merged PR #17 `497c193`) → local unpushed Wave 10 commit.
- **IDs touched and status transitions:** `I01`, `I03` remain `FIXED` (PR #17 `497c193`); `I02` remains `IN_REVIEW` (unmerged on `goal/bugfixes-and-ai-improvements`). All claims released (`—`).
- **17 confirmed findings fixed across Waves 6–9:**
  - **Waves 6–7 SQF (Auditor A, 5 findings):**
    1. `fn_fortifyPlan.sqf:255` (`HIGH`): undefined `_rCands` → `_rKeys` in roadblock loop.
    2. `fn_rallyPoint.sqf:155-161` (`HIGH`): moved `_hq` corridor check lazily inside `_hqBehind` behind `_hqValid`.
    3. `fn_fastRope.sqf:271-285` (`MED`): replaced `(_estFeet - _gz) < 6` gate with continuous sliding vertical raycast (`_estFeet < _top - 0.5`) to detect roofs/bridges/decks `>= 8 m`.
    4. `fn_supportCycle.sqf:457-492,604-608` (`MED`): added contact-level `_fnc_hasFreshArty` (`type == "ARTY"`, `!airborne`, 2D `pos`, age `<= 60 s`, `err <= 500`) and restricted `_cbOnly` aim contact selection to fresh `ARTY` contacts.
    5. `fn_sentryWatch.sqf:71` (`LOW`): switched `Air` altitude check to `getPosASL` over water.
  - **Wave 8 SQF & Rust (Auditor B, 4 findings):**
    6. `fn_effectiveEnemyPower.sqf` (`HIGH`): separated confirmed `_objEst` from speculative prior delta `_priorAdd` and capped speculative priors at `0.85 * ownPower` (preventing `DEFENSIVE` no-recon deadlock across multiple stale hostile objectives).
    7. `fn_updateObjectives.sqf` & `fn_scoreObjectives.sqf` (`MED`): added dedicated `"lostTime"` timestamp on loss (preserved across contested transitions, deleted on recapture) and switched `_counterWin` to read `"lostTime"`.
    8. `fn_jevCallback.sqf:181-189` (`LOW`): moved `stats.answered` increment and `stats.failStreak = 0` inside the stored `_asked >= _prevAsked` branch.
    9. `extension/aic_jev/src/http.rs` (`LOW`): returned `String` from `read_http_request` and reused it in `mock_http_sends_authorization_header_and_redacts_key_in_errors` to avoid TCP framing flakes.
  - **Wave 9 linter, harness, tests & docs (Auditor C, 8 findings):**
    10. `t_setidle.sqf` (`HIGH`): replaced `-1`/`[]` checks for deleted keys with `!("reconStart" in _rec)`, `!("reconLimit" in _rec)`, and `!("reconPos" in _rec)`.
    11. `tests/lint-sqf.py` Check 21 (`MED`): accepted `forEachReversed`, moved `count` to `after` block check, added `re.IGNORECASE` on `add*EventHandler`.
    12. `tests/lint-sqf.py` `check_cfg_functions` & `parse_cfg_remote_exec` (`MED`): tokenized `co` instead of `nc`, cleared `pending_cat` on `;`, enforced case-insensitive duplicate/overlap detection, and stripped nested `{ ... }` sub-blocks before validating category `file = "..."`.
    13. `CONTRACT.md:207` (`MED`): corrected `"objThreats"` 4-tuple to `[pos2D, radius, threatPower, armorPower]`.
    14. `CONTRACT.md:832-839` (`MED`): synced all 7 `AIC_fnc_jevAdvisor` prompts verbatim with `fn_jevAdvisor.sqf:227-268` (removed fabricated `'enemy_est'` from `intel_stale`).
    15. `tests/lint-sqf.py` Check 23 (`LOW`): added `re.IGNORECASE`, whitespace-normalized default arg, unbounded whitespace/`)` scan, and `merge`/`insert`.
    16. `harness.sqf:94` (`LOW`): expanded `AIC_T_cleanup` `allGroups` filter to `[west, east, independent, civilian, sideEnemy]` (still excluding `sideLogic`).
    17. `t_f08_power.sqf` (`LOW`) + `t_jev.sqf`: added 4-objective prior-cap assertion, moved `_ehCmd` creation before `_exG` so `AIC_exclude` is tested non-vacuously, and asserted `!_cbStale` with `stats.answered == 1` in `t_jev.sqf`.
- **Tests actually run, environment, exact results (Linux VM, Ubuntu 24.04):**
  - `PYTHONDONTWRITEBYTECODE=1 python3 tests/lint-sqf.py` → exit 0, **0 errors, 0 warnings**: `OK: 206 SQF files, CfgFunctions 1:1 (163 functions), 67 cmdTable commands (6 unary), 71 settings, 6 CfgRemoteExec entries, module/macro/CONTRACT/version/clock/scope/style/blacklist checks, mission wiring, and bash -n passed.`
  - `bash -n tests/run-arma-tests.sh` → exit 0 (`bash -n OK`).
  - `cargo test --locked --manifest-path extension/aic_jev/Cargo.toml` → exit 0: `test result: ok. 57 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 1.02s` (`tests/live_api.rs`: `0 passed; 0 failed; 1 ignored`, needs `TYPESAFE_API_KEY` and network access; doc-tests: `0 passed; 0 failed; 0 ignored`).
  - `cargo clippy --locked --manifest-path extension/aic_jev/Cargo.toml --all-targets -- -D warnings` → exit 0 (`Finished dev profile [unoptimized + debuginfo] target(s) in 0.45s`).
  - `git diff 497c193..HEAD -- extension/aic_jev/dist/` → `0` bytes (`dist_unstaged=0`; untouched).
- **Untouched artifacts & unavailable tools:** `extension/aic_jev/dist/` untouched. `hemtt`, `arma3server` / `arma3server_x64.exe`, and `shellcheck` are unavailable in this Linux VM; `tests/live_api.rs` (`#[ignore]`) requires `TYPESAFE_API_KEY` + network.
- **Concrete next step:** Branch `goal/bugfixes-and-ai-improvements` is clean and ready locally (unpushed). Push and open a PR when authorized, run GitHub Actions (`sqf-and-hemtt.yml`, `build-extension.yml`), and execute `./tests/run-arma-tests.sh` on an Arma 3 host (`aic_regression.VR`, `aic_scenarios.Stratis`, `aic_city.Altis`, `aic_airlift.Tanoa`, `aic_stress.Altis`, `HC=1`, and `MODS="@CBA_A3;@ace"`).

### 2026-12-21 — Antigravity / 54-Bug Review & Waves 11–15 Fixes (goal/bugfixes-and-ai-improvements)

- **Authorized scope:** 5-way parallel read-only bug review at `cb3fe33` (54 verified bugs: 0 CRITICAL, 10 HIGH, 29 MEDIUM, 15 LOW) followed by user-requested `fix all` across Waves 11–15. Local commits only on `goal/bugfixes-and-ai-improvements` (**unpushed**).
- **Start branch/commit → resulting branch/commit:** `goal/bugfixes-and-ai-improvements` @ `cb3fe33` (Wave 10; base merged PR #17 `497c193`) → `145122b` (Wave 11), `f5bf72a` (Wave 12), `a82b4e3` (Wave 13), `37f03b0` (Wave 14), plus this Wave 15 commit.
- **IDs touched and status transitions:**
  - `I01`, `I03`: remain `FIXED` (PR #17 merged at `497c193`); dated Wave 15 notes appended.
  - `I02`: remains `IN_REVIEW` (unmerged on `goal/bugfixes-and-ai-improvements`); Waves 11–14 note appended.
  - All claims released (`—`).
- **Work completed across Waves 11–15 (54/54 verified bugs fixed):**
  - **Wave 11 (`145122b`, Core / HC / Groups; 8 bugs, 8 files, +84/-41):** `fn_updateGroups.sqf` & `fn_hcBalance.sqf` (`fullCrew [_v, "", false]` FFV real-crew filter; bail-out recovery `locked != 2` + `AIC_dismounted`/`AIC_pathOff` clear + batched `allowGetIn`/`orderGetIn`; `AIC_fnc_groupLeader`), `fn_cmdTable.sqf` (single-object/`grpNull` `"join"`/`"joinSilent"` + `"join"` in `batch`), `fn_registerGroups.sqf` (`AIC_fnc_attachGroupEHs` on returned HC groups), `fn_groupEngaged.sqf` (urgent `"losses"` before `"contact"`/`"under fire"`), `fn_splitGroup.sqf` & `fn_splitPassengers.sqf` (`"AIC_noCache"` inheritance), `fn_createCommander.sqf` (`markerShape`).
  - **Wave 12 (`f5bf72a`, Strategy / Support; 9 bugs, 7 files, +71/-37):** `fn_effectiveEnemyPower.sqf` (`_hasUnobservedHostile` split from `_hasHostileObj`; aggression-bounded prior/fallback cap `((0.5 + _aggr) / 0.95) min 0.85` / `0.75`), `fn_assaultCycle.sqf` (outside-only `SBF`, `!_failed` reserve commit, expanded `_airborneRide`, `getArtilleryETA >= 0` in `_artyReady`), `fn_landAtAirfield.sqf` (`"true" configClasses _sec`, `ilsDirection` untouched), `fn_rearmCycle.sqf` (`AIC_fnc_groupLeader` + Plane scan + guarded `lastPos`), `fn_artyGuns.sqf` (`getArtilleryETA >= 0`), `fn_tasksAir.sqf` (freshness `120 s` CAS / `45 s` CAP + skip airborne in CAS), `fn_supportCycle.sqf` (`!surfaceIsWater _pWind` smoke aimpoint).
  - **Wave 13 (`a82b4e3`, Orders / Garrison / Combat; 15 bugs, 13 files, +137/-28):** `fn_monitorOrders.sqf` (immobile-RTB guard, `NAVAL` `_dist`, stale QRF owner clear, patrol `HOLD` 100 m skip, idle heli RTB `_base`, `AWARE`/`YELLOW`/`NORMAL` reset), `AIC_postedVehicles` tracking/cleanup & `AIC_gunner`/`AIC_vehSlow` guards (`fn_orderDefend`, `fn_clearWaypoints`, `fn_garrisonPath`, `fn_vehiclePostWatch`, `fn_groupEvent`), `fn_monitorVehiclePosts.sqf` (calm re-hold + `ASLToAGL getPosASL`), `fn_monitorGarrison.sqf` (timed-out unseated gunner release + `ASLToAGL getPosASL`), `fn_issueOrder.sqf` (`_clearedRide` `IDLE`, clear RTB/defend/stuckCount fields), `fn_orderRecon.sqf` (`assignedVehicle` fallback), `fn_suppressWatch.sqf` (dual-muzzle `weaponState` index 4 + `_orderToken` exit guard), `fn_orderAssault.sqf` (water guard on `_sbfFallback`), `fn_orderPatrol.sqf` (`YELLOW`/`NORMAL`).
  - **Wave 14 (`37f03b0`, Logistics / Transport / Cache / Supply / Fortify; 15 bugs + Wave 11 follow-up, 15 files, +238/-68):** `fn_updateGroups.sqf` (unconditional `AIC_dismounted`/`AIC_pathOff` clear above `_calmShort`), `fn_heliInsert.sqf` (`PICKUP -> RIDE`, `pickupLz`/`AIC_loadCargo` clear, `_fnc_ropeOff` `_landTime = time; _low = false;`, block `LAND -> HOT` while `ropeFailed && isNull lz`), `fn_transportCycle.sqf` (all-aboard rider `RIDE`, 1-elem `["cargo"]` `_fnc_boardFallback`, `!_isRider` `doMove` guards, hover paradrop riders + `else` relocate), `fn_transportRelocateLz.sqf` (`lzMoveState` check), `fn_airliftCycle.sqf` (`groundStallTime` abort), `fn_garrisonCycle.sqf` & `fn_garrisonQrf.sqf` (optional 9th `_queued` param), `fn_cacheCycle.sqf` (`cacheWanted = true` before `!local`), `fn_transportReturn.sqf` (`canMove` + `AIC_fnc_heldAirfield` already-down check + `lastPos`/`lastMoveTime`), `fn_recoverCycle.sqf` (`useTransport`), `fn_fortifyCycle.sqf` (`groupLeader` & free-unit reach), `fn_airliftFor.sqf` (`AWARE`/`FULL`), `fn_orderTransport.sqf` (`ropeBusy`/`ropeTime`/`aborting`/`abortTime` clear), `fn_supplyCycle.sqf` (`_cargoOverride` HC writes + `_taken` retention), `fn_deleteGroup.sqf` (top-level `local` `exitWith` + `_owner <= 0` guard).
  - **Wave 15 (this commit, Linter / Harness / Tests / Runner & Docs; 5 bugs, 5 code files + 3 docs):** `tests/missions/common/harness.sqf` (remove added `"ExtensionCallback"` EH before restore, deep-copy `jev` restore, clear `AIC_T_savedNs = nil` after `AIC_T_cleanup`), `tests/missions/aic_city.Altis/tests/t_airfield.sqf` (`_forEachIndex != _i`), `tests/missions/aic_regression.VR/tests/t_f08_power.sqf` (confirmed-empty hostile obj + `aggression = 0` prior-cap assertions), `tests/run-arma-tests.sh` (`tasklist //FI` grep without `pipefail` SIGPIPE, `mv ... || true`, `wait "$HP" 2>/dev/null || true; sleep 1`), `tests/lint-sqf.py` (`_parse_module_cfg_attrs` `veh_co`/`body_co`, `check_jev_clock_hygiene` `_asked`/`adviceTime`/`lastEnemyPow` + scoped `pending_vars` + `_x` predicate tainting, Check 23 3-arg `insertDefault = true` & matching-paren unwrap), and doc sync (`CONTRACT.md`, `docs/REVIEW_TRACKER.md`, `docs/MODEL_HANDOFF.md`).
- **Tests actually run, environment, exact results (Linux VM, Ubuntu 24.04):**
  - `PYTHONDONTWRITEBYTECODE=1 python3 tests/lint-sqf.py` → exit 0, **0 errors, 0 warnings**: `OK: 206 SQF files, CfgFunctions 1:1 (163 functions), 67 cmdTable commands (6 unary), 71 settings, 6 CfgRemoteExec entries, module/macro/CONTRACT/version/clock/scope/style/blacklist checks, mission wiring, and bash -n passed.`
  - `bash -n tests/run-arma-tests.sh` → exit 0 (`bash -n OK`).
  - `cargo test --locked --manifest-path extension/aic_jev/Cargo.toml` → exit 0: `test result: ok. 57 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 1.03s` (`tests/live_api.rs`: `0 passed; 0 failed; 1 ignored, needs TYPESAFE_API_KEY and network access`; doc-tests: `0 passed; 0 failed; 0 ignored`).
  - `cargo clippy --locked --manifest-path extension/aic_jev/Cargo.toml --all-targets -- -D warnings` → exit 0 (`Finished dev profile [unoptimized + debuginfo] target(s) in 0.24s`).
  - Inline Python unit checks importing `tests/lint-sqf.py` → exit 0 (`ALL INLINE LINTER CHECKS PASSED`: `_parse_module_cfg_attrs` ignores `}`/`;`/`class` in strings; `check_jev_clock_hygiene` catches `_asked`, `adviceTime`, `lastEnemyPow`, `_pending get`/`getOrDefault ["time", ...]`, and `_rawAsk select { time - _x < 60 }` while passing `diag_tickTime`; Check 23 flags `(_map getOrDefault ["k", []]) pushBack _x;` and allows `(_outer get (_map getOrDefault ["k", []])) pushBack _x;` and `(_map getOrDefault ["k", [], true]) pushBack _x;`).
  - `git diff --stat 497c193..HEAD -- extension/aic_jev/dist/ | wc -c` → `0`; unstaged `dist/` diff → `0` bytes (untouched).
- **Zero-bug areas confirmed in the 5-way review:** `AIC_fnc_jevCallback`, `AIC_fnc_jevState`, `extension/aic_jev/`, `addons/main/functions/ui/`, `addons/main/functions/intel/`, configs, and `.github/workflows/`.
- **Untouched artifacts & unavailable tools:** `extension/aic_jev/dist/` untouched. `hemtt`, `arma3server` / `arma3server_x64.exe`, and `shellcheck` are unavailable in this Linux VM; `tests/live_api.rs` (`#[ignore]`) requires `TYPESAFE_API_KEY` + network.
- **Concrete next step:** Branch `goal/bugfixes-and-ai-improvements` contains Waves 1–15 locally (unpushed). Push and open a PR when authorized, run GitHub Actions (`sqf-and-hemtt.yml`, `build-extension.yml`), and execute `./tests/run-arma-tests.sh` on an Arma 3 host.

### 2026-12-21 — Claude (Opus 5.6), first in-game runs since PR #14, review of PRs #15–#18

- **Authorized scope:** code review, fixes and PRs; the owner then handed over the project, including merge decisions.
- **Start → result:** `497c193` → [`dfe86d9`](https://github.com/crabman436/Arma-3-ai-mod/commit/dfe86d9) on `claude/arma3-ai-coordination-qilgd4`.
- **Work completed:**
  - Reviewed PRs #15–#17: F14–F18 found and fixed ([PR #19](https://github.com/crabman436/Arma-3-ai-mod/pull/19)–[PR #22](https://github.com/crabman436/Arma-3-ai-mod/pull/22)). [PR #23](https://github.com/crabman436/Arma-3-ai-mod/pull/23) repairs regression tests that had never run in Arma.
  - Reviewed PR #18: 14 defects by review and one in-game (fast rope), all fixed in [PR #24](https://github.com/crabman436/Arma-3-ai-mod/pull/24), which contains all of PR #18. Its table lists each one.
- **Tests run** (local Windows 11 PC, Arma 3 dedicated server, `-showScriptErrors`, no other mods):
  - PRs #19–#23 combined (tree of `6d49167`): 344 pass, 0 fail, no script errors.
  - PR #24: 443 pass, 3 fail at `5a1d069`. The 3 failures were test setups, fixed in `d3576ee` and passed 12 runs of 12. The full suite was not repeated after that; `addons/` did not change.
  - Load test, 80 groups a side for 600 s, one run of each version side by side: FPS 29 with both; planning cycle 2382 / 2232 ms (west / east) against 2071 / 1901 ms before PR #24.
  - Linter, `hemtt check`, `hemtt build`: pass. Rust tests: pass in CI (no `cargo` on this PC).
- **Status transitions:** F14, F15, F16, F18 created → VERIFIED; F17 created → FIXED; I01 FIXED → VERIFIED; I02 IN_REVIEW → FIXED. F01–F13, I03–I07 and R01–R02 were not reassessed, though most of F02–F13 have tests in the suite that passed.
- **Not tested / open:**
  - Human players, other mods (ACE, CBA), more than one headless client.
  - F17: `switchMove` and `sideChat` in whitelist mode, and the exploit itself.
  - `extension/aic_jev/dist/` is still the build of `caf761d`; PR #18's Rust changes are not in it. The old binaries work with the new scripts.
- **Lessons for tests:**
  - A test commander must stay `"enabled"`: the helicopter and airlift watchers end when it is not. `AIC_T_cmd` stops only its planning loop.
  - `isTouchingGround` follows a teleport a frame later, and a deleted object is still listed until the next frame.
  - `lineIntersectsSurfaces` hits rope segments.
  - `exitWith` in a `then {}` block leaves only that block.
- **Claims:** none held.
- **Concrete next step:** review the IN_REVIEW status of F01–F13 against the passing tests, then rebuild the `dist/` binaries.

### 2026-12-21 — Claude (Opus 5.6), Jev binaries, F01–F13 verified, F19

- **Authorized scope:** the owner asked for the extension rebuild and the review of F01–F13.
- **Start → result:** `3921f8f` → [`8f5dbc9`](https://github.com/crabman436/Arma-3-ai-mod/commit/8f5dbc9) on `claude/arma3-ai-coordination-qilgd4`.
- **Work completed:**
  - [PR #26](https://github.com/crabman436/Arma-3-ai-mod/pull/26): `extension/aic_jev/dist/` holds the artifacts of run 50951450002, built from `dfe86d9`. New test `t_jev_ext`.
  - [PR #27](https://github.com/crabman436/Arma-3-ai-mod/pull/27): tests for the open acceptance checks of F01–F13; F19 found and fixed (`AIC_fnc_airReveal`); the HEMTT action in CI gets a token, its check had failed at random.
- **Tests run** (local Windows 11 PC, Arma 3 dedicated server, `-showScriptErrors`, no other mods):
  - Full suite, all four maps, at [`bb654a5`](https://github.com/crabman436/Arma-3-ai-mod/commit/bb654a5): full suite on the same tree: 510 pass, 1 fail (`t_city`).
  - The F01–F13 tests on a build with the 13 old bugs put back: each of them fails.
  - Strikes from 4 km, before and after F19: see the record.
  - Linter, `hemtt build`: pass.
  - The failure: two city garrison posts 43 m apart, more than 50 m wanted; that check passed in 3 of 3 repeats. In them another check of `t_city` failed once (highest man 5.1 m up, more than 6 m wanted). Both depend on random placement.
  - `t_heli_riders`, 13 complete flights on both builds: one helicopter lost (R04), one stuck (F20), one man lost.
- **Status transitions:** F01–F13 IN_REVIEW → VERIFIED; F19 created → VERIFIED; F20 created → OPEN; R03, R04 created → NEEDS_REPRO.
- **Not tested / open:**
  - A real request to the Jev API; the Linux extension inside Arma.
  - Human players (the headless client played one), other mods, more than one headless client.
  - The `CAP` part of `airReveal`.
- **Lessons for tests:**
  - A headless client can play a soldier: give it the group (`setGroupOwner`), then `[_unit] remoteExec ["selectPlayer", _owner]`. The server then sees `isPlayer`. Until it is given back it is no headless client. See `t_player`.
  - `AIC_T_veh` puts planes on the ground. Use `createVehicle [..., "FLY"]` for one that has to fight.
  - The engine forgets revealed targets beyond `viewDistance`.
- **Claims:** none held.
- **Concrete next step:** F20, then R03 and R04, then the open checks of F17 with the player method of `t_player`.

### 2026-12-22 — Claude (Opus 5.6), agent instruction audit

- **Authorized scope:** the owner asked for an audit of the agent instructions, then for the proposed edits.
- **Start → result:** `b61fec9` → branch `claude/prompt-audit-fixes`.
- **Work completed:** instruction text only, no mod code.
  - `AGENTS.md` and the `code-swarm` description: a swarm is for batches that split into independent tasks on separate files.
  - `code-swarm`: the lead is no longer named after one model. The rule is that no worker or reviewer runs on the lead's own model.
  - `code-swarm` templates: the example guard is named by what it is. The old line range pointed at header comments.
- **Tests run:** none; no code changed. The named guard exists in `fn_orderDefend.sqf`.
- **Status transitions:** none.
- **Not changed / open:** the `code-swarm` evals still ask for F03–F05 and I03, which are already done. They need open items before the next run.
- **Claims:** none held.
- **Concrete next step:** unchanged: F20, then R03 and R04, then the open checks of F17.

### 2026-12-22 — Claude (Opus 5.6), code-swarm removed

- **Authorized scope:** the owner asked to remove the `code-swarm` skill.
- **Start → result:** `e5bcd6c` → branch `claude/remove-code-swarm`.
- **Work completed:** `.claude/skills/code-swarm/` deleted with its templates and evals, and its line in `AGENTS.md`. No mod code. This also closes the open point about its evals in the note above.
- **Decision:** when the owner's sessions split work, Sonnet agents scout and check, and the lead session writes every fix.
- **Tests run:** none; no code changed.
- **Status transitions:** none.
- **Claims:** none held.
- **Concrete next step:** unchanged: F20, then R03 and R04, then the open checks of F17.

### 2026-12-22 — Claude (Opus 5.6), I08 step 1: a battle of 215 groups and its numbers

- **Authorized scope:** the owner asked for work on large armies (I08), one PR per step.
- **Start → result:** `d0ab36d` → branch `claude/large-battle-test`.
- **Work completed:** new test mission `aic_battle.Altis`; no mod code.
  - `t_battle`: 113 BLUFOR groups at the main airfield against 102 independent groups at Kavala. It prints `RESULT` lines to compare versions with; only "the commander still runs" and the engine's group limit are checks.
  - `t_targets`: checks that the `targets` command finds the same enemies as `nearTargets` plus a script filter, and how long both take.
- **Tests run (Arma 3 2.22, dedicated server):** `aic_battle.Altis` SOAK=2700: all checks passed, no script errors. The numbers are in I08. `aic_stress.Altis` with 110 groups a side: 9/9.
- **Status transitions:** I08 stays IN_PROGRESS.
- **For whoever compares runs:** squads stored by the unit cache count as in position only if they were there when stored. The baseline run in I08 still counted all of them.
- **Claims:** I08, token `claude/large-battles`.
- **Concrete next step:** I08 step 2, orders at once.

### 2026-12-23 — Claude (Opus 5.6), steps 1–19 of the large-battle and realism plan

- **Authorized scope:** the maintainer approved the [plan](plans/2026-12-22-large-battles.md) with all 19 steps, wants one pull request per step, and leaves merge decisions to this contributor. On 2026-12-23 they asked for more fixes and realism: [steps 20–29](plans/2026-12-23-more-realism.md).
- **Start → result:** `d0ab36d` → [`0f39f52`](https://github.com/crabman436/Arma-3-ai-mod/commit/0f39f52) on `claude/arma3-ai-coordination-qilgd4`.
- **Work completed:** steps 1–19 ([PR #31](https://github.com/crabman436/Arma-3-ai-mod/pull/31)–[PR #48](https://github.com/crabman436/Arma-3-ai-mod/pull/48), [PR #51](https://github.com/crabman436/Arma-3-ai-mod/pull/51)–[PR #53](https://github.com/crabman436/Arma-3-ai-mod/pull/53)), a server crash when squads merge ([PR #50](https://github.com/crabman436/Arma-3-ai-mod/pull/50)), vehicles that stopped for good on the march ([PR #54](https://github.com/crabman436/Arma-3-ai-mod/pull/54)). Every new behaviour has a setting that turns it off.
- **Tests run** (local Windows 11 PC, Arma 3 2.22 dedicated server, `-showScriptErrors`, no other mods, no headless client):
  - Full suite with steps 1–19: 505 pass, 2 fail; both fixed and passed when run again. The full suite was not repeated after that.
  - Stratis scenarios with all steps and the march fix (`d4d37ce`): 91 pass, 0 fail.
  - Large battle (`fc55edd`, 1090 men, 45 minutes) and closer battle (`5e535c1`): numbers in I08 of the tracker.
- **Status transitions:** I10 OPEN → FIXED; F21 created → VERIFIED; F22, F23 created → FIXED; R05 created → NEEDS_REPRO. I08 stays IN_PROGRESS: too few defenders stand at their positions.
- **Not tested / open:**
  - R05: the server crashed once and hung once in large battles, inside the engine's memory allocator. Cause unknown.
  - Human players, other mods, a headless client together with steps 11–19.
  - The closer battle with PR #54 in it.
- **Claims:** I08–I10 (`claude/large-battles`).
- **Concrete next step:** posts for all men of a garrison (I08), then steps 20–29, one pull request each.

### 2026-12-23 — Claude (Opus 5.6), steps 20–42 of the realism plans

- **Authorized scope:** the maintainer asked on 2026-12-23 for more fixes and realism: [steps 20–29](plans/2026-12-23-more-realism.md) and [30–44](plans/2026-12-23-moving-together.md), one pull request per step, merge decisions left to this contributor.
- **Start → result:** `120c4cb` → `14b182b8`. State: landed on 2026-12-23, 53 pull requests (#75 to #106, #121 to #136 and #157 to #161).
- **Work completed:** steps 20–29 (table in I11), groups that leave command ([#82](https://github.com/crabman436/Arma-3-ai-mod/pull/82)), fire support ([#84](https://github.com/crabman436/Arma-3-ai-mod/pull/84)), attacks ([#85](https://github.com/crabman436/Arma-3-ai-mod/pull/85)), stuck vehicles ([#86](https://github.com/crabman436/Arma-3-ai-mod/pull/86)), headless clients ([#87](https://github.com/crabman436/Arma-3-ai-mod/pull/87)), stored squads ([#89](https://github.com/crabman436/Arma-3-ai-mod/pull/89)), garrison posts ([#90](https://github.com/crabman436/Arma-3-ai-mod/pull/90)), rides ([#92](https://github.com/crabman436/Arma-3-ai-mod/pull/92)); steps 30–36 (I12) and 37–42 (I13), each with the list of what was changed along with them. Every new behaviour has a setting that turns it off; the fixes have none, except the four of the attacks (`carefulWalkIns`, `attackStrengthCheck`, `marchWhileScouting`, `keepPressure`).
- **What a mission notices without a change** (README, "What is new"):
  - New and on: `steadyAssaults`, `huntIntruders`, `helpTogether`, `frontTownsFirst`, `safeRoads`, `shutRoads`, `readyFromStart`, `qrfKeepTime` (600 s), and those of steps 20–36, except `convoyEscorts` and `lookouts`.
  - Off: `convoyEscorts` (after an attack the next convoy can take the same road again without an escort where that road runs far from the straight line between the bases, `t_escort`), `lookouts` (the three men lie in the right place but did not notice a squad walking towards them at 180 m in any of three runs, `t_lookout`), `baseLife` (commanders of some vehicles stay in their seats, `t_base_life`), and `orderOfMarch`. That was on in unpublished builds of 2026-12-23 (`72008f40` to `3ead6255`); the version published before has no columns. An attack waited 212 s for its column in one battle, and in `t_column` with a later attempt the last vehicle came 129 s after the first. In five test battles 22 of 42 vehicles lost their column.
  - Without a setting: gun cars count 3 each towards the armour of a threat; a place with an unknown owner counts as the enemy's while there is an assault on it (roads, drop-off points); bullets that pass close end a scout's job; the time a captured place is held counts from the capture; tanks and APCs in pairs are at most 80 m ahead of each other in a turn; commanders think in turns; a squad in contact counts its ammunition every second cycle.
  - Known limits: a place that got no share of `fortifyMaxObjects` at the start is not dug in later unless it is lost and taken back (repair in the second landing); no town has counter-attacked a lost block in a long battle yet; mortars get no new shells; with ACE3 loaded supply trucks have nothing to give (read in its code, not tried); a squad is commanded while its player waits for his respawn (repairs of the last three are in the branch of the second landing).
- **Order of the branches** (each on top of the one before): tanks-with-infantry, secure-captured, convoy-escorts, garrison-life, lookouts, pursuit, night, watchers, mine-clearing, fire-support, attack-tempo, unstick, headless-steps, command-post, stored-squads, garrison-posts, scout-drones, rides-come-to-squads, less-searching, ambushes-open-fire, field-glasses, trade-blocks, fall-back-together, fire-plan, h-hour, air-first, vehicle-posts, armour-pairs, wounded-point, open-causes, order-of-march, clear-of-enemy-places, then after-first-town, count-gun-cars, safe-roads, hunt-intruder, relief-together, ready-from-start, base-life, assault-pace, faster-cycles, spare-men, keep-crash-dumps, holds, front-town-first, ai-gun-cars, reserve-counts, stuck-men, test-fixes, readme-round, third-party-notices, jev-key-place, last-repairs. They landed in this order, with merge commits.
- **Tests run** (local Windows 11 PC, Arma 3 2.22 dedicated server, `-showScriptErrors`, no other mods):
  - One test per step: see the tables in I11, I12 and I13.
  - Full suite: every test of `aic_regression.VR` counted with its run on the newest code: 81 tests, 983 passed, 0 failed; without a run in this list: `t_player`. Stratis scenarios: every test of `aic_scenarios.Stratis` counted with its run on the newest code: 9 tests, 91 passed, 0 failed. With a headless client: 35 passed, 0 failed.
  - Large battle: `t_battle` was not repeated on this state. Closer battle: (`b35ad68d`) 128 reports of stuck vehicles, 4 attacks started, one town taken (after 14 minutes), WEST 144 of 251 men left, GUER 154 of 248; a cycle took 1.2 s (WEST) and 1.1 s (GUER); with steps 20–36: (`1a825343`) 15 reports of stuck vehicles, 3 attacks started, two towns taken (after 16 and about 38 minutes), WEST 182 of 251 men left, GUER 115 of 248; a cycle took 1.4 s and 1.2 s; with steps 20–42: (`9f20fcd6`) 12 reports of stuck vehicles, 3 attacks started, Athira held after 16 minutes and Stavros held after 40 minutes, WEST 170 of 251 men left, GUER 155 of 248; a cycle took 1.3 s and 1.0 s; no script error.
  - Large armies: `t_stress` (`50fb960c`), 162 groups with 900 men and 46 vehicles: 9 passed, 0 failed; 28 frames per second with both commanders, 29 without. It lasts only 4 minutes with the commanders, and few of the men are in contact.
- **Status transitions:** I11, I12, I13, F24, F25, F26 created → IN_REVIEW → FIXED. I08 stays IN_PROGRESS until the large battle shows more defenders at their positions (F25).
- **Worth knowing about the engine:**
  - A driver or pilot stops where he is as soon as men are ordered into his vehicle (F24). Give the order when he has arrived.
  - A man whose `doMove` has ended walks back to his place in the formation. `doStop` him the moment he is there; a look every 30 s is too late (F25).
  - Only the leader of a stored squad exists as a unit. Count men with `AIC_fnc_squadSize`, never with `units` alone (F26).
- **Not tested / open:** R05 (the engine died or hung in its memory allocator three times in about eight hours of large battles; cause not known); human players and other mods; the columns (`orderOfMarch`, off); not run on this state: `t_column`, `t_battle`, `t_targets` (measurements) and `t_next_town`; with failures in their last run: `t_escort`, `t_lookout`, `t_base_life`, `t_ambush`.
- **Claims:** I08, I11, I12, I13, F24–F26 (`claude/large-battles`).
- **Concrete next step:** one `t_battle` with everything merged; its numbers go into I08 and I11. Then step 43, and 44 if that battle shows the need.

### 2026-12-23 — Claude (Opus 5.6), the second landing of 23 December

- **Authorized scope:** the maintainer asked on 2026-12-23 for more fixes and realism; merge decisions left to this contributor.
- **Start → result:** the first landing of the day → `7d784c2b`. State: landed on 2026-12-23, pull requests #181 to #194.
- **Work completed:** 22 changes; what was wrong, pull request, setting, test and result of each are in I14.
- **What a mission notices without a change** (README, "What is new"):
  - New settings, on by default: `knowEnemyBases`, `earlyAlarm`, `keepGunsManned`, `crewsGoHome`, `waitForRest`, `secondLine`, `ridesForAttack`, `steadyMarch`, `runToPosts`, `safeFlights`, `teamsGoHome`, `supplyDepots`. Off by default: `postsLookFar`, `holdHouses`.
  - Without a new setting: help that gathers stays together (`helpTogether`); a place that got no fortifications at the start is dug in once it matters (`fortifyObjectives`); no assembly area in front of another enemy place (belongs to `stagedAssaults`); the reserve leaves on the word (`keepPressure`); the last group at a base stays there (`useQRF`).
- **Tests run:** one test per change, see I14. All together: last run of each test on this landing or a step of it: 136 of the 170 test files ran, 1727 checks passed, 4 failed (`t_ambush`, `t_field_of_fire`, `t_para_flow`); 30 more did not run again (named in #194), their last run was with the first landing of the day: 345 passed, 7 failed (`t_base_life`, `t_escort`, `t_lookout`).
- **Status transitions:** I14 created → IN_REVIEW → FIXED.
- **Not tested / open:** with failures in their last run: `t_ambush`, `t_field_of_fire`, `t_para_flow`; not run with either landing of the day: `t_battle`, `t_column`, `t_next_town`, `t_targets`; off by default until repaired or shown to work: `lookouts`, `convoyEscorts`, `baseLife`, `orderOfMarch`, `fieldOfFire`, `launcherPosts`, `holdHouses`, `postsLookFar`, `gunsLeaveAtOnce`; saved games were not tried in the game, nor any battle with other mods: the run of today with ACE3, RHS and CUP loaded (n8-mods1, five short tests, on db869c1d4 and not on this tree) had 34 checks passed and 1 failed, a wrong list in the test; human players. Some of the runs on this tree had settings on that are off by default, or taken out (`cleanupWeapons`), in what landed: `fieldOfFire`, `launcherPosts` in held-driver2, plus-city, new-vr-1, new-city-1; `cleanupWeapons`, `holdHouses` in held-driver2, plus-city, new-vr-1, new-city-1, plus-vr-new, pair4-on, new-vr-2; `postsLookFar` in held-driver2, plus-city, new-vr-1, new-city-1, plus-vr-new, pair4-on, new-vr-2, plus-slices, rest-hc, new-vr-3, new-city-2; `gunsLeaveAtOnce` in held-driver2, plus-city, new-vr-1, new-city-1, plus-vr-new, pair4-on, new-vr-2, plus-slices, rest-hc, new-vr-3, new-city-2, fires-alarm. They were not repeated for it. Red, and in no table: `t_para_flow` in new-fort: 11 passed, 1 failed (a V-44 took off again by itself right after it had landed at its airfield, and flew straight on; nobody called it back for 15 minutes. The gap behind it is older than this landing: F27, open).
- **Claims:** I14 (`claude/large-battles`).
- **Concrete next step:** repair and test what is off by default (`lookouts`, `convoyEscorts`, `baseLife`, `orderOfMarch`, `fieldOfFire`, `launcherPosts`, `holdHouses`, `postsLookFar`, `gunsLeaveAtOnce`), then one long battle with everything on; its numbers go into I08.

### 2026-12-23 — Claude (Opus 5.6), the third round of 23 December

- **Authorized scope:** the maintainer asked on 2026-12-23 for more fixes and realism; merge decisions left to this contributor.
- **Start → result:** the first landing of the day, together with the second → `7d784c2b`. State: landed on 2026-12-23, pull requests #181 to #194.
- **Work completed:** 46 changes; what was wrong, pull request, setting, test and result of each are in I15.
- **What a mission notices without a change** (README, "What is new"):
  - New settings, on by default: `carefulCounters`, `windowPosts`, `rolePosts`, `openingSlice`, `jevHoldMax`, `gunshipsKeepAway`, `supplyMortars`, `woundedSearch`, `playerSquadWait`, `briefWhileHolding`, `gunshipsWithAssault`, `ammoBeforeAttack`. Off by default: `gunsLeaveAtOnce`, `fieldOfFire`, `launcherPosts`.
  - Without a new setting: a crew that lost men in their seats gets new ones into these seats (no setting); only answers to what was asked count (no setting); supply trucks work with ACE3 (no setting); vehicles, shells and guns of other mods are known by what they do (no setting); no fire before an assault that cannot start yet (`firePlan`); the staff (Jev) is told about the operation (no setting); mistakes in a mission are named (no setting); a headless client is no player who looks on (no setting); nobody falls back to a place that is being given up (no setting); the reserve is not formed twice (no setting); a squad on the march notices the enemy close by at once (`steadyMarch`); crews rest with their commander (`baseLife`).
- **Tests run:** see the table in I15. All together: last run of each test on this landing or a step of it: 136 of the 170 test files ran, 1727 checks passed, 4 failed (`t_ambush`, `t_field_of_fire`, `t_para_flow`); 30 more did not run again (named in #194), their last run was with the first landing of the day: 345 passed, 7 failed (`t_base_life`, `t_escort`, `t_lookout`).
- **Status transitions:** I15 created → IN_REVIEW → FIXED. F27 created → OPEN.
- **Not tested / open:** with failures in their last run: `t_ambush`, `t_field_of_fire`, `t_para_flow`; not run with either landing of the day: `t_battle`, `t_column`, `t_next_town`, `t_targets`; off by default until repaired or shown to work: `lookouts`, `convoyEscorts`, `baseLife`, `orderOfMarch`, `fieldOfFire`, `launcherPosts`, `holdHouses`, `postsLookFar`, `gunsLeaveAtOnce`; saved games were not tried in the game, nor any battle with other mods: the run of today with ACE3, RHS and CUP loaded (n8-mods1, five short tests, on db869c1d4 and not on this tree) had 34 checks passed and 1 failed, a wrong list in the test; human players. Some of the runs on this tree had settings on that are off by default, or taken out (`cleanupWeapons`), in what landed: `fieldOfFire`, `launcherPosts` in held-driver2, plus-city, new-vr-1, new-city-1; `cleanupWeapons`, `holdHouses` in held-driver2, plus-city, new-vr-1, new-city-1, plus-vr-new, pair4-on, new-vr-2; `postsLookFar` in held-driver2, plus-city, new-vr-1, new-city-1, plus-vr-new, pair4-on, new-vr-2, plus-slices, rest-hc, new-vr-3, new-city-2; `gunsLeaveAtOnce` in held-driver2, plus-city, new-vr-1, new-city-1, plus-vr-new, pair4-on, new-vr-2, plus-slices, rest-hc, new-vr-3, new-city-2, fires-alarm. They were not repeated for it. Red, and in no table: `t_para_flow` in new-fort: 11 passed, 1 failed (a V-44 took off again by itself right after it had landed at its airfield, and flew straight on; nobody called it back for 15 minutes. The gap behind it is older than this landing: F27, open).
- **Claims:** I15 (`claude/large-battles`).
- **Concrete next step:** repair and test what is off by default (`lookouts`, `convoyEscorts`, `baseLife`, `orderOfMarch`, `fieldOfFire`, `launcherPosts`, `holdHouses`, `postsLookFar`, `gunsLeaveAtOnce`), then one long battle with everything on; its numbers go into I08.

### 2026-12-23 — Claude (Opus 5.6), drafts for the next round

**Update of 2026-12-24: none of these drafts is open any more.** #198 to #204 and #210 were merged; #205, #207 and #208 landed with [#215](https://github.com/crabman436/Arma-3-ai-mod/pull/215); #195 was closed, #205 has its changes and more. The rest of this section is history.

12 draft pull requests were open when this was written. They pass the checks on GitHub (lint and build), but none of them has run in the game. Do not merge one before its tests have run. The state on GitHub counts, not this table.

| Pull request | What it changes | Branch | Tests to run | In the game |
|---|---|---|---|---|
| [#195](https://github.com/crabman436/Arma-3-ai-mod/pull/195) | Squads split for an attack are whole again for the next one | `claude/whole-squads` | `t_whole_squads` (new), `t_next_ready`, `t_next_attack` | not run |
| [#198](https://github.com/crabman436/Arma-3-ai-mod/pull/198) | The guns of the BTR-K, BMP, T-55 and others are seen | `claude/armed-vehicles` | `t_crew_seats` (new), `t_f11_split`, `t_other_mods` | not run |
| [#199](https://github.com/crabman436/Arma-3-ai-mod/pull/199) | An APC with a leftover of ammunition cargo is no supply truck | `claude/leftover-cargo` | `t_other_mods` | not run |
| [#200](https://github.com/crabman436/Arma-3-ai-mod/pull/200) | A vehicle a player parked is not taken away | `claude/players-vehicle` | `t_crew_vehicle` | not run |
| [#201](https://github.com/crabman436/Arma-3-ai-mod/pull/201) | Nobody drives to a base for what it has used up | `claude/empty-store` | `t_depots` | not run |
| [#202](https://github.com/crabman436/Arma-3-ai-mod/pull/202) | Rope points at the doors of helicopters that mods build on a class of the game | `claude/rope-models` | `t_ropes` | not run |
| [#203](https://github.com/crabman436/Arma-3-ai-mod/pull/203) | A supply truck gives up its job when `useSupplyTrucks` is switched off | `claude/supply-off` | `t_f12_supply_abort` | not run |
| [#204](https://github.com/crabman436/Arma-3-ai-mod/pull/204) | The log says how a trip to a wounded man ended | `claude/wounded-trips` | `t_wounded_search` | not run |
| [#205](https://github.com/crabman436/Arma-3-ai-mod/pull/205) | 64 changes of the next round in one place | `claude/next-round` | 53 tests, listed by package in the request | not run |
| [#207](https://github.com/crabman436/Arma-3-ai-mod/pull/207) | Tests: boats, waiting planes, debug markers, messages, and settings switched off | `claude/tests-later` | its own new tests on VR and Stratis; `t_messages` and `t_player` need `HC=1`. A red one is taken out before the merge | not run |
| [#208](https://github.com/crabman436/Arma-3-ai-mod/pull/208) | Helicopters turn round when the hour of their assault is taken back | `claude/helis-turn-back` | on top of #205: `t_air_back`, `t_h_hour` | not run |
| [#210](https://github.com/crabman436/Arma-3-ai-mod/pull/210) | A V-44 that has landed no longer takes off for its last ride's order (F27) | `claude/stop-before-landing` | on top of #205: a ride with an early order to land, three times; `t_para_flow`, `t_airlift` | not run; the cure was measured in a probe |

- **#205 already contains the changes of #195 and #200.** Do not merge it and one of them without looking at both. The switch `passTheTown` for a part of #195 is only in #205.
- **What every draft still needs:** a green run of the tests in its row, then a merge into the newest default branch. #195 and #205 also need a battle: the time of the planning step with `wholeSquads` on and off, and whether towns are lost again within minutes because the squads outside had already gone.
- **First runs of the next round, in this order:** the battle `kavala-size` on `claude/next-round`, alone on the PC (on 2026-12-23 another battle ran beside it), then the VR tests of that branch, then the other runs named in #205.
- **Men lost between drop-off and attack: the number that stood here was wrong.** It said 42 of 70 in the last 45-minute battle of that state on Altis (third-battle); it is 0 of 70. The script had read only one of two log lines when an attack has many squads. In the battle before (pair4-on) it is 26 of 105, and none of the 26 was on the way to the attack that was carried out: all were sent to Neochori, where no attack ever started. Another count, from the lines about deaths, stands: 47 men of both sides died in the open, more than 800 m from every town, against 38 in the battle before.
- **Also for the next round:** the repair for F29 (alarms that repeat themselves) is written and in #205 (`claude/fresh-sightings`, test `t_sentry_news`), but not yet shown in the game, so F29 stays open: in that test the engine itself forgets a man who is moved 2.5 km away, so the row about his memory proves little. That for F27 is #210, those for F30 and F31 are in #205; none of the three had run when this was written.
- **R06** (men who die in a vehicle that is hardly damaged) is reproduced for two parked trucks: when their bodies overlap, a crew dies at damage 0.00 and a truck is thrown (F34, repair written, not run). How it happens to vehicles that are driving is not explained.
- **After the second landing** one repair went in alone: [#209](https://github.com/crabman436/Arma-3-ai-mod/pull/209) (F28). #205 has the same change. `t_depots` 21 passed, 0 failed; no battle has run with it.
- **The landed state, checked under its own commit:** Run landed-check on `7d784c2b`, the last merge of the landing (Arma 3 2.22 dedicated server, VR, no other mods): nine tests, 86 checks passed, 1 failed, no script errors. The red one, in `t_first_plan`, is a fault of the test: it ran as the first test, 7 s after the start, and puts a time 185 s into the past, which was below 0 there. In new-vr-1 the same check passed at 6 minutes, and neither the test nor `fn_assaultCycle.sqf` has changed since. The repair of the test is in the draft #205.
- **`t_supply_battle`:** the README no longer names this test, because its file has not landed. The file is in #205; the text in the README comes back with it.

### 2026-12-24 — Claude (Opus 5.6), ready for a first test play

- **Authorized scope:** the maintainer asked for no new features: repair what is broken, so that the mod can be played for a test, then join everything that was waiting and merge it.
- **Start → result:** `894f0010b` → [#215](https://github.com/crabman436/Arma-3-ai-mod/pull/215).
- **Work completed:** #205, #207 and #208 joined into one tree. New: F35 (a small army never attacked), F36 (the squads of its main attack were sent away), F37 (a gun set up inside a house blew up), F39 (the squad next to a village under attack marched off to the main attack). New test mission `aic_play.Stratis`: the small battle as a player sets it up, with the modules of the editor only.
- **What a mission notices without a change:** `garrisonsFitArmy` (new, on): an army too small to guard every place guards the most important ones and attacks with the rest. The settings of #205 and #208 are in the README, "What is new".
- **Tests run** (local Windows 11 PC, Arma 3 2.22 dedicated server, no other mods):
  - `aic_regression.VR`, 21 tests (lead-vr-4): 266 passed, 4 failed. The four rows were faults of the tests `t_bodies` (its first run ever, see F34) and `t_take_over`; both are green since.
  - `t_op_reserve` lost a man now and then: men who are moved about several times a second take harm as if they had fallen. It is green five times of five now.
  - With one headless client, `t_player`, `t_player_treats`, `t_messages`, `t_module_sides` (lead-hc-1): 69 passed, 1 failed, a fault of `t_player`: it had forgotten the two minutes in which nobody takes the squad a player was in (`playerSquadWait`).
  - `aic_play.Stratis`, `t_nothing_blows_up`: 12 passed, 0 failed (join-boom-1). 27 planner tests before #207 was joined (lead-vr-3): 389 passed, 7 failed. The seven rows were looked into one by one: one was a fault of the mod (F39), six were faults of the tests (message of `f221913cd`). All seven are green since (lead-dbg-4, lead-dbg-5, lead-vr-4).
- **Status transitions:** F35, F36, F37, F39 created → FIXED. F38 created → OPEN.
- **Not tested / open:**
  - F38: after the first fight the small battle goes quiet, the winner does not take the other one's base.
  - Kavala with CUP, RHS and 3CB loaded has not run on this tree; five VR tests with these mods had 30 checks passed and 2 failed (a wrong list in a test, the empty store below).
  - `t_hc*` (squads run by headless clients) and most of `aic_city.Altis` did not run on this tree.
  - A store that is empty still gives a little fuel (`t_fortify`, 21 of 22; older than this change).
  - The place of the command post (`fn_postPlace.sqf`) is checked by the distance to the middle of a house only.
  - Nobody has looked at any of this from a player's screen yet.
- **Concrete next step:** the new way of testing (`docs/TESTING.md`, comes with the next pull request), then F38 with a saved situation.

### 2026-12-24 — Claude (Opus 5.6), a faster way to test

- **Authorized scope:** the maintainer asked for a way of testing that is faster than long runs in the game, and for that to be the standard in this repository. No new features.
- **Start → result:** `dd9a2da53` → @PR@.
- **Work completed:** `docs/TESTING.md` and one command, `python tests/loop.py`, with the levels quick, merge and full. A test server that stays on between runs (`tests/server.py`). Saved battle situations (`aic_situations.Stratis`) that ask the general for its orders in seconds. A watcher (`tests/missions/common/watch.sqf`) that ends a battle at the first sign of trouble. Fifteen old bugs that are put back in to see whether the loop finds them (`tests/prove.py`). Eleven long tests take 68 minutes together, not 112. New rules of `tests/lint-sqf.py`: every test has a time, and the README's table of settings has the defaults of the code.
- **What a mission notices without a change:** a base whose store is empty refuels nobody any more (F41). Nothing else in the mod changed.
- **Tests run** (local Windows 11 PC, Arma 3 2.22 dedicated server, no other mods):
  - `python tests/loop.py merge` on this tree: @MERGERUN@
  - `python tests/prove.py`: 15 of 15 old bugs caught, 12 by quick and 3 by merge. The first round caught 10; the other five got a short test, a measured time or a lint rule. The 15 were not run in one go but in several runs of the day, on slightly different commits of this branch.
  - The eleven shortened tests were run once each after the change, all green but for one row of `t_lookout` (below). Five of them were shown to go red with their feature switched off: `t_tow`, `t_lookout`, `t_secure`, `t_life`, `t_parking`. The other six were not: `t_ambush`, `t_heli_twice`, `t_para_flow`, `t_stuck`, `t_city`, `t_blocks`.
- **Status transitions:** F40, F43 and F44 created → OPEN. F41 created → FIXED.
- **Not tested / open:**
  - F38, F40 and F42 are worked on in branches of their own.
  - `t_lookout`, "sees ... of the ground on his side (the edge of town ...)", is red now and then (0.50 against 0.54, and 0.38 on 2026-12-23). Either the choice of the place is poor or the check too strict; nobody has looked.
  - Once, on a ride of 2.5 km, a helicopter became immobile while it set its squad down ("transport lost (vehicle immobile)"). The repeat was green.
  - About a dozen tests in `tests/minutes.tsv` still have a guess (3.0 minutes), and so have `t_next_town`, `t_stress` and `t_supply_battle`.
  - Of the 55 tests without a measured time 41 got one, and seven of those were red. Four were faults of the tests and are repaired (`t_walk_round`, `t_air_off`, `t_settle_armour`, `t_held_driver`). `t_launcher_posts` (F43), `t_near_reserve` (F44) and `t_field_of_fire` (two rows, as on 2026-12-23) are about settings that are off by default. Quick and merge leave the first two out (`// open:`, docs/TESTING.md).
  - Tests with headless clients, with other mods and most of `aic_city.Altis` belong to the full level, which has not run as a whole.
- **Concrete next step:** merge the repair of F38 (`claude/quiet-battle`), then F42 and F40 (`claude/no-road-answer`).

### 2026-12-24 — Claude (Opus 5.6), quiet battles, medics, roads

- **Authorized scope:** repair what is known to be broken, no new features.
- **Start → result:** the merge of the entry above → @PR2@.
- **Work completed:**
  - F38: a small battle no longer goes quiet after the first fight. When the main attack lacks men and nobody else can come, the base gives its guard (after two minutes; also for an attack that is under way and has lost a squad). Only while no known enemy is within 800 m of the base.
  - F40: helpers get to a wounded man far away. They ran crouched, were sent on their round when off duty, were held at their posts, and were called back in the middle of a long way round.
  - F42: when the game gives no answer to a road question, it is asked again, and a missing answer is kept for a minute and not for a quarter of an hour.
- **What a mission notices without a change:** in small battles the base can stand without a guard while the main attack runs. `woundedCare`: more helpers arrive.
- **Tests run** (local Windows 11 PC, Arma 3 2.22 dedicated server, no other mods):
@RUNS2@
- **Status transitions:** F38, F40, F42 → FIXED.
- **Not tested / open:** whether small battles are decided within an evening: after 20 minutes the attacks have been fought, not the battle. No headless clients, no other mods. Nobody has looked at it from a player's screen yet.
- **Concrete next step:** a test play in the small battle on Stratis, then Kavala.

### 2026-12-23 — Known and open, by reading or from logs

Notes of the readers of this day. None has a record in the tracker, and most were seen once or only read in the code. Look at the place again before you repair one.

**Vehicles and supply**

- No tow at Kavala brought its vehicle home, and only one of five did in the last 45-minute battle; most ended because enemies were near.
- A tow drives off after 20 s without looking whether the crew is aboard.
- A lost truck is forgotten for the rides that fetch a squad or bring wounded back. Only the ammunition errand is repaired.
- A driver who comes back to a vehicle that is being held is not held again.
- A base without a service point cannot repair vehicles unless it has a repair truck.
- A vehicle that waits for repair gives no rides, and its whole group waits with it.
- A mortar whose crew is dead stays empty.
- If a commander is removed in the middle of a job at an aircraft, the limit on that aircraft ends only after 660 s.
- With a player in the base, everything within 50 m of the player or in line of sight waits before it is made ready at the start. Units have to exist when the commander starts, and with more than about 45 places the last ones get nothing.
- `baseLife` (off) works only near a player; unarmed trucks stay manned, there is no dressing station, and columns with resting crews are untested.
- `dropsApart` (only in #205): a truck already within 150 m of the shells drives on, helicopters and the stops before an enemy place do not ask for shelled places, and nobody has measured whether 60 m between drops is enough.

**Seeing and fighting**

- "Nobody seen" counts as "empty", and scouts are never sent to places of priority 1: the squad that is to walk in looks for them. In three battles those sent to the two nearest towns found the enemy there every time, after 4 to 8 minutes; five of the six squads came back with all their men, one lost five of eight while it waited in front of the town for its lorry. A scout first would cost the same time and one more squad, so that stays.
- The search by men at their posts stops for 300 s after an alarm, and until the whole squad is in place.
- Lookouts and ambush teams choose their place for an eye 1 m above the ground and by the terrain only. Nobody makes sure that one of them has field glasses.
- Smoke is asked for when the assault starts and is gone before contact; later the mortars have none left.
- The order to fall back counts only known enemies, so it often comes too late or never.
- The machine-gun squad reaches its place too late in an attack.
- The losses of an operation count dead men and prisoners, not the badly wounded.
- With exactly enough spare men for an ambush, the last launcher of a place goes along too. The mines of an ambush were missed in 4 of 7 runs.
- When an assault is called off altogether, helicopters already in the air fly on (#208 only covers an hour that is taken back).
- Most enemy squads are in nobody's view: in the last battle 18 % of those 600 to 1000 m away could be seen by anybody, and the commander knew of 6 %.

**Orders**

- Squads stand still although they get new orders: in the last battle three squads for 2795 s together, one of them 842 s with four new orders. Their leader was under the command STOP all the time. The log does not show that this is the cause; a test for it is written and has not run.

**Headless clients**

- A client that joins late, or drops out in the middle of a ride, has never been tried.
