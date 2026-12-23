# AI Commander — Code Best Practices

Rules every contributor (human or agent) follows when writing SQF for this mod.
Based on the Bohemia Interactive Community wiki pages
[Code Best Practices](https://community.bistudio.com/wiki/Code_Best_Practices) and
[Code Optimisation](https://community.bistudio.com/wiki/Code_Optimisation),
and adapted to how AIC is built.

Any rule is a rule of thumb. The order of priority is **make it work → make it
readable → optimise then**, and **consistency** matters more than any single rule.

---

## 1. Functions, not scripts

- Every piece of reusable code is a function in `CfgFunctions`
  (`addons/main/CfgFunctions.hpp`). There is one function per file:
  `addons/main/functions/<category>/fn_<name>.sqf`, called as `AIC_fnc_<name>`.
- **Never use `execVM`** or `compile preprocessFileLineNumbers` at runtime.
  CfgFunctions compiles each function once, and calling it costs about 0.001 ms,
  where `execVM` costs about 0.3–0.5 ms because it re-reads and recompiles the file.
- **DRY:** if the same logic appears twice, make it a function that takes parameters.
- **No macros as functions** (`#define KILL(U) U setDamage 1`). Use a function.
  Macros are only for constants (see §5).
- Keep functions short. Split a function that grows past one screen of nested
  logic, and prefer early `exitWith` over deeply nested `if`s:

```sqf
if (!isServer) exitWith {};
if (count _cmd == 0) exitWith {};
if (isNull _group) exitWith { false };
// main code
```

- Every function file starts with the standard header: name, description,
  parameters, return value, example.

## 2. Namespace: the `AIC` tag everywhere

The mod owns exactly one prefix: **`AIC`**. Nothing global exists without it.

| Kind | Rule | Example |
|---|---|---|
| Functions | `AIC_fnc_<name>` via CfgFunctions | `AIC_fnc_issueOrder` |
| Mod state | stored in the single `AIC_ns` HashMap namespace (see below), never loose globals | `AIC_ns get "commanders"` |
| Object/group variables | `AIC_` prefix | `_group setVariable ["AIC_exclude", true]` |
| Markers | `aic_` prefix | `aic_dbg_west_obj_3`, `aic_base_west` |
| Config classes | `AIC_` prefix | `AIC_ModuleCommander` |

**`AIC_ns`** is the mod's namespace: one global HashMap created in
`AIC_fnc_preInit`, holding all mod-wide state (`"commanders"`,
`"objectiveModules"`, `"debug"`, `"version"`, ...). Access it only through the
accessor functions (`AIC_fnc_getCommander`, `AIC_fnc_getSetting`, ...) or with
`AIC_ns getOrDefault [...]`. Entry points that may run before preInit
(module functions, `createCommander`, ...) guard it lazily:

```sqf
if (isNil "AIC_ns") then { call AIC_fnc_preInit; };
private _commanders = AIC_ns get "commanders";

// debug-only logging, safe anywhere:
if (!isNil "AIC_ns" && { AIC_ns getOrDefault ["debug", false] isEqualTo true }) then { ... };
```

The old loose globals `AIC_commanders`, `AIC_objectiveModules` and `AIC_debug`
are removed. A single namespace means:
- no collisions with other mods or mission variables
- one place to inspect while debugging (`AIC_ns` in the debug console)
- a clean shutdown: removing a commander only touches its own entry

Commander state is itself a HashMap (see `CONTRACT.md`), so all per-side data
lives inside that commander's HashMap, not in globals.

## 3. Variables

- **Always `private`** every local variable, or declare it through `params`. An
  unprivated `_x = ...` can overwrite a caller's variable of the same name.
  `private _a = 1;` (declare and assign together) is faster than
  `private ["_a"]; _a = 1;`.
- **`params`, never `_this select N`**. Give each parameter a default value and
  the allowed types:

```sqf
params [
    ["_cmd", createHashMap, [createHashMap]],
    ["_group", grpNull, [grpNull]],
    ["_park", true, [true]]
];
```

- **Meaningful camelCase names**: `_blueforUnits`, not `_uB`. `_i` is fine
  as a loop index.
- Copy a global into a local before using it repeatedly in a loop.

## 4. Data structures: HashMaps

- Use **HashMaps** for key-value data and any lookup by id. `get` is about 2× faster
  than `select 0 find`, and about 6× faster than `findIf` over pair arrays.
- **Groups and objects are not valid HashMap keys.** Key them by
  `hashValue _group`, and store the group itself inside the record.
- Keep indexes in sync. For example, objectives are kept both in an array (for
  ordered iteration) and in an id → record HashMap index (for lookups).
- Read with `getOrDefault [key, default]` so a missing key doesn't produce `nil`.

## 5. Constants

- Use a hard-coded value only once. If it repeats, either
  - make it a **setting** (user-tunable, in `AIC_fnc_defaultSettings`), or
  - `#define` it in UPPERCASE_WITH_UNDERSCORES with no semicolon, in
    `addons/main/script_component.hpp`, then `#include` that file.

```sqf
// addons/main/script_component.hpp
#define AIC_STUCK_TIMEOUT 180

// in the function, right after the header comment:
#include "\z\aic\addons\main\script_component.hpp"

if (time - _lastMoveTime < AIC_STUCK_TIMEOUT) then { continue };
```

- Use the absolute PBO-prefix path (`\z\aic\addons\main\...`). CfgFunctions
  compiles each file with `preprocessFileLineNumbers`, and the prefix path
  resolves both in game and in HEMTT builds, whatever folder the file is in.
- Replace a literal with a constant only where it really means the same
  thing; equal numbers with different meanings stay separate.
- `CONTRACT.md` lists every constant and where it is used.

## 6. Performance rules

Read these with the commander's scale in mind: a cycle every 30 s, over hundreds
of groups.

| Do | Instead of | Why |
|---|---|---|
| Event handlers (`"Killed"`, group `"EnemyDetected"`, `"Empty"`, `"Hit"`) | `while {true} do { sleep 1; check }` | they run only when the event happens |
| `findIf` to test whether something exists | `count` / `forEach` + flag | stops at the first match |
| `select {}` to filter, `apply {}` to map | `forEach` + `pushBack` | ~40 % faster |
| `pushBack` / `append` | `_a = _a + [x]` | in place, no copy |
| `deleteAt` / `deleteRange` | `set [i, objNull]; _a - [objNull]` | |
| `nearEntities` | `nearestObjects` (radius > 100 m) | orders of magnitude faster at range |
| `getPosATL` / `getPosASL` / `getPosWorld` | `getPos` / `position` | about 2–20× faster |
| `isEqualType` | `typeName a == typeName b` | 3× faster |
| `isEqualTo []` | `count _a == 0` | |
| `toLowerANSI` / `toUpperANSI` (ASCII ids) | `toLower` / `toUpper` | 2.5× faster |
| `[a, b] select cond` (cheap branches) | `if cond then {b} else {a}` | |
| `a && {b}` (lazy) when `b` is expensive | `a && b` | `b` isn't evaluated if `a` fails |
| `joinString` to build long strings | repeated `+` | |
| `configOf _veh`, and cache config paths in locals | `configFile >> "CfgVehicles" >> typeOf _veh` | |
| `isNull objectParent _unit` | `vehicle _unit == _unit` | |
| `for "_i" from 0 to n` when `_x` isn't needed | `forEach` | 2× faster |
| `params` / `param` | `BIS_fnc_param` | 14× faster |

**Scheduled vs unscheduled code:**
- The commander is one scheduled script, `AIC_fnc_commanderLoop`. Work that has
  to wait (for example infantry moving into buildings) is done one step per
  commander cycle. A script of its own (`spawn`) is only for what has to be
  followed every few seconds or faster, such as men on ropes, a parachute drop, a
  helicopter on its way in, suppressing fire or the watch at a vehicle post, or
  has to wait for the next frame (`deleteGroup`, section 10). It ends when its
  job is done.
- Everything the loop calls with `call` (the whole `AIC_fnc_commanderCycle`)
  **runs scheduled too**: the engine can suspend it between any two
  statements, and event handlers (unscheduled) can run in that gap.
  **Never `sleep` or `waitUntil` inside a called function or an event
  handler** all the same, so a cycle is never stretched on purpose.
- Because a cycle can be interrupted, event handlers never change shared
  commander state in a way that breaks a running iteration: no `deleteAt` on
  `"groupData"` (mark the record, let `AIC_fnc_registerGroups` drop it), and
  arrays such as `"groups"` are replaced by a new array, never changed in
  place. Code that deletes from a HashMap it iterates uses a `keys` snapshot.
- Event-handler code must be tiny: look up the commander, flip a flag, return.
  Leave heavy work to the next cycle.

## 7. Multiplayer

- All AI logic runs **on the server only**: every entry point starts with
  `if (!isServer) exitWith {};`.
- Talk to clients with `remoteExec` / `remoteExecCall` and a specific target
  (a side or owner id). Never use `BIS_fnc_MP`, and never use broadcast
  `publicVariable` or `setVariable [..., true]` for data that changes often.
- Send results to clients, not state: for example one `systemChat` line, not
  the commander HashMap.
- Keep network variable names short but readable.
- Anything that crosses into an extension is **asynchronous**: `callExtension`
  returns at once ("queued") and the result comes back through the
  `ExtensionCallback` event. Never wait for it (`waitUntil`, polling in a
  loop); ask in one cycle and consume the answer on the next one, the way
  `AIC_fnc_jevAdvisor` reads `AIC_fnc_jevAnswers` from the previous cycle.

## 8. Garbage and lifetime

Missions slow down as garbage builds up, so:
- **Delete empty groups** (`deleteGroup` on the machine the group is local to).
- Bodies and wrecks of the commander's side are removed by
  `AIC_fnc_cleanupCycle` once they've been dead longer than `cleanupDelay` and no
  player is within `cleanupPlayerDistance`. Anything with the variable
  `AIC_keep` set is left alone.
- **Every object the mod creates is tracked and deleted**: invisible helipads
  (`"lz"`, `"pickupLz"`), debug markers, and so on.
- Use dynamic simulation (`enableDynamicSimulation`) for idle groups instead of
  scripted "is a player near?" loops.

## 9. Format

- 4-space indentation, K&R braces, a space around operators, and a `;` after
  every statement and every closing `};`.
- Comments explain **why**, not what.
- No one-liners that trade readability for nothing.
- No `0 = ` prefixes; they haven't been needed since Arma 3 v2.04.

## 10. Engine & AI Gotchas (BI Wiki)

Verified Arma 3 engine behaviors that affect AI Commander code:

- **`enableDynamicSimulation` (2.20):** calling `_vehicle enableDynamicSimulation true` on a vehicle that **already has a crew** does not enable dynamic simulation for the vehicle itself; enable it on the empty vehicle before placing crew. Calling `_group enableDynamicSimulation true` freezes the crew group.
- **`ammoOnPylon` & `turretLocal`:** Arma 3 has **no** `getAmmoOnPylon` command; use `_veh ammoOnPylon (_i + 1)` (1-based index or pylon name; returns `Number` or `false` on failure, and skip empty `""` slots). `setVehicleAmmo` and `setVehicleAmmoDef` refill **only local turrets** (`turretLocal`), so split driver/gunner locality leaves remote turrets unrearmed unless routed to the turret owner.
- **`landAt` (2.18 vs 2.20):** keep `"Land_HelipadEmpty_F"` for 2.18+ compatibility. The Syntax 4 getter (`landAt _veh`), `PositionWorld`, `waitTime`, and `putOnSurface` require 2.20+ (and VTOL `waitTime` is unsupported even on 2.20).
- **`findEmptyPosition` & `isFlatEmpty`:** keep `findEmptyPosition` radii `<= 50 m` (larger searches can stall the game; use `isFlatEmpty` for wider searches, or `findEmptyPositionReady` to preload). Because `isFlatEmpty` tests object bounding spheres (powerline towers/wires falsely reject open ground), try `findEmptyPosition` first and pass `[-1, -1, maxGrad, gradRad, 0, false, objNull]` (`mode` must stay `-1`) for a gradient-only land check. `isFlatEmpty` takes `PositionAGL` input and returns `PositionASL`, so test `isNotEqualTo []` rather than overwriting an AGL position.
- **`targetKnowledge` `ignoreTarget` (2.18+):** `targetKnowledge` returns an 8th element (`index 7`, `BOOL`) indicating `ignoreTarget`. Use `_tk param [7, false, [false]]` defensively (note `nearTargets` already excludes ignored targets).
- **`targets` (tested in-game, 2.22):** `_unit targets [false, _range, _sides]` returns the targets `nearTargets` lists for those perceived sides, and the engine does the filtering (`aic_battle.Altis` `t_targets`). `targets [true, ...]` ("enemies only") leaves out targets that were revealed but not seen yet (`targetKnowledge` last seen negative) and, without a sides array, adds targets whose side the unit has not made out yet.
- **`doSuppressiveFire`:** fires a random burst count that cannot be cancelled mid-burst (so aborting fire near advancing friendlies incurs an engine delay). Passing an array of same-group units runs in one command, and passing `PositionASL` avoids `getPosWorld` mismatch on non-target objects.
- **`setGroupOwner`:** rapid back-to-back transfers can strip AI loadouts and dismount leaders of stationary vehicles, and locality-local commands (`forceSpeed`, `disableAI`, `limitSpeed`) do not survive transfer. Space/throttle transfers and clear order/path state (`setMarch`, `garrisonPath`) before transferring.
- **`hashValue` of a group (tested in-game, 2.22):** the engine gives a new group the hash of a deleted one. A map keyed by group hash has to check that the stored group is the one asked for (`AIC_fnc_registerGroups`), or a new group is taken for a known one and never gets orders.
- **`unitReady` (tested in-game, 2.22):** never becomes true for a man who hangs on something on his way. Wait with a timeout on the distance moved as well.
- **AI pilots and cold vehicles (tested in-game, 2.22):** plane crews fire guided missiles only at a vehicle that shows up warm: engine running, or marked with [`setVehicleTIPars [1, 1, 1]`](https://community.bistudio.com/wiki/setVehicleTIPars), which cools down again by itself. Against a parked one they have only guns, rockets and bombs. A laser target or the datalink makes no difference. They also fire at nothing beyond the **object** view distance (`setObjectViewDistance`), 800 m on a dedicated server by default, whatever the view distance is: 0 of 40 parked APCs destroyed at 800 m, 24 of 24 at 1500 m or more, with the same planes and orders.
- **AI helicopters do not avoid each other (tested in-game, 2.22):** pilots of different groups on crossing routes at the same `flyInHeight` collide in cruise. Give every transport a height of its own (`AIC_fnc_flightLevel`) and a landing spot of its own.
- **`isFlatEmpty` slopes (tested in-game, 2.22):** its gradient test lets ground of up to 14 degrees through at a limit of 8 degrees. Where a rotor or a parked vehicle depends on the slope, measure it with `surfaceNormal` at several points (`AIC_fnc_clearLz`).
- **Fuel and ammunition trucks (tested in-game, 2.22):** the engine sends them off to vehicles that need them, without any order and whatever waypoint they have. A truck that has to stay needs `forceSpeed 0` and a stopped crew (`AIC_fnc_holdVehicle`).
- **Crewed planes on the ground (tested in-game, 2.22):** an AI pilot without orders starts up and taxies about by himself, and wrecks the plane once it is off the taxiways. `doStop`, `disableAI "ALL"` and `engineOn false` do not keep him from it; a group on `CARELESS` / `GREEN` with `land "NONE"` stays put with the engine off (`AIC_fnc_rearmCycle`). A plane brought down with `landAt` stops by itself.
- **`setAccTime` (tested in-game, 2.22):** does nothing on a dedicated server (`accTime` stays 1), so in-game tests cannot be sped up with it.
- **Towing with AI drivers (tested in-game, 2.22):** [`setTowParent`](https://community.bistudio.com/wiki/setTowParent) together with two ropes (`ropeCreate`, 5.5 m, from the rear of the tower to the front of the vehicle, 0.8 m left and right of the middle); without the ropes the vehicle stays where it is. The crew can stay aboard, brakes need no attention. A HEMTT (11.7 t) pulls an APC of 23 t at 17 km/h, a truck of 13.4 t one of 30 t at 7 km/h; no truck moves a tank of 65 t, the tracked recovery vehicle does (6 to 9 km/h). With `setMass` keeping the towed vehicle at half the weight of the tower until the ropes come off, the tank moves at 10 to 20 km/h. The road home may lead a long way round (3.6 km for a tank 1 km north of the main air base of Altis, out to 1.8 km from it), so a growing distance to the goal does not mean that the tower is lost. The driver can get stuck on the way, so it needs a timeout.
- **AI drivers and small solid things (tested in-game, 2.22):** a driver does not steer round small solid objects such as runway lights: he stands or rocks against them with the engine running. A vehicle that starts beside one finds no path: the engine stays off and its `MOVE` waypoint is skipped. Repeating the order never helps, the vehicle has to be moved (`AIC_fnc_freeVehicles`).
- **`forceFollowRoad` (tested in-game, 2.22):** do not use it. Where the engine's road network has a gap (on Altis for example at [14599, 17000] and [14230, 16407]) the vehicle stops, backs up and tries again for good. On the same routes for nine minutes 4 of 4 vehicles without it arrived and 2 of 4 with it did; columns of three hardly got away. Drivers in `AWARE` take the roads anyway.
- **Trucks beside a vehicle that has run dry (tested in-game, 2.22):** the engine draws a fuel, ammunition or repair truck to a vehicle that has run dry near by and keeps it there, whatever its waypoint is. It fills the vehicle up by itself, but slowly and not always to the top (0.78 seen). `AIC_fnc_supplyCycle` serves such a vehicle and then sends the truck on.
- **Drivers who have given up (tested in-game, 2.22):** `expectedDestination` then reports the mode `"DoNotPlan"` although the waypoint is still current. It returns an empty array for a null driver.
- **Passengers and combat (tested in-game, 2.22):** by default men in the back get out as soon as their group sees an enemy, even disarmed captives and at 30 km/h (2 of 3 trucks lost all of them within 25 s). `setUnloadInCombat [false, false]` on the vehicle keeps them in (3 of 3). There is no command that reads the setting.
- **Getting a man out of the raised-hands pose (tested in-game, 2.22):** `switchMove ""` works (24 of 24 walk). Put into `AmovPercMstpSlowWrflDnon` most of them stand still for good.
- **`HandleDamage` and `exitWith` (tested in-game, 2.22):** a value returned with `exitWith` in the handler's own code is ignored. Put the code into a function and return its result: `{ _this call AIC_fnc_manHit }`.
- **Unconscious AI men (tested in-game, 2.22):** nobody shoots at a man with `setUnconscious true` and `setCaptive true`. After `setUnconscious false` an AI man on a dedicated server stays in the lying pose; `playMoveNow "UnconsciousOutProne"` gets him up, it takes 8 to 12 s until he moves normally. Damage of 0.9 set in the same frame as `setUnconscious` leaves him in a standing pose: keep it at 0.8 or less.
- **Carrying and dragging (tested in-game, 2.22):** AI men can do both with the wounded man attached. Dragging (`AcinPknlMwlkSrasWrflDb`) makes about 1 m/s, carrying (`switchMove "AcinPercMstpSrasWrflDnon"`, then `playMoveNow "AcinPercMrunSrasWrflDf"` again and again) 2.7 m/s, with `MOVE`, `TARGET`, `AUTOTARGET`, `FSM` and `ANIM` disabled and `setDir` for the direction (`AIC_fnc_carryMan`).
- **`moveOut` (tested in-game, 2.22):** out of a moving truck it kills the man. Wait until the truck stands.
- **`deleteGroup` in a group's `Empty` handler (tested in-game, 2.22):** when the group was emptied by `join` / `joinSilent`, this crashes the game (access violation), because the handler runs in the middle of that command. Delete it in the next frame: `_group spawn { deleteGroup _this }`. Men who die or are deleted do no harm.
- **Empty rifles (tested in-game, 2.22):** an AI man without a target does not reload an empty magazine, also when he gets new ones. `addPrimaryWeaponItem` puts one in.

## 11. Before you commit

- [ ] The game runs with `-showScriptErrors` and no errors appear; the RPT is clean.
- [ ] Every new function has a file **and** a `CfgFunctions` entry.
- [ ] No `execVM`, no `_this select`, and no unprivated locals
      (`grep -rn "_this select" addons/` comes back empty).
- [ ] New settings are added to `AIC_fnc_defaultSettings`, `CONTRACT.md` and `README.md`.
- [ ] Brackets and quotes balance.
- [ ] `python tests/lint-sqf.py`, `hemtt check` and `python tests/check-missions.py` report no
      errors. The last one also finds variables that are read but never set, in the mod and in the tests.
