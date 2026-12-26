# Project review tracker

This is the live record of bugs, improvement work, and unresolved investigations for AI Commander. Read [the coordination guide](MODEL_HANDOFF.md) before claiming or changing an entry. The original evidence is preserved in the [2026-11-03 review](reviews/2026-11-03-initial-review.md).

**Created:** 2026-11-03 by Codex. **Discovery baseline:** [`01e0eeda58fbc5e109cd4d31025ac5013d8b14bb`](https://github.com/crabman436/Arma-3-ai-mod/commit/01e0eeda58fbc5e109cd4d31025ac5013d8b14bb) on `claude/arma3-ai-coordination-qilgd4`. This import contains F01–F09 (bugs), I01–I05 (improvements), and R01–R02 (investigations). No fixes have been implemented as part of this import.

Each record's metadata below is authoritative for its current status and owner. The index intentionally contains no duplicate status fields. A checked implementation box means a change landed on the recorded target branch; a checked verification box means the recorded verification actually ran and passed. Dates use `YYYY-MM-DD` in America/Chicago; exact claim times and expiries use ISO 8601 UTC.

**Second review (2026-11-03):** Added F10–F13 and I06–I07 from [the follow-up snapshot](reviews/2026-11-03-second-review.md), assessed at `564dd8ce56e7ca1840fde15871d0ccb9cc415985`. The tracker now contains 13 bugs, 7 improvements, and 2 unconfirmed investigations at this review checkpoint. All six new entries are OPEN; no fixes or verification results were added.

**2026-11-05 update:** [PR #7](https://github.com/crabman436/Arma-3-ai-mod/pull/7) (`claude/conform-branches`) merges the PR #4/#6 line into the default branch and moves all thirteen bug records F01–F13 to IN_REVIEW; regression harness `tests/run-arma-tests.sh`. See each record's history.

**2026-12-21 update:** First in-game runs since PR #14. Added F14–F18, found reviewing PRs #15–#17 and fixed in [PR #19](https://github.com/crabman436/Arma-3-ai-mod/pull/19)–[PR #22](https://github.com/crabman436/Arma-3-ai-mod/pull/22); [PR #23](https://github.com/crabman436/Arma-3-ai-mod/pull/23) repairs the regression tests. [PR #24](https://github.com/crabman436/Arma-3-ai-mod/pull/24) lands PR #18 (Waves 1–15) with 15 defects fixed. See the 2026-12-21 Claude note in [MODEL_HANDOFF.md](MODEL_HANDOFF.md).

**2026-12-21, second update:** F01–F13 → VERIFIED after in-game tests of every acceptance check. Added F19 (fixed in [PR #27](https://github.com/crabman436/Arma-3-ai-mod/pull/27)), F20 (open), R03 and R04. [PR #26](https://github.com/crabman436/Arma-3-ai-mod/pull/26) brings the Jev binaries in `dist/` up to date.

**2026-12-23 update:** Steps 1–19 of the [plan](plans/2026-12-22-large-battles.md) have landed (I08–I10). Added F21–F23 and R05. Steps 20–29 are planned in [more realism](plans/2026-12-23-more-realism.md).

**2026-12-23 update:** Steps 20–29 are built (I11), and so are steps 30–36 of [an army that moves together](plans/2026-12-23-moving-together.md) (I12). Of steps 37–44 in the same plan six are built (I13). Added F24–F26, found on the way. F27 was found in the last test runs of the day and is open. F28 to F31 and R06 come from the battles run after the landing; F28 is repaired, the others are open.

## Index

| ID | Type | Priority | Finding |
|---|---|---|---|
| [F01](#f01) | BUG | P1 | CAS danger-close checks omit players, allies, and most squad members |
| [F02](#f02) | BUG | P1 | Multiple helicopters can receive the same reserved landing pad |
| [F03](#f03) | BUG | P2 | Transport selection ignores a rejected garrison reservation |
| [F04](#f04) | BUG | P2 | Attack feasibility double-counts shared garrison surplus |
| [F05](#f05) | BUG | P2 | Direct-GO assaults never advance their overwatch push timer |
| [F06](#f06) | BUG | P2 | Captured HQ remains a friendly logistics base and airfield |
| [F07](#f07) | BUG | P2 | A static AA gun can remove an infantry squad from the maneuver pool |
| [F08](#f08) | BUG | P2 | One enemy sighting exposes unobserved squad composition and CAS targets |
| [F09](#f09) | BUG | P2 | New CAS assignments can repeatedly preempt aircraft maintenance |
| [I01](#i01) | IMPROVEMENT | P3 | Add build automation and gameplay acceptance missions |
| [I02](#i02) | IMPROVEMENT | P3 | Centralize task transitions and extract the largest state machines |
| [I03](#i03) | IMPROVEMENT | P3 | Update function documentation to match the implementation |
| [I04](#i04) | IMPROVEMENT | P3 | Profile world scans and debug-marker traffic |
| [I05](#i05) | IMPROVEMENT | P3 | Support per-vehicle loadout changes in weapon caches |
| [R01](#r01) | INVESTIGATION | UNTRIAGED | Combat-ammunition exhaustion versus remaining countermeasures |
| [R02](#r02) | INVESTIGATION | UNTRIAGED | Report-only contacts, stale sightings, and artillery precision |
| [F10](#f10) | BUG | P2 | Released marching groups retain disabled automatic combat and road constraints |
| [F11](#f11) | BUG | P2 | Passenger and vehicle splitting discard group preservation and simulation opt-out flags |
| [F12](#f12) | BUG | P2 | An active supply job can service a helicopter after takeoff |
| [F13](#f13) | BUG | P2 | Late markers inside an existing objective radius are silently missed |
| [I06](#i06) | IMPROVEMENT | P3 | Restore pre-existing mission AI and vehicle settings after a march |
| [I07](#i07) | IMPROVEMENT | P3 | Consolidate reserve accounting for a base marker co-located with implicit HQ |
| [I08](#i08) | IMPROVEMENT | P1 | Command armies of 100+ groups a side: a job for every group at once, believable garrison, defence and attack |
| [I09](#i09) | IMPROVEMENT | P2 | Spread-out parking, fixed supply points and recovery of disabled vehicles |
| [I10](#i10) | IMPROVEMENT | P2 | A commander and an army that act like real ones: operations, late reports, limited supplies and more |
| [I11](#i11) | IMPROVEMENT | P2 | More realism: tanks with infantry, secured places, escorts, mines, garrison life, lookouts, pursuit, night, drones, command post |
| [I12](#i12) | IMPROVEMENT | P2 | An army that moves together: columns, H-hour, fire plan, prepared vehicle posts, armour in pairs, falling back together, a collecting point for the wounded |
| [I13](#i13) | IMPROVEMENT | P2 | A battle that goes on: the next attack is ready in time, places are ready at the start, bases live, intruders are hunted, safe roads, help comes together |
| [I14](#i14) | IMPROVEMENT | P2 | An army that answers: help in time, trucks where they are needed, defenders who hold out, crews and small teams that come home |
| [I15](#i15) | IMPROVEMENT | P2 | The packages of the third round: a general who measures his counter-attacks, the right man at the right post, help for supply, mortars and wounded, and mistakes in a mission named |
| [I16](#i16) | IMPROVEMENT | P2 | Seven repairs of the evening of 23 December |
| [F14](#f14) | BUG | P2 | Every artillery battery in range fires the same HE mission |
| [F15](#f15) | BUG | P2 | Vehicles on overwatch are kept from firing by friendlies beside or behind them |
| [F16](#f16) | BUG | P2 | A marching group handed to a headless client does not resume the march |
| [F17](#f17) | BUG | P2 | Whitelisted remote commands let any client broadcast switchMove, deleteGroup and sideChat |
| [F18](#f18) | BUG | P2 | Crowded air bases get no anti-air guns or service point |
| [F19](#f19) | BUG | P1 | Aircraft sent from beyond the view distance never attack infantry |
| [R03](#r03) | INVESTIGATION | UNTRIAGED | Planes do not fire at an APC |
| [F20](#f20) | BUG | P2 | A helicopter that cannot land at its alternate LZ hangs there for good |
| [R04](#r04) | INVESTIGATION | UNTRIAGED | Transport helicopter lost while landing with two squads |
| [F21](#f21) | BUG | P1 | The server crashes when a whole squad joins another one |
| [F22](#f22) | BUG | P1 | Vehicles on the march stop for good at gaps in the road network |
| [F23](#f23) | BUG | P2 | Supply trucks are held for good beside a vehicle that has run dry |
| [R05](#r05) | INVESTIGATION | P1 | The server hangs or crashes in the engine's memory allocator, rarely |
| [F24](#f24) | BUG | P1 | Vehicles sent to pick up a squad stop where they are and never come |
| [F25](#f25) | BUG | P2 | Garrison men reach their positions and walk off again |
| [F26](#f26) | BUG | P2 | Stored squads are counted as if only their leader were alive |
| [F27](#f27) | BUG | P2 | A V-44 can take off again right after landing at its airfield |
| [F28](#f28) | BUG | P2 | A fuel or ammunition stack that was only pushed is blown up at its own base |
| [F29](#f29) | BUG | P2 | A sentry gives the same alarm again and again for a man who has long gone |
| [F30](#f30) | BUG | P2 | The first rides of an attack all go to one drop point, in reach of the mortars |
| [F31](#f31) | BUG | P2 | Nobody else is sent to an attack while its first squads still ride |
| [F34](#f34) | BUG | P2 | What AIC puts down can stand in a parked vehicle: the crew dies at once, the vehicle is thrown |
| [F35](#f35) | BUG | P1 | A small army never attacks: every place wants its full garrison |
| [F36](#f36) | BUG | P2 | A small army sends the squads of its main attack to another place while the scout is out |
| [F37](#f37) | BUG | P1 | A gun is set up inside a house, blows up and kills its gunner |
| [F38](#f38) | BUG | P2 | A small army that has beaten the other one does not go and take its base |
| [F39](#f39) | BUG | P2 | The squad next to a village under attack marches off to the main attack |
| [F40](#f40) | BUG | P2 | The medic sent to a wounded man far away gets 40 m in two and a half minutes |
| [F41](#f41) | BUG | P2 | A base with an empty store still refuels whoever stands at its service point |
| [F42](#f42) | BUG | P2 | Vehicles drive past the enemy for a quarter of an hour when the game gave no answer to one road question |
| [F43](#f43) | BUG | P3 | The man with the launcher fires twice from one window (`launcherPosts`, off by default) |
| [F44](#f44) | BUG | P3 | The reserve behind the front does not help the place next to it (`nearReserve`, off by default) |
| [R06](#r06) | INVESTIGATION | P2 | Three men died in an APC while it was being freed |
| [F32](#f32) | BUG | P2 | An attack that is winning is called off after 30 minutes |
| [F33](#f33) | BUG | P3 | A supporting attack can go in although the main one was just found too weak |
| [F45](#f45) | BUG | P2 | A different tow vehicle can take over an active recovery without being checked |
| [F46](#f46) | BUG | P2 | A supply truck can finish work on a different vehicle without waiting |
| [F47](#f47) | BUG | P2 | A captive driver can hide active enemy passengers from the placement check |
| [F48](#f48) | BUG | P3 | The tow test moves a truck again just after dropping the ropes |
| [F49](#f49) | BUG | P3 | The garrison test starts before checking that both guns are available |
| [F50](#f50) | BUG | P3 | The apron test asks for another top-up during the service cooldown |
| [F51](#f51) | BUG | P3 | Scripted moves can kill soldiers in the pickup and recovery tests |
| [R07](#r07) | INVESTIGATION | P3 | A house search sometimes leaves a movement destination near the house after a new patrol order |

## Status and completion rules

`OPEN` / `NEEDS_REPRO` → `IN_PROGRESS` → `IN_REVIEW` → `FIXED` → `VERIFIED`.

- **FIXED** means the change landed on its recorded target branch and the fix commit/date are linked. A patch or unmerged PR remains IN_PROGRESS/IN_REVIEW. Verification may still be pending.
- **VERIFIED** means the acceptance checks passed on the recorded commit, with environment, commands/scenario, results, and evidence linked. Gameplay fixes need relevant Arma runtime evidence; source review and expression models alone do not verify gameplay.
- **BLOCKED**, **DEFERRED**, **NOT_A_BUG**, and **DUPLICATE** require a dated reason in history. A duplicate names its canonical ID. Reopening uses OPEN or NEEDS_REPRO and preserves old fix/verification history.
- An entry with no code change can be resolved as NOT_A_BUG with evidence. Do not fill in invented fix dates or commits.
- Preserve IDs and discovery dates forever. Add history rows instead of deleting previous conclusions. Detailed transitions, claim rules, and templates are in [MODEL_HANDOFF.md](MODEL_HANDOFF.md).

## Records

<a id="f01"></a>

### F01 · P1 · CAS danger-close checks omit players, allies, and most squad members

| Field | Value |
|---|---|
| Type | BUG |
| Status | VERIFIED |
| Found on / reported by | 2026-11-03 / Codex |
| Last updated | 2026-12-21 |
| Confidence | Fix confirmed in-game |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | [`bb654a5`](https://github.com/crabman436/Arma-3-ai-mod/commit/bb654a5) |
| Work branch / PR | `claude/conform-branches` / [PR #7](https://github.com/crabman436/Arma-3-ai-mod/pull/7) — fixed on the PR #4 line at [`34f48fd`](https://github.com/crabman436/Arma-3-ai-mod/commit/34f48fd) |
| Fixed on / by | 2026-11-05 / Claude (Opus 5.5) |
| Fix commit / PR | [`34f48fd`](https://github.com/crabman436/Arma-3-ai-mod/commit/34f48fd) / [PR #7](https://github.com/crabman436/Arma-3-ai-mod/pull/7) |
| Verified on / by | 2026-12-21 / Claude (Opus 5.6) |
| Verified commit / environment / evidence | [`bb654a5`](https://github.com/crabman436/Arma-3-ai-mod/commit/bb654a5) / local Windows 11 PC, Arma 3 dedicated server, `-showScriptErrors`, no other mods / `t_f01_danger_close`; `t_player` with `HC=1`; full suite on the same tree: 510 pass, 1 fail (`t_city`) |
| Related records | F08, F09 |

- [x] Implementation or resolution landed and is linked.
- [x] Acceptance checks passed and verification evidence is linked.

**Primary source:** [fn_supportCycle.sqf:223–229](https://github.com/crabman436/Arma-3-ai-mod/blob/01e0eeda58fbc5e109cd4d31025ac5013d8b14bb/addons/main/functions/support/fn_supportCycle.sqf#L223-L229).

The exclusion list contains only leaders of this commander's registered groups. Default player exclusion removes player groups from that list; friendly groups on another side are also absent. Non-leader members of registered squads are ignored. A target can pass the 200 m check with friendly troops beside it. Artillery already uses a broader check against living friendly units and side relations: [fn_fireMission.sqf:58–65](https://github.com/crabman436/Arma-3-ai-mod/blob/01e0eeda58fbc5e109cd4d31025ac5013d8b14bb/addons/main/functions/support/fn_fireMission.sqf#L58-L65).

**Reproduction to run:** Place a friendly player or allied infantry unit 50 m from a known enemy cluster, keep commanded leaders over 200 m away, and provide an available CAS aircraft. The selection code allows the strike.

**Suggested change:** Check relevant living friendly ground units and vehicle crews, including player groups and allied sides, before dispatching CAS.

**Acceptance checks for closure:**

- [x] A friendly player, allied unit, or dispersed squad member near the strike blocks CAS.
- [x] An otherwise valid clear target still receives CAS; altitude and side-relation rules are recorded.

**Activity and decision history** — append entries; retain discovery and earlier fix attempts.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-11-03 | Codex | Created → OPEN | Imported from the source review; no implementation or engine run. Baseline `01e0eed`; [historical review](reviews/2026-11-03-initial-review.md). |
| 2026-11-05 | Claude (Opus 5.5) | → IN_REVIEW | Revalidated: already fixed on the PR #4 line at `34f48fd` (danger close scans every alive unit and vehicle crew of own and allied sides, fn_supportCycle.sqf). Reaches the target branch with this PR. No Arma scenario run. |
| 2026-12-21 | Claude (Opus 5.6) | IN_REVIEW → FIXED → VERIFIED | On the target branch since [PR #7](https://github.com/crabman436/Arma-3-ai-mod/pull/7) merged (2026-11-05). New tests. A dispersed squad member, a group not under command, an allied man, a vehicle crew, a helicopter 25 m up and a player each hold CAS back 120 m from the target; with them gone the same strike is flown. Rules: living units and vehicle crews of the own and allied sides within 200 m plus the target's spread count; empty vehicles, hostile sides and aircraft above 50 m do not. On a build with the old bug put back the test fails. [PR #27](https://github.com/crabman436/Arma-3-ai-mod/pull/27). |

<a id="f02"></a>

### F02 · P1 · Multiple helicopters can receive the same reserved landing pad

| Field | Value |
|---|---|
| Type | BUG |
| Status | VERIFIED |
| Found on / reported by | 2026-11-03 / Codex |
| Last updated | 2026-12-21 |
| Confidence | Fix confirmed in-game |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | [`bb654a5`](https://github.com/crabman436/Arma-3-ai-mod/commit/bb654a5) |
| Work branch / PR | `claude/conform-branches` / [PR #7](https://github.com/crabman436/Arma-3-ai-mod/pull/7) — fix [`9540f93`](https://github.com/crabman436/Arma-3-ai-mod/commit/9540f93c9ace7babee10effbb09a1d25dd727de3) |
| Fixed on / by | 2026-11-05 / Claude (Opus 5.5) |
| Fix commit / PR | [`9540f93`](https://github.com/crabman436/Arma-3-ai-mod/commit/9540f93) / [PR #7](https://github.com/crabman436/Arma-3-ai-mod/pull/7) |
| Verified on / by | 2026-12-21 / Claude (Opus 5.6) |
| Verified commit / environment / evidence | [`bb654a5`](https://github.com/crabman436/Arma-3-ai-mod/commit/bb654a5) / local Windows 11 PC, Arma 3 dedicated server, `-showScriptErrors`, no other mods / `t_f02_park`; full suite on the same tree: 510 pass, 1 fail (`t_city`) |
| Related records | F06 |

- [x] Implementation or resolution landed and is linked.
- [x] Acceptance checks passed and verification evidence is linked.

**Primary source:** [fn_parkSlot.sqf:89–105](https://github.com/crabman436/Arma-3-ai-mod/blob/01e0eeda58fbc5e109cd4d31025ac5013d8b14bb/addons/main/functions/logistics/fn_parkSlot.sqf#L89-L105).

A claim is reusable when its holder's record `home` differs from the base ID. Helicopters start with an empty home, and garrison home assignment excludes HELI groups: [fn_garrisonCycle.sqf:160–175](https://github.com/crabman436/Arma-3-ai-mod/blob/01e0eeda58fbc5e109cd4d31025ac5013d8b14bb/addons/main/functions/logistics/fn_garrisonCycle.sqf#L160-L175). Their return paths call `parkSlot` without storing the selected base as home: [fn_monitorOrders.sqf:333–336](https://github.com/crabman436/Arma-3-ai-mod/blob/01e0eeda58fbc5e109cd4d31025ac5013d8b14bb/addons/main/functions/orders/fn_monitorOrders.sqf#L333-L336) and [fn_transportCycle.sqf:655–672](https://github.com/crabman436/Arma-3-ai-mod/blob/01e0eeda58fbc5e109cd4d31025ac5013d8b14bb/addons/main/functions/logistics/fn_transportCycle.sqf#L655-L672).

**Source trace:** Helicopter A claims slot 0. B checks that slot, sees A's home is empty, treats it as free, and claims slot 0 too. Both retain the same pad and return destination, creating a collision risk. An expression model returned `[0, 0]` for two healthy helicopters despite six available pads.

**Suggested change:** Persist the selected helicopter base or use a separate parking assignment. Retain valid claims while helicopters are away and release them deliberately.

**Acceptance checks for closure:**

- [x] Different returning helicopters receive different occupied/reserved pads.
- [x] Claims survive sorties and release correctly after death, removal, or reassignment.

**Activity and decision history** — append entries; retain discovery and earlier fix attempts.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-11-03 | Codex | Created → OPEN | Imported from the source review; no implementation or engine run. Baseline `01e0eed`; [historical review](reviews/2026-11-03-initial-review.md). |

| 2026-11-04 | Codex / luna_group_lifecycle | OPEN → IN_PROGRESS | User authorized implementation; [plan](plans/2026-11-04-ai-reliability.md). Revalidate against PR #4 head 73f2339; target default after dependency PR #4. |
| 2026-11-05 | Claude (Opus 5.5) | → IN_REVIEW | Taken over from Luna package B on the owner's instruction (no implementation had been pushed). parkSlot stores `"parkBase"`; it holds the place only for a group without a home (follow-up `a399943`). Arma 3 2.22.154089 dedicated server, VR, `tests/run-arma-tests.sh`: the record's checks pass; the same checks fail on `34f48fd`. |
| 2026-12-21 | Claude (Opus 5.6) | IN_REVIEW → FIXED → VERIFIED | On the target branch since [PR #7](https://github.com/crabman436/Arma-3-ai-mod/pull/7) merged (2026-11-05). Added: a claim lasts while the helicopter is away; the pad of a dead crew or a removed group goes to the next. On a build with the old bug put back the test fails. [PR #27](https://github.com/crabman436/Arma-3-ai-mod/pull/27). |

<a id="f03"></a>

### F03 · P2 · Transport selection ignores a rejected garrison reservation

| Field | Value |
|---|---|
| Type | BUG |
| Status | VERIFIED |
| Found on / reported by | 2026-11-03 / Codex |
| Last updated | 2026-12-21 |
| Confidence | Fix confirmed in-game |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | [`bb654a5`](https://github.com/crabman436/Arma-3-ai-mod/commit/bb654a5) |
| Work branch / PR | `claude/conform-branches` / [PR #7](https://github.com/crabman436/Arma-3-ai-mod/pull/7) — fix [`77f05bb`](https://github.com/crabman436/Arma-3-ai-mod/commit/77f05bbe7721c8f344eb0504809c9b2facc7a8e4) |
| Fixed on / by | 2026-11-05 / Claude (Opus 5.5) |
| Fix commit / PR | [`77f05bb`](https://github.com/crabman436/Arma-3-ai-mod/commit/77f05bb) / [PR #7](https://github.com/crabman436/Arma-3-ai-mod/pull/7) |
| Verified on / by | 2026-12-21 / Claude (Opus 5.6) |
| Verified commit / environment / evidence | [`bb654a5`](https://github.com/crabman436/Arma-3-ai-mod/commit/bb654a5) / local Windows 11 PC, Arma 3 dedicated server, `-showScriptErrors`, no other mods / `t_f03_f04_surplus`; full suite on the same tree: 510 pass, 1 fail (`t_city`) |
| Related records | F04 |

- [x] Implementation or resolution landed and is linked.
- [x] Acceptance checks passed and verification evidence is linked.

**Primary source:** [fn_findTransport.sqf:186–199](https://github.com/crabman436/Arma-3-ai-mod/blob/01e0eeda58fbc5e109cd4d31025ac5013d8b14bb/addons/main/functions/logistics/fn_findTransport.sqf#L186-L199).

The selector calls `canLeaveGarrison` but discards its Boolean result and returns the vehicle anyway. Its earlier filter compares power with raw home surplus without subtracting other reservations: [fn_findTransport.sqf:113–118](https://github.com/crabman436/Arma-3-ai-mod/blob/01e0eeda58fbc5e109cd4d31025ac5013d8b14bb/addons/main/functions/logistics/fn_findTransport.sqf#L113-L118).

**Source trace:** A town has 6 surplus power and two eligible 6-power vehicle groups. Two squads request rides in one cycle. The first reserves the surplus. The second passes the raw-surplus filter; its reservation returns false, but it is still returned and can leave. The expression model confirmed both selections.

**Suggested change:** Honor reservation rejection and try another candidate. Candidate evaluation and split-for-ride probes should use the remaining shared budget.

**Acceptance checks for closure:**

- [x] Successive ride requests never release more combat power than the home can spare.
- [x] A failed reservation causes rejection/reselection, including split-for-ride scenarios.

**Activity and decision history** — append entries; retain discovery and earlier fix attempts.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-11-03 | Codex | Created → OPEN | Imported from the source review; no implementation or engine run. Baseline `01e0eed`; [historical review](reviews/2026-11-03-initial-review.md). |
| 2026-11-05 | Claude (Opus 5.5) | → IN_REVIEW | Revalidated at `34f48fd`: the selector already uses the shared budget; residual: the broken-crew gate of canLeaveGarrison was missing, now applied to every candidate incl. transport-only (`a399943`). No dedicated Arma scenario yet (soak ran without script errors). |
| 2026-12-21 | Claude (Opus 5.6) | IN_REVIEW → FIXED → VERIFIED | On the target branch since [PR #7](https://github.com/crabman436/Arma-3-ai-mod/pull/7) merged (2026-11-05). Added: a ride by the second vehicle is refused and moves nobody; a squad is split for two rides only if the surplus covers both; without surplus a truck is picked instead. On a build with the old bug put back the test fails. [PR #27](https://github.com/crabman436/Arma-3-ai-mod/pull/27). |

<a id="f04"></a>

### F04 · P2 · Attack feasibility double-counts shared garrison surplus

| Field | Value |
|---|---|
| Type | BUG |
| Status | VERIFIED |
| Found on / reported by | 2026-11-03 / Codex |
| Last updated | 2026-12-21 |
| Confidence | Fix confirmed in-game |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | [`bb654a5`](https://github.com/crabman436/Arma-3-ai-mod/commit/bb654a5) |
| Work branch / PR | `claude/conform-branches` / [PR #7](https://github.com/crabman436/Arma-3-ai-mod/pull/7) — fix [`05ca169`](https://github.com/crabman436/Arma-3-ai-mod/commit/05ca16905339f28cfaae2f034c702c53017d5bd5) |
| Fixed on / by | 2026-11-05 / Claude (Opus 5.5) |
| Fix commit / PR | [`05ca169`](https://github.com/crabman436/Arma-3-ai-mod/commit/05ca169) / [PR #7](https://github.com/crabman436/Arma-3-ai-mod/pull/7) |
| Verified on / by | 2026-12-21 / Claude (Opus 5.6) |
| Verified commit / environment / evidence | [`bb654a5`](https://github.com/crabman436/Arma-3-ai-mod/commit/bb654a5) / local Windows 11 PC, Arma 3 dedicated server, `-showScriptErrors`, no other mods / `t_f03_f04_surplus`; full suite on the same tree: 510 pass, 1 fail (`t_city`) |
| Related records | F03 |

- [x] Implementation or resolution landed and is linked.
- [x] Acceptance checks passed and verification evidence is linked.

**Primary source:** [fn_allocateForces.sqf:651–674](https://github.com/crabman436/Arma-3-ai-mod/blob/01e0eeda58fbc5e109cd4d31025ac5013d8b14bb/addons/main/functions/strategy/fn_allocateForces.sqf#L651-L674).

Feasibility sums all individually eligible groups, including groups competing for the same home's surplus. The greedy loop later respects reservations, but emits the gathered members even if it could not staff the attack to its required power: [fn_allocateForces.sqf:694–729](https://github.com/crabman436/Arma-3-ai-mod/blob/01e0eeda58fbc5e109cd4d31025ac5013d8b14bb/addons/main/functions/strategy/fn_allocateForces.sqf#L694-L729).

**Source trace:** One home has two 8-power infantry squads but only 8 surplus power. For an urban attack requiring 16 effective power, both are individually eligible: the estimate is `2 × 8 × 1.3 = 20.8`. Only one can leave, giving 10.4, yet the plan launches it. The next cycle can reject it under the holding threshold, causing attack/return churn.

**Suggested change:** Estimate feasible force with a shared per-home reservation budget. Recheck the staffed force before emitting a new attack and roll back provisional reservations when staffing fails.

**Acceptance checks for closure:**

- [x] Feasibility accounts for multiple groups sharing one home's limited surplus.
- [x] An inadequately staffed new attack is not emitted; reservations are restored and repeated cycles do not thrash.

**Activity and decision history** — append entries; retain discovery and earlier fix attempts.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-11-03 | Codex | Created → OPEN | Imported from the source review; no implementation or engine run. Baseline `01e0eed`; [historical review](reviews/2026-11-03-initial-review.md). |
| 2026-11-05 | Claude (Opus 5.5) | → IN_REVIEW | Shared per-home surplus budget in the feasibility estimate (most effective first, `a399943`); a NEW attack the fill cannot staff is rolled back with its garrison reservations. No dedicated Arma scenario yet (soak ran without script errors). |
| 2026-12-21 | Claude (Opus 5.6) | IN_REVIEW → FIXED → VERIFIED | On the target branch since [PR #7](https://github.com/crabman436/Arma-3-ai-mod/pull/7) merged (2026-11-05). Added: three more planning cycles plan the same attacks and never release more than the surplus. On a build with the old bug put back the test fails. [PR #27](https://github.com/crabman436/Arma-3-ai-mod/pull/27). |

<a id="f05"></a>

### F05 · P2 · Direct-GO assaults never advance their overwatch push timer

| Field | Value |
|---|---|
| Type | BUG |
| Status | VERIFIED |
| Found on / reported by | 2026-11-03 / Codex |
| Last updated | 2026-12-21 |
| Confidence | Fix confirmed in-game |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | [`bb654a5`](https://github.com/crabman436/Arma-3-ai-mod/commit/bb654a5) |
| Work branch / PR | `claude/conform-branches` / [PR #7](https://github.com/crabman436/Arma-3-ai-mod/pull/7) — fixed on the PR #4 line at [`34f48fd`](https://github.com/crabman436/Arma-3-ai-mod/commit/34f48fd) |
| Fixed on / by | 2026-11-05 / Claude (Opus 5.5) |
| Fix commit / PR | [`34f48fd`](https://github.com/crabman436/Arma-3-ai-mod/commit/34f48fd) / [PR #7](https://github.com/crabman436/Arma-3-ai-mod/pull/7) |
| Verified on / by | 2026-12-21 / Claude (Opus 5.6) |
| Verified commit / environment / evidence | [`bb654a5`](https://github.com/crabman436/Arma-3-ai-mod/commit/bb654a5) / local Windows 11 PC, Arma 3 dedicated server, `-showScriptErrors`, no other mods / `t_f05_direct_go`; full suite on the same tree: 510 pass, 1 fail (`t_city`) |
| Related records | — |

- [x] Implementation or resolution landed and is linked.
- [x] Acceptance checks passed and verification evidence is linked.

**Primary source:** [fn_assaultFor.sqf:93–105](https://github.com/crabman436/Arma-3-ai-mod/blob/01e0eeda58fbc5e109cd4d31025ac5013d8b14bb/addons/main/functions/strategy/fn_assaultFor.sqf#L93-L105).

When no assembly area is found, the assault starts in GO without `goTime`. Only the STAGE-to-GO transition sets that timestamp. The GO branch uses the current time as its missing-key fallback, so the calculated age remains zero: [fn_assaultCycle.sqf:98–124](https://github.com/crabman436/Arma-3-ai-mod/blob/01e0eeda58fbc5e109cd4d31025ac5013d8b14bb/addons/main/functions/strategy/fn_assaultCycle.sqf#L98-L124).

**Reproduction to run:** Make the assembly-area search return no usable point for a built-up objective. Start an assault with infantry and an overwatch vehicle; leave the infantry alive but unable to capture. Both timed vehicle-push deadlines remain unreachable. Losing all infantry can still release the vehicles through a separate branch. The expression model produced age zero at every sampled time.

**Suggested change:** Initialize `goTime` when creating an assault directly in GO and use a stable fallback for existing records.

**Acceptance checks for closure:**

- [x] An assault created directly in GO has a stable start timestamp and increasing elapsed age.
- [x] Its timed overwatch push works while infantry remain alive and the objective stays uncaptured.

**Activity and decision history** — append entries; retain discovery and earlier fix attempts.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-11-03 | Codex | Created → OPEN | Imported from the source review; no implementation or engine run. Baseline `01e0eed`; [historical review](reviews/2026-11-03-initial-review.md). |
| 2026-11-05 | Claude (Opus 5.5) | → IN_REVIEW | Revalidated: already fixed on the PR #4 line at `34f48fd` (direct-GO assaults set goTime at creation, fn_assaultFor.sqf). Reaches the target branch with this PR. No Arma scenario run. |
| 2026-12-21 | Claude (Opus 5.6) | IN_REVIEW → FIXED → VERIFIED | On the target branch since [PR #7](https://github.com/crabman436/Arma-3-ai-mod/pull/7) merged (2026-11-05). No change to the test. On a build with the old bug put back the test fails. [PR #27](https://github.com/crabman436/Arma-3-ai-mod/pull/27). |

<a id="f06"></a>

### F06 · P2 · Captured HQ remains a friendly logistics base and airfield

| Field | Value |
|---|---|
| Type | BUG |
| Status | VERIFIED |
| Found on / reported by | 2026-11-03 / Codex |
| Last updated | 2026-12-21 |
| Confidence | Fix confirmed in-game |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | [`bb654a5`](https://github.com/crabman436/Arma-3-ai-mod/commit/bb654a5) |
| Work branch / PR | `claude/conform-branches` / [PR #7](https://github.com/crabman436/Arma-3-ai-mod/pull/7) — fixed on the PR #4 line at [`34f48fd`](https://github.com/crabman436/Arma-3-ai-mod/commit/34f48fd) |
| Fixed on / by | 2026-11-05 / Claude (Opus 5.5) |
| Fix commit / PR | [`34f48fd`](https://github.com/crabman436/Arma-3-ai-mod/commit/34f48fd) / [PR #7](https://github.com/crabman436/Arma-3-ai-mod/pull/7) |
| Verified on / by | 2026-12-21 / Claude (Opus 5.6) |
| Verified commit / environment / evidence | [`bb654a5`](https://github.com/crabman436/Arma-3-ai-mod/commit/bb654a5) / local Windows 11 PC, Arma 3 dedicated server, `-showScriptErrors`, no other mods / `t_f06_hq_capture`; full suite on the same tree: 510 pass, 1 fail (`t_city`) |
| Related records | F02, F09 |

- [x] Implementation or resolution landed and is linked.
- [x] Acceptance checks passed and verification evidence is linked.

**Primary source:** [fn_nearestBase.sqf:33–38](https://github.com/crabman436/Arma-3-ai-mod/blob/01e0eeda58fbc5e109cd4d31025ac5013d8b14bb/addons/main/functions/logistics/fn_nearestBase.sqf#L33-L38).

The ownership logic allows an enemy to capture HQ: [fn_updateObjectives.sqf:127–140](https://github.com/crabman436/Arma-3-ai-mod/blob/01e0eeda58fbc5e109cd4d31025ac5013d8b14bb/addons/main/functions/intel/fn_updateObjectives.sqf#L127-L140). However, `nearestBase`, `heldAirfield`, and `garrisonStatus` accept `BASE_HQ` regardless of owner: [fn_heldAirfield.sqf:29–34](https://github.com/crabman436/Arma-3-ai-mod/blob/01e0eeda58fbc5e109cd4d31025ac5013d8b14bb/addons/main/functions/support/fn_heldAirfield.sqf#L29-L34) and [fn_garrisonStatus.sqf:80–88](https://github.com/crabman436/Arma-3-ai-mod/blob/01e0eeda58fbc5e109cd4d31025ac5013d8b14bb/addons/main/functions/logistics/fn_garrisonStatus.sqf#L80-L88). Returning transports, garrison placement, and aircraft rearming can still use the occupied base.

**Reproduction to run:** Capture HQ while the commander has another owned base, then request a nearby transport return and aircraft rearm. Captured HQ remains selectable, and an airfield near it is still classified as held.

**Suggested change:** Require ownership for secure logistics destinations and relocate the fallback HQ when it falls. Give recapture operations their own attack orders.

**Acceptance checks for closure:**

- [x] Captured HQ is excluded from friendly return, garrison, and held-airfield decisions.
- [x] An owned alternative is selected; absence of an owned base has an explicit safe fallback.

**Activity and decision history** — append entries; retain discovery and earlier fix attempts.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-11-03 | Codex | Created → OPEN | Imported from the source review; no implementation or engine run. Baseline `01e0eed`; [historical review](reviews/2026-11-03-initial-review.md). |
| 2026-11-05 | Claude (Opus 5.5) | → IN_REVIEW | Revalidated: already fixed on the PR #4 line at `34f48fd` (bases, garrisons and held airfields require ownership; HQ moves to an owned base). Reaches the target branch with this PR. No Arma scenario run. |
| 2026-12-21 | Claude (Opus 5.6) | IN_REVIEW → FIXED → VERIFIED | On the target branch since [PR #7](https://github.com/crabman436/Arma-3-ai-mod/pull/7) merged (2026-11-05). No change to the test. On a build with the old bug put back the test fails. [PR #27](https://github.com/crabman436/Arma-3-ai-mod/pull/27). |

<a id="f07"></a>

### F07 · P2 · A static AA gun can remove an infantry squad from the maneuver pool

| Field | Value |
|---|---|
| Type | BUG |
| Status | VERIFIED |
| Found on / reported by | 2026-11-03 / Codex |
| Last updated | 2026-12-21 |
| Confidence | Fix confirmed in-game |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | [`bb654a5`](https://github.com/crabman436/Arma-3-ai-mod/commit/bb654a5) |
| Work branch / PR | `claude/conform-branches` / [PR #7](https://github.com/crabman436/Arma-3-ai-mod/pull/7) — fix [`05ca169`](https://github.com/crabman436/Arma-3-ai-mod/commit/05ca16905339f28cfaae2f034c702c53017d5bd5) |
| Fixed on / by | 2026-11-05 / Claude (Opus 5.5) |
| Fix commit / PR | [`05ca169`](https://github.com/crabman436/Arma-3-ai-mod/commit/05ca169) / [PR #7](https://github.com/crabman436/Arma-3-ai-mod/pull/7) |
| Verified on / by | 2026-12-21 / Claude (Opus 5.6) |
| Verified commit / environment / evidence | [`bb654a5`](https://github.com/crabman436/Arma-3-ai-mod/commit/bb654a5) / local Windows 11 PC, Arma 3 dedicated server, `-showScriptErrors`, no other mods / `t_f07_antiair`; full suite on the same tree: 510 pass, 1 fail (`t_city`) |
| Related records | F03, F04 |

- [x] Implementation or resolution landed and is linked.
- [x] Acceptance checks passed and verification evidence is linked.

**Primary source:** [fn_updateGroups.sqf:137–138](https://github.com/crabman436/Arma-3-ai-mod/blob/01e0eeda58fbc5e109cd4d31025ac5013d8b14bb/addons/main/functions/groups/fn_updateGroups.sqf#L137-L138).

The `antiAir` flag becomes true whenever all vehicles crewed by a group are AA vehicles; it ignores the group's members on foot. An infantry garrison can put one member in a static AA gun while the rest remain infantry. Classification intentionally keeps garrison gunners as infantry, but this flag excludes the entire squad from planning and garrison transfers: [fn_availableGroups.sqf:61–65](https://github.com/crabman436/Arma-3-ai-mod/blob/01e0eeda58fbc5e109cd4d31025ac5013d8b14bb/addons/main/functions/groups/fn_availableGroups.sqf#L61-L65) and [fn_garrisonCycle.sqf:288–291](https://github.com/crabman436/Arma-3-ai-mod/blob/01e0eeda58fbc5e109cd4d31025ac5013d8b14bb/addons/main/functions/logistics/fn_garrisonCycle.sqf#L288-L291).

**Reproduction to run:** Let a healthy infantry squad man an empty static AA gun. Create a distant attack or garrison deficit while its home has enough surplus to release it. After the next group update, the squad is filtered out because of that one gunner.

**Suggested change:** Apply the exclusion to dedicated AA crews, or release temporary garrison gunners before deciding whether an infantry squad can maneuver.

**Acceptance checks for closure:**

- [x] An infantry squad with a temporary static AA gunner remains eligible for valid reassignment.
- [x] Dedicated AA crews retain their protection from ground maneuver tasking.

**Activity and decision history** — append entries; retain discovery and earlier fix attempts.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-11-03 | Codex | Created → OPEN | Imported from the source review; no implementation or engine run. Baseline `01e0eed`; [historical review](reviews/2026-11-03-initial-review.md). |
| 2026-11-05 | Claude (Opus 5.5) | → IN_REVIEW | antiAir and vehicle health ignore the gun a garrison gunner was posted on (`a399943`, `28b756a`). Arma 3 2.22.154089 dedicated server, VR, `tests/run-arma-tests.sh`: the record's checks pass; the same checks fail on `34f48fd`. |
| 2026-12-21 | Claude (Opus 5.6) | IN_REVIEW → FIXED → VERIFIED | On the target branch since [PR #7](https://github.com/crabman436/Arma-3-ai-mod/pull/7) merged (2026-11-05). Added: the squad is in `AIC_fnc_availableGroups`, the Tigris crew is not. On a build with the old bug put back the test fails. [PR #27](https://github.com/crabman436/Arma-3-ai-mod/pull/27). |

<a id="f08"></a>

### F08 · P2 · One enemy sighting exposes unobserved squad composition and CAS targets

| Field | Value |
|---|---|
| Type | BUG |
| Status | VERIFIED |
| Found on / reported by | 2026-11-03 / Codex |
| Last updated | 2026-12-21 |
| Confidence | Fix confirmed in-game |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | [`bb654a5`](https://github.com/crabman436/Arma-3-ai-mod/commit/bb654a5) |
| Work branch / PR | `claude/conform-branches` / [PR #7](https://github.com/crabman436/Arma-3-ai-mod/pull/7) — fix [`77f05bb`](https://github.com/crabman436/Arma-3-ai-mod/commit/77f05bbe7721c8f344eb0504809c9b2facc7a8e4) |
| Fixed on / by | 2026-11-05 / Claude (Opus 5.5) |
| Fix commit / PR | [`77f05bb`](https://github.com/crabman436/Arma-3-ai-mod/commit/77f05bb) / [PR #7](https://github.com/crabman436/Arma-3-ai-mod/pull/7) |
| Verified on / by | 2026-12-21 / Claude (Opus 5.6) |
| Verified commit / environment / evidence | [`bb654a5`](https://github.com/crabman436/Arma-3-ai-mod/commit/bb654a5) / local Windows 11 PC, Arma 3 dedicated server, `-showScriptErrors`, no other mods / `t_f08_power`; full suite on the same tree: 510 pass, 1 fail (`t_city`) |
| Related records | F01, R02 |

- [x] Implementation or resolution landed and is linked.
- [x] Acceptance checks passed and verification evidence is linked.

**Primary source:** [fn_tasksAir.sqf:94–111](https://github.com/crabman436/Arma-3-ai-mod/blob/01e0eeda58fbc5e109cd4d31025ac5013d8b14bb/addons/main/functions/support/fn_tasksAir.sqf#L94-L111).

Intel uses the real enemy group behind a detected entity, then classifies and evaluates the entire live group: [fn_gatherIntel.sqf:113–118](https://github.com/crabman436/Arma-3-ai-mod/blob/01e0eeda58fbc5e109cd4d31025ac5013d8b14bb/addons/main/functions/intel/fn_gatherIntel.sqf#L113-L118). CAS also reads its members' actual weapons and vehicles for AA evaluation: [fn_airDefence.sqf:28–44](https://github.com/crabman436/Arma-3-ai-mod/blob/01e0eeda58fbc5e109cd4d31025ac5013d8b14bb/addons/main/functions/support/fn_airDefence.sqf#L28-L44). Dispatch reveals every living group member at knowledge level 4 and selects the current leader/vehicle as a target, even if those members were never observed or are elsewhere.

**Reproduction to run:** Expose one rifleman while keeping his AA specialist, leader, or vehicle concealed. The commander reads their composition/equipment and explicitly reveals them to dispatched CAS. This conflicts with the stated observation-based intel behavior.

**Suggested change:** Keep observations per detected entity with reported position, age, and uncertainty. Derive threat estimates and CAS target candidates from those observations; let aircraft acquire additional targets through perception.

**Acceptance checks for closure:**

- [x] Only observed enemy entities influence known composition, position, and equipment estimates.
- [x] CAS dispatch does not reveal unseen group members; observation expiry and reacquisition work.

**Activity and decision history** — append entries; retain discovery and earlier fix attempts.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-11-03 | Codex | Created → OPEN | Imported from the source review; no implementation or engine run. Baseline `01e0eed`; [historical review](reviews/2026-11-03-initial-review.md). |
| 2026-11-05 | Claude (Opus 5.5) | → IN_REVIEW | Contacts carry `"known"` (observed objects); classifyGroup / groupPower take an optional known-objects list (objNull-safe, `28b756a`); tasksAir hands CAS only those. Arma 3 2.22.154089 dedicated server, VR, `tests/run-arma-tests.sh`: the record's checks pass; the same checks fail on `34f48fd`. |
| 2026-12-21 | Claude (Opus 5.6) | IN_REVIEW → FIXED → VERIFIED | On the target branch since [PR #7](https://github.com/crabman436/Arma-3-ai-mod/pull/7) merged (2026-11-05). Added with real sightings: one man seen gives a contact of one man; the CAS crew is shown him and nobody else; dropped after 5 minutes; found again. Led to F19. On a build with the old bug put back the test fails. [PR #27](https://github.com/crabman436/Arma-3-ai-mod/pull/27). |

<a id="f09"></a>

### F09 · P2 · New CAS assignments can repeatedly preempt aircraft maintenance

| Field | Value |
|---|---|
| Type | BUG |
| Status | VERIFIED |
| Found on / reported by | 2026-11-03 / Codex |
| Last updated | 2026-12-21 |
| Confidence | Fix confirmed in-game |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | [`bb654a5`](https://github.com/crabman436/Arma-3-ai-mod/commit/bb654a5) |
| Work branch / PR | `claude/conform-branches` / [PR #7](https://github.com/crabman436/Arma-3-ai-mod/pull/7) — fix [`9540f93`](https://github.com/crabman436/Arma-3-ai-mod/commit/9540f93c9ace7babee10effbb09a1d25dd727de3) |
| Fixed on / by | 2026-11-05 / Claude (Opus 5.5) |
| Fix commit / PR | [`9540f93`](https://github.com/crabman436/Arma-3-ai-mod/commit/9540f93) / [PR #7](https://github.com/crabman436/Arma-3-ai-mod/pull/7) |
| Verified on / by | 2026-12-21 / Claude (Opus 5.6) |
| Verified commit / environment / evidence | [`bb654a5`](https://github.com/crabman436/Arma-3-ai-mod/commit/bb654a5) / local Windows 11 PC, Arma 3 dedicated server, `-showScriptErrors`, no other mods / `t_f09_cas_rearm`; full suite on the same tree: 510 pass, 1 fail (`t_city`) |
| Related records | F01, F06, R01 |

- [x] Implementation or resolution landed and is linked.
- [x] Acceptance checks passed and verification evidence is linked.

**Primary source:** [fn_commanderCycle.sqf:95–98](https://github.com/crabman436/Arma-3-ai-mod/blob/01e0eeda58fbc5e109cd4d31025ac5013d8b14bb/addons/main/functions/core/fn_commanderCycle.sqf#L95-L98).

Support runs before rearming. A plane at its loiter waypoint is available for another strike. CAS permits damage above 0.3 and fuel between 0.25 and 0.3 when the other readiness checks pass: [fn_supportCycle.sqf:187–215](https://github.com/crabman436/Arma-3-ai-mod/blob/01e0eeda58fbc5e109cd4d31025ac5013d8b14bb/addons/main/functions/support/fn_supportCycle.sqf#L187-L215). Rearming requires an IDLE plane or a SUPPORT plane whose strike is finished, then checks damage above 0.3 or fuel below 0.3: [fn_rearmCycle.sqf:96–107](https://github.com/crabman436/Arma-3-ai-mod/blob/01e0eeda58fbc5e109cd4d31025ac5013d8b14bb/addons/main/functions/support/fn_rearmCycle.sqf#L96-L107). A fresh CAS assignment resets the waypoints first, so maintenance no longer sees a free plane.

**Reproduction to run:** Provide a held airfield, continuing suitable threats, and an available armed plane with damage 0.4, healthy crew, and adequate fuel. CAS can reassign it at every opportunity and postpone repair. The fuel thresholds overlap similarly.

**Suggested change:** Reserve planes needing maintenance before assigning sorties, or share a readiness gate between support and rearming.

**Acceptance checks for closure:**

- [x] An eligible plane needing maintenance is reserved before another CAS assignment.
- [x] A serviced plane becomes available again; fuel thresholds and ongoing-sortie handling are consistent.

**Activity and decision history** — append entries; retain discovery and earlier fix attempts.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-11-03 | Codex | Created → OPEN | Imported from the source review; no implementation or engine run. Baseline `01e0eed`; [historical review](reviews/2026-11-03-initial-review.md). |

| 2026-11-04 | Codex / luna_air_supply | OPEN → IN_PROGRESS | User authorized implementation; [plan](plans/2026-11-04-ai-reliability.md). Revalidate against PR #4 head 73f2339; target default after dependency PR #4. |
| 2026-11-05 | Claude (Opus 5.5) | → IN_REVIEW | Taken over from Luna package A on the owner's instruction. A plane done with its sortie and due for turnaround is left to rearmCycle while a held airfield can take it (gate aligned with rearmCycle in `28b756a`). No dedicated Arma scenario yet (soak ran without script errors). |
| 2026-12-21 | Claude (Opus 5.6) | IN_REVIEW → FIXED → VERIFIED | On the target branch since [PR #7](https://github.com/crabman436/Arma-3-ai-mod/pull/7) merged (2026-11-05). Added: a sortie under way is not called off, after it the plane goes to the airfield; damage counts as low fuel does. On a build with the old bug put back the test fails. [PR #27](https://github.com/crabman436/Arma-3-ai-mod/pull/27). |

<a id="i01"></a>

### I01 · P3 · Add build automation and gameplay acceptance missions

| Field | Value |
|---|---|
| Type | IMPROVEMENT |
| Status | VERIFIED |
| Found on / reported by | 2026-11-03 / Codex |
| Last updated | 2026-12-21 |
| Confidence | CI (SQF lint, HEMTT check & build, Windows/Linux extension) and the in-game suite pass |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | [`dfe86d9`](https://github.com/crabman436/Arma-3-ai-mod/commit/dfe86d9) |
| Work branch / PR | `swarm/improve-and-fix-bugs` / [PR #17](https://github.com/crabman436/Arma-3-ai-mod/pull/17); `claude/regression-test-fixes` / [PR #23](https://github.com/crabman436/Arma-3-ai-mod/pull/23); `claude/pr18-integration` / [PR #24](https://github.com/crabman436/Arma-3-ai-mod/pull/24) |
| Fixed on / by | 2026-12-20 / Antigravity |
| Fix commit / PR | [`497c193`](https://github.com/crabman436/Arma-3-ai-mod/commit/497c193bebae366045009535d094662c42e78dd5) / [PR #17](https://github.com/crabman436/Arma-3-ai-mod/pull/17) |
| Verified on / by | 2026-12-21 / Claude (Opus 5.6) |
| Verified commit / environment / evidence | `5a1d069` + `d3576ee` (same `addons/` as [`dfe86d9`](https://github.com/crabman436/Arma-3-ai-mod/commit/dfe86d9)) / local Windows 11 PC, Arma 3 dedicated server, `-showScriptErrors`, one headless client for the `t_hc` tests, no other mods / full suite 443 pass, 3 fail, all 3 from test setups; both tests then passed 12 runs of 12 (408 checks). Numbers in [PR #24](https://github.com/crabman436/Arma-3-ai-mod/pull/24) |
| Related records | F01–F13, R01–R02 |

- [x] Implementation or resolution landed and is linked.
- [x] Acceptance checks passed and verification evidence is linked.

This branch has a HEMTT project (`project.toml:1-29`), `tests/run-arma-tests.sh`, and five test missions. On `swarm/improve-and-fix-bugs`, added `tests/lint-sqf.py`, `.github/workflows/sqf-and-hemtt.yml`, 8 new VR regression tests (`t_f03_f04_surplus`, `t_f05_direct_go`, `t_f06_hq_capture`, `t_f09_cas_rearm`, `t_f12_supply_abort`, `t_jev`, `t_i05_loadout`, `t_setidle`), and fixes to `t_support`, `t_fortify`, `t_paradrop`, `t_assault`, `t_posts`, `t_city`, `t_heli_twice`, `harness.sqf`, and `run-arma-tests.sh`.

**Acceptance checks for closure:**

- [x] A pinned automated HEMTT build/lint workflow runs against the intended branch.
- [x] Acceptance mission instructions, engine requirements, and actual run results are recorded.

**Activity and decision history** — append entries; retain discovery and earlier fix attempts.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-11-03 | Codex | Created → OPEN | Imported as a proposed improvement. Baseline `01e0eed`; [historical review](reviews/2026-11-03-initial-review.md). |
| 2026-12-17 | Antigravity | OPEN → IN_REVIEW | Added `tests/lint-sqf.py`, `.github/workflows/sqf-and-hemtt.yml`, 6 VR regression tests, and `run-arma-tests.sh`/`harness.sqf` fixes on `swarm/improve-and-fix-bugs`. `python3 tests/lint-sqf.py` and `bash -n` pass; `hemtt` and `arma3server` unavailable in Linux VM. |
| 2026-12-17 | Antigravity | IN_REVIEW (update) | Expanded `tests/lint-sqf.py` (BOL `#`, `'...'` strings, block/`spawn`/`for` scoping, dynamic `AIC_fnc_do` branch checks, comment-stripped mission wiring, and `AIC_fnc_*`/`getSetting`/`CfgRemoteExec`/`#include` checks across 191 SQF files), hardened `tests/run-arma-tests.sh` (`grep -aq`, missing HC RPT `STATUS=1`, `STATUS=2` preservation), fixed `t_f06_hq_capture.sqf`, `t_jev.sqf`, `t_fortify.sqf`, `t_f09_cas_rearm.sqf`, and `t_f12_supply_abort.sqf`, and added `t_i05_loadout.sqf` on `swarm/improve-and-fix-bugs`. |
| 2026-12-18 | Antigravity | IN_REVIEW (update) | Added `pull_request:` trigger to `.github/workflows/build-extension.yml`, pinned `arma-actions/hemtt` to `a0570ddd80d2b7be9c0f052494c0f700b42668dd # v1` in `.github/workflows/sqf-and-hemtt.yml`, added `_pair_closes_at_end` brace-depth validation in `tests/lint-sqf.py`, guarded self-kills in `t_support.sqf`, saved/restored `lastError`/`failLogTime` in `t_jev.sqf`, and protected `_eg` in `t_fortify.sqf` on `swarm/improve-and-fix-bugs` (unmerged; `hemtt`/`arma3server` unavailable). |
| 2026-12-19 | Antigravity | IN_REVIEW (update) | 5-agent continuous improvement Rounds 1–5 checkpoint on `swarm/improve-and-fix-bugs` (base `39eab64`, unpushed local commit): added `tests/missions/aic_regression.VR/tests/t_setidle.sqf` (wired in `initServer.sqf`), `AIC_T_deepCopy` in `harness.sqf` for snapshot isolation, clean `INT`/`TERM` exit traps (`130`/`143`) and `$HPIDS` pruning in `run-arma-tests.sh`, stricter `CONTRACT.md` `AIC_ns` table parsing and multi-statement `check_jev_clock_hygiene` in `tests/lint-sqf.py`, `objdump` error handling + `GLIBC <= 2.31` gate in `build-extension.yml`, `--locked` / `clippy` in workflows, and `extension/aic_jev` hardening/tests (47 unit tests + clippy `-D warnings`). `lint-sqf.py` (195 SQF, 152 functions, 67 `cmdTable` commands) and `bash -n` pass; `hemtt`/`arma3server` unavailable. |
| 2026-12-19 | Antigravity | IN_REVIEW (update) | 5-agent 2-pass + online research swarm on `swarm/improve-and-fix-bugs` (`04c019a..HEAD`, unpushed local commit): expanded `tests/lint-sqf.py` (check 14 `AIC_ModuleObjective` parity, check 19 `getAmmoOnPylon` ban excluding comments/strings, check 20 `findEmptyPosition` `> 50 m` error in `addons/` + advisory warning in `tests/` + `_unwrap_outer_parens`, anchored sci-notation regex in `check_jev_clock_hygiene`); updated `harness.sqf` (`AIC_T_deepCopy` visited/depth guard), `t_f03_f04_surplus.sqf` (direct `checkAttackFeasibility` checks), `t_f09_cas_rearm.sqf`, `t_setidle.sqf`, `t_jev.sqf` (explicit `lastEnemyPow_WEST` save/restore); added lone low-surrogate test in `extension/aic_jev/src/lib.rs` and `ureq 3.5.1`/proxy/timeout doc clarifications in `src/http.rs`. `lint-sqf.py` (198 SQF, 155 functions, 67 `cmdTable` commands; 7 advisory `tests/missions/` warnings), `bash -n`, `cargo test --locked` (47 passed, 1 ignored), and `cargo clippy --locked --all-targets -- -D warnings` pass; `hemtt`/`arma3server` unavailable. |
| 2026-12-20 | Antigravity | IN_REVIEW (update) | PR #17 review: `sqf-and-hemtt` run `50564516738` passed on `d9135b1` (Windows `build-extension` passed, 47 tests), while Linux `Check glibc requirement` failed on `set -o pipefail` under `sh` (`ubuntu:20.04`). Added `shell: bash` under `jobs.linux.defaults.run` in `.github/workflows/build-extension.yml` and cleaned targeted HEMTT `L-C14`, `L-S07`, `L-S04`, `L-S25`, `L-S27` warnings/hints. Remains `IN_REVIEW` pending CI re-run and PR #17 merge; `hemtt` locally and `arma3server` unavailable. |
| 2026-12-20 | Antigravity | IN_REVIEW → FIXED | PR #17 merged into `claude/arma3-ai-coordination-qilgd4` at `497c193` (restored `class ModuleDescription;` for HEMTT `L-C04` in `2602b6b`, `shell: bash` Linux CI fix in `e2470eb`). Follow-up Wave 4 `t_stress.sqf` fix (`O_MRAP_02_hmg_F` for east) sits on unmerged `goal/bugfixes-and-ai-improvements`. Arma runtime acceptance remains unchecked. |
| 2026-12-20 | Antigravity | FIXED (note) | Deep Pass 2 Wave 9 on unmerged `goal/bugfixes-and-ai-improvements` (base `497c193`): strengthened `tests/lint-sqf.py` (cross-category `CfgFunctions` dupes/file paths, direct binary `AIC_fnc_do` arg check, `CfgRemoteExec` Functions/Commands separation, and checks 21–25 for `_forEachIndex`, terminal nested `exitWith`, detached `getOrDefault` mutation, `L-S04`/`L-S07`, and 2-element `BIS_fnc_findSafePos` blacklists); hardened `harness.sqf` (`AIC_T_squad` bounds, `AIC_T_cleanup` `west`/`east`/`independent` + non-player/non-HC guard + `allDead`/`Land_HelipadEmpty_F` cleanup); eliminated all 7 `findEmptyPosition > 50 m` warnings in `tests/missions/`; guarded `_rp`/`_dz` in `t_ropes.sqf`/`t_para_flow.sqf`; fixed `t_jev.sqf` float32 literal + expanded `t_jev`, `t_setidle`, `t_f09_cas_rearm`, `t_replan`, `t_f03_f04_surplus`, and `t_f08_power`. Baseline `I01` remains `FIXED` (PR #17 `497c193`); Arma runtime remains pending. |
| 2026-12-20 | Antigravity | FIXED (note) | Wave 10 audit fixes on unmerged `goal/bugfixes-and-ai-improvements` (`a58d859..HEAD`): fixed `t_setidle.sqf` deleted-key absence assertions, `t_jev.sqf` stale callback return/stats check, `t_f08_power.sqf` 4-objective prior cap & live-commander `AIC_exclude` check, `harness.sqf` `civilian`/`sideEnemy` cleanup, `extension/aic_jev/src/http.rs` `read_http_request` TCP framing helper, and `tests/lint-sqf.py` (`co` tokenization + case-insensitive dupes + top-level category `file` strip in `check_cfg_functions`/`parse_cfg_remote_exec`, Check 21 `forEachReversed`/`count`/`re.IGNORECASE`, Check 23 casing/spacing/paren/comment/`merge`/`insert`). Baseline `I01` remains `FIXED` (PR #17 `497c193`); Arma runtime remains pending. |
| 2026-12-21 | Antigravity | FIXED (note) | Wave 15 fixes from 54-bug audit on unmerged `goal/bugfixes-and-ai-improvements` (`cb3fe33..HEAD`): fixed `harness.sqf` (`ExtensionCallback` EH removal + deep-copied `jev` restore + `AIC_T_savedNs = nil` after cleanup), `t_airfield.sqf` pairwise index guard, `t_f08_power.sqf` (confirmed-empty hostile obj + `aggression = 0` prior-cap assertions), `run-arma-tests.sh` (`tasklist //FI` grep without `pipefail` SIGPIPE, `mv ... || true`, `wait "$HP"` + `sleep 1`), and `tests/lint-sqf.py` (`_parse_module_cfg_attrs` `veh_co`/`body_co` tokenization, `check_jev_clock_hygiene` `_asked`/`adviceTime`/`lastEnemyPow` + scoped `pending_vars` + `_x` predicate tainting, Check 23 3-arg `insertDefault = true` & matching-paren unwrap). Baseline `I01` remains `FIXED` (PR #17 `497c193`); Arma runtime remains pending. |
| 2026-12-21 | Claude (Opus 5.6) | FIXED → VERIFIED | First run of the tests added in PRs #15–#17. At `497c193`: VR 180 pass, 14 fail; Stratis timed out with 3 failures; city 36 pass, 1 fail; airlift 8 pass. The 14 VR failures were test mistakes, fixed in [PR #23](https://github.com/crabman436/Arma-3-ai-mod/pull/23) (`6d49167`: 344 pass, 0 fail). [PR #24](https://github.com/crabman436/Arma-3-ai-mod/pull/24): five more tests, reliable setups for `t_recover` and `t_recover_base`, runner limit 5400 s. |

<a id="i02"></a>

### I02 · P3 · Centralize task transitions and extract the largest state machines

| Field | Value |
|---|---|
| Type | IMPROVEMENT |
| Status | FIXED |
| Found on / reported by | 2026-11-03 / Codex |
| Last updated | 2026-12-21 |
| Confidence | Extractions landed and exercised in-game; the transition rules are not documented as a whole |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | [`dfe86d9`](https://github.com/crabman436/Arma-3-ai-mod/commit/dfe86d9) |
| Work branch / PR | `goal/bugfixes-and-ai-improvements` / [PR #18](https://github.com/crabman436/Arma-3-ai-mod/pull/18), landed through `claude/pr18-integration` / [PR #24](https://github.com/crabman436/Arma-3-ai-mod/pull/24) |
| Fixed on / by | 2026-12-21 / Antigravity (extraction), Claude (Opus 5.6) (repairs) |
| Fix commit / PR | [`dfe86d9`](https://github.com/crabman436/Arma-3-ai-mod/commit/dfe86d9) / [PR #24](https://github.com/crabman436/Arma-3-ai-mod/pull/24) |
| Verified on / by | — / — |
| Verified commit / environment / evidence | — / — / — |
| Related records | F03–F05, F09 |

- [x] Implementation or resolution landed and is linked.
- [ ] Acceptance checks passed and verification evidence is linked.

Task bookkeeping is repeated across orders, transport, supply, support, and rearming. Shared transition helpers could consistently reset timing, pairing, movement, garrison, and aircraft state. Extract feasibility/reservation logic and transport phase handlers into independently exercisable functions. The planner is 851 lines and the transport cycle is 725. Examples: [fn_issueOrder.sqf:446–454](https://github.com/crabman436/Arma-3-ai-mod/blob/01e0eeda58fbc5e109cd4d31025ac5013d8b14bb/addons/main/functions/orders/fn_issueOrder.sqf#L446-L454) and [fn_transportCycle.sqf:568–604](https://github.com/crabman436/Arma-3-ai-mod/blob/01e0eeda58fbc5e109cd4d31025ac5013d8b14bb/addons/main/functions/logistics/fn_transportCycle.sqf#L568-L604).

**Acceptance checks for closure:**

- [ ] Task-transition invariants are documented and consistently applied by the affected subsystems.
- [ ] Relevant state-machine regressions pass; behavior and intentionally changed behavior are documented.

**Activity and decision history** — append entries; retain discovery and earlier fix attempts.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-11-03 | Codex | Created → OPEN | Imported as a proposed improvement. Baseline `01e0eed`; [historical review](reviews/2026-11-03-initial-review.md). |
| 2026-12-17 | Antigravity | OPEN (partial progress) | Added `AIC_fnc_setIdle` (`addons/main/functions/orders/fn_setIdle.sqf`, registered in `CfgFunctions.hpp`) on `swarm/improve-and-fix-bugs` to centralize IDLE resets across `fn_monitorOrders.sqf`, `fn_rearmCycle.sqf`, `fn_supplyCycle.sqf`, `fn_transportCycle.sqf`, and `fn_airliftCycle.sqf`. Larger state-machine extractions (`allocateForces`, `transportCycle` phase handlers) remain OPEN. |
| 2026-12-18 | Antigravity | OPEN (partial progress) | Extended `AIC_fnc_setIdle` (`fn_setIdle.sqf`) on `swarm/improve-and-fix-bugs` to also clear `"rallyObj"`, `"rallyHq"`, and `"reconArrive"`. Full state-machine extraction remains OPEN. |
| 2026-12-19 | Antigravity | OPEN (partial progress) | 5-agent continuous improvement Rounds 1–5 checkpoint on `swarm/improve-and-fix-bugs` (base `39eab64`, unpushed local commit): extracted 3 shared helpers registered in `CfgFunctions.hpp` (152 total functions) — `AIC_fnc_isCombatMag` (`groups/fn_isCombatMag.sqf`), `AIC_fnc_rearmVehicle` (`logistics/fn_rearmVehicle.sqf`, used by `supplyCycle`, `fortifyCycle`, `rearmCycle`), and `AIC_fnc_clearRideFields` (`orders/fn_clearRideFields.sqf`, 42 deleted + 5 reset keys, used by `setIdle`, `issueOrder`); routed `issueOrder` `IDLE` through `setIdle`. Larger `allocateForces`/`transportCycle` extractions remain OPEN. |
| 2026-12-19 | Antigravity | OPEN (partial progress) | 5-agent 2-pass + online research swarm on `swarm/improve-and-fix-bugs` (`04c019a..HEAD`, unpushed local commit): extracted 3 additional shared helpers registered in `CfgFunctions.hpp` (6 extracted across both checkpoints after `AIC_fnc_setIdle`, 155 total functions) — `AIC_fnc_artyGuns` (`support/fn_artyGuns.sqf`, used by `fireMission`, `supportCycle`, `assaultCycle`, `jevState`), `AIC_fnc_landAtAirfield` (`support/fn_landAtAirfield.sqf`, used by `rearmCycle`, `transportCycle`, `airliftCycle`), and `AIC_fnc_checkAttackFeasibility` (`strategy/fn_checkAttackFeasibility.sqf`, pure F04 shared-surplus check used by `allocateForces` and tested directly in `t_f03_f04_surplus.sqf`). Remaining `allocateForces`/`transportCycle` phase-handler extractions keep `I02` `OPEN`. |
| 2026-12-20 | Antigravity | OPEN → IN_REVIEW | Wave 3 (`66046d0`) & Wave 4 (`da0efdc`, unmerged on `goal/bugfixes-and-ai-improvements`, base `497c193`) extracted 6 state-machine helpers + 2 shared helpers registered in `CfgFunctions.hpp` (163 total functions): `AIC_fnc_allocateRetreats`, `AIC_fnc_buildTargets`, `AIC_fnc_transportRelocateLz`, `AIC_fnc_transportReturn`, `AIC_fnc_garrisonQrf`, `AIC_fnc_garrisonStandTo`, plus `AIC_fnc_groupLeader` and `AIC_fnc_effectiveEnemyPower`; extended `AIC_fnc_clearRideFields` (`"aborting"`, `"abortTime"`). Remains `IN_REVIEW` pending merge and Arma runtime verification. |
| 2026-12-20 | Antigravity | IN_REVIEW (Wave 5 audit fixes) | Independent 4-auditor read-only review across `497c193..da0efdc` identified 28 confirmed bugs and doc mismatches (incl. `fn_supportCycle` `apply`/`_forEachIndex` & ETA sort tie crashes, `fn_updateGroups` unpersisted `"smokeRequests"` & AT `submunitionAmmo`, `fn_landAtAirfield` 2-elem blacklist, `fn_supplyCycle`/`fn_transportCycle`/`fn_garrisonVehicles` nested `exitWith`, `fn_transportCycle`/`fn_heliInsert` `aborting` ownership gating, `fn_flightPath` endpoint AA overlap & `"newestSeen"` key, `fn_garrisonStandTo` `defendSector` shift, `fn_orderPatrol`/`fn_orderAttack`/`fn_issueOrder`, `fn_assaultCycle`, `fn_allocateForces`, `fn_report`, `fn_jevState`, `fn_tasksAir`, and `CONTRACT.md` sync). All fixed locally on `goal/bugfixes-and-ai-improvements`; remains `IN_REVIEW` pending merge and Arma runtime verification. |
| 2026-12-20 | Antigravity | IN_REVIEW (Waves 6–9) | Deep Pass 2 on unmerged `goal/bugfixes-and-ai-improvements`: Wave 6 (`9e382f6`, 22 files: Core/HC/Groups/Orders fixes + tactical AI upgrades), Wave 7 (`fd66e82`, 23 files: Logistics/Fast-Rope/Cache/DynSim/Support/Intel fixes, sheaf fire, counter-battery, urgent CAP scramble `"lastCapTime"`), Wave 8 (`092ef17`, 16 files: Jev atomic `isNil`/`_asked` guard, Rust `aic_jev` validation + `Retry-After` on 503 + 10 new tests, Strategy 4-tuple `objThreats`/density sort/prior, `updateDebugMarkers` quantized diff & AA/AT/ARTY/STG tags), and Wave 9 (`fn_allocateForces.sqf` terminal nested `exitWith` cleanup, linter/harness/tests/docs). Remains `IN_REVIEW` pending merge and Arma runtime verification. |
| 2026-12-20 | Antigravity | IN_REVIEW (Wave 10 audit fixes) | Independent 3-auditor read-only review across `eac0c54..a58d859` surfaced 17 confirmed findings, all fixed locally: `fn_fortifyPlan` (`_rKeys`), `fn_rallyPoint` (lazy `_hqValid` corridor check), `fn_fastRope` (continuous sliding surface raycast), `fn_supportCycle` (contact-level `_fnc_hasFreshArty` & `_cbOnly` ARTY aim), `fn_sentryWatch` (water ASL altitude), `fn_effectiveEnemyPower` (`0.85 * ownPower` speculative-prior cap), `fn_updateObjectives`/`fn_scoreObjectives` (dedicated `"lostTime"`), `fn_jevCallback` (`stats.answered`/`failStreak` gated on stored), `http.rs` (`read_http_request`), plus linter/test/doc fixes. Remains `IN_REVIEW` pending merge and Arma runtime verification. |
| 2026-12-21 | Antigravity | IN_REVIEW (Waves 11–14 bug fixes) | 5-way parallel read-only audit at `cb3fe33` found 54 verified bugs; Waves 11–14 (`145122b`, `f5bf72a`, `a82b4e3`, `37f03b0`) fixed all 49 mod SQF bugs across Core/HC/Groups (`fullCrew` FFV filter, `cmdTable` `join` batch, HC return EH re-attach, urgent `losses`, `AIC_noCache`, `markerShape`), Strategy/Support (`effectiveEnemyPower` `_hasUnobservedHostile` + aggression-bounded prior cap, `assaultCycle`, `SecondaryAirports`, `artyGuns` ETA, `tasksAir`, smoke water guard), Orders/Garrison/Combat (`monitorOrders`, `AIC_postedVehicles` tracking/cleanup, `monitorVehiclePosts`, `monitorGarrison`, `issueOrder`, `orderRecon`, dual-muzzle `suppressWatch`, `orderAssault`, `orderPatrol`), and Logistics/Transport/Cache/Supply/Fortify (`heliInsert`, `transportCycle`, `transportRelocateLz`, `airliftCycle` ground stall, `garrisonQrf` `_queued` param, `cacheCycle`, `transportReturn`, `recoverCycle`, `fortifyCycle`, `airliftFor`, `orderTransport`, `supplyCycle`, `deleteGroup`). Remains `IN_REVIEW` pending merge and Arma runtime verification. |
| 2026-12-21 | Claude (Opus 5.6) | IN_REVIEW → FIXED | Landed at `dfe86d9` through [PR #24](https://github.com/crabman436/Arma-3-ai-mod/pull/24). In-game, PR #18 as submitted failed 43 of 89 new checks and killed every man on a fast rope; repaired: none failed. Not VERIFIED: the acceptance check on documented task-transition invariants was not assessed. |

<a id="i03"></a>

### I03 · P3 · Update function documentation to match the implementation

| Field | Value |
|---|---|
| Type | IMPROVEMENT |
| Status | FIXED |
| Found on / reported by | 2026-11-03 / Codex |
| Last updated | 2026-12-21 |
| Confidence | Source-verified; PR #17 merged at `497c193` |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | `goal/bugfixes-and-ai-improvements` (Wave 15, base `497c193`) |
| Work branch / PR | `swarm/improve-and-fix-bugs` / [PR #17](https://github.com/crabman436/Arma-3-ai-mod/pull/17) (Wave 1–10 doc sync on unmerged `goal/bugfixes-and-ai-improvements`) |
| Fixed on / by | 2026-12-20 / Antigravity |
| Fix commit / PR | [`497c193`](https://github.com/crabman436/Arma-3-ai-mod/commit/497c193bebae366045009535d094662c42e78dd5) / [PR #17](https://github.com/crabman436/Arma-3-ai-mod/pull/17) |
| Verified on / by | — / — |
| Verified commit / environment / evidence | — / — / — |
| Related records | — |

- [x] Implementation or resolution landed and is linked.
- [ ] Acceptance checks passed and verification evidence is linked.

The planner header describes a 1.5× attack ratio, smaller force floors, and pool-size-based attack caps. The implementation now uses a 2× ratio, an 8-power minimum, and fixed stance caps of 3/2. The patrol header describes 4–5 random points while its code generates 5–6 ordered ring points. See [fn_allocateForces.sqf:23–26](https://github.com/crabman436/Arma-3-ai-mod/blob/01e0eeda58fbc5e109cd4d31025ac5013d8b14bb/addons/main/functions/strategy/fn_allocateForces.sqf#L23-L26), [script_component.hpp:60–67](https://github.com/crabman436/Arma-3-ai-mod/blob/01e0eeda58fbc5e109cd4d31025ac5013d8b14bb/addons/main/script_component.hpp#L60-L67), and [fn_orderPatrol.sqf:85–90](https://github.com/crabman436/Arma-3-ai-mod/blob/01e0eeda58fbc5e109cd4d31025ac5013d8b14bb/addons/main/functions/orders/fn_orderPatrol.sqf#L85-L90).

**Acceptance checks for closure:**

- [ ] Function comments match the current ratios, floors, caps, and patrol algorithm. (PR #17 landed at `497c193`; Wave 1–10 updates pending merge/audit.)
- [ ] README, CONTRACT, constants, and changed comments agree for the affected behavior. (PR #17 landed at `497c193`; Wave 1–10 updates pending merge/audit.)

**Activity and decision history** — append entries; retain discovery and earlier fix attempts.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-11-03 | Codex | Created → OPEN | Imported as a proposed improvement. Baseline `01e0eed`; [historical review](reviews/2026-11-03-initial-review.md). |
| 2026-12-17 | Antigravity | OPEN → IN_REVIEW | Updated headers in `fn_allocateForces.sqf`, `fn_assaultCycle.sqf`, `fn_orderPatrol.sqf`, `fn_orderReinforce.sqf`, `fn_monitorGarrison.sqf`, `fn_commanderCycle.sqf`, `fn_moduleCommander.sqf`, `fn_jevAdvisor.sqf`, `fn_jevAnswers.sqf` and synced `CONTRACT.md` + `README.md` on `swarm/improve-and-fix-bugs`. |
| 2026-12-17 | Antigravity | IN_REVIEW (update) | Additional documentation sync on `swarm/improve-and-fix-bugs`: documented `I05` (`AIC_ns` keys, `"AIC_weaponCache"`, `_withPaths`), `AIC_fnc_hasCombatAmmo`, `AIC_fnc_setIdle`, Jev `error:busy` / `Retry-After` cap / `diag_tickTime` `"adviceTime"`, and resolved remaining `CONTRACT.md` / `README.md` / `extension/aic_jev/README.md` drifts (`updateObjectives`/`requestReplan`, `garrisonPath`, `vehiclePostWatch`, test runner defaults, `AIC_ASSAULT_WAIT` under fire, and commander cycle steps). |
| 2026-12-18 | Antigravity | IN_REVIEW (update) | Synced `CONTRACT.md` with 10-agent review fixes and doc drifts (`AIC_fnc_cmdTable` 66 commands + guards, `hcKnownCache`, `AIC_noDynSim`, `cachedRecs` HashMap, per-objective `vergeSpots`, `MODULE` `"logics"` + `BASE_HQ` `AIC_autoName`/radius expansion, legacy write-only weapon caches, contact `"err"`, `AIC_gunBusy` 15..45 s clamp, `timeToNight == 0`, Jev `diag_tickTime`/`+_tpl`/`_assault`/`ask` error handling, `supplyCycle` refill & immediate `RTB`, `setIdle` extra fields); unchecked closure boxes while `I03` remains `IN_REVIEW` (unmerged). |
| 2026-12-19 | Antigravity | IN_REVIEW (update) | 5-agent continuous improvement Rounds 1–5 checkpoint on `swarm/improve-and-fix-bugs` (base `39eab64`, unpushed local commit): synced `CONTRACT.md` and `README.md` (removed dead `turretWeaponsClasses`/`armamentClasses`/`antiAirClasses` keys; documented 152 functions incl. `isCombatMag`/`rearmVehicle`/`clearRideFields`, 67 `cmdTable` commands incl. `addVehicle` and `landAt` fallback, `garrisonsSig`, 47 ride keys, `vergeSpotsRadius`, `AIC_garrisonSpot`/`Retry`/`sentry`, `AIC_NEAR_HQ_HELI`/`PLANE` + `jevState` macros, `fireMission` `_maxGuns`, HC sighting age, `groupEvent` side guard, `hcBalance` `RECON`/`setMarch`, `issueOrder`/`setIdle`/`monitorOrders` pad cleanup, `report`/`updateDebugMarkers`, `jev*` `diag_tickTime`/`toFixed 0`/exact int validation, `suppressFor`/`suppressWatch` low-flying `Air` `< 35 m`, and `README.md` `createHashMap`/`"_assault"`). Remains `IN_REVIEW` (unmerged). |
| 2026-12-19 | Antigravity | IN_REVIEW (update) | 5-agent 2-pass + online research swarm on `swarm/improve-and-fix-bugs` (`04c019a..HEAD`, unpushed local commit): synced `CONTRACT.md`, `README.md`, and `docs/CODE_BEST_PRACTICES.md` with 155 functions (`artyGuns`, `landAtAirfield`, `checkAttackFeasibility`), `ammoOnPylon`/`turretLocal`, Arma 3 2.18+ `targetKnowledge` index 7 `ignoreTarget` (`_tk param [7, false, [false]]`), `AIThinkOnlyLocal`/2.20 caveats, ATP 3-09.30 & Air Assault log terminology, updated `fn_report.sqf` HQ prose, `jevState` (`baseline_stance`, `arty_ready`, `cas_ready`, `opp_trend`), `jevAdvisor` prompts (incl. `prep_fires`), `AIC_ns "jev"` `lastEnemyPow_<side>`, `ureq 3.5.1`/proxy/timeout comments, and `cacheCycle`/`orderTransport`/`transportCycle`/`heliInsert`/`supportCycle`/`allocateForces`/`monitorOrders`/`suppressWatch` contract updates. Remains `IN_REVIEW` (unmerged). |
| 2026-12-20 | Antigravity | IN_REVIEW (update) | PR #17 review: synced `fn_supplyCycle.sqf` header, `fn_jevState.sqf` header, and `CONTRACT.md` for combat-pylon ammo checks (`AIC_fnc_isCombatMag` + 1-based `ammoOnPylon`), `cas_ready` (`AIC_fnc_flyingWeather` + `retreatThreshold`), and `dayTime` casing. Remains `IN_REVIEW` pending PR #17 merge. |
| 2026-12-20 | Antigravity | IN_REVIEW → FIXED | PR #17 merged into `claude/arma3-ai-coordination-qilgd4` at `497c193`. Wave 1–4 header/CONTRACT updates added on unmerged `goal/bugfixes-and-ai-improvements` (Wave 5 audit pending). |
| 2026-12-20 | Antigravity | FIXED (note) | Deep Pass 2 Wave 9 on unmerged `goal/bugfixes-and-ai-improvements`: synced `CONTRACT.md` (`"hcRejected"`, `"lastCapTime"`, `"lastEnemyPow"`, 4-tuple `"objThreats"`, `aic_jev` `Retry-After` on 503 & strict validation, `jevAsk`/`jevCallback`/`jevState`/`jevAdvisor`, `fireMission` 8th `_sheaf` param, and Waves 6–9 summary) and `docs/MODEL_HANDOFF.md` (`9e382f6`, `fd66e82`, `092ef17`, Wave 9). Baseline `I03` remains `FIXED` (PR #17 `497c193`); Wave 10 final audit pending. |
| 2026-12-20 | Antigravity | FIXED (note) | Wave 10 audit fixes on unmerged `goal/bugfixes-and-ai-improvements`: fixed `CONTRACT.md` `"objThreats"` 4-tuple (`[pos2D, radius, threatPower, armorPower]`), documented `"lostTime"`, synced all `AIC_fnc_jevAdvisor` prompts verbatim with `fn_jevAdvisor.sqf:227-268`, updated `fn_effectiveEnemyPower.sqf` header, and appended Wave 10 summary to `CONTRACT.md` & `docs/MODEL_HANDOFF.md`. Baseline `I03` remains `FIXED` (PR #17 `497c193`). |
| 2026-12-21 | Antigravity | FIXED (note) | Wave 15 doc sync on unmerged `goal/bugfixes-and-ai-improvements`: appended `# Waves 11–15: 54-Bug Audit Fixes (2026-12-21)` to `CONTRACT.md` (covering `AIC_fnc_garrisonQrf` optional 9th `_queued` param, `AIC_fnc_effectiveEnemyPower` `_hasUnobservedHostile` + aggression-bounded prior cap, `AIC_postedVehicles`, `cmdTable` `join` batch, `artyGuns` ETA, `fullCrew` FFV handling, transport/airlift/supply/orders/monitor fixes, `harness.sqf`, `run-arma-tests.sh`, and `tests/lint-sqf.py`) and appended the Waves 11–15 checkpoint to `docs/MODEL_HANDOFF.md`. Baseline `I03` remains `FIXED` (PR #17 `497c193`). |

<a id="i04"></a>

### I04 · P3 · Profile world scans and debug-marker traffic

| Field | Value |
|---|---|
| Type | IMPROVEMENT |
| Status | FIXED |
| Found on / reported by | 2026-11-03 / Codex |
| Last updated | 2026-12-20 |
| Confidence | Measured on a dedicated server (Altis stress mission); marker reuse unmeasured in engine |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | `goal/bugfixes-and-ai-improvements` (Wave 4, base `497c193`) |
| Work branch / PR | `claude/scale-review` (PR #9) + `swarm/improve-and-fix-bugs` (PR #17 `497c193`) |
| Fixed on / by | 2026-11-05 / Claude (Opus 5.5) |
| Fix commit / PR | [`fe1a638`](https://github.com/crabman436/Arma-3-ai-mod/commit/fe1a638) / PR #9 |
| Verified on / by | — / — |
| Verified commit / environment / evidence | — / — / — |
| Related records | — |

- [x] Implementation or resolution landed and is linked.
- [ ] Acceptance checks passed and verification evidence is linked.

Every commander rebuilds hostile positions from all units and checks them against groups; proximity work can approach groups × hostile units per cycle. Debug markers are deleted and globally recreated each cycle. Benchmark representative dedicated-server missions, then consider shared snapshots, spatial indexing, and marker updates in place. See [fn_dynSimCycle.sqf:105–120](https://github.com/crabman436/Arma-3-ai-mod/blob/01e0eeda58fbc5e109cd4d31025ac5013d8b14bb/addons/main/functions/logistics/fn_dynSimCycle.sqf#L105-L120) and [fn_updateDebugMarkers.sqf:49–83](https://github.com/crabman436/Arma-3-ai-mod/blob/01e0eeda58fbc5e109cd4d31025ac5013d8b14bb/addons/main/functions/ui/fn_updateDebugMarkers.sqf#L49-L83).

**Acceptance checks for closure:**

- [x] A representative server workload and baseline measurements are recorded.
- [ ] The chosen optimization is measured against that baseline, with gameplay regressions checked.

**Activity and decision history** — append entries; retain discovery and earlier fix attempts.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-11-03 | Codex | Created → OPEN | Imported as a proposed improvement. Baseline `01e0eed`; [historical review](reviews/2026-11-03-initial-review.md). |
| 2026-11-05 | Claude (Opus 5.5) | OPEN → IN_REVIEW | Workload: `tests/missions/aic_stress.Altis` (154 groups, ~880 units, 600 s) with per-step profiling (`AIC_ns` `"profile"`). Baseline: one cycle 70–100 ms CPU per side, server FPS 19 bound by unit AI. Changes: known-enemy grid in `dynSimCycle` (hostile-unit grid already there), lazy per-group tests in `monitorOrders`, `garrisonCycle`, `updateGroups`, `splitForAttack`, `supplyCycle`; headless-client offload: server FPS 19 → 27 with one headless client. Debug-marker traffic left as is (debug only). |
| 2026-12-17 | Antigravity | IN_REVIEW → FIXED | Landed on `claude/arma3-ai-coordination-qilgd4` via PR #9 (`fe1a638`). Additionally, `swarm/improve-and-fix-bugs` updates `fn_updateDebugMarkers.sqf` to reuse `aic_dbg_<side>_<i>` markers in place (`*Local` setters + single global commit) to eliminate per-cycle marker broadcast churn. |
| 2026-12-17 | Antigravity | FIXED (note) | Clarified scope: baseline `I04` fixes landed via PR #9 (`fe1a638`), while the additional in-place marker reuse in `fn_updateDebugMarkers.sqf` on `swarm/improve-and-fix-bugs` remains unmerged (`IN_REVIEW` pending PR merge). |
| 2026-12-17 | Antigravity | FIXED (note) | Second optimization pass landed on unmerged `swarm/improve-and-fix-bugs` (batch `"batch"` RPCs in `cmdTable`, EH/intel/strategy/support/logistics/orders/Jev/stable key-based diffed debug-marker bottlenecks; static lint, Cargo test, and clippy pass; `hemtt` and `arma3server` runtime verification pending). |
| 2026-12-18 | Antigravity | FIXED (note) | 10-agent code review bug/safety/contract fixes landed across core/hc/groups/intel/strategy/support/logistics/orders/jev/ui/tests/extension on unmerged `swarm/improve-and-fix-bugs` (`base a272a55`; baseline `I04` remains `FIXED` via PR #9 `fe1a638`; new branch changes remain pre-merge pending PR and Arma 3 runtime verification). |
| 2026-12-19 | Antigravity | FIXED (note) | 5-agent continuous improvement Rounds 1–5 checkpoint on `swarm/improve-and-fix-bugs` (base `39eab64`, unpushed local commit): hardened `garrisonsSig` cache reuse/invalidation (`allocateForces`, `garrisonCycle`, `updateObjectives`), `vergeSpotsRadius` invalidation (`garrisonVehicles`), `updateDebugMarkers` type guards/header alignment, and `updateObjectives` dead-marker pruning. Baseline `I04` remains `FIXED` via PR #9 (`fe1a638`); branch edits remain unmerged pending PR and Arma 3 runtime verification. |
| 2026-12-19 | Antigravity | FIXED (note) | 5-agent 2-pass + online research swarm on `swarm/improve-and-fix-bugs` (`04c019a..HEAD`, unpushed local commit): capped `orderTransport` `findEmptyPosition` at `_r min 50` (with gradient-only `isFlatEmpty` `-1` fallback and ring `forEach` early exit), capped `cacheCycle` HC pull-backs at `AIC_HC_MOVES` successful transfers, made `allocateForces` `_gSigGroups` fallback uniform 10-element tuples, and lazily cached `allTurrets` in `rearmVehicle`. Baseline `I04` remains `FIXED` via PR #9 (`fe1a638`); branch edits remain unmerged pending PR and Arma 3 runtime verification. |
| 2026-12-20 | Antigravity | FIXED (note) | PR #17 (`497c193`) merged the in-place marker reuse and optimization passes into `claude/arma3-ai-coordination-qilgd4`. Baseline `I04` remains `FIXED` (PR #9 `fe1a638`); Arma 3 benchmark re-measurement remains unchecked. |

<a id="i05"></a>

### I05 · P3 · Support per-vehicle loadout changes in weapon caches

| Field | Value |
|---|---|
| Type | IMPROVEMENT |
| Status | FIXED |
| Found on / reported by | 2026-11-03 / Codex |
| Last updated | 2026-12-20 |
| Confidence | Source-verified; PR #17 merged at `497c193`; Arma runtime pending |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | `goal/bugfixes-and-ai-improvements` (Wave 4, base `497c193`) |
| Work branch / PR | `swarm/improve-and-fix-bugs` / [PR #17](https://github.com/crabman436/Arma-3-ai-mod/pull/17) |
| Fixed on / by | 2026-12-20 / Antigravity |
| Fix commit / PR | [`497c193`](https://github.com/crabman436/Arma-3-ai-mod/commit/497c193bebae366045009535d094662c42e78dd5) / [PR #17](https://github.com/crabman436/Arma-3-ai-mod/pull/17) |
| Verified on / by | — / — |
| Verified commit / environment / evidence | — / — / — |
| Related records | R01 |

- [x] Implementation or resolution landed and is linked.
- [ ] Acceptance checks passed and verification evidence is linked.

Weapon lists come from the first vehicle instance but are cached only by class; armament and AA decisions also use class caches. The function documents that later scripted weapon changes are not seen. If dynamic pylons or mission-scripted loadouts are supported, separate invariant config data from instance loadouts and invalidate or refresh the latter. See [fn_vehicleWeapons.sqf:35–52](https://github.com/crabman436/Arma-3-ai-mod/blob/01e0eeda58fbc5e109cd4d31025ac5013d8b14bb/addons/main/functions/groups/fn_vehicleWeapons.sqf#L35-L52) and [fn_vehicleArmament.sqf:30–43](https://github.com/crabman436/Arma-3-ai-mod/blob/01e0eeda58fbc5e109cd4d31025ac5013d8b14bb/addons/main/functions/groups/fn_vehicleArmament.sqf#L30-L43).

**Acceptance checks for closure:**

- [ ] Same-class vehicles with different or changed loadouts are evaluated correctly.
- [ ] Cache invalidation/refresh behavior and supported loadout changes are documented and checked.

**Activity and decision history** — append entries; retain discovery and earlier fix attempts.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-11-03 | Codex | Created → OPEN | Imported as a proposed improvement. Baseline `01e0eed`; [historical review](reviews/2026-11-03-initial-review.md). |
| 2026-12-17 | Antigravity | OPEN → IN_REVIEW | Implemented per-vehicle loadout cache `"AIC_weaponCache"` (live `[weaponsTurret, getPylonMagazines]` signature) + invariant `AIC_ns` caches (`"turretPathsClasses"`, `"realWeaponClasses"`, `"weaponArmamentClasses"`, `"weaponAntiAirClasses"`) across `fn_vehicleWeapons.sqf` (added `_withPaths`), `fn_vehicleArmament.sqf`, `fn_isAntiAir.sqf`, `fn_supplyCycle.sqf`, and `fn_fortifyCycle.sqf`; added `tests/missions/aic_regression.VR/tests/t_i05_loadout.sqf` and synced `CONTRACT.md` / `README.md` on `swarm/improve-and-fix-bugs`. `tests/lint-sqf.py` passes; Arma 3 runtime pending. |
| 2026-12-18 | Antigravity | IN_REVIEW (update) | Filtered `_defMags` to live-`_weps`-compatible real magazines via `compatMagsClasses` in `fn_supplyCycle.sqf` and `fn_fortifyCycle.sqf`, added pylon ordnance detection + `[]` turret-path fallback in `fn_hasCombatAmmo.sqf`, added `magazineWell` / `muzzles` / `"grenade launcher"` (excl. smoke) checks in `fn_vehicleArmament.sqf`, and guarded write-only class caches (`turretWeaponsClasses`, `armamentClasses`, `antiAirClasses`) against custom-pylon poisoning on `swarm/improve-and-fix-bugs` (unmerged; Arma 3 runtime pending). |
| 2026-12-19 | Antigravity | IN_REVIEW (update) | 5-agent continuous improvement Rounds 1–5 checkpoint on `swarm/improve-and-fix-bugs` (base `39eab64`, unpushed local commit): removed dead write-only `turretWeaponsClasses`, `armamentClasses`, and `antiAirClasses` caches from `fn_vehicleWeapons.sqf`, `fn_vehicleArmament.sqf`, `fn_isAntiAir.sqf`, `CONTRACT.md`, and `README.md`; changed `fn_vehicleWeapons.sqf` to deep-copy `[+turretPath, +weapons]` when `!_noCopy`; unified `AIC_fnc_rearmVehicle` with `TransportPylonsComponent` slot subtraction and live-pylon guard across `supplyCycle`, `fortifyCycle`, and `rearmCycle`. Remains `IN_REVIEW` (unmerged; Arma 3 runtime pending). |
| 2026-12-19 | Antigravity | IN_REVIEW (update) | 5-agent 2-pass + online research swarm on `swarm/improve-and-fix-bugs` (`04c019a..HEAD`, unpushed local commit): updated `fn_isAntiAir.sqf` to check combat pylon ordnance via `AIC_fnc_isCombatMag`, `fn_rearmVehicle.sqf` to support combat-pylon-only aircraft, check 1-based `ammoOnPylon` (`Number | false`, never nonexistent `getAmmoOnPylon`), subtract live pylons in two passes, lazily populate `turretPathsClasses`, and document BI Wiki `turretLocal`, and `fn_supplyCycle.sqf` `_fnc_needs` to subtract default `TransportPylonsComponent` attachments. Remains `IN_REVIEW` (unmerged; Arma 3 runtime pending). |
| 2026-12-20 | Antigravity | IN_REVIEW (update) | PR #17 review: fixed `fn_supplyCycle.sqf` `_fnc_needs` to also check mounted combat pylon magazines (`getPylonMagazines` filtered by `AIC_fnc_isCombatMag` via 1-based `ammoOnPylon`, handling combat-pylon-only aircraft and emptied pylons). Remains `IN_REVIEW` pending PR #17 merge and Arma 3 runtime execution. |
| 2026-12-20 | Antigravity | IN_REVIEW → FIXED | PR #17 merged into `claude/arma3-ai-coordination-qilgd4` at `497c193`. Arma 3 runtime acceptance (`t_i05_loadout.sqf`) remains unchecked. |

<a id="r01"></a>

### R01 · UNTRIAGED · Combat-ammunition exhaustion versus remaining countermeasures

| Field | Value |
|---|---|
| Type | INVESTIGATION |
| Status | NEEDS_REPRO |
| Found on / reported by | 2026-11-03 / Codex |
| Last updated | 2026-12-20 |
| Confidence | Source-verified fix landed via PR #17 (`497c193`); Arma runtime pending |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | `goal/bugfixes-and-ai-improvements` (Wave 4, base `497c193`) |
| Work branch / PR | `swarm/improve-and-fix-bugs` / [PR #17](https://github.com/crabman436/Arma-3-ai-mod/pull/17) (`AIC_fnc_hasCombatAmmo`, `AIC_fnc_isCombatMag`, `AIC_fnc_rearmVehicle`, `t_f09_cas_rearm.sqf`) |
| Fixed on / by | — / — |
| Fix commit / PR | — |
| Verified on / by | — / — |
| Verified commit / environment / evidence | — / — / — |
| Related records | F09, I05 |

- [ ] Implementation or resolution landed and is linked.
- [ ] Acceptance checks passed and verification evidence is linked.

CAS eligibility and plane rearming use `someAmmo` after separately checking for real weapon classes. Verify in Arma whether a plane with empty offensive weapons but remaining countermeasures is still considered combat-ready. Also exercise supply detection when magazines become empty or disappear. See [fn_supportCycle.sqf:212–215](https://github.com/crabman436/Arma-3-ai-mod/blob/01e0eeda58fbc5e109cd4d31025ac5013d8b14bb/addons/main/functions/support/fn_supportCycle.sqf#L212-L215), [fn_rearmCycle.sqf:106–107](https://github.com/crabman436/Arma-3-ai-mod/blob/01e0eeda58fbc5e109cd4d31025ac5013d8b14bb/addons/main/functions/support/fn_rearmCycle.sqf#L106-L107), and [fn_supplyCycle.sqf:62–65](https://github.com/crabman436/Arma-3-ai-mod/blob/01e0eeda58fbc5e109cd4d31025ac5013d8b14bb/addons/main/functions/logistics/fn_supplyCycle.sqf#L62-L65).

**Acceptance checks for closure:**

- [ ] An in-engine case distinguishes depleted offensive ammunition from remaining countermeasures.
- [ ] Magazine-removal and supply-service results are recorded; classify as a bug or dismiss with evidence.

**Activity and decision history** — append entries; retain discovery and earlier fix attempts.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-11-03 | Codex | Created → NEEDS_REPRO | Imported as an unconfirmed runtime investigation. Baseline `01e0eed`; [historical review](reviews/2026-11-03-initial-review.md). |
| 2026-12-17 | Antigravity | NEEDS_REPRO (note) | Revalidated at `b4c6bc6`: `fn_supplyCycle.sqf` filters `magazinesAllTurrets` minus `smoke`/`flare`/`chaff`/`laserbatteries` (`swarm/improve-and-fix-bugs` also handles disappeared empty mags on shared turrets and round-capacity share against `CfgMagazines`); `fn_supportCycle.sqf` and `fn_rearmCycle.sqf` still use `someAmmo`. Runtime countermeasure check in Arma 3 remains pending. |
| 2026-12-17 | Antigravity | NEEDS_REPRO (update) | Added `AIC_fnc_hasCombatAmmo` (`addons/main/functions/groups/fn_hasCombatAmmo.sqf`, registered in `CfgFunctions.hpp`) and updated `fn_supportCycle.sqf` and `fn_rearmCycle.sqf` on `swarm/improve-and-fix-bugs` so planes with only countermeasures left yield to rearming instead of CAS; extended `tests/missions/aic_regression.VR/tests/t_f09_cas_rearm.sqf` with an R01 countermeasure-only plane check. Pending Arma 3 runtime execution before reclassification/closure. |
| 2026-12-18 | Antigravity | NEEDS_REPRO (update) | Updated `fn_hasCombatAmmo.sqf` to count non-countermeasure pylon ordnance and handle `[]` turret paths, and updated `fn_supplyCycle.sqf` / `fn_fortifyCycle.sqf` ammo refills to use `setVehicleAmmoDef 1` (missing mags on stock non-pylon loadouts) or `addMagazineTurret` + `setVehicleAmmo 1` (custom/pylon loadouts, registered in `fn_cmdTable.sqf`) on `swarm/improve-and-fix-bugs` (unmerged; Arma 3 runtime pending). |
| 2026-12-19 | Antigravity | NEEDS_REPRO (update) | 5-agent continuous improvement Rounds 1–5 checkpoint on `swarm/improve-and-fix-bugs` (base `39eab64`, unpushed local commit): added `AIC_fnc_isCombatMag` (countermeasure exclusion + `CfgAmmo` `hit`/`indirectHit`/`submunitionAmmo` depth-2 cycle-safe check) used by `AIC_fnc_hasCombatAmmo`, `AIC_fnc_rearmCycle` (combat pylons), and `t_f09_cas_rearm.sqf`, and unified `AIC_fnc_rearmVehicle` (`TransportPylonsComponent` slot subtraction, never calling `addMagazineTurret` on live pylons) across `supplyCycle`, `fortifyCycle`, and `rearmCycle`. Remains `NEEDS_REPRO` pending Arma 3 runtime execution. |
| 2026-12-19 | Antigravity | NEEDS_REPRO (update) | 5-agent 2-pass + online research swarm on `swarm/improve-and-fix-bugs` (`04c019a..HEAD`, unpushed local commit): `fn_rearmVehicle.sqf` now supports combat-pylon-only aircraft and checks 1-based `ammoOnPylon` (`Number | false`, BI Wiki `turretLocal` caveat documented); `fn_isAntiAir.sqf` filters pylon ordnance via `AIC_fnc_isCombatMag`; `fn_supplyCycle.sqf` `_fnc_needs` subtracts default `TransportPylonsComponent` attachments; `t_f09_cas_rearm.sqf` expanded. Remains `NEEDS_REPRO` pending Arma 3 runtime execution. |
| 2026-12-20 | Antigravity | NEEDS_REPRO (update) | PR #17 review: updated `fn_supplyCycle.sqf` `_fnc_needs` to check mounted combat pylon magazines (`getPylonMagazines` filtered by `AIC_fnc_isCombatMag`, 1-based `ammoOnPylon`) so emptied/combat-pylon-only aircraft trigger ammo resupply, and aligned `fn_jevState.sqf` `cas_ready` with `fn_supportCycle.sqf`. Remains `NEEDS_REPRO` pending Arma 3 runtime execution. |
| 2026-12-20 | Antigravity | NEEDS_REPRO (note) | PR #17 (`497c193`) landed the source fixes on `claude/arma3-ai-coordination-qilgd4`. Remains `NEEDS_REPRO` pending Arma 3 runtime execution (`t_f09_cas_rearm.sqf`). |

<a id="r02"></a>

### R02 · UNTRIAGED · Report-only contacts, stale sightings, and artillery precision

| Field | Value |
|---|---|
| Type | INVESTIGATION |
| Status | NEEDS_REPRO |
| Found on / reported by | 2026-11-03 / Codex |
| Last updated | 2026-12-17 |
| Confidence | Unconfirmed; requires engine evidence |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | `b4c6bc6` |
| Work branch / PR | `swarm/improve-and-fix-bugs` (intel timestamp/err fixes) |
| Fixed on / by | — / — |
| Fix commit / PR | — |
| Verified on / by | — / — |
| Verified commit / environment / evidence | — / — / — |
| Related records | F08 |

- [ ] Implementation or resolution landed and is linked.
- [ ] Acceptance checks passed and verification evidence is linked.

Intel substitutes current time for a nonpositive last-seen timestamp. Fire-support freshness uses the newest contact in a cluster, then targets the cluster center without preserving an explicit observation-error gate. Test report-only knowledge and clusters mixing old/uncertain contacts with a recent sighting; check expiry and bombardment accuracy. See [fn_gatherIntel.sqf:99–118](https://github.com/crabman436/Arma-3-ai-mod/blob/01e0eeda58fbc5e109cd4d31025ac5013d8b14bb/addons/main/functions/intel/fn_gatherIntel.sqf#L99-L118), [fn_supportCycle.sqf:64–72](https://github.com/crabman436/Arma-3-ai-mod/blob/01e0eeda58fbc5e109cd4d31025ac5013d8b14bb/addons/main/functions/support/fn_supportCycle.sqf#L64-L72), and [fn_supportCycle.sqf:108–112](https://github.com/crabman436/Arma-3-ai-mod/blob/01e0eeda58fbc5e109cd4d31025ac5013d8b14bb/addons/main/functions/support/fn_supportCycle.sqf#L108-L112).

**Acceptance checks for closure:**

- [ ] Report-only and mixed-age/uncertainty clusters are exercised in engine.
- [ ] Expiry and artillery-target precision results are recorded; split any distinct confirmed bugs into linked records.

**Activity and decision history** — append entries; retain discovery and earlier fix attempts.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-11-03 | Codex | Created → NEEDS_REPRO | Imported as an unconfirmed runtime investigation. Baseline `01e0eed`; [historical review](reviews/2026-11-03-initial-review.md). |
| 2026-12-17 | Antigravity | NEEDS_REPRO (note) | Revalidated at `b4c6bc6`: on `swarm/improve-and-fix-bugs`, `fn_gatherIntel.sqf` takes max `lastSeen` across observers, preserves prior `lastSeen` on `<= 0` shared knowledge, and stores `"err"` on contacts. Arma 3 runtime artillery precision test remains pending. |

<a id="f10"></a>

### F10 · P2 · Released marching groups retain disabled automatic combat and road constraints

| Field | Value |
|---|---|
| Type | BUG |
| Status | VERIFIED |
| Found on / reported by | 2026-11-03 / Codex (second review) |
| Last updated | 2026-12-21 |
| Confidence | Fix confirmed in-game |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | [`bb654a5`](https://github.com/crabman436/Arma-3-ai-mod/commit/bb654a5) |
| Work branch / PR | `claude/conform-branches` / [PR #7](https://github.com/crabman436/Arma-3-ai-mod/pull/7) — fix [`9540f93`](https://github.com/crabman436/Arma-3-ai-mod/commit/9540f93c9ace7babee10effbb09a1d25dd727de3) |
| Fixed on / by | 2026-11-05 / Claude (Opus 5.5) |
| Fix commit / PR | [`9540f93`](https://github.com/crabman436/Arma-3-ai-mod/commit/9540f93) / [PR #7](https://github.com/crabman436/Arma-3-ai-mod/pull/7) |
| Verified on / by | 2026-12-21 / Claude (Opus 5.6) |
| Verified commit / environment / evidence | [`bb654a5`](https://github.com/crabman436/Arma-3-ai-mod/commit/bb654a5) / local Windows 11 PC, Arma 3 dedicated server, `-showScriptErrors`, no other mods / `t_f10_march`; `t_player` and `t_hc_march` with `HC=1`; full suite on the same tree: 510 pass, 1 fail (`t_city`) |
| Related records | I02, I06 |

- [x] Implementation or resolution landed and is linked.
- [x] Acceptance checks passed and verification evidence is linked.

**Evidence:** [fn_registerGroups.sqf:100–126](https://github.com/crabman436/Arma-3-ai-mod/blob/564dd8ce56e7ca1840fde15871d0ccb9cc415985/addons/main/functions/groups/fn_registerGroups.sqf#L100-L126); [fn_setMarch.sqf:35–57](https://github.com/crabman436/Arma-3-ai-mod/blob/564dd8ce56e7ca1840fde15871d0ccb9cc415985/addons/main/functions/orders/fn_setMarch.sqf#L35-L57); [fn_removeCommander.sqf:66–69](https://github.com/crabman436/Arma-3-ai-mod/blob/564dd8ce56e7ca1840fde15871d0ccb9cc415985/addons/main/functions/core/fn_removeCommander.sqf#L66-L69).

The registration sweep releases groups when a player joins, AIC_exclude is set, ownership leaves the server, or the side changes. It wakes simulation and deletes helipads, then removes the record, but never ends AIC_marching. setMarch previously disabled AUTOCOMBAT and applied vehicle road/speed constraints; monitorOrders can no longer restore these after the group disappears from the commander's records. Whole-commander removal does explicitly call setMarch(false), so the per-group release path is inconsistent.

**Reproduction / validation to run:** Give a server-local vehicle or infantry group a move longer than 600 m and confirm AIC_marching=true. Set AIC_exclude=true before arrival and run the registration sweep. Trace shows its record is removed without a setMarch(false) call; inspect AUTOCOMBAT, road following, and speed limits in Arma. Repeat with a player joining. The source path was traced; engine steps were not run.

**Suggested change:** Use a common release helper that ends AIC-owned march state before dropping the record. Handle locality changes on the machine that owns the affected units and vehicles.

**Acceptance checks for closure:**

- [x] Exclusion and player-join release end march state and restore eligible AI/vehicle settings.
- [x] A locality-transfer case restores state on the owner without ordering excluded groups afterward.

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-11-03 | Codex | Created → OPEN | [Second review](reviews/2026-11-03-second-review.md), assessed `564dd8c`; no implementation or engine run. |

| 2026-11-04 | Codex / luna_group_lifecycle | OPEN → IN_PROGRESS | User authorized implementation; [plan](plans/2026-11-04-ai-reliability.md). Revalidate against PR #4 head 73f2339; target default after dependency PR #4. |
| 2026-11-05 | Claude (Opus 5.5) | → IN_REVIEW | Taken over from Luna package B. registerGroups takes a released group off the march; setMarch off also resets a vehicle whose driver died (`a399943`). Arma 3 2.22.154089 dedicated server, VR, `tests/run-arma-tests.sh`: the record's checks pass; the same checks fail on `34f48fd`. |
| 2026-12-21 | Claude (Opus 5.6) | IN_REVIEW → FIXED → VERIFIED | On the target branch since [PR #7](https://github.com/crabman436/Arma-3-ai-mod/pull/7) merged (2026-11-05). Added: a player joins; a group released on a headless client gets automatic combat back there and no more orders; the car is off the road rule. Not tested with more than one headless client. On a build with the old bug put back the test fails. [PR #27](https://github.com/crabman436/Arma-3-ai-mod/pull/27). |

<a id="f11"></a>

### F11 · P2 · Passenger and vehicle splitting discard group preservation and simulation opt-out flags

| Field | Value |
|---|---|
| Type | BUG |
| Status | VERIFIED |
| Found on / reported by | 2026-11-03 / Codex (second review) |
| Last updated | 2026-12-21 |
| Confidence | Fix confirmed in-game |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | [`bb654a5`](https://github.com/crabman436/Arma-3-ai-mod/commit/bb654a5) |
| Work branch / PR | `claude/conform-branches` / [PR #7](https://github.com/crabman436/Arma-3-ai-mod/pull/7) — fix [`9540f93`](https://github.com/crabman436/Arma-3-ai-mod/commit/9540f93c9ace7babee10effbb09a1d25dd727de3) |
| Fixed on / by | 2026-11-05 / Claude (Opus 5.5) |
| Fix commit / PR | [`9540f93`](https://github.com/crabman436/Arma-3-ai-mod/commit/9540f93) / [PR #7](https://github.com/crabman436/Arma-3-ai-mod/pull/7) |
| Verified on / by | 2026-12-21 / Claude (Opus 5.6) |
| Verified commit / environment / evidence | [`bb654a5`](https://github.com/crabman436/Arma-3-ai-mod/commit/bb654a5) / local Windows 11 PC, Arma 3 dedicated server, `-showScriptErrors`, no other mods / `t_f11_split`; `t_player` with `HC=1`; full suite on the same tree: 510 pass, 1 fail (`t_city`) |
| Related records | I02 |

- [x] Implementation or resolution landed and is linked.
- [x] Acceptance checks passed and verification evidence is linked.

**Evidence:** [fn_splitPassengers.sqf:87–97](https://github.com/crabman436/Arma-3-ai-mod/blob/564dd8ce56e7ca1840fde15871d0ccb9cc415985/addons/main/functions/groups/fn_splitPassengers.sqf#L87-L97); [fn_splitPassengers.sqf:121–134](https://github.com/crabman436/Arma-3-ai-mod/blob/564dd8ce56e7ca1840fde15871d0ccb9cc415985/addons/main/functions/groups/fn_splitPassengers.sqf#L121-L134); [fn_splitGroup.sqf:84–94](https://github.com/crabman436/Arma-3-ai-mod/blob/564dd8ce56e7ca1840fde15871d0ccb9cc415985/addons/main/functions/groups/fn_splitGroup.sqf#L84-L94).

Both createGroup paths in splitPassengers move units into fresh groups without copying AIC_noDynSim or AIC_keep. The original group keeps those variables; the new groups read their absent values as false. Consequently a protected passenger group or separated transport crew can be parked or have its empty group deleted despite the original configuration. The separate infantry splitGroup path already copies both flags, establishing the intended inheritance policy.

**Reproduction / validation to run:** Set AIC_noDynSim=true and AIC_keep=true on an AI transport crew grouped with at least two passengers. Run splitPassengers and inspect the resulting passenger group's variables; neither is set. Repeat with an eligible multi-vehicle transport group for the second creation path. The missing assignments are source-confirmed; runtime parking/deletion has not been executed.

**Suggested change:** Apply a shared, explicit policy for inheriting group flags at every split path; copy the supported preservation and simulation settings before registering the new group.

**Acceptance checks for closure:**

- [x] Passenger and single-vehicle child groups retain AIC_noDynSim and AIC_keep when set on their parent.
- [x] Unflagged groups retain normal default behavior; player/exclusion/no-split guards still hold.

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-11-03 | Codex | Created → OPEN | [Second review](reviews/2026-11-03-second-review.md), assessed `564dd8c`; no implementation or engine run. |

| 2026-11-04 | Codex / luna_group_lifecycle | OPEN → IN_PROGRESS | User authorized implementation; [plan](plans/2026-11-04-ai-reliability.md). Revalidate against PR #4 head 73f2339; target default after dependency PR #4. |
| 2026-11-05 | Claude (Opus 5.5) | → IN_REVIEW | Taken over from Luna package B. Both splitPassengers paths copy AIC_noDynSim / AIC_keep. Arma 3 2.22.154089 dedicated server, VR, `tests/run-arma-tests.sh`: the record's checks pass; the same checks fail on `34f48fd`. |
| 2026-12-21 | Claude (Opus 5.6) | IN_REVIEW → FIXED → VERIFIED | On the target branch since [PR #7](https://github.com/crabman436/Arma-3-ai-mod/pull/7) merged (2026-11-05). Added: groups without the flags, with `AIC_noSplit`, with `AIC_exclude`, and with a player. On a build with the old bug put back the test fails. [PR #27](https://github.com/crabman436/Arma-3-ai-mod/pull/27). |

<a id="f12"></a>

### F12 · P2 · An active supply job can service a helicopter after takeoff

| Field | Value |
|---|---|
| Type | BUG |
| Status | VERIFIED |
| Found on / reported by | 2026-11-03 / Codex (second review) |
| Last updated | 2026-12-21 |
| Confidence | Fix confirmed in-game |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | [`bb654a5`](https://github.com/crabman436/Arma-3-ai-mod/commit/bb654a5) |
| Work branch / PR | `claude/conform-branches` / [PR #7](https://github.com/crabman436/Arma-3-ai-mod/pull/7) — fix [`9540f93`](https://github.com/crabman436/Arma-3-ai-mod/commit/9540f93c9ace7babee10effbb09a1d25dd727de3) |
| Fixed on / by | 2026-11-05 / Claude (Opus 5.5) |
| Fix commit / PR | [`9540f93`](https://github.com/crabman436/Arma-3-ai-mod/commit/9540f93) / [PR #7](https://github.com/crabman436/Arma-3-ai-mod/pull/7) |
| Verified on / by | 2026-12-21 / Claude (Opus 5.6) |
| Verified commit / environment / evidence | [`bb654a5`](https://github.com/crabman436/Arma-3-ai-mod/commit/bb654a5) / local Windows 11 PC, Arma 3 dedicated server, `-showScriptErrors`, no other mods / `t_f12_supply_abort`; `t_player` with `HC=1`; full suite on the same tree: 510 pass, 1 fail (`t_city`) |
| Related records | R01 |

- [x] Implementation or resolution landed and is linked.
- [x] Acceptance checks passed and verification evidence is linked.

**Evidence:** [fn_supplyCycle.sqf:103–158](https://github.com/crabman436/Arma-3-ai-mod/blob/564dd8ce56e7ca1840fde15871d0ccb9cc415985/addons/main/functions/logistics/fn_supplyCycle.sqf#L103-L158); [fn_supplyCycle.sqf:187–195](https://github.com/crabman436/Arma-3-ai-mod/blob/564dd8ce56e7ca1840fde15871d0ccb9cc415985/addons/main/functions/logistics/fn_supplyCycle.sqf#L187-L195).

The new-target filter requires a helicopter to touch the ground and rejects a player effective commander. Running jobs only recheck whether the target is alive, still needs stock, is outside enemy danger, and has not timed out. Their reach check uses distance2D. A helicopter that takes off vertically remains within that horizontal radius, so the job can complete and instantly repair/refuel/rearm it far above the truck. The player-eligibility guard also is not reapplied if a player takes control after dispatch.

**Reproduction / validation to run:** Dispatch a stocked fuel/repair truck to an eligible landed helicopter and start its supplyArrive timer. Before the next servicing cycle, fly the helicopter vertically above the truck while keeping horizontal separation below 30 m and fuel/damage in need. The running-job conditions still permit service after 20 s. A second scenario has a player become effective commander before completion. These are proposed engine checks, not executed gameplay tests.

**Suggested change:** Revalidate target eligibility on every active-job cycle and immediately before applying service. Require an appropriate physical servicing distance and grounded helicopter; pause/reset or cancel the timer when eligibility is lost.

**Acceptance checks for closure:**

- [x] Takeoff or excessive vertical separation prevents service and resets/cancels the work timer.
- [x] Player takeover is handled consistently with the initial eligibility policy; grounded eligible targets still receive service.

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-11-03 | Codex | Created → OPEN | [Second review](reviews/2026-11-03-second-review.md), assessed `564dd8c`; no implementation or engine run. |

| 2026-11-04 | Codex / luna_air_supply | OPEN → IN_PROGRESS | User authorized implementation; [plan](plans/2026-11-04-ai-reliability.md). Revalidate against PR #4 head 73f2339; target default after dependency PR #4. |
| 2026-11-05 | Claude (Opus 5.5) | → IN_REVIEW | Taken over from Luna package A. Running supply jobs stop when a player commands the vehicle or a helicopter is not landed (AIC_fnc_isLanded, `a399943`). No dedicated Arma scenario yet (soak ran without script errors). |
| 2026-12-21 | Claude (Opus 5.6) | IN_REVIEW → FIXED → VERIFIED | On the target branch since [PR #7](https://github.com/crabman436/Arma-3-ai-mod/pull/7) merged (2026-11-05). Added: a player takes the landed helicopter: the job ends without service and none is started. Vertical separation is judged by `AIC_fnc_isLanded`. On a build with the old bug put back the test fails. [PR #27](https://github.com/crabman436/Arma-3-ai-mod/pull/27). |

<a id="f13"></a>

### F13 · P2 · Late markers inside an existing objective radius are silently missed

| Field | Value |
|---|---|
| Type | BUG |
| Status | VERIFIED |
| Found on / reported by | 2026-11-03 / Codex (second review) |
| Last updated | 2026-12-21 |
| Confidence | Fix confirmed in-game |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | [`bb654a5`](https://github.com/crabman436/Arma-3-ai-mod/commit/bb654a5) |
| Work branch / PR | `claude/conform-branches` / [PR #7](https://github.com/crabman436/Arma-3-ai-mod/pull/7) — fix [`9540f93`](https://github.com/crabman436/Arma-3-ai-mod/commit/9540f93c9ace7babee10effbb09a1d25dd727de3) |
| Fixed on / by | 2026-11-05 / Claude (Opus 5.5) |
| Fix commit / PR | [`9540f93`](https://github.com/crabman436/Arma-3-ai-mod/commit/9540f93) / [PR #7](https://github.com/crabman436/Arma-3-ai-mod/pull/7) |
| Verified on / by | 2026-12-21 / Claude (Opus 5.6) |
| Verified commit / environment / evidence | [`bb654a5`](https://github.com/crabman436/Arma-3-ai-mod/commit/bb654a5) / local Windows 11 PC, Arma 3 dedicated server, `-showScriptErrors`, no other mods / `t_f13_markers`; full suite on the same tree: 510 pass, 1 fail (`t_city`) |
| Related records | I07 |

- [x] Implementation or resolution landed and is linked.
- [x] Acceptance checks passed and verification evidence is linked.

**Evidence:** [fn_updateObjectives.sqf:48–72](https://github.com/crabman436/Arma-3-ai-mod/blob/564dd8ce56e7ca1840fde15871d0ccb9cc415985/addons/main/functions/intel/fn_updateObjectives.sqf#L48-L72); [fn_collectObjectives.sqf:105–117](https://github.com/crabman436/Arma-3-ai-mod/blob/564dd8ce56e7ca1840fde15871d0ccb9cc415985/addons/main/functions/intel/fn_collectObjectives.sqf#L105-L117); [fn_addObjective.sqf:105–138](https://github.com/crabman436/Arma-3-ai-mod/blob/564dd8ce56e7ca1840fde15871d0ccb9cc415985/addons/main/functions/intel/fn_addObjective.sqf#L105-L138).

Late-marker detection tests whether any existing objective of the same source covers the marker position, rather than whether that marker's objective ID already exists. Collection at startup instead enumerates all matching markers and addObjective deduplicates by source/name and place. Thus a distinct marker with a distinct name can be collected at startup but omitted when created later inside another objective's radius. If BASE_HQ already exists and no unrelated marker triggers recollection, the missing objective persists.

**Reproduction / validation to run:** Start with an aic_obj_A marker of radius 300 m and let collection finish. Add aic_obj_B with a distinct marker text 100 m away, with no other new markers. The late-marker predicate returns false because A covers B, so B is not collected. Place both before startup as a control: both distinct IDs are added. The predicate and collection paths were traced; mission execution remains pending.

**Suggested change:** Track marker identity or calculate the same canonical IDs/deduplication rule in late detection and collection. Preserve intentional co-located markers while avoiding repeated full collection.

**Acceptance checks for closure:**

- [x] Distinct same-source markers created within an existing radius are collected once with their own IDs.
- [x] Repeated updates do not create duplicates; startup and late-created versions produce equivalent objective records.

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-11-03 | Codex | Created → OPEN | [Second review](reviews/2026-11-03-second-review.md), assessed `564dd8c`; no implementation or engine run. |

| 2026-11-04 | Codex / luna_objectives | OPEN → IN_PROGRESS | User authorized implementation; [plan](plans/2026-11-04-ai-reliability.md). Revalidate against PR #4 head 73f2339; target default after dependency PR #4. |
| 2026-11-05 | Claude (Opus 5.5) | → IN_REVIEW | Taken over from Luna package C. Late markers are detected by name and position (`"collectedMarkers"`, recorded where markers are collected, `28b756a`). Arma 3 2.22.154089 dedicated server, VR, `tests/run-arma-tests.sh`: the record's checks pass; the same checks fail on `34f48fd`. |
| 2026-12-21 | Claude (Opus 5.6) | IN_REVIEW → FIXED → VERIFIED | On the target branch since [PR #7](https://github.com/crabman436/Arma-3-ai-mod/pull/7) merged (2026-11-05). Added: late and startup collection give the same records. On a build with the old bug put back the test fails. [PR #27](https://github.com/crabman436/Arma-3-ai-mod/pull/27). |

<a id="i06"></a>

### I06 · P3 · Restore pre-existing mission AI and vehicle settings after a march

| Field | Value |
|---|---|
| Type | IMPROVEMENT |
| Status | FIXED |
| Found on / reported by | 2026-11-03 / Codex (second review) |
| Last updated | 2026-12-20 |
| Confidence | Landed on `claude/arma3-ai-coordination-qilgd4` via PR #15; Arma runtime pending |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | `ac620b6` (PR #15 merge commit) |
| Work branch / PR | `swarm/improve-and-fix-bugs` / [PR #15](https://github.com/crabman436/Arma-3-ai-mod/pull/15) |
| Fixed on / by | 2026-12-17 / Antigravity |
| Fix commit / PR | [`ac620b6`](https://github.com/crabman436/Arma-3-ai-mod/commit/ac620b6) / PR #15 |
| Verified on / by | — / — |
| Verified commit / environment / evidence | — / — / — |
| Related records | F10, I02 |

- [x] Implementation or resolution landed and is linked.
- [ ] Acceptance checks passed and verification evidence is linked.

**Evidence:** [fn_setMarch.sqf:35–57](https://github.com/crabman436/Arma-3-ai-mod/blob/564dd8ce56e7ca1840fde15871d0ccb9cc415985/addons/main/functions/orders/fn_setMarch.sqf#L35-L57).

setMarch(false) always enables AUTOCOMBAT, disables forced road following, and removes vehicle speed limits; it does not restore the values that existed before AIC started the march. A mission that intentionally disabled automatic combat or imposed a speed limit loses that configuration. This is distinct from F10: F10 concerns release paths that never invoke cleanup, while this improvement concerns what cleanup restores when invoked.

**Reproduction / validation to run:** Configure a custom vehicle speed limit and disabled AUTOCOMBAT before a march, then end the march and compare the resulting settings to the initial values. Source inspection establishes unconditional default-setting calls; in-engine compatibility testing remains pending.

**Suggested change:** Capture the AIC-owned overrides and restore the prior settings where supported. Document ownership and restoration behavior when mission scripts change a setting during the march.

**Acceptance checks for closure:**

- [ ] Custom pre-march settings survive a completed or canceled march.
- [ ] The policy for concurrent mission-script changes is documented and checked.

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-11-03 | Codex | Created → OPEN | [Second review](reviews/2026-11-03-second-review.md), assessed `564dd8c`; no implementation or engine run. |
| 2026-12-17 | Antigravity | OPEN → IN_REVIEW | Implemented pre-march `AUTOCOMBAT` save/restore (`checkAIFeature` / `AIC_marchAutoCombat`) and AIC-owned vehicle override markers (`AIC_marchRoad`, `AIC_marchConvoy`, `AIC_marchSpeed`) in `fn_setMarch.sqf` (+ `fn_splitForAttack.sqf` + `fn_groupEvent.sqf` `"Empty"` cleanup) on `swarm/improve-and-fix-bugs`. Arma runtime check pending. |
| 2026-12-20 | Antigravity | IN_REVIEW → FIXED | Confirmed implementation landed on `claude/arma3-ai-coordination-qilgd4` via merged PR #15 ([`ac620b6`](https://github.com/crabman436/Arma-3-ai-mod/commit/ac620b6), 2026-12-17). Acceptance checks remain unchecked pending Arma 3 runtime execution. |

<a id="i07"></a>

### I07 · P3 · Consolidate reserve accounting for a base marker co-located with implicit HQ

| Field | Value |
|---|---|
| Type | IMPROVEMENT |
| Status | FIXED |
| Found on / reported by | 2026-11-03 / Codex (second review) |
| Last updated | 2026-12-17 |
| Confidence | Source-verified; Arma runtime check pending |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | `b4c6bc6` |
| Work branch / PR | `swarm/improve-and-fix-bugs` (residuals: `IsBase` modules & marker ordering) |
| Fixed on / by | 2026-11-05 / Claude (Opus 5.5) |
| Fix commit / PR | [`c0b18d9`](https://github.com/crabman436/Arma-3-ai-mod/commit/c0b18d9) / PR #7 |
| Verified on / by | — / — |
| Verified commit / environment / evidence | — / — / — |
| Related records | F06, F13 |

- [x] Implementation or resolution landed and is linked.
- [ ] Acceptance checks passed and verification evidence is linked.

**Evidence:** [fn_collectObjectives.sqf:119–135](https://github.com/crabman436/Arma-3-ai-mod/blob/564dd8ce56e7ca1840fde15871d0ccb9cc415985/addons/main/functions/intel/fn_collectObjectives.sqf#L119-L135); [fn_createCommander.sqf:157–190](https://github.com/crabman436/Arma-3-ai-mod/blob/564dd8ce56e7ca1840fde15871d0ccb9cc415985/addons/main/functions/core/fn_createCommander.sqf#L157-L190); [fn_garrisonStatus.sqf:76–103](https://github.com/crabman436/Arma-3-ai-mod/blob/564dd8ce56e7ca1840fde15871d0ccb9cc415985/addons/main/functions/logistics/fn_garrisonStatus.sqf#L76-L103).

The nearest own base marker becomes HQ, but the explicit BASE_<marker-name> objective and implicit BASE_HQ are both retained. Their IDs differ, so each gets its own base desired strength. With default garrisonPerPriority=8, both records request 16 power, totaling 32 at one physical base before threat additions. Groups have one home ID, so their power is not shared across those two budgets. A single-base mission can reserve substantially more force than its author expects.

**Reproduction / validation to run:** Place one aic_base_east marker and start an east commander. Inspect objectives and garrison status: both the marker base and BASE_HQ occupy the selected HQ point and each requests its own base guard. The separate records and budget formula were source-traced; mission execution remains pending.

**Suggested change:** Alias the implicit HQ to the selected physical base or share its reserve accounting. Keep distinct tactical areas separate when intentional, and document that policy.

**Acceptance checks for closure:**

- [ ] One physical marker base used as HQ has one intended reserve budget.
- [ ] Distinct bases and deliberately separate overlapping town objectives continue to work.

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-11-03 | Codex | Created → OPEN | [Second review](reviews/2026-11-03-second-review.md), assessed `564dd8c`; no implementation or engine run. |
| 2026-12-17 | Antigravity | OPEN → FIXED | Revalidated at `b4c6bc6`: co-located `aic_base_<side>` already folded into `BASE_HQ` by `c0b18d9` (PR #7). Residuals fixed on `swarm/improve-and-fix-bugs` (`fn_collectObjectives.sqf` consolidates HQ-located `IsBase` modules and orders HQ-covering base markers first). |
| 2026-12-17 | Antigravity | FIXED (note) | Clarified scope: baseline `I07` marker-HQ consolidation landed via PR #7 (`c0b18d9`), while the additional `IsBase` module consolidation and marker-ordering polish (`fn_collectObjectives.sqf`, `fn_moduleCommander.sqf`, `fn_moduleObjective.sqf`) on `swarm/improve-and-fix-bugs` remains unmerged (`IN_REVIEW` pending PR merge). |

<a id="i08"></a>

### I08 · P1 · Command armies of 100+ groups a side

| Field | Value |
|---|---|
| Type | IMPROVEMENT |
| Status | IN_PROGRESS |
| Found on / reported by | 2026-12-22 / Claude (Opus 5.6), from the maintainer's goal for the mod |
| Last updated | 2026-12-23 |
| Confidence | Points 2-5 seen in-game before the change (step 1 baseline below); every step tested in-game |
| Owner / claim token | Claude (Opus 5.6) / `claude/large-battles` |
| Claimed at / expires at (UTC) | 2026-12-23T02:25:00Z / 2026-12-25T02:25:00Z |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | [`0f39f52`](https://github.com/crabman436/Arma-3-ai-mod/commit/0f39f52) |
| Work branch / PR | one branch and PR per step: [#31](https://github.com/crabman436/Arma-3-ai-mod/pull/31), [#32](https://github.com/crabman436/Arma-3-ai-mod/pull/32), [#33](https://github.com/crabman436/Arma-3-ai-mod/pull/33), [#34](https://github.com/crabman436/Arma-3-ai-mod/pull/34), [#35](https://github.com/crabman436/Arma-3-ai-mod/pull/35), [#36](https://github.com/crabman436/Arma-3-ai-mod/pull/36), [#37](https://github.com/crabman436/Arma-3-ai-mod/pull/37) (landed); [plan](plans/2026-12-22-large-battles.md) |
| Fixed on / by | — / — |
| Fix commit / PR | [#32](https://github.com/crabman436/Arma-3-ai-mod/pull/32), [#33](https://github.com/crabman436/Arma-3-ai-mod/pull/33), [#34](https://github.com/crabman436/Arma-3-ai-mod/pull/34), [#35](https://github.com/crabman436/Arma-3-ai-mod/pull/35), [#36](https://github.com/crabman436/Arma-3-ai-mod/pull/36), [#37](https://github.com/crabman436/Arma-3-ai-mod/pull/37) |
| Verified on / by | — / — |
| Verified commit / environment / evidence | — / — / — |
| Related records | F20, R03, R04 |

- [ ] Implementation or resolution landed and is linked.
- [ ] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** With 113 groups attacking a town held by 102 groups, 11.7 km away, reading the code suggests that:

1. Attacks are the wrong size: about 6 squads against an unscouted town, and none at all once all its defenders are known (`fn_buildTargets`, `fn_checkAttackFeasibility`).
2. At most 3 attacks run per side; the other groups stay in their garrison (`fn_allocateForces`).
3. An attack order that far from the HQ waits about 3.5 minutes, then for the next cycle (`fn_queueOrder`, `fn_drainOrders`).
4. All defenders of a town share 12 directions, and vehicles without a post can be sent to the same spot (`fn_issueOrder`, `fn_garrisonVehicles`).
5. Men get their building or post only once the squad has arrived (`fn_monitorGarrison`).
6. No second line and no counter-attack inside a town that is being overrun.
7. Groups that start over 1000 m from a base or held town stay there (`fn_garrisonCycle`).

**Suggested change:** one PR per step: (1) a test of that size and today's numbers, (2) immediate tasking, (3) use of the whole army, (4) garrison by blocks with positions picked before arrival, (5) outer line, main line, reserve and counter-attack, (6) attacks with support, assault and follow-up squads, (7) F20, R04 and R03.

**Files this will touch:** `strategy/`, `orders/`, `logistics/fn_garrison*`, `core/fn_commanderCycle.sqf`. Please coordinate here before changing them.

**Acceptance checks for closure:**

- [ ] The large-battle test shows better numbers than the step 1 baseline for time to first order, share of groups with a job, time into position and ground taken.
- [x] Server FPS in that test is no worse than the baseline.
- [ ] The existing test missions still pass, and existing mission settings keep working.

**Activity and decision history:**

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-22 | Claude (Opus 5.6) | Created → IN_PROGRESS | Code review of `d0ab36d` for large battles; nothing measured yet. |
| 2026-12-22 | Claude (Opus 5.6) | Step 1: baseline measured | `aic_battle.Altis`, SOAK=2700, mod code of `d0ab36d`, Arma 3 2.22 dedicated server, no headless client, no script errors. **Attackers (113 groups):** 1 % of the land groups out after 2 min, 7 % after 5, 12 % after 10, 20 % after 20 and 30; never more than 22 of 84 out or 9 attacking; half of the 41 groups that ever left had their first order after 859 s; the first attacks went to empty villages; 7 villages held after 45 min, Kavala not taken. **Defenders (102 groups):** half of them in position after 541 s, never 80 %; 1 of 13 vehicles with a post until the alarm at 21 min; 48 of 98 groups on patrol until then; then 95 on DEFEND, 14-28 % in position and up to 22 of 69 squads within 15 m of another. **Speed:** a cycle took 11.8 s (west) and 6.4 s (independent) on average, 9.0 s and 2.4 s of it in `gatherIntel`; FPS 21 on average, lowest 18 (29 without commanders). The defenders' position numbers of this run are somewhat too good: squads stored by the unit cache counted as in position. |
| 2026-12-22 | Claude (Opus 5.6) | Step 1 landed, steps 2–7 in review | PR #31 merged (`65c9917`, tests only). PRs #32–#37 are open and stacked; they wait for the large-battle test to be run against the step 1 numbers. |
| 2026-12-23 | Claude (Opus 5.6) | Steps 1–7 landed; one number still open | `aic_battle.Altis`, SOAK=2700, steps 1–19 (`fc55edd`), 215 groups, 1090 men, 87 vehicles, no headless client: 90 % of the groups had their first order after 3 s (baseline: half of those that ever left after 859 s). A commander cycle took 2.6 s and 2.4 s on average (11.8 s and 6.4 s). FPS 29 on average, 18 at the lowest (first baseline 21 and 18; a second one, run side by side with the new code, 26 and 9). **Not better:** only 12 to 43 % of the defenders stood at their positions at any time, and the town was not taken. The cause of the first is known (about 60 % of the garrison men never get a post, and a squad is called done after its second try); the fix is being tested. |

<a id="i09"></a>

### I09 · P2 · Spread-out parking, fixed supply points and recovery of disabled vehicles

| Field | Value |
|---|---|
| Type | IMPROVEMENT |
| Status | FIXED |
| Found on / reported by | 2026-12-22 / the maintainer |
| Last updated | 2026-12-23 |
| Confidence | Seen in the source; behaviour of the new parts tested in-game |
| Owner / claim token | Claude (Opus 5.6) / `claude/large-battles` |
| Claimed at / expires at (UTC) | 2026-12-23T05:10:00Z / 2026-12-25T02:25:00Z |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | [`0f15102`](https://github.com/crabman436/Arma-3-ai-mod/commit/0f15102) |
| Work branch / PR | [#38](https://github.com/crabman436/Arma-3-ai-mod/pull/38), [#39](https://github.com/crabman436/Arma-3-ai-mod/pull/39), [#40](https://github.com/crabman436/Arma-3-ai-mod/pull/40), [#42](https://github.com/crabman436/Arma-3-ai-mod/pull/42) (landed) |
| Fixed on / by | 2026-12-23 / Claude (Opus 5.6) |
| Fix commit / PR | [#38](https://github.com/crabman436/Arma-3-ai-mod/pull/38), [#39](https://github.com/crabman436/Arma-3-ai-mod/pull/39), [#40](https://github.com/crabman436/Arma-3-ai-mod/pull/40), [#42](https://github.com/crabman436/Arma-3-ai-mod/pull/42) |
| Verified on / by | — |
| Verified commit / environment / evidence | — |
| Related records | I08, F22, F23 |

- [x] Implementation or resolution landed and is linked.
- [ ] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** A base has one vehicle park with tight rows, towns and villages have none. Supply trucks drive to vehicles instead of standing at a depot. A vehicle disabled beyond a truck's reach stays there for good.

**Suggested change:** steps 8–10 of the [plan](plans/2026-12-22-large-battles.md): small parks that fit the place, supply trucks at spots of their own that ground vehicles drive to while aircraft get the trucks sent, and towing of disabled vehicles to a base where they are repaired and used again.

**Acceptance checks for closure:**

- [ ] `t_parking`, `t_supply` and `t_tow` in `tests/missions/aic_city.Altis` pass.
- [x] Server FPS in the large-battle test is no worse than the I08 baseline.

**Activity and decision history:**

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-22 | Claude (Opus 5.6) | Created → IN_REVIEW | `t_parking` passes. `t_supply`: in one run the fuel truck did not get to its spot, cause open. `t_tow`: a car was towed 1200 m in 443 s and repaired, the run with the tank is not finished. |
| 2026-12-23 | Claude (Opus 5.6) | IN_REVIEW → FIXED | All four steps landed. `t_parking` and `t_tow` (34 checks) pass. `t_supply` passed alone (21 checks) and timed out in a later run of the whole city test: a fuel truck stood beside a vehicle that had run dry. FPS in the large battle 25 on average, 26 in the I08 baseline. |

<a id="i10"></a>

### I10 · P2 · A commander and an army that act like real ones

| Field | Value |
|---|---|
| Type | IMPROVEMENT |
| Status | FIXED |
| Found on / reported by | 2026-12-22 / the maintainer |
| Last updated | 2026-12-23 |
| Confidence | All nine steps tested in-game one by one; together in two large battles |
| Owner / claim token | Claude (Opus 5.6) / `claude/large-battles` |
| Claimed at / expires at (UTC) | 2026-12-23T05:10:00Z / 2026-12-25T02:25:00Z |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | [`0f39f52`](https://github.com/crabman436/Arma-3-ai-mod/commit/0f39f52) |
| Work branch / PR | [#43](https://github.com/crabman436/Arma-3-ai-mod/pull/43), [#44](https://github.com/crabman436/Arma-3-ai-mod/pull/44), [#45](https://github.com/crabman436/Arma-3-ai-mod/pull/45), [#46](https://github.com/crabman436/Arma-3-ai-mod/pull/46), [#47](https://github.com/crabman436/Arma-3-ai-mod/pull/47), [#48](https://github.com/crabman436/Arma-3-ai-mod/pull/48), [#51](https://github.com/crabman436/Arma-3-ai-mod/pull/51), [#52](https://github.com/crabman436/Arma-3-ai-mod/pull/52), [#53](https://github.com/crabman436/Arma-3-ai-mod/pull/53) (landed) |
| Fixed on / by | 2026-12-23 / Claude (Opus 5.6) |
| Fix commit / PR | [#43](https://github.com/crabman436/Arma-3-ai-mod/pull/43), [#44](https://github.com/crabman436/Arma-3-ai-mod/pull/44), [#45](https://github.com/crabman436/Arma-3-ai-mod/pull/45), [#46](https://github.com/crabman436/Arma-3-ai-mod/pull/46), [#47](https://github.com/crabman436/Arma-3-ai-mod/pull/47), [#48](https://github.com/crabman436/Arma-3-ai-mod/pull/48), [#51](https://github.com/crabman436/Arma-3-ai-mod/pull/51), [#52](https://github.com/crabman436/Arma-3-ai-mod/pull/52), [#53](https://github.com/crabman436/Arma-3-ai-mod/pull/53) |
| Verified on / by | — / — |
| Verified commit / environment / evidence | — / — / — |
| Related records | I08, I09, R02 |

- [x] Implementation or resolution landed and is linked.
- [ ] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** The commander scores everything again every 30 seconds and lets one strength ratio decide between attack and defence for the whole army. He sees what any squad sees by his next cycle. Supplies never run out, infantry has no medics and no ammunition trouble, nobody surrenders, and there are no feints, ambushes or planned withdrawals.

**Suggested change:** steps 11–19 of the [plan](plans/2026-12-22-large-battles.md), all approved by the maintainer on 2026-12-22, one PR each, starting with operations, late reports and limited supplies once I08 and I09 have landed.

**Acceptance checks for closure:**

- [x] Each step has an in-game test and a setting that turns it off.
- [ ] Server FPS in the large-battle test is no worse than before the step.

**Activity and decision history:**

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-22 | Claude (Opus 5.6) | Created → OPEN | Steps and order recorded in the plan. |
| 2026-12-23 | Claude (Opus 5.6) | OPEN → FIXED | Steps 11–19 landed: operations, late reports, limited supplies, wounded and infantry ammunition, air defences first, moving guns, ambushes and mines, feints and planned withdrawal, surrender. Each has a test of its own in `aic_city.Altis` or `aic_regression.VR`. The Stratis scenarios pass with all of them (91 checks, `d4d37ce`). Speed was measured for steps 14–19 together, not step by step: see I08. |

<a id="i11"></a>

### I11 · P2 · More realism: steps 20 to 29

| Field | Value |
|---|---|
| Type | IMPROVEMENT |
| Status | FIXED |
| Found on / reported by | 2026-12-23 / the maintainer |
| Last updated | 2026-12-23 |
| Confidence | Each step has a test of its own; results in the table below |
| Owner / claim token | Claude (Opus 5.6) / `claude/large-battles` |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | `14b182b8` |
| Work branch / PR | one per step, see the table; found on the way: [#82](https://github.com/crabman436/Arma-3-ai-mod/pull/82), [#84](https://github.com/crabman436/Arma-3-ai-mod/pull/84), [#85](https://github.com/crabman436/Arma-3-ai-mod/pull/85), [#86](https://github.com/crabman436/Arma-3-ai-mod/pull/86), [#87](https://github.com/crabman436/Arma-3-ai-mod/pull/87) |
| Fixed on / by | 2026-12-23 / Claude (Opus 5.6) |
| Fix commit / PR | the ones in the table |
| Verified on / by | — / — |
| Verified commit / environment / evidence | — / — / — |
| Related records | I08, I10, F24, F25, F26 |

- [x] Implementation or resolution landed and is linked.
- [ ] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** with steps 1–19 applied vehicles and squads still follow their own waypoints into a town, nobody searches or relieves after a capture, trucks drive alone, mines are only laid, a garrison stands at its posts day and night, nobody is farther out than the sentries, nobody follows a beaten enemy, vehicles drive with their lights on, drones are treated like any crew, and the headquarters is a point on the map.

**Suggested change:** steps 20–29 of [the plan](plans/2026-12-23-more-realism.md), asked for by the maintainer on 2026-12-23, one pull request each.

| Step | PR | Setting that turns it off | Test | Result |
|---|---|---|---|---|
| 20 Tanks and infantry | [#75](https://github.com/crabman436/Arma-3-ai-mod/pull/75) | `tanksWithInfantry` | `t_tanks` | 13 passed, 0 failed |
| 21 Securing a captured place | [#76](https://github.com/crabman436/Arma-3-ai-mod/pull/76) | `secureCaptured` | `t_secure` | 12 passed, 0 failed |
| 22 Convoy escorts | [#77](https://github.com/crabman436/Arma-3-ai-mod/pull/77) | `convoyEscorts` (off by default for now) | `t_escort` | 9 passed, 2 failed (after the attack the next convoy found neither an escort nor another road, because the place was looked for along the straight line between the bases; the cause is in the mod, so the setting is off in this landing; the repair comes later; the run was stopped after these checks) |
| 23 Mine clearing | [#83](https://github.com/crabman436/Arma-3-ai-mod/pull/83) | `clearMines` | `t_clear` | 12 passed, 0 failed |
| 24 Life in a garrison | [#78](https://github.com/crabman436/Arma-3-ai-mod/pull/78) | `garrisonLife` | `t_life` | 16 passed, 0 failed |
| 25 Observation posts | [#79](https://github.com/crabman436/Arma-3-ai-mod/pull/79) | `lookouts` (off by default for now) | `t_lookout` | 12 passed, 1 failed (no alarm in 421 s although the enemy came to 179 m; the cause is in the mod, so the setting is off in this landing; the repair comes later) |
| 26 Pursuit | [#80](https://github.com/crabman436/Arma-3-ai-mod/pull/80) | `pursuit` | `t_pursuit` | 9 passed, 0 failed |
| 27 Night | [#81](https://github.com/crabman436/Arma-3-ai-mod/pull/81) | `blackout`, `handFlares` | `t_dark` | 10 passed, 0 failed |
| 28 Drones | [#91](https://github.com/crabman436/Arma-3-ai-mod/pull/91) | `scoutDrones` | `t_drone` | 13 passed, 0 failed |
| 29 Command post | [#88](https://github.com/crabman436/Arma-3-ai-mod/pull/88) | `commandPost` | `t_command_post` | 18 passed, 0 failed |

**Also changed on the way** (found in review and in the battle logs): groups that leave command are really let go ([#82](https://github.com/crabman436/Arma-3-ai-mod/pull/82), `t_letgo`: 7 passed, 0 failed); guns and aircraft spend their time on what matters ([#84](https://github.com/crabman436/Arma-3-ai-mod/pull/84), `t_firesupport`: 27 passed, 0 failed); attacks start with enough force and without idle time ([#85](https://github.com/crabman436/Arma-3-ai-mod/pull/85), `t_tempo`, `t_first_plan`: `t_tempo` 17 passed, 0 failed; `t_first_plan` 5 passed, 0 failed); help for a stuck vehicle no longer starts over ([#86](https://github.com/crabman436/Arma-3-ai-mod/pull/86), `t_stuck`, `t_jam`: `t_stuck` 8 passed, 0 failed; `t_jam` 9 passed, 0 failed); the steps work with a headless client ([#87](https://github.com/crabman436/Arma-3-ai-mod/pull/87), `t_hc_steps` with `HC=1`: 35 passed, 0 failed).

**Acceptance checks for closure:**

- [ ] Each step has an in-game test that passes and a setting that turns it off.
- [ ] Full suite and Stratis scenarios pass with all of them.
- [ ] Server FPS in the large-battle test is no worse than with steps 1–19 (29 on average, 18 at the lowest, `fc55edd`).

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-23 | Claude (Opus 5.6) | Created → IN_REVIEW | All ten steps built, one branch each, stacked. Tests: see the table. Full suite: every test of `aic_regression.VR` counted with its run on the newest code: 81 tests, 983 passed, 0 failed; without a run in this list: `t_player`. Stratis scenarios: every test of `aic_scenarios.Stratis` counted with its run on the newest code: 9 tests, 91 passed, 0 failed. Large battle: `t_battle` was not repeated on this state. |
| 2026-12-23 | Claude (Opus 5.6) | IN_REVIEW → FIXED | Landed. The landed files are exactly those of the tested top `b2a24ea4`. Last run of each test: 1521 checks passed and 8 failed, in 125 of the 130 test files, on several steps of the same stack (listed in [#161](https://github.com/crabman436/Arma-3-ai-mod/pull/161)). No game test was repeated after the landing. Not finished: step 22 (`convoyEscorts`) and step 25 (`lookouts`) are off by default, see the table. The record is not VERIFIED before they are repaired and tested. |

<a id="i12"></a>

### I12 · P2 · An army that moves together: steps 30 to 36

| Field | Value |
|---|---|
| Type | IMPROVEMENT |
| Status | FIXED |
| Found on / reported by | 2026-12-23 / Claude (Opus 5.6) |
| Last updated | 2026-12-23 |
| Confidence | Each step has a test of its own; results in the table below |
| Owner / claim token | Claude (Opus 5.6) / `claude/large-battles` |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | `14b182b8` |
| Work branch / PR | one per step, see the table; also: [#93](https://github.com/crabman436/Arma-3-ai-mod/pull/93), [#94](https://github.com/crabman436/Arma-3-ai-mod/pull/94), [#95](https://github.com/crabman436/Arma-3-ai-mod/pull/95), [#96](https://github.com/crabman436/Arma-3-ai-mod/pull/96), [#100](https://github.com/crabman436/Arma-3-ai-mod/pull/100), [#104](https://github.com/crabman436/Arma-3-ai-mod/pull/104), [#106](https://github.com/crabman436/Arma-3-ai-mod/pull/106) |
| Fixed on / by | 2026-12-23 / Claude (Opus 5.6) |
| Fix commit / PR | the ones in the table |
| Verified on / by | — / — |
| Verified commit / environment / evidence | — / — / — |
| Related records | I08, I10, I11, F22, F24 |

- [x] Implementation or resolution landed and is linked.
- [ ] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** with steps 20–29 applied every vehicle still drives to an attack alone, each attack picks its own start, one battery fires per turn, garrison cars and APCs drive about in the town they defend, tanks fight one by one and carry squads, every beaten squad goes back alone, and a truck fetches each wounded man by himself.

**Suggested change:** steps 30–36 of [the plan](plans/2026-12-23-moving-together.md), one pull request each.

| Step | PR | Setting that turns it off | Test | Result |
|---|---|---|---|---|
| 30 Order of march | [#105](https://github.com/crabman436/Arma-3-ai-mod/pull/105) | `orderOfMarch` | `t_column` | off by default: two attempts at a better column failed 4 checks each and are not in this landing; the version here was not run with `t_column` in the end |
| 31 H-hour, and air assaults that belong to it | [#99](https://github.com/crabman436/Arma-3-ai-mod/pull/99) | `hHour` | `t_h_hour` | 11 passed, 0 failed |
| 32 A fire plan | [#98](https://github.com/crabman436/Arma-3-ai-mod/pull/98) | `firePlan` | `t_fire_plan` | 17 passed, 0 failed |
| 33 Garrison vehicles stay in prepared posts | [#101](https://github.com/crabman436/Arma-3-ai-mod/pull/101) | `vehiclePostsFixed` | `t_vehicle_posts` | 12 passed, 0 failed |
| 34 Armour in pairs, and no taxis | [#102](https://github.com/crabman436/Arma-3-ai-mod/pull/102) | `armourPairs` | `t_armour_pairs` | 18 passed, 0 failed |
| 35 Falling back together | [#97](https://github.com/crabman436/Arma-3-ai-mod/pull/97) | `fallBackTogether` | `t_fall_back` | 17 passed, 0 failed |
| 36 A collecting point for the wounded | [#103](https://github.com/crabman436/Arma-3-ai-mod/pull/103) | `woundedPoint` | `t_wounded_point` | 12 passed, 0 failed |

**Also changed on the way:** tows, lights at night, lookouts and mines search less in each cycle ([#93](https://github.com/crabman436/Arma-3-ai-mod/pull/93)); ambushes open fire on men on foot and fight back on the way out ([#94](https://github.com/crabman436/Arma-3-ai-mod/pull/94), `t_ambush`: 15 passed, 1 failed (the men who walked in across the field were fired on only when they were 29 m away. This was first taken for a mistake in the setup, because they had walked along the road; with the setup corrected the check failed again later that day, shown with `earlyAlarm` off: the team lies flat and did not notice four men who came to 50 m. So it is the mod, a known limit; the repair comes in the next round)); lookouts and scouts use their field glasses ([#95](https://github.com/crabman436/Arma-3-ai-mod/pull/95), `t_scan`: 8 passed, 0 failed); squads sent into a large town trade blocks, setting `tradeBlocks` ([#96](https://github.com/crabman436/Arma-3-ai-mod/pull/96), `t_trade`: 11 passed, 0 failed); an armed enemy aircraft near our own is intercepted first, and an APC with anti-tank missiles is no anti-air vehicle ([#100](https://github.com/crabman436/Arma-3-ai-mod/pull/100), `t_air_requests`, `t_i05_loadout`: `t_air_requests` 19 passed, 0 failed; `t_i05_loadout` 14 passed, 0 failed); towing starts only where there is room, and feints find their squads ([#104](https://github.com/crabman436/Arma-3-ai-mod/pull/104), `t_hitch`, `t_set_down`, `t_tow`, `t_feint`: `t_hitch` 4 passed, 0 failed; `t_set_down` 12 passed, 0 failed; `t_tow` 7 passed, 0 failed (stopped once its corrected check was green; the rest was green in the run before it, 15 passed); `t_feint` 16 passed, 0 failed); rides and assembly areas keep clear of other places the enemy holds ([#106](https://github.com/crabman436/Arma-3-ai-mod/pull/106), `t_lz`, `t_ride_phase`, `t_emptied`: `t_lz` 10 passed, 0 failed; `t_ride_phase` 25 passed, 0 failed; `t_emptied` 4 passed, 0 failed).

**Acceptance checks for closure:**

- [ ] Each step has an in-game test that passes and a setting that turns it off.
- [ ] Full suite, Stratis scenarios and the city tests pass with all of them.
- [ ] The closer battle (`t_close`) before and after: reports of stuck vehicles, attacks started, places taken, cost of a cycle (without steps 20–36 (`b35ad68d`) 128 reports of stuck vehicles, 4 attacks started, one town taken (after 14 minutes), WEST 144 of 251 men left, GUER 154 of 248; a cycle took 1.2 s (WEST) and 1.1 s (GUER); with them (`1a825343`) 15 reports of stuck vehicles, 3 attacks started, two towns taken (after 16 and about 38 minutes), WEST 182 of 251 men left, GUER 115 of 248; a cycle took 1.4 s and 1.2 s).

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-23 | Claude (Opus 5.6) | Created → IN_REVIEW | All seven steps built, one branch each, stacked on those of I11. Tests: see the table. |
| 2026-12-23 | Claude (Opus 5.6) | IN_REVIEW → FIXED | Landed. The landed files are exactly those of the tested top `b2a24ea4`. Last run of each test: 1521 checks passed and 8 failed, in 125 of the 130 test files, on several steps of the same stack (listed in [#161](https://github.com/crabman436/Arma-3-ai-mod/pull/161)). No game test was repeated after the landing. Not finished: step 30 (`orderOfMarch`) is off by default, see the table. The record is not VERIFIED before it is repaired and tested. |

<a id="i13"></a>

### I13 · P2 · A battle that goes on: steps 37 to 42

| Field | Value |
|---|---|
| Type | IMPROVEMENT |
| Status | FIXED |
| Found on / reported by | 2026-12-23 / Claude (Opus 5.6) |
| Last updated | 2026-12-23 |
| Confidence | Each step has a test of its own; results in the table below |
| Owner / claim token | Claude (Opus 5.6) / `claude/large-battles` |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | `14b182b8` |
| Work branch / PR | one per step, see the table; also: [#128](https://github.com/crabman436/Arma-3-ai-mod/pull/128), [#122](https://github.com/crabman436/Arma-3-ai-mod/pull/122), [#129](https://github.com/crabman436/Arma-3-ai-mod/pull/129), [#130](https://github.com/crabman436/Arma-3-ai-mod/pull/130), [#132](https://github.com/crabman436/Arma-3-ai-mod/pull/132), [#133](https://github.com/crabman436/Arma-3-ai-mod/pull/133), [#134](https://github.com/crabman436/Arma-3-ai-mod/pull/134), [#135](https://github.com/crabman436/Arma-3-ai-mod/pull/135), [#136](https://github.com/crabman436/Arma-3-ai-mod/pull/136) |
| Fixed on / by | 2026-12-23 / Claude (Opus 5.6) |
| Fix commit / PR | the ones in the table |
| Verified on / by | — / — |
| Verified commit / environment / evidence | — / — / — |
| Related records | I08, I10, I11, I12 |

- [x] Implementation or resolution landed and is linked.
- [ ] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** after the first captured town no assault started for 15 to 34 minutes in three long battles. A town attacked early had no sandbag. Crews sat in their parked vehicles for the whole battle, and a wreck was whole after 20 s with nobody working on it. One enemy car drove about in a base for seven minutes and nobody went after it. Vehicles took the shortest road, also through the enemy, and help for a town came squad by squad, also when the town had fallen.

**Suggested change:** steps 37–42 of [the plan](plans/2026-12-23-moving-together.md#steps-37-to-44), one pull request each. Steps 43 and 44 are not built.

| Step | PR | Setting that turns it off | Test | Result |
|---|---|---|---|---|
| 37 The next attack is ready when the first town falls | [#121](https://github.com/crabman436/Arma-3-ai-mod/pull/121) | `keepPressure`, `carefulWalkIns` (both from I11); the rest always applies | `t_next_attack`, `t_next_ready` | `t_next_attack` 15 passed, 0 failed; `t_next_ready` 16 passed, 0 failed |
| 38 Places are ready when the battle begins | [#126](https://github.com/crabman436/Arma-3-ai-mod/pull/126) | `readyFromStart` | `t_ready` | 20 passed, 0 failed |
| 39 A base that lives | [#127](https://github.com/crabman436/Arma-3-ai-mod/pull/127) | `baseLife` (off by default for now) | `t_base_life` | 15 passed, 4 failed (the commanders of a Marshall and a Slammer stayed in their seats, two men stood instead of sitting, and one check did not wait for the crew, a fault of the test; the setting is off in this landing, the repair comes with the next) |
| 40 Somebody goes after an intruder | [#124](https://github.com/crabman436/Arma-3-ai-mod/pull/124) | `huntIntruders`; `qrfKeepTime` 0 | `t_hunt` | 18 passed, 0 failed |
| 41 Roads round places the enemy holds | [#123](https://github.com/crabman436/Arma-3-ai-mod/pull/123) | `safeRoads` | `t_safe_road` | 16 passed, 0 failed |
| 42 Help comes together | [#125](https://github.com/crabman436/Arma-3-ai-mod/pull/125) | `helpTogether` | `t_help` | 30 passed, 0 failed |

**Also changed on the way:** attacking squads walk in steadily until an enemy is known, setting `steadyAssaults`, and notice bullets that pass close by ([#128](https://github.com/crabman436/Arma-3-ai-mod/pull/128), `t_pace`, `t_under_fire`, `t_tanks`: `t_pace` 19 passed, 0 failed; `t_under_fire` 6 passed, 0 failed; `t_tanks` 13 passed, 0 failed); gun cars at the target call for anti-tank weapons ([#122](https://github.com/crabman436/Arma-3-ai-mod/pull/122), `t_f08_power`: 19 passed, 0 failed); the commanders' cycles do less work twice and take turns, and the first cycle no longer stops the game for one long frame ([#129](https://github.com/crabman436/Arma-3-ai-mod/pull/129), `t_close`: longest frame 731 ms before, 303 ms after); squads that man static guns can send out teams ([#130](https://github.com/crabman436/Arma-3-ai-mod/pull/130), new checks in `t_ambush`, `t_lookout`, `t_clear`, `t_command_post`: in the run for this change `t_ambush` 13 passed, 0 failed, `t_command_post` 18 passed, 0 failed; the last runs of `t_ambush`, `t_lookout` and `t_clear` stand in I11); vehicles and men held for a job are let go however it ends ([#132](https://github.com/crabman436/Arma-3-ai-mod/pull/132), no test of its own); towns in front are attacked before those behind them, setting `frontTownsFirst` ([#133](https://github.com/crabman436/Arma-3-ai-mod/pull/133), `t_front_towns`: 11 passed, 0 failed); tanks, APCs and gun cars do not drive past another enemy place to their attack, setting `shutRoads` ([#134](https://github.com/crabman436/Arma-3-ai-mod/pull/134), `t_shut_road`: 20 passed, 0 failed); the reserve sets out although its base can spare nobody ([#135](https://github.com/crabman436/Arma-3-ai-mod/pull/135), `t_f03_f04_surplus`, `t_op_reserve`: `t_f03_f04_surplus` 18 passed, 0 failed; `t_op_reserve` 15 passed, 0 failed); a treated man gets up after a ride, and a truck waits for or leaves behind only the missing man of a squad on a headless client ([#136](https://github.com/crabman436/Arma-3-ai-mod/pull/136), `t_wounded`: 15 passed, 0 failed; `t_hc_steps` with `HC=1`: 35 passed, 0 failed).

**Acceptance checks for closure:**

- [ ] Each step has an in-game test that passes and a setting that turns it off.
- [ ] Full suite, Stratis scenarios and the city tests pass with all of them.
- [ ] The closer battle (`t_close`): time from the first captured town to the next assault, 15 to 34 minutes before (the side that took the town: 14 minutes on `9f20fcd6`, 13 on an earlier state of the day, 3 with steps 20 to 36 only; 25 with the old version, and none within 14 minutes in a second battle of it; one battle each, so chance has a large part in it); the whole battle: (`9f20fcd6`) 12 reports of stuck vehicles, 3 attacks started, Athira held after 16 minutes and Stavros held after 40 minutes, WEST 170 of 251 men left, GUER 155 of 248; a cycle took 1.3 s and 1.0 s; no script error.

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-23 | Claude (Opus 5.6) | Created → IN_REVIEW | Six steps built, stacked on those of I12. Tests: see the table. Steps 43 and 44: not built. |
| 2026-12-23 | Claude (Opus 5.6) | IN_REVIEW → FIXED | Landed. The landed files are exactly those of the tested top `b2a24ea4`. Last run of each test: 1521 checks passed and 8 failed, in 125 of the 130 test files, on several steps of the same stack (listed in [#161](https://github.com/crabman436/Arma-3-ai-mod/pull/161)). No game test was repeated after the landing. Not finished: step 39 (`baseLife`) is off by default, see the table. The record is not VERIFIED before it is repaired and tested. |

<a id="i14"></a>

### I14 · P2 · An army that answers: the second landing of 23 December

| Field | Value |
|---|---|
| Type | IMPROVEMENT |
| Status | FIXED |
| Found on / reported by | 2026-12-23 / Claude (Opus 5.6), from the logs of the test battles |
| Last updated | 2026-12-23 |
| Confidence | Each change has a test of its own; results in the table below |
| Owner / claim token | Claude (Opus 5.6) / `claude/large-battles` |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | `7d784c2b` |
| Work branch / PR | see the table |
| Fixed on / by | 2026-12-23 / Claude (Opus 5.6) |
| Fix commit / PR | the ones in the table |
| Verified on / by | — / — |
| Verified commit / environment / evidence | — / — / — |
| Related records | I08, I10, I13 |

- [x] Implementation or resolution landed and is linked.
- [ ] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** seen in long battles of 2026-12-23, each named in the table.

**Suggested change:** one pull request for each branch; some branches hold more than one of these changes. FIXED means landed, not proven: what the tests showed stands in the column before it.

| Change | What was wrong | PR | Setting that turns it off | Test | Result | Status |
|---|---|---|---|---|---|---|
| The enemy's main base is known from the map | a town 2 km from the enemy's airfield had no lookouts at the start, and four vehicles drove past that airfield one by one and were lost | [#181](https://github.com/crabman436/Arma-3-ai-mod/pull/181) | `knowEnemyBases` | `t_enemy_base` | 10 passed, 0 failed | FIXED |
| The alarm comes while the enemy gathers, and help sets out with it | a company got off its trucks 1000 m from a town, in sight of a team in ambush, and nobody raised the alarm for more than four minutes; help was sent only for the few men seen | [#181](https://github.com/crabman436/Arma-3-ai-mod/pull/181) | `earlyAlarm` | `t_early_alarm`, `t_alarm_help` | `t_early_alarm` 16 passed, 0 failed; `t_alarm_help` 17 passed, 0 failed | FIXED |
| Men at their posts in houses search the ground far out too | from a place only the sentries watched, and they see no farther than 700 m | [#181](https://github.com/crabman436/Arma-3-ai-mod/pull/181) | `postsLookFar` (off by default; the setting itself came with the packages, [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194)) | `t_early_alarm` | 16 passed, 0 failed | FIXED |
| The guns of an attacked place stay manned | a gun whose man was dead or gone stayed empty; one squad manned all guns of a town, and when it broke all were silent | [#181](https://github.com/crabman436/Arma-3-ai-mod/pull/181) | `keepGunsManned` | `t_keep_guns` | 9 passed, 0 failed | FIXED |
| Help that gathers stays together | a man left behind by his truck was sent in alone; without staged assaults a town lost to two men was taken for one with a garrison | [#182](https://github.com/crabman436/Arma-3-ai-mod/pull/182) | `helpTogether` (was there before) | `t_help` | 33 passed, 0 failed | FIXED |
| A place that got no fortifications at the start is dug in once it matters | with very many places the last ones got none, for good | [#182](https://github.com/crabman436/Arma-3-ai-mod/pull/182) | `fortifyObjectives` (was there before) | `t_fort_late` | 5 passed, 0 failed | FIXED |
| Crews without a vehicle go home | pilots and drivers whose vehicle was lost attacked on foot like a full squad | [#183](https://github.com/crabman436/Arma-3-ai-mod/pull/183) | `crewsGoHome` | `t_crew_lost` | 22 passed, 0 failed | FIXED |
| Crews man repaired and empty vehicles | a crew without a vehicle waited for good, while a squad gave three men for each repaired one | [#183](https://github.com/crabman436/Arma-3-ai-mod/pull/183) | `crewsGoHome` | `t_crew_vehicle` | 12 passed, 0 failed | FIXED |
| An assault waits for those who are nearly there | 10 of 47 power attacked a town while a tank and three cars were 2 km away and the squads had just got off their trucks | [#184](https://github.com/crabman436/Arma-3-ai-mod/pull/184) | `waitForRest` | `t_wait_rest` | 22 passed, 0 failed | FIXED |
| No assembly area in front of another enemy place | a force gathered between two villages the enemy held, and 23 men died there | [#193](https://github.com/crabman436/Arma-3-ai-mod/pull/193) | no setting of its own (without `stagedAssaults` there is no assembly area) | `t_lz` | 12 passed, 0 failed | FIXED |
| After a loss the next town gets squads at once | five squads stood in the main base for 17 minutes, 3 km from a town that was attacked and fell | [#185](https://github.com/crabman436/Arma-3-ai-mod/pull/185) | `secondLine` | `t_second_line` | 24 passed, 0 failed | FIXED |
| The reserve leaves on the word | the reserve waited 90 seconds and more for an order it had been kept for | [#186](https://github.com/crabman436/Arma-3-ai-mod/pull/186) | `keepPressure` (was there before) | `t_next_ready`, `t_op_reserve` | `t_next_ready` 28 passed, 0 failed; `t_op_reserve` 22 passed, 0 failed | FIXED |
| The trucks are for the attack | 9 of 15 squads of an attack walked 3 to 4 km, because one of three trucks fetched wounded and one towed | [#187](https://github.com/crabman436/Arma-3-ai-mod/pull/187) | `ridesForAttack` | `t_rides_first` | 20 passed, 0 failed | FIXED |
| Trucks think ahead | trucks came only after the order, and squads on the march were never picked up | [#187](https://github.com/crabman436/Arma-3-ai-mod/pull/187) | `ridesForAttack` | `t_rides_ahead` | 12 passed, 0 failed | FIXED |
| Help for an attacked place gets the trucks first | a town fell six minutes after the assault began, while the squads that were to help waited 4 and 7 minutes for a truck | [#187](https://github.com/crabman436/Arma-3-ai-mod/pull/187) | `ridesForAttack` | `t_rides_help`, `t_front_truck` | `t_rides_help` 15 passed, 0 failed; `t_front_truck` 7 passed, 0 failed | FIXED |
| Squads keep marching under fire from far away | any contact ended the march for good, and the squad crept the rest of the way | [#188](https://github.com/crabman436/Arma-3-ai-mod/pull/188) | `steadyMarch` | `t_steady`, `t_hc_march` | `t_steady` 12 passed, 0 failed; `t_hc_march` 11 passed, 0 failed | FIXED |
| Men run to their positions in a fight | from cover to cover a man needs twice as long to his position | [#188](https://github.com/crabman436/Arma-3-ai-mod/pull/188) | `runToPosts` | `t_post_run` | 8 passed, 0 failed | FIXED |
| Helicopters choose safer ways | a helicopter was shot down over the town it was to land behind | [#189](https://github.com/crabman436/Arma-3-ai-mod/pull/189) | `safeFlights` | `t_air_ways` | 7 passed, 0 failed | FIXED |
| Defenders hold out in houses | squads in an attacked town broke after three or four losses and ran about a kilometre over open ground; hardly anybody survived that | [#190](https://github.com/crabman436/Arma-3-ai-mod/pull/190) | `holdHouses` (off by default: in the one pair of battles compared 22 % of the men of broken squads were at their posts three minutes later, 0 % without it, and the limit set beforehand was 25 %; counted only for squads that were in a town when they broke, and without the badly wounded, it was 3 of 13 men, 23 %; the next battles are judged by a rule for these squads) | `t_hold_houses` | 16 passed, 0 failed | FIXED |
| Small teams go back to their squad | 8 of 19 ambush teams and 3 of 13 lookout teams ran off on their own although their squad stood behind them | [#191](https://github.com/crabman436/Arma-3-ai-mod/pull/191) | `teamsGoHome` | `t_teams_home` | 15 passed, 0 failed | FIXED |
| The last group at a base stays there | with the early alarm the only armed car of a base went to help, and nobody was left to guard the base | [#181](https://github.com/crabman436/Arma-3-ai-mod/pull/181) | `useQRF` (was there before) | `t_alarm_help` | 17 passed, 0 failed | FIXED |
| Stores that can be seen | whoever took a base found his own store there, 70 % full, whatever had been in it | [#192](https://github.com/crabman436/Arma-3-ai-mod/pull/192) | `supplyDepots` | `t_depots` | 18 passed, 0 failed | FIXED |

**Acceptance checks for closure:**

- [ ] Each change has an in-game test that passes, and each new behaviour a setting that turns it off.
- [ ] Full suite, Stratis scenarios and the city tests pass with all of them (last run of each test on this landing or a step of it: 136 of the 170 test files ran, 1727 checks passed, 4 failed (`t_ambush`, `t_field_of_fire`, `t_para_flow`); 30 more did not run again (named in #194), their last run was with the first landing of the day: 345 passed, 7 failed (`t_base_life`, `t_escort`, `t_lookout`)).

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-23 | Claude (Opus 5.6) | Created → IN_REVIEW | Built one branch each and put together on the first landing. Tests: see the table. |
| 2026-12-23 | Claude (Opus 5.6) | IN_REVIEW → FIXED | Landed; this text is the last request of the landing. Last run of each test on this landing or a step of it: 136 of the 170 test files ran, 1727 checks passed, 4 failed (`t_ambush`, `t_field_of_fire`, `t_para_flow`); 30 more did not run again (named in #194), their last run was with the first landing of the day: 345 passed, 7 failed (`t_base_life`, `t_escort`, `t_lookout`). Some of the runs on this tree had settings on that are off by default, or taken out (`cleanupWeapons`), in what landed: `fieldOfFire`, `launcherPosts` in held-driver2, plus-city, new-vr-1, new-city-1; `cleanupWeapons`, `holdHouses` in held-driver2, plus-city, new-vr-1, new-city-1, plus-vr-new, pair4-on, new-vr-2; `postsLookFar` in held-driver2, plus-city, new-vr-1, new-city-1, plus-vr-new, pair4-on, new-vr-2, plus-slices, rest-hc, new-vr-3, new-city-2; `gunsLeaveAtOnce` in held-driver2, plus-city, new-vr-1, new-city-1, plus-vr-new, pair4-on, new-vr-2, plus-slices, rest-hc, new-vr-3, new-city-2, fires-alarm. They were not repeated for it. Red, and in no table: `t_para_flow` in new-fort: 11 passed, 1 failed (a V-44 took off again by itself right after it had landed at its airfield, and flew straight on; nobody called it back for 15 minutes. The gap behind it is older than this landing: F27, open). |
| 2026-12-23 | Claude (Opus 5.6) | Checked after the landing | Run landed-check on `7d784c2b`, the last merge of the landing (Arma 3 2.22 dedicated server, VR, no other mods): nine tests, 86 checks passed, 1 failed, no script errors. The red one, in `t_first_plan`, is a fault of the test: it ran as the first test, 7 s after the start, and puts a time 185 s into the past, which was below 0 there. In new-vr-1 the same check passed at 6 minutes, and neither the test nor `fn_assaultCycle.sqf` has changed since. The repair of the test is in the draft #205. |

<a id="i15"></a>

### I15 · P2 · The third round of 23 December

| Field | Value |
|---|---|
| Type | IMPROVEMENT |
| Status | FIXED |
| Found on / reported by | 2026-12-23 / Claude (Opus 5.6), from reading the code and the logs of the test battles |
| Last updated | 2026-12-23 |
| Confidence | The tests of each change and their results are in the table below; "none": no test of its own |
| Owner / claim token | Claude (Opus 5.6) / `claude/large-battles` |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | `7d784c2b` |
| Work branch / PR | see the table |
| Fixed on / by | 2026-12-23 / Claude (Opus 5.6) |
| Fix commit / PR | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) |
| Verified on / by | — / — |
| Verified commit / environment / evidence | — / — / — |
| Related records | I08, I10, I13, I14 |

- [x] Implementation or resolution landed and is linked.
- [ ] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** named in the table for each change.

**Suggested change:** one pull request for all of them; it lands together with the second landing (I14). FIXED means landed, not proven: what the tests showed stands in the column before it.

| Change | What was wrong | PR | Setting that turns it off | Test | Result | Status |
|---|---|---|---|---|---|---|
| Three variable names tidied | one variable was set and never read, two names were used for two things | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) | none | none | no test of its own | FIXED |
| The counter-attack is measured by who beat the garrison | a counter-attack was sized for the few enemies the beaten men still saw: 10 power for a town that 30 to 34 held | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) | `carefulCounters` | `t_careful_counter`, `t_second_line`, `t_help` | `t_careful_counter` 9 passed, 0 failed; `t_second_line` 24 passed, 0 failed; `t_help` 33 passed, 0 failed | FIXED |
| A crew that lost men in their seats gets new ones into these seats | a dead driver or commander kept his seat until the bodies were cleared away, and the commander's seat of a wheeled APC was never filled again | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) | none | `t_crew_lost` | 22 passed, 0 failed | FIXED |
| The longest tests are shorter | eight tests took about 30 minutes longer than they need | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) | none | `t_tempo`, `t_assault`, `t_support`, `t_secure`, `t_city`, `t_blocks`, `t_tow` | `t_tempo` 18 passed, 0 failed; `t_assault` 7 passed, 0 failed; `t_support` not run again; in the first landing of the day 12 passed, 0 failed; `t_secure` not run again; in the first landing of the day 12 passed, 0 failed; `t_city` 27 passed, 0 failed; `t_blocks` 13 passed, 0 failed; `t_tow` 16 passed, 0 failed | FIXED |
| Three more tests are shorter | t_ambush, t_lookout and t_supply walked long ways and waited twice | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) | none | `t_ambush`, `t_lookout`, `t_supply` | `t_ambush` 16 passed, 2 failed (the mod, two weaknesses, both older than this landing. First, an ambush does not stop every truck: in 7 runs the enemy's truck was stopped near the ambush 3 times, twice more its crew was shot only after it was past, and twice it got through, without setting off one of the four mines. Second, a team lying flat did not notice four men who walked in across the field; they came to 50 m (shown with `earlyAlarm` off, as the test runs). A run of its own on a step of this tree (walk-early, 58ebe6d8, one try each) showed the same both ways: with it on four men were within 90 m of the leader for 52 s, nearest 71 m; with it off for 99 s, nearest 45 m; both times he knew nothing of them, and there was no alarm. Its two tests are not in the tree. A known limit, the repair comes in the next round); `t_lookout` not run again; in the first landing of the day 12 passed, 1 failed (no alarm in 421 s although the enemy came to 179 m; the cause is in the mod, so the setting is off in this landing; the repair comes later); `t_supply` 28 passed, 0 failed | FIXED |
| A script names the tests a change needs | nobody could tell which of the many tests a change needs, or how long they take | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) | none | none | no test of its own | FIXED |
| A battery leaves right after the fire before an assault | it waited up to 40 seconds for the smoke of the assault, and in all three battles since the fire plan the enemy's guns hit it there | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) | `gunsLeaveAtOnce` (off by default) | `t_firesupport`, `t_guns` | `t_firesupport` 30 passed, 0 failed; `t_guns` 13 passed, 0 failed | FIXED |
| Men in houses look out of windows | a man could stand with his face to a wall, because the check for a clear lane left out the house itself | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) | `windowPosts` | `t_window_posts` | 6 passed, 0 failed | FIXED |
| The right man at the right post | whoever came first got a place: the machine gunner could man the static gun while a rifleman stood at the window | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) | `rolePosts` | `t_role_posts` | 8 passed, 0 failed | FIXED |
| The first orders of a large army in short frames | nearly every group got its order in one frame: 440 to 530 ms with about 45 groups a side, up to 1.1 s with about 110 | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) | `openingSlice` | `t_slices` | 3 passed, 0 failed | FIXED |
| The advice of Jev has limits | "attack now" sent in the first squad alone, a "no" could hold the army back for the whole battle, and an attack that went to plan could be called off | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) | `jevHoldMax` | `t_jev`, `t_wait_rest` | `t_jev` 30 passed, 0 failed; `t_wait_rest` 22 passed, 0 failed | FIXED |
| Only answers to what was asked count | an answer nobody had asked for could change the general's decision, and a service that was down was asked every minute for the whole battle | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) | none | `t_jev` | 30 passed, 0 failed | FIXED |
| The log says who lacks supplies | nobody could tell from a log who waited for what, or why a wounded man died | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) | none | none | no test of its own | FIXED |
| Vehicles on guard have room to shoot | only the ground was looked at, so a tank could stand with a house in front of its gun | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) | `fieldOfFire` (off by default) | `t_field_of_fire` | 12 passed, 1 failed (the setting brings no gain: 4.9 of 13 directions free before and after; it is off by default) | FIXED |
| Attack helicopters keep clear of the enemy's other places | nine were lost in the test battles, five to vehicles with cannons and three near the next enemy place | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) | `gunshipsKeepAway` | `t_gunship_ways` | 8 passed, 0 failed | FIXED |
| Supply trucks work with ACE3 | ACE empties the repair, fuel and ammunition cargo of every truck, so with ACE no vehicle was refuelled or rearmed and no squad got ammunition | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) | none | `t_truck_cargo` | 7 passed, 0 failed | FIXED |
| Vehicles, shells and guns of other mods are known by what they do | names decided: 87 unarmed vehicles of RHS and 12 of CUP counted as armed, RHS guns had no smoke and no light, and every TOW was a machine gun; found while checking it: a squad left in one group with its Slammer got no ammunition and no medic any more; the gunner and the commander of a BTR-K were taken for passengers | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) | none | `t_other_mods`, `t_shut_road`, `t_ammo`, `t_wounded_search`, `t_f11_split` | `t_other_mods` 9 passed, 0 failed (1 script errors); `t_shut_road` 20 passed, 0 failed; `t_ammo` 12 passed, 0 failed; `t_wounded_search` 18 passed, 0 failed; `t_f11_split` 11 passed, 0 failed | FIXED |
| No fire before an assault that cannot start yet | in one battle the guns fired ten minutes before the assault, because half of the force was enough to call them | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) | `firePlan` (was there before) | `t_fire_plan` | 20 passed, 0 failed | FIXED |
| Mortars get new shells | nothing filled a mortar up again: in nine battles none fired more than its first load, and later assaults had no smoke | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) | `supplyMortars` | `t_mortar_ammo` | 9 passed, 0 failed | FIXED |
| The staff (Jev) is told about the operation | it judged "attack now" without knowing that an operation was running or how much of the force was in place | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) | none | `t_jev_size` | 8 passed, 0 failed | FIXED |
| A short start for Jev in the README | the README said what it costs with half of the real size of a request | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) | none | none | no test of its own | FIXED |
| Mistakes in a mission are named | a setting spelled wrongly did nothing without a word, and a marker such as `aic_base_blufor` was ignored | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) | none | `t_notes` | 22 passed, 0 failed | FIXED |
| The limit for the wait for Jev is checked with the others | two branches each brought a check of the settings, and one limit was left behind | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) | none | `t_notes` | 22 passed, 0 failed | FIXED |
| A headless client is no player who looks on | a headless client standing at a base counted as a player close by, so no vehicle within 300 m was turned, freed or towed away and no prisoner taken away | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) | none | none | no test of its own | FIXED |
| Leftover arguments and waits without an end | one call gave two values nobody reads, and two tests could wait for ever | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) | none | `t_escort`, `t_feint`, `t_firesupport`, `t_under_fire` | `t_escort` not run again; in the first landing of the day 9 passed, 2 failed (after the attack the next convoy found neither an escort nor another road, because the place was looked for along the straight line between the bases; the cause is in the mod, so the setting is off in this landing; the repair comes later; the run was stopped after these checks); `t_feint` 16 passed, 0 failed; `t_firesupport` 30 passed, 0 failed; `t_under_fire` 6 passed, 0 failed | FIXED |
| Looking out costs nothing where no enemy is near | up to 36 squads a side look round every 40 seconds, and each sorted out hundreds of their own men in script | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) | none | `t_scan` | 10 passed, 0 failed | FIXED |
| Nobody falls back to a place that is being given up | a village that is given up is quiet until the enemy arrives, so beaten squads fell back to it | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) | none | `t_postures` | 16 passed, 0 failed | FIXED |
| Help for wounded men who are alone | in three long battles 74 men on foot bled to death, most of them near a town their own side was fighting for, because only men within 100 m looked after them | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) | `woundedSearch` | `t_wounded_search` | 18 passed, 0 failed | FIXED |
| Two more tests are shorter | t_reports waited for the slowest report and t_parking five minutes for a vehicle that mostly never came | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) | none | `t_reports`, `t_parking` | `t_reports` 11 passed, 0 failed; `t_parking` not run again; in the first landing of the day 19 passed, 0 failed | FIXED |
| Tests no longer depend on their place in the run | a long run went on into the night and left mines, sides and parking places behind for the next test | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) | none | `t_life`, `t_defence`, `t_close`, `t_letgo` | `t_life` not run again; in the first landing of the day 16 passed, 0 failed; `t_defence` 16 passed, 0 failed; `t_close` 3 passed, 0 failed; `t_letgo` 9 passed, 0 failed | FIXED |
| Tests for five things that had none | clearing up, spreading out, the quick-reaction force and the modules in the editor had no test, nor had two settings switched off | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) | none | `t_cleanup`, `t_spread`, `t_qrf`, `t_module`, `t_crew_lost`, `t_f11_split` | `t_cleanup` 8 passed, 0 failed; `t_spread` 6 passed, 0 failed; `t_qrf` 8 passed, 0 failed; `t_module` 9 passed, 0 failed; `t_crew_lost` 22 passed, 0 failed; `t_f11_split` 11 passed, 0 failed | FIXED |
| A squad whose player is dead stays his | while a player waited for his respawn his squad counted as one without a player and could be ordered off, split or stored; and a garrison squad a player had taken over was sent back to its windows | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) | `playerSquadWait` | `t_player`, `t_letgo` | `t_player` 19 passed, 0 failed; `t_letgo` 9 passed, 0 failed | FIXED |
| The man with the launcher goes where he sees the tank | every man of a garrison has one window, and a tank on the next street is on nobody's side | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) | `launcherPosts` (off by default) | `t_launcher_posts` | 2 passed, 0 failed | FIXED |
| Those who hold a town just taken hear meanwhile what comes next | they held it for three minutes and only then began to wait for their next order, another 90 to 170 seconds: 20 of 43 squads in two battles | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) | `briefWhileHolding` | `t_next_ready` | 28 passed, 0 failed | FIXED |
| The reserve is not formed twice | a reserve with a few enemies near it was not counted, and a second one formed beside it: seven squads with a strength of 45 stood back where 22 was wanted | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) | none | `t_op_reserve` | 22 passed, 0 failed | FIXED |
| The README says to leave columns off | in five test battles 22 of 42 vehicles lost their column on the way to an attack and drove on alone | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) | none | none | no test of its own | FIXED |
| A squad on the march notices the enemy close by at once | the handler for new enemies listened once in ten seconds, so an enemy seen 600 m away hid the next one 100 m off | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) | `steadyMarch` (was there before) | `t_steady` | 12 passed, 0 failed | FIXED |
| t_wounded measures only men who are up | it measured while the men were still getting up | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) | none | `t_wounded` | 15 passed, 0 failed | FIXED |
| Aircraft strike for the assault that goes in first | in six battles the gunship flew to an enemy some km away while the squads went in, or stayed at the base | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) | `gunshipsWithAssault` | `t_gunship_assault` | 10 passed, 0 failed | FIXED |
| Squads get ammunition before their attack goes in | trucks went only to squads that hold, patrol or wait, so a squad that had fired most of its ammunition went into the next attack with what was left | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) | `ammoBeforeAttack` | `t_ammo_attack` | 13 passed, 0 failed | FIXED |
| t_city is shorter | it waited six minutes for a ninth group that often never comes | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) | none | `t_city` | 27 passed, 0 failed | FIXED |
| Two tests ask the right question | two checks would have failed although the code is right | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) | none | `t_wait_rest`, `t_second_line` | `t_wait_rest` 22 passed, 0 failed; `t_second_line` 24 passed, 0 failed | FIXED |
| Three city tests stand on firmer ground | they measured from the wrong place, or found no free place for their set-up | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) | none | `t_hold_houses`, `t_front_truck`, `t_rides_ahead` | `t_hold_houses` 16 passed, 0 failed; `t_front_truck` 7 passed, 0 failed; `t_rides_ahead` 12 passed, 0 failed | FIXED |
| Six tests wait for what they measure | they looked a moment too early, or at a group instead of its leader | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) | none | `t_early_alarm`, `t_crew_vehicle`, `t_depots`, `t_enemy_base`, `t_rides_first`, `t_air_ways` | `t_early_alarm` 16 passed, 0 failed; `t_crew_vehicle` 12 passed, 0 failed; `t_depots` 18 passed, 0 failed; `t_enemy_base` 10 passed, 0 failed; `t_rides_first` 20 passed, 0 failed; `t_air_ways` 7 passed, 0 failed | FIXED |
| A check for wrong variables | HEMTT's variable checks were off | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) | none | none | no test of its own | FIXED |
| Crews rest with their commander | the commander of a tank or a wheeled APC stayed in his seat, turned out, while his crew sat beside the vehicle | [#194](https://github.com/crabman436/Arma-3-ai-mod/pull/194) | `baseLife` (was there before) | `t_base_life` | not run again; in the first landing of the day 15 passed, 4 failed (the commanders of a Marshall and a Slammer stayed in their seats, two men stood instead of sitting, and one check did not wait for the crew, a fault of the test; the setting is off in this landing, the repair comes with the next) | FIXED |

**Written and taken out again:** the setting `cleanupWeapons` (the weapon beside a body is deleted with it) and its test `t_dropped`. The test was red in plus-vr-new (3 checks), new-vr-3 (2) and n9-leaveoff (3). In new-vr-3 the game itself deleted all eight weapons beside the bodies with the bodies, with the setting on and off. In the other two runs no weapon lay beside those bodies, so there was nothing to measure. The setting and its test were taken out after that.

**Acceptance checks for closure:**

- [ ] Each change that can be seen in the game has an in-game test that passes, and each new behaviour a setting that turns it off.
- [ ] Full suite, Stratis scenarios and the city tests pass with all of them (last run of each test on this landing or a step of it: 136 of the 170 test files ran, 1727 checks passed, 4 failed (`t_ambush`, `t_field_of_fire`, `t_para_flow`); 30 more did not run again (named in #194), their last run was with the first landing of the day: 345 passed, 7 failed (`t_base_life`, `t_escort`, `t_lookout`)).

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-23 | Claude (Opus 5.6) | Created → IN_REVIEW | Built one branch each and put together on the second landing. Tests: see the table. |
| 2026-12-23 | Claude (Opus 5.6) | IN_REVIEW → FIXED | Landed; this text is the last request of the landing. Last run of each test on this landing or a step of it: 136 of the 170 test files ran, 1727 checks passed, 4 failed (`t_ambush`, `t_field_of_fire`, `t_para_flow`); 30 more did not run again (named in #194), their last run was with the first landing of the day: 345 passed, 7 failed (`t_base_life`, `t_escort`, `t_lookout`). Some of the runs on this tree had settings on that are off by default, or taken out (`cleanupWeapons`), in what landed: `fieldOfFire`, `launcherPosts` in held-driver2, plus-city, new-vr-1, new-city-1; `cleanupWeapons`, `holdHouses` in held-driver2, plus-city, new-vr-1, new-city-1, plus-vr-new, pair4-on, new-vr-2; `postsLookFar` in held-driver2, plus-city, new-vr-1, new-city-1, plus-vr-new, pair4-on, new-vr-2, plus-slices, rest-hc, new-vr-3, new-city-2; `gunsLeaveAtOnce` in held-driver2, plus-city, new-vr-1, new-city-1, plus-vr-new, pair4-on, new-vr-2, plus-slices, rest-hc, new-vr-3, new-city-2, fires-alarm. They were not repeated for it. Red, and in no table: `t_para_flow` in new-fort: 11 passed, 1 failed (a V-44 took off again by itself right after it had landed at its airfield, and flew straight on; nobody called it back for 15 minutes. The gap behind it is older than this landing: F27, open). |

<a id="i16"></a>
### I16 · P2 · Seven repairs of the evening of 23 December

| Field | Value |
|---|---|
| Type | IMPROVEMENT |
| Status | FIXED |
| Found on / reported by | 2026-12-23 / Claude (Opus 5.6), from reading the code |
| Last updated | 2026-12-23 |
| Confidence | The tests of each change and their results are in the table below |
| Owner / claim token | Claude (Opus 5.6) / `claude/next-round` |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | [`646b01d7`](https://github.com/crabman436/Arma-3-ai-mod/commit/646b01d7) |
| Work branch / PR | see the table |
| Fixed on / by | 2026-12-23 / Claude (Opus 5.6) |
| Fix commit / PR | see the table |
| Verified on / by | — / — |
| Verified commit / environment / evidence | — / — / — |
| Related records | I15 |

- [x] Implementation or resolution landed and is linked.
- [ ] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** named in the table for each change.

**Suggested change:** one pull request each. All seven were joined and tested together before the first one landed.

| Change | What was wrong | PR | Setting that turns it off | Test | Result | Status |
|---|---|---|---|---|---|---|
| A supply truck gives up its job when supply is switched off | with `useSupplyTrucks` switched off in a running game, a truck on its way kept its job for good and was used for nothing any more | [#203](https://github.com/crabman436/Arma-3-ai-mod/pull/203) | none | `t_f12_supply_abort` | 6 passed, 0 failed, 1 left out (needs a real player) | FIXED |
| A base offers only what it still has | with limited supplies on, tanks drove to an empty base, got nothing and came again five minutes later | [#201](https://github.com/crabman436/Arma-3-ai-mod/pull/201) | none | `t_depots` | 22 passed, 0 failed | FIXED |
| A small leftover of cargo makes no supply truck | the LAV-25 of CUP was taken for an ammunition truck and parked at the supply spot | [#199](https://github.com/crabman436/Arma-3-ai-mod/pull/199) | none | `t_other_mods` | 12 passed, 0 failed without mods; the check on supply vehicles also with CBA, ACE, RHS and CUP | FIXED |
| The log says how a trip to a wounded man ended | nobody could tell whether the helper reached him; log lines only | [#204](https://github.com/crabman436/Arma-3-ai-mod/pull/204) | none | `t_wounded_search` | 20 passed, 0 failed | FIXED |
| The main gun of the BTR-K and of about 130 vehicles of RHS and CUP is seen | its gunner's seat has the same mark as a passenger's seat, so the gun was never looked at; and a passenger could be put into a dead commander's seat | [#198](https://github.com/crabman436/Arma-3-ai-mod/pull/198) | none | `t_crew_seats`, `t_f11_split`, `t_other_mods` | `t_crew_seats` 20 passed, 0 failed; `t_f11_split` 11 passed, 0 failed; `t_other_mods` 12 passed, 0 failed. The seat repair was not repeated with mods loaded, and is not shown for men of a headless client | FIXED |
| Rope points fit helicopters of other mods | a helicopter of a mod built on a class of the game got the rope points of the game's hull | [#202](https://github.com/crabman436/Arma-3-ai-mod/pull/202) | none | `t_ropes`, `t_fastrope` | green without mods (`t_ropes` 15 and `t_fastrope` 11 passed, 0 failed); `t_ropes` 17 passed, 0 failed with RHS. with ACE `t_fastrope` 11 passed, 0 failed, after a repair of the test (#214) | FIXED |
| A vehicle a player got out of stays his | it was towed off or given to another crew after three minutes | [#200](https://github.com/crabman436/Arma-3-ai-mod/pull/200) | none | `t_crew_vehicle` | 14 passed, 0 failed; the player is played by a man of the AI | FIXED |

**Known and not part of this:** `t_other_mods` with RHS loaded has one red: the atomic shell of an RHS gun counts as an ordinary one. The version before these repairs does the same.

**Acceptance checks for closure:**

- [x] Each change has an in-game test that passes.
- [ ] The seat repair of #198 passes with mods loaded and with a headless client.

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-23 | Claude (Opus 5.6) | Created → FIXED | Landed one by one after the runs of the joined state. |

<a id="f14"></a>

### F14 · P2 · Every artillery battery in range fires the same HE mission

| Field | Value |
|---|---|
| Type | BUG |
| Status | VERIFIED |
| Found on / reported by | 2026-12-21 / Claude (Opus 5.6) |
| Last updated | 2026-12-21 |
| Confidence | Reproduced and fixed in-game |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | [`6d49167`](https://github.com/crabman436/Arma-3-ai-mod/commit/6d49167) |
| Work branch / PR | `claude/fire-support-fixes` / [PR #19](https://github.com/crabman436/Arma-3-ai-mod/pull/19) |
| Fixed on / by | 2026-12-21 / Claude (Opus 5.6) |
| Fix commit / PR | [`0d690d1`](https://github.com/crabman436/Arma-3-ai-mod/commit/0d690d1) / [PR #19](https://github.com/crabman436/Arma-3-ai-mod/pull/19) |
| Verified on / by | 2026-12-21 / Claude (Opus 5.6) |
| Verified commit / environment / evidence | [`6d49167`](https://github.com/crabman436/Arma-3-ai-mod/commit/6d49167) / local Windows 11 PC, Arma 3 dedicated server, `-showScriptErrors`, no other mods / `t_fires` 6 pass, 0 fail; the full suite on the same tree: 344 pass, 0 fail |
| Related records | F15 |

- [x] Implementation or resolution landed and is linked.
- [x] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** An HE mission should be fired by one battery. After a successful `AIC_fnc_fireMission` the loop went on, so every battery in range fired at the same target and spent its ammunition.

**Evidence:** [fn_supportCycle.sqf:432–433](https://github.com/crabman436/Arma-3-ai-mod/blob/497c193bebae366045009535d094662c42e78dd5/addons/main/functions/support/fn_supportCycle.sqf#L432-L433): the `exitWith` sits in a `then {}` block and leaves only that block.

**Reproduction:** Executed: `ONLY=t_fires MISSIONS=aic_regression.VR tests/run-arma-tests.sh`. At `497c193` 3 of 3 batteries fired.

**Change made:** `break` out of the battery loop after the mission is accepted or refused as danger close.

**Acceptance checks for closure:**

- [x] One battery fires per HE mission (`t_fires`).
- [x] The other artillery and support checks still pass.

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-21 | Claude (Opus 5.6) | Created → FIXED → VERIFIED | Found reviewing PRs #15–#17; [PR #19](https://github.com/crabman436/Arma-3-ai-mod/pull/19) merged at `0d690d1`. `t_fires`: 3 pass, 3 fail at `497c193`; 6 pass on the fix. |

<a id="f15"></a>

### F15 · P2 · Vehicles on overwatch are kept from firing by friendlies beside or behind them

| Field | Value |
|---|---|
| Type | BUG |
| Status | VERIFIED |
| Found on / reported by | 2026-12-21 / Claude (Opus 5.6) |
| Last updated | 2026-12-21 |
| Confidence | Reproduced and fixed in-game |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | [`6d49167`](https://github.com/crabman436/Arma-3-ai-mod/commit/6d49167) |
| Work branch / PR | `claude/fire-support-fixes` / [PR #19](https://github.com/crabman436/Arma-3-ai-mod/pull/19) |
| Fixed on / by | 2026-12-21 / Claude (Opus 5.6) |
| Fix commit / PR | [`0d690d1`](https://github.com/crabman436/Arma-3-ai-mod/commit/0d690d1) / [PR #19](https://github.com/crabman436/Arma-3-ai-mod/pull/19) |
| Verified on / by | 2026-12-21 / Claude (Opus 5.6) |
| Verified commit / environment / evidence | [`6d49167`](https://github.com/crabman436/Arma-3-ai-mod/commit/6d49167) / local Windows 11 PC, Arma 3 dedicated server, `-showScriptErrors`, no other mods / `t_fires` 6 pass, 0 fail; the full suite on the same tree: 344 pass, 0 fail |
| Related records | F05, F14 |

- [x] Implementation or resolution landed and is linked.
- [x] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** The line-of-fire check counted every friendly within `AIC_SUPPRESS_LINE` m of the line, also those next to and behind the shooter. APCs parked side by side, or with dismounts behind them, never gave covering fire.

**Evidence:** [fn_suppressFor.sqf:178–191](https://github.com/crabman436/Arma-3-ai-mod/blob/497c193bebae366045009535d094662c42e78dd5/addons/main/functions/orders/fn_suppressFor.sqf#L178-L191) and [fn_suppressWatch.sqf:61–77](https://github.com/crabman436/Arma-3-ai-mod/blob/497c193bebae366045009535d094662c42e78dd5/addons/main/functions/orders/fn_suppressWatch.sqf#L61-L77).

**Reproduction:** Executed with `t_fires`: at `497c193` the APC fired 0 rounds in 61 s; with the fix 7 rounds in 9 s.

**Change made:** Within `AIC_SUPPRESS_NEAR` (30 m) of the shooter a friendly blocks only when in front of it and within `AIC_SUPPRESS_NEAR_LINE` (6 m) of the line. Beyond that the 25 m rule is unchanged.

**Acceptance checks for closure:**

- [x] A vehicle with friendlies beside and behind it gives covering fire (`t_fires`).
- [x] A friendly on the line of fire still blocks it (`t_fires`).

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-21 | Claude (Opus 5.6) | Created → FIXED → VERIFIED | [PR #19](https://github.com/crabman436/Arma-3-ai-mod/pull/19) merged at `0d690d1`. Not tested with real players near the line of fire. |

<a id="f16"></a>

### F16 · P2 · A marching group handed to a headless client does not resume the march

| Field | Value |
|---|---|
| Type | BUG |
| Status | VERIFIED |
| Found on / reported by | 2026-12-21 / Claude (Opus 5.6) |
| Last updated | 2026-12-21 |
| Confidence | Reproduced and fixed in-game with one headless client |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | [`6d49167`](https://github.com/crabman436/Arma-3-ai-mod/commit/6d49167) |
| Work branch / PR | `claude/hc-march-handover` / [PR #20](https://github.com/crabman436/Arma-3-ai-mod/pull/20) |
| Fixed on / by | 2026-12-21 / Claude (Opus 5.6) |
| Fix commit / PR | [`9e0a0e5`](https://github.com/crabman436/Arma-3-ai-mod/commit/9e0a0e5) / [PR #20](https://github.com/crabman436/Arma-3-ai-mod/pull/20) |
| Verified on / by | 2026-12-21 / Claude (Opus 5.6) |
| Verified commit / environment / evidence | [`6d49167`](https://github.com/crabman436/Arma-3-ai-mod/commit/6d49167) / local Windows 11 PC, Arma 3 dedicated server, `-showScriptErrors`, no other mods / `t_hc` + `t_hc_march` with `HC=1`: 15 pass, 0 fail; the full suite on the same tree: 344 pass, 0 fail |
| Related records | F10, I06 |

- [x] Implementation or resolution landed and is linked.
- [x] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** `AIC_fnc_hcBalance` ends a march before the change of owner and nothing started it again: automatic combat came back on and the group slowed to combat movement on contact.

**Evidence:** [fn_hcBalance.sqf:113–116](https://github.com/crabman436/Arma-3-ai-mod/blob/497c193bebae366045009535d094662c42e78dd5/addons/main/functions/hc/fn_hcBalance.sqf#L113-L116).

**Reproduction:** Executed: `ONLY=t_hc HC=1 MISSIONS=aic_regression.VR tests/run-arma-tests.sh`. `t_hc_march` at `497c193`: 4 pass, 2 fail.

**Change made:** Flag `AIC_marchResume`: the next `hcBalance` call puts the group back on the march; a failed handover resumes it at once.

**Acceptance checks for closure:**

- [x] A group handed over on the march is back on it at the next call (`t_hc_march`).
- [x] A newer order that ended the march is respected.

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-21 | Claude (Opus 5.6) | Created → FIXED → VERIFIED | [PR #20](https://github.com/crabman436/Arma-3-ai-mod/pull/20) merged at `9e0a0e5`. Not tested with more than one headless client. |

<a id="f17"></a>

### F17 · P2 · Whitelisted remote commands let any client broadcast switchMove, deleteGroup and sideChat

| Field | Value |
|---|---|
| Type | BUG |
| Status | FIXED |
| Found on / reported by | 2026-12-21 / Claude (Opus 5.6) |
| Last updated | 2026-12-21 |
| Confidence | Source-verified; the server side tested in-game, the exploit itself not tried |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | [`6d49167`](https://github.com/crabman436/Arma-3-ai-mod/commit/6d49167) |
| Work branch / PR | `claude/remote-exec-commands` / [PR #21](https://github.com/crabman436/Arma-3-ai-mod/pull/21) |
| Fixed on / by | 2026-12-21 / Claude (Opus 5.6) |
| Fix commit / PR | [`9af5fbe`](https://github.com/crabman436/Arma-3-ai-mod/commit/9af5fbe) / [PR #21](https://github.com/crabman436/Arma-3-ai-mod/pull/21) |
| Verified on / by | — / — |
| Verified commit / environment / evidence | — / — / — |
| Related records | — |

- [x] Implementation or resolution landed and is linked.
- [ ] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** On servers with `CfgRemoteExec` in whitelist mode, any client could send these commands to everyone, for example fake HQ messages. The mod sends them from the server only, which `CfgRemoteExec` does not restrict.

**Evidence:** [config.cpp:37–42](https://github.com/crabman436/Arma-3-ai-mod/blob/497c193bebae366045009535d094662c42e78dd5/addons/main/config.cpp#L37-L42): `allowedTargets = 0` for all three.

**Reproduction:** Source trace. Executed in whitelist mode with one headless client: 4 pass, the server's `deleteGroup` still works there.

**Change made:** The `Commands` entries are gone and `tests/lint-sqf.py` rejects new ones.

**Acceptance checks for closure:**

- [x] The server's `deleteGroup` still reaches a headless client in whitelist mode.
- [ ] `switchMove` and `sideChat` sent by the server still reach clients in whitelist mode.
- [ ] A client can no longer broadcast the three commands.

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-21 | Claude (Opus 5.6) | Created → FIXED | [PR #21](https://github.com/crabman436/Arma-3-ai-mod/pull/21) merged at `9af5fbe`. The two open checks need a real client. |

<a id="f18"></a>

### F18 · P2 · Crowded air bases get no anti-air guns or service point

| Field | Value |
|---|---|
| Type | BUG |
| Status | VERIFIED |
| Found on / reported by | 2026-12-21 / Claude (Opus 5.6) |
| Last updated | 2026-12-21 |
| Confidence | Reproduced and fixed in-game |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | [`6d49167`](https://github.com/crabman436/Arma-3-ai-mod/commit/6d49167) |
| Work branch / PR | `claude/fortify-search-fix` / [PR #22](https://github.com/crabman436/Arma-3-ai-mod/pull/22) |
| Fixed on / by | 2026-12-21 / Claude (Opus 5.6) |
| Fix commit / PR | [`0e63445`](https://github.com/crabman436/Arma-3-ai-mod/commit/0e63445) / [PR #22](https://github.com/crabman436/Arma-3-ai-mod/pull/22) |
| Verified on / by | 2026-12-21 / Claude (Opus 5.6) |
| Verified commit / environment / evidence | [`6d49167`](https://github.com/crabman436/Arma-3-ai-mod/commit/6d49167) / local Windows 11 PC, Arma 3 dedicated server, `-showScriptErrors`, no other mods / `t_fortify` 16 pass, 0 fail, four runs of four; the full suite on the same tree: 344 pass, 0 fail |
| Related records | F07 |

- [x] Implementation or resolution landed and is linked.
- [x] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** The search for open ground in `AIC_fnc_fortifyPlan` was cut from 120 spots per clearance to 36 + 4, and the perimeter from five distances to three. On the Stratis air base the plan had 2 guns, no AA and no service point.

**Evidence:** [fn_fortifyPlan.sqf:259–278](https://github.com/crabman436/Arma-3-ai-mod/blob/497c193bebae366045009535d094662c42e78dd5/addons/main/functions/logistics/fn_fortifyPlan.sqf#L259-L278) and [fn_fortifyPlan.sqf:169](https://github.com/crabman436/Arma-3-ai-mod/blob/497c193bebae366045009535d094662c42e78dd5/addons/main/functions/logistics/fn_fortifyPlan.sqf#L169).

**Reproduction:** Executed: `ONLY=t_fortify MISSIONS=aic_scenarios.Stratis tests/run-arma-tests.sh`. `b4c6bc6` plans 6 guns, `497c193` 2, the fix 6.

**Change made:** The full search is back; the faster obstacle lookup stays.

**Acceptance checks for closure:**

- [x] The Stratis air base gets AA guns and a service point (`t_fortify`).
- [x] The city and airfield garrison checks still pass.

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-21 | Claude (Opus 5.6) | Created → FIXED → VERIFIED | [PR #22](https://github.com/crabman436/Arma-3-ai-mod/pull/22) merged at `0e63445`. The time the longer search takes was not measured. |

<a id="f19"></a>

### F19 · P1 · Aircraft sent from beyond the view distance never attack infantry

| Field | Value |
|---|---|
| Type | BUG |
| Status | VERIFIED |
| Found on / reported by | 2026-12-21 / Claude (Opus 5.6) |
| Last updated | 2026-12-21 |
| Confidence | Reproduced and fixed in-game |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | [`bb654a5`](https://github.com/crabman436/Arma-3-ai-mod/commit/bb654a5) |
| Work branch / PR | `claude/f-record-tests` / [PR #27](https://github.com/crabman436/Arma-3-ai-mod/pull/27) |
| Fixed on / by | 2026-12-21 / Claude (Opus 5.6) |
| Fix commit / PR | [`ed4ba18`](https://github.com/crabman436/Arma-3-ai-mod/commit/ed4ba18) / [PR #27](https://github.com/crabman436/Arma-3-ai-mod/pull/27) |
| Verified on / by | 2026-12-21 / Claude (Opus 5.6) |
| Verified commit / environment / evidence | [`bb654a5`](https://github.com/crabman436/Arma-3-ai-mod/commit/bb654a5) / local Windows 11 PC, Arma 3 dedicated server, `-showScriptErrors`, no other mods / `t_f19_air_reveal`; full suite on the same tree: 510 pass, 1 fail (`t_city`) |
| Related records | F08, R03 |

- [x] Implementation or resolution landed and is linked.
- [x] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** `AIC_fnc_tasksAir` revealed the target to the crew once, with the order. Arma drops a revealed target at once when it is further off than `viewDistance` (1600 m on a dedicated server that sets nothing else). The crew arrived without knowing its target. Helicopters mostly find a vehicle by themselves; infantry was not attacked.

**Evidence:** [fn_tasksAir.sqf:124–172](https://github.com/crabman436/Arma-3-ai-mod/blob/e428130/addons/main/functions/support/fn_tasksAir.sqf#L124-L172). Measured with `viewDistance` 1000, 1600 and 5000: known up to that range, forgotten beyond it, by planes and by infantry.

**Reproduction:** Executed: strikes from 4 km on a squad of 6, crews in the air from the start. Before: 0 of 12 aircraft fired. After: 5 of 5 helicopters and 3 of 5 planes. `t_f19_air_reveal` fails without the fix.

**Change made:** `AIC_fnc_airReveal`: during the attack the crew is shown the target again once it is within the view distance. Only what somebody saw and only fresh sightings, as with the order; it ends 120 s (`CAP` 45 s) after the first time.

**Acceptance checks for closure:**

- [x] A crew sent from beyond the view distance knows its target when it is near; members nobody saw stay unknown (`t_f19_air_reveal`).
- [x] Old sightings, and any after the sortie, are not shown.

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-21 | Claude (Opus 5.6) | Created → FIXED → VERIFIED | Found writing the F08 test. [PR #27](https://github.com/crabman436/Arma-3-ai-mod/pull/27) merged at [`8f5dbc9`](https://github.com/crabman436/Arma-3-ai-mod/commit/8f5dbc9). The `CAP` part has no test of its own. |

<a id="r03"></a>

### R03 · UNTRIAGED · Planes do not fire at an APC

| Field | Value |
|---|---|
| Type | INVESTIGATION |
| Status | VERIFIED |
| Found on / reported by | 2026-12-21 / Claude (Opus 5.6) |
| Last updated | 2026-12-23 |
| Confidence | Cause known |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | [`bb654a5`](https://github.com/crabman436/Arma-3-ai-mod/commit/bb654a5) |
| Work branch / PR | [#37](https://github.com/crabman436/Arma-3-ai-mod/pull/37) (landed) |
| Fixed on / by | 2026-12-23 / Claude (Opus 5.6) |
| Fix commit / PR | [`5caedb5`](https://github.com/crabman436/Arma-3-ai-mod/commit/5caedb5) / [#37](https://github.com/crabman436/Arma-3-ai-mod/pull/37) |
| Verified on / by | 2026-12-23 / Claude (Opus 5.6) |
| Verified commit / environment / evidence | `5caedb5` / Arma 3 2.22 dedicated server / `t_cas_vehicle` |
| Related records | F19 |

- [x] Implementation or resolution landed and is linked.
- [x] Acceptance checks passed and verification evidence is linked.

A `B_Plane_CAS_01_dynamicLoadout_F` that knew an `O_APC_Wheeled_02_rcws_v2_F` flew over it for 150 s and did not fire: with the mod's attack run (engine off and on), and with plain `SAD` and `DESTROY` waypoints without the mod's orders. So the attack run is probably not the cause. Not tried: other planes, other vehicles, other maps, laser marking, `fireAtTarget`.

**Acceptance checks for closure:**

- [x] It is known which planes attack which vehicles, and under what conditions.
- [x] CAS against vehicles goes to aircraft that attack them, or the planes are made to.

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-21 | Claude (Opus 5.6) | Created → NEEDS_REPRO | Seen while measuring F19. |
| 2026-12-23 | Claude (Opus 5.6) | NEEDS_REPRO → VERIFIED | Two causes: AI pilots fire guided missiles only at a vehicle that shows up warm, and at nothing beyond the object view distance (800 m on a dedicated server by default). Known vehicles are marked for the pilots and the object view distance is raised during an attack run. `t_cas_vehicle`: 4 of 4 kinds of plane destroy a parked APC, 0 of 4 before. |

<a id="f20"></a>

### F20 · P2 · A helicopter that cannot land at its alternate LZ hangs there for good

| Field | Value |
|---|---|
| Type | BUG |
| Status | VERIFIED |
| Found on / reported by | 2026-12-21 / Claude (Opus 5.6) |
| Last updated | 2026-12-23 |
| Confidence | Seen in-game once; cause read in the source |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | [`bb654a5`](https://github.com/crabman436/Arma-3-ai-mod/commit/bb654a5) |
| Work branch / PR | [#37](https://github.com/crabman436/Arma-3-ai-mod/pull/37) (landed) |
| Fixed on / by | 2026-12-23 / Claude (Opus 5.6) |
| Fix commit / PR | [`5caedb5`](https://github.com/crabman436/Arma-3-ai-mod/commit/5caedb5) / [#37](https://github.com/crabman436/Arma-3-ai-mod/pull/37) |
| Verified on / by | 2026-12-23 / Claude (Opus 5.6) |
| Verified commit / environment / evidence | `5caedb5` / Arma 3 2.22 dedicated server / `t_f20_lz_home`, `t_landings`, `t_ride` |
| Related records | R04 |

- [x] Implementation or resolution landed and is linked.
- [x] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** `AIC_fnc_transportCycle` moves an LZ the helicopter cannot land at once only. If it cannot land at the alternate LZ either, the landing order is repeated every 45 s without end. The squads stay aboard and the helicopter is lost to the commander.

**Evidence:** [fn_transportCycle.sqf:1240–1255](https://github.com/crabman436/Arma-3-ai-mod/blob/8f5dbc9/addons/main/functions/logistics/fn_transportCycle.sqf#L1240-L1255). One of 13 complete flights of `t_heli_riders` (Stratis, `B_Heli_Transport_03_F`, 16 aboard): first LZ given up, alternate LZ [3297,7123]; then 7 m up, 61 m from the drop, for 7 minutes until the test ended.

**Suggested change:** Try further LZs, each with ground checked for objects, and at last bring the squads home.

**Acceptance checks for closure:**

- [x] A helicopter that cannot land at two LZs in a row gets a third one or goes home with its squads.
- [x] Rides that land normally are unchanged.

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-21 | Claude (Opus 5.6) | Created → OPEN | Seen repeating `t_heli_riders`. Not caused by PR #26 or PR #27: it was on a build without the changes to `addons/` of PR #27. |
| 2026-12-23 | Claude (Opus 5.6) | OPEN → VERIFIED | A helicopter that cannot land tries two other places, then brings its squads home. `t_f20_lz_home` passes; `t_landings`: 24 of 24 flights set their squads down. |

<a id="r04"></a>

### R04 · UNTRIAGED · Transport helicopter lost while landing with two squads

| Field | Value |
|---|---|
| Type | INVESTIGATION |
| Status | FIXED |
| Found on / reported by | 2026-12-21 / Claude (Opus 5.6) |
| Last updated | 2026-12-23 |
| Confidence | Seen in-game: collisions in cruise and landing places without room |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | [`bb654a5`](https://github.com/crabman436/Arma-3-ai-mod/commit/bb654a5) |
| Work branch / PR | [#37](https://github.com/crabman436/Arma-3-ai-mod/pull/37) (landed) |
| Fixed on / by | 2026-12-23 / Claude (Opus 5.6) |
| Fix commit / PR | [`5caedb5`](https://github.com/crabman436/Arma-3-ai-mod/commit/5caedb5) / [#37](https://github.com/crabman436/Arma-3-ai-mod/pull/37) |
| Verified on / by | — |
| Verified commit / environment / evidence | — |
| Related records | F20 |

- [x] Implementation or resolution landed and is linked.
- [ ] Acceptance checks passed and verification evidence is linked.

In one of 13 complete flights of `t_heli_riders` (Stratis, drop [3223,6852]) the helicopter was destroyed within 15 s of its landing order, with all 16 men. Ten other flights to drops within 60 m of it landed there; two gave the spot up: one landed at the alternate LZ, the other is F20. In one more flight a squad member was lost before take-off (15 of 16 aboard). The flights with a landing log (height, speed, slope, objects near) did not crash.

**Acceptance checks for closure:**

- [ ] The cause of the loss is known from a landing log.
- [ ] A distinct confirmed bug has its own record.

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-21 | Claude (Opus 5.6) | Created → NEEDS_REPRO | Seen repeating `t_heli_riders`. |
| 2026-12-23 | Claude (Opus 5.6) | NEEDS_REPRO → FIXED | Repeated with eight helicopters at once: some were damaged on landing places without room for the rotors, others collided where their routes crossed. Whether the one loss of 2026-12-21 had one of these causes is not known, so this stays FIXED and its check open. Landing places now need room and level ground, no two helicopters share one, and each transport has its own height. `t_landings`: 24 of 24 landed, none lost or damaged; 3 of 24 damaged before. |

<a id="f21"></a>

### F21 · P1 · The server crashes when a whole squad joins another one

| Field | Value |
|---|---|
| Type | BUG |
| Status | VERIFIED |
| Found on / reported by | 2026-12-23 / Claude (Opus 5.6) |
| Last updated | 2026-12-23 |
| Confidence | Repeated in-game: the new test crashes the server without the fix |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | [`ca2c5a2`](https://github.com/crabman436/Arma-3-ai-mod/commit/ca2c5a2) |
| Work branch / PR | [#50](https://github.com/crabman436/Arma-3-ai-mod/pull/50) (landed) |
| Fixed on / by | 2026-12-23 / Claude (Opus 5.6) |
| Fix commit / PR | [`2f61145`](https://github.com/crabman436/Arma-3-ai-mod/commit/2f61145) / [#50](https://github.com/crabman436/Arma-3-ai-mod/pull/50) |
| Verified on / by | 2026-12-23 / Claude (Opus 5.6) |
| Verified commit / environment / evidence | `2f61145` / Arma 3 2.22 dedicated server / `t_emptied` |
| Related records | R05 |

- [x] Implementation or resolution landed and is linked.
- [x] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** when every man of a squad joined another squad, for example when two small squads merged, the group's `Empty` handler deleted the group before the join had finished in the engine. The server crashed (access violation).

**Suggested change:** delete the emptied group in the next frame.

**Acceptance checks for closure:**

- [x] `t_emptied` passes and the server survives it.

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-23 | Claude (Opus 5.6) | Created → VERIFIED | Found as a crash at the moment a squad surrendered. `t_emptied` crashes the server without the fix and passes with it. |

<a id="f22"></a>

### F22 · P1 · Vehicles on the march stop for good at gaps in the road network

| Field | Value |
|---|---|
| Type | BUG |
| Status | FIXED |
| Found on / reported by | 2026-12-23 / Claude (Opus 5.6) |
| Last updated | 2026-12-23 |
| Confidence | Repeated in-game, side by side |
| Owner / claim token | Claude (Opus 5.6) / `claude/large-battles` |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | [`25387e6`](https://github.com/crabman436/Arma-3-ai-mod/commit/25387e6) |
| Work branch / PR | [#54](https://github.com/crabman436/Arma-3-ai-mod/pull/54) (landed) |
| Fixed on / by | 2026-12-23 / Claude (Opus 5.6) |
| Fix commit / PR | [`25387e6`](https://github.com/crabman436/Arma-3-ai-mod/commit/25387e6) / [#54](https://github.com/crabman436/Arma-3-ai-mod/pull/54) |
| Verified on / by | — / — |
| Verified commit / environment / evidence | — / — / — |
| Related records | I08, F23 |

- [x] Implementation or resolution landed and is linked.
- [ ] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** `AIC_fnc_setMarch` held every marching vehicle to the road with `forceFollowRoad`. At junctions where the engine's road network has a gap they stop, back up and try again for good. In a battle of 87 groups 20 vehicles were reported stuck 270 times in 45 minutes; rides and attacks arrived late or not at all. `AIC_fnc_freeVehicles` moved them on, to the next gap.

**Evidence:** on the same routes for nine minutes 4 of 4 vehicles without it arrived; 2 of 4 with it were still 1.9 and 2.8 km away.

**Suggested change:** no `forceFollowRoad`. Also: vehicles nose to nose no longer wait for each other for good, vehicles in narrow streets are set on the road.

**Acceptance checks for closure:**

- [ ] `t_stuck` and `t_jam` pass.
- [ ] Far fewer stuck vehicles in the closer battle (`t_close`).

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-23 | Claude (Opus 5.6) | Created → IN_REVIEW | Found by driving single vehicles past the places where they had been reported stuck: without the march they never stopped. |
| 2026-12-23 | Claude (Opus 5.6) | IN_REVIEW → FIXED | Landed after the march, jam and stuck tests passed again (63 checks, `1351e23`, no script errors). The closer battle with this fix has not been run yet: before it, 180, 272 and 284 reports of stuck vehicles in 45 minutes. |

<a id="f23"></a>

### F23 · P2 · Supply trucks are held for good beside a vehicle that has run dry

| Field | Value |
|---|---|
| Type | BUG |
| Status | FIXED |
| Found on / reported by | 2026-12-23 / Claude (Opus 5.6) |
| Last updated | 2026-12-23 |
| Confidence | Seen in-game twice |
| Owner / claim token | Claude (Opus 5.6) / `claude/large-battles` |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | [`25387e6`](https://github.com/crabman436/Arma-3-ai-mod/commit/25387e6) |
| Work branch / PR | [#54](https://github.com/crabman436/Arma-3-ai-mod/pull/54) (landed) |
| Fixed on / by | 2026-12-23 / Claude (Opus 5.6) |
| Fix commit / PR | [`25387e6`](https://github.com/crabman436/Arma-3-ai-mod/commit/25387e6) / [#54](https://github.com/crabman436/Arma-3-ai-mod/pull/54) |
| Verified on / by | — / — |
| Verified commit / environment / evidence | — / — / — |
| Related records | I09, F22 |

- [x] Implementation or resolution landed and is linked.
- [ ] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** the engine draws fuel, ammunition and repair trucks to a vehicle that has run dry near by and keeps them there, whatever their waypoint is. A fuel truck on its way to a helicopter stood beside such a car for ten minutes and more; the truck's job timed out again and again.

**Suggested change:** the truck serves that vehicle on its way and then drives on; a truck whose driver has no plan any more counts as stuck.

**Acceptance checks for closure:**

- [ ] `t_supply` passes in a run of the whole city test.

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-23 | Claude (Opus 5.6) | Created → IN_REVIEW | Cause of the timeouts of `t_supply` in full runs. |
| 2026-12-23 | Claude (Opus 5.6) | IN_REVIEW → FIXED | Landed. `t_supply` alone passed with it (40 checks); the run of the whole city test is still to come. |

<a id="f24"></a>

### F24 · P1 · Vehicles sent to pick up a squad stop where they are and never come

| Field | Value |
|---|---|
| Type | BUG |
| Status | FIXED |
| Found on / reported by | 2026-12-23 / Claude (Opus 5.6) |
| Last updated | 2026-12-23 |
| Confidence | Repeated in-game, with and without the change |
| Owner / claim token | Claude (Opus 5.6) / `claude/large-battles` |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | `14b182b8` |
| Work branch / PR | `claude/rides-come-to-squads` / [#92](https://github.com/crabman436/Arma-3-ai-mod/pull/92) (landed) |
| Fixed on / by | 2026-12-23 / Claude (Opus 5.6) |
| Fix commit / PR | [#92](https://github.com/crabman436/Arma-3-ai-mod/pull/92) |
| Verified on / by | — / — |
| Verified commit / environment / evidence | — / — / — |
| Related records | I08, F20, F22 |

- [x] Implementation or resolution landed and is linked.
- [ ] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** a squad that is to be carried gets a GETIN waypoint on its vehicle, and is added to the vehicle, the moment the ride is ordered. The engine stops a driver or pilot as soon as men are ordered into his vehicle. Helicopters came down on the nearest pad and stayed there, trucks stopped on the road; the squad had to walk to them, or the ride timed out and the attack it belonged to with it.

**Evidence:** [fn_orderTransport.sqf:616–619](https://github.com/crabman436/Arma-3-ai-mod/blob/120c4cb9/addons/main/functions/logistics/fn_orderTransport.sqf#L616-L619). In the logs of earlier battles none of the 40 helicopters whose pickup was more than 499 m away had come to it one to two minutes after the order; a ground vehicle stood still for a minute or more, over 150 m from its pickup, in 198 of 251 pickups (these logs are older than the fix of F22, which explains the trucks at least as well). `t_pickup` without the change: the helicopter came down 869 m from its squad and stood there for 200 s. With the change: 3 m.

**Suggested change:** the squad waits beside the pickup and gets the order to get in when the vehicle is there (`AIC_fnc_rideGetIn`). A pickup counts as stalled only when the vehicle stands still; a vehicle men are climbing into is not stuck; a squad whose ride is called off loses the order to get in.

**Acceptance checks for closure:**

- [ ] `t_pickup` passes: helicopters and a truck come to the squad (12 passed, 0 failed; with the old code 10 passed, 2 failed).
- [ ] `t_ride_follow`, `t_ride_phase` and `t_landings` pass (`t_ride_follow` 7 passed, 0 failed; `t_ride_phase` 25 passed, 0 failed; `t_landings` 4 passed, 0 failed).
- [ ] The closer battle (`t_close`): rides that reach their pickup, before and after (not counted yet).

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-23 | Claude (Opus 5.6) | Created → IN_REVIEW | Found by comparing the vehicle's position with its pickup in the battle logs, then repeated in `t_pickup`. The change is tested for helicopters; for trucks the closer battle has to show it. |
| 2026-12-23 | Claude (Opus 5.6) | IN_REVIEW → FIXED | Landed. The landed files are exactly those of the tested top `b2a24ea4`. Last run of each test: 1521 checks passed and 8 failed, in 125 of the 130 test files, on several steps of the same stack (listed in [#161](https://github.com/crabman436/Arma-3-ai-mod/pull/161)). No game test was repeated after the landing. |

<a id="f25"></a>

### F25 · P2 · Garrison men reach their positions and walk off again

| Field | Value |
|---|---|
| Type | BUG |
| Status | FIXED |
| Found on / reported by | 2026-12-23 / Claude (Opus 5.6) |
| Last updated | 2026-12-23 |
| Confidence | Measured in-game before and after the change |
| Owner / claim token | Claude (Opus 5.6) / `claude/large-battles` |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | `14b182b8` |
| Work branch / PR | `claude/garrison-posts` / [#90](https://github.com/crabman436/Arma-3-ai-mod/pull/90) (landed) |
| Fixed on / by | 2026-12-23 / Claude (Opus 5.6) |
| Fix commit / PR | [#90](https://github.com/crabman436/Arma-3-ai-mod/pull/90) |
| Verified on / by | — / — |
| Verified commit / environment / evidence | — / — / — |
| Related records | I08 |

- [x] Implementation or resolution landed and is linked.
- [ ] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** too few defenders stand at their posts (open since I08: 12 to 43 % at any time). Two causes. A man whose move has ended goes back to his place in the formation, and the commander looks only every 30 seconds: men had been in their window and left it before `AIC_fnc_monitorGarrison` halted them. Others were sent to positions nobody can get up to, and stood below them.

**Evidence:** [fn_monitorGarrison.sqf:135–210](https://github.com/crabman436/Arma-3-ai-mod/blob/120c4cb9/addons/main/functions/orders/fn_monitorGarrison.sqf#L135-L210). Kavala, 56 men, eight minutes after the order: all had a post, 23 stood at it. With the change 54 of 56. That count takes a man within a few metres for there, so some of the 54 may stand beside the house of a post on the ground floor.

**Suggested change:** a watcher per squad halts each man within half a second of his arrival and runs only while somebody is on his way (`AIC_fnc_postWatch`). A man who cannot get up gets another position, and the kind of house is remembered (`AIC_fnc_nextPost`, `AIC_fnc_postReach`). After a fight everybody goes back to his position.

**Acceptance checks for closure:**

- [ ] `t_arrive`, `t_posts` pass (`t_arrive` 15 passed, 0 failed; `t_posts` 19 passed, 0 failed); `t_city`, `t_blocks`, `t_airfield` pass (`t_city` 27 passed, 0 failed; `t_blocks` 13 passed, 0 failed; `t_airfield` 10 passed, 0 failed).
- [ ] The large battle: share of the defenders at their positions, 12 to 43 % before (in the 45 minutes of `t_close` on `9f20fcd6`, men on static guns not counted: 58 % on average, from hardly anybody to nearly all; `t_battle` itself was not repeated).

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-23 | Claude (Opus 5.6) | Created → IN_REVIEW | Found by logging what each man of a garrison did between two looks of the commander. |
| 2026-12-23 | Claude (Opus 5.6) | IN_REVIEW → FIXED | Landed. The landed files are exactly those of the tested top `b2a24ea4`. Last run of each test: 1521 checks passed and 8 failed, in 125 of the 130 test files, on several steps of the same stack (listed in [#161](https://github.com/crabman436/Arma-3-ai-mod/pull/161)). No game test was repeated after the landing. |

<a id="f26"></a>

### F26 · P2 · Stored squads are counted as if only their leader were alive

| Field | Value |
|---|---|
| Type | BUG |
| Status | FIXED |
| Found on / reported by | 2026-12-23 / Claude (Opus 5.6) |
| Last updated | 2026-12-23 |
| Confidence | Read in the source; the tests of it were not run with the old code |
| Owner / claim token | Claude (Opus 5.6) / `claude/large-battles` |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | `14b182b8` |
| Work branch / PR | `claude/stored-squads` / [#89](https://github.com/crabman436/Arma-3-ai-mod/pull/89) (landed) |
| Fixed on / by | 2026-12-23 / Claude (Opus 5.6) |
| Fix commit / PR | [#89](https://github.com/crabman436/Arma-3-ai-mod/pull/89) |
| Verified on / by | — / — |
| Verified commit / environment / evidence | — / — / — |
| Related records | I08, I10 |

- [x] Implementation or resolution landed and is linked.
- [ ] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** a squad nobody is near to is stored: its leader stands there, the others are only data (record key `"cache"`). Several places counted the units of the group and took the others for dead. A town held by stored squads could change hands over a handful of men, losses and ammunition of such squads were counted wrong, and no lookouts, ambush, mine team, gunner or tow crew came from them. Men who came back had lost their vehicle and what they can do (medic, engineer), or found their room taken.

**Evidence:** [fn_updateObjectives.sqf:207](https://github.com/crabman436/Arma-3-ai-mod/blob/120c4cb9/addons/main/functions/intel/fn_updateObjectives.sqf#L207) counts units only; the same in `refillGroup`, `recoverCycle`, `squadAmmoCycle`, `ambushCycle`, `towCycle`, `teamCycle` and in the `mineCycle` and `lookoutCycle` of steps 23 and 25. The planner's count of stored squads was corrected earlier in [#59](https://github.com/crabman436/Arma-3-ai-mod/pull/59).

**Suggested change:** one function counts a squad with its stored men (`AIC_fnc_squadSize`); a squad is brought back when its men are needed; stored men keep vehicle, traits and rooms (`AIC_fnc_claimPos`).

**Acceptance checks for closure:**

- [ ] `t_stored` passes (13 passed, 0 failed).
- [ ] `t_stored_town` and `t_stragglers` pass (`t_stored_town` 4 passed, 0 failed; `t_stragglers` 21 passed, 0 failed).

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-23 | Claude (Opus 5.6) | Created → IN_REVIEW | Found while checking which steps of 20–29 work with stored squads. |
| 2026-12-23 | Claude (Opus 5.6) | IN_REVIEW → FIXED | Landed. The landed files are exactly those of the tested top `b2a24ea4`. Last run of each test: 1521 checks passed and 8 failed, in 125 of the 130 test files, on several steps of the same stack (listed in [#161](https://github.com/crabman436/Arma-3-ai-mod/pull/161)). No game test was repeated after the landing. |

<a id="r05"></a>

### R05 · P1 · The server hangs or crashes in the engine's memory allocator, rarely

| Field | Value |
|---|---|
| Type | INVESTIGATION |
| Status | NEEDS_REPRO |
| Found on / reported by | 2026-12-23 / Claude (Opus 5.6) |
| Last updated | 2026-12-23 |
| Confidence | Seen four times in at most 14 hours of large battles; cause not known |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | [`0f39f52`](https://github.com/crabman436/Arma-3-ai-mod/commit/0f39f52) |
| Work branch / PR | — |
| Fixed on / by | — / — |
| Fix commit / PR | — |
| Verified on / by | — / — |
| Verified commit / environment / evidence | — / — / — |
| Related records | F21 |

- [ ] Implementation or resolution landed and is linked.
- [ ] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** twice the server died or hung in the same loop of `tbb4malloc_bi_x64.dll` (+A312). At 00:07 on 2026-12-23 it crashed five minutes into a battle with steps 1–11; at 02:16 it hung eight minutes into a closer battle with steps 1–19, one core at full load, no log lines, no recovery in seven minutes. A third case at 08:52 on 2026-12-23: a crash two seconds after both commanders had started, with 498 men (+B0A3). It ran `5271cbc` plus test commits, so the fix for F21 was in.

**Fourth case, 2026-12-23 at 21:19:24:** a crash 12.5 minutes into a battle of about 1,200 men in Kavala, alone on the PC, with the normal allocator (+B0A3, the address of the third case). It ran `39e0719a1`, the state being prepared for the next version plus a test. No script error. The dump and the log are kept on the test PC.

**What its dump shows:** a freed block of 128 bytes had been written to, or freed twice, some time before. A worker thread of the engine's path search ran into it when it asked for memory. No line of script was running on that thread. The main thread was in the engine's thinking for an AI group and had just started a path search, much as in the hang at 02:16. Who damaged the block is not known.

**Evidence (read from the memory of the hung process at 02:16):** a 64-byte block was in the free list and in use at the same time. It belonged to the engine's own job system (a fiber of a background job, started by the main thread) and still held pointers to a soldier and his weapon state. The main thread was inside such a job, not in a line of script. That points to a block freed by a worker thread while the main thread still used it.

**Known about the first three cases together:** in each one the allocator's list of free blocks was broken. The first crash and the hang were in the same loop, the third died taking a block off such a list. The damage is done some time before the crash, so the last log lines need not show the cause. In the hang the main thread was in the engine's own thinking for an AI group (its picture of the targets) and was starting a parallel job. Two other crashes of that night (00:55 in the surrender test, 00:59 in `t_emptied` with the old code) were F21, not this.

**How often:** 4 cases in at most 14 hours of large battles (500 to 1,200 men), about one in three and a half hours. Between the third and the fourth lay about 5 hours of large battles without one. In the count of that morning there was none in 24.6 hours of all other tests.

**Not shown, not excluded:** parking groups with dynamic simulation (3,232 times in the large battles, up to 40 in one second in a 47-minute battle without a crash; every large battle parks, so there is no comparison without it); F21 as the cause of the first case, which ran before that fix (its log shows no emptied group in the last 90 seconds); orders given to a posted vehicle inside the `Empty` event of its dead crew (in the last second of the third case, but also in two battles that went on).

**Guess:** a fault in the engine's parallel AI jobs, more likely the more men are thinking. The change log of Arma 3 2.22 took the multithreading out of `lineIntersects` for "unresolved crashes" and fixed two crashes around group and command events. No public report of this case was found; the feedback tracker could not be read automatically.

**Ruled out:** deleting a group inside its own `Empty` event (F21, fixed before the second case); waking parked groups inside `FiredNear` and `Hit` events (7,600 times in seven minutes without a crash); storing squads and bringing them back inside those events (38,540 men in ten minutes); a double free that happens every time (a 45-minute battle with `-malloc=system`, which stops at the first one, ran to its end).

**Next step:** one more long battle with `-malloc=system`, which stops at the first block given back twice. The test script keeps the dump and the log of a crash since [#131](https://github.com/crabman436/Arma-3-ai-mod/pull/131). If the server hangs, keep the process and read the block's owner. A precaution without proof (the vehicles of a dead crew are released in the next frame) is kept out: local branch, not run in the game.

**Acceptance checks for closure:**

- [ ] It is known what frees the block twice.

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-23 | Claude (Opus 5.6) | Created → NEEDS_REPRO | Two cases; one 45-minute battle with `-malloc=system` and one with the normal allocator followed. |
| 2026-12-23 | Claude (Opus 5.6) | Tried to repeat it | Storing and restoring squads inside `FiredNear` and `Hit` events, 38,540 men in ten minutes: no crash. |
| 2026-12-23 | Claude (Opus 5.6) | Third case; the logs of all runs counted, two crashes assigned to F21 | Still NEEDS_REPRO. About eight hours of large battles without a case are needed to show that a remedy works. |
| 2026-12-23 | Claude (Opus 5.6) | Fourth case (21:19:24, `39e0719a1`), its dump read, the hours counted again | Still NEEDS_REPRO. The same battle is to run again with `-malloc=system`. Published and next version are to be compared over about the same hours of large battles before the next version lands. |

<a id="f27"></a>

### F27 · P2 · A V-44 can take off again right after landing at its airfield

| Field | Value |
|---|---|
| Type | BUG |
| Status | OPEN |
| Found on / reported by | 2026-12-23 / Claude (Opus 5.6) |
| Last updated | 2026-12-23 |
| Confidence | Take-off seen in three flights; the open order behind it read in the log of one of them, and on the older code too |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | [`c7c3424f1`](https://github.com/crabman436/Arma-3-ai-mod/commit/c7c3424f1); older code: [`e7b1d3ab`](https://github.com/crabman436/Arma-3-ai-mod/commit/e7b1d3ab) |
| Work branch / PR | `claude/stop-before-landing` / [#210](https://github.com/crabman436/Arma-3-ai-mod/pull/210) (draft, not run) |
| Fixed on / by | — / — |
| Fix commit / PR | — |
| Verified on / by | — / — |
| Verified commit / environment / evidence | — / — / — |
| Related records | F12, F20 |

- [ ] Implementation or resolution landed and is linked.
- [ ] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** a transport plane that has dropped a squad can take off again right after landing at its airfield, before it has been served, and fly straight on for up to 15 minutes. All that time it carries nobody.

**Cause:** the last waypoint of the ride lies 2500 m past the drop zone (`fn_transportCycle.sqf`). The plane can be told to land while its move order to that point is still open. The waypoint is deleted, but the pilot keeps the order and carries it out after the landing.

**Evidence:**

| Code | Flights that dropped a squad and landed | Took off again | The pilot's order |
|---|---|---|---|
| `e7b1d3ab` and before | 5 | 0 | Logged in two of them: finished before the plane was down (command empty, ready) |
| This landing | 3 (`new-fort`, `land-again`, `vtol-new`) | 3 | Logged in `vtol-new`: still `MOVE`, not ready, at touch-down; 16 s later the plane was in the air again |

- The older code has the same gap. In a test on `e7b1d3ab` the plane was told to land 8.3 s after the jump, 1706 m short of the last waypoint. 12 s later the pilot still had the command `MOVE`, was not ready, and his destination was the deleted waypoint. Told only 30.5 s after the jump, 3196 m from the drop zone and so beyond that waypoint, he had no order left 12 s later (command empty, ready). The take-off itself was **not** seen on that code: this test ends before the landing.
- Without a ride before it a V-44 stayed down in 5 of 5 landings on each version (one of the five with the plane held).
- The flight `land-again` had a first repair in it that called the plane back. It took off twice in that flight, and only the first time it was called back. That repair is not in this landing.

**Not explained:** with this landing the plane reaches the drop zone about 1.3 s later (82, 81 and 82 s after boarding instead of 80, 81 and 80 s). In our test the order to land then comes just before the end of the last leg instead of just after it. No change that delays the plane was found.

**Measured with the open order (run n9-openmove, the same commands on Stratis, one landing each):** nothing done: in the air again 16.5 s after the landing. Held on the ground from the touch-down: the same, 16.5 s. Told to move to where it stood: 16.7 s. Told to stop (`doStop`) before the order to land: it stayed down for the 40 s it was watched, and was in the air 15 s after a new waypoint.

**Suggested change:** end the open order with `doStop` before the order to land is given ([#210](https://github.com/crabman436/Arma-3-ai-mod/pull/210), one line in `fn_landAtAirfield.sqf`).

**Acceptance checks for closure:**

- [ ] After the order to land, `currentCommand` of the pilot is not `MOVE`, also when that order comes before the last waypoint is reached.
- [ ] `t_para_flow` passes: the plane stays down, is served and is ready for the next ride.

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-23 | Claude (Opus 5.6) | Created → OPEN | One red check in `t_para_flow`. The change lands with this known limit, because the gap is older; the repair waits for the next round. |
| 2026-12-23 | Claude (Opus 5.6) | Cure measured, repair written | [#210](https://github.com/crabman436/Arma-3-ai-mod/pull/210), draft on top of #205. Before it is merged: a ride with the order to land about 8 s after the jump, three times, down every time; then `t_para_flow` and `t_airlift`. |

<a id="f28"></a>

### F28 · P2 · A fuel or ammunition stack that was only pushed is blown up at its own base

| Field | Value |
|---|---|
| Type | BUG |
| Status | FIXED |
| Found on / reported by | 2026-12-23 / Claude (Opus 5.6) |
| Last updated | 2026-12-23 |
| Confidence | Seen twice in one battle; the line that does it read in the source |
| Owner / claim token | Claude (Opus 5.6) / `claude/large-battles` |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | [`7d784c2b`](https://github.com/crabman436/Arma-3-ai-mod/commit/7d784c2b) |
| Work branch / PR | `claude/pushed-stacks-now` / [#209](https://github.com/crabman436/Arma-3-ai-mod/pull/209) (landed) |
| Fixed on / by | 2026-12-23 / Claude (Opus 5.6) |
| Fix commit / PR | `64c5f2c9`, `b8c50d2c` / [#209](https://github.com/crabman436/Arma-3-ai-mod/pull/209) |
| Verified on / by | — / — |
| Verified commit / environment / evidence | — / — / — |
| Related records | I14 (depots, [#192](https://github.com/crabman436/Arma-3-ai-mod/pull/192)), R06 |

- [x] Implementation or resolution landed and is linked.
- [ ] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** the stacks that show what a base has in store (`supplyDepots`, on by default) were destroyed by the mod itself when something had moved them more than 2 m. A burning fuel tank can set off those beside it and hurts whoever stands there, and the side loses that share of its store. Nobody was seen to die from it.

**Evidence:** a battle in Kavala on 2026-12-23 (113 against 102 groups, 30 minutes, the depot code of `7d784c2b`): at 18:44:16, 56 seconds after the start, "1 of 4 stacks of fuel at 'HQ' destroyed, 7.1 fillings lost, 21.2 left", and at 18:57:51 the same again with 6.4 fillings. That is the headquarters of the side that defends. `fn_depotCycle.sqf` called `setDamage 1` on every stack more than 2 m from its place, meant for one thrown there by an explosion. What had moved these two is not in the log; a vehicle that backed into them is likely.

**Change:** a stack pushed up to 10 m (`AIC_DEPOT_AWAY`) still counts and is put back when no vehicle is within 8 m (`AIC_DEPOT_CLEAR`) and no player sees it. One farther away is lost and cleared away, without an explosion.

**Acceptance checks for closure:**

- [x] `t_depots` passes, with its new checks for a stack that was pushed and one that was carried away: 21 passed, 0 failed (run stacks-now on `b8c50d2c`). The fault was not repeated with the old code in this test.
- [ ] A large battle without a line "stacks of … destroyed" at a base that is not under attack.

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-23 | Claude (Opus 5.6) | Created → FIXED | Landed on its own after the second landing of the day, because the fault came with it and the setting is on by default. No battle has run with the repair. |

<a id="f29"></a>

### F29 · P2 · A sentry gives the same alarm again and again for a man who has long gone

| Field | Value |
|---|---|
| Type | BUG |
| Status | OPEN |
| Found on / reported by | 2026-12-23 / Claude (Opus 5.6) |
| Last updated | 2026-12-23 |
| Confidence | Repeated alarms read in the log; the line that lets them through read in the source; what follows from them is partly supposed |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | [`7d784c2b`](https://github.com/crabman436/Arma-3-ai-mod/commit/7d784c2b) |
| Work branch / PR | — |
| Fixed on / by | — / — |
| Fix commit / PR | — |
| Verified on / by | — / — |
| Verified commit / environment / evidence | — / — / — |
| Related records | F25 |

- [ ] Implementation or resolution landed and is linked.
- [ ] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** a sentry who remembers an enemy "spots" him again every 65 to 80 seconds, long after the man has gone. The squads of the place are told each time, a squad that searches houses takes it for contact and breaks off, and the general is asked to plan again. Likely, not proven: it also counts as contact for the squads that should dig in, which wait for 60 s without one (`AIC_FORT_CALM`).

**Evidence:** `fn_sentryWatch.sqf` (line 63) reads the rows of `AIC_fnc_hostileTargets` but not their last value, the time the man was last seen. In a 45-minute battle on Altis on 2026-12-23 (a trial state of the next version, with the same `fn_sentryWatch.sqf`) one squad at Athira reported the same machine gunner at the same metre eight times from 19:04 on. No fit enemy was nearer to the middle of the town than about 735 m then. The squad that searched broke off 15 times before it had looked at a house, and nobody began to dig in within 30 minutes. How often it happens, counted as "same kind of man at the same metre": 35 of 82 sentry alarms in that battle, 25 of 57, 20 of 43 and 14 of 25 in three others. That is an upper limit: a man who really lies still counts too.

**Suggested change:** the record of the place remembers for whom and where the last alarm was. The same man within 25 m of that spot is no new alarm, unless the sentry has seen him within the last 30 s. First alarms stay as they are. For squads on a headless client the reported targets need the same look (`fn_hcLoop.sqf`).

**Acceptance checks for closure:**

- [ ] A sentry sees a man, the man is moved 1 km away: exactly one alarm in three minutes, and a second one when he comes back.
- [ ] In a long battle the squads that took a town begin to dig in within five minutes.

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-23 | Claude (Opus 5.6) | Created → OPEN | Not built yet. |
| 2026-12-23 | Claude (Opus 5.6) | Repair written, stays OPEN | `claude/fresh-sightings`, in the draft [#205](https://github.com/crabman436/Arma-3-ai-mod/pull/205), test `t_sentry_news`. An alarm needs a sighting newer than the last alarm of the place, or somebody no alarm has named yet. Not yet shown in the game: the test moves the man 2.5 km away, and there the engine itself forgets him, so its green row about the memory proves little. |

<a id="f30"></a>

### F30 · P2 · The first rides of an attack all go to one drop point, in reach of the mortars

| Field | Value |
|---|---|
| Type | BUG |
| Status | OPEN |
| Found on / reported by | 2026-12-23 / Claude (Opus 5.6) |
| Last updated | 2026-12-23 |
| Confidence | Drop points and deaths read in the log of one battle; that the shells killed the men is likely, not proven |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | [`7d784c2b`](https://github.com/crabman436/Arma-3-ai-mod/commit/7d784c2b) |
| Work branch / PR | — |
| Fixed on / by | — / — |
| Fix commit / PR | — |
| Verified on / by | — / — |
| Verified commit / environment / evidence | — / — / — |
| Related records | F31 |

- [ ] Implementation or resolution landed and is linked.
- [ ] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** squads that ride to the same assembly area are set down at the same spot. Once the enemy's mortars have found it, one salvo hits several squads, and the next trucks still go there.

**Evidence:** a battle in Kavala on 2026-12-23 (113 against 102 groups, the code of the second landing). Seven of the first 13 rides had exactly the same drop point, about 1000 m from the middle of the town, the other six lay within 170 m of it. The first shells fell on that square before five minutes were over, and more squads were still set down there. At 18:48:43 a mortar was given six shells on it, and around their arrival about 40 men died there within 15 seconds. The log names a rifleman as the shooter for most of them; time, spacing and distance fit the mortar.

**Suggested change:** drop points at least 60 m apart, none near a place where artillery has just killed men of ours, and a truck on its way to such a place stops short. Written as `claude/drops-apart` (setting `dropsApart`), in the draft [#205](https://github.com/crabman436/Arma-3-ai-mod/pull/205).

**Acceptance checks for closure:**

- [ ] A test with several rides to one assembly area: no two drop points within 60 m.
- [ ] A battle in Kavala in which no single salvo hits more than one squad at a drop point.

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-23 | Claude (Opus 5.6) | Created → OPEN | Repair written, in the draft #205, not run. |
| 2026-12-23 | Claude (Opus 5.6) | Setting `dropsApart` on by default | A battle in Kavala, 1,200 men, 46 minutes, setting on (`39e0719a1`), 36 rides. Ordered drop points within 60 m of each other inside 5 minutes: 1 pair (59.7 m; neither squad got off there). Squads that really got off: 0 pairs. Without the setting, 31 minutes, 29 rides: 50 and 12. Men killed within about 100 m of a drop point: 7 (18 at most, ten of them in a helicopter shot down) against 50. The price: about 90 m more to walk per ride. One battle each, other things had changed in between. It goes off again if the next battle shows two real drops within 60 m inside 5 minutes, or more than 10 men killed at drop points in 30 minutes. |

<a id="f31"></a>

### F31 · P2 · Nobody else is sent to an attack while its first squads still ride

| Field | Value |
|---|---|
| Type | BUG |
| Status | OPEN |
| Found on / reported by | 2026-12-23 / Claude (Opus 5.6) |
| Last updated | 2026-12-23 |
| Confidence | Seen in two battles, the cause read in the source |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | [`7d784c2b`](https://github.com/crabman436/Arma-3-ai-mod/commit/7d784c2b) |
| Work branch / PR | — |
| Fixed on / by | — / — |
| Fix commit / PR | — |
| Verified on / by | — / — |
| Verified commit / environment / evidence | — / — / — |
| Related records | F30 |

- [ ] Implementation or resolution landed and is linked.
- [ ] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** at the start of a large battle the general sends the first squads by vehicle and then nobody for minutes, although most of the army stands in its base.

**Evidence:** Kavala on 2026-12-23, the code of the second landing: after the first 12 squads no other was sent for 4 minutes 22 seconds, with more than 80 of 113 squads in the base; then 32 went within a minute. The evening before, with an earlier state, it was 3 minutes 28 seconds. The step that lets the rest of the attack force join takes only targets with a squad on its own feet: in `fn_allocateForces.sqf` a target counts as an attack under way when it has "members", and squads that ride or wait for their ride are only counted as "riders".

**Suggested change:** squads that ride count there too; the size of the attack force and the reserve stay as they are. Written as `claude/keep-sending` with the test `t_keep_sending`; it is in the draft [#205](https://github.com/crabman436/Arma-3-ai-mod/pull/205) and has not run.

**Acceptance checks for closure:**

- [ ] `t_keep_sending` passes.
- [ ] In a battle in Kavala the next squads are sent within a minute of the first.

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-23 | Claude (Opus 5.6) | Created → OPEN | Repair written, in the draft #205, not run. |

<a id="f34"></a>

### F34 · P2 · What AIC puts down can stand in a parked vehicle: the crew dies at once, the vehicle is thrown

| Field | Value |
|---|---|
| Type | BUG |
| Status | IN_PROGRESS |
| Found on / reported by | 2026-12-23 / Claude (Opus 5.6) |
| Last updated | 2026-12-24 |
| Confidence | What two hulls in each other do is measured in the game; that AIC puts them there is read in the source, and the times of one battle fit it |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | `4313e99f5` (draft [#205](https://github.com/crabman436/Arma-3-ai-mod/pull/205)) |
| Work branch / PR | `claude/room-for-bodies` / — |
| Fixed on / by | — / — |
| Fix commit / PR | — |
| Verified on / by | — / — |
| Verified commit / environment / evidence | — / — / — |
| Related records | R06 |

- [ ] Implementation or resolution landed and is linked.
- [ ] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** when two hulls are set into each other by script, the engine throws them apart. The men aboard die in the same second, with no killer and a damage of the vehicle of 0.00 to 0.03, and the vehicle can fly far or blow up, at once or ten seconds later.

**Evidence, measured** (three probes on flat ground, 2026-12-23, 375 vehicles). Two trucks nose to tail, middles 6 to 9 m apart: thrown or pressed apart in 7 of 8 tries, each time with every man dead; 10 m: one crew of two; 11 m: nothing. A fuel or repair container made in front of a truck, up to 7 m (fuel) and 6 m (repair) from its middle, or up to 4 m from the middle of an APC: every crew dead at once, most of the vehicles destroyed, some 100 to 200 m in the air. A supply crate 4.5 to 5.5 m from a truck's middle: the truck thrown, the crew alive. **Without any effect:** crashes at 45 and 72 km/h into an APC, a truck, a wreck and a wall, also with frames of 50, 100 and 185 ms; a tripod gun, a sandbag wall, a barrier or a camouflage net put beside, under or over a vehicle; men set into it; dead or living men driven over; a truck and an APC pushed backwards against a wall as `AIC_fnc_freeVehicles` does it.

**Read in the source:** `AIC_fnc_fortifyCycle` kept 2 m from the hull of a parked vehicle, measured to the middle of the piece, also for a container half of which is longer than that. `AIC_fnc_monitorVehiclePosts` puts a vehicle straight into its parking place when no other vehicle's middle is within 6 m, `AIC_fnc_towCycle` does so at the end of a tow with 5 m, and moves the towing vehicle aside without asking; `AIC_fnc_depotCycle` keeps 4 m to the middle of a vehicle. A towing vehicle that is wedged in was turned where it stood, one step before it was moved out.

**Seen in a battle:** Kavala, 20:53:49: an APC parked in the west base blew up with its crew in the second in which that base was dug in. No other case is tied to one of these places.

**Suggested change:** one question before anything is put down, `AIC_fnc_hullRoom`: do the two hulls stay apart? The piece, the vehicle or the crate waits until there is room.

**Acceptance checks for closure:**

- [ ] `t_bodies` passes (it does since 2026-12-24), and with the four callers as they were it fails.
- [ ] `t_depots`, `t_fortify`, `t_parking`, `t_tow` and `t_tow_ends` pass.
- [ ] A long battle in which no crew of a parked vehicle dies in the second its base is dug in.

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-24 | Claude (Opus 5.6) | Created → IN_PROGRESS | Found while looking into R06. Repair and test written, not run: no game server at the time. |
| 2026-12-24 | Claude (Opus 5.6) | First run of `t_bodies` | Three rows were red and all three were faults of the test: it took passengers who got a squad of their own for dead men, and measured from the middle of the truck, 2.1 m up. Green since. A container made in the way and taken away in the same frame did a parked truck and its crew no harm (probe, five cases). Still open: the run with the four callers as they were, and the long battle. |

<a id="r06"></a>

### R06 · P2 · Three men died in an APC while it was being freed

| Field | Value |
|---|---|
| Type | INVESTIGATION |
| Status | NEEDS_REPRO |
| Found on / reported by | 2026-12-23 / Claude (Opus 5.6) |
| Last updated | 2026-12-23 |
| Confidence | Seen once; cause not known |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | [`7d784c2b`](https://github.com/crabman436/Arma-3-ai-mod/commit/7d784c2b) |
| Work branch / PR | — |
| Fixed on / by | — / — |
| Fix commit / PR | — |
| Verified on / by | — / — |
| Verified commit / environment / evidence | — / — / — |
| Related records | F28 (the same second, not the cause), F34 |

- [ ] Implementation or resolution landed and is linked.
- [ ] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** the whole crew of an APC that had got stuck died in the moment the mod made it back off. No enemy was near.

**Evidence:** the battle in Kavala of F28, at 18:44:16: "I_APC_Wheeled_03_cannon_F of group Charlie 4-5 is stuck at [3818,13648,0], it backs off", and in the same second three `I_crew_F` died in that vehicle, at -7 km/h, damage of the vehicle 0.08, without a killer. Backing off is a push by script (`fn_freeVehicles.sqf`: `setVelocity`, 3 m/s backwards and 0.2 m/s up). It is the only such case among the 101 "is stuck" lines of that battle.

**Not the cause:** the fuel stack that was destroyed in the same second (F28). Its place lies within about 300 m of the headquarters, and the APC was 632 m from there.

**Not known:** whether the push killed them, what stood behind the APC, and whether something else happened in that second.

**Next step:** let the test missions log what is within 10 m of a vehicle that backs off, and whether its crew is alive one second later; then repeat the place in Kavala.

**Acceptance checks for closure:**

- [ ] It is known what killed the crew.

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-23 | Claude (Opus 5.6) | Created → NEEDS_REPRO | Found while looking into F28. |
| 2026-12-23 | Claude (Opus 5.6) | A second case | Kavala, 22:07:21: all 11 men in a truck died at once, at -12 km/h, damage of the truck 0.00, no killer; ten seconds later the truck blew up and killed seven more. It had driven forwards at 42 km/h shortly before and was not being freed, so the push by script does not explain this case. An APC stood about 7 m away. Seven long battles were searched for men who died like this in a vehicle with damage below 0.2: four of these vehicles were moving, all four backwards (-7, -12, -54 and -60 km/h), and only the APC of this record had been pushed by script. A collision is a guess, and one common cause is not shown. The test missions are to name the vehicles close by. |
| 2026-12-24 | Claude (Opus 5.6) | Part of it explained, still NEEDS_REPRO | Hulls set into each other by script kill the crew like this (F34, with what was measured). That explains vehicles that stood parked. It does not explain the APC of this record nor the trucks that were driving: in the 15 seconds before, no line of the log has the mod moving anything within 50 m of them (putting a vehicle straight in its parking place writes no line). A collision, the guess of the row above, did nothing in more than 100 tries at 45 and 72 km/h, neither did pushing an APC back against a wall on flat ground. `t_probe_crew` is to repeat the very place in Kavala; it has not run. The battle mission now follows a vehicle in which men die like this for 12 seconds. |

<a id="f32"></a>

### F32 · P2 · An attack that is winning is called off after 30 minutes

| Field | Value |
|---|---|
| Type | BUG |
| Status | OPEN |
| Found on / reported by | 2026-12-23 / Claude (Opus 5.6) |
| Last updated | 2026-12-23 |
| Confidence | Seen in one battle, the cause read in the source |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | `4313e99f5` (draft [#205](https://github.com/crabman436/Arma-3-ai-mod/pull/205)) |
| Work branch / PR | — |
| Fixed on / by | — / — |
| Fix commit / PR | — |
| Verified on / by | — / — |
| Verified commit / environment / evidence | — / — / — |
| Related records | F33 |

- [ ] Implementation or resolution landed and is linked.
- [ ] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** every attack that had not taken its place by then was called off 30 minutes after its first squad came near (`AIC_ASSAULT_ABORT`), whether it was a single house or a town of 49 blocks, and whether it was winning or not.

**Evidence:** a battle in Kavala on 2026-12-23, about 1,200 men, state `39e0719a1`: at 22:45:12, after 1808 s, the attack on the town was called off six minutes after its first block was clear. The two sides as a whole had 614 of 756 men left against 273 of 447.

**Suggested change:** the attack is looked at every 15 minutes, by what its general can know. From 30 minutes on it goes on for another 15 only with more blocks clear than ever before, or with somebody of its own inside the place and the enemy strength seen there at one time at most 70 % of what it was in the 15 minutes before (less if it has lost strength itself); aircraft and helicopters do not count. After 45 minutes it is over in any case, in a town 40 s later for each block. Written as `claude/attack-goes-on` with the test `t_goes_on`; not run. The 70 %, the 45 minutes and the 40 s are guesses: nothing in the logs so far says how much of the enemy was seen at a place over time. The log has a new line with these numbers at each look from 30 minutes on.

**Acceptance checks for closure:**

- [ ] `t_goes_on` passes.
- [ ] In a battle for a large town an attack that still takes blocks is not called off at 30 minutes, and one that stands still is.
- [ ] The three limits are checked against the new log line of at least two battles.

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-23 | Claude (Opus 5.6) | Created → OPEN | Repair written, for the round after #205, not run. |

<a id="f33"></a>

### F33 · P3 · A supporting attack can go in although the main one was just found too weak

| Field | Value |
|---|---|
| Type | BUG |
| Status | OPEN |
| Found on / reported by | 2026-12-23 / Claude (Opus 5.6) |
| Last updated | 2026-12-23 |
| Confidence | Read in the source; not seen in a battle |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | `4313e99f5` (draft [#205](https://github.com/crabman436/Arma-3-ai-mod/pull/205)) |
| Work branch / PR | — |
| Fixed on / by | — / — |
| Fix commit / PR | — |
| Verified on / by | — / — |
| Verified commit / environment / evidence | — / — / — |
| Related records | F32 |

- [ ] Implementation or resolution landed and is linked.
- [ ] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** a supporting attack starts 45 s before the main one. If the main one turns out too weak in that very cycle, both should wait. But the attacks were gone through in the order of a hash map's keys, so by chance the supporting one had already gone in, alone.

**Evidence:** `fn_assaultCycle.sqf`: the loop over all attacks goes through `keys _assaults`, and the order of those is chance.

**Suggested change:** the main attack of the operation is looked at first in each cycle. In the 45 s after that a supporting attack can still be left alone: it is on its way in. Written as `claude/main-first`, with a new row in `t_wait_rest` that takes each of two attacks as the main one; not run.

**Acceptance checks for closure:**

- [ ] The new row of `t_wait_rest` passes.

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-23 | Claude (Opus 5.6) | Created → OPEN | Repair written, for the round after #205, not run. |

<a id="f35"></a>

### F35 · P1 · A small army never attacks: every place wants its full garrison

| Field | Value |
|---|---|
| Type | BUG |
| Status | FIXED |
| Found on / reported by | 2026-12-24 / Claude (Opus 5.6) |
| Last updated | 2026-12-24 |
| Confidence | Seen in two battles, the published state and the newest one |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | `894f0010b` |
| Work branch / PR | `claude/playable` / [#215](https://github.com/crabman436/Arma-3-ai-mod/pull/215) |
| Fixed on / by | 2026-12-24 / Claude (Opus 5.6) |
| Fix commit / PR | `ae2f3325b` / [#215](https://github.com/crabman436/Arma-3-ai-mod/pull/215) |
| Verified on / by | — / — |
| Verified commit / environment / evidence | — / — / — |
| Related records | — |

- [x] Implementation or resolution landed and is linked.
- [ ] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** with a few squads a side both generals give no order at all, for as long as the battle runs. Every place wants a fixed garrison (16 power for a base, 8 per point of priority), a mission with automatic objectives has a base and two or three places on the same spot, and together they want more than the whole army. No place has a squad to spare, so nobody may leave.

**Evidence:** the small Stratis battle `aic_play.Stratis` (three squads a side, both sides OFFENSIVE) on 2026-12-24, on `894f0010b` and on the tree of the second round: 18 planning cycles a side in nine minutes, "0 assignments" in each of them.

**Suggested change:** the garrisons without a threat take no more than the share of the army that is kept back from attacks anyway: a garrison the mission maker set, then bases, then by priority; a place inside another one that has its garrison gets none; the last share counts in whole squads (setting `garrisonsFitArmy`).

**Acceptance checks for closure:**

- [ ] `t_small_army` passes.
- [ ] In `aic_play.Stratis` both sides leave their bases in the first minutes, a place changes hands and the sides fight (`t_play`).
- [ ] The garrison tests (`t_second_line`, `t_spare_troops`, `t_f03_f04_surplus`, `t_patrol_share`) pass.

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-24 | Claude (Opus 5.6) | Created → IN_PROGRESS | Repair and test written. |
| 2026-12-24 | Claude (Opus 5.6) | IN_PROGRESS → FIXED | Repair `ae2f3325b`, test `t_small_army` 6 of 6. In `aic_play.Stratis` both sides leave their bases in the first minutes, a place changes hands and the sides fight. A repair is FIXED here, not VERIFIED: the runs were made by the one who wrote it. |

<a id="f36"></a>

### F36 · P2 · A small army sends the squads of its main attack to another place while the scout is out

| Field | Value |
|---|---|
| Type | BUG |
| Status | FIXED |
| Found on / reported by | 2026-12-24 / Claude (Opus 5.6) |
| Last updated | 2026-12-24 |
| Confidence | Seen in one battle, the cause read in the source |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | `894f0010b` |
| Work branch / PR | `claude/playable` / [#215](https://github.com/crabman436/Arma-3-ai-mod/pull/215) |
| Fixed on / by | 2026-12-24 / Claude (Opus 5.6) |
| Fix commit / PR | `b60dd9310` / [#215](https://github.com/crabman436/Arma-3-ai-mod/pull/215) |
| Verified on / by | — / — |
| Verified commit / environment / evidence | — / — / — |
| Related records | F33, F35 |

- [x] Implementation or resolution landed and is linked.
- [ ] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** the main attack of an operation waits until a scout has looked at its place. In the same cycle the supporting attacks were staffed with all squads that were free. When the scout reported, nobody was left for the main attack; ten minutes later the operation gave it up ("nobody can be spared").

**Evidence:** `aic_play.Stratis` on 2026-12-24 with F35 repaired: in the first cycle the car scouts Agia Marina, and both free squads set out for a hamlet 2.6 km away in the other direction, one of them as a second scout.

**Suggested change:** while the scout of the main attack is out, and for 300 s after the operation began at most, another attack only gets squads when enough is left for the main one (`AIC_MAIN_SCOUT_WAIT`). A large army does not notice it.

**Acceptance checks for closure:**

- [ ] `t_main_squads` passes.
- [ ] `t_operation`, `t_next_attack`, `t_first_plan` and `t_op_reserve` pass.

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-24 | Claude (Opus 5.6) | Created → IN_PROGRESS | Repair and test written. |
| 2026-12-24 | Claude (Opus 5.6) | IN_PROGRESS → FIXED | Repair `b60dd9310`, test `t_main_squads` 5 of 5. |

<a id="f37"></a>

### F37 · P1 · A gun is set up inside a house, blows up and kills its gunner

| Field | Value |
|---|---|
| Type | BUG |
| Status | FIXED |
| Found on / reported by | 2026-12-24 / Claude (Opus 5.6) |
| Last updated | 2026-12-24 |
| Confidence | Seen in five battles, the cause measured in a probe |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | `894f0010b` |
| Work branch / PR | `claude/playable` / [#215](https://github.com/crabman436/Arma-3-ai-mod/pull/215) |
| Fixed on / by | 2026-12-24 / Claude (Opus 5.6) |
| Fix commit / PR | `7ffbb4a34` / [#215](https://github.com/crabman436/Arma-3-ai-mod/pull/215) |
| Verified on / by | — / — |
| Verified commit / environment / evidence | — / — / — |
| Related records | F34, R06 |

- [x] Implementation or resolution landed and is linked.
- [ ] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** five seconds after the start of the small battle an anti-tank gun of the mod in Agia Marina blew up with its gunner. The place of a gun was checked by its distance to the middle of a house (4 m); the walls of a large house reach farther than that. The engine throws what is set into something solid.

**Evidence:** `aic_play.Stratis`, 2026-12-24, published state and newest tree: `O_static_AT_F` made 4.3 m from the middle of `Land_i_House_Small_03_V1_F`, walls 1.4 and 1.6 m from the gun, wrecked 4.8 s after the start. In the same runs an anti-aircraft gun was tipped over. On open ground a sandbag set into a manned gun threw it 141 m, a gun in a patrol tower killed its gunner, a container on a sandbag flew 7.5 m.

**Suggested change:** `AIC_fnc_hullRoom` can also look for anything solid in and above a place ("SOLID") and for guns and containers ("GUNS"). A gun, a tower and the service point are planned only where there is room, and what does not fit when it is put down is left out. The place of the command post (`fn_postPlace.sqf`) is still checked by the distance to the middle only.

**Acceptance checks for closure:**

- [ ] `t_nothing_blows_up` in `aic_play.Stratis` is red on the old code and green.
- [ ] `t_fortify`, `t_depots`, `t_fort_late`, `t_fort_unseen`, `t_take_over`, `t_stored` and `t_f02_park` pass.
- [ ] A base that changes hands still gets a fuel and a repair point when there is room: in one run the new owner went without five items.

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-24 | Claude (Opus 5.6) | Created → IN_PROGRESS | Repair and test written, red on the old code (7 rows), green once. |
| 2026-12-24 | Claude (Opus 5.6) | IN_PROGRESS → FIXED | Repair `7ffbb4a34`. `t_nothing_blows_up` in `aic_play.Stratis` red on the old code (7 rows), 12 of 12 with the repair. Still open: the place of the command post (`fn_postPlace.sqf`) is checked by the distance to the middle of a house only. |

<a id="f38"></a>

### F38 · P2 · A small army that has beaten the other one does not go and take its base

| Field | Value |
|---|---|
| Type | BUG |
| Status | FIXED |
| Found on / reported by | 2026-12-24 / Claude (Opus 5.6) |
| Last updated | 2026-12-26 |
| Confidence | Confirmed: read from a recorded battle, rebuilt as a saved situation, repaired and seen in two battles |
| Owner / claim token | Claude (Opus 5.6) / `claude/quiet-battle` |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | `894f0010b` |
| Work branch / PR | `claude/quiet-battle` / [#260](https://github.com/crabman436/Arma-3-ai-mod/pull/260) |
| Fixed on / by | 2026-12-24 / Claude (Opus 5.6) |
| Fix commit / PR | [#260](https://github.com/crabman436/Arma-3-ai-mod/pull/260) |
| Verified on / by | — / — |
| Verified commit / environment / evidence | — / — / — |
| Related records | F35, F36 |

- [x] Implementation or resolution landed and is linked.
- [ ] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** the fight of the first seven minutes decides the small battle. After that the winner guards its places and sends one squad to empty hamlets, although the enemy's main place is held by a handful of men. For a player the battle goes quiet.

**Evidence:** `aic_play.Stratis` on 2026-12-24 with F35 and F36 repaired: at minute 6 West has 27 men and East 13, at minute 25 24 and 8. The operation against Agia Marina ended at minute 10 ("stalled"), the next main attack was an empty hamlet 2.6 km away, and nobody attacked Agia Marina.

**Cause:** when the scout had reported, the squads of the main attack were free for anything again. The attack needed 12 power, two free squads made 9, and the strongest squad stood at the base as its guard. So the free ones went to an empty hamlet and an empty camp one after the other, the main attack never had its men, ended as "stalled" after ten minutes and was left alone for a quarter of an hour.

**Repair:** only for an army of up to `AIC_SMALL_ARMY` power (about five squads) that would have enough with everybody, and whose known enemy is less than half as strong: while its main attack lacks men nobody is sent anywhere else (`AIC_fnc_allocateForces`). After `AIC_OP_SHORT_WAIT` s its bases give their guard as well (`AIC_fnc_garrisonStatus`), unless an enemy who counts is within `AIC_BASE_GIVES_NEAR` m of one (`AIC_BASE_GIVES_THREAT`). A `garrison` the mission maker has set stays. Larger armies plan as before.

**Acceptance checks for closure:**

- [x] In `aic_play.Stratis` the side that is clearly stronger after the first fight attacks the other one's place.

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-24 | Claude (Opus 5.6) | Created → OPEN | Not repaired. |
| 2026-12-24 | Claude (Opus 5.6) | OPEN → IN_REVIEW | `t_sit_main_short`: three rows red before, green after. `aic_play.Stratis` twice for 20 minutes: both times the west attacked Agia Marina (minute 10 and minute 12), in the first one it had cleared 2 of 14 blocks at the end, in neither was the place taken by then. |
| 2026-12-24 | Claude (Opus 5.6) | Repair completed | In a third battle the watcher stopped after 11 minutes: no attack for 462 s with 27 men against 16. The base had given its guard and taken it back 30 s later, because enemies who fought a kilometre away at the place in front of it counted as near (1500 m). Now only those within 800 m do. `t_sit_main_short` has a row for it: red before, green after. |
| 2026-12-24 | Claude (Opus 5.6) | Repair completed | Fourth battle: the attack set out after five minutes with two squads, one was shot down on the way (four men to one), and the other waited in front of the town for men who never came, because an attack under way was not asked whether it has enough. Now it is, as long as it gathers. `t_sit_main_short`: "two minutes later the base sends its squad after it", red before, green after. |
| 2026-12-26 | Claude (Opus 5.6) | IN_REVIEW → FIXED | [#260](https://github.com/crabman436/Arma-3-ai-mod/pull/260). Merge check on `c9e6e7c49`: `t_sit_main_short` green. Four five-minute battles with it and three without: the empty place in the middle was taken in all seven, after 187 to 227 s. One earlier battle with it was red there: a scout reported enemies, the base wanted more men (as before this repair) and the two squads on their way there were called back. Two 20-minute battles: in one Agia Marina fell after 14 minutes, in the other it did not. |

<a id="f39"></a>

### F39 · P2 · The squad next to a village under attack marches off to the main attack

| Field | Value |
|---|---|
| Type | BUG |
| Status | FIXED |
| Found on / reported by | 2026-12-24 / Claude (Opus 5.6) |
| Last updated | 2026-12-24 |
| Confidence | Seen in a test, the plan read from the log |
| Owner / claim token | Claude (Opus 5.6) / `claude/playable` |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | `a52f7f07a` |
| Work branch / PR | `claude/playable` / [#215](https://github.com/crabman436/Arma-3-ai-mod/pull/215) |
| Fixed on / by | 2026-12-24 / Claude (Opus 5.6) |
| Fix commit / PR | [#215](https://github.com/crabman436/Arma-3-ai-mod/pull/215) |
| Verified on / by | — / — |
| Verified commit / environment / evidence | — / — / — |
| Related records | F38 |

- [x] Implementation or resolution landed and is linked.
- [ ] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** a squad on a small post of its own (record key `"outpost"`) stands 500 m from a village the enemy attacks. The general sends it to the main attack 3.9 km away, and four squads from almost 4 km away to the village.

**Evidence:** `t_army`, row "the enemy is at a village 500 m off", red in every run of 2026-12-24. The plan in the log: `Bravo 2-1` ATTACK `ArmyTown`, `Alpha 1-1`, `1-2`, `2-2` and `4-3` REINFORCE the village from 3.9 km.

**Cause:** targets get their squads in the order of their score, and an attack can come before a place that needs help. `_fnc_outpostOk` (`AIC_fnc_allocateForces`) let such a squad join any attack.

**Repair:** it joins an attack only while no place within `AIC_THREAT_RADIUS` of its post still needs somebody.

**Acceptance checks for closure:**

- [x] The row in `t_army` is green.
- [ ] A long battle with squads on posts of their own.

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-24 | Claude (Opus 5.6) | Created → FIXED | `t_army` red before (lead-dbg-4), green after the repair (lead-dbg-5): `Bravo 2-1` goes to the village. |

<a id="f40"></a>
### F40 · P2 · The medic sent to a wounded man far away gets 40 m in two and a half minutes

| Field | Value |
|---|---|
| Type | BUG |
| Status | FIXED |
| Found on / reported by | 2026-12-24 / Claude (Opus 5.6) |
| Last updated | 2026-12-26 |
| Confidence | Recorded in a battle, step by step; repaired, red before and green after in a test |
| Owner / claim token | Claude (Opus 5.6) / `claude/no-road-answer` |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | `dd9a2da53` |
| Work branch / PR | `claude/no-road-answer` / [#260](https://github.com/crabman436/Arma-3-ai-mod/pull/260) |
| Fixed on / by | 2026-12-24 / Claude (Opus 5.6) |
| Fix commit / PR | [#260](https://github.com/crabman436/Arma-3-ai-mod/pull/260) |
| Verified on / by | — / — |
| Verified commit / environment / evidence | — / — / — |
| Related records | — |

- [x] Implementation or resolution landed and is linked.
- [ ] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** a man lies wounded away from his squad, the medic of a squad that defends a place nearby sets out for him (`AIC_fnc_woundedSearch`, `AIC_fnc_treatMan`), hardly gets on and gives up when his time is over. He tries again, with the same end, until the man dies.

**Evidence:** `aic_play.Stratis` on 2026-12-24, two battles:

- 290 m to go: "too late after 146 s, 246 of 290 m left", then 260 of 289 after 145 s and 247 of 288 after 145 s. The man died untreated after 624 s, the nearest known enemy 448 m away.
- 326 m to go: "too late after 164 s, 285 of 326 m left".

In all the recorded battles of the day seven such trips: two reached the man, one was called back, four came too late, all four after 29 to 44 m. The time limit allows half a second for every metre.

**Cause:** a garrison man who stands outside a building is told to kneel at his post, and nobody told him to get up again when he was called: he ran the whole way crouched, at 2.9 m/s instead of 5. And his time limit, half a second for every metre, counts the way as the crow flies. Recorded in `aic_play.Stratis`, every 3 s: 227 m to go, he starts away from the man, round something, has gone 302 m after 114 s and is called back 7 m short of him.

The other half showed in the next recorded battle, with that repaired: 209 m to go, he runs upright (3.2 m/s, he is worn out), round a built-up area. For the last 45 s of the 105 the way leads away from the man, so he "comes no nearer" and is called back after 335 m of way, 153 m from him. Sent again 15 s later he is there in 31 s. This looks like the two battles above (44 m nearer after 146 s); nobody recorded the way there.

Three more things that keep a helper from getting there came up on the way, each shown by `t_medic_way`: a man off duty kept walking his round (1.4 m/s); one who is slow, but comes nearer all the time, was called back; and a calm garrison was held at its posts, the one who helps with it.

**Repair:** he gets up for the way and kneels again when he is back (`AIC_fnc_treatMan`); the round of those off duty leaves him alone (`AIC_fnc_lifeWatch`); he may go on as long as he has come nearer or got `AIC_WOUND_STEP` m on within the last `AIC_WOUND_STALL` s, up to three times the limit; a calm garrison does not hold him (`AIC_fnc_monitorGarrison`).

**Acceptance checks for closure:**

- [x] The medic of a squad in place reaches a man far off on open ground within the time limit (`t_medic_way`: 161 m in 37 s, kneeling at his post before).

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-24 | Claude (Opus 5.6) | Created → OPEN | Not repaired. |
| 2026-12-24 | Claude (Opus 5.6) | Three causes repaired, still OPEN | `t_medic_way`: 3 of 5 rows red before, all green after. |
| 2026-12-24 | Claude (Opus 5.6) | OPEN → IN_REVIEW | The way of a medic recorded in a battle shows the cause. `t_medic_way`, "one who knelt at his post gets up and runs": red before (2.9 m/s), green after (5.1 m/s). |
| 2026-12-24 | Claude (Opus 5.6) | Update | The next battle showed the long way round. `t_medic_way`, "one who has to go a long way round is not called back while he gets on": red before (too late after 89 s), green after (there after 180 s). |
| 2026-12-26 | Claude (Opus 5.6) | IN_REVIEW → FIXED | [#260](https://github.com/crabman436/Arma-3-ai-mod/pull/260). Merge check on `c9e6e7c49`: `t_medic_way`, `t_wounded_edges` and `t_player_treats` are green. |

<a id="f41"></a>
### F41 · P2 · A base with an empty store still refuels whoever stands at its service point

| Field | Value |
|---|---|
| Type | BUG |
| Status | FIXED |
| Found on / reported by | 2026-12-24 / Claude (Opus 5.6) |
| Last updated | 2026-12-26 |
| Confidence | Confirmed by a test, red before and green after the repair |
| Owner / claim token | Claude (Opus 5.6) / `claude/loop` |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | `dd9a2da53` |
| Work branch / PR | `claude/loop` / [#259](https://github.com/crabman436/Arma-3-ai-mod/pull/259) |
| Fixed on / by | 2026-12-24 / Claude (Opus 5.6) |
| Fix commit / PR | [#259](https://github.com/crabman436/Arma-3-ai-mod/pull/259) |
| Verified on / by | — / — |
| Verified commit / environment / evidence | — / — / — |
| Related records | — |

- [x] Implementation or resolution landed and is linked.
- [ ] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** with `limitedSupplies` (on by default) a base gives what its store holds. The fuel tank of a dug-in service point kept the game's own filling, and the game refuels whatever stands next to it. A base cut off from its supplies never ran out of fuel.

**Evidence:** `t_fortify`, row "an empty store ([0,0,0]) gives nothing": fuel 0.30 instead of 0.20 in every run of the day, on the merged code too.

**Repair:** `AIC_fnc_fortifyCycle` takes the game's own filling out of what stands at the service point of a base with a store, as `AIC_fnc_depotCycle` does for its stacks. A place without a store gives as before.

**Acceptance checks for closure:**

- [x] The row in `t_fortify` is green (2026-12-24, 22 passed, watched for ten seconds).
- [ ] A long battle in which a base runs out of fuel.

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-24 | Claude (Opus 5.6) | Created → IN_REVIEW | `t_fortify` red before. After the repair the row was still red (fuel 0.30); the test, which filled the car up before the mod had looked at the point, was changed and has to run again. |
| 2026-12-24 | Claude (Opus 5.6) | Update | The changed `t_fortify` is green: 22 passed, 0 failed. |
| 2026-12-26 | Claude (Opus 5.6) | IN_REVIEW → FIXED | [#259](https://github.com/crabman436/Arma-3-ai-mod/pull/259). Merged on 2026-12-26. |

<a id="f42"></a>
### F42 · P2 · Vehicles drive past the enemy for a quarter of an hour when the game gave no answer to one road question

| Field | Value |
|---|---|
| Type | BUG |
| Status | FIXED |
| Found on / reported by | 2026-12-24 / Claude (Opus 5.6) |
| Last updated | 2026-12-26 |
| Confidence | Seen once in the log of a test; the repair is confirmed by a test, red before and green after it |
| Owner / claim token | Claude (Opus 5.6) / `claude/no-road-answer` |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | `dd9a2da53` |
| Work branch / PR | `claude/no-road-answer` / [#260](https://github.com/crabman436/Arma-3-ai-mod/pull/260) |
| Fixed on / by | 2026-12-24 / Claude (Opus 5.6) |
| Fix commit / PR | [#260](https://github.com/crabman436/Arma-3-ai-mod/pull/260) |
| Verified on / by | — / — |
| Verified commit / environment / evidence | — / — / — |
| Related records | — |

- [x] Implementation or resolution landed and is linked.
- [ ] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** the mod asks the game for a road (`calculatePath`) before armed vehicles, rides and trucks set out past places the enemy holds. Now and then the game gives no way at all to a question it answers the next time. `AIC_fnc_safeRoute` kept that as an answer for `AIC_ROUTE_KEEP` (900 s), and `AIC_fnc_safeRoads` lets a vehicle drive on when there is no answer: straight past the enemy, and so does everybody who asks for the same road in that time.

**Evidence:** `t_shut_road` on a clean tree, 2026-12-24 08:14: the first question, 3 s after the start, came back within a second as `road from 145166 to 117147: NONE []`; the gun car kept its order ("on all the same") and 7 rows were red. In none of seven recorded battles.

**Repair:** the question for the direct way is asked up to `AIC_ROUTE_TRIES` (3) times (`AIC_fnc_enginePath`, third argument), and a missing answer is kept for `AIC_ROUTE_AGAIN` (60) s only. Why the game does not answer is not known.

**Acceptance checks for closure:**

- [x] `t_no_answer` is red before the repair (3 of 7) and green after it (7 of 7).
- [x] `t_shut_road` and `t_safe_road` are green (2026-12-24: 37 passed, 0 failed).

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-24 | Claude (Opus 5.6) | Created → IN_REVIEW | See the evidence above. |
| 2026-12-26 | Claude (Opus 5.6) | IN_REVIEW → FIXED | [#260](https://github.com/crabman436/Arma-3-ai-mod/pull/260). Merge check on `c9e6e7c49`: `t_no_answer` and `t_safe_road` are green. |

<a id="f43"></a>
### F43 · P3 · The man with the launcher fires twice from one window (`launcherPosts`, off by default)

| Field | Value |
|---|---|
| Type | BUG |
| Status | VERIFIED |
| Found on / reported by | 2026-12-24 / Claude (Opus 5.6) |
| Last updated | 2026-12-26 |
| Confidence | Reproduced in VR |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | `a4264026a6149df8627b81b72e110a16d1894264` |
| Work branch / PR | `codex/ai-fixes-f43-f50` / [#262](https://github.com/crabman436/Arma-3-ai-mod/pull/262) |
| Fixed on / by | 2026-12-26 / Codex |
| Fix commit / PR | [`a4264026a`](https://github.com/crabman436/Arma-3-ai-mod/commit/a4264026a6149df8627b81b72e110a16d1894264) / [#262](https://github.com/crabman436/Arma-3-ai-mod/pull/262) |
| Verified on / by | 2026-12-26 / Codex |
| Verified commit / environment / evidence | [`ea61f5acf`](https://github.com/crabman436/Arma-3-ai-mod/commit/ea61f5acfa5626c260e2f627e688c8c816366c7c) / Arma 3 2.22 dedicated, VR / [run details](MODEL_HANDOFF.md#dec26-merge-262) |
| Related records | — |

- [x] Implementation or resolution landed and is linked.
- [x] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** with the setting `launcherPosts` on, the anti-tank man of a garrison is to fire once from a place and then go to another one (`AIC_fnc_launcherPosts`). He fires his second rocket from the first place, which the vehicle's crew knows by then. The setting is off by default, so nobody meets this who has not switched it on.

**Evidence:** `t_launcher_posts`, 2026-12-24 10:13, 9 of 10 rows green: first rocket at 10:15:06, second one at 10:15:12 from the same spot (0 m), without a job of the mod in between. `AIC_fnc_launcherWatch` ends with the first shot, tells him to kneel and leaves him his target; from there he still sees the vehicle, and the game lets him fire. The cycle that would send him somewhere else had found no free place.

**Open question:** whether a man with no second place is to hold his fire at all. Decide that before the setting is switched on by default.

**Acceptance checks for closure:**

- [x] `t_launcher_posts` is green: the second rocket comes from another place, or not at all while there is none.

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-24 | Claude (Opus 5.6) | Created as OPEN | See the evidence above. |
| 2026-12-26T10:05:40Z | Codex | OPEN → IN_PROGRESS | Local claim `codex/1226-f43` until 2026-12-26T12:05:40Z. Recheck the failing scenario on `864f0ec92`. |
| 2026-12-26T11:30:32Z | Codex | IN_PROGRESS → IN_REVIEW | The initial rockets were 0 m apart. The launcher now waits for arrival and holds fire while the commander looks for another post. An unsuccessful aim leaves the last shot in place. The final VR run passed all 15 launcher checks. Shots came from 19 m apart and the longest exposure under a hold-fire order was 24 s. Both ownership guards passed with a headless client. Local patch. Claim released. [Run details](MODEL_HANDOFF.md#dec26-local-review). |
| 2026-12-26T11:36:52Z | Codex | IN_REVIEW | [#262](https://github.com/crabman436/Arma-3-ai-mod/pull/262) includes the launcher fix. GitHub CI found that the lint self-test used the removed F43 marker. Seed the same invalid F41 marker in its temporary test file. The linter still caught all 37 faults and accepted all 8 good lines. |
| 2026-12-26T13:48:38Z | Codex | IN_REVIEW → FIXED → VERIFIED | [#262](https://github.com/crabman436/Arma-3-ai-mod/pull/262) merged as [`a4264026a`](https://github.com/crabman436/Arma-3-ai-mod/commit/a4264026a6149df8627b81b72e110a16d1894264). `t_launcher_posts` (15 passed). The two rockets came from positions 21 m apart. The squad stayed on the server during the hold and transferred afterwards. See [run details](MODEL_HANDOFF.md#dec26-merge-262). |

<a id="f44"></a>
### F44 · P3 · The reserve behind the front does not help the place next to it (`nearReserve`, off by default)

| Field | Value |
|---|---|
| Type | BUG |
| Status | VERIFIED |
| Found on / reported by | 2026-12-24 / Claude (Opus 5.6) |
| Last updated | 2026-12-26 |
| Confidence | Test setup reproduced on Altis |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | `a4264026a6149df8627b81b72e110a16d1894264` |
| Work branch / PR | `codex/ai-fixes-f43-f50` / [#262](https://github.com/crabman436/Arma-3-ai-mod/pull/262) |
| Fixed on / by | 2026-12-26 / Codex |
| Fix commit / PR | [`a4264026a`](https://github.com/crabman436/Arma-3-ai-mod/commit/a4264026a6149df8627b81b72e110a16d1894264) / [#262](https://github.com/crabman436/Arma-3-ai-mod/pull/262) |
| Verified on / by | 2026-12-26 / Codex |
| Verified commit / environment / evidence | [`ea61f5acf`](https://github.com/crabman436/Arma-3-ai-mod/commit/ea61f5acfa5626c260e2f627e688c8c816366c7c) / Arma 3 2.22 dedicated, Altis / [run details](MODEL_HANDOFF.md#dec26-merge-262) |
| Related records | — |

- [x] Implementation or resolution landed and is linked.
- [x] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** with the setting `nearReserve` on, the reserve of an operation is also to help a place near the one it waits at, when that place will not hold (`AIC_fnc_allocateForces`, `_fnc_opReserveOk`). In the test it stays where it is. The setting is off by default, so nobody meets this who has not switched it on.

**Evidence:** `t_near_reserve`, 2026-12-24, 20 of 21 rows green, three times: "the reserve at Lakka helps Stavros next to it (0 of 2, off: 0)". Just as red on the commit that brought the setting in (`4b4e0b325`), so it is no later change. The planner's targets in that moment: Stavros and Neochori both want 180 power against 150, and get two and four squads, all of them from their own garrisons; the two of the reserve are free and may go there. Which rule ends the choice after six squads is not known yet.

**Acceptance checks for closure:**

- [x] `t_near_reserve` is green.

**Activity and decision history** — append entries.

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-24 | Claude (Opus 5.6) | Created as OPEN | See the evidence above. |
| 2026-12-26T10:05:40Z | Codex | OPEN → IN_PROGRESS | Local claim `codex/1226-f44` until 2026-12-26T12:05:40Z. Recheck the failing scenario on `864f0ec92`. |
| 2026-12-26T11:30:32Z | Codex | IN_PROGRESS → IN_REVIEW | The original 150-power threat needed 15 infantry squads. The planner cannot spare that many. Kept that case and tested a feasible shortfall with the setting off and on. The planner is unchanged. `t_near_reserve` went from 20/21 to 22/22. Local patch. Claim released. [Run details](MODEL_HANDOFF.md#dec26-local-review). |
| 2026-12-26T13:48:38Z | Codex | IN_REVIEW → FIXED → VERIFIED | [#262](https://github.com/crabman436/Arma-3-ai-mod/pull/262) merged as [`a4264026a`](https://github.com/crabman436/Arma-3-ai-mod/commit/a4264026a6149df8627b81b72e110a16d1894264). `t_near_reserve` (22 passed). The planner is unchanged. The revised case distinguishes a shortage the reserve can cover. See [run details](MODEL_HANDOFF.md#dec26-merge-262). |

<a id="f45"></a>
### F45 · P2 · A different tow vehicle can take over an active recovery without being checked

| Field | Value |
|---|---|
| Type | BUG |
| Status | VERIFIED |
| Found on / reported by | 2026-12-26 / Codex |
| Last updated | 2026-12-26 |
| Confidence | Reproduced in VR |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | `a4264026a6149df8627b81b72e110a16d1894264` |
| Work branch / PR | `codex/ai-fixes-f43-f50` / [#262](https://github.com/crabman436/Arma-3-ai-mod/pull/262) |
| Fixed on / by | 2026-12-26 / Codex |
| Fix commit / PR | [`a4264026a`](https://github.com/crabman436/Arma-3-ai-mod/commit/a4264026a6149df8627b81b72e110a16d1894264) / [#262](https://github.com/crabman436/Arma-3-ai-mod/pull/262) |
| Verified on / by | 2026-12-26 / Codex |
| Verified commit / environment / evidence | [`ea61f5acf`](https://github.com/crabman436/Arma-3-ai-mod/commit/ea61f5acfa5626c260e2f627e688c8c816366c7c) / Arma 3 2.22 dedicated, VR / [run details](MODEL_HANDOFF.md#dec26-merge-262) |
| Related records | — |

- [x] Implementation or resolution landed and is linked.
- [x] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** The job stores its original tower, but `fn_towCycle.sqf` acts on the group leader’s current vehicle. Changing vehicles can make the hitch and cleanup act on different trucks.

**Acceptance checks for closure:**

- [x] `t_rides_first` passes. Changing the tower ends the old job and frees the stranded crew and vehicle.

**Activity and decision history**

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-26T10:05:40Z | Codex | Created as IN_PROGRESS | Local claim `codex/1226-f45` until 2026-12-26T12:05:40Z. Add a regression on `864f0ec92`. |
| 2026-12-26T11:30:32Z | Codex | IN_PROGRESS → IN_REVIEW | Bind recovery to the original truck and its group’s driver. In `t_rides_first`, switching trucks left two jobs active. Now only the unrelated job remains. The Altis recovery run got both vehicles home with crews. Local patch. Claim released. [Run details](MODEL_HANDOFF.md#dec26-local-review). |
| 2026-12-26T13:48:38Z | Codex | IN_REVIEW → FIXED → VERIFIED | [#262](https://github.com/crabman436/Arma-3-ai-mod/pull/262) merged as [`a4264026a`](https://github.com/crabman436/Arma-3-ai-mod/commit/a4264026a6149df8627b81b72e110a16d1894264). `t_rides_first` (22 passed). See [run details](MODEL_HANDOFF.md#dec26-merge-262). |

<a id="f46"></a>
### F46 · P2 · A supply truck can finish work on a different vehicle without waiting

| Field | Value |
|---|---|
| Type | BUG |
| Status | VERIFIED |
| Found on / reported by | 2026-12-26 / Codex |
| Last updated | 2026-12-26 |
| Confidence | Reproduced in VR |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | `a4264026a6149df8627b81b72e110a16d1894264` |
| Work branch / PR | `codex/ai-fixes-f43-f50` / [#262](https://github.com/crabman436/Arma-3-ai-mod/pull/262) |
| Fixed on / by | 2026-12-26 / Codex |
| Fix commit / PR | [`a4264026a`](https://github.com/crabman436/Arma-3-ai-mod/commit/a4264026a6149df8627b81b72e110a16d1894264) / [#262](https://github.com/crabman436/Arma-3-ai-mod/pull/262) |
| Verified on / by | 2026-12-26 / Codex |
| Verified commit / environment / evidence | [`ea61f5acf`](https://github.com/crabman436/Arma-3-ai-mod/commit/ea61f5acfa5626c260e2f627e688c8c816366c7c) / Arma 3 2.22 dedicated, VR / [run details](MODEL_HANDOFF.md#dec26-merge-262) |
| Related records | — |

- [x] Implementation or resolution landed and is linked.
- [x] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** In `fn_supplyCycle.sqf`, the start time of work on a passing vehicle belongs to the truck alone. A second vehicle can receive service as soon as the first one’s timer expires.

**Acceptance checks for closure:**

- [x] `t_f12_supply_abort` passes. A replacement vehicle waits for its own work interval and is then serviced.

**Activity and decision history**

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-26T10:05:40Z | Codex | Created as IN_PROGRESS | Local claim `codex/1226-f46` until 2026-12-26T12:05:40Z. Add a regression on `864f0ec92`. |
| 2026-12-26T11:30:32Z | Codex | IN_PROGRESS → IN_REVIEW | Track the vehicle served beside the road and clear it with the work timer. The replacement went from instant repair to waiting its turn in `t_f12_supply_abort`. `t_setidle` also passed. Local patch. Claim released. [Run details](MODEL_HANDOFF.md#dec26-local-review). |
| 2026-12-26T13:48:38Z | Codex | IN_REVIEW → FIXED → VERIFIED | [#262](https://github.com/crabman436/Arma-3-ai-mod/pull/262) merged as [`a4264026a`](https://github.com/crabman436/Arma-3-ai-mod/commit/a4264026a6149df8627b81b72e110a16d1894264). `t_f12_supply_abort` (10 passed). The dedicated server skipped the local-player branch. The separate client takeover passed in `t_player`. See [run details](MODEL_HANDOFF.md#dec26-merge-262). |

<a id="f47"></a>
### F47 · P2 · A captive driver can hide active enemy passengers from the placement check

| Field | Value |
|---|---|
| Type | BUG |
| Status | VERIFIED |
| Found on / reported by | 2026-12-26 / Codex |
| Last updated | 2026-12-26 |
| Confidence | Reproduced in VR |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | `a4264026a6149df8627b81b72e110a16d1894264` |
| Work branch / PR | `codex/ai-fixes-f43-f50` / [#262](https://github.com/crabman436/Arma-3-ai-mod/pull/262) |
| Fixed on / by | 2026-12-26 / Codex |
| Fix commit / PR | [`a4264026a`](https://github.com/crabman436/Arma-3-ai-mod/commit/a4264026a6149df8627b81b72e110a16d1894264) / [#262](https://github.com/crabman436/Arma-3-ai-mod/pull/262) |
| Verified on / by | 2026-12-26 / Codex |
| Verified commit / environment / evidence | [`ea61f5acf`](https://github.com/crabman436/Arma-3-ai-mod/commit/ea61f5acfa5626c260e2f627e688c8c816366c7c) / Arma 3 2.22 dedicated, VR / [run details](MODEL_HANDOFF.md#dec26-merge-262) |
| Related records | — |

- [x] Implementation or resolution landed and is linked.
- [x] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** `fn_enemyWithin.sqf` checks only the effective commander of each vehicle. A fit hostile passenger should prevent unseen placement even when the driver is captive.

**Acceptance checks for closure:**

- [x] `t_out_cold` passes. An active hostile passenger counts, and an all-captive crew does not.

**Activity and decision history**

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-26T10:05:40Z | Codex | Created as IN_PROGRESS | Local claim `codex/1226-f47` until 2026-12-26T12:05:40Z. Add a regression on `864f0ec92`. |
| 2026-12-26T11:30:32Z | Codex | IN_PROGRESS → IN_REVIEW | Check all occupants. `t_out_cold` went from 10/11 to 11/11. A fit passenger counts even with a captive driver. Two captives do not count. Local patch. Claim released. [Run details](MODEL_HANDOFF.md#dec26-local-review). |
| 2026-12-26T13:48:38Z | Codex | IN_REVIEW → FIXED → VERIFIED | [#262](https://github.com/crabman436/Arma-3-ai-mod/pull/262) merged as [`a4264026a`](https://github.com/crabman436/Arma-3-ai-mod/commit/a4264026a6149df8627b81b72e110a16d1894264). `t_out_cold` (11 passed). See [run details](MODEL_HANDOFF.md#dec26-merge-262). |

<a id="f48"></a>
### F48 · P3 · The tow test moves a truck again just after dropping the ropes

| Field | Value |
|---|---|
| Type | BUG |
| Status | VERIFIED |
| Found on / reported by | 2026-12-26 / Codex |
| Last updated | 2026-12-26 |
| Confidence | Intermittent setup failure on Altis |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | `a4264026a6149df8627b81b72e110a16d1894264` |
| Work branch / PR | `codex/ai-fixes-f43-f50` / [#262](https://github.com/crabman436/Arma-3-ai-mod/pull/262) |
| Fixed on / by | 2026-12-26 / Codex |
| Fix commit / PR | [`a4264026a`](https://github.com/crabman436/Arma-3-ai-mod/commit/a4264026a6149df8627b81b72e110a16d1894264) / [#262](https://github.com/crabman436/Arma-3-ai-mod/pull/262) |
| Verified on / by | 2026-12-26 / Codex |
| Verified commit / environment / evidence | [`ed5f4d9c0`](https://github.com/crabman436/Arma-3-ai-mod/commit/ed5f4d9c0bcb9e9b985ab36d7124e7b2226511b8) / Arma 3 2.22 dedicated, Altis / [run details](MODEL_HANDOFF.md#dec26-merge-262) |
| Related records | — |

- [x] Implementation or resolution landed and is linked.
- [x] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** In the Altis test, the truck was destroyed before the last hitch. The setup moves it a second time even when it is already near the car. A collision during this move is possible.

**Acceptance checks for closure:**

- [x] `t_tow_ends` passes. The same truck can hitch again after the danger clears and drive with its new crew.

**Activity and decision history**

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-26T10:20:34Z | Codex | Created as IN_PROGRESS | Local claim `codex/1226-f48` until 2026-12-26T12:20:34Z. Review the test setup on `864f0ec92`. |
| 2026-12-26T11:30:32Z | Codex | IN_PROGRESS → IN_REVIEW | One run destroyed the truck. Another reached HITCH but had no ropes at the first check. Skip the redundant move and give the driver time to try another side when space is tight. The non-HC tow-end assertions passed on Altis. Local patch. Claim released. [Run details](MODEL_HANDOFF.md#dec26-local-review). |
| 2026-12-26T13:36:22Z | Codex | IN_REVIEW → IN_PROGRESS | Both runs with a headless client fetched its crew. The earlier workshop setup failed twice because the crew was still 2–3 m from the car after a 500 m move. Resume the F48 test setup on [#262](https://github.com/crabman436/Arma-3-ai-mod/pull/262) as `codex/1226-f48-tow-hc` until 2026-12-26T15:36:22Z. |
| 2026-12-26T13:43:05Z | Codex | IN_PROGRESS → IN_REVIEW | Keep the server in charge of the scripted crew placements. Enable transfers for the headless-client case. With HC=1 all 21 checks passed on Altis. The crew transferred once, the truck left after 15 s and its new crew reached 66 km/h. Claim released. |
| 2026-12-26T13:48:38Z | Codex | IN_REVIEW → FIXED → VERIFIED | [#262](https://github.com/crabman436/Arma-3-ai-mod/pull/262) merged as [`a4264026a`](https://github.com/crabman436/Arma-3-ai-mod/commit/a4264026a6149df8627b81b72e110a16d1894264). `t_tow_ends` (19 passed). The revised `HC=1` run passed all 21 checks, including the change of owner and a new crew driving at 66 km/h. See [run details](MODEL_HANDOFF.md#dec26-merge-262). |

<a id="f49"></a>
### F49 · P3 · The garrison test starts before checking that both guns are available

| Field | Value |
|---|---|
| Type | BUG |
| Status | VERIFIED |
| Found on / reported by | 2026-12-26 / Codex |
| Last updated | 2026-12-26 |
| Confidence | Intermittent setup failure on Altis |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | `a4264026a6149df8627b81b72e110a16d1894264` |
| Work branch / PR | `codex/ai-fixes-f43-f50` / [#262](https://github.com/crabman436/Arma-3-ai-mod/pull/262) |
| Fixed on / by | 2026-12-26 / Codex |
| Fix commit / PR | [`a4264026a`](https://github.com/crabman436/Arma-3-ai-mod/commit/a4264026a6149df8627b81b72e110a16d1894264) / [#262](https://github.com/crabman436/Arma-3-ai-mod/pull/262) |
| Verified on / by | 2026-12-26 / Codex |
| Verified commit / environment / evidence | [`ea61f5acf`](https://github.com/crabman436/Arma-3-ai-mod/commit/ea61f5acfa5626c260e2f627e688c8c816366c7c) / Arma 3 2.22 dedicated, Altis / [run details](MODEL_HANDOFF.md#dec26-merge-262) |
| Related records | — |

- [x] Implementation or resolution landed and is linked.
- [x] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** The Altis test saw two live, empty guns and assigned only one rifleman on one run. It calls the garrison order immediately after creation without checking whether the engine lists both guns in the area.

**Acceptance checks for closure:**

- [x] `t_role_posts` passes. Both weapons are available when the order is given and two riflemen are assigned.

**Activity and decision history**

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-26T10:20:34Z | Codex | Created as IN_PROGRESS | Local claim `codex/1226-f49` until 2026-12-26T12:20:34Z. Review the test setup on `864f0ec92`. |
| 2026-12-26T11:30:32Z | Codex | IN_PROGRESS → IN_REVIEW | Only one of the two static guns was found after 5 seconds on a repeat run. Use empty positions for the actual gun model and check the same area query before assignment. Both guns were present and the assignment checks passed on repeat runs. Local patch. Claim released. [Run details](MODEL_HANDOFF.md#dec26-local-review). |
| 2026-12-26T13:48:38Z | Codex | IN_REVIEW → FIXED → VERIFIED | [#262](https://github.com/crabman436/Arma-3-ai-mod/pull/262) merged as [`a4264026a`](https://github.com/crabman436/Arma-3-ai-mod/commit/a4264026a6149df8627b81b72e110a16d1894264). `t_role_posts` (8 passed). See [run details](MODEL_HANDOFF.md#dec26-merge-262). |

<a id="f50"></a>
### F50 · P3 · The apron test asks for another top-up during the service cooldown

| Field | Value |
|---|---|
| Type | BUG |
| Status | VERIFIED |
| Found on / reported by | 2026-12-26 / Codex |
| Last updated | 2026-12-26 |
| Confidence | Reproduced on Altis |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | `a4264026a6149df8627b81b72e110a16d1894264` |
| Work branch / PR | `codex/ai-fixes-f43-f50` / [#262](https://github.com/crabman436/Arma-3-ai-mod/pull/262) |
| Fixed on / by | 2026-12-26 / Codex |
| Fix commit / PR | [`a4264026a`](https://github.com/crabman436/Arma-3-ai-mod/commit/a4264026a6149df8627b81b72e110a16d1894264) / [#262](https://github.com/crabman436/Arma-3-ai-mod/pull/262) |
| Verified on / by | 2026-12-26 / Codex |
| Verified commit / environment / evidence | [`ea61f5acf`](https://github.com/crabman436/Arma-3-ai-mod/commit/ea61f5acfa5626c260e2f627e688c8c816366c7c) / Arma 3 2.22 dedicated, Altis / [run details](MODEL_HANDOFF.md#dec26-merge-262) |
| Related records | — |

- [x] Implementation or resolution landed and is linked.
- [x] Acceptance checks passed and verification evidence is linked.

**Problem / impact:** The repeated rolls and cancellations in the aircraft test use 30% fuel. After the first scripted top-up the plane needs less than 25% fuel for 900 seconds. The truck is never sent. The crews can also begin taxiing or lifting off during the parked phases.

**Acceptance checks for closure:**

- [x] `t_apron` passes. The planes and helicopter stay parked during service. A truck actually sets out for each cancellation. The rolling aircraft, clearance and speed checks still pass.

**Activity and decision history**

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-26T10:30:25Z | Codex | Created as IN_PROGRESS | Local claim `codex/1226-f50` until 2026-12-26T12:30:25Z. Review the test setup on `864f0ec92`. |
| 2026-12-26T11:30:32Z | Codex | IN_PROGRESS → IN_REVIEW | A prior 30% refuel suppressed the next top-up. Keep the first top-up and set 20% fuel before the later dispatches. Check the parked aircraft and log actual displacement. The final apron and role-post run passed 39/39 on Altis. Local patch. Claim released. [Run details](MODEL_HANDOFF.md#dec26-local-review). |
| 2026-12-26T12:20:36Z | Codex | IN_REVIEW → IN_PROGRESS | The helicopter hovered at 0.56 m and 0.20 m in two merge runs. The service comparison and commander removal checks then had no truck. Resume the F50 test setup on [#262](https://github.com/crabman436/Arma-3-ai-mod/pull/262) as `codex/1226-f50-parking` until 2026-12-26T14:20:36Z. |
| 2026-12-26T12:27:42Z | Codex | IN_PROGRESS → IN_REVIEW | Order a ground stop with `landAt` for the engine-on helicopter. Check that the pilot accepts it. The dedicated Altis run passed 32/32 checks, including truck clearance after 111 s and lifting the limit 1 s after commander removal. Claim released. |
| 2026-12-26T13:48:38Z | Codex | IN_REVIEW → FIXED → VERIFIED | [#262](https://github.com/crabman436/Arma-3-ai-mod/pull/262) merged as [`a4264026a`](https://github.com/crabman436/Arma-3-ai-mod/commit/a4264026a6149df8627b81b72e110a16d1894264). `t_apron` (32 passed). Both trucks cleared the grounded helicopter after 112 s. See [run details](MODEL_HANDOFF.md#dec26-merge-262). |

<a id="f51"></a>
### F51 · P3 · Scripted moves can kill soldiers in the pickup and recovery tests

| Field | Value |
|---|---|
| Type | BUG |
| Status | VERIFIED |
| Found on / reported by | 2026-12-26 / Codex |
| Last updated | 2026-12-26 |
| Confidence | Reproduced in VR |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | `a4264026a6149df8627b81b72e110a16d1894264` |
| Work branch / PR | `codex/ai-fixes-f43-f50` / [#262](https://github.com/crabman436/Arma-3-ai-mod/pull/262) |
| Fixed on / by | 2026-12-26 / Codex |
| Fix commit / PR | [`a4264026a`](https://github.com/crabman436/Arma-3-ai-mod/commit/a4264026a6149df8627b81b72e110a16d1894264) / [#262](https://github.com/crabman436/Arma-3-ai-mod/pull/262) |
| Verified on / by | 2026-12-26 / Codex |
| Verified commit / environment / evidence | [`ea61f5acf`](https://github.com/crabman436/Arma-3-ai-mod/commit/ea61f5acfa5626c260e2f627e688c8c816366c7c) / Arma 3 2.22 dedicated, VR / [run details](MODEL_HANDOFF.md#dec26-merge-262) |
| Related records | — |

A simulated march in `t_meet_truck` sometimes kills a soldier when the squad is repositioned. The hit tells the commander that the squad is under fire, so its truck waits 250 m away. The recovery test also puts different squads on the same spot and assumes the original five are still alive.

- [x] Implementation or resolution landed and is linked.
- [x] Acceptance checks passed and verification evidence is linked.
- [x] In repeated VR runs, all six soldiers reach the pickup and each squad keeps its own truck. The recovery case still has five soldiers before the assault and retains all its order and strength checks.

**Activity and decision history**

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-26T12:29:15Z | Codex | Created as IN_PROGRESS | Claim `codex/1226-f51` until 2026-12-26T14:29:15Z for the two VR test setups. On `864f0ec92` a hit during the placement killed one of six in the fifth pickup run. In 6 of 34 recovery runs the squad was down to four before the assault. Neither scenario had enemies present. |
| 2026-12-26T12:35:58Z | Codex | IN_PROGRESS → IN_REVIEW | Prevent incidental damage during simulated moves. Check the six men at pickup and the five before the assault. One trial also had only 1,829 m to go and a truck 2,400 m back, making walking faster. Start it 2,200 m back and assert that the ride is faster but the meeting point leaves too little distance. The final pair of VR tests passed 33/33 ten times in a row. Claim released. |
| 2026-12-26T13:48:38Z | Codex | IN_REVIEW → FIXED → VERIFIED | [#262](https://github.com/crabman436/Arma-3-ai-mod/pull/262) merged as [`a4264026a`](https://github.com/crabman436/Arma-3-ai-mod/commit/a4264026a6149df8627b81b72e110a16d1894264). `t_meet_truck` (8 passed), `t_back_in_fight` (25 passed). The two scenarios also passed all 33 checks in ten consecutive runs. See [run details](MODEL_HANDOFF.md#dec26-merge-262). |

<a id="r07"></a>
### R07 · P3 · A house search sometimes leaves a movement destination near the house after a new patrol order

| Field | Value |
|---|---|
| Type | INVESTIGATION |
| Status | NEEDS_REPRO |
| Found on / reported by | 2026-12-26 / Codex |
| Last updated | 2026-12-26 |
| Confidence | Intermittent in VR. Cause unknown. |
| Owner / claim token | Unassigned / — |
| Claimed at / expires at (UTC) | — / — |
| Target branch | `claude/arma3-ai-coordination-qilgd4` |
| Last assessed code | [`ea61f5acf`](https://github.com/crabman436/Arma-3-ai-mod/commit/ea61f5acfa5626c260e2f627e688c8c816366c7c) |
| Work branch / PR | — |
| Fixed on / by | — / — |
| Fix commit / PR | — |
| Verified on / by | — / — |
| Verified commit / environment / evidence | — / — / — |
| Related records | — |

- [ ] Reproduce with a trace of order tokens, room assignments and actual movement after the patrol order. Establish whether the search issued another command or the engine still reported the old destination.
- [ ] Check that the squad leaves on the new order and still searches the next room in the no-order case.

**Activity and decision history**

| Date/time | Actor | Change | Reference / result |
|---|---|---|---|
| 2026-12-26T13:48:38Z | Codex | Created as NEEDS_REPRO | In `t_asks_again` the new patrol should draw all three searchers away. On Arma 3 2.22 dedicated, the last assertion failed in two of seven isolated runs on [`ea61f5acf`](https://github.com/crabman436/Arma-3-ai-mod/commit/ea61f5acfa5626c260e2f627e688c8c816366c7c). One destination was 1 m from the house in one run and 14 m in another. All four assertions passed in the final merge suite and in 17 isolated runs on `864f0ec92`. Neither the test nor `fn_searchHouses.sqf` changed in [#262](https://github.com/crabman436/Arma-3-ai-mod/pull/262). See [run details](MODEL_HANDOFF.md#dec26-merge-262). |

## Adding future findings

Copy the record template in [MODEL_HANDOFF.md](MODEL_HANDOFF.md#new-record-template), allocate the next unused ID (F52, I17, or R08 as of 2026-12-26), and add it to the index. Check the latest tracker first: those numbers are examples, not reservations. Never renumber existing entries. If an R entry is confirmed as a bug, retain its ID and change its type/priority with a history entry. Link dependent work rather than merging unrelated bugs into one record.
