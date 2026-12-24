# Arma 3 SQF Scripting Commands Reference

> **Source**: Bohemia Interactive Community Wiki — [Category:Scripting_Commands_by_Functionality](https://community.bistudio.com/wiki/Category:Scripting_Commands_by_Functionality) (via daily-synced [a3ref/data](https://github.com/a3ref/data) mirror; wiki data updated `2026-12-23T19:36:52Z`).
> **Coverage**: All **2657** Arma 3 SQF scripting commands across **88** functionality groups (including deprecated, broken, and special-branch commands, clearly tagged).

## SQF Language Primer (Read First)

- **Case Sensitivity**: Command names and variable names are **case-insensitive** in SQF (wiki camelCase shown by convention). Strings inside `==` are case-insensitive; use `isEqualTo` for case-sensitive and type-strict comparison.
- **Command Forms & Precedence** (highest → lowest):
  1. **Parentheses / grouping**: `( ... )`, array literals `[a, b]`, code blocks `{ ... }`
  2. **Nullary commands** (0 args): `player`, `time`, `diag_fps`
  3. **Unary commands** (right arg only): `alive unit`, `!cond`, `count arr`, `getPos obj`
  4. **Binary commands** (left & right args), highest first; the same level goes left to right:
     `#` (array index), then `^`, then `*` `/` `%` `mod` `atan2`, then `+` `-` `min` `max`, then `else`, then **every named binary command** (`select`, `setPos`, `distance`, `in`, ... and `:`), then comparisons (`==` `!=` `<` `>` `<=` `>=` `>>`), then `&&` / `and`, then `||` / `or`.
     - `a + b select 0` parses as `(a + b) select 0`; write `a + (b select 0)` if that is meant.
     - `2 + 3 * 4` is 14. `_a distance _b < 50` parses as `(_a distance _b) < 50`.
     - **Unary binds tighter than any binary**: `!a && b` parses as `(!a) && b`, and `sleep 10 + random 20` as `(sleep 10) + random 20`.
  5. **Assignment & statements**: Terminate statements with `;`. The last expression before `}` / EOF is the implicit return value (no `return` keyword).
- **Variables & Scopes**:
  - **Local variables** start with `_` (e.g., `_pos`). Always declare with `private _var = ...;` to avoid leaking/overwriting outer scopes.
  - **Global variables** have no `_` prefix and live in `missionNamespace` (unless accessed via `uiNamespace`, `profileNamespace`, `parsingNamespace`, or `localNamespace`).
  - **Magic variables**: `_this` (arguments passed to script/function/event handler), `_x` (current element in `forEach` / `apply` / `select` / `findIf`), `_forEachIndex` (index in `forEach`), `_fnc_scriptName`, `_fnc_scriptNameParent`, `_thisScript`, `_thisEvent`, `_thisEventHandler`.
- **Core Data Types**: `Any`, `Array`, `Boolean`, `Code`, `Config`, `Control`, `DiaryRecord`, `Display`, `EdenEntity`, `EditorObject`, `Group`, `HashMap`, `HashMapObject`, `Location`, `Namespace`, `Nothing`, `Number`, `Object`, `Script`, `Side`, `String`, `StructuredText`, `Task`, `TeamMember`, `Void` (uninitialized / `nil`).
- **Execution Models**:
  - **Unscheduled** (`call`, event handlers, triggers, UI handlers, `onEachFrame`): runs atomically in a single frame; **cannot** use `sleep` / `uiSleep` / `waitUntil`.
  - **Scheduled** (`spawn`, `execVM`): yields across frames under a 3 ms per-frame scheduler budget; supports `sleep`, `uiSleep`, `waitUntil`.
- **Control Flow Quick Note**:
  - `if (cond) then { ... } else { ... };` — `else` can be omitted; `then` takes code only, never plain values: `private _v = if (cond) then { 1 } else { 2 };`, or with both in an array: `if (cond) then [{ 1 }, { 2 }]`.
  - `switch (val) do { case x: { ... }; default { ... }; };` — no fall-through needed (unlike C), **do not** use `break` inside `case`.
  - Loops: `for "_i" from 0 to 10 step 1 do { ... };`, `{ ... } forEach _arr;`, `while { cond } do { ... };`, `private _res = _arr apply { ... };`, `private _filtered = _arr select { ... };`.
- **Comments**: `// line comment` and `/* block comment */`. Strings use double quotes `"..."` (escape quotes as `""`) or single quotes `'...'`.
- **Locality Notation** (critical in multiplayer):
  - `AL` = Argument must be **Local** to executing machine | `AG` = Argument can be **Global** (any machine)
  - `EL` = Effect is **Local** only to executing machine | `EG` = Effect is **Global** (broadcast to all machines)
  - `SE` = **Server Execution** only (must run on server)
- **Status / Branch Tags**:
  - `[DEPRECATED -> x]` = avoid; prefer replacement `x`
  - `[BROKEN]` = broken or non-functional in current Arma 3
  - `[diag]` / `[prof]` / `[dev]` = only available in Diagnostic / Profiling / Dev builds
- **Cross-references**: Commands belonging to multiple groups show their full entry in their **primary group** and list `(see *<Group>*)` in secondary groups to avoid duplication.
- **Note on Entry Format**:
  - `### name` (with optional `(op: sym)`) followed by [locality | A3 version | status/branch]
  - One or more syntax lines: ` syntax -> ReturnType (params) `
  - Description from the BI Community Wiki.

## Command Groups (88)
- [AI Behaviour](#ai-behaviour) (22)
- [Animations](#animations) (28)
- [Arrays](#arrays) (36)
- [Artillery](#artillery) (8)
- [Briefing](#briefing) (62)
- [Broken Commands](#broken-commands) (33)
- [Camera Control](#camera-control) (67)
- [Config](#config) (28)
- [Containers](#containers) (48)
- [Conversations](#conversations) (8)
- [Curator](#curator) (44)
- [Custom Panels](#custom-panels) (8)
- [Custom Radio and Chat](#custom-radio-and-chat) (8)
- [Diagnostic](#diagnostic) (49)
- [Difficulty](#difficulty) (11)
- [DLC](#dlc) (11)
- [Dynamic Simulation](#dynamic-simulation) (12)
- [Eden Editor](#eden-editor) (56)
- [Environment](#environment) (66)
- [Event Handlers](#event-handlers) (47)
- [Flags](#flags) (11)
- [Game 2 Editor](#game-2-editor) (57)
- [Groups](#groups) (50)
- [GUI Control](#gui-control) (129)
- [GUI Control - Controls Table](#gui-control---controls-table) (19)
- [GUI Control - Event Handlers](#gui-control---event-handlers) (9)
- [GUI Control - HTML](#gui-control---html) (22)
- [GUI Control - ListBox](#gui-control---listbox) (40)
- [GUI Control - ListNBox](#gui-control---listnbox) (38)
- [GUI Control - Map](#gui-control---map) (23)
- [GUI Control - Menu](#gui-control---menu) (27)
- [GUI Control - Object](#gui-control---object) (9)
- [GUI Control - Positioning](#gui-control---positioning) (28)
- [GUI Control - Tree View](#gui-control---tree-view) (37)
- [HashMap](#hashmap) (19)
- [High Command](#high-command) (27)
- [Interaction](#interaction) (67)
- [Leaderboards](#leaderboards) (9)
- [Lights](#lights) (30)
- [Localization](#localization) (5)
- [Locations](#locations) (31)
- [Map](#map) (14)
- [Markers](#markers) (49)
- [Math](#math) (40)
- [Math - Geometry](#math---geometry) (24)
- [Math - Vectors](#math---vectors) (28)
- [Mines](#mines) (10)
- [Mission Information](#mission-information) (40)
- [Mods and Addons](#mods-and-addons) (11)
- [Multiplayer](#multiplayer) (78)
- [Namespaces](#namespaces) (16)
- [Object Detection](#object-detection) (41)
- [Object Manipulation](#object-manipulation) (260)
- [Particles](#particles) (8)
- [Performance Profiling](#performance-profiling) (9)
- [PhysX](#physx) (22)
- [Pilot Camera](#pilot-camera) (10)
- [Positions](#positions) (52)
- [Program Flow](#program-flow) (49)
- [Radio and Chat](#radio-and-chat) (41)
- [Remote Control](#remote-control) (21)
- [Render Time Scope](#render-time-scope) (18)
- [Roads and Airports](#roads-and-airports) (10)
- [Ropes and Sling Loading](#ropes-and-sling-loading) (22)
- [RTD](#rtd) (39)
- [Sensors](#sensors) (19)
- [Sides](#sides) (36)
- [Sounds](#sounds) (62)
- [Stamina System](#stamina-system) (21)
- [Strings](#strings) (43)
- [Strings - Regular Expression](#strings---regular-expression) (3)
- [Structured Text](#structured-text) (11)
- [System](#system) (84)
- [Team Switch](#team-switch) (8)
- [Teams](#teams) (22)
- [Time](#time) (15)
- [Triggers](#triggers) (33)
- [Turrets](#turrets) (34)
- [Unit Control](#unit-control) (80)
- [Unit Identity](#unit-identity) (20)
- [Unit Inventory](#unit-inventory) (126)
- [Variables](#variables) (62)
- [Vehicle in Vehicle Transport](#vehicle-in-vehicle-transport) (6)
- [Vehicle Inventory](#vehicle-inventory) (38)
- [Vehicle Loadouts](#vehicle-loadouts) (10)
- [Waypoints](#waypoints) (63)
- [Weapon Pool](#weapon-pool) (14)
- [Weapons](#weapons) (53)

---

## AI Behaviour

### `behaviour` [AG | A3 0.50]
- `behaviour unit` -> `String` (unit: Object)
Returns the behaviour of the individual unit, this is why it only accepts Object as the argument. For Arma 3 behaviour explanation see Arma_3_AI_Behavior

### `checkAIFeature` [A3 0.50]
- `checkAIFeature feature` -> `Boolean` (feature: String)
- `unit checkAIFeature feature` -> `Boolean` (unit: Object, feature: String) [since arma3 1.96]
Checks if the given AI feature is currently enabled.

### `combatBehaviour` [AG | A3 2.04]
*Also in: Groups*
- `combatBehaviour unitOrGroup` -> `String` (unitOrGroup: Object | Group)
Returns combat behaviour of unit or group. To set unit or group behaviour see setCombatBehaviour. The behaviour is one of:

### `disableAI` [AL EG | A3 0.50]
- `unit disableAI feature` -> `Nothing` (unit: Object, feature: String)
Disables parts of the AI behaviour to get a better control over the actions of a unit. If the unit changes locality, this command might need to be executed again at the new locality to maintain effect. WARNING: This command might cause unexpected behaviour when used on a player-controlled unit.

### `enableAI` [AL EG | A3 0.50]
- `unit enableAI skilltype` -> `Nothing` (unit: Object, skilltype: String)
Enables parts of the AI behavior that was disabled by disableAI. IMPORTANT: When player switches and leaves behind AI unit, you need to enable "TeamSwitch" AI on it `_unit enableAI "TeamSwitch";` so that the unit continues with waypoints. NOTE: **Arma 3:** Since Arma 3 v1.96 it is possible to return the state of the given AI flag via checkAIFeature or set it using alias command enableAIFeature.

### `enableAIFeature` [A3 0.50]
- `feature enableAIFeature enable` -> `Nothing` (feature: String, enable: Boolean)
- `unit enableAIFeature [feature, enable]` -> `Nothing` (unit: Object, feature: String, enable: Boolean) [since arma3 1.96]
Enables/disables given AI feature.

### `getUnitState` [AL | A3 2.18]
- `getUnitState unit` -> `String` (unit: Object)
Returns current state of the given AI unit.

### `isAISteeringComponentEnabled` [AL | A3 2.18]
- `isAISteeringComponentEnabled vehicle` -> `Boolean` (vehicle: Object)
Returns whether the AI steering component feature is enabled for the specified vehicle.

### `isUsingAISteeringComponent` [A3 2.18]
- `isUsingAISteeringComponent` -> `Boolean`
Returns whether the AI steering component setting is enabled globally.

### `setCombatBehaviour` [AL EG | A3 2.04]
*Also in: Groups*
- `unit setCombatBehaviour behaviour` -> `Nothing` (unit: Object, behaviour: String)
- `group setCombatBehaviour behaviour` -> `Nothing` (group: Group, behaviour: String)
Sets an individual unit entity behaviour (main syntax) or a group entity behaviour (alternative syntax). The group in this case is a Group entity and not a simple collection of units. To retrieve unit or group behaviour see combatBehaviour. NOTE: See AI Behaviour for details of the effect of this command on AI units. Group behaviour usually is "CARELESS" or "SAFE" | Command | Applies To | |---|---| | setBehaviour | **Every unit** in the group, but **not the group** itself | | setBehaviourStrong | **Every unit** in the group, and the **group** itself | | setCombatBehaviour | If argument is Object, only that **unit**, and if argument is Group, the **group** itself (not its units) |

### `setSkill` [AL EG | A3 0.50]
- `unit setSkill skill` -> `Nothing` (unit: Object, skill: Number)
- `unit setSkill [skillName, value]` -> `Nothing` (unit: Object, skillName: String, value: Number) [since arma1 1.00]
Sets the skill level of given unit. The value of a sub-skill is interpolated into a range defined in CfgAISkill.

### `setUnitAbility` [A3 0.50]
- `unit setUnitAbility value` -> `Nothing` (unit: Object, value: Number)
Sets skill of given unit. Unlike setSkill, setUnitAbility can set values > 1. Even though the skill command will correctly return set value, the actual unit ability will be capped to max available.

### `setUnitCombatMode` [A3 2.02]
- `unit setUnitCombatMode mode` -> `Nothing` (unit: Object, mode: String)
Sets **unit's** combat mode (engagement rules). For AI group combat mode see setCombatMode. See Combat Modes for more information on combat modes.

### `skill` [A3 0.50]
- `skill unit` -> `Number` (unit: Object)
- `unit skill skillName` -> `Number` (unit: Object, skillName: String) [since arma1 1.00]
Returns current skill of a unit, in range between 0 to 1, 1 being the highest level of skill. NOTE: - Skill of AI units set via the slider in unit placement screen varies from 0.2 to 1.0. - If the **superAI** difficulty settings is enabled, all units have skill of 1.0 regardless of the skill slider.

### `skillFinal` [A3 1.08]
- `unit skillFinal skillName` -> `Number` (unit: Object, skillName: String)
Returns final, recalculated sub skill value of given unit. (with regard to AI Level coefficient (Difficulty settings)).

### `unitCombatMode` [A3 2.02]
- `unitCombatMode unit` -> `String` (unit: Object)
Gets individual unit's combat mode. For more information see setUnitCombatMode.

### `useAISteeringComponent` [AL EG | A3 1.60]
- `useAISteeringComponent enabled` -> `Nothing` (enabled: Boolean)
- `vehicle useAISteeringComponent enabled` -> `Nothing` (vehicle: Object, enabled: Boolean) [since arma3 2.18]
Enable the new [AI driving](https://forums.bistudio.com/topic/191515-ai-driving-feedback-topic/), used to test the old and new AI driving. IMPORTANT: setDriveOnPath does not work if the vehicle doesn't have an AI steering component or if it's disabled.

**Also in this group:** `combatMode` *(see Groups)*, `expectedDestination` *(see Unit Control)*, `setBehaviour` *(see Groups)*, `setBehaviourStrong` *(see Groups)*, `setCombatMode` *(see Groups)*


## Animations

### `animate` [AG EG | A3 0.50]
- `object animate [animationName, phase, speed]` -> `Nothing` (object: Object, animationName: String, phase: Number, speed?: Boolean | Number=false)
Activates given object animation. Animation is defined in CfgModels animations class. Class names listed in CfgVehicles AnimationSources bound to "Proxy" controller can also be animated with animate command (see Arma 3: createVehicle/vehicles). NOTE: Since Arma 3 v2.24 parachutes are supported. The phases for a parachute animation are: 0...1 - pulling of the parachute from the bag, 1...2 - opening of the canopy, 2...3 packing of the canopy. The animation name is "". You can only skip forward the animation of the parachute. For example: `_para animate ["", 1]; // skips parachute animation forward to the canopy ope...` Giving negative phase would delay the whole parachute opening animation until the phase rolls up to 0. See also animationPhase NOTE: **Arma 3:** - It is recommended that animateSource command is used instead of animate whenever is possible, as it is more efficient and optimised for multiplayer - Since Arma 3 v1.58 animation names can be obtained with animationNames WARNING: Mixing animateSource command with animate command to animate the same part may produce some undefined behaviour.

### `animateBay` [AG EL | A3 1.70]
*Also in: Vehicle Loadouts*
- `vehicle animateBay [bay, animphase, instant]` -> `Nothing` (vehicle: Object, bay: Number, animphase: Number, instant?: Boolean=false)
Forces animation of bay to given state, -1 for reset to engine handling, can cause weapon inoperative, because weapon is released when bay state == 1. NOTE: While there is no getter to read the animation phase of the given bay, the animationPhase command can be used with the individual bay door name from animationNames as a workaround (See Example 3).

### `animateDoor` [AG EG | A3 0.50]
- `object animateDoor [doorname, phase, instant]` -> `Nothing` (object: Object, doorname: String, phase: Number, instant?: Boolean=false)
Animates a door on a vehicle. Animation is defined in config file in CfgVehicles -> AnimationSources. Wanted animation phase is set with phase param. This command works only on animation sources with "door" controller. Door_L in the example below can be animated with animateDoor but not CargoRamp_Open: `heli animateDoor ["Door_L", 1];` IMPORTANT: animateDoor `phase` param will be rounded: anything >0.5 will be rounded to 1 and <=0.5 will be rounded to 0. Therefore it is not possible to open a door half way with this command `class AnimationSources { class CargoRamp_Open { source = "user"; animPeriod =...` To animate doors or other sources that have "user" controller, use animate command, or even better, animateSource (recommended). Sources with "hit" controller can be animated with setHitPointDamage command applied to the name contained in hitpoint property. For availability of animation sources and their controller types see: Arma 3: createVehicle/vehicles

### `animatePylon` [A3 1.70]
*Also in: Vehicle Loadouts*
- `vehicle animatePylon [pylon, animphase, instant]` -> `Nothing` (vehicle: Object, pylon: Number | String, animphase: Number, instant?: Boolean)
Force animation of pylon to given state, -1 for reset to engine handling, can cause weapon inoperative, because weapon is released when pylon state == 1.

### `animateSource` [AG EG | A3 1.58]
- `object animateSource [source, phase, speed]` -> `Nothing` (object: Object, source: String, phase: Number, speed?: Boolean | Number=false)
Process an animation of the object. If animate uses class name from CfgModels *Animations*, animateSource uses name defined by the *source* property. AnimationSources can animate multiple animate Animations. AnimationSource is defined in CfgVehicles' AnimationSources (see Arma 3: createVehicle/vehicles). NOTE: **Arma 3:** It is recommended that animateSource command is used instead of animate whenever is possible, as it is more efficient and optimized for MP WARNING: Mixing animateSource command with animate command to animate the same part may produce some undefined behaviour.

### `animationNames` [A3 1.58]
- `animationNames object` -> `Array<String>` (object: Object)
Returns Array of Strings where elements are the names of model animations, which should theoretically be available for use with animate command. However in practice this depends on whether animation is also made available for use in scripts via config.

### `animationPhase` [AG | A3 0.50]
- `object animationPhase animationName` -> `Number` (object: Object, animationName: String)
Returns the phase of the given animation on the given object. Animation can be scripted (animate, animateSource, animateDoor) or engine driven. Animation names for an object could be found out with animationNames command. When animation is rotation, like with "MainTurret" for example, the output is in radians, to convert to degrees use deg command. NOTE: Since Arma 3 v2.24 parachutes are supported. The phases for a parachute animation are: 0...1 - pulling of the parachute from the bag, 1...2 - opening of the canopy, 2...3 packing of the canopy. The animation name is "". `_para animationPhase ""; // current animation phase` See also animate

### `animationSourcePhase` [A3 1.58]
- `object animationSourcePhase source` -> `Number` (object: Object, source: String)
Returns current animation phase of given source. Similar to animationPhase or doorPhase but designed to complement animateSource. This command could be used to obtain relative turret direction and gun elevation on a vehicle (see Example 2).

### `animationState` [AG | A3 0.50]
- `animationState unitName` -> `String` (unitName: Object)
Returns the name of a unit's current primary animation. Seems to be forced to lower case in Arma 3. NOTE: Up until Arma 3 v2.20 this command only worked for a man unit, and other units such as animals couldn't use this command. As of Arma 3 v2.22 animals are supported as well.

### `doorPhase` [A3 0.50]
- `object doorPhase door` -> `Number` (object: Object, door: String)
Return animation phase of door on vehicle.

### `gestureState` [AG | A3 2.06]
- `gestureState unitName` -> `String` (unitName: Object)
Returns the name of a unit's current gesture. Seems to be forced to lower case in Arma 3. NOTE: This command is only for a man unit, other units such as animals cannot use this command.

### `getAnimAimPrecision` [A3 1.54]
*Also in: Stamina System*
- `getAnimAimPrecision unit` -> `Number` (unit: Object)
Returns aim precision for current animation

### `getAnimSpeedCoef` [A3 1.54]
*Also in: Stamina System*
- `getAnimSpeedCoef unit` -> `Number` (unit: Object)
Get coefficient for animation speed.

### `getUnitMovesInfo` [AG | A3 2.18]
- `getUnitMovesInfo unit` -> `Array` (unit: Object)
- `unit getUnitMovesInfo index` -> `Anything` (unit: Object, index: Number)
Returns various information about the unit moves (primary animation) and gestures (masked animation) NOTE: Up until Arma 3 v2.20 this command only worked for a man unit, and other units such as animals couldn't use this command. As of Arma 3 v2.22 animals are supported as well.

### `moveTime` [A3 0.50]
- `moveTime soldier` -> `Number` (soldier: Object)
Returns the current time of the most important RTM animation currently being played on the soldier.

### `playActionNow` [AL EG | A3 0.50]
- `soldier playActionNow action` -> `Nothing` (soldier: Object, action: String)
When used on a person, a smooth transition to the given action will be initiated, but all previous playAction are discarded. NOTE: **Arma 3:** For Arma 3 actions, see playAction/actions.

### `playGesture` [A3 0.50]
- `soldier playGesture moveName` -> `Nothing` (soldier: Object, moveName: String)
When used on a person,a smooth transition to the given move will be initiated. **Command doesn't seem to be functional** NOTE: **Arma 3:** Use switchGesture instead (the alternative syntax, sinceArma 3 v2.18)

### `playMove` [AL EG | A3 0.50]
- `unitName playMove moveName` -> `Nothing` (unitName: Object, moveName: String)
When used on a person, smooth transition to given move will be done. The difference between playMove and playMoveNow is that playMove adds another move to the move queue, while playMoveNow replaces the whole move queue with new move (see Example 2). NOTE: see Category:Moves for respective games animations. IMPORTANT: A transition is only possible if the current and provided animation nodes are connected to each other in config (via connectTo/From and interpolateTo/From). The connection can be indirect (using intermediate animations)

### `playMoveNow` [AL EG | A3 0.50]
- `soldier playMoveNow moveName` -> `Nothing` (soldier: Object, moveName: String)
When used on a person,a smooth transition to the given move will be initiated, but all previous playMove are discarded. The difference between playMove and playMoveNow is that playMove adds another move to the move queue, while playMoveNow replaces the whole move queue with new move (see Example 2). NOTE: see Category:Moves for respective games animations. IMPORTANT: A transition is only possible if the current and provided animation nodes are connected to each other in config (via connectTo/From and interpolateTo/From). The connection can be indirect (using intermediate animations).

### `setAnimSpeedCoef` [AG EL | A3 1.54]
*Also in: Stamina System*
- `unit setAnimSpeedCoef coef` -> `Nothing` (unit: Object, coef: Number)
Sets a coefficient for animation speed (0.5 will play animations half the speed, 2 twice the speed). Doesn't affect upper body animations (reloading, etc.)

### `setFaceAnimation` [A3 0.50 | BROKEN]
*Also in: Broken Commands*
- `unit setFaceAnimation blink` -> `Nothing` (unit: Object, blink: Number)
Sets facial animation phase (eye blinking). NOTE: This command is not functional in Arma 3.

### `switchGesture` [AL EG | A3 0.50]
- `soldier switchGesture moveName` -> `Nothing` (soldier: Object, moveName: String)
- `soldier switchGesture [moveName, time, blendFactor, resetAim]` -> `Nothing` (soldier: Object, moveName: String, time?: Number=0, blendFactor?: Number=1, resetAim?: Boolean=true) [since arma3 2.18]
When used on a person,the given move is started immediately (without transition). NOTE: **Arma 3:** Since Arma 3 v2.18 it is possible to play gesture states (define in config under `"CfgGesturesMale" >> "states"` for male soldiers). In addition, it is also possible to play move states (define in config under `"CfgMovesMaleSdr" >> "states"` for male soldiers) as gestures if they have a valid mask defined in their configs (for example, weapon switching animations have a "WeaponSwitching" mask that only affects the upper body, so they work correctly with this command).

### `switchMove` [AL EG | A3 0.50]
- `person switchMove moveName` -> `Nothing` (person: Object, moveName: String)
- `person switchMove [moveName, time, blendFactor, resetAim]` -> `Nothing` (person: Object, moveName: String, time?: Number=0, blendFactor?: Number=1, resetAim?: Boolean=true) [since arma3 2.18]
Immediately applies given animation to the unit. For a smooth transition from the current animation (by connecting animations successively, e.g `CurrentAnim -> Intermediate1 -> Intermediate2 -> TargetAnim`), use playMove or playMoveNow. NOTE: see Category:Moves for respective games animations. This command first resets the unit's animation states (including aiming state, gesture state, etc.) then puts the unit in the first frame of the animation (therefore showing no transition). If an invalid animation is provided, the unit's animations will be reset but no new animation will be played (see Example 3). NOTE: It is a good practice to always use playMoveNow after switchMove to make sure the animation plays correctly when using the first syntax: `_unit switchMove "myMove"; _unit playMoveNow "myMove";` The alternative syntax does this automatically.

### `useAudioTimeForMoves` [A3 0.50]
- `soldier useAudioTimeForMoves toggle` -> `Nothing` (soldier: Object, toggle: Boolean)
Switch between elapsed game time and audio time being used as animation timer. Used for audio/animation synchronization.

**Also in this group:** `elevatePeriscope` *(see Object Manipulation)*, `periscopeElevation` *(see Object Manipulation)*, `playAction` *(see Unit Control)*, `switchAction` *(see Unit Control)*


## Arrays

### `append` [A3 1.40]
- `array1 append array2` -> `Nothing` (array1: Array<Anything>, array2: Array<Anything>)
Appends array2 to the back of array1 modifying array1. See insert for an "appendUnique" equivalent. NOTE: append does not return array, it modifies the existing array. If you need to return a copy, use "+": `array3 = array1 + array2;`

### `apply` [A3 1.56]
*Also in: HashMap*
- `array apply code` -> `Array<Anything>` (array: Array<Anything>, code: Code)
- `hashmap apply code` -> `Array<Anything>` (hashmap: HashMap, code: Code) [since arma3 2.04]
Applies the given code to each element of the given data structure and collects the results in an array.

### `arrayIntersect` [A3 1.48]
- `array1 arrayIntersect array2` -> `Array<Anything>` (array1: Array<Anything>, array2: Array<Anything>)
Intersects two arrays returning an array of unique common elements, avoiding nil values. Using the same array as both parameters will return unique elements of that array. Intersects only the first dimension of said arrays. NOTE: From Arma 3 v 2.14 the order of the intersected elements would follow 'array1' order

### `count` [A3 0.50]
*Also in: Strings, Config, HashMap*
- `count value` -> `Number` (value: String | Config | HashMap | Array<Anything>)
- `condition count array` -> `Number` (condition: Code, array: Array<Anything>)
Can be used to count: - The number of elements in an array (returns the already internally known array size) - The number of elements in an array matching the condition - The number of sub-entries in a config entry - Arma 3 v1.28 The number of characters in an ANSI string > [!NOTE] > If Unicode support is desired, see forceUnicode.

### `deleteAt` [A3 1.32]
*Also in: HashMap*
- `array deleteAt index` -> `Anything | Nothing` (array: Array<Anything>, index: Number)
- `hashMap deleteAt key` -> `Anything` (hashMap: HashMap, key: HashMapKey) [since arma3 2.02]
- `array deleteAt indexes` -> `Array<Anything>` (array: Array<Anything>, indexes: Array<Number>) [since arma3 2.18]
Removes array element at the given index and returns removed element (modifies the original array, just like resize or set). NOTE: For the main Array variant, if the index is a negative Number, no error will appear, making it ideal for using with find (see Example 2) or findIf (see Example 3).

### `deleteRange` [A3 1.32]
- `array deleteRange [from, count]` -> `Nothing` (array: Array<Anything>, from: Number, count: Number)
Removes a range of array elements from the given array. Modifies the original array, just like resize or set.

### `findAny` [A3 2.10]
- `searchIn findAny toFind` -> `Number` (searchIn: Array<Anything>, toFind: Array<Anything>)
Returns the zero-based index of the first element in array A that also exists in array B. If no common elements exist it returns -1. Similar in functionality as find's first syntax, but the second parameter is an array of elements to find.

### `findIf` [A3 1.82]
- `array findIf code` -> `Number` (array: Array, code: Code)
Searches for an element within array for which the code evaluates to true. Returns the zero-based index on success or -1 if not found. Code on the right side of the command is evaluated for each element of the array, processed element can be referenced in code as _x. NOTE: findIf terminates as soon as it finds an element that fulfills the condition, thus it is more efficient than count in scenarios where a check for presence / absence of at least one element should be done (See Example 2).

### `flatten` [A3 2.02]
- `flatten array` -> `Array<Anything>` (array: Array<Anything>)
Flattens an array.

### `pushBack` [A3 1.26]
- `array pushBack element` -> `Number` (array: Array<Anything>, element: Anything)
Insert an element to the back of the given array. This command modifies the original array. (see also: pushBackUnique)

### `pushBackUnique` [A3 1.56]
- `array pushBackUnique element` -> `Number` (array: Array<Anything>, element: Anything)
Adds element to the back of the given array but only if it is unique to the array. The index of the added element is returned upon success, otherwise -1. This command modifies the original array. NOTE: Adding string elements is **case sensitive**.

### `resize` [A3 0.50]
- `array resize count` -> `Nothing` (array: Array<Anything>, count: Number)
- `array resize [count, fill]` -> `Nothing` (array: Array<Anything>, count: Number, fill: Anything) [since arma3 2.10]
Changes the size of the given array. The command does not return new array, it resizes the source array to the desired number of elements. If the new size is bigger than the current size, the new places are filled with nil. The alternative syntax allows to fill resized positions with a given value. Array and HashMap values are copied.

### `reverse` [A3 1.24]
- `reverse array` -> `Nothing` (array: Array<Anything>)
- `reverse string` -> `String` (string: String) [since arma3 2.02]
Reverses given array by reference (modifies the original array, just like resize). The alternative syntax can be used to reverse a ANSI string. If Unicode support is desired, see forceUnicode.

### `select` [A3 0.50]
*Also in: Strings, Config*
- `array select index` -> `Anything` (array: Array<Anything>, index: Number)
- `array select boolean` -> `Anything` (array: Array<Anything>, boolean: Boolean)
- `config select index` -> `Config` (config: Config, index: Number) [since arma1 1.00]
- `string select [start, length]` -> `String` (string: String, start: Number, length?: Number=string's length) [since arma3 1.28]
- `array select [start, count]` -> `Array` (array: Array<Anything>, start: Number, count?: Number) [since arma3 1.32]
- `array select expression` -> `Array` (array: Array<Anything>, expression: Code) [since arma3 1.56]
Selects an element from an array, config entry from Config or substring from a string or a range from an array.

### `selectMax` [A3 1.66]
- `selectMax array` -> `Number` (array: Array<Number>)
Returns the array element with maximum numerical value. Engine solution to BIS_fnc_greatestNum and BIS_fnc_findExtreme. Therefore it is expected that supplied array consists of Numbers only. Booleans however are also supported and will be evaluated as Numbers: true - 1, false - 0. nil value treated as 0. WARNING: Other non Number elements (not recommended) will be evaluated as 0 and **Bad conversion: scalar** message will be logged into .rpt.

### `selectMin` [A3 1.66]
- `selectMin array` -> `Number` (array: Array<Number>)
Returns the array element with minimum numerical value. Engine solution to BIS_fnc_lowestNum and BIS_fnc_findExtreme. Therefore it is expected that supplied array consists of Numbers only. Booleans however are also supported and will be evaluated as Numbers: true - 1, false - 0. nil value treated as 0. WARNING: Other non Number elements (not recommended) will be evaluated as 0 and **Bad conversion: scalar** message will be logged into .rpt.

### `selectRandom` [A3 1.56]
- `selectRandom array` -> `Anything` (array: Array<Anything>)
Returns a random element from the given array. Engine solution to BIS_fnc_selectRandom

### `selectRandomWeighted` [A3 1.76]
- `selectRandomWeighted valuesAndWeights` -> `Anything` (valuesAndWeights: Array)
- `values selectRandomWeighted weights` -> `Anything` (values: Array<Anything>, weights: Array<Number>)
Returns a random element from the given array according to assigned weights. Engine solution to BIS_fnc_selectRandomWeighted. A few notes: - Negative weights are not supported - If an item's weight is 0, the item is ignored - The weights don't have to total to 1 - If numbers of items and weights do not match, the shortest array is used - A single array Syntax is slightly faster than Alt Syntax

### `set` [A3 0.50]
*Also in: HashMap*
- `array set [index, value]` -> `Nothing` (array: Array<Anything>, index: Number, value: Anything)
- `hashMap set [key, value, insertOnly]` -> `Boolean` (hashMap: HashMap, key: HashMapKey, value: Anything, insertOnly?: Boolean=false) [since arma3 2.02]
Changes the element at the given zero-based index of the array. NOTE: If the index is out of bounds, the array will resize to incorporate the index as its last value, padding with nil as necessary (see Example 4).

### `sort` [A3 1.44]
- `array sort order` -> `Nothing` (array: Array<Anything>, order: Boolean)
Attempts to sort given array either in ascending (true) or descending (false) order. IMPORTANT: This will **modify** the original array!

### `toArray` [A3 0.50]
*Also in: HashMap, Strings*
- `toArray string` -> `Array<Number>` (string: String)
- `toArray hashMap` -> `Array` (hashMap: HashMap) [since arma3 2.04]
- `hashMap toArray splitArrays` -> `Array` (hashMap: HashMap, splitArrays: Boolean) [since arma3 2.04]
Converts the supplied String into an Array of Numbers. The numbers in the created array are the decimal [Unicode](https://en.wikipedia.org/wiki/Unicode) representations of characters. NOTE: **Arma 3:** Since v2.04 this command can also handle HashMaps. See alternative syntax.

**Also in this group:** `-` (op: `-`) *(see Math)*, `+` (op: `+`) *(see Math)*, `createHashMapFromArray` *(see HashMap)*, `find` *(see Strings)*, `forEach` *(see Program Flow)*, `forEachReversed` *(see Program Flow)*, `in` *(see Strings)*, `insert` *(see HashMap)*, `isArray` *(see Config)*, `isEqualTypeAll` *(see Variables)*, `isEqualTypeArray` *(see Variables)*, `param` *(see Variables)*, `params` *(see Variables)*, `parseSimpleArray` *(see Strings)*, `toString` *(see Strings)*


## Artillery

### `commandArtilleryFire` [AL | A3 0.50]
- `unit commandArtilleryFire [position, type, rounds]` -> `Nothing` (unit: Object | Array<Object>, position: PositionAGL, type: String, rounds: Number)
Orders an artillery unit to fire a burst on the given position (via the radio).

### `doArtilleryFire` [AL | A3 0.50]
- `unit doArtilleryFire [position, type, rounds]` -> `Nothing` (unit: Object | Array<Object>, position: PositionAGL, type: String, rounds: Number)
Orders an artillery unit to fire a burst on the given position (silently).

### `enableEngineArtillery` [EL | A3 0.50]
- `enableEngineArtillery enabled` -> `Nothing` (enabled: Boolean)
Enable/disable the artillery engine. This allows the user to use the artillery computer on mortar/artillery, and for AI to use it for indirect fire.

### `getArtilleryAmmo` [AG | A3 0.50]
- `getArtilleryAmmo artilleryList` -> `Array<String>` (artilleryList: Array<Object>)
Get list of all available magazines of artillery units on the list. Command returns only unique magazine types and doesn't contain any information about which unit has which magazine.

### `getArtilleryComputerSettings` [A3 0.50]
- `getArtilleryComputerSettings` -> `Array`
Returns settings from current vehicle weapon manned by player.

### `getArtilleryETA` [AG | A3 0.56]
- `unit getArtilleryETA [targetPosition, magazineType]` -> `Number` (unit: Object, targetPosition: PositionAGLS, magazineType: String)
Returns ETA to the target in seconds for given artillery unit based on target position and used magazine, -1 if target can't be hit.

### `inRangeOfArtillery` [AG | A3 0.50]
- `pos inRangeOfArtillery [units, magazineType]` -> `Boolean` (pos: Position, units: Array<Object>, magazineType: String)
Returns true if all given units are able to fire at given position with given magazineType.

### `shownArtilleryComputer` [A3 0.50]
- `shownArtilleryComputer` -> `Boolean`
Checks whether the player has the artillery computer currently open.


## Briefing

### `allDiaryRecords` [AG EL | A3 2.10]
- `person allDiaryRecords subject` -> `Array` (person: Object, subject: String)
Returns array with all Diary Records for the given subject available to the given person. See Diary for the explanation on the available subjects and their structure.

### `allDiarySubjects` [AG EL | A3 2.04]
- `allDiarySubjects person` -> `Array` (person: Object)
Returns array with all Diary subjects available to the given person. See Diary for the explanation on the available subjects and their structure.

### `briefingName` [A3 1.12]
- `briefingName` -> `String`
Returns the name of the current briefing/scenario name.

### `cancelSimpleTaskDestination` [A3 0.50]
- `cancelSimpleTaskDestination task` -> `Nothing` (task: Task)
Cancels a simple task destination.

### `createDiaryLink` [A3 0.50]
- `createDiaryLink [subject, record, text]` -> `String` (subject: String, record: Object | Task | Diary Record, text: String)
Creates a link to the given diary entry.

### `createDiaryRecord` [AL EL | A3 0.50]
- `player createDiaryRecord [subject, textInfo, task, taskState, showTitle]` -> `Diary Record` (player: Object, subject: String, textInfo: String | Array<String>, task?: Task=taskNull, taskState?: String=`"NONE"`, showTitle?: Boolean=true)
Creates a Diary entry. Supported tags and their parameters: | Tag | Options | Example | |---|---|---| | img | - *image*: String - path to image. When present, any element with it will be displayed as image.<br>- *width*: Number - image width in pixels.<br>- *height*: Number - image height in pixels.<br>- Arma 3 v2.10 *title*: String - tooltip to show on mouse over image<br>- Arma 3 v2.10 *src*: String - alternative to 'image'<br>> [!NOTE]<br>> **Arma 3:** Maximum width supported seems to be **370** pixels as a wider image will be cut off. Height should be calculated with the aspect ratio of the image. `height = 370; ratio = 16/9; height = width / ratio;` | `<img image="picture.paa" width="128" height="64" />`<br>Since Arma 3 v2.10:<br>`<img src="picture.paa" width="128" height="64" title="this is an image" />` | | font | - *color*: String - [HTML color](https://en.wikipedia.org/wiki/HTML_color) in format #aarrggbb or #rrggbb<br>- *size*: Number - font height in pixels (default: 14)<br>- *face*: String - font type (see Fonts) | `<font color="#FF00FF" size="16" face="LucidaConsoleB">Hello there</font>` | | br | N/A | `Line 1<br />Line 2` | | marker | - *name*: String - marker name | `<marker name="respawn_west">Respawn point</marker>` | | execute | - *expression*: String - executed code | `<execute expression="player setDamage 1">Die!</execute>` | | executeClose | - *expression*: String - executed code, diary is closed afterwards | `<executeClose expression="player setDamage 1">Die and close</executeClose>` | | log | - *subject*: String - subject name.<br>- *record*: String - record ID (e.g. "Record6" or "Unit1059524") | `<log subject="Hello">Get to the "Hello" subject</log>`<br>`<log subject="Hello" record="Record0">Go to the first record added to "Hello"</log>` | | gear | - *unit*: Number - unit ID | `<gear unit="123456">Open unit 123456's gear</gear>` | | teamSwitch | - *unit*: Number - unit ID | `<teamSwitch unit="123456">Switch to unit 123456</teamSwitch>` | | kick | - *id*: Number - unit ID | `<kick unit="123456">Kick player unit 123456</kick>` | | ban | - *id*: Number - unit ID | `<ban unit="123456">ban player unit 123456</ban>` | | mute | - *id*: Number - unit ID | `<mute unit="123456">mute player unit 123456</mute>` | | voteadmin | - *id*: Number - unit ID | `<voteadmin unit="123456">vote admin unit 123456</voteadmin>` | | votekick | - *id*: Number - unit ID | `<votekick unit="123456">vote kick player unit 123456</votekick>` | | currentTask | - *id*: Number - task ID<br>- *action*: String - 'n' or 's' (select) | `<currentTask id="my_task">get to my_task task</currentTask>` | NOTE: If the createDiaryRecord command fails, it returns a null record. Before Arma 3 v2.00, isNull did not work with the diary record type and diaryRecordNull did not exist. In order to verify a null record, it is possible to create a variable and compare against it: `private _recordNull = objNull createDiaryRecord []; private _createdRecord = ...`

### `createDiarySubject` [AL EL | A3 0.50]
- `player createDiarySubject [subject, displayName, picture]` -> `Number` (player: Object, subject: String, displayName: String, picture?: String=`""`)
Creates a new subject in the Diary.

### `createSimpleTask` [AG EL | A3 0.50]
- `unit createSimpleTask [name, parentTask]` -> `Task` (unit: Object, name: String, parentTask?: Task=taskNull)
Creates a new Task and adds it to the Diary. NOTE: **Arma 3:** Using the **Arma 3: Task Framework** instead is recommended NOTE: When task is added as a child, it appears as subcategory to the parent task in the Tasks menu and can be parent to another child task. However this is cosmetic appearance as each task has own id and can be referenced directly via diary link.

### `createTask` [A3 0.50]
*Also in: Teams*
- `teamMember createTask [[type, parentTask], priority, name1, value1, ...]` -> `Task` (teamMember: Team Member, type: String, parentTask?: Task, priority: Number, nameN: String, valueN: String)
Create a new AI task (subtask of parentTask). Type is name of registered task type.

### `currentTask` [A3 0.50]
- `currentTask person` -> `Task` (person: Object)
Return current task of given person.

### `currentTasks` [A3 0.50]
*Also in: Teams*
- `currentTasks teamMember` -> `Array<Task>` (teamMember: Team Member)
Returns array with all uncompleted tasks for the given agent. getVariable could be used on Task to get the following special local variables from the task: - `"_this"` Team Member - the teamMember agent the task is assigned to - `"_taskType"` String - the name of the task (see registeredTasks) - `"_thisCreated"` Number - 1 or 0 - `"_thisRunning"` Number - 1 or 0 - `"_totalCreated"` Number - total number of tasks - `"_totalRunning"` Number - total number of running tasks - `"_task"`Task - often null

### `debriefingText` [A3 0.50]
- `debriefingText end` -> `String` (end: String)
Returns debriefing text of provided end.

### `diaryRecordNull` [A3 2.00]
*Also in: Variables*
- `diaryRecordNull` -> `Diary Record`
A non-existent Diary Record. To compare non-existent objects use isNull or isEqualTo: `diaryRecordNull == diaryRecordNull; // false isNull diaryRecordNull; // true ...` NOTE: Before Arma 3 v2.00, isNull did not work with the diary record type and diaryRecordNull did not exist. In order to verify a null record, it is possible to create a variable and compare against it: `private _diaryRecordNull = objNull createDiaryRecord []; private _createdReco...`

### `diarySubjectExists` [AL | A3 0.50]
- `player diarySubjectExists name` -> `Boolean` (player: Object, name: String)
Checks whether given subject is present in the Diary of given player.

### `enableDebriefingStats` [A3 1.00]
- `enableDebriefingStats [left, top, width, height]` -> `Nothing` (left: Number, top: Number, width: Number, height: Number)
Enable debriefing score table.

### `getDebriefingText` [A3 2.06]
- `getDebriefingText end` -> `Array<String>` (end: String)
A getter for setDebriefingText.

### `objStatus` [A3 0.50]
- `objectivenumber objStatus status` -> `Nothing` (objectivenumber: String, status: String)
Sets the status of an objective that was defined in briefing.html. Status may be one of: - "ACTIVE" - "FAILED" - "DONE" - "HIDDEN" To refer to an objective that is named "OBJ_1", for example, use only the index number in this command (i.e. "1" objStatus "HIDDEN").

### `onBriefingGroup` [A3 0.50]
*Also in: Sounds, Groups, Event Handlers*
- `onBriefingGroup soundName` -> `Nothing` (soundName: String)
Select a sound declared in the Description.ext of the mission to be played the first time the Group tab is selected in the briefing.

### `onBriefingTeamSwitch` [A3 0.50]
*Also in: Sounds, Team Switch, Event Handlers*
- `onBriefingTeamSwitch soundName` -> `Nothing` (soundName: String)
Select a sound defined in the CfgSounds of the mission to be played the first time the TeamSwitch tab is selected in the briefing.

### `priority` [A3 0.50]
- `priority task` -> `Number` (task: Task)
Return the priority of the task.

### `processDiaryLink` [A3 0.50]
- `processDiaryLink link` -> `Nothing` (link: String)
Opens the Diary screen on the subject/record specified by link. To get a valid link format, use createDiaryLink.

### `registeredTasks` [A3 0.50]
*Also in: Teams*
- `registeredTasks teamMember` -> `Array<String>` (teamMember: Team Member)
Returns array with all registered task types for the given agent. The values are the names set in `CfgTasks` classes `name` property and are the same names used for unregisterTask.

### `registerTask` [A3 0.50]
*Also in: Teams*
- `teamMember registerTask entryName` -> `Boolean` (teamMember: Team Member, entryName: String)
Registers a new task type. Parameters are defined in the given config class (subclass of `CfgTasks`)

### `removeDiaryRecord` [EL | A3 1.96]
- `unit removeDiaryRecord [subject, diaryRecord]` -> `Nothing` (unit: Object, subject: String, diaryRecord: Diary Record)
Remove a log record.

### `removeDiarySubject` [EL | A3 1.96]
- `player removeDiarySubject diaryPage` -> `Nothing` (player: Object, diaryPage: String)
Removes a page and all its subjects from the Diary.

### `removeSimpleTask` [A3 0.50]
- `person removeSimpleTask task` -> `Nothing` (person: Object, task: Task)
Remove a simple task from the list of simple tasks. NOTE: If the Task to be removed is a child to some parent task and at the same time the parent to some child task, the child of this task gets orphaned and is listed in the root of Tasks tree (Tasks menu), retaining tree structure of its children.

### `selectDiarySubject` [AL EL | A3 0.50]
- `player selectDiarySubject subject` -> `Boolean` (player: Object, subject: String)
Selects a subject page in the diary. The subject page is selected but the command does not open the map by default, which could be opened with openMap if necessary.

### `sendTask` [A3 0.50]
*Also in: Teams*
- `sender sendTask [receiver,taskType,priority,name1,value1,name2,value2,...]` -> `Task` (sender: Team Member, [receiver,taskType,priority,name1,value1,name2,value2,...]: Array)
Create a new AI task (subtask of parentTask). Type is name of registered task type.

### `sendTaskResult` [A3 0.50]
- `task sendTaskResult [state,result,sentence]` -> `Nothing` (task: Task, [state,result,sentence]: Array)
Send a result of the task to the task sender.

### `setCurrentTask` [A3 0.50]
- `object setCurrentTask task` -> `Nothing` (object: Object, task: Task)
Set the task as a current task of the person.

### `setDebriefingText` [A3 0.50]
- `endType setDebriefingText [title, description]` -> `Nothing` (endType: String, title: String, description: String)
- `endType setDebriefingText [title, description, subtitle, picture, background]` -> `Nothing` (endType: String, title: String, description: String, subtitle: String, picture?: String, background?: String) [since arma3 2.06]
Sets debriefing title, text, subtitle, picture and background for a mission ending. The end type could be the engine-defined ("CONTINUE", "KILLED", "LOSER", "END1", "END2", "END3", "END4", "END5", "END6"), config-defined (see CfgDebriefing) or, with an alternative syntax of this command, any String. Given texts will be used to replace the corresponding texts on the debriefing screen. IMPORTANT: In order to benefit from alternative syntax functionality, there will have to be at least **three** arguments passed to the command; **two** arguments will trigger the old behaviour.

### `setDiaryRecordText` [A3 1.96]
- `unit setDiaryRecordText [[subject, diaryRecord], [title, text, icon]]` -> `Nothing` (unit: Object, subject: String, diaryRecord: Diary Record, title: String, text: String, icon?: String)
Set text of a log record.

### `setDiarySubjectPicture` [AG EL | A3 2.04]
- `unit setDiarySubjectPicture [subject, picture]` -> `Nothing` (unit: Object, subject: String, picture: String)
Sets a picture to be displayed on the right of the Diary subject. The picture can also be set during custom Diary subject creation, but this command also allows to change icon for the fixed subjects, like "Tasks", "Diary", "Units", "Players" and "Statistics".

### `setSimpleTaskAlwaysVisible` [EL | A3 1.58]
- `taskID setSimpleTaskAlwaysVisible state` -> `Nothing` (taskID: Task, state: Boolean)
Sets task's visibility.

### `setSimpleTaskCustomData` [A3 1.58]
- `task setSimpleTaskCustomData [iconPath, tooltip, description]` -> `Nothing` (task: Task, iconPath: String, tooltip: String, description: String)
Set custom data for the task. Tooltip will be drawn in task list on the right side. Description will be drawn in task description panel on the bottom.

### `setSimpleTaskDescription` [A3 0.50]
- `task setSimpleTaskDescription [description, descriptionShort, descriptionHUD]` -> `Nothing` (task: Task, description: String, descriptionShort: String, descriptionHUD: String)
Attach descriptions to the simple task.

### `setSimpleTaskDestination` [A3 0.50]
- `task setSimpleTaskDestination pos` -> `Nothing` (task: Task, pos: Position)
Attach a destination to the simple task. Overrides setSimpleTaskTarget

### `setSimpleTaskTarget` [A3 0.50]
- `task setSimpleTaskTarget [target, precisePosition]` -> `Nothing` (task: Task, target: Object, precisePosition: Boolean)
Attach a target to the simple task. Overrides setSimpleTaskDestination.

### `setSimpleTaskType` [A3 1.58]
- `task setSimpleTaskType taskType` -> `Nothing` (task: Task, taskType: String)
Attach type to the simple task. See Default Task Types.

### `setTaskMarkerOffset` [A3 1.58]
- `obj setTaskMarkerOffset position` -> `Nothing` (obj: Object, position: PositionRelative)
Sets the task marker position in model space.

### `setTaskResult` [A3 0.50]
- `task setTaskResult [state,result]` -> `Nothing` (task: Task, state: String, result: Anything)
Set a result of the task.

### `setTaskState` [A3 0.50]
- `task setTaskState state` -> `Nothing` (task: Task, state: String)
Set the state of a given task.

### `simpleTasks` [A3 0.50]
- `simpleTasks unit` -> `Array<Task>` (unit: Object)
Return all simple tasks assigned to given unit.

### `taskAlwaysVisible` [A3 1.58]
- `taskAlwaysVisible task` -> `Boolean` (task: Task)
Returns true if the task is flagged to be always visible or false if not.

### `taskChildren` [A3 0.50]
- `taskChildren task` -> `Array<Task>` (task: Task)
Return the child tasks of the specified task.

### `taskCompleted` [A3 0.50]
- `taskCompleted task` -> `Boolean` (task: Task)
Return if task is completed. (state Succeeded, Failed or Canceled)

### `taskCustomData` [A3 1.58]
- `taskCustomData task` -> `Array<String>` (task: Task)
Returns custom data attached to the local task or an empty array if there are no custom data attached.

### `taskDescription` [A3 0.50]
- `taskDescription task` -> `Array` (task: Task)
Returns the sub-parts of the task description.

### `taskDestination` [A3 0.50]
- `taskDestination task` -> `Position` (task: Task)
Returns the position of the task (as specified by destination parameter in config).

### `taskHint` [EL | A3 0.50]
- `taskHint [text, color, icon]` -> `Nothing` (text: String, color: Color, icon: String)
Shows info about new, changed or failed task. The text can contain several lines. `\n` is used to set a line return. NOTE: **Arma 3:** It is recommended to use BIS_fnc_showNotification in order to maintain Arma 3's visual style.

### `taskMarkerOffset` [A3 1.58]
- `taskMarkerOffset unit` -> `Array` (unit: Object)
Returns model space position for the task marker

### `taskName` [A3 2.04]
- `taskName task` -> `String` (task: Task)
Returns the name of the given task.

### `taskNull` [A3 0.50]
*Also in: Variables*
- `taskNull` -> `Task`
A non-existing Task. To compare non-existent tasks use isNull or isEqualTo: `taskNull == taskNull; // false isNull taskNull; // true taskNull isEqualTo ta...`

### `taskParent` [A3 0.50]
- `taskParent task` -> `Task` (task: Task)
Returns the parent task of the specified task.

### `taskResult` [A3 0.50]
- `taskResult task` -> `Array` (task: Task)
Send a result of the task to the task sender.

### `taskState` [A3 0.50]
- `taskState task` -> `String` (task: Task)
Returns the current state of a task.

### `taskType` [A3 1.58]
- `taskType task` -> `String` (task: Task)
Returns the type of the given task. A new task returns "Default" for the type.

### `unregisterTask` [A3 0.50]
- `teamMember unregisterTask name` -> `Boolean` (teamMember: Team Member, name: String)
Unregisters a task type from given agent. The task type is the name given in `CfgTasks` classes in `name` property. Also available from registeredTasks array.

**Also in this group:** `disableDebriefingStats` *(see Broken Commands)*, `onBriefingNotes` *(see Sounds)*, `onBriefingPlan` *(see Event Handlers)*, `type` *(see Locations)*


## Broken Commands

### `addPublicVariableEventHandler` [AG EL | A3 0.50 | BROKEN -> remoteExec, remoteExecCall]
*Also in: Event Handlers, Multiplayer, Variables*
- `varName addPublicVariableEventHandler code` -> `Nothing` (varName: String, code: Code)
- `varName addPublicVariableEventHandler [target, code]` -> `Nothing` (varName: String, target: Object | Group | Team Member, code: Code) [since arma3 1.46]
NOTE: This command is deprecated since Arma 3 v1.52 and the introduction of remoteExec and remoteExecCall. This event handler will detect if a missionNamespace variable (it is attached to) has been broadcast over network with publicVariable, publicVariableClient or publicVariableServer commands and will execute EH code upon detection. NOTE: - This EH works **only** in Multiplayer environment - There is **no way** to remove this EH - This EH will not fire on the machine that executed broadcast with publicVariable command, only on the machines that receive the broadcast - The value of broadcast variable can be exactly the same, it is the actual broadcast that triggers EH not the change in variable

### `allSites` [A3 0.50 | BROKEN]
*Also in: Sides*
- `allSites` -> `Array<Object>`
Return all sites in map. WARNING: This command is considered deprecated and is no longer supported

### `camPrepareBank` [A3 0.50 | BROKEN]
*Also in: Camera Control*
- `camera camPrepareBank bank` -> `Nothing` (camera: Object, bank: Number)
Prepares the camera bank angle. WARNING: This command is **non-functional**!

### `camPrepareDir` [A3 0.50 | BROKEN]
*Also in: Camera Control*
- `camera camPrepareDir direction` -> `Nothing` (camera: Object, direction: Number)
Prepares the camera heading. WARNING: This command is **non-functional**!

### `camPrepareDive` [A3 0.50 | BROKEN]
*Also in: Camera Control*
- `camera camPrepareDive dive` -> `Nothing` (camera: Object, dive: Number)
Prepares the camera dive angle. WARNING: This command is **non-functional**!

### `camPrepareFovRange` [A3 0.50 | BROKEN]
*Also in: Camera Control*
- `camera camPrepareFovRange [minFovRange, maxFovRange]` -> `Nothing` (camera: Object, minFovRange: Number, maxFovRange: Number)
Prepares the camera field of view range for auto zooming. WARNING: This command is **non-functional**!

### `camSetBank` [A3 0.50 | BROKEN]
*Also in: Camera Control*
- `camera camSetBank bank` -> `Nothing` (camera: Object, bank: Number)
Sets camera bank angle. Does not commit changes. WARNING: This command is **non-functional**!

### `camSetDive` [A3 0.50 | BROKEN]
*Also in: Camera Control*
- `camera camSetDive dive` -> `Nothing` (camera: Object, dive: Number)
Sets camera dive angle. Does not commit changes. WARNING: This command is **non-functional**!

### `camSetFovRange` [AL EL | A3 0.50 | BROKEN]
*Also in: Camera Control*
- `camera camSetFovRange [minFovRange, maxFovRange]` -> `Nothing` (camera: Object, minFovRange: Number, maxFovRange: Number)
Set the zoom level (**F**ield **O**f **V**iew) start and end values for automatical zooming. The default zoom level is *`0.7`* where *`0`* is the nearest and *`1`* is the most far zoom value. WARNING: This command is **non-functional**!

### `createSite` [A3 0.50 | BROKEN]
*Also in: Sides*
- `type createSite pos` -> `Object` (type: String, pos: Position)
Create a new site. WARNING: This command is considered deprecated and is no longer supported

### `createTarget` [A3 0.50 | BROKEN]
- `obj createTarget [type, position, typeAccuracy, posAccuracy]` -> `Target` (obj: Object, type: String, position: Position, typeAccuracy: Number, posAccuracy: Number)
Create a target.

### `debugFSM` [A3 0.50 | BROKEN]
- `FSMhandle debugFSM true` -> `Nothing` (FSMhandle: Number, true: Boolean)
Dump (something about FSM) to debugging output. This command is (assumed to be) non-functional in the retail version. WARNING: Non functional in retail

### `debugLog` [A3 0.50 | BROKEN]
- `debugLog anything` -> `Nothing` (anything: Anything)
Dump argument type and value to debugging output. WARNING: This command is non-functional in the retail version. Use diag_log instead.

### `deleteSite` [A3 0.50 | BROKEN]
- `deleteSite site` -> `Nothing` (site: Object)
Removes the site. WARNING: This command is considered deprecated and is no longer supported

### `deleteTarget` [A3 0.50 | BROKEN]
- `deleteTarget target` -> `Nothing` (target: Target)
Delete a target.

### `disableDebriefingStats` [A3 1.00 | BROKEN]
*Also in: Briefing*
- `disableDebriefingStats` -> `Nothing`
Disable debriefing score table. WARNING: This command is broken.

### `findCover` [A3 0.50 | BROKEN]
- `object findCover [position, hidePosition, maxDist, minDist, visibilityPosition, ignoreObject]` -> `Object` (object: Object, position: Position, hidePosition: PositionATL, maxDist: Number, minDist?: Number, visibilityPosition?: Position, ignoreObject?: Object)
Returns the object around where the unit finds cover. The minDist, visibilityPosition and ignoreObject parameters are optional. IMPORTANT: Not implemented in Arma 2 and later titles (always returns objNull).

### `getPersonUsedDLCs` [AG | A3 1.36 | BROKEN]
*Also in: DLC*
- `getPersonUsedDLCs unit` -> `Array<Number>` (unit: Object)
Returns a list of all DLCs objects the unit is currently using. For example if a unit is inside a vehicle from DLC, it will return the code of that DLC.

### `moveTarget` [A3 0.50 | BROKEN]
- `target moveTarget [position, typeAccuracy, posAccuracy]` -> `Boolean` (target: Target, position: Position, typeAccuracy: Number, posAccuracy: Number)
Change information about a target.

### `setHideBehind` [A3 0.50 | BROKEN]
- `object setHideBehind [objectWhereHide, hidePosition]` -> `Nothing` (object: Object, objectWhereHide: Object, hidePosition: Array)
Sets the data for hiding. objectWhereHide can be taken using findCover. hidePosition can be taken using getHideFrom. Command is not functional in Arma 2. WARNING: This command is not implemented!

### `setPlayable` [A3 0.50 | BROKEN]
*Also in: Multiplayer*
- `setPlayable unitName` -> `Nothing` (unitName: Object)
Create a multiplayer role for the unit. The roles created this way are used for Join In Progress and Team Switch.

### `setPosASL2` [A3 0.50 | BROKEN]
*Also in: Positions*
- `obj setPosASL2 pos` -> `Nothing` (obj: Object, pos: PositionASL)
Sets the object position. The pos array uses the PositionASL format. The version of the command does not offset based on object center. WARNING: This command was deactivated and has no effect. Use setPosWorld instead.

### `textLog` [A3 0.50 | BROKEN]
- `textLog anything` -> `Nothing` (anything: Anything)
Dump argument value to debugging output. WARNING: This command is non-functional in the retail version

### `textLogFormat` [A3 0.50 | BROKEN]
- `textLogFormat [format, arg1, arg2, argN]` -> `Nothing` (format: String, arg1: Anything, arg2: Anything, argN: Anything)
Debugging output. WARNING: This command is non-functional in the retail version

### `unlockAchievement` [A3 0.50 | BROKEN]
*Also in: System*
- `unlockAchievement name` -> `Boolean` (name: String)
Unlocks the given achievement. The achievements are listed in CfgAchievements, however none of the currently listed achievements is used in Arma 3, hence the command always returns false. IMPORTANT: This command is obsolete and was used in the experimental (unreleased) Arma 2 Xbox 360 version as stated [here](https://forums.bohemia.net/forums/topic/187873-unlockachievment-command/?tab=comments#comment-2978436). NOTE: **Arma 3:** To unlock a Steam Achievement for Arma 3, see setStatValue.

**Also in this group:** `echo` *(see Diagnostic)*, `halt` *(see Program Flow)*, `menuShortcutText` *(see GUI Control - Menu)*, `setFaceAnimation` *(see Animations)*, `setSystemOfUnits` *(see System)*, `setVehicleId` *(see Object Manipulation)*, `showWarrant` *(see Interaction)*, `simulSetHumidity` *(see Environment)*


## Camera Control

### `addCamShake` [EL | A3 0.50]
- `addCamShake [power, duration, frequency]` -> `Nothing` (power: Number, duration: Number, frequency: Number)
Creates the camera shaking effect, like when you are near an explosion

### `allCameras` [A3 2.18]
- `allCameras` -> `Array<Array>`
Return a list of all existing cameras.

### `apertureParams` [AL | A3 2.04]
*Also in: Lights*
- `apertureParams` -> `Array`
Returns current aperture parameters.

### `camCommand` [AL EL | A3 0.50]
- `camera camCommand command` -> `Nothing` (camera: Object, command: String)
Executes a command on the given *camera / actor* object. Known commands: | All cameras | "Camera" | "Seagull" | "CamCurator" | |---|---|---|---| | - `"manual on"`<br>- `"manual off"` | - `"inertia on"`<br>- `"inertia off"` | - `"landed"` lands the seagull<br>- `"airborne"` makes the seagull fly | - `"maxPitch (x)"` (number, in degrees)<br>- `"minPitch (x)"` (number, in degrees)<br>- `"speedDefault (x)"` (number)<br>- `"speedMax (x)"` (number)<br>- `"ceilingHeight (x)"` (number, in meters, ASL)<br>- `"atl (x)"` (on/off)<br>- `"surfaceSpeed (x)"` (on/off) | NOTE: The camCommand effect is immediate and does not need camCommit/camCommitPrepared.

### `camCommit` [AL EL | A3 0.50]
- `camera camCommit time` -> `Nothing` (camera: Object, time: Number)
Smoothly conduct the changes that were assigned to a camera within the given time. If the time is set to zero, the changes are done immediately. For `camPrepareXXX` commands use camCommitPrepared.

### `camCommitPrepared` [AL EL | A3 0.50]
- `camera camCommitPrepared time` -> `Nothing` (camera: Object, time: Number)
Smoothly conducts the changes that were assigned to a camera within the given time. If the time is set to zero, the changes are done immediately. This command is for use with `camPrepareXXX` commands. For the normal cam command use camCommit.

### `camCommitted` [A3 0.50]
- `camCommitted camera` -> `Boolean` (camera: Object)
Checks if the conduction of the last camCommit call already finished.

### `camConstuctionSetParams` [A3 0.50]
- `camera camConstuctionSetParams [position, radius, maxAboveLand]` -> `Nothing` (camera: Object, position: Position, radius: Number, maxAboveLand: Number)
Sets construction camera parameters. To work with "camconstruct" object. IMPORTANT: Beware: camCon**stu**ctionSetParams [sic].

### `camCreate` [EL | A3 0.50]
- `type camCreate position` -> `Object` (type: String, position: PositionAGL)
Create a camera or a seagull object on the given position. The creation happens immediately and doesn't wait for camCommit. Among other commands, cameraEffect must be used to enter the camera's view and camDestroy to delete the created camera. See also Camera Control. IMPORTANT: - Other objects can be created this way, but vehicles created with camCreate cannot be entered - Any unit created with camCreate will remain static - Unlike createVehicle, objects are created exactly at the given position, without consideration of the surrounding objects.

### `camDestroy` [AL EL | A3 0.50]
- `camDestroy object` -> `Nothing` (object: Object)
Destroys camera object created with camCreate. This command doesn't need camCommit. IMPORTANT: Destroying camera object does not terminate camera effect automatically, use cameraEffect prior to deleting the camera (see Example 2)

### `cameraEffect` [AL EL | A3 0.50]
- `camera cameraEffect [effectName, effectPosition, r2tName]` -> `Nothing` (camera: Object, effectName: String, effectPosition: String, r2tName?: String)
Sets the given effect on the given camera. If you want to switch the screen directly to the first-person, aiming, third-person or group view of an object, use switchCamera instead. The effect type "Terminate" is used to exit the current camera view and switch back to the player's view. Does not need camCommit. Since Arma 3 v1.74, it is possible to terminate individual r2t source. For example: `cam cameraEffect ["terminate", "back", "rtt1"]; // would terminate "rtt1" r2t...` IMPORTANT: One cannot mix and match cameraEffect and can either have multiple r2t cameras or a single camera for the whole screen. If one needs a background stream overlayed with r2t streams, this could be achieved by creating an object and using switchCamera to switch to it for background image, while using cameraEffect for r2t overlay (see Example 4).

### `cameraEffectEnableHUD` [A3 0.50]
- `cameraEffectEnableHUD enable` -> `Nothing` (enable: Boolean)
Enable / disable showing of in-game UI during currently active camera effect. By default the HUD is off, which will make results of drawIcon3D invisible, for example.

### `cameraInterest` [A3 0.50]
- `cameraInterest entity` -> `Number` (entity: Object)
Return camera interest for given entity, as set by setCameraInterest, or as autodetected.

### `cameraOn` [A3 0.50]
*Also in: Remote Control*
- `cameraOn` -> `Object`
Returns the vehicle to which the camera is attached. If you need the person, see focusOn.

### `cameraView` [A3 0.50]
- `cameraView` -> `String`
Returns mode of active camera view.

### `camPreload` [A3 0.50]
- `camera camPreload timeout` -> `Nothing` (camera: Object, timeout: Number)
Preloads the scene for the prepared camera with given timeout after which preloading is aborted. Max timeout is 30 seconds. Timeout of 0 means max timeout of 30 seconds as well. NOTE: This command will read prepared params set with camPrepareFOV, camPreparePos and camPrepareTarget, so no camCommitPrepared is necessary. If camPrepareFOV is not set, the default value is 1. If camPrepareTarget (for direction) and camPreparePos (for position) are not set, current direction and position of the camera are used. The prepared camera preload will preload main camera as well. cameraEffect is not necessary

### `camPreloaded` [A3 0.50]
- `camPreloaded camera` -> `Boolean` (camera: Object)
Checks whether the camera has finished preloading.

### `camPrepareFocus` [A3 0.50]
- `camera camPrepareFocus [distance, blur]` -> `Nothing` (camera: Object, distance: Number, blur: Number)
focusRange is . Prepares the camera focus blur. **[-1,1]** will reset default values (auto focusing), **[-1,-1]** will disable postprocessing (all is focused). Needs the call of camCommitPrepared to be conducted.

### `camPrepareFov` [A3 0.50]
- `camera camPrepareFov fieldOfView` -> `Nothing` (camera: Object, fieldOfView: Number)
Prepares the camera field of view (zoom). The default zoom level is 0.75, 0.01 is the nearest and 2 the furthest zoom value. The angle of the field of view is *atan(FOV)*2* radians when in 4:3 aspect ratio. Needs the call of camCommitPrepared to be conducted.

### `camPreparePos` [A3 0.50]
- `camera camPreparePos position` -> `Nothing` (camera: Object, position: Position)
Prepares the camera position. Needs the call of camCommitPrepared to be conducted.

### `camPrepareRelPos` [A3 0.50]
- `camera camPrepareRelPos position` -> `Nothing` (camera: Object, position: PositionRelative)
Prepares the camera position relative to the current position of the currect target (see camPrepareTarget). Needs the call of camCommitPrepared to be conducted.

### `camPrepareTarget` [A3 0.50]
- `camera camPrepareTarget position` -> `Nothing` (camera: Object, position: Position)
- `camera camPrepareTarget target` -> `Nothing` (camera: Object, target: Object)
Prepares the camera target to a position or to a target. Needs the call of camCommitPrepared to be conducted.

### `camSetDir` [AL EL | A3 0.50]
- `camera camSetDir azimuth` -> `Nothing` (camera: Object, azimuth: Number)
- `camera camSetDir direction` -> `Nothing` (camera: Object, direction: Vector3D) [since arma3 0.50]
Sets the orientation of the given camera in the direction of the given vector. Needs camCommit. Since Arma 3 v0.50, only the second syntax with a Vector3D is available.

### `camSetFocus` [A3 0.50]
- `camera camSetFocus focusRange` -> `Nothing` (camera: Object, focusRange: Array)
Sets camera focus range. It does not automatically commit changes (see camCommit). Use [-1, -1] to disable focus completely.

### `camSetFov` [AL EL | A3 0.50]
- `camera camSetFov level` -> `Nothing` (camera: Object, level: Number)
Set the zoom level (**F**ield **O**f **V**iew) of the given camera. The zoom level is from *`0.01`* for the nearest and *`8.5`* for the furthest zoom value, with a default zoom level of *`0.75`* The angle of the field of view is *`atan(FOV)*2`* radians when in 4:3 aspect ratio. Needs the call of camCommit to be conducted.

### `camSetPos` [AL EL | A3 0.50]
- `camera camSetPos position` -> `Nothing` (camera: Object, position: PositionAGL)
Sets the position of the given camera or seagull (see camCreate). It is worth mentioning that camera position can also be set with setPos, in which case it would be instant. With camSetPos it is possible to make smooth position transition in time, defined with camCommit, which is required in this case.

### `camSetRelPos` [AL EL | A3 0.50]
- `camera camSetRelPos position` -> `Nothing` (camera: Object, position: PositionRelative)
Sets the position of the given camera relative to its target, set with camSetTarget. Needs a call to camCommit to be conducted. IMPORTANT: Since it sets relative position to the target, the camSetTarget command should be executed already, before camSetRelPos.

### `camSetTarget` [AL EL | A3 0.50]
- `camera camSetTarget target` -> `Nothing` (camera: Object, target: Object)
- `camera camSetTarget position` -> `Nothing` (camera: Object, position: Position)
Set the target object or position where the given camera should point at. Needs the call of camCommit to be conducted. To reset the target use objNull.

### `camTarget` [A3 0.50]
- `camTarget camera` -> `Object` (camera: Object)
Returns camera's target.

### `camUseNVG` [A3 0.50]
- `camUseNVG set` -> `Nothing` (set: Boolean)
Set / clear using of night vision during cutscenes. This command only works with camCreate created camera that is currently the main camera for the player (see Examples).

### `directionStabilizationEnabled` [A3 2.06]
*Also in: Turrets*
- `vehicle directionStabilizationEnabled turretPath` -> `Boolean` (vehicle: Object, turretPath: Turret Path)
Get state of direction stabilization. This command returns true if the current optic mode of the selected turret has direction stabilization configured in config (`directionStabilized`) and if it is also not disabled by enableDirectionStabilization. This command can not be used to determine if the current optic of the turret has `directionStabilized` enabled in config.

### `enableCamShake` [EL | A3 0.50]
- `enableCamShake value` -> `Nothing` (value: Boolean)
Allows camera shake effects via addCamShake. If set to false, then a currently active shake effect will stop immediately. By default, shake effects are enabled, but once they have been disabled by this command, they will have to be enabled first, in order to be visible.

### `enableDirectionStabilization` [A3 2.06]
*Also in: Turrets*
- `vehicle enableDirectionStabilization [enabled, turretPath]` -> `Nothing` (vehicle: Object, enabled: Boolean, turretPath?: Turret Path)
Enables / disables direction stabilization of turrets. This command only has an effect if the current optic mode of the selected turret has `directionStabilized` configured in config.

### `enableEndDialog` [EL | A3 0.50]
*Also in: Mission Information*
- `enableEndDialog` -> `Nothing`
Enables the execution of a custom camera sequence after the players death, coded in onPlayerKilled.sqs.

### `enableGunStabilization` [A3 2.22]
*Also in: Turrets*
- `vehicle enableGunStabilization [mode, turretPath]` -> `Number` (vehicle: Object, mode: Number, turretPath: Turret Path)
Enables/disables turret gun stabilisation.

### `focusOn` [A3 2.16]
*Also in: Remote Control*
- `focusOn` -> `Object`
Returns the person the camera is focused on. If you need the vehicle, see cameraOn.

### `lockCameraTo` [AL | A3 1.26]
- `vehicle lockCameraTo [target, turretPath]` -> `Nothing` (vehicle: Object, target: Object | PositionASL, turretPath: Turret Path)
- `vehicle lockCameraTo [target, turretPath, temporary]` -> `Nothing` (vehicle: Object, target: Object | PositionASL, turretPath: Turret Path, temporary: Boolean) [since arma3 2.08]
Lock/Unlock stabilized camera to target. Works only on turrets which have optic mode selected with direction stabilization enabled. NOTE: Since Arma 3 v2.08 the command also works with non-stabilized turrets (such as main turret of a tank). See syntax 2. NOTE: The command is local to the **turret** gunner, not the vehicle.

### `lockedCameraTo` [AL | A3 2.08]
- `vehicle lockedCameraTo turretPath` -> `Nothing | Object | PositionASL` (vehicle: Object, turretPath: Turret Path)
Return the turret lock target. NOTE: The command is local to the **turret**, not the vehicle.

### `positionCameraToWorld` [A3 0.50]
*Also in: Positions*
- `positionCameraToWorld cameraPos` -> `PositionAGL` (cameraPos: PositionRelative)
Get the world coordinate space (AGL) from a camera-relative position.

### `ppEffectAdjust` [EL | A3 0.50]
- `effect ppEffectAdjust settings` -> `Nothing` (effect: String | Number, settings: Array<Anything>)
Set post process effect parameters. NOTE: The two syntaxes differ in what format of the params they accept. The syntax with PP name expects colors to be packed into arrays within main array, while the syntax with PP handle can handle both flat and packed array. Therefore it is recommended to use the universal packed format, such as shown in the examples.

### `ppEffectCommit` [A3 0.50]
- `effect ppEffectCommit commit` -> `Nothing` (effect: String, commit: Number)
- `handle ppEffectCommit commit` -> `Nothing` (handle: Number, commit: Number)
- `handles ppEffectCommit commit` -> `Nothing` (handles: Array<Number>, commit: Number)
Commit post process effect in given time.

### `ppEffectCommitted` [A3 0.50]
- `ppEffectCommitted effect` -> `Boolean` (effect: String)
- `ppEffectCommitted handle` -> `Boolean` (handle: Number)
Check whether given post process effect is committed.

### `ppEffectCreate` [A3 0.50]
- `ppEffectCreate [name, priority]` -> `Number` (name: String, priority: Number)
- `ppEffectCreate [[name1, priority1], ...]` -> `Array<Number> | Nothing` (nameN: String, priorityN: Number)
Creates Post Process Effects specified by effect name and priority. Supported effects: - "RadialBlur" - "ChromAberration" - "WetDistortion" - "ColorCorrections" - "DynamicBlur" - "FilmGrain" - "ColorInversion" - "SSAO" - "Resolution"

### `ppEffectDestroy` [A3 0.50]
- `ppEffectDestroy effect` -> `Nothing` (effect: Number)
- `ppEffectDestroy effects` -> `Nothing` (effects: Array<Number>)
Destroy Post Process Effects given by handle or array of handles.

### `ppEffectEnable` [A3 0.50]
- `effect ppEffectEnable enable` -> `Nothing` (effect: String, enable: Boolean)
- `effect ppEffectEnable enable` -> `Nothing` (effect: Number, enable: Boolean)
- `effectArray ppEffectEnable enable` -> `Nothing` (effectArray: Array<Number>, enable: Boolean)
Enable / disable Post Process Effects IMPORTANT: If effect fails to get enabled (can check it with ppEffectEnabled) try adding a little sleep in front of it.

### `ppEffectEnabled` [A3 1.56]
- `ppEffectEnabled effect` -> `Boolean` (effect: Number)
- `ppEffectEnabled effect` -> `Boolean` (effect: String) [since arma3 2.04]
Checks whether given post process effect is enabled

### `ppEffectForceInNVG` [EL | A3 0.50]
- `ppHandle ppEffectForceInNVG force` -> `Nothing` (ppHandle: Number, force: Boolean)
Forces use of Post Process Effects in NVG.

### `preloadCamera` [A3 0.50]
- `preloadCamera position` -> `Boolean` (position: Position)
Preload all textures and models around given Position to avoid visual artifacts after camera is moved. Should be used before any abrupt camera change/cut. Returns true once all data is ready. See camPreload for alternative, more flexible camera preloading.

### `resetCamShake` [EL | A3 0.50]
- `resetCamShake` -> `Nothing`
Stops any ongoing camera shake effects. Does not prevent new effects from being created. To disallow new effects altogether, enableCamShake should be used.

### `setAperture` [EL | A3 0.50]
*Also in: Lights*
- `setAperture aperture` -> `Nothing` (aperture: Number)
Sets custom eye accommodation camera aperture. NOTE: If HDR is enabled, when setAperture `value` is used it also forces setApertureNew to the following values: [`value`, `value`, `value`, 1]. Execute setApertureNew after setAperture to override this default mechanic. IMPORTANT: The aperture is set to default by the engine at the mission start. If you set it before the mission started it will reset like it never happened. Make sure you set it at the right time (see Example 2).

### `setApertureNew` [EL | A3 0.50]
*Also in: Lights*
- `setApertureNew [minimum, standard, maximum, luminance]` -> `Nothing` (minimum: Number, standard: Number, maximum: Number, luminance: Number)
- `setApertureNew [reset]` -> `Nothing` (reset: Number)
Sets custom camera aperture when HDR is enabled. Provided values should be set such as *minimum* &lte; *standard* &lte; *maximum*. NOTE: - This command has to be executed after mission start: be sure to use e.g `sleep 0.1;` for it to take effect. - If HDR is enabled (it is by default), when setAperture `value` is used it also forces setApertureNew to the following values: [`value`, `value`, `value`, 1]. Execute setApertureNew *after* setAperture to override this default mechanic.

### `setCameraInterest` [A3 0.50]
- `entity setCameraInterest interest` -> `Nothing` (entity: Object, interest: Number)
Set camera interest for given entity. Camera interest is by default 0. Any unit which is speaking has its camera interest raised to 50. Camera interest is used to focus camera to control depth of field in cutscenes. Combination of camera interest, unit position of the screen, unit movement, unit type, and some other properties is used to determine which unit to focus at. Higher camera interest increases the chance of the unit being focused.

### `setCamShakeDefParams` [EL | A3 0.50]
- `setCamShakeDefParams [power, duration, frequency, minSpeed, minMass, caliberCoefHit, vehicleCoef]` -> `Nothing` (power: Number, duration: Number, frequency: Number, minSpeed: Number, minMass: Number, caliberCoefHit: Number, vehicleCoef: Number)
Sets camera shake default parameters.

### `setCamShakeParams` [EL | A3 0.50]
- `setCamShakeParams [posCoef, vertCoef, horzCoef, bankCoef, interpolation]` -> `Nothing` (posCoef: Number, vertCoef: Number, horzCoef: Number, bankCoef: Number, interpolation: Boolean)
Sets camera shake parameters. Will not have any effect until shake is started via addCamShake.

### `setCamUseTI` [A3 0.50]
- `state setCamUseTI modeIndex` -> `Nothing` (state: Boolean, modeIndex: Number)
Sets thermal vision mode for currently used camera. This command only works with camCreate created camera that is currently the main camera for the player (see Example 2).

### `setDefaultCamera` [A3 1.10]
- `setDefaultCamera [position, direction]` -> `Nothing` (position: PositionASL, direction: Vector3D)
Sets the position and direction for the camera used after camera is set on no object (log out view when leaving MP game for example)

### `setHorizonParallaxCoef` [A3 0.50]
*Also in: System*
- `setHorizonParallaxCoef coef` -> `Nothing` (coef: Number)
Sets coef used to shift horizon position based on camera height (use 0 to disable shifting).

### `setPiPEffect` [A3 0.50]
- `name setPiPEffect [effect, optionalParam1, optionalParam2, ...]` -> `Nothing` (name: String, effect: Number, optionalParamN?: Number | Array<Number>)
Sets Render Target's visual effect (Picture-in-Picture). | Mode | Description | Parameters | |---|---|---| | 0 | Normal | [0] | | 1 | Night Vision | [1] | | 2 | Thermal Imaging | [2] | | 3 | Color Correction | [3, enabled, brightness, contrast, offset, blend [r,g,b,a], lerp [r,g,b,a], rgb [r,g,b,a]] | | 7 | Alt. Thermal Imaging 1 (Inverted) | [7] | | 8 | Alt. Thermal Imaging 2 (Green) | [8] | | 9..70 | Arma 3 v2.10 Alt. Thermal Imaging 3..64 | *[n]* |

### `showCinemaBorder` [A3 0.50]
- `showCinemaBorder show` -> `Nothing` (show: Boolean)
Forces drawing of cinema borders when using custom camera camCreate. This is normally used in cutscenes to indicate player has no control.

### `switchCamera` [A3 0.50]
- `target switchCamera mode` -> `Nothing` (target: Object, mode: String)
- `switchCamera target` -> `Nothing` (target: Object) [since arma3 1.66]
Switch camera to given vehicle / camera. Mode is one of: - **"INTERNAL"**: 1st person - **"GUNNER"**: optics / sights - **"EXTERNAL"**: 3rd person (inaccessible if difficulty settings do not allow for it) - **"GROUP"**: group - **"CARGO"**: same as "INTERNAL" If you switch to a unit in a vehicle, this command uses the correct turret. IMPORTANT: - Control over the unit is not given to the player. Use selectPlayer or a combination of switchCamera and remoteControl to achieve this. - Always switchCamera first (when needed) **before** using remoteControl as doing it after may lead to unpredictable results.

**Also in this group:** `camPrepareBank` *(see Broken Commands)*, `camPrepareDir` *(see Broken Commands)*, `camPrepareDive` *(see Broken Commands)*, `camPrepareFovRange` *(see Broken Commands)*, `camSetBank` *(see Broken Commands)*, `camSetDive` *(see Broken Commands)*, `camSetFovRange` *(see Broken Commands)*


## Config

### `campaignConfigFile` [A3 0.50]
- `campaignConfigFile` -> `Config`
Returns root of campaign description.ext entries hierarchy.

### `config greater greater name` (op: `>>`) [A3 0.50]
- `config >> name` -> `Config` (config: Config, name: String)
Returns config entry with given name (alias of a / b, slightly faster but with lower precedence)

### `configClasses` [A3 1.24]
- `condition configClasses config` -> `Array<Config>` (condition: String, config: Config)
- `configClasses [config, depth, includeInherited, allSubclasses, classNames]` -> `Array<Config | String>` (config: Config, depth: Number, includeInherited: Boolean, allSubclasses: Boolean, classNames?: Boolean=false) [since arma3 2.22]
Returns an array of config entries which meet criteria in condition code. Command iterates through all available config sub classes of the given config class. Current looked at config is stored in _x variable (similar to alternative count command implementation). Condition has to return true in order for the looked at config to be added to the resulting array. Slightly faster than configProperties, but doesn't account for config properties or inherited entries. IMPORTANT: - The condition code passed to configClasses should only be used for **simple filter expressions** and nothing more - Do not use `"isClass _x"` in the condition. The engine does this check already - Arma 3 v2.02 brought specific engine optimisations for the following conditions: - `"true"` - `"getNumber (_x >> 'scope') > 0"`

### `configFile` [A3 0.50]
- `configFile` -> `Config`
Return root of config entries hierarchy.

### `configHierarchy` [A3 1.48]
- `configHierarchy config` -> `Array<Config>` (config: Config)
- `configHierarchy [config, classesOnly, includeBases, reversedOrder, configNames]` -> `Array<Config | String>` (config: Config, classesOnly: Boolean, includeBases: Boolean, reversedOrder: Boolean, configNames?: Boolean=false) [since arma3 2.22]
Returns hierarchy of the given config class. Just like with inheritsFrom, only complete config classes are supported (before Arma 3 v2.14). Since Arma 3 v2.22, an alt syntax is added, which allows to return parents identical to BIS_fnc_returnParents (see Example 2)

### `configName` [A3 0.50]
- `configName config` -> `String` (config: Config)
Returns name of config entry.

### `configOf` [AG | A3 2.00]
- `configOf object` -> `Config` (object: Object)
Returns config path of the provided object.

### `configProperties` [A3 1.36]
- `configProperties [config, condition, inherit]` -> `Array<Config>` (config: Config, condition?: String="true", inherit?: Boolean=true)
Returns an array of config entries that meet the criteria in the condition code. The command iterates through available classes and config properties for given config entry. Current looked at config is stored in _x variable (similar to alternative count command implementation). The condition has to return true in order for the looked at property to be added to the resulting array. This command is a bit slower than configClasses but allows to access inherited entries.

### `getArray` [A3 0.50]
- `getArray config` -> `Array<Anything>` (config: Config)
Extract array from config entry.

### `getMissionConfig` [A3 1.56]
*Also in: Mission Information*
- `getMissionConfig attribute` -> `Config` (attribute: String)
Returns Config entry for the given scenario attribute from the 1st tier. The attribute can be config class or config property. If it is defined in multiple places, the command checks them in the following order: 1. External *Description.ext* file 1. Eden Editor scenario attribute So if attribute exists in both places, attribute from description.ext is used. Previously, scenario attributes were extracted from *Description.ext* using missionConfigFile. That still works, but it ignores attributes set directly in the editor and it should not be used anymore.

### `getMissionConfigValue` [A3 1.56]
*Also in: Mission Information*
- `getMissionConfigValue attribute` -> `Number | String | Boolean | Array` (attribute: String)
- `getMissionConfigValue [attribute, defaultValue]` -> `Number | String | Boolean | Array` (attribute: String, defaultValue: Anything)
Returns value of the given scenario attribute from the 1st tier. Since only config properties have values, the attribute should be config property. If it is not found or config class is given, the return is nil. If the attribute defined in multiple places, the command checks them in the following order: 1. Description.ext entry 1. Eden Editor scenario attribute So if an attribute exists in both places, the Description.ext value is used. Previously, scenario attributes were extracted from Description.ext using missionConfigFile. That still works, but it ignores attributes set directly in the editor and should not be used anymore. IMPORTANT: This command cannot force return type, it will return the value of the type given in config. Use isEqualType to additionally reaffirm the correct type if necessary to account for human error.

### `getNumber` [A3 0.50]
- `getNumber config` -> `Number` (config: Config)
Extract number from config entry.

### `getText` [A3 0.50]
- `getText config` -> `String` (config: Config)
Extracts localized text from config entry, if entry is subject to localization, otherwise returns text value. To obtain the translation key itself, see getTextRaw.

### `getTextRaw` [A3 2.02]
*Also in: Localization*
- `getTextRaw config` -> `String` (config: Config)
Returns raw text from config entry. If entry is subject to localization, the translation key is returned. To obtain the localized text, see getText.

### `inheritsFrom` [A3 0.50]
- `inheritsFrom config` -> `Config` (config: Config)
Returns base entry of config entry.

### `isArray` [A3 0.50]
*Also in: Arrays*
- `isArray config` -> `Boolean` (config: Config)
Check if config entry represents array.

### `isClass` [A3 0.50]
- `isClass config` -> `Boolean` (config: Config)
Check if config entry represents config class.

### `isNumber` [A3 0.50]
- `isNumber config` -> `Boolean` (config: Config)
Check if config entry represents number.

### `isText` [A3 0.50]
- `isText config` -> `Boolean` (config: Config)
Checks if config entry represents a text value.

### `loadConfig` [A3 2.10]
- `loadConfig path` -> `Config` (path: String)
Loads the given file as a Config, allowing easy processing of the config file contents using commands such as configClasses, configProperties, >>, etc. It can load .rvmat, .bisurf, .cpp, .bin, .sqm, and description.ext files (both binarized and unbinarized configs are supported). IMPORTANT: - Config loading can be very slow; the config should only be loaded once and cached, e.g in a HashMap of `File Path → Config` pairs (see Example 3). - It is advised to store the generated config in a variable, otherwise it will get destroyed if it is not being referenced directly (see Example 2).

### `missionConfigFile` [A3 0.50]
- `missionConfigFile` -> `Config`
Return root of mission Description.ext entries hierarchy. IMPORTANT: Since the introduction of the Eden Editor, scenario attributes can be configured in the editor itself, not only in the external Description.ext file. To access desired value independently on where it is stored, use the following commands: - getMissionConfigValue - getMissionConfig

**Also in this group:** `a / b` (op: `/`) *(see Math)*, `configNull` *(see Variables)*, `configSourceAddonList` *(see Mods and Addons)*, `count` *(see Arrays)*, `diag_exportConfig` *(see Diagnostic)*, `diag_mergeConfigFile` *(see Diagnostic)*, `select` *(see Arrays)*


## Containers

### `addBackpack` [AL EG | A3 0.50]
- `unit addBackpack backpackClassName` -> `Nothing` (unit: Object, backpackClassName: String)
Adds a backpack for a unit. If a unit already has a backpack, the old backpack will be placed on the ground under the unit. Items defined in the backpack's config will be added as well. NOTE: Classname list of available backpacks: - Arma 2 OA backpacks - Arma 3 backpacks - objects starting with "B_", starts with "*B_AssaultPack_khk*"

### `addBackpackCargo` [AG EL | A3 0.50]
- `vehicle addBackpackCargo [backpackClassName, count]` -> `Nothing` (vehicle: Object, backpackClassName: String, count: Number)
Add backpack(s) to the cargo space of vehicle. Classname list of available backpacks is here. For a list of possible backpacks, see: - Arma 2 v1.50 Arma 2: Operation Arrowhead: Backpacks - Arma 3 v1.00 Arma 3: CfgVehicles Equipment (starting with `B_`) NOTE: **Arma 3:** In Arma 3, arguments for this command are local Local argument. For the global variant, see addBackpackCargoGlobal.

### `addBackpackCargoGlobal` [AG EG | A3 0.50]
- `vehicle addBackpackCargoGlobal [packClassName, count]` -> `Nothing` (vehicle: Object, packClassName: String, count: Number)
Add backpack(s) to the cargo space of vehicle. NOTE: Classname list of available backpacks: - Arma 2:OA backpacks - Arma 3 backpacks - objects starting with "B_", starts near "B_AssaultPack_khk"

### `addItemToBackpack` [AG EG | A3 1.04]
- `unit addItemToBackpack item` -> `Nothing` (unit: Object, item: String)
Create new item and store it to soldier's backpack. The item can also be a weapon or a magazine.

### `addMagazineCargo` [AG EL | A3 0.50]
- `vehicleName addMagazineCargo [magazineName, count]` -> `Nothing` (vehicleName: Object, magazineName: String, count: Number)
Add magazines to the cargo space of vehicles, which can be taken out by infantry units. Once the magazine cargo space is filled up, any further addMagazineCargo commands are ignored. NOTE: **Arma 3:** In Arma 3, arguments for this command must be local (Local argument). For the global variant see addMagazineCargoGlobal.

### `addMagazineCargoGlobal` [AG EG | A3 0.50]
- `vehicleName addMagazineCargoGlobal [magazineName, count]` -> `Nothing` (vehicleName: Object, magazineName: String, count: Number)
Add magazines to the cargo space of vehicles, which can be taken out by infantry units. MP Synchronized

### `addWeaponCargo` [AG EL | A3 0.50]
- `vehicleName addWeaponCargo [weaponName, count]` -> `Nothing` (vehicleName: Object, weaponName: String, count: Number)
Add weapons to the cargo space of vehicles, which can be taken out by infantry units. Ignores available cargo space. NOTE: **Arma 3:** In Arma 3, arguments for this command must be local (Local argument). For global variant see addWeaponCargoGlobal.

### `addWeaponCargoGlobal` [AG EG | A3 0.50]
- `vehicleName addWeaponCargoGlobal [weaponName, count]` -> `Nothing` (vehicleName: Object, weaponName: String, count: Number)
Add weapons to the cargo space of vehicles, which can be taken out by infantry units.

### `backpack` [A3 0.50]
- `backpack unit` -> `String` (unit: Object)
Returns a class of a backpack.

### `backpackCargo` [A3 0.50]
- `backpackCargo box` -> `Array<String>` (box: Object)
Get array with backpacks from ammo box (or any general weapon holder container).

### `backpackContainer` [A3 1.04]
- `backpackContainer unit` -> `Object` (unit: Object)
Returns a cargo container of a unit's backpack.

### `backpackItems` [A3 0.50]
- `backpackItems unit` -> `Array<String>` (unit: Object)
Get array with all items (of any kind, even weapons) in backpack of the given unit.

### `backpackMagazines` [A3 0.50]
*Also in: Unit Inventory*
- `backpackMagazines unit` -> `Array<String>` (unit: Object)
Get array with all magazines from backpack of the given unit.

### `backpackSpaceFor` [A3 0.50]
- `backpack backpackSpaceFor weaponName` -> `Array` (backpack: Object, weaponName: String)
Returns how much space is in backpack for given weapon or magazine

### `canAddItemToBackpack` [A3 1.04]
- `unit canAddItemToBackpack item` -> `Boolean` (unit: Object, item: String)
- `unit canAddItemToBackpack [item, count, ignoreSoldierMaxLoad]` -> `Boolean` (unit: Object, item: String, count: Number, ignoreSoldierMaxLoad?: Boolean=false) [since arma3 1.56]
Checks if given object can be stored into soldier's backpack. IMPORTANT: Avoid passing an empty string `""` to this command as it will create a warning dialog: Warning Message: Bad vehicle type This message will show once per mission restart.

### `clearAllItemsFromBackpack` [A3 0.50]
- `clearAllItemsFromBackpack unit` -> `Nothing` (unit: Object)
Removes all items from backpack of a unit.

### `clearBackpackCargo` [A3 0.50]
- `clearBackpackCargo box` -> `Nothing` (box: Object)
Removes all backpacks from ammo box (or any general weapon holder container).

### `clearBackpackCargoGlobal` [AG EG | A3 0.50]
- `clearBackpackCargoGlobal unit` -> `Nothing` (unit: Object)
Removes all backpacks from the vehicle cargo space; MP-synchronised.

### `clearItemCargo` [A3 0.50]
- `clearItemCargo box` -> `Nothing` (box: Object)
Removes all items from ammo box (or any general weapon holder container).

### `clearItemCargoGlobal` [AG EG | A3 0.50]
- `clearItemCargoGlobal box` -> `Nothing` (box: Object)
Removes all items from ammo box (or any general weapon holder container). It also removes vests and uniforms.

### `clearMagazineCargo` [AG EL | A3 0.50]
- `clearMagazineCargo vehicleName` -> `Nothing` (vehicleName: Object)
Remove all magazines from the given vehicle's magazine cargo space.

### `clearMagazineCargoGlobal` [AG EG | A3 0.50]
- `clearMagazineCargoGlobal object` -> `Nothing` (object: Object)
Removes all magazines from the vehicle cargo space. MP synchronized.

### `clearWeaponCargo` [AG EL | A3 0.50]
- `clearWeaponCargo vehicleName` -> `Nothing` (vehicleName: Object)
Remove all weapons from the given vehicle's weapon cargo space.

### `clearWeaponCargoGlobal` [AG EG | A3 0.50]
- `clearWeaponCargoGlobal unit` -> `Nothing` (unit: Object)
Removes all weapons from the vehicle cargo space. MP synchronized.

### `everyBackpack` [A3 1.04]
- `everyBackpack box` -> `Array<Object>` (box: Object)
Returns array of backpacks stored in given crate or vehicle. Used for accessing backpack content of a backpack on ground.

### `firstBackpack` [A3 0.50]
- `firstBackpack box` -> `Object` (box: Object)
Returns the first stored backpack.

### `forceAddUniform` [AG EG | A3 1.22]
*Also in: Unit Inventory*
- `unit forceAddUniform type` -> `Nothing` (unit: Object, type: String)
Create a new uniform and hard link it into slot (without any restrictions).

### `getBackpackCargo` [A3 0.50]
- `getBackpackCargo object` -> `Array` (object: Object)
Returns all backpack types and count from the cargo space.

### `loadBackpack` [A3 0.50]
- `loadBackpack unit` -> `Number` (unit: Object)
Returns current percentage of mass from items stored in a backpack relative to the maximum capacity of the backpack. It is equivalent to this formula: `_loadBackpack = massOfAllItemsInBackpack / getContainerMaxLoad backpack player;`

### `removeBackpack` [AL EG | A3 0.50]
- `removeBackpack unit` -> `Nothing` (unit: Object)
Removes unit's backpack

### `removeItemFromBackpack` [AG EG | A3 1.04]
- `unit removeItemFromBackpack item` -> `Nothing` (unit: Object, item: String)
Removes item from soldier's backpack.

### `removeItemFromUniform` [AG EG | A3 1.04]
- `unit removeItemFromUniform item` -> `Nothing` (unit: Object, item: String)
Removes item from soldier's uniform. Can be used with magazines and weapons too.

### `removeItemFromVest` [AG EG | A3 1.04]
- `unit removeItemFromVest item` -> `Nothing` (unit: Object, item: String)
Removes item from soldier's vest.

### `removeUniform` [AG EG | A3 0.50]
*Also in: Unit Inventory*
- `removeUniform unit` -> `Nothing` (unit: Object)
Removes uniform from unit.

### `removeVest` [AG EG | A3 0.50]
*Also in: Unit Inventory*
- `removeVest unit` -> `Nothing` (unit: Object)
Removes vest from unit.

### `uniform` [AG | A3 0.50]
*Also in: Unit Inventory*
- `uniform unit` -> `String` (unit: Object)
Returns name of uniform.

### `uniformContainer` [A3 1.04]
*Also in: Unit Inventory*
- `uniformContainer unit` -> `Object` (unit: Object)
Returns a cargo container of a unit's uniform.

### `uniformMagazines` [A3 0.50]
*Also in: Unit Inventory*
- `uniformMagazines unit` -> `Array<String>` (unit: Object)
Get array with all magazines from uniform of the given unit.

### `unitBackpack` [A3 0.50]
- `unitBackpack unit` -> `Object` (unit: Object)
Returns unit's backpack

### `vest` [AG | A3 0.50]
*Also in: Unit Inventory*
- `vest unit` -> `String` (unit: Object)
nameof vest.

### `vestContainer` [A3 1.04]
*Also in: Unit Inventory*
- `vestContainer unit` -> `Object` (unit: Object)
Returns a cargo container of a unit's vest.

### `weaponsItemsCargo` [A3 1.22]
*Also in: Vehicle Inventory*
- `weaponsItemsCargo vehicle` -> `Array<Array>` (vehicle: Object)
- `weaponsItemsCargo [vehicle, extended]` -> `Array<Array>` (vehicle: Object, extended: Boolean) [since arma3 2.14]
Returns an array with subarrays contains class names and also names of connected items of all the vehicle's cargo weapons in weaponsItems format. If weapon has no magazine, an empty array [] is returned instead of magazine info. If the argument is a vehicle with weapons, vehicles cargo is searched, unlike with weaponsItems command, which will return vehicle's weapons instead. NOTE: Since Arma 3 v1.96 the returned array always contains secondary muzzle magazine info and is consistent with getUnitLoadout format for weapon items.

**Also in this group:** `getMagazineCargo` *(see Vehicle Inventory)*, `getWeaponCargo` *(see Vehicle Inventory)*, `magazineCargo` *(see Vehicle Inventory)*, `removeAllItemsWithMagazines` *(see Unit Inventory)*, `weaponAccessoriesCargo` *(see Vehicle Inventory)*, `weaponCargo` *(see Vehicle Inventory)*


## Conversations

### `kbAddDatabase` [A3 0.50]
- `person kbAddDatabase fileName` -> `Boolean` (person: Object, fileName: String)
Register knowledge base database to given person. See Conversations for more details. IMPORTANT: This command is no longer available in Arma 2 and Arma 3.

### `kbAddDatabaseTargets` [A3 0.50]
- `person kbAddDatabaseTargets fileName` -> `Boolean` (person: Object, fileName: String)
Register target list knowledge base database to given person. See Conversations for more details. IMPORTANT: This command is no longer available in Arma 2 and Arma 3.

### `kbAddTopic` [AL EL | A3 0.50]
- `person kbAddTopic [topicName, conversationFile, fsmFile, eventHandler]` -> `Nothing` (person: Object, topicName: String, conversationFile: String, fsmFile?: String, eventHandler?: Code | String)
Register conversation topic to given person. See Conversations for more details. NOTE: Only the speaker(s) need to have the topic added.

### `kbHasTopic` [AL | A3 0.50]
- `person kbHasTopic topicName` -> `Boolean` (person: Object, topicName: String)
Check if conversation topic was registered to given person. See Conversations for more details.

### `kbReact` [AG EL | A3 0.50]
- `person kbReact [receiver, topicName, sentenceID, argumentArray1, argumentArray2, ...]` -> `Nothing` (person: Object, receiver: Object, topicName: String, sentenceID: String, argumentArrayN?: Array)
Pass a non-verbal communication to the receiver. This command does **as if** the sentence was said and triggers the reaction scripts (AI FSM or player's conversation EH). See Conversations for more details.

### `kbRemoveTopic` [A3 0.50]
- `person kbRemoveTopic topicName` -> `Nothing` (person: Object, topicName: String)
Unregister conversation topic from given person. See Conversations for more details.

### `kbTell` [AL EG | A3 0.50]
- `person kbTell [receiver, topicName, sentenceClass, argumentArray1, argumentArray2, ..., forceRadio]` -> `Nothing` (person: Object, receiver: Object, topicName: String, sentenceClass: String, argumentArrayN?: Array, forceRadio?: Boolean | Number | String)
Make the person tell to the receiver the sentence. See Conversations for more details.

### `kbWasSaid` [AG | A3 0.50]
- `person kbWasSaid [receiver, topic, sentenceID, maxAge]` -> `Boolean` (person: Object, receiver: Object, topic: String, sentenceID: String, maxAge: Number)
Check if given item was said by person to someone. See Conversations for more details.


## Curator

### `addCuratorAddons` [SE | A3 1.16]
- `curatorObj addCuratorAddons addons` -> `Nothing` (curatorObj: Object, addons: Array<String>)
Allow curator use of given addon.

### `addCuratorCameraArea` [SE | A3 1.16]
- `curatorObj addCuratorCameraArea [cameraAreaID, position, radius]` -> `Nothing` (curatorObj: Object, cameraAreaID: Number, position: Position, radius: Number)
Adds or changes curator camera area (depends on if ID is already used).

### `addCuratorEditableObjects` [SE | A3 1.16]
- `curatorObj addCuratorEditableObjects [objects, addCrew]` -> `Nothing` (curatorObj: Object, objects: Array<Object>, addCrew: Boolean)
Register objects which can be edited by a curator.

### `addCuratorEditingArea` [SE | A3 1.16]
- `curatorObj addCuratorEditingArea [editAreaID, position, radius]` -> `Nothing` (curatorObj: Object, editAreaID: Number, position: Position, radius: Number)
Adds or changes curator edit area (depends on if ID is already used).

### `addCuratorPoints` [SE | A3 1.16]
- `curatorObj addCuratorPoints points` -> `Nothing` (curatorObj: Object, points: Number)
Adds or removes curator points.

### `addCuratorSelected` [A3 2.14]
- `addCuratorSelected items` -> `Nothing` (items: Array<Object | Group | Waypoint | String>)
Add items to the selected curator items.

### `allCurators` [A3 1.16]
*Also in: Object Detection*
- `allCurators` -> `Array<Object>`
Returns list of all curator logic units, not the units assigned to the logic.

### `allowCuratorLogicIgnoreAreas` [SE | A3 1.16]
- `curatorObj allowCuratorLogicIgnoreAreas allow` -> `Nothing` (curatorObj: Object, allow: Boolean)
Allows curator placing and working with modules outside of edit areas.

### `assignCurator` [SE | A3 1.16]
- `player assignCurator curatorObj` -> `Nothing` (player: Object, curatorObj: Object)
Assign player as curator. Two players cannot act as one curator.

### `curatorAddons` [A3 1.16]
- `curatorAddons curatorObj` -> `Array<String>` (curatorObj: Object)
Returns list of addons allowed to given curator. The addon names are not guaranteed to be all lower case

### `curatorCamera` [A3 1.16]
- `curatorCamera` -> `Object`
Returns curator camera object.

### `curatorCameraArea` [A3 1.16]
- `curatorCameraArea curatorObj` -> `Array` (curatorObj: Object)
Returns all curator camera areas.

### `curatorCameraAreaCeiling` [A3 1.16]
- `curatorCameraAreaCeiling curatorObj` -> `Number` (curatorObj: Object)
Returns ceiling height for curator camera.

### `curatorCoef` [A3 1.16]
- `curatorObj curatorCoef action` -> `Number` (curatorObj: Object, action: String)
Returns current coeficient setting.

### `curatorEditableObjects` [AG | A3 1.16]
- `curatorEditableObjects curatorObj` -> `Array<Object>` (curatorObj: Object)
Returns all editable objects which belong to a curator.

### `curatorEditingArea` [A3 1.16]
- `curatorEditingArea curator` -> `Array<Array>` (curator: Object)
Returns all curator editing areas.

### `curatorEditingAreaType` [A3 1.16]
- `curatorEditingAreaType curator` -> `Boolean` (curator: Object)
Returns type of edit areas assigned to curator (blacklist/whitelist).

### `curatorMouseOver` [AL | A3 1.16]
- `curatorMouseOver` -> `Array`
Returns Curator Editable Object under curator mouse pointer.

### `curatorPoints` [A3 1.16]
- `curatorPoints curatorObj` -> `Number` (curatorObj: Object)
Returns number of points that curator have.

### `curatorRegisteredObjects` [A3 1.16]
- `curatorRegisteredObjects curator` -> `Array<Object>` (curator: Object)
Returns array with all objects that has curator registered and their settings.

### `curatorSelected` [A3 1.16]
- `curatorSelected` -> `Array`
Returns list of all curator selected items.

### `curatorSelectionPreset` [A3 2.14]
- `curatorSelectionPreset numkey` -> `Array<Object>` (numkey: Number)
Returns list of all objects stored in the given selection preset.

### `curatorWaypointCost` [A3 1.16]
- `curatorWaypointCost curatorObj` -> `Number` (curatorObj: Object)
Return current price for placing waypoints (curator specific).

### `getAssignedCuratorLogic` [AG | A3 1.16]
- `getAssignedCuratorLogic player` -> `Object` (player: Object)
Returns curator logic to which given player has access.

### `getAssignedCuratorUnit` [A3 1.16]
- `getAssignedCuratorUnit curatorObj` -> `Object` (curatorObj: Object)
Returns unit assigned to curator logic.

### `loadCuratorSelectionPreset` [A3 2.14]
- `loadCuratorSelectionPreset numkey` -> `Nothing` (numkey: Number)
Load the given selection preset to the current selection of the curator.

### `objectCurators` [A3 1.16]
- `objectCurators obj` -> `Array<Object>` (obj: Object)
Returns array with all curators which can edit given object.

### `openCuratorInterface` [EL | A3 1.16]
- `openCuratorInterface` -> `Nothing`
Force opens curator interface.

### `removeAllCuratorAddons` [SE | A3 1.16]
- `removeAllCuratorAddons curatorObj` -> `Nothing` (curatorObj: Object)
Restrict access to all addons for given curator.

### `removeAllCuratorCameraAreas` [SE | A3 1.16]
- `removeAllCuratorCameraAreas curatorObj` -> `Nothing` (curatorObj: Object)
Delete all curator camera areas.

### `removeAllCuratorEditingAreas` [SE | A3 1.16]
- `removeAllCuratorEditingAreas curatorObj` -> `Nothing` (curatorObj: Object)
Delete all curator edit areas.

### `removeCuratorAddons` [SE | A3 1.16]
- `curatorObj removeCuratorAddons addons` -> `Nothing` (curatorObj: Object, addons: Array<String>)
Restrict curator use of given addons.

### `removeCuratorCameraArea` [SE | A3 1.16]
- `curatorObj removeCuratorCameraArea cameraAreaID` -> `Nothing` (curatorObj: Object, cameraAreaID: Number)
Removes curator camera area.

### `removeCuratorEditableObjects` [SE | A3 1.16]
- `curatorObj removeCuratorEditableObjects [objects, removeCrew]` -> `Nothing` (curatorObj: Object, objects: Array<Object>, removeCrew?: Boolean=true)
Unregister objects which can be edited by a curator.

### `removeCuratorEditingArea` [SE | A3 1.16]
- `curatorObj removeCuratorEditingArea editAreaID` -> `Nothing` (curatorObj: Object, editAreaID: Number)
Removes editing area for given curator.

### `setCuratorCameraAreaCeiling` [SE | A3 1.16]
- `curatorObj setCuratorCameraAreaCeiling height` -> `Nothing` (curatorObj: Object, height: Number)
Sets maximal (ATL) height to which curator camera can move.

### `setCuratorCoef` [SE | A3 1.16]
- `curatorObj setCuratorCoef [action, coef]` -> `Nothing` (curatorObj: Object, action: String, coef: Number | Boolean)
Sets coef for some action (coef have to be bigger than -1 000 000, anything lower is considered as disabled action).

### `setCuratorEditingAreaType` [SE | A3 1.16]
- `curatorObj setCuratorEditingAreaType bool` -> `Nothing` (curatorObj: Object, bool: Boolean)
Set whether curator can edit in all editing areas (true) or outside of them (false).

### `setCuratorSelected` [A3 2.14]
- `setCuratorSelected items` -> `Nothing` (items: Array<Object | Group | Waypoint | String>)
Clear and set the curator selected items. Leave the items array empty to clear curator selection.

### `setCuratorSelectionPreset` [A3 2.14]
- `numkey setCuratorSelectionPreset objects` -> `Nothing` (numkey: Number, objects: Array<Object>)
Set the list of objects in the given selection preset. Only Object is supported in selection presets, unlike curatorSelected which also returns the selected Group, Waypoint, and Marker String

### `setCuratorWaypointCost` [SE | A3 1.16]
- `curatorObj setCuratorWaypointCost cost` -> `Nothing` (curatorObj: Object, cost: Number)
Sets cost of waypoints (used for placing, editing and deleting).

### `showCuratorCompass` [A3 1.16]
- `showCuratorCompass bool` -> `Nothing` (bool: Boolean)
Hides or shows compass in curator interface.

### `shownCuratorCompass` [A3 1.16]
- `shownCuratorCompass` -> `Boolean`
Returns true if compass is shown.

### `unassignCurator` [SE | A3 1.16]
- `unassignCurator curatorObj` -> `Nothing` (curatorObj: Object)
Unassign curator (will destroy both sides of connection).


## Custom Panels

### `enableInfoPanelComponent` [A3 1.72]
- `unit enableInfoPanelComponent [panelID, componentClassOrType, enable]` -> `Boolean` (unit: Object, panelID: String, componentClassOrType: String, enable: Boolean)
- `[unit, turretPath] enableInfoPanelComponent [panelID, componentClassOrType, enable]` -> `Boolean` (unit: Object, turretPath: Turret Path, panelID: String, componentClassOrType: String, enable: Boolean)
Controls availability of component to given object info panel.

### `infoPanel` [A3 1.72]
- `infoPanel infoPanelId` -> `Array` (infoPanelId: String)
Returns information about what is currently displayed on given player's info panel.

### `infoPanelComponentEnabled` [A3 1.72]
- `unit infoPanelComponentEnabled [panelID, componentClassOrType]` -> `Boolean` (unit: Object, panelID: String, componentClassOrType: String)
- `[unit, turretPath] infoPanelComponentEnabled [panelID, componentClassOrType]` -> `Boolean` (unit: Object, turretPath: Turret Path, panelID: String, componentClassOrType: String)
Controls availability of component to given object info panel.

### `infoPanelComponents` [A3 1.72]
- `unit infoPanelComponents panelID` -> `Array` (unit: Object, panelID: String)
- `[unit, turretPath] infoPanelComponents panelID` -> `Array` (unit: Object, turretPath: Turret Path, panelID: String)
Returns array of all components available to given object info panel.

### `infoPanels` [A3 1.72]
- `infoPanels unit` -> `Array` (unit: Object)
- `infoPanels [unit, turretPath]` -> `Array` (unit: Object, turretPath: Turret Path)
Returns array all info panels configured for given object or object and turret path.

### `setInfoPanel` [A3 1.72]
- `setInfoPanel [infoPanelId, componentClassOrType]` -> `Boolean` (infoPanelId: String, componentClassOrType: String)
Opens given component or first component of given component type on specified info panel.

**Also in this group:** `shownUAVFeed` *(see Remote Control)*, `showUAVFeed` *(see Remote Control)*


## Custom Radio and Chat

**Also in this group:** `customChat` *(see Radio and Chat)*, `customRadio` *(see Radio and Chat)*, `radioChannelAdd` *(see Radio and Chat)*, `radioChannelCreate` *(see Radio and Chat)*, `radioChannelInfo` *(see Radio and Chat)*, `radioChannelRemove` *(see Radio and Chat)*, `radioChannelSetCallSign` *(see Radio and Chat)*, `radioChannelSetLabel` *(see Radio and Chat)*


## Diagnostic

### `diag_activeMissionFSMs` [A3 1.44]
- `diag_activeMissionFSMs` -> `Array`
Returns array with active Mission FSMs. To see number of all scripts currently in the scheduler use diag_activeScripts.

### `diag_activeScripts` [A3 1.64]
- `diag_activeScripts` -> `Array`
Returns 4 element array with numbers of currently running scripts

### `diag_activeSQFScripts` [A3 1.44]
- `diag_activeSQFScripts` -> `Array<Array>`
Returns information about active SQF scripts. To see number of all scripts currently in the scheduler use diag_activeScripts.

### `diag_activeSQSScripts` [A3 1.44]
- `diag_activeSQSScripts` -> `Array`
Returns array with active SQSs. To see number of all scripts currently in the scheduler use diag_activeScripts.

### `diag_allMissionEventHandlers` [EL | A3 2.00]
*Also in: Event Handlers*
- `diag_allMissionEventHandlers` -> `Array<String | Number>`
Returns an array with all mission event handlers.

### `diag_captureFrame` [A3 1.00 | diag/prof]
*Also in: Performance Profiling*
- `diag_captureFrame frame` -> `Nothing` (frame: Number)
This command starts counting frames from the moment it is executed and when the count reaches the number passed as param, the current frame is captured and captured data UI dialog appears, similar to diag_captureSlowFrame. This can also be executed on a dedicated Server and because a Server has no UI it will behave like diag_captureFrameToFile. IMPORTANT: BattlEye's RCON variant of this command is **#captureFrame**

### `diag_captureFrameToFile` [A3 1.16 | diag/prof]
*Also in: Performance Profiling*
- `diag_captureFrameToFile frame` -> `Nothing` (frame: Number)
This command starts counting frames from the moment it is executed and when the count reaches the number passed as param, the current frame is captured and written to a log file in the same directory as the .rpt file. The full Path to the log file is logged to simultaneously. The data in the log file can be copied and pasted into the diag_captureFrame UI dialog to get a visualisation later on.

### `diag_captureSlowFrame` [A3 1.00 | diag/prof]
*Also in: Performance Profiling*
- `diag_captureSlowFrame [section, threshold, frameSkip, toFile, continuousCounter]` -> `Nothing` (section: String, threshold: Number | String, frameSkip?: Number=0, toFile?: Boolean=false, continuousCounter?: Number=0)
Opens "capture frame" dialog if current frame exceeds set threshold in seconds. One can indicate to either capture duration of a specific profiling selection or the total duration of the frame. The selection names can be obtained by expanding the profiling tree. Clicking on a tree item will highlight the item on the graph and vice versa. The GUI also provides method of copying of the displayed data to clipboard. NOTE: **Chrome export format**: Capturing to file also creates a .trace file, which can be imported into chrome://tracing (in chromium based webbrowsers), or https://ui.perfetto.dev/ The same format can be exported by pressing the "COPY ALL" button, in the capture frame UI, with <kbd>Ctrl</kbd> key being held down.

### `diag_codePerformance` [A3 1.58]
*Also in: Performance Profiling*
- `diag_codePerformance [code, arguments, cycles, ignoreTimeLimit]` -> `Array` (code: Code, arguments?: Anything=nil, cycles?: Number=100000, ignoreTimeLimit?: Boolean=false)
Attempts to run given code with given arguments given number of cycles in unscheduled environment and returns average time it took to run the code as well as actual number of executions performed. The command will return as soon as possible if the tested code is slow and the duration of the command exceeds 1 second. Engine alternative to BIS_fnc_codePerformance.

### `diag_deltaTime` [A3 1.96]
*Also in: Time*
- `diag_deltaTime` -> `Number`
Returns the duration of the previous frame in seconds

### `diag_drawMode` [A3 1.86 | diag]
- `diag_drawMode type` -> `Nothing` (type: String)
Activates a debug visualisation.

### `diag_dumpCalltraceToLog` [A3 2.00 | diag]
- `diag_dumpCalltraceToLog` -> `Nothing`
Dumps current callstack/calltrace to RPT.

### `diag_dumpScriptAssembly` [A3 1.00 | diag]
- `diag_dumpScriptAssembly code` -> `Nothing` (code: Code)
Dump script assembly.

### `diag_dumpTerrainSynth` [A3 2.04]
- `diag_dumpTerrainSynth` -> `Array<Number>`
Returns OutsideTerrain's current world's values.

### `diag_dynamicSimulationEnd` [EL | A3 1.68 | diag]
*Also in: Dynamic Simulation*
- `diag_dynamicSimulationEnd file` -> `Nothing` (file: String)
Ends dynamic simulation data gathering and writes collected data into given (txt) file. The file is saved in the Arma 3 installation folder. `// Example output Enabled time (in % of collection time) Subject name 1.$ O B...`

### `diag_enable` [A3 1.00 | diag]
- `mode diag_enable state` -> `Nothing` (mode: String, state: Boolean)
Toggles various diagnostics.

### `diag_enabled` [A3 1.00 | diag]
- `diag_enabled mode` -> `Boolean` (mode: String)
Checks whether specific diagnostic mode is activated.

### `diag_exportConfig` [A3 2.02 | diag]
*Also in: Config*
- `diag_exportConfig [path, config]` -> `Nothing` (path: String, config: Config)
Exports given config into file of given path.

### `diag_exportTerrainSVG` [A3 2.02 | diag]
- `diag_exportTerrainSVG [filePath, drawLocationNames, drawGrid, drawCountlines, drawTreeObjects, drawMountainHeightpoints, simpleRoads]` -> `Nothing` (filePath: String, drawLocationNames: Boolean, drawGrid: Boolean, drawCountlines: Boolean, drawTreeObjects: Boolean, drawMountainHeightpoints: Boolean, simpleRoads: Boolean)
Like the old TOPOGRAPHY cheat code, exports terrain, but in modern SVG format instead of the proprietary EMF format.

### `diag_fps` [A3 0.50]
*Also in: Performance Profiling*
- `diag_fps` -> `Number`
Returns average framerate calculated over last 16 frames.

### `diag_fpsMin` [A3 0.50]
*Also in: Performance Profiling*
- `diag_fpsMin` -> `Number`
Returns minimal framerate. Calculated from the longest frame over last 16 frames.

### `diag_frameNo` [A3 0.50]
*Also in: Performance Profiling*
- `diag_frameNo` -> `Number`
Returns number of frame currently displayed.

### `diag_getTerrainGrid` [A3 2.04 | DEPRECATED -> getTerrainInfo | diag]
- `diag_getTerrainGrid` -> `Number`
Returns terrain cell size (size of each grid cell in the Heightmap). CAUTION: This information is **obsolete** as of Arma 3 v2.10. Reason: This command is subject to be removed and replaced with: getTerrainInfo

### `diag_getTerrainHeight` [A3 2.04 | DEPRECATED -> getTerrainHeight | diag]
- `diag_getTerrainHeight positionWorld` -> `Number` (positionWorld: Position2D | Position3D)
Returns terrain height at the specified location. NOTE: Unlike getTerrainHeightASL which returns the exact position's height, this commands returns the apex of the terrain polygon. CAUTION: This information is **obsolete** as of Arma 3 v2.10. Reason: This command is subject to be removed and replaced with: getTerrainHeight

### `diag_getTerrainSegmentOffset` [A3 2.04 | diag]
- `diag_getTerrainSegmentOffset worldPos` -> `Position2D` (worldPos: Position2D | Position3D)
Returns the terrain segment. It is basically the same as: `_worldPos params ["_x", "_y"]; [floor (_x / diag_getTerrainGrid), floor (_y /...`

### `diag_list` [A3 1.00 | diag]
- `diag_list mode` -> `Array<String>` (mode: String)
Returns an array of all diagnostic modes available in the game.

### `diag_log` [A3 0.50]
- `diag_log output` -> `Nothing` (output: Anything)
Dumps the argument's value to the report file. Each call creates a new line in the file.

### `diag_mergeConfigFile` [A3 1.00 | diag]
*Also in: Config*
- `diag_mergeConfigFile [path, userdir]` -> `Nothing` (path: String, userdir?: Boolean=false)
Updates config without restarting. Attributes and classes can not be deleted unless `delete` is used. Changes to the config are applied to all new entities, a mission restart is not necessarily required. Spawning the vehicle again or switching weapons works too. Since Arma 3 v1.70 CfgAmmo should be mergeable as well. WARNING: Merging a config with an include statement, that points to a non existing file, will crash the game.

### `diag_recordTurretLimits` [A3 1.64 | diag]
- `diag_recordTurretLimits section` -> `Nothing` (section: Boolean)
Start recording tool for creating turret aiming limits.

### `diag_resetAnims` [A3 2.16 | diag]
- `diag_resetAnims` -> `Nothing`
Resets the animations system cache, so that animation makers can test their animations without restarting the game. A **mission restart** is required for the changes to be applied.

### `diag_resetShapes` [A3 1.70 | diag]
- `diag_resetShapes` -> `Nothing`
Reload models on-the-fly without the need of restarting the game. Changes applied by **diag_resetShapes** are applied to all new entities so restart of mission is not necessarily required - spawning vehicle again or changing back forth weapon should usually do the trick. It works only with `-filePatching` in combination with local data. Command will reload **only** models present in local data. NOTE: Limitation: `CfgSkeletons` (inside `model.cfg`) cannot be reloaded.

### `diag_scope` [A3 2.02]
*Also in: Performance Profiling*
- `diag_scope` -> `Number`
Returns script scope depth. When script is directly executed by the engine or a new script is added to the scheduler, the scope depth is 0. The examples of such execution are event handlers, spawn, etc. isNil Code will also create a parent scope. Any use of call and such will stack execution creating child scopes and increasing scope depth.

### `diag_setTerrainHeight` [A3 2.06 | DEPRECATED -> setTerrainHeight | diag]
- `position diag_setTerrainHeight height` -> `Nothing` (position: Position, height: Number)
Changes the terrain height of the cell in which given position lies. This command is only available with Arma 3: Diagnostics Exe. WARNING: This causes an instant CTD when *position* is out of the map! (`< 0` and/or `> worldSize`) CAUTION: This information is **obsolete** as of Arma 3 v2.10. Reason: This command is subject to be removed and replaced with: setTerrainHeight

### `diag_SQFCDebugDump` [A3 2.18 | diag]
- `diag_SQFCDebugDump [sourcePath, targetPath]` -> `Code` (sourcePath: String, targetPath: String)
Dumps the bytecode as Arma 3 sees it, in a diff friendly way. Useful for testing custom SQFC compilers.

### `diag_stacktrace` [A3 2.06]
- `diag_stacktrace` -> `Array<Array>`
Returns an array containing the function name, line number, scope name and all local variables in form of a hashmap.

### `diag_testScriptSimpleVM` [A3 2.16 | diag/prof]
*Also in: Performance Profiling*
- `diag_testScriptSimpleVM code` -> `Array` (code: Code)
Outputs the provided SQF code's end code.

### `diag_tickTime` [A3 0.50]
*Also in: Time*
- `diag_tickTime` -> `Number`
Real time in seconds spent from the start of the game. On Windows the command uses [timeGetTime](https://docs.microsoft.com/en-us/windows/win32/api/timeapi/nf-timeapi-timegettime).

### `diag_toggle` [A3 1.00 | diag]
- `diag_toggle mode` -> `Nothing` (mode: String)
Toggles various diagnostics.

### `echo` [A3 0.50 | BROKEN]
*Also in: Broken Commands*
- `echo text` -> `Nothing` (text: String)
Sends any text into the debugger console or the logfile. This command is only **present in internal version** not in the retail version. Use diag_log instead!

### `enableDiagLegend` [A3 1.12]
- `enableDiagLegend enable` -> `Nothing` (enable: Boolean)
Enable or disable the legend for diagnostics. **Internal dev only!**

### `exportJIPMessages` [A3 1.56]
*Also in: Multiplayer*
- `exportJIPMessages fileName` -> `Nothing` (fileName: String)
Creates a log file containing an overview on all JIP (network) messages currently in the JIP queue. The file is created in the same directory as .rpt file. NOTE: BattlEye's RCON variant of this command is `#exportJIPqueue` (see also Multiplayer Server Commands). File name examples: - `jipqueue_12024_2024-10-25_11-31-11.log` (using `#exportJIPqueue` chat command) - `jipqueue-12024-2024-10-25_11-31-11.fileNameParameter.log` (using exportJIPMessages sqf command) File content example: `time = 78814.063 ============================================================...`

### `logEntities` [A3 1.18]
- `logEntities` -> `Nothing`
Creates a log file containing the list of all game entities in scene. The file is created in the same directory as .rpt file. NOTE: BattlEye's RCON variant of this command is `#logEntities` (see also Multiplayer Server Commands). File name example: `logEntities_4688_12-04-2014_12-19-39.log` File content example: `====================== Vehicles ======================= Loc:1, ForDel:0, Dstr...`

### `setCustomMissionData` [A3 1.00]
- `setCustomMissionData data` -> `Nothing` (data: Array<String>)
Defines custom mission text that is sent to Arma 3: Analytics.

**Also in this group:** `diag_dynamicSimulationStart` *(see Dynamic Simulation)*, `diag_lightNewLoad` *(see Lights)*, `diag_setLightNew` *(see Lights)*, `isFilePatchingEnabled` *(see System)*, `logNetwork` *(see Multiplayer)*, `logNetworkTerminate` *(see Multiplayer)*


## Difficulty

### `cadetMode` [A3 0.50]
- `cadetMode` -> `Boolean`
**Prior to Arma 3** it returns if the player is currently playing in cadet or veteran mode.

### `difficulty` [A3 0.56]
- `difficulty` -> `Number`
Returns high-level selected difficulty mode.

### `difficultyEnabled` [A3 0.50]
- `difficultyEnabled flagName` -> `Boolean` (flagName: String)
Checks specific difficulty settings of the current user. Difficulty flag names can be found in the ArmA profile file under class Difficulties/xxx/Flags (xxx being regular or veteran).

### `difficultyOption` [A3 1.58]
- `difficultyOption optionName` -> `Number` (optionName: String)
- `difficultyOption array` -> `Array<Array>` (array: Array) [since arma3 2.14]
Checks specific difficulty settings of the current user. Difficulty flag names can be found in the `CfgDifficultyPresets` config class or in ArmA profile file under class `DifficultyPresets/xxx/Options` (xxx being Recruit, Regular or Veteran). This command replaces difficultyEnabled as many options have multiple values and former command only provided Boolean return.

### `disableMapIndicators` [EL | A3 1.82]
- `disableMapIndicators [disableFriendly, disableEnemy, disableMines, disablePing]` -> `Nothing` (disableFriendly: Boolean, disableEnemy: Boolean, disableMines: Boolean, disablePing: Boolean)
Command allows suppressing visualization of FRIENDLY, ENEMY, MINES and/or PING map indicators from difficulty setting EXTENDED MAP CONTENT.

### `forceCadetDifficulty` [A3 2.02]
- `forceCadetDifficulty [showCadetHints, showCadetWP]` -> `Array<Boolean>` (showCadetHints: Boolean, showCadetWP: Boolean)
Forces `showCadetHints` and `showCadetWP` global Cadet Arma 3 difficulty, returns previous settings.

### `isInstructorFigureEnabled` [A3 1.04]
- `isInstructorFigureEnabled` -> `Boolean`
Returns the status of INSTRUCTOR FIGURE setting in UI (OPTIONS >> GAME >> GENERAL >> INSTRUCTOR FIGURE).

### `isTutHintsEnabled` [A3 0.50]
- `isTutHintsEnabled` -> `Boolean`
Returns the status of TUTORIAL HINTS setting in UI (OPTIONS >> GAME >> GENERAL >> TUTORIAL HINTS).

### `missionDifficulty` [A3 1.62]
*Also in: Mission Information*
- `missionDifficulty` -> `Number`
Return difficulty that has been forced for this mission, returns -1 if difficulty is not forced and it is used one from player's options.

**Also in this group:** `difficultyEnabledRTD` *(see RTD)*, `hintCadet` *(see Interaction)*


## DLC

### `getAssetDLCInfo` [A3 2.00]
- `getAssetDLCInfo asset` -> `Array` (asset: Object | String)
- `getAssetDLCInfo [class, config]` -> `Array` (class: String, config?: Config=`configFile >> "CfgVehicles"`)
Returns DLC information about given object or model. The alt syntax quieries config and finds config defined model.

### `getDLCAssetsUsage` [A3 1.16]
- `getDLCAssetsUsage` -> `Array<Array>`
Returns an array of the DLC usage times.

### `getDLCAssetsUsageByName` [A3 1.16]
- `getDLCAssetsUsageByName assetName` -> `Array` (assetName: String)
Returns an array with the session and global time the asset has been used.

### `getDLCs` [A3 1.16]
- `getDLCs filter` -> `Array<Number>` (filter: Number)
Returns array of app IDs of DLCs.

### `getDLCUsageTime` [A3 1.00]
- `getDLCUsageTime appId` -> `Number` (appId: Number)
Returns total time the assets of the given DLC have been used. See Arma 3 DLCs & Expansions for a list of DLCs and ids.

### `getObjectDLC` [AG | A3 1.36]
- `getObjectDLC obj` -> `Number | Nothing` (obj: Object)
Returns appID of the DLC the object belongs to or nil if object is vanilla.

### `getTotalDLCUsageTime` [A3 1.16]
- `getTotalDLCUsageTime` -> `Number`
Returns total DLC usage time in this game session

### `isDLCAvailable` [A3 1.00]
- `isDLCAvailable appId` -> `Boolean` (appId: Number)
Returns true if the DLC (CDLC included) is marked as available on Steam. Official and Creator DLC appIds can be found on Arma 3: DLCs & Expansions and Arma 3: CDLCs pages. IMPORTANT: This command will return true if the DLC is owned, even if it is **not** installed!

### `openDLCPage` [A3 1.62]
- `openDLCPage dlcID` -> `Boolean` (dlcID: Number)
Opens a Steam page of the app with given appId. Only works for known appId (game + linked DLCs)

**Also in this group:** `getMissionDLCs` *(see Mission Information)*, `getPersonUsedDLCs` *(see Broken Commands)*


## Dynamic Simulation

### `canTriggerDynamicSimulation` [A3 1.68]
- `canTriggerDynamicSimulation unit` -> `Boolean` (unit: Object)
A getter for triggerDynamicSimulation. IMPORTANT: This command returns always true for vehicles.

### `diag_dynamicSimulationStart` [EL | A3 1.68 | diag]
*Also in: Diagnostic*
- `diag_dynamicSimulationStart` -> `Nothing`
Starts gathering Arma 3: Dynamic Simulation diagnostic data.

### `dynamicSimulationDistance` [A3 1.68]
- `dynamicSimulationDistance category` -> `Number` (category: String)
A getter for setDynamicSimulationDistance.

### `dynamicSimulationDistanceCoef` [A3 1.68]
- `dynamicSimulationDistanceCoef class` -> `Number` (class: String)
A getter for setDynamicSimulationDistanceCoef

### `dynamicSimulationEnabled` [A3 1.68]
- `dynamicSimulationEnabled object` -> `Boolean` (object: Object | Group)
A getter for enableDynamicSimulation.

### `dynamicSimulationSystemEnabled` [SE | A3 1.68]
- `dynamicSimulationSystemEnabled` -> `Boolean`
A getter for enableDynamicSimulationSystem

### `enableDynamicSimulation` [AG EL SE | A3 1.68]
- `target enableDynamicSimulation enable` -> `Nothing` (target: Object | Group, enable: Boolean)
Enables or disables Arma 3: Dynamic Simulation for an object or group. IMPORTANT: Dynamic simulation for AI units operates on Groups: `_unit enableDynamicSimulation true; // Does not work group _unit enableDynami...` It is not possible to enable dynamic simulation for groups that contain a player unit. NOTE: This command has no effect on *mines*!

### `enableDynamicSimulationSystem` [EG SE | A3 1.68]
- `enableDynamicSimulationSystem enable` -> `Nothing` (enable: Boolean)
Enables or disables the whole Arma 3: Dynamic Simulation system

### `setDynamicSimulationDistance` [A3 1.68]
- `category setDynamicSimulationDistance distance` -> `Nothing` (category: String, distance: Number)
Sets activation distance of Arma 3: Dynamic Simulation for given category.

### `setDynamicSimulationDistanceCoef` [A3 1.68]
- `class setDynamicSimulationDistanceCoef multiplier` -> `Nothing` (class: String, multiplier: Number)
Sets activation distance multiplier of Arma 3: Dynamic Simulation for the given class

### `triggerDynamicSimulation` [A3 1.68]
- `unit triggerDynamicSimulation trigger` -> `Nothing` (unit: Object, trigger: Boolean)
Controls the ability of given unit to activate entities with disabled Arma 3: Dynamic Simulation. If false dynamically disabled entities will not be activated by this unit's presence. This command has the same effect as the Eden Editor attribute *Wake-Up Dynamic Simulation*.

**Also in this group:** `diag_dynamicSimulationEnd` *(see Diagnostic)*


## Eden Editor

### `add3DENConnection` [A3 1.56]
- `add3DENConnection [type, from, to]` -> `Nothing` (type: String, from: Array<Eden Entity>, to: Eden Entity)
Connect entities together. Be aware to select the correct type of Eden Entities for the connection type.

### `add3DENEventHandler` [A3 1.56]
*Also in: Event Handlers*
- `add3DENEventHandler [type, code]` -> `Number` (type: String, code: Code)
Adds an Eden Editor Event Handler.

### `add3DENLayer` [A3 1.56]
- `parentLayerID add3DENLayer name` -> `Number` (parentLayerID: Number, name: String)
Adds an editing layer in Eden Editor.

### `all3DENEntities` [A3 1.56]
- `all3DENEntities` -> `Array`
Returns an array of all currently placed Eden Editor entities. NOTE: This information is only available in Eden Editor. If used during mission, it will return `[[],[],[],[],[],[],[],[-999]]`.

### `clear3DENAttribute` [A3 1.56]
- `entity clear3DENAttribute attribute` -> `Boolean` (entity: Eden Entity | Eden ID, attribute: String)
Clears the value of the given entity's attribute in Eden Editor. An attribute is identified by its `property` (`data` when it is engine-drive attribute) value in config. For the list of all attributes with their properties, see Setting Attributes. IMPORTANT: Attributes are available only within the Eden Editor workspace. You cannot access them in scenario preview or exported scenario!

### `clear3DENInventory` [A3 1.56]
- `clear3DENInventory entities` -> `Nothing` (entities: Array<Eden Entity | Eden ID>)
Deletes inventory from mission.sqm of given units. Effect is not immediately visible, only when previewing the inventory resets to default.

### `collect3DENHistory` [A3 1.56]
- `collect3DENHistory code` -> `Nothing` (code: Code)
- `[text, tooltip, icon] collect3DENHistory code` -> `Nothing` (text: String | Nothing, tooltip?: String="Batch Change" (localized), icon?: String="a3\3den\data\cfg3den\history\multipleoperations_ca.paa", code: Code) [since arma3 2.06]
Execute a block of code in which all Eden Editor operations will be recorded as one history step. For example creating an entity, setting its attributes and then connections would normally be recorded as three different steps. Calling them all within single **collect3DENHistory** block will group them together and the user will need to undo only once to revert the changes. Use ignore3DENHistory to ignore history entry creation. NOTE: In order to only change the 2nd or 3rd parameter of the alternative syntax use nil as the preceding parameters. Some useful icons are: - `"\a3\3den\data\cfg3den\history\addtolayer_ca.paa"` - `"\a3\3den\data\cfg3den\history\changeattributes_ca.paa"` - `"\a3\3den\data\cfg3den\history\changeseat_ca.paa"` - `"\a3\3den\data\cfg3den\history\connectitems_ca.paa"` - `"\a3\3den\data\cfg3den\history\create_ca.paa"` - `"\a3\3den\data\cfg3den\history\createcomment_ca.paa"` - `"\a3\3den\data\cfg3den\history\deleteitems_ca.paa"` - `"\a3\3den\data\cfg3den\history\disconnectitems_ca.paa"` - `"\a3\3den\data\cfg3den\history\makenewlayer_ca.paa"` - `"\a3\3den\data\cfg3den\history\missionnew_ca.paa"` - `"\a3\3den\data\cfg3den\history\moveitems_ca.paa"` - `"\a3\3den\data\cfg3den\history\multipleoperations_ca.paa"` - `"\a3\3den\data\cfg3den\history\pasteitems_ca.paa"` - `"\a3\3den\data\cfg3den\history\removefromlayer_ca.paa"` - `"\a3\3den\data\cfg3den\history\rotateitems_ca.paa"` - `"\a3\3den\data\cfg3den\history\scaleitems_ca.paa"`

### `create3DENComposition` [A3 1.56]
- `create3DENComposition [configPath, position]` -> `Array<Eden Entity>` (configPath: Config, position: Position)
Create new Composition. To create individual entities, use create3DENEntity.

### `create3DENEntity` [A3 1.56]
- `create3DENEntity [mode, class, position, isEmpty]` -> `Eden Entity | Eden ID` (mode: String, class: String, position: Position, isEmpty?: Boolean=false)
- `group create3DENEntity [mode, class, position]` -> `Eden Entity | Eden ID` (group: Group, mode: String, class: String, position: Position)
Create new Eden Entity. Used for creating individual entities; to create a composition (e.g., infantry squad), use create3DENComposition and to create a layer use add3DENLayer. This is the only way to add new editable entities to an Eden Editor scenario. Other 'create' commands like createVehicle or createUnit will still work, but the resulting entity will not be editable.

### `current3DENOperation` [A3 1.56]
- `current3DENOperation` -> `String`
Returns the currently performed editing operation in Eden Editor.

### `delete3DENEntities` [A3 1.56]
- `delete3DENEntities entities` -> `Nothing` (entities: Array<Eden Entity | Eden ID>)
Delete given entities in Eden Editor.

### `do3DENAction` [A3 1.56]
- `do3DENAction action` -> `Nothing` (action: String)
- `do3DENAction [action, argument]` -> `Nothing` (action: String, argument: Anything) [since arma3 2.22]
Performs given Eden Editor action. WARNING: Prior to Arma 3 v2.12 it was possible to use this command outside of Eden Editor. For example `do3DENAction "MissionSave";` would wipe the mission.sqm without a way to restore it when executed accidentally during preview.

### `edit3DENMissionAttributes` [A3 1.56]
- `edit3DENMissionAttributes section` -> `Nothing` (section: String)
Open a window with scenario attribute in given section.

### `get3DENActionState` [A3 1.56]
- `get3DENActionState action` -> `Number` (action: String)
Returns state of given Eden Editor action.

### `get3DENAttribute` [A3 1.56]
- `entity get3DENAttribute attribute` -> `Array<Anything>` (entity: Eden Entity | Eden ID, attribute: String)
Returns the value of the given entity's attribute in Eden Editor. An attribute is identified by its `property` (`data` when it is engine-drive attribute) value in config. For the list of all attributes with their properties, see Setting Attributes. IMPORTANT: Attributes are available only within the Eden Editor workspace. You cannot access them in scenario preview or exported scenario!

### `get3DENAttributes` [A3 2.18]
- `entity get3DENAttributes category` -> `Array` (entity: Eden Entity, category: String)
Retrieve all attributes and their values of the specified (optional) category.

### `get3DENCamera` [A3 1.56]
- `get3DENCamera` -> `Object`
Returns the camera Object used by the Eden Editor.

### `get3DENConnections` [A3 1.56]
- `get3DENConnections entity` -> `Array<Array>` (entity: Eden Entity | Eden ID)
Returns all connections currently present on an entity.

### `get3DENEntity` [A3 1.56]
- `get3DENEntity ID` -> `Eden Entity | Number` (ID: Number)
Returns Eden Entity based on its Eden ID.

### `get3DENEntityID` [A3 1.56]
- `get3DENEntityID entity` -> `Number` (entity: Eden Entity | Eden ID)
Returns unique index of an Eden Entity. This number remains the same even after saving and loading the scenario. ´ NOTE: Since Arma 3 v2.22 this command also returns the IDs of Eden Entities of type Object, Trigger, Group and Logic during preview.

### `get3DENGrid` [A3 1.56]
- `get3DENGrid type` -> `Number` (type: String)
Returns the grid increment for the given transformation type.

### `get3DENIconsVisible` [A3 1.56]
- `get3DENIconsVisible` -> `Array<Boolean>`
Gets visibility state of Eden Editor icons.

### `get3DENLayer` [A3 2.18]
- `get3DENLayer edenEntity` -> `Number` (edenEntity: Eden Entity)
Returns the provided entity's layer ID.

### `get3DENLayerEntities` [A3 1.56]
- `get3DENLayerEntities layerID` -> `Array<Eden Entity>` (layerID: Number)
Return all entities and sub-layer in Eden Entity layer. In order to get all layer entities during a scenario use getMissionLayerEntities.

### `get3DENLinesVisible` [A3 1.56]
- `get3DENLinesVisible` -> `Array`
Get visibility state of Eden Editor lines.

### `get3DENMissionAttribute` [A3 1.56]
- `section get3DENMissionAttribute class` -> `Anything` (section: String, class: String)
Return value of scenario attribute. For a list of all available mission attributes see Mission Attributes. IMPORTANT: Attributes are available only within the Eden Editor workspace. You cannot access them in scenario preview or exported scenario!

### `get3DENMissionAttributes` [A3 2.18]
- `section get3DENMissionAttributes category` -> `Array` (section: String, category: String)
Retrieve all attributes and their values from the specified section/category (category is optional).

### `get3DENMouseOver` [A3 1.56]
- `get3DENMouseOver` -> `Array`
Returns the Eden Entity the mouse is hovering over in Eden Editor.

### `get3DENParent` [A3 2.18]
- `get3DENParent entity` -> `Object | Array | Number` (entity: Object | Group | Array | Number | String)
Obtains the provided entity's parent.

### `get3DENSelected` [A3 1.56]
- `get3DENSelected type` -> `Array<Eden Entity>` (type: String)
Returns an array of all selected Eden Editor Entities of the given type. If a wrong type is provided, `[[], [], [], [], [], []]` is returned and an error message is shown.

### `getMissionLayerEntities` [SE | A3 1.56]
*Also in: Mission Information*
- `getMissionLayerEntities layerName` -> `Array` (layerName: String | Number)
Returns all entities within the specific Eden Editor layer and its sub-layers. To be used when the scenario is running, not in the editor workspace. Useful to disable/enable whole parts of the scenario if layers are used during mission design. NOTE: Default layers are not returned.

### `ignore3DENHistory` [A3 2.18]
- `ignore3DENHistory code` -> `Nothing` (code: Code)
Ignores all history steps created by executing the given code.

### `is3DEN` [A3 1.56]
- `is3DEN` -> `Boolean`
Returns true if the Eden Editor is currently being used.

### `is3DENMultiplayer` [A3 1.56]
- `is3DENMultiplayer` -> `Boolean`
Returns true if the Eden Editor is in multiplayer mode.

### `is3DENPreview` [A3 2.00]
- `is3DENPreview` -> `Boolean`
Returns true if the Eden Editor is currently in mission preview mode, single player or multiplayer. (see also is3DEN, is3DENMultiplayer)

### `load3DENScenario` [A3 2.18]
- `load3DENScenario scenarioOrWorld` -> `Boolean` (scenarioOrWorld: String)
Load the provided scenario or an empty scenario in the provided world.

### `move3DENCamera` [A3 1.56]
- `move3DENCamera [position, useOffset]` -> `Nothing` (position: PositionASL, useOffset: Boolean)
Moves the Eden Editor camera.

### `remove3DENConnection` [A3 1.56]
- `remove3DENConnection [type, from, to]` -> `Nothing` (type: String, from: Array<Eden Entity>, to: Eden Entity)
Removes connection between entities.

### `remove3DENEventHandler` [A3 1.56]
*Also in: Event Handlers*
- `remove3DENEventHandler [type,id]` -> `Nothing` (type: String, id: Number)
Removes Eden Editor event handler of given type and ID. See the list of all Eden Editor Event Handlers.

### `remove3DENLayer` [A3 1.56]
- `remove3DENLayer layerID` -> `Boolean` (layerID: Number)
Remove Eden Editor editing layer. NOTE: delete3DENEntities seems to be more reliable.

### `removeAll3DENEventHandlers` [A3 1.56]
*Also in: Event Handlers*
- `removeAll3DENEventHandlers type` -> `Nothing` (type: String)
Removes all Eden Editor event handlers of given type. See the list of all Eden Editor Event Handlers.

### `save3DENInventory` [A3 1.56]
- `save3DENInventory entities` -> `Nothing` (entities: Array<Eden Entity | Eden ID>)
Saves the current state of entities' inventory to the Mission.sqm.

### `save3DENPreferences` [A3 2.18]
- `save3DENPreferences` -> `Boolean`
Saves current 3DEN preferences into .3den.Arma3Profile file.

### `set3DENAttachedCursorEntity` [A3 2.18]
- `set3DENAttachedCursorEntity entityHashMap` -> `Nothing` (entityHashMap: HashMap)
Attach an entity to the Eden Editor cursor.

### `set3DENAttribute` [A3 1.56]
- `entity set3DENAttribute [class, value]` -> `Boolean` (entity: Eden Entity | Eden ID, class: String, value: Anything)
Sets one of entity attributes. For the list of all attributes with their properties see Setting Attributes. IMPORTANT: Attributes are available only within the Eden Editor workspace. You cannot access them in scenario preview or exported scenario!

### `set3DENAttributes` [A3 1.56]
- `set3DENAttributes [[entities1, class1, value1], [entities2, class2, value2], ...]` -> `Boolean` (entitiesN: Array<Eden Entity | Eden ID>, classN: String, valueN: Anything)
Set entity attributes. An attribute is identified by its `property` (`data` when it is engine-drive attribute) value in config. For the list of all attributes with their properties, see Setting Attributes. IMPORTANT: Attributes are available only within the Eden Editor workspace and cannot be accessed in scenario preview or exported scenario!

### `set3DENGrid` [A3 1.56]
- `set3DENGrid [type, value]` -> `Nothing` (type: String, value: Number)
Sets the grid increment for the given transformation type.

### `set3DENIconsVisible` [A3 1.56]
- `set3DENIconsVisible [showMap, showScene]` -> `Nothing` (showScene: Boolean, showMap: Boolean)
Toggle visibility of Eden Editor icons.

### `set3DENLayer` [A3 1.56]
- `entity set3DENLayer layerID` -> `Boolean` (entity: Eden Entity, layerID: Number)
Set layer for Eden Entity.

### `set3DENLinesVisible` [A3 1.56]
- `set3DENLinesVisible [showMap, showScene]` -> `Nothing` (showScene: Boolean, showMap: Boolean)
Toggle visibility of Eden Editor lines.

### `set3DENLogicType` [A3 1.70]
- `objects set3DENLogicType classname` -> `Nothing` (objects: Array<Object>, classname: String)
Sets the new type of Logic object(s). For other objects use set3DENObjectType.

### `set3DENMissionAttribute` [A3 1.56]
- `section set3DENMissionAttribute [class, value]` -> `Nothing` (section: String, class: String, value: Anything)
Set scenario attribute. An attribute is identified by its `property` (`data` when it is engine-drive attribute) value in config. For the list of all attributes with their properties, see Setting Attributes. IMPORTANT: Attributes are available only within the Eden Editor workspace. They cannot be accessed in scenario preview or exported scenario! IMPORTANT: Changing the value of an attribute will also execute the expression defined in its config.

### `set3DENMissionAttributes` [A3 1.56]
- `set3DENMissionAttributes [[section1, class1, value1], ...]` -> `Nothing` (sectionN: String, classN: String, valueN: Anything)
Set scenario attributes. An attribute is identified by its `property` (`data` when it is an engine-driven attribute) value in config. For the list of all attributes with their properties, see Mission Attributes. IMPORTANT: Attributes are available only within the Eden Editor workspace. You cannot access them in scenario preview or exported scenario!

### `set3DENModelsVisible` [A3 1.56]
- `set3DENModelsVisible [map, scene]` -> `Nothing` (map: Boolean, scene: Boolean)
Enables or disables trigger area visibility.

### `set3DENObjectType` [A3 1.56]
- `objects set3DENObjectType classname` -> `Nothing` (objects: Array<Object>, classname: String)
Sets the classname of one or more given Eden Editor objects. For Logic objects use set3DENLogicType.

### `set3DENSelected` [A3 1.56]
- `set3DENSelected entities` -> `Nothing` (entities: Array<Eden Entity | Eden ID>)
Changes selection in Eden Editor to what is inside entities array. WARNING: This command will trigger the 3DEN event handler **"OnSelectionChange"**. Do not use it inside this event handler!


## Environment

### `ambientTemperature` [A3 2.06]
- `ambientTemperature` -> `Array<Number>`
Returns ambient temperature on the current terrain in Celsius in format: [airTemperature, blackSurfaceTemperature, whiteSurfaceTemperature]

### `date` [EL | A3 0.50]
- `date` -> `Date`
Return the actual in-mission date and time.

### `dateToNumber` [A3 0.50]
- `dateToNumber date` -> `Number` (date: Date)
Convert a date to a float number, based on Jan 1st 00:00:00 = 0 and Dec 31st 23:59:59 = 1. The same day and time in leap year will be different after 28th of February and 23:59 on 31st of December will be 1.00274. This is how this command works. The 365 days of the year are presented in range 0..1. So each day will be: `1 / 365 = 0.00273973` In a leap year there are 366 days, so the range will increase by 1 day: `1 / 365 * 366 = 1.00274` In short, in a normal year the command returns in range 0...1 in a leap year it will return in range 0...1.00274.

### `dayTime` [A3 0.50]
*Also in: Mission Information, Time*
- `dayTime` -> `Number`
Returns the current in-game time in hours. For a formatted version of time, see BIS_fnc_timeToString.

### `enableEnvironment` [EL | A3 0.50]
*Also in: Sounds*
- `enableEnvironment enable` -> `Nothing` (enable: Boolean)
- `enableEnvironment [ambientLife, ambientSound, windyCoef]` -> `Nothing` (ambientLife: Boolean, ambientSound: Boolean, windyCoef?: Number=1) [since arma3 1.68]
Enable/disable environmental effects: ambient life and/or ambient sound. NOTE: This command has to be executed after mission start: be sure to use e.g `sleep 0.1;` for it to take effect. Influenced sounds among others are: - bird sounds - insect sounds - waves - wind - rain - sounds produced by air conditioners and similar - Arma 3 v2.06 thunder (an already started sound will not be cut but future ones will be prevented)

### `enableTraffic` [A3 0.50]
- `enableTraffic enable` -> `Nothing` (enable: Boolean)
Enable ambient traffic. NOTE: This command does nothing in Arma 3.

### `environmentEnabled` [A3 1.68]
*Also in: Sounds*
- `environmentEnabled` -> `Array`
Returns status of enableEnvironment command

### `fog` [A3 0.50]
- `fog` -> `Number`
A getter for setFog. Returns the current value of the fog in range 0..1.

### `fogForecast` [A3 0.50]
- `fogForecast` -> `Number`
Returns the forecast fog value. A value of 0 means no fog, 1 means maximum fog.

### `fogParams` [A3 1.00]
- `fogParams` -> `Array`
A getter for setFog (Alt Syntax). Returns extended params for the fog

### `forceWeatherChange` [SE | A3 1.16]
- `forceWeatherChange` -> `Nothing`
Forcibly applies previously set weather settings. Skips smooth transitions. This might cause lag. NOTE: To prevent the engine from overwriting custom weather settings, enable the *Manual Control* settings in Eden Editor's intel section.

### `getTIParameters` [A3 2.10]
- `getTIParameters` -> `HashMap`
Returns all Thermal Imaging parameters. | Parameter | Default Value | Description | |---|---|---| | `OutputRangeStart` | 0.1 | Thermal output minimal value | | `OutputRangeWidth` | 0.8 | Thermal output width | | `FilmGrain` | 1 | Film grain | | `Blur` | 1 | Blur | | `UpdateHistogram` | 1 | Histogram | | Arma 3 v2.20 `MaxResolution` | -1 | Maximum vertical resolution | NOTE: - The output formula is as follows: `OutputRangeStart + thermalValue × OutputRangeWidth`, making the default range 0.1..0.9. - Arma 3 v2.20 The `MaxResolution` setting takes into account the aspect ratio of the screen. A value of 1080 on a 16:9 screen provides a resolution of 1920×1080.

### `gusts` [A3 0.50]
- `gusts` -> `Number`
Return the current gusts value.

### `humidity` [A3 0.50]
- `humidity` -> `Number`
Returns the current humidity value. 0 is no humidity and 1 is 100% humidity. Humidity value quickly changes from 0 to 1 when rain starts, then slowly changes from 1 to 0 when rain stops.

### `initAmbientLife` [EL | A3 0.50]
- `initAmbientLife` -> `Nothing`
Initialises the ambient life on local client from `CfgWorlds >> worldName >> AmbientA3`. Has no effect on dedicated server or headless client.

### `lightnings` [A3 0.50]
- `lightnings` -> `Number`
Return the current lightnings value.

### `moonIntensity` [A3 0.50]
- `moonIntensity` -> `Number`
Returns the intensity of the moon's brightness in range 0..1.

### `moonPhase` [A3 1.58]
- `moonPhase date` -> `Number` (date: Date)
Returns the phase of the in-game Moon on the given date. According to this command, the fullest Moon in Arma 3 at midnight is on `setDate [4804, 7, 13, 0, 0];`. Use the Moon Phase Utility to find out a scenario date with desired moon.

### `nextWeatherChange` [A3 0.50]
- `nextWeatherChange` -> `Number`
Return the remaining time (in seconds) over which the current weather change will occur. When a weather change finishes, the game engine will automatically generate a new random weather change over a realistic time period (minimum of 90 minutes).

### `numberToDate` [A3 0.50]
- `numberToDate [year, time]` -> `Date` (year: Number, time: Number)
Convert float number to a date.

### `overcast` [A3 0.50]
- `overcast` -> `Number`
Return the current overcast level. Zero is clear skies, one is maximum cloud cover.

### `overcastForecast` [A3 0.50]
- `overcastForecast` -> `Number`
Return the overcast forecast.

### `rain` [A3 0.50]
- `rain` -> `Number`
Returns the current value of rain density.

### `rainbow` [A3 0.50]
- `rainbow` -> `Number`
Returns the current rainbow intensity.

### `rainParams` [A3 2.08]
- `rainParams` -> `Array`
Returns currently set RainParticles params, custom or default.

### `setFog` [EG SE | A3 0.50]
- `time setFog fog` -> `Nothing` (time: Number, fog: Number)
- `time setFog [fogValue, fogDecay, fogBase]` -> `Nothing` (time: Number, fogValue: Number, fogDecay: Number, fogBase: Number) [since arma3 0.50]
Smoothly change the fog over given time (in seconds). See also fogParams. NOTE: This command is MP synchronised, if executed on server, the changes will propagate globally. If executed on client effect is temporary as it will soon change to the server setting.

### `setGusts` [EL | A3 0.50]
- `time setGusts value` -> `Nothing` (time: Number, value: Number)
Changes the gusts value smoothly during the given time (in seconds). A time of zero means there will be an immediate change.

### `setHumidity` [EL | A3 2.08]
- `setHumidity humidity` -> `Nothing` (humidity: Number)
Sets surface humidity. Affects how footsteps sound (dry / wet). humidity is increasing when raining and decreasing when not raining. Exception is if the rain is set with 'snow' flag, then humidity is not updated.

### `setLightnings` [A3 0.50]
- `time setLightnings value` -> `Nothing` (time: Number, value: Number)
Changes the lightnings value smoothly during the given time (in seconds). A time of zero means there will be an immediate change. **NOTE**: This command will have no effect (even though the value of lightnings changes) unless `Manual Override` option is selected in the editor in the Intel, which is normally off.

### `setLocalWindParams` [A3 0.50]
- `setLocalWindParams [strength, diameter]` -> `Nothing` (strength: Number, diameter: Number)
Sets parameters for helicopter rotor wash. It affects the visual effect of a rotor's downwash, such as blown particles, vegetation wind effect and area size.

### `setOvercast` [EL | A3 0.50]
- `time setOvercast overcast` -> `Nothing` (time: Number, overcast: Number)
Set overcast to given value smoothly during given time (in seconds). Zero time means immediate change. An overcast setting of zero means clear (sunny) weather, and one means storms and rain are very likely. Higher overcast values also result in higher wind speeds.

### `setRain` [EG SE | A3 0.50]
- `time setRain rain` -> `Nothing` (time: Number, rain: Number)
- `setRain rainParams` -> `Nothing` (rainParams: Array<Anything>) [EL, since arma3 2.08]
- `setRain config` -> `Nothing` (config: Config) [EL, since arma3 2.08]
Sets rain density smoothly over the given transition time. A transition time of zero means an immediate change. A rain density of zero is no rain, one is maximum rain. Rain is not possible when overcast is less than 0.7. NOTE: **Arma 3:** Since Arma 3 this command is multiplayer-synchronised: - if executed on the server, the changes will propagate globally. - if executed on a client, the effect is local, temporary and will soon change to the server setting. Minimum overcast needed for rain in Arma 3 is **0.5**. IMPORTANT: Alternative syntaxes (Syntax 2 and Syntax 3): - set rain particle params. Rain particles params are client-side params and are ignored on dedicated server. Use helper function BIS_fnc_setRain if sync is needed in Multiplayer - have a **local** Local effect effect

### `setRainbow` [EL | A3 0.50]
- `time setRainbow value` -> `Nothing` (time: Number, value: Number)
Changes the rainbow value smoothly during the given time (in seconds). A time of zero means there will be an immediate change.

### `setSimulWeatherLayers` [A3 1.00]
- `setSimulWeatherLayers layers` -> `Nothing` (layers: Number)
Sets number of simul weather layers, affects quality of simul weather clouds.

### `setTIParameter` [A3 2.10]
- `setTIParameter [paramName, newValue]` -> `Nothing` (paramName: String, newValue: Number)
Sets the provided Thermal Imaging parameter's value. IMPORTANT: The settings are **not** saved in savegame and must be reapplied after loading.

### `setTrafficDensity` [A3 0.50]
- `setTrafficDensity [density, xMin, xMax, zMin, zMax]` -> `Nothing` (density: Number, xMin: Number, xMax: Number, zMin: Number, zMax: Number)
Set the density of ambient cars in a rectangle (in cars per kilometer). NOTE: This command does nothing in Arma 3.

### `setTrafficDistance` [A3 0.50]
- `setTrafficDistance distance` -> `Nothing` (distance: Number)
Set maximum ambient traffic draw distance (in 2D). NOTE: This command does nothing in Arma 3.

### `setTrafficGap` [A3 0.50]
- `setTrafficGap [gap, xMin, xMax, zMin, zMax]` -> `Nothing` (gap: Number, xMin: Number, xMax: Number, zMin: Number, zMax: Number)
Set the average gap between ambient cars in a rectangle (in meters). NOTE: This command does nothing in Arma 3.

### `setTrafficSpeed` [A3 0.50]
- `setTrafficSpeed [speed, xMin, xMax, zMin, zMax]` -> `Nothing` (speed: Number, xMin: Number, xMax: Number, zMin: Number, zMax: Number)
Set ambient traffic speed in a rectangle (in kilometers per hour). NOTE: This command does nothing in Arma 3.

### `setWaves` [EL | A3 0.50]
- `time setWaves value` -> `Nothing` (time: Number, value: Number)
Changes the waves value smoothly during the given time (in seconds). A time of zero means there will be an immediate change. **NOTE**: This command will have no effect (even though the value of waves changes) unless `Manual Override` option is selected in the editor in the Intel, which is normally off.

### `setWind` [EG | A3 0.50]
- `setWind [x, y, forced]` -> `Nothing` (x: Number, y: Number, forced?: Boolean=false)
Set current or permanent wind vector. IMPORTANT: The effect is global only if it is executed on the server. Wind set locally will sync back to server value in a while.

### `setWindDir` [EG SE | A3 0.50]
- `time setWindDir value` -> `Nothing` (time: Number, value: Number)
- `setWindDir direction` -> `Nothing` (direction: Position2D)
Changes the wind direction smoothly.

### `setWindForce` [A3 0.50]
- `time setWindForce wind` -> `Nothing` (time: Number, wind: Number)
Set max. wind overall wind changes in time. A time of zero means there will be an immediate change. A wind level of zero is minimal changes and a wind level of one means that wind can change rapidly.

### `setWindStr` [A3 0.50]
- `time setWindStr value` -> `Nothing` (time: Number, value: Number)
Changes the wind strength smoothly during the given time (in seconds). A time of zero means there will be an immediate change.

### `simulCloudDensity` [A3 1.00]
- `simulCloudDensity pos` -> `Number | Nothing | Boolean` (pos: Position)
Returns density of clouds at given position.

### `simulCloudOcclusion` [A3 1.00]
- `simulCloudOcclusion [pos1, pos2]` -> `Number | Nothing | Boolean` (pos1: Position, pos2: Position)
Returns clouds occlusion between two given points.

### `simulInClouds` [A3 1.00]
- `simulInClouds pos` -> `Boolean | Nothing` (pos: Position)
Returns if given position is in clouds.

### `simulSetHumidity` [A3 0.50 | BROKEN]
*Also in: Broken Commands*
- `simulSetHumidity humidity` -> `Nothing` (humidity: Number)
Sets simul cloud cover. This command does not affect overcast value. This command was not implemented up until Arma 3 v2.18

### `simulWeatherSync` [A3 0.50]
- `simulWeatherSync` -> `Nothing`
Synchronizes Simul Weather with Arma weather, generates all keyframes.

### `sunOrMoon` [A3 0.50]
- `sunOrMoon` -> `Number`
| Time | sunOrMoon | |---|---| | 12:00 | 1 | | (...) | 1 | | 18:39 | 0.911201 | | 18:42 | 0.576303 | | 18:45 | 0.240862 | | 18:48 | 0 | | (...) | 0 | | 06:00 | 0.695308 | | 06:03 | 0.739519 | | 06:09 | 1 | | (...) | 1 | Returns the moon to sun transition state in range 0..1. The return value is either 0 or 1 most of the time, the in-between values only returned during a few minutes in the morning and in the evening, depending on the date, and could be similar to shown here:

### `waves` [A3 0.50]
- `waves` -> `Number`
Return waves value.

### `wind` [A3 0.50]
- `wind` -> `Vector3D`
Returns the current wind vector (in m/s).

### `windDir` [A3 0.50]
- `windDir` -> `Number`
Returns the current wind azimuth.

### `windStr` [A3 0.50]
- `windStr` -> `Number`
Returns the current wind strength.

**Also in this group:** `getObjectViewDistance` *(see System)*, `getShadowDistance` *(see System)*, `getTerrainGrid` *(see System)*, `setDate` *(see Mission Information)*, `setObjectViewDistance` *(see System)*, `setShadowDistance` *(see System)*, `setTerrainGrid` *(see System)*, `setTimeMultiplier` *(see Time)*, `setViewDistance` *(see System)*, `skipTime` *(see Time)*, `timeMultiplier` *(see Time)*, `viewDistance` *(see System)*


## Event Handlers

### `addEventHandler` [AG EL | A3 0.50]
- `target addEventHandler [type, code]` -> `Number` (target: Object | Group, type: String, code: Code | String)
Adds an Event Handler to the given object. - As many Event Handlers of any type can be added - existing Event Handlers do not get overwritten - Use removeEventHandler to remove an Event Handler Read Event Handlers for more information and a list of all available Event Handlers.

### `addMissionEventHandler` [EL | A3 0.50]
- `addMissionEventHandler [event, expression, arguments]` -> `Number` (event: String, expression: Code | String, arguments?: Array<Anything>=`[]`)
Adds event handler attached to the current mission and returns event handler handle. For the list of available mission event handlers see: Arma 3: Mission Event Handlers

### `addMusicEventHandler` [EL | A3 0.50]
*Also in: Sounds*
- `addMusicEventHandler [type, function]` -> `Number` (type: String, function: String | Code)
Adds playMusic event handler. Returns id of the handler or -1 when failed. Like addMissionEventHandler, the music event handler is attached to the mission. See Arma 3: Event Handlers - Music Event Handlers.

### `addUserActionEventHandler` [EL | A3 2.06]
- `addUserActionEventHandler [keyName, event, expression]` -> `Number` (keyName: String, event: String, expression: Code)
Adds a user action event handler to the current mission and returns its event handler index.

### `getEventHandlerInfo` [A3 2.10]
- `oper getEventHandlerInfo [type, id]` -> `Array` (oper: Object | Group | Control | Display, type: String, id: Number)
- `getEventHandlerInfo [type, id]` -> `Array` (type: String, id: Number)
Queries given event handler's information.

### `onBriefingPlan` [A3 0.50]
*Also in: Sounds, Briefing*
- `onBriefingPlan soundName` -> `Nothing` (soundName: String)
Select a sound declared in the Description.ext of the mission to be played the first time the Plan tab is selected in the briefing.

### `onCommandModeChanged` [A3 0.50]
*Also in: High Command*
- `onCommandModeChanged code` -> `Nothing` (code: Code | String)
Defines code performed when hc command mode changes either because of (Left Ctrl + Space) shortcut or hcShowBar scripting command. Groups hc mode must contain at least one group for this command to work (see High Command). Attached code receives *_isHighCommand* boolean. NOTE: Since **Arma 3** *v1.57* a stackable version of this EH is available: CommandModeChanged

### `onEachFrame` [A3 0.50]
- `onEachFrame statement` -> `Nothing` (statement: String | Code)
Runs given statement every frame in an unscheduled environment. NOTE: **Arma 3:** In order to keep compatibility between official and community content: - Since Arma 3 v1.58 a stackable version of this EH is available: EachFrame Mission Event Handler - Before that, the scripted version of the event handler should be used instead (using BIS_fnc_addStackedEventHandler and BIS_fnc_removeStackedEventHandler).

### `onPreloadFinished` [A3 0.50]
- `onPreloadFinished command` -> `Nothing` (command: String | Code)
Defines an action performed after the preload screen finished. Preload event occurs after briefing screen on mission start. IMPORTANT: This event handler also fires on client after user closes the main map. NOTE: **Arma 3:** - Since Arma 3 v1.58 a stackable version of this EH is available: PreloadFinished - Before that, the BIS_fnc_addStackedEventHandler and BIS_fnc_removeStackedEventHandler functions should be used instead.

### `onPreloadStarted` [A3 0.50]
- `onPreloadStarted command` -> `Nothing` (command: String | Code)
Defines an action performed just before the preload screen started. Preload event occurs after briefing screen on mission start. IMPORTANT: This event handler also fires on client after user closes the main map. NOTE: Since **Arma 3** *v1.57* a stackable version of this EH is available: PreloadStarted NOTE: **Arma 3:** In order to keep compatibility between official and community content the functions BIS_fnc_addStackedEventHandler and BIS_fnc_removeStackedEventHandler should be used instead.

### `removeAllEventHandlers` [EL | A3 0.50]
- `target removeAllEventHandlers handlerType` -> `Nothing` (target: Object | Group, handlerType: String)
Removes all event handlers of given type that were added by addEventHandler **and** resets event handler's creation index to 0.

### `removeAllMissionEventHandlers` [EL | A3 0.50]
- `removeAllMissionEventHandlers type` -> `Nothing` (type: String)
Removes all mission event handlers of the given type which were added by addMissionEventHandler. IMPORTANT: Prior to Arma 3 v2.08 this command would also reset the Event Handler creation index to 0.

### `removeAllMusicEventHandlers` [A3 0.50]
*Also in: Sounds*
- `removeAllMusicEventHandlers type` -> `Nothing` (type: String)
Removes all music track event handlers of given type.

### `removeAllUserActionEventHandlers` [EL | A3 2.06]
- `removeAllUserActionEventHandlers [keyName, eventType]` -> `Nothing` (keyName: String, eventType: String)
Removes all UserAction event handlers of the given type which were added by addUserActionEventHandler. IMPORTANT: This command also resets the Event Handler creation index to 0.

### `removeEventHandler` [A3 0.50]
- `target removeEventHandler [type, index]` -> `Nothing` (target: Object | Group, type: String, index: Number)
Removes a given Event Handler that was added with addEventHandler.

### `removeMissionEventHandler` [EL | A3 0.50]
- `removeMissionEventHandler [type, index]` -> `Nothing` (type: String, index: Number)
Removes mission event handler added by addMissionEventHandler.

### `removeMusicEventHandler` [A3 0.50]
*Also in: Sounds*
- `removeMusicEventHandler [type, id]` -> `Nothing` (type: String, id: Number)
Removes specified music track event handler. See Arma 3: Event Handlers - Music Event Handlers.

### `removeUserActionEventHandler` [EL | A3 2.06]
- `removeUserActionEventHandler [keyName, event, index]` -> `Nothing` (keyName: String, event: String, index: Number)
Removes a UserAction event handler. For a list of available UserAction event handlers, see: Arma 3: Mission Event Handlers.

### `setMusicEventHandler` [A3 1.02 | DEPRECATED -> addMusicEventHandler]
*Also in: Sounds*
- `setMusicEventHandler [type, function]` -> `Nothing` (type: String, function: String)
Sets given music track event handler. Will overwrite other music event handlers. CAUTION: This information is **obsolete**. Reason: Use addMusicEventHandler instead as it can stack music event handlers.

**Also in this group:** `add3DENEventHandler` *(see Eden Editor)*, `addMPEventHandler` *(see Multiplayer)*, `addPublicVariableEventHandler` *(see Broken Commands)*, `ctrlAddEventHandler` *(see GUI Control - Event Handlers)*, `ctrlRemoveAllEventHandlers` *(see GUI Control - Event Handlers)*, `ctrlRemoveEventHandler` *(see GUI Control - Event Handlers)*, `ctrlSetEventHandler` *(see GUI Control - Event Handlers)*, `diag_allMissionEventHandlers` *(see Diagnostic)*, `displayAddEventHandler` *(see GUI Control - Event Handlers)*, `displayRemoveAllEventHandlers` *(see GUI Control - Event Handlers)*, `displayRemoveEventHandler` *(see GUI Control - Event Handlers)*, `displaySetEventHandler` *(see GUI Control - Event Handlers)*, `editorSetEventHandler` *(see Game 2 Editor)*, `inGameUISetEventHandler` *(see GUI Control - Event Handlers)*, `onBriefingGroup` *(see Briefing)*, `onBriefingNotes` *(see Sounds)*, `onBriefingTeamSwitch` *(see Briefing)*, `onGroupIconClick` *(see High Command)*, `onGroupIconOverEnter` *(see High Command)*, `onGroupIconOverLeave` *(see High Command)*, `onHCGroupSelectionChanged` *(see High Command)*, `onMapSingleClick` *(see Map)*, `onPlayerConnected` *(see Multiplayer)*, `onPlayerDisconnected` *(see Multiplayer)*, `onTeamSwitch` *(see Team Switch)*, `remove3DENEventHandler` *(see Eden Editor)*, `removeAll3DENEventHandlers` *(see Eden Editor)*, `removeMPEventHandler` *(see Multiplayer)*


## Flags

### `flag` [AG | A3 0.50]
- `flag unit` -> `Object` (unit: Object)
Returns the original flag pole of the flag the unit is carrying.

### `flagAnimationPhase` [AG | A3 1.68]
- `flagAnimationPhase flag` -> `Number` (flag: Object)
Returns flag position on the flag pole.

### `flagOwner` [AG EG | A3 0.50]
- `flagOwner flag` -> `Object` (flag: Object)
Returns the global owner of a flag. A getter for setFlagOwner. Note that owner of a flag is Object rather than Number, as how it is usually with other owner commands

### `flagSide` [AG EL | A3 1.54]
- `flagSide flag` -> `Side` (flag: Object)
Returns Side of the local instance of the flag. A getter for setFlagSide.

### `flagTexture` [AG EL | A3 1.54]
- `flagTexture flagCarrier` -> `String` (flagCarrier: Object)
Returns texture of the local instance of the flag. A getter for setFlagTexture. It will not return flag textures applied using forceFlagTexture, use getForcedFlagTexture for that.

### `forceFlagTexture` [AG EG | A3 1.70]
- `object forceFlagTexture texture` -> `Nothing` (object: Object, texture: String)
Forces a flag texture onto a flag carrier (unit, vehicle or flag pole). No flag holder is required. If `""` is used as texture, the texture is removed. This will override regularly owned flags. This type of flag texture cannot be retrieved using flagTexture, but getForcedFlagTexture. IMPORTANT: Forced flag texture is an additional flag texture, which visually overrides original flag texture and therefore is very expensive to simulate, so use the functionality sparingly.

### `getForcedFlagTexture` [A3 1.70]
- `getForcedFlagTexture object` -> `String` (object: Object)
A getter for forceFlagTexture. Forced texture is different from your normal flag texture, which can be retrieved with flagTexture

### `setFlagAnimationPhase` [AG EL | A3 1.68]
- `flag setFlagAnimationPhase phase` -> `Nothing` (flag: Object, phase: Number)
Sets flag position on the flag pole. To animate flag use BIS_fnc_animateFlag.

### `setFlagOwner` [AG EG | A3 0.50]
*Also in: Object Manipulation*
- `flag setFlagOwner owner` -> `Nothing` (flag: Object, owner: Object)
Sets flag owner. When owner is set to objNull or any object other than a unit of class man or logic, flag is returned to the flagpole. A flag owned by a logic has no visual representation.

### `setFlagSide` [AL EG | A3 0.50]
- `flag setFlagSide side` -> `Nothing` (flag: Object, side: Side)
Sets flag Side. A flag may be taken by any unit that is enemy to the side that owns the flag. Just like with setFlagTexture, if the command executed where unit is local effect of the command will be global and JIP compatible.

### `setFlagTexture` [AL EG | A3 0.50]
- `flag setFlagTexture texture` -> `Nothing` (flag: Object, texture: String)
Sets flag texture.


## Game 2 Editor

### `addEditorObject` [A3 0.50]
- `map addEditorObject [type,[name1,value1,...],subtype class]` -> `String` (map: Control, [type,[name1,value1,...],subtype class]: Array)
Add an object to the editor and assign arguments. Create script is,called with _new equal to true. Returns the ID of the new EditorObject.,Subtype class is optional. NOTE: Some Old Editor Command

### `addMenu` [A3 0.50]
- `map addMenu [text, priority]` -> `Number` (map: Control, text: String, priority: Number)
Adds a new menu button. Priority is optional. NOTE: Some Old Editor Command

### `addMenuItem` [A3 0.50]
- `map addMenuItem [menu or index,text,command,priority]` -> `Number` (map: Control, [menu or index,text,command,priority]: Array)
Creates a new menu item. Menu can be "file" or "view",index is index,as returned from addMenu command. priority is optional and determines,where in the menu the item will reside (higher priority items first). NOTE: Some Old Editor Command

### `allow3DMode` [A3 0.50]
- `map allow3DMode bool` -> `Nothing` (map: Control, bool: Boolean)
Allow/dissallow 3D mode., NOTE: Some Old Editor Command

### `allowFileOperations` [A3 0.50]
- `map allowFileOperations bool` -> `Nothing` (map: Control, bool: Boolean)
Allow/dissallow file ops (load/save etc). NOTE: Some Old Editor Command

### `clearOverlay` [A3 0.50]
- `clearOverlay map` -> `Nothing` (map: Control)
Clear the current overlay. NOTE: Some Old Editor Command

### `closeOverlay` [A3 0.50]
- `closeOverlay map` -> `Nothing` (map: Control)
Closes the current overlay without committing. NOTE: Some Old Editor Command

### `collapseObjectTree` [A3 0.50]
- `collapseObjectTree map` -> `Nothing` (map: Control)
Collapse the object tree. NOTE: Some Old Editor Command

### `commitOverlay` [A3 0.50]
- `commitOverlay map` -> `Nothing` (map: Control)
Commit the current overlay. NOTE: Some Old Editor Command

### `createMenu` [A3 0.50]
- `map createMenu index` -> `Nothing` (map: Control, index: Number)
Creates a previously added menu. NOTE: Some Old Editor Command

### `deleteEditorObject` [A3 0.50]
- `map deleteEditorObject object` -> `Anything` (map: Control, object: String)
Delete the editor object. Requires all editor object links to be removed prior. NOTE: Some Old Editor Command

### `drawLink` [A3 0.50]
- `map drawLink [from,to,param type,line type,color]` -> `Nothing` (map: Control, [from,to,param type,line type,color]: Array)
The editor will draw a line between the two specified editor objects. Line type can be LINE or ARROW. NOTE: Some Old Editor Command

### `editObject` [A3 0.50]
- `map editObject object` -> `Anything` (map: Control, object: String)
Show the edit object dialog for the given object. NOTE: Some Old Editor Command

### `editorSetEventHandler` [A3 0.50]
*Also in: Event Handlers*
- `map editorSetEventHandler [handler name, function]` -> `Nothing` (map: Control, handler name: String, function: String)
Sets given event handler of given editor. NOTE: Some Old Editor Command

### `evalObjectArgument` [A3 0.50]
- `map evalObjectArgument [object, argument]` -> `Anything` (map: Control, object: String, argument: String)
Return argument in mission editor of a given object. NOTE: Some Old Editor Command

### `execEditorScript` [A3 0.50]
- `map execEditorScript [object,script]` -> `Anything` (map: Control, [object,script]: Array)
Execute an editor script for the specified object. NOTE: Some Old Editor Command

### `findEditorObject` [A3 0.50]
- `map findEditorObject value` -> `String` (map: Control, value: Anything)
Return object that matches the provided reference. NOTE: Some Old Editor Command

### `fromEditor` [A3 0.50]
- `fromEditor teamMember` -> `Boolean` (teamMember: Team Member)
Return if given team was inserted directly from mission editor. NOTE: Some Old Editor Command

### `getEditorCamera` [A3 0.50]
- `getEditorCamera map` -> `Object` (map: Control)
Fetches a reference to the mission editor camera. NOTE: Some Old Editor Command

### `getEditorMode` [A3 0.50]
- `getEditorMode map` -> `String` (map: Control)
Returns the current mode of the editor. NOTE: Some Old Editor Command

### `getEditorObjectScope` [A3 0.50]
- `map getEditorObjectScope object` -> `String` (map: Control, object: String)
Returns the editor object scope of the specified editor object. NOTE: Some Old Editor Command

### `getObjectArgument` [A3 0.50]
- `map getObjectArgument [object, argument]` -> `String` (map: Control, object: Object, argument: String)
Return name of object argument in mission editor. NOTE: Some Old Editor Command

### `getObjectChildren` [A3 0.50]
- `map getObjectChildren object` -> `Array` (map: Control, object: String)
Return a list of all the children of the specified object. NOTE: Some Old Editor Command

### `getObjectProxy` [A3 0.50]
- `map getObjectProxy object` -> `Object` (map: Control, object: String)
Return the proxy object associated with the given editor object. NOTE: Some Old Editor Command

### `importAllGroups` [A3 0.50]
- `importAllGroups map` -> `Nothing` (map: Control)
Imports all groups into the RTE. NOTE: Some Old Editor Command

### `insertEditorObject` [A3 0.50]
- `map insertEditorObject [type,value,[name1,value1,...],subtype class]` -> `String` (map: Control, [type,value,[name1,value1,...],subtype class]: Array)
Insert an object to the editor and assign arguments. Create script is,not called. Returns the ID of the new EditorObject. Subtype class is,optional. NOTE: Some Old Editor Command

### `isRealTime` [A3 0.50]
- `isRealTime map` -> `Boolean` (map: Control)
Returns true if the mission editor is operating in real time mode. NOTE: Some Old Editor Command

### `isShowing3DIcons` [A3 0.50]
- `isShowing3DIcons map` -> `Boolean` (map: Control)
Returns true if the editor is set to draw 3D icons. NOTE: Some Old Editor Command

### `listObjects` [A3 0.50]
- `map listObjects type` -> `Array` (map: Control, type: String)
Return the list of all objects of given type. NOTE: Some Old Editor Command

### `loadOverlay` [A3 0.50]
- `map loadOverlay config` -> `Nothing` (map: Control, config: Config)
Creates the load overlay dialog for the specified type of overlay. NOTE: Some Old Editor Command

### `lookAtPos` [A3 0.50]
- `map lookAtPos position` -> `Nothing` (map: Control, position: Position)
Point the camera and center the map on the position. NOTE: Some Old Editor Command

### `moveObjectToEnd` [A3 0.50]
- `map moveObjectToEnd object` -> `Nothing` (map: Control, object: String)
Shifts an editor object to the end of the objects array. This means,that the object will be drawn last (after all other objects). NOTE: Some Old Editor Command

### `newOverlay` [A3 0.50]
- `map newOverlay config` -> `Nothing` (map: Control, config: Config)
Creates the new overlay dialog for the specified type of overlay. NOTE: Some Old Editor Command

### `nextMenuItemIndex` [A3 0.50]
- `nextMenuItemIndex map` -> `Number` (map: Control)
Returns the next available menu item index. NOTE: Some Old Editor Command

### `nMenuItems` [A3 0.50]
- `map nMenuItems menuName` -> `Number` (map: Control, menuName: String)
- `map nMenuItems index` -> `Number` (map: Control, index: Number)
Returns the total number of user-added menu items belonging to the given menu. NOTE: Some Old Editor Command

### `onDoubleClick` [A3 0.50]
- `map onDoubleClick command` -> `Nothing` (map: Control, command: String)
Defines an action performed when the user double clicks on the map. Command receives:,_pos array position,_units array selected units,_shift,_alt bool key state NOTE: Some Old Editor Command

### `onShowNewObject` [A3 0.50]
- `map onShowNewObject command` -> `Anything` (map: Control, command: String)
Defines an action performed when the user right clicks on the map and,selects New Object. Set to empty for default behavior. Command receives:,_pos array position, NOTE: Some Old Editor Command

### `removeDrawIcon` [A3 0.50]
- `map removeDrawIcon [object, string identifier]` -> `Nothing` (map: Control, object: Object, string identifier: String)
Removes an icon for an editor object. NOTE: Some Old Editor Command

### `removeDrawLinks` [A3 0.50]
- `map removeDrawLinks [from,param type]` -> `Nothing` (map: Control, [from,param type]: Array)
Remove all drawn links for the given editor object for the given editor,object type. Pass an empty string as param type to remove all draw,links for an object. NOTE: Some Old Editor Command

### `removeMenuItem` [A3 0.50]
- `map removeMenuItem index` -> `Nothing` (map: Control, index: Number)
Removes a previously added menu item. NOTE: Some Old Editor Command

### `restartEditorCamera` [A3 0.50]
- `restartEditorCamera map` -> `Nothing` (map: Control)
Restarts the mission editor camera (if it was deleted by a script,for example). NOTE: Some Old Editor Command

### `saveOverlay` [A3 0.50]
- `saveOverlay map` -> `Nothing` (map: Control)
Save the current overlay. NOTE: Some Old Editor Command

### `selectedEditorObjects` [A3 0.50]
- `selectedEditorObjects map` -> `Array<Object>` (map: Control)
Returns a list of currently selected editor objects. NOTE: Some Old Editor Command

### `selectEditorObject` [A3 0.50]
- `map selectEditorObject object` -> `Anything` (map: Control, object: String)
Select an editor object. Does not un-select previously selected objects. NOTE: Some Old Editor Command

### `setDrawIcon` [A3 0.50]
- `map setDrawIcon [object,texture,color,offset,width,height,maintain size?,angle,string identifier,shadow,is3D,draw line?,priority]` -> `Nothing` (map: Control, [object,texture,color,offset,width,height,maintain size?,angle,string identifier,shadow,is3D,draw line?,priority]: Array: Array)
Set the icon to be shown in 2D editor for the specified editor object. If maintain size is false,icon will not scale depending on the scale,of the map. If maintain size is a number,the icon will maintain size,if map scale is below that number. is3D,show line and priority are,optional. NOTE: Some Old Editor Command

### `setEditorMode` [A3 0.50]
- `map setEditorMode mode` -> `Nothing` (map: Control, mode: String)
Sets map mode to MAP,3D or PREVIEW. NOTE: Some Old Editor Command

### `setEditorObjectScope` [A3 0.50]
- `map setEditorObjectScope [objects, editorType, condition, scope, subordinatesAlso]` -> `Nothing` (map: Control, [objects, editorType, condition, scope, subordinatesAlso]: Array, objects: Array<Object | Editor Object>, editorType: String, condition: String, scope: String, subordinatesAlso: Boolean)
This command defines the level of access a user has to editor objects. "objects" is an array of either Editor Objects (eg ["_unit_0"]) or actual Game Objects (eg [player]). If the array is empty then the command will automatically parse all editor objects. "editorType" is the editor type to effect (eg "unit", "vehicle", "center") or "" for all types. "condition" is an executable string that must evaluate to true or false. If true, the scope of the evaluated editor object will be modified. "_x" can be used in the string as reference to the ingame representation of the currently processed array member. "scope" is one of "HIDE", "VIEW", "SELECT", "LINKTO", "LINKFROM", "ALLNODRAG", "ALLNOTREE", "ALLNOCOPY", "ALLNOSELECT" or "ALL". "subordinatesAlso" is a boolean value. If true then subordinates in the editor will be assigned the same scope as the parent. NOTE: Some Old Editor Command

### `setFromEditor` [A3 0.50]
- `teamMember setFromEditor fromEditor` -> `Nothing` (teamMember: Team Member, fromEditor: Boolean)
Set if given team member was inserted directly from editor.

### `setObjectArguments` [A3 0.50]
- `map setObjectArguments [object,[name1,value1,...]]` -> `Anything` (map: Control, [object,[name1,value1,...]]: Array)
Set object arguments in mission editor. NOTE: Some Old Editor Command

### `setObjectProxy` [A3 0.50]
- `map setObjectProxy [object, proxy]` -> `Nothing` (map: Control, object: String, proxy: Object)
Set the proxy object associated with the given editor object. NOTE: Some Old Editor Command

### `setVisibleIfTreeCollapsed` [A3 0.50]
- `map setVisibleIfTreeCollapsed [object, visible]` -> `Nothing` (map: Control, object: Editor Object, visible: Boolean)
Sets whether or not the object is visible even if the tree is collapsed. NOTE: Some Old Editor Command

### `show3DIcons` [A3 0.50]
- `map show3DIcons bool` -> `Nothing` (map: Control, bool: Boolean)
Toggle the drawing of 3D icons. NOTE: Some Old Editor Command

### `showLegend` [A3 0.50]
- `map showLegend bool` -> `Nothing` (map: Control, bool: Boolean)
Show/hide map legend. NOTE: Some Old Editor Command

### `showNewEditorObject` [A3 0.50]
- `map showNewEditorObject [type,class,side,position]` -> `Anything` (map: Control, [type,class,side,position]: Array)
Show the add editor object dialog,type is editor object type,class is,class definition to automatically select,side filters by a certain,side,pos is position to create the object. NOTE: Some Old Editor Command

### `updateDrawIcon` [A3 0.50]
- `map updateDrawIcon [object,string identifier,color,offset,width,height,maintain size?,angle,shadow]` -> `Nothing` (map: Control, [object,string identifier,color,offset,width,height,maintain size?,angle,shadow]: Array: Array)
Updates the icon to be shown in 2D editor for the specified editor,object. If maintain size is false,icon will not scale depending on the,scale of the map. If maintain size is a number,the icon will maintain,size if map scale is below that number. NOTE: Some Old Editor Command

### `updateMenuItem` [A3 0.50]
- `map updateMenuItem [menu item index, text, command]` -> `Nothing` (map: Control, menu item index: Number, text: String, command: String)
Sets the text and command for the menu item. Index is index returned by addMenuItem command. Command is optional. NOTE: Some Old Editor Command

### `updateObjectTree` [A3 0.50]
- `updateObjectTree map` -> `Nothing` (map: Control)
Update the editor object tree. NOTE: Some Old Editor Command


## Groups

### `allGroups` [A3 0.50]
*Also in: Object Detection*
- `allGroups` -> `Array<Group>`
Return a list of all groups created on the following sides east, west, resistance/independent and civilian only. Does not contain groups of sideLogic.

### `assignedGroup` [A3 2.12]
- `assignedGroup vehicle` -> `Group` (vehicle: Object)
Returns Group to which the given vehicle was added last with addVehicle. To update assignedGroup to the current group, run addVehicle to the current group again.

### `assignedVehicles` [A3 2.12]
- `assignedVehicles group` -> `Array<Object>` (group: Group)
Returns all vehicles added to the given Group with addVehicle.

### `assignTeam` [AG EG | A3 0.50]
- `unit assignTeam team` -> `Nothing` (unit: Object, team: String)
| Team | Value | |---|---| | White | "MAIN" | | Red | "RED" | | Green | "GREEN" | | Blue | "BLUE" | | Yellow | "YELLOW" | Assigns the unit (in case of a vehicle, its commander) to the given team. Team is an option in group control (unit management) menu that allows to split player group in teams and then give bulk order to separate teams. In order to operate properly, the command requires specific conditions: - the command requires player to be fully initialised - the unit getting assigned must be either player himself or a unit in player's group The colour of the assigned team for a unit is seen on the group management UI as well as squad radar. IMPORTANT: In older versions of the game (Arma 2?) the effect of this command is **local** Local effect.

### `attackEnabled` [AG | A3 0.50]
*Also in: Unit Control*
- `attackEnabled name` -> `Boolean` (name: Object | Group)
Return whether a group's leader can issue attack commands to soldiers under his command.

### `combatMode` [AG | A3 0.50]
*Also in: AI Behaviour*
- `combatMode group` -> `String` (group: Group | Object)
Returns the combat mode of the given AI group. See setCombatMode for more information about combat modes.

### `commandMove` [AL EG | A3 0.50]
- `unitName commandMove position` -> `Nothing` (unitName: Object | Array<Object>, position: Position)
Order the given unit(s) to move to the given location (via the radio). Exactly the same as doMove, except this command displays a radio message. The command will not put a visible waypoint marker unlike when move command is given via commanding menu.

### `commandStop` [AG EG | A3 0.50]
- `commandStop target` -> `Nothing` (target: Object | Array<Object>)
Order the given unit(s) to stop via radio. A stop command will never finish, the unit(s) will never be ready.

### `commandTarget` [AL EG | A3 0.50]
- `unit commandTarget target` -> `Nothing` (unit: Object | Array<Object>, target: Object)
Order the given unit(s) to target the given target (via the radio). Command given to the player, puts a red square with words Target and Distance on player's HUD at target location. If player in vehicle and has radar facilities, it also adds target marker to the radar.

### `createGroup` [EG | A3 0.50]
- `createGroup side` -> `Group` (side: Side)
- `createGroup [side, deleteWhenEmpty]` -> `Group` (side: Side, deleteWhenEmpty: Boolean) [since arma3 1.68]
Creates a new Group for the given Side. Using this command if the group limit is reached will return grpNull. The new Group exists globally, but it's locality is where this command was executed. | | | | | | | | | | |---|---|---|---|---|---|---|---|---| | Game | Operation Flashpoint v1.00 | Operation Flashpoint: Elite v1.00 | Armed Assault v1.00 | Arma 2 v1.00 | Arma 2: Operation Arrowhead v1.50 | Take On Helicopters v1.00 | Arma 3 v1.00 | Arma 3 v1.68 | | Group auto-deletion | ✗ | | | | | | ✓ | | | Group limit per side | 63 | 144 | | | | | | 288 | IMPORTANT: - Groups can only be created for the west/blufor, opfor/east, independent/resistance, civilian and sideLogic sides - any other side will return grpNull - Before Arma 3, a Side center must exist before group creation (either by having editor-placed units or createCenter usage) NOTE: **Arma 3:** - createCenter usage is not needed anymore as all centers are automatically created. - When the last unit leaves its group, the group usually gets immediately auto-deleted, regardless of its auto-deletion setting.

### `deleteGroup` [AL EG | A3 0.50]
- `deleteGroup group` -> `Nothing` (group: Group)
Destroys the given group - the group must be empty and local to the machine executing this command. NOTE: In Arma 3 you can find out locality of the group with local command, unlike with previous games. However owner and setOwner don't work with groups anywhere. The group will always be local to the client that created it, until the client disconnects, then the group becomes local to the server. So if you need to delete a group, delete all members first then execute deleteGroup where is it local. NOTE: **Arma 3:** In Arma 3 when the last unit leaves a group, the group gets automatically deleted. Manually deleting all units from a group, however, does **not** automatically delete the empty group. To force the group to get auto-deleted when empty, use deleteGroupWhenEmpty.

### `deleteGroupWhenEmpty` [AL EG | A3 1.68]
- `group deleteGroupWhenEmpty delete` -> `Nothing` (group: Group, delete: Boolean)
Marks given group for auto-deletion when group is empty. true will mark the group for auto-deletion once empty, false will simply unmark the group that was marked previously. IMPORTANT: This command does **not** prevent group deletion (through e.g deleteGroup or any engine group management).

### `dissolveTeam` [AL | A3 0.50]
- `dissolveTeam teamColor` -> `Nothing` (teamColor: String)
Dissolves the given team. All members become members of the main team.

### `enableAttack` [AL EG | A3 0.50]
*Also in: Unit Control*
- `group enableAttack enable` -> `Nothing` (group: Object | Group, enable: Boolean)
Set if leader can issue attack commands to the soldiers in his group.

### `formation` [AG | A3 0.50]
- `formation target` -> `String` (target: Object | Group | Team Member)
Returns the current formation of a group.

### `formationDirection` [AL | A3 0.50]
- `formationDirection unitName` -> `Number` (unitName: Object)
Return the direction in degrees of the 'unit' watching in formation.

### `formationMembers` [A3 0.50]
- `formationMembers person` -> `Array<Object>` (person: Object)
Return list of units (drivers) in the formation.

### `formationTask` [A3 0.50]
- `formationTask unit` -> `String` (unit: Object)
Return the current task of the unit in the formation.

### `group` [AG | A3 0.50]
- `group object` -> `Group` (object: Object)
Returns the group a unit is assigned to.

### `groupFromNetId` [A3 0.50]
*Also in: Multiplayer*
- `groupFromNetId id` -> `Group` (id: String)
Get group from the provided unique ID. For objects, use objectFromNetId.

### `groupId` [AG | A3 0.50]
- `groupId group` -> `String` (group: Group)
- `groupId unit` -> `Number` (unit: Object) [since arma3 2.12]
Returns a group's name or a unit's group ID number.

### `groups` [A3 2.12]
- `groups side` -> `Array<Group>` (side: Side)
Returns an array with all groups of given side.

### `grpNull` [A3 0.50]
- `grpNull` -> `Group`
A non-existing Group. To compare non-existent groups use isNull or isEqualTo: `grpNull == grpNull; // false isNull grpNull; // true grpNull isEqualTo grpNul...`

### `isFormationLeader` [A3 0.50]
- `isFormationLeader unit` -> `Boolean` (unit: Object)
Returns true if the specified unit is subgroup leader.

### `isGroupDeletedWhenEmpty` [A3 1.68]
- `isGroupDeletedWhenEmpty group` -> `Boolean` (group: Group)
Checks if the given group marked for auto-deletion when empty. See deleteGroupWhenEmpty. NOTE: It might take up to a minute for the groups marked for auto-deletion when empty to get deleted when they become empty. IMPORTANT: This command is only a getter for the deleteWhenEmpty flag in createGroup command or deleteGroupWhenEmpty command. All it does is it shows what the flag was set to during group creation. True does not mean the group will be deleted but that it was suggested to the engine that it should be deleted. It is up to the engine how it manages groups. False does not mean that the group will not be deleted **at all**. It has no influence on the engine functionality whatsoever.

### `join` [AG EG | A3 0.50]
- `unitArray join group` -> `Nothing` (unitArray: Array<Object>, group: Group | Object)
| Maximum number of<br>units per group | | |---|---| | Operation Flashpoint | 12 | | Later titles | 10000+ | Joins units into a given Group. To make a unit leave its current group, join it into grpNull (e.g. `[MyUnit] join grpNull`) - but beware: A new group is created for the leaving unit; this could result in the number of groups growing out of control.

### `joinAs` [AG EG | A3 0.50]
- `unit joinAs [group, id]` -> `Nothing` (unit: Object, group: Group, id: Number)
Joins the unit to the given group, if position id is available, this one is used.

### `joinAsSilent` [AG EG | A3 0.50]
- `unit joinAsSilent [group, id]` -> `Nothing` (unit: Object, group: Group, id: Number)
Joins the unit to the given group, if position id is available, this one is used. Avoid any radio communication related to joining.

### `joinSilent` [AG EG | A3 0.50]
- `unitArray joinSilent group` -> `Nothing` (unitArray: Array<Object>, group: Object | Group)
Join all units in the array to given group silently (without radio message). To have a group member leave a group, join him with the grpNull group (e.g. `[guy1] joinSilent grpNull`), but **beware**, as brand new group is created for the leaving unit and this could result in the number of groups in a mission growing out of control.

### `leader` [AG | A3 0.50]
- `leader unitOrGroup` -> `Object | Team Member` (unitOrGroup: Object | Group | Team Member)
Returns the group leader for the given **unit** or **group**. For dead units, objNull is returned.

### `resetSubgroupDirection` [A3 0.50]
- `resetSubgroupDirection unit` -> `Nothing` (unit: Object)
Sets formation direction of a group relative to current direction of the group leader. The group units will change their positions to form new formation if new formation direction is different (approx +/- 15 degrees). Does the same as: `_grp setFormDir getDir leader _grp;`

### `selectLeader` [AL EG | A3 0.50]
- `group selectLeader unitName` -> `Nothing` (group: Group, unitName: Object)
Select the group's leader. Group locality can be checked with local command and group ownership with groupOwner command. IMPORTANT: An invalid combination can be provided to this command, e.g *unitName* **not** being part of *group*. In that case: - *unitName* will be leader of *group*, but will not be able to command them - if *unitName* is deleted or killed, leader of *group* will be objNull and will not automatically be reassigned.

### `setBehaviour` [AL EG | A3 0.50]
*Also in: AI Behaviour*
- `groupOrUnit setBehaviour behaviour` -> `Nothing` (groupOrUnit: Group | Object, behaviour: String)
Sets individual unit behaviour **on every unit in a group**. IMPORTANT: This command doesn't set AI Group behaviour, see setCombatBehaviour or setBehaviourStrong for this. NOTE: See AI Behaviour for details of the effect of this command on AI units. | Command | Applies To | |---|---| | setBehaviour | **Every unit** in the group, but **not the group** itself | | setBehaviourStrong | **Every unit** in the group, and the **group** itself | | setCombatBehaviour | If argument is Object, only that **unit**, and if argument is Group, the **group** itself (not its units) |

### `setBehaviourStrong` [AL EG | A3 1.92]
*Also in: AI Behaviour*
- `groupName setBehaviourStrong behaviour` -> `Nothing` (groupName: Group | Object, behaviour: String)
Sets individual unit behaviour on every unit in a group and additionally tries to force this behaviour to the unit's group. Alternatively see setCombatBehaviour. NOTE: See AI Behaviour for details of the effect of this command on AI units. | Command | Applies To | |---|---| | setBehaviour | **Every unit** in the group, but **not the group** itself | | setBehaviourStrong | **Every unit** in the group, and the **group** itself | | setCombatBehaviour | If argument is Object, only that **unit**, and if argument is Group, the **group** itself (not its units) |

### `setCombatMode` [AL EG | A3 0.50]
*Also in: AI Behaviour*
- `group setCombatMode mode` -> `Nothing` (group: Group | Object, mode: String)
Sets AI group combat mode (engagement rules). For individual unit's combat mode see setUnitCombatMode. See Combat Modes for more information on combat modes.

### `setFormation` [AL EG | A3 0.50]
- `group setFormation formation` -> `Nothing` (group: Object | Group | Team Member, formation: String)
Set group formation.

### `setFormDir` [AL EG | A3 0.50]
- `group setFormDir heading` -> `Nothing` (group: Object | Group, heading: Number)
Sets group formation heading. Accepted heading range is 0 to 360. Formation is facing this direction unless enemy is seen. When group is moving, this value is overridden by movement direction. If the new direction is noticeably different from the old direction (approx +/- 15 degrees), units will change positions changing formationDirection.

### `setGroupId` [AG EL | A3 0.50]
- `group setGroupId [nameFormat, nameParam1, nameParam2, ...]` -> `Nothing` (group: Object | Group, nameFormat: String, nameParamN: String)
Sets the group radio callsign, how it will be displayed in radio chat. Two groups on the same side **cannot** have the same callsign (possible on different sides) - see Example 4. The identity setup can consist of format keywords (marked with **%**) and param keywords taken from **CfgWorlds** config. Formatting is almost like using the format command but with some special group keywords (see Example 2). | %GroupSquad | %GroupPlatoon | %GroupCompany | %GroupNames | %GroupColors | |---|---|---|---|---| | - "Squad1" → 1<br>- "Squad2" → 2<br>- "Squad3" → 3<br>- "Squad4" → 4 | - "Platoon1" → 1<br>- "Platoon2" → 2<br>- "Platoon3" → 3<br>- "Platoon4" → 4 | - "CompanyAlpha" → Alpha<br>- "CompanyBravo" → Bravo<br>- "CompanyCharlie" → etc.<br>- "CompanyDelta"<br>- "CompanyEcho"<br>- "CompanyFoxtrot"<br>- "CompanyGolf"<br>- "CompanyHotel"<br>- "CompanyIndia"<br>- "CompanyKilo"<br>- "CompanyLima"<br>- "CompanyMike"<br>- "CompanyNovember"<br>- "CompanyOscar"<br>- "CompanyPapa"<br>- "CompanyQuebec"<br>- "CompanyRomeo"<br>- "CompanySierra"<br>- "CompanyTango"<br>- "CompanyUniform"<br>- "CompanyVictor"<br>- "CompanyWhiskey"<br>- "CompanyXray" → X-Ray<br>- "CompanyYankee"<br>- "CompanyZulu" | - "Alpha"<br>- "Bravo"<br>- "Charlie"<br>- "Delta"<br>- "Echo"<br>- "Foxtrot"<br>- "Golf"<br>- "Hotel"<br>- "November"<br>- "Kilo"<br>- "Yankee"<br>- "Zulu"<br>- "Convoy"<br>- "Buffalo"<br>- "Guardian"<br>- "Two"<br>- "Three"<br>- "Fox" | - "GroupColor0" → (nothing)<br>- "GroupColor1" → Black<br>- "GroupColor2" → Red<br>- "GroupColor3" → Green<br>- "GroupColor4" → Blue<br>- "GroupColor5" → Yellow<br>- "GroupColor6" → Orange<br>- "GroupColor7" → Pink<br>- "Six" → Six | | Letter | Colour | |---|---| | - "Alpha"<br>- "Bravo"<br>- "Charlie"<br>- "Delta"<br>- "Echo"<br>- "Foxtrot"<br>- "Golf"<br>- "Hotel"<br>- "Kilo"<br>- "Yankee"<br>- "Zulu"<br>- "Buffalo"<br>- "Convoy"<br>- "Guardian"<br>- "November"<br>- "Two"<br>- "Three"<br>- "Fox" | - "GroupColor0" → (nothing)<br>- "GroupColor1" → Black<br>- "GroupColor2" → Red<br>- "GroupColor3" → Green<br>- "GroupColor4" → Blue<br>- "GroupColor5" → Yellow<br>- "GroupColor6" → Orange<br>- "GroupColor7" → Pink<br>- "Six" → Six | NOTE: **Operation Flashpoint:** - In **Operation Flashpoint**, the group ID cannot be freely decided and format must be [letter, colour, picture] or [letter, colour] - *nameFormat* **cannot** be a custom text - see Example 3. - The radio callsign strings can be overwritten in a mission by writing Stringtable entries of the same name. Some entry names: - STR_CFG_*GRPNAMES*_**ALPHA** - STR_CFG_*GRPNAMES*_**FOX** - STR_CFG_*GRPCOL*_**BLACK** - STR_CFG_*GRPNAMES*_**SIX** (unlike its name suggests, this is a "group colour") - STR_CFG_FIREFLYBASE - STR_CFG_PAPABEAR - STR_CFG_HQ_BASE

### `setGroupIdGlobal` [AG EG | A3 1.48]
- `group setGroupIdGlobal [format, keyword1, keyword2, ...]` -> `Nothing` (group: Object | Group, format: String, keywordN: String)
A global equivalent of setGroupId.

### `setSpeedMode` [AL EG | A3 0.50]
- `groupName setSpeedMode mode` -> `Nothing` (groupName: Object | Group, mode: String)
Sets group speed mode. If unit is passed as param, unit's group is used.

### `speedMode` [A3 0.50]
- `speedMode groupName` -> `String` (groupName: Object | Group)
Returns speed mode of the group.

### `unassignTeam` [AL | A3 0.50]
- `unassignTeam vehicleName` -> `Nothing` (vehicleName: Object)
Unassigns the unit (in the case of a vehicle its commander unit) from his team. This is equal to unit assignTeam "MAIN".

### `units` [A3 0.50]
*Also in: Object Detection*
- `units type` -> `Array<Object>` (type: Group | Object | Side)
Returns an array with all the units in the group or unit's group, or all units belonging to a certain side.

**Also in this group:** `allowFleeing` *(see Object Manipulation)*, `combatBehaviour` *(see AI Behaviour)*, `forgetTarget` *(see Unit Control)*, `inAreaArrayIndexes` *(see Triggers)*, `leaveVehicle` *(see Unit Control)*, `onBriefingGroup` *(see Briefing)*, `setCombatBehaviour` *(see AI Behaviour)*


## GUI Control

### `activeTitleEffectParams` [A3 2.10]
- `activeTitleEffectParams layer` -> `Array` (layer: Number)
Returns type, effect, speed and map visibility of the given active title effect (see allActiveTitleEffects)

### `allActiveTitleEffects` [A3 1.98]
- `allActiveTitleEffects` -> `Array<Number>`
Returns a list of all layers that have currently active title effect. Numbers equal to or greater than 0 represent cut layers, where as -1 represents title layer (see Title Effect Type). Named layers are represented by their respective index. NOTE: Effects created with titleText, titleRsc and titleObj commands do not have a numbered layer, so they are represented as -1 layer in the result. Effects created with cutText, cutRsc and cutObj are created either on layer 0, if no layer is specified, or on the given layer, if the layer index is specified, so they are represented by the layer index.

### `allControls` [A3 1.38]
- `allControls display` -> `Array<Control>` (display: Display)
- `allControls controlsGroup` -> `Array<Control>` (controlsGroup: Control) [since arma3 2.04]
Returns a list of all controls in the provided display or controls group, including "sub"-controls from other CT_CONTROLS_GROUPs.

### `allCutLayers` [A3 1.58]
- `allCutLayers` -> `Array<String>`
Returns all named layers used by cutRsc, cutText, cutObj or cutFadeOut. The layer normally would be added on the first use of any of the aforementioned commands, however if a layer needs to be reserved it could be done like so: `private _layerNum = "TAG_myLayerName" cutFadeOut 0;`

### `allDisplays` [A3 1.38]
- `allDisplays` -> `Array<Display>`
Returns a list of all opened GUI displays. NOTE: Other displays could be accessed via uiNamespace variable which is updated every time a display is opened or closed. For example, to access IGUI displays: `private _iguiDisplays = uiNamespace getVariable ["IGUI_displays", []];` Other display variables: - `"3DENDisplaysTemp_displays"` - `"3DENDisplays_displays"` - `"BootcampDisplays_displays"` - `"BootcampTitles_displays"` - `"CuratorDisplays_displays"` - `"CuratorTitles_displays"` - `"GUI_displays"` - `"IGUI_displays"` - `"KartDisplays_displays"` - `"Loading_displays"`

### `buttonAction` [AL | A3 0.50]
- `buttonAction idc` -> `String` (idc: Number)
- `buttonAction control` -> `String` (control: Control)
Returns the action assigned to a control of the currently active user dialog. Can be used for buttons and active texts. Read Arma: GUI Configuration for more information about user dialogs and controls.

### `buttonSetAction` [AL EL | A3 0.50 | DEPRECATED -> ctrlAddEventHandler]
- `buttonSetAction [idc, action]` -> `Nothing` (idc: Number, action: String)
- `control buttonSetAction action` -> `Nothing` (control: Control, action: String)
CAUTION: This information is **obsolete**. Reason: Use ctrlAddEventHandler instead. Set the action of a control of the currently active user dialog. The script statement is executed on button release and `_this` is available, but contains ""; See Arma: GUI Configuration for more information about user dialogs. Works with: - CT_BUTTON - CT_XBUTTON - CT_ACTIVETEXT - CT_SHORTCUTBUTTON

### `cbChecked` [A3 1.12]
- `cbChecked control` -> `Boolean` (control: Control)
Returns the current state of a CT_CHECKBOX control.

### `cbSetChecked` [A3 1.12]
- `control cbSetChecked state` -> `Nothing` (control: Control, state: Boolean)
Sets the current state of a CT_CHECKBOX control. Use `"CheckedChanged"` control event handler with it.

### `closeDialog` [AL EL | A3 0.50]
- `closeDialog exitcode` -> `Nothing` (exitcode: Number)
Closes the currently active dialog with exit code. It does not instantly close the dialog but does it on next simulation cycle. Most common exit codes are: `#define IDC_OK 1 // emulate "OK" button #define IDC_CANCEL 2 // emulate "Canc...`

### `closeDisplay` [A3 0.50]
- `display closeDisplay exitCode` -> `Nothing` (display: Display, exitCode: Number)
Closes given display with exit code. It does not instantly close the display but does it on next simulation cycle. Most common exit codes are: `#define IDC_OK 1 // emulate "OK" button #define IDC_CANCEL 2 // emulate "Canc...` IMPORTANT: Sometimes when one display is opened on top of another display the previous display may not close properly; some display EHs such as "onUnload" may never fire. Use this command to manually handle such displays.

### `controlNull` [A3 0.50]
- `controlNull` -> `Control`
A non-existing Control. To compare non-existent objects use isNull or isEqualTo (see examples).

### `controlsGroupCtrl` [A3 1.42]
- `ctrlgrp controlsGroupCtrl idc` -> `Control` (ctrlgrp: Control, idc: Number)
Returns a child control with specified idc from a controls group

### `createDialog` [EL | A3 0.50]
- `createDialog dialogName` -> `Boolean` (dialogName: String)
- `createDialog [dialogName, forceOnTop]` -> `Display` (dialogName: String, forceOnTop?: Boolean=false) [since arma3 2.08]
Creates a dialog which is defined either in the mission's description.ext, in the campaign's description.ext or in the global resource.cpp. The given name has to be the class name used in one of these files. If another dialog is already opened, the desired dialog is created as a child dialog of the one already opened. NOTE: By default, displays created with createDisplay are rendered on top of dialogs created with createDialog. If *forceOnTop* is set to true, the dialog will be rendered on top of displays.

### `createDisplay` [A3 0.50]
- `parent createDisplay resourceName` -> `Display | Nothing` (parent: Display, resourceName: String)
Creates child display of given display and loads from "resourceName". The notable difference between createDisplay and createDialog is that with createDisplay the player would be able to move around while the display is shown. Displays created with createDisplay or createDialog will take control of the mouse pointer and will close when user presses <kbd>Esc</kbd>. NOTE: **Arma 3:** Since Arma 3 v1.50 createDisplay returns Display and will first look in description.ext for resourceName config, if not found, it will then look in main config. NOTE: If an *overlay* is needed instead, use cutRsc.

### `createGearDialog` [A3 0.50]
- `createGearDialog [unit, resource]` -> `Nothing` (unit: Object, resource?: String)
Opens gear dialog for given unit. NOTE: action command can also be used: `player action ["Gear", player];`

### `createMissionDisplay` [A3 0.50]
- `display createMissionDisplay missionRootDirectoryString` -> `Display` (display: Display, missionRootDirectoryString: String)
- `display createMissionDisplay [missionRootDirectoryString, cfgMissionsClass]` -> `Display` (display: Display, missionRootDirectoryString: String, cfgMissionsClass: String)
Create single missions display as a child of given display. The mission dialog will be set to the directory given as an argument "root".

### `createMPCampaignDisplay` [AL EL | A3 1.62]
- `display createMPCampaignDisplay class` -> `Nothing` (display: Display, class: String)
Create a MP campaign display. The class name must be a mission collection declared in the configs; for example, `configFile >> "CfgMissions" >> "MPMissions" >> "Apex"` If the class does not exist or is not a mission collection, the display will be created empty.

### `ctrlActivate` [A3 0.50]
- `ctrlActivate control` -> `Nothing` (control: Control)
- `control ctrlActivate full` -> `Nothing` (control: Control, full: Boolean) [since arma3 2.18]
Launches action attached to given (button based) control. Command ignores control disabled state. (Example 2). Main syntax command only triggers engine-based actions (cancel or ok codes) and will not trigger button related User Interface Event Handlers or buttonAction, use the alternative syntax for this. "ButtonClick" UI event handler will also be triggered with the alternative syntax. Use isUIContext to distinguish between scripted activation and user activation.

### `ctrlAt` [A3 2.12]
- `display ctrlAt [x, y]` -> `Control` (display: Display, x: Number, y: Number)
Returns the control at the specified coordinates.

### `ctrlAutoScrollDelay` [A3 0.50]
*Also in: GUI Control - ListBox, GUI Control - ListNBox*
- `ctrlAutoScrollDelay control` -> `Number` (control: Control)
Returns number of seconds auto-scroll will wait before scroll and/or rewind. -2 if scrollbar not present. Autorscroll is available for CT_LISTBOX and CT_CONTROLS_GROUP types of controls only. Autoscroll will wait ctrlAutoScrollDelay seconds (must be > 0) and then will scroll the scroll bar down to the bottom. ctrlAutoScrollSpeed defines the speed with which scrollbar is scrolled. If ctrlAutoScrollRewind is true, the control will fade out, immediately rewind to the top, then fade in, wait ctrlAutoScrollDelay seconds and then repeat the scrolling in a loop. If user focuses on the control, autoscrolling is interrupted.

### `ctrlAutoScrollRewind` [A3 0.50]
*Also in: GUI Control - ListBox, GUI Control - ListNBox*
- `ctrlAutoScrollRewind control` -> `Boolean` (control: Control)
Returns true if auto-scroll should move back to start after it reaches the end. Autorscroll is available for CT_LISTBOX and CT_CONTROLS_GROUP types of controls only. Autoscroll will wait ctrlAutoScrollDelay seconds (must be > 0) and then will scroll the scroll bar down to the bottom. ctrlAutoScrollSpeed defines the speed with which scrollbar is scrolled. If ctrlAutoScrollRewind is true, the control will fade out, immediately rewind to the top, then fade in, wait ctrlAutoScrollDelay seconds and then repeat the scrolling in a loop. If user focuses on the control, autoscrolling is interrupted.

### `ctrlAutoScrollSpeed` [A3 0.50]
*Also in: GUI Control - ListBox, GUI Control - ListNBox*
- `ctrlAutoScrollSpeed control` -> `Number` (control: Control)
Returns number of seconds to auto-scroll one line. -1 if auto-scroll is disabled. -2 if scrollbar not present. Autoscroll is available for CT_LISTBOX and CT_CONTROLS_GROUP types of controls only. Autoscroll will wait ctrlAutoScrollDelay seconds (must be > 0) and then will scroll the scroll bar down to the bottom. ctrlAutoScrollSpeed defines the speed with which scrollbar is scrolled. If ctrlAutoScrollRewind is true, the control will fade out, immediately rewind to the top, then fade in, wait ctrlAutoScrollDelay seconds and then repeat the scrolling in a loop. If user focuses on the control, autoscrolling is interrupted.

### `ctrlBackgroundColor` [A3 2.06]
- `ctrlBackgroundColor control` -> `Color` (control: Control)
Returns control's background color.

### `ctrlChecked` [A3 0.50]
- `ctrlChecked control` -> `Boolean` (control: Control)
- `control ctrlChecked index` -> `Boolean` (control: Control, index: Number) [since arma3 1.72]
Returns the current state of given CT_CHECKBOXES control. Since Arma 3 v1.72 it is possible to query multiple checkboxes by providing checkbox index. For more information see CT_CHECKBOXES. NOTE: The `"CheckBoxesSelChanged"` control EH returns the control, index of changed checkbox and its current checked state. The checked state however is not a Boolean but Number 0 or 1. To convert ctrlChecked command output into number as well, use parseNumber command

### `ctrlClassName` [A3 1.26]
- `ctrlClassName control` -> `String` (control: Control)
Returns the class name of a Control as it is defined in config. If you need config class of a game created Display, it is stored on display itself: `_className = findDisplay 12 getVariable ["BIS_fnc_initDisplay_configClass", "...`

### `ctrlCommit` [A3 0.50]
- `control ctrlCommit time` -> `Nothing` (control: Control, time: Number)
Commits control animation to last specified duration. IMPORTANT: The duration of the animation is not guaranteed to be exactly the same as the given time.

### `ctrlCommitted` [A3 0.50]
- `ctrlCommitted controlName` -> `Boolean` (controlName: Control)
Check if the control animation is finished.

### `ctrlCreate` [A3 1.26]
- `display ctrlCreate [class, idc, controlsGroup]` -> `Control` (display: Display, class: String | Config, idc: Number, controlsGroup?: Control=controlNull)
Creates a new control in the given display. The control class could be an existing class from the main config or a custom class defined in the mission config. The main config is searched first, if the class does not exist there, the mission config is searched. Some of the common controls defined in the main config that can be used with this command: NOTE: This list contains controls which are guaranteed to work with this command. However, controls not listed here should work as well - as long as they are properly defined. | Class | Description | Available since | |---|---|---| | RscText | simple text box | | | RscStructuredText | text box which supports structured text | | | RscTextMulti | simple multiline text box | | | RscPicture | simple picture box | | | RscPictureKeepAspect | picture box that doesn't stretch picture | | | RscEdit | input box | | | RscEditMulti | multiline input box | | | RscEditReadOnly | input box with `canModify = false;` | Arma 3 v1.98 | | RscEditMultiReadOnly | multiline input box with `canModify = false;` | Arma 3 v1.98 | | RscTree | tree view control | | | RscTreeMulti | multi-select tree view | Arma 3 v2.02 | | RscTreeSearch | searchable tree view control (see Example 4) | | | RscVideo | picture control with autostart for video texture (see BIS_fnc_playVideo) | | | RscVideoKeepAspect | picture control for video to keep original video aspect ratio | | | RscButtonMenuBIKI | shortcut button with url pointing to "https://community.bistudio.com/wiki/" | Arma 3 v1.98 | | RscControlsGroup | default controls group | | | RscControlsGroupNoScrollbars | controls group without scrollbars | | | RscControlsGroupNoHScrollbars | controls group without horizontal scrollbar | | | RscControlsGroupNoVScrollbars | controls group without vertical scrollbar | | IMPORTANT: If you are creating CT_MAP control dynamically, use ctrlMapSetPosition to update control position instead of ctrlSetPosition.

### `ctrlDelete` [A3 1.26]
- `ctrlDelete control` -> `Boolean` (control: Control)
Deletes given control. The control has to be created either by script with ctrlCreate or to have `deletable` property in config set to 1. Use ctrlShow false and ctrlEnable false to disable controls that cannot be deleted. Returns Boolean indicating whether the deletion was successful. WARNING: Using ctrlDelete in a UI eventhandler called by the to be deleted control will crash the game! This also happens when a controls group is deleted that contains the "calling" control.

### `ctrlEnable` [AL EL | A3 0.50]
- `ctrlEnable [idc, enable]` -> `Nothing` (idc: Number, enable: Boolean)
- `controlName ctrlEnable enable` -> `Nothing` (controlName: Control, enable: Boolean)
Enables or disables a control of the currently active user dialog. Disabled controls cannot be clicked onto. Read Arma: GUI Configuration for more information about user dialogs and controls.

### `ctrlEnabled` [AL | A3 0.50]
- `ctrlEnabled idc` -> `Boolean` (idc: Number)
- `ctrlEnabled controlName` -> `Boolean` (controlName: Control)
Returns if a control on the currently active user dialog is enabled. Disabled controls cannot be focused. Read Arma: GUI Configuration for more information about user dialogs and controls.

### `ctrlFade` [A3 0.50]
- `ctrlFade controlName` -> `Number` (controlName: Control)
Returns the current fade factor of control. NOTE: Despite having `fade = 1;` inside a control's config, this command **will** report a fade of 0. Only the value actually set by ctrlSetFade will be returned by ctrlFade.

### `ctrlFontHeight` [A3 2.02]
- `ctrlFontHeight control` -> `Number` (control: Control)
Returns control's font size, usually `sizeEx` value (see ctrlSetFontHeight).

### `ctrlForegroundColor` [A3 2.06]
- `ctrlForegroundColor control` -> `Color` (control: Control)
Returns control's foreground color.

### `ctrlGetProperty` [AL EL | A3 2.24 | dev]
- `control ctrlGetProperty property` -> `Anything` (control: Control, property: String)
- `control ctrlGetProperty properties` -> `HashMap` (control: Control, properties: Array<String>)
Returns one or multiple given properties of given control.

### `ctrlIDC` [A3 0.50]
- `ctrlIDC control` -> `Number` (control: Control)
Returns control IDC.

### `ctrlIDD` [A3 0.50]
- `ctrlIDD display` -> `Number` (display: Display)
Returns display IDD.

### `ctrlParent` [A3 0.50]
- `ctrlParent control` -> `Display` (control: Control)
Returns the parent Display of the given control. For parent Controls group see ctrlParentControlsGroup.

### `ctrlParentControlsGroup` [A3 1.58]
- `ctrlParentControlsGroup ctrl` -> `Control` (ctrl: Control)
Returns the parent control of a given child control. If the control is not part of a CT_CONTROLS_GROUP control then controlNull is returned. To return parent Display of the control use ctrlParent.

### `ctrlScrollValues` [A3 2.00]
- `ctrlScrollValues control` -> `Array` (control: Control)
Returns scroll values for current scrollbars in range 0...1 (-1 if not applicable) for the following controls: - CT_CONTROLS_TABLE - CT_CONTROLS_GROUP - CT_TREE - CT_LISTBOX - CT_COMBO - CT_XCOMBO - CT_LISTNBOX - CT_LISTNBOX_CHECKABLE

### `ctrlSetActiveColor` [A3 0.50]
- `control ctrlSetActiveColor color` -> `Nothing` (control: Control, color: Color)
Sets text color of given control when it is selected.

### `ctrlSetAngle` [AL EL | A3 1.62]
- `control ctrlSetAngle [angle, centerX, centerY, now]` -> `Nothing` (control: Control, angle: Number, centerX: Number, centerY: Number, now?: Boolean=true)
Sets the rotation of a control set as `ST_PICTURE`. Rotation will be done within the control boundaries, so if the X and Y are given off center, the picture may get clipped by the control boundaries. Only requires ctrlCommit when fourth parameter is set to false. Procedural textures filled controls do not rotate. Supported control types: - CT_STATIC - Arma 3 v2.10 CT_ACTIVETEXT IMPORTANT: Images that touch borders may "bleed" during rotation transformation, to avoid this, make sure the image has a 1px transparent padding.

### `ctrlSetAutoScrollDelay` [A3 0.50]
- `control ctrlSetAutoScrollDelay delay` -> `Nothing` (control: Control, delay: Number)
Sets number of second before auto-scroll starts/rewinds. Setter for ctrlAutoScrollDelay. Autorscroll is available for CT_LISTBOX and CT_CONTROLS_GROUP types of controls only. Autoscroll will wait ctrlAutoScrollDelay seconds (must be > 0) and then will scroll the scroll bar down to the bottom. ctrlAutoScrollSpeed defines the speed with which scrollbar is scrolled. If ctrlAutoScrollRewind is true, the control will fade out, immediately rewind to the top, then fade in, wait ctrlAutoScrollDelay seconds and then repeat the scrolling in a loop. If user focuses on the control, autoscrolling is interrupted.

### `ctrlSetAutoScrollRewind` [A3 0.50]
- `control ctrlSetAutoScrollRewind set` -> `Nothing` (control: Control, set: Boolean)
Defines if scroll should rewind when auto-scroll reach end. Setter for ctrlAutoScrollRewind. Autorscroll is available for CT_LISTBOX and CT_CONTROLS_GROUP types of controls only. Autoscroll will wait ctrlAutoScrollDelay seconds (must be > 0) and then will scroll the scroll bar down to the bottom. ctrlAutoScrollSpeed defines the speed with which scrollbar is scrolled. If ctrlAutoScrollRewind is true, the control will fade out, immediately rewind to the top, then fade in, wait ctrlAutoScrollDelay seconds and then repeat the scrolling in a loop. If user focuses on the control, autoscrolling is interrupted.

### `ctrlSetAutoScrollSpeed` [A3 0.50]
- `control ctrlSetAutoScrollSpeed speed` -> `Nothing` (control: Control, speed: Number)
Sets number of second required to scroll to next line. If speed < 0, auto-scroll is disabled. Setter for ctrlAutoScrollSpeed. Autorscroll is available for CT_LISTBOX and CT_CONTROLS_GROUP types of controls only. Autoscroll will wait ctrlAutoScrollDelay seconds (must be > 0) and then will scroll the scroll bar down to the bottom. ctrlAutoScrollSpeed defines the speed with which scrollbar is scrolled. If ctrlAutoScrollRewind is true, the control will fade out, immediately rewind to the top, then fade in, wait ctrlAutoScrollDelay seconds and then repeat the scrolling in a loop. If user focuses on the control, autoscrolling is interrupted.

### `ctrlSetBackgroundColor` [A3 0.50]
- `control ctrlSetBackgroundColor color` -> `Nothing` (control: Control, color: Color)
Sets background color of given control. Only affects: - CT_COMBO - CT_STATIC - CT_STRUCTURED_TEXT - CT_MAP - CT_MAP_MAIN - Arma 3 v2.02 CT_BUTTON - Arma 3 v2.02 CT_SHORTCUTBUTTON - Arma 3 v2.02 CT_ACTIVETEXT

### `ctrlSetChecked` [A3 0.50]
- `control ctrlSetChecked checked` -> `Nothing` (control: Control, checked: Boolean)
- `control ctrlSetChecked [index, checked]` -> `Nothing` (control: Control, index: Number, checked: Boolean) [since arma3 1.72]
Sets checked state of a CT_CHECKBOXES control.

### `ctrlSetDisabledColor` [A3 1.00]
- `ctrl ctrlSetDisabledColor color` -> `Nothing` (ctrl: Control, color: Color)
Sets the colorDisabled attribute of a control.

### `ctrlSetFade` [A3 0.50]
- `controlName ctrlSetFade fade` -> `Nothing` (controlName: Control, fade: Number)
Sets wanted transparency for control animation. Requires ctrlCommit to commit changes. To hide or show a control instantly, use ctrlShow. NOTE: If there are multiple (interactable) controls on top of each other but the top-most control is faded using `ctrlSetFade 1`, this control will interfere with other controls that were defined earlier and in the exact same position. To counter that, the faded control **must** be disabled with ctrlEnable.

### `ctrlSetFocus` [A3 0.50]
- `ctrlSetFocus control` -> `Nothing` (control: Control)
Sets the input focus on given control. IMPORTANT: - ctrlSetFocus seems to only work on controls that accept any input from keyboard or mouse. - if ctrlSetFocus is used on a CT_CONTROLS_GROUP that contains an interactable control, that control will automatically be active. - if ctrlSetFocus is used on a CT_CONTROLS_GROUP in which there are no interactable controls, then ctrlSetFocus will do nothing.

### `ctrlSetFont` [A3 0.50]
- `control ctrlSetFont fontName` -> `Nothing` (control: Control, fontName: String)
Sets the font for given control (see available fonts)

### `ctrlSetFontHeightSecondary` [EL | A3 1.62]
- `ctrl ctrlSetFontHeightSecondary value` -> `Nothing` (ctrl: Control, value: Number)
Sets the font size of the secondary text of given control.

### `ctrlSetFontSecondary` [EL | A3 1.62]
- `ctrl ctrlSetFontSecondary fontClass` -> `Nothing` (ctrl: Control, fontClass: String)
Sets the font size of the secondary text of given control.

### `ctrlSetForegroundColor` [A3 0.50]
- `control ctrlSetForegroundColor color` -> `Nothing` (control: Control, color: Color)
Sets foreground color of the given control. NOTE: Also try ctrlSetTextColor, if this command doesn't have the desired effect.

### `ctrlSetProperty` [AL EL | A3 2.24 | dev]
- `control ctrlSetProperty property` -> `Nothing` (control: Control, property: Array)
- `control ctrlSetProperty properties` -> `Nothing` (control: Control, properties: HashMap)
Sets one or multiple given properties of given control.

### `ctrlSetScrollValues` [A3 2.00]
- `control ctrlSetScrollValues [vScrollValue, hScrollValue]` -> `Nothing` (control: Control, vScrollValue: Number, hScrollValue: Number)
Sets scroll values for current scrollbars in range 0..1 for the following controls: - CT_CONTROLS_TABLE - CT_CONTROLS_GROUP - CT_TREE - CT_LISTBOX - CT_COMBO - CT_XCOMBO - CT_LISTNBOX - CT_LISTNBOX_CHECKABLE

### `ctrlSetShadow` [A3 2.10]
- `control ctrlSetShadow shadow` -> `Nothing` (control: Control, shadow: Number)
Sets 'shadow' property of the control: - 0 - no shadow - 1 - shadow - 2 - outline

### `ctrlSetStructuredText` [A3 0.50]
*Also in: Structured Text*
- `control ctrlSetStructuredText structuredText` -> `Nothing` (control: Control, structuredText: Structured Text)
Set the Structured Text which will be displayed in structured text control.

### `ctrlSetText` [AL EL | A3 0.50]
- `ctrlSetText [idc, text]` -> `Nothing` (idc: Number, text: String)
- `control ctrlSetText text` -> `Nothing` (control: Control, text: String)
Sets the text of a control of the currently active user dialog or display. This command can be used for static texts, buttons, edit lines and active texts as well as for images, where you can use it to set the image path. Read Arma: GUI Configuration for more information about user dialogs and controls. Use endl to insert line breaks. Since Arma 3 v2.06 supported control types are: - CT_STATIC - CT_EDIT - CT_XKEYDESC - CT_XBUTTON - CT_SHORTCUTBUTTON - CT_STRUCTURED_TEXT - CT_BUTTON - CT_ACTIVETEXT Since Arma 3 v2.22 CT_PROGRESS is also supported.

### `ctrlSetTextColor` [A3 0.50]
- `control ctrlSetTextColor color` -> `Nothing` (control: Control, color: Color)
Sets text color of given control. As of Arma 3 v1.40 this command can also be used to change fill-color of a CT_PROGRESS control. NOTE: Also try ctrlSetForegroundColor, if this command doesn't have the desired effect.

### `ctrlSetTextColorSecondary` [A3 0.50]
- `control ctrlSetTextColorSecondary color` -> `Nothing` (control: Control, color: Color)
Sets the secondary text color of a text control.

### `ctrlSetTextSecondary` [A3 0.50]
- `control ctrlSetTextSecondary text` -> `Nothing` (control: Control, text: String)
Sets the secondary text of a text control.

### `ctrlSetTextSelection` [A3 2.00]
- `control ctrlSetTextSelection [start, length]` -> `Nothing` (control: Control, start: Number, length: Number)
Selects `length` characters of edit control from the `start` position and places cursor at the end of selection. NOTE: To only move the cursor, set *length* to 0. To select text from right to left, use negative *length* (See ctrlTextSelection for more info)

### `ctrlSetTooltip` [A3 0.50]
- `control ctrlSetTooltip text` -> `Nothing` (control: Control, text: String)
Sets tooltip text of given control. NOTE: If control supports URL property, like `RscActiveText` for example, and the URL is set, tooltip text displayed on mouse over will be appended with URL text.

### `ctrlSetTooltipColorBox` [A3 0.50]
- `control ctrlSetTooltipColorBox color` -> `Nothing` (control: Control, color: Color)
Sets tooltip border color of given control.

### `ctrlSetTooltipColorShade` [A3 0.50]
- `control ctrlSetTooltipColorShade color` -> `Nothing` (control: Control, color: Color)
Sets tooltip background color of given control.

### `ctrlSetTooltipColorText` [A3 0.50]
- `display ctrlSetTooltipColorText color` -> `Nothing` (display: Control, color: Color)
Sets tooltip text color of given control.

### `ctrlSetTooltipMaxWidth` [A3 2.06]
- `ctrl ctrlSetTooltipMaxWidth width` -> `Number` (ctrl: Control, width: Number)
Set maximum width of a control's tooltip.

### `ctrlSetURL` [A3 2.02]
- `control ctrlSetURL URL` -> `Nothing` (control: Control, URL: String)
Sets URL property of the given control subject to `allowedHTMLLoadURIs[]` whitelisting in CfgCommands config. Supported controls are: - `CT_BUTTON` - `CT_SHORTCUTBUTTON` - `CT_ACTIVETEXT`

### `ctrlSetURLOverlayMode` [A3 2.10]
- `control ctrlSetURLOverlayMode mode` -> `Nothing` (control: Control, mode: Number)
Sets how to handle opening of URL, default browser or Steam overlay. Possible values: - 0 - default browser - 1 - Steam overlay if enabled, otherwise default browser - 2 - Steam overlay, shows error message box if disabled (the box has a button to continue with default browser) NOTE: Toggling Steam overlay in Steam options will require game restart for the changes to take effect.

### `ctrlShadow` [A3 2.10]
- `ctrlShadow control` -> `Number` (control: Control)
Returns 'shadow' property of the control (see ctrlSetShadow).

### `ctrlShow` [AL EL | A3 0.50]
- `ctrlShow [idc, show]` -> `Nothing` (idc: Number, show: Boolean)
- `control ctrlShow show` -> `Nothing` (control: Control, show: Boolean)
Shows or hides a control, or group of controls together with all the controls inside that group of controls. Read Arma: GUI Configuration for more information about user dialogs and controls. NOTE: Using ctrlShow on a controls group will show or hide all controls within the controls group (including controls that are placed in nested controls groups).

### `ctrlShown` [A3 0.50]
- `ctrlShown controlName` -> `Boolean` (controlName: Control)
Returns whether given control is shown.

### `ctrlStyle` [AL | A3 2.02]
- `ctrlStyle control` -> `Number` (control: Control)
Returns the provided control's style. See Arma: GUI Configuration - Control Styles.

### `ctrlText` [A3 0.50]
- `ctrlText idc` -> `String` (idc: Number)
- `ctrlText controlName` -> `String` (controlName: Control)
Returns the text of a control of the currently active user dialog. This command can be used on static texts, buttons, edit lines and active texts as well as for images, where it returns the image path. Does not work on HTML control and returns empty string "". Since Arma 3 v2.05 supported control types are: * CT_STATIC - CT_EDIT - CT_XKEYDESC - CT_XBUTTON - CT_SHORTCUTBUTTON - CT_STRUCTURED_TEXT - CT_BUTTON - CT_ACTIVETEXT Since Arma 3 v2.20 CT_PROGRESS is also supported.

### `ctrlTextColor` [A3 2.02]
- `ctrlTextColor control` -> `Color` (control: Control)
Returns control's text color

### `ctrlTextHeight` [A3 0.50]
- `ctrlTextHeight control` -> `Number` (control: Control)
Returns the text control's height. Supported control types: - CT_STATIC - CT_STRUCTURED_TEXT - CT_EDIT - Arma 3 v2.06 CT_XKEYDESC - Arma 3 v2.06 CT_XBUTTON - Arma 3 v2.06 CT_SHORTCUTBUTTON - Arma 3 v2.06 CT_BUTTON - Arma 3 v2.06 CT_ACTIVETEXT

### `ctrlTextSecondary` [A3 0.50]
- `ctrlTextSecondary control` -> `String` (control: Control)
Returns the secondary text of a text control.

### `ctrlTextSelection` [A3 2.00]
- `ctrlTextSelection control` -> `Array` (control: Control)
Returns edit control text selection in format [start, length, selectedText]. NOTE: *length* can be negative if text selection is made from right to left. Use abs with *length* or count with `selectedText` if string length is required. *start* always indicates at what position in text the selection is started. The cursor position will always be at the end of the selection. So if selection is made from right to left the cursor position will be at the left end of the selection. In order to find cursor position add *start* and *length* together (see Example 3).

### `ctrlTextWidth` [A3 1.78]
- `ctrlTextWidth control` -> `Number` (control: Control)
Returns the width of the control text including left and right margins (0.008 each). Supported control types are: - CT_STATIC 0 - CT_EDIT 2 - CT_STRUCTURED_TEXT 13 - Arma 3 v2.06 CT_XKEYDESC 40 - Arma 3 v2.06 CT_XBUTTON 41 - Arma 3 v2.06 CT_SHORTCUTBUTTON 16 - Arma 3 v2.06 CT_BUTTON 1 - Arma 3 v2.06 CT_ACTIVETEXT 11 NOTE: For control-independent text width estimate see getTextWidth.

### `ctrlTooltip` [A3 2.02]
- `ctrlTooltip control` -> `String` (control: Control)
Returns the tooltip property of a button control. Getter for ctrlSetTooltip.

### `ctrlType` [A3 0.50]
- `ctrlType control` -> `Number` (control: Control)
Returns number representing the type of control, which is also defined by *type* property in config. For more information see Arma: GUI Configuration

### `ctrlURL` [A3 2.02]
- `ctrlURL control` -> `String` (control: Control)
Returns the URL property of a button control. Getter for ctrlSetURL.

### `ctrlURLOverlayMode` [A3 2.10]
- `ctrlURLOverlayMode control` -> `Number` (control: Control)
Returns the URL overlay mode 0, 1, 2 (see ctrlSetURLOverlayMode) or -1 if something went wrong.

### `ctrlVisible` [AL | A3 0.50]
- `ctrlVisible idc` -> `Boolean` (idc: Number)
Returns if a control of the currently active user dialog is shown or not. Read Arma: GUI Configuration for more information about user dialogs and controls.

### `ctrlWebBrowserAction` [AL EL | A3 2.20]
- `control ctrlWebBrowserAction [Action, ...]` -> `Nothing` (control: Control, Action: String)
Executes an action on a WebBrowser control. The type of parameters depends on the action type. Possible Actions are: | Action | Parameter | Result | Description | |---|---|---|---| | OpenDevConsole | None | Nothing | Opens a Chrome Developer console for this browser, in a external window. (Only available if -debug start parameter is set) | | ExecJS | String | Nothing | Executes Javascript code inside the currently loaded page. | | JSDialogResponse | Boolean | Nothing | Respond to a Javascript alert() or confirm(), after triggered by "JSDialog" Eventhandler | | OpenDataAsURL | String | Nothing | Displays provided data in browser. This can be used to load HTML from a file and display it in the Browser window. | | LoadFile | String | Nothing | Loads file into browser (Equivalent to ["OpenDataAsURL", loadFile "filePathHere"])<br>_ctrl ctrlWebBrowserAction ["LoadFile", "z\mod\file.html"] is equivalent to _ctrl ctrlSetURL "file://z/mod/file.html" | | ToBase64 | String | String | Encodes the input string into Base64 (This also works with controlNull) | | FromBase64 | String | String | Decodes the input Base64 string (This also works with controlNull) | | Deflate | String | String | Compresses the input and returns a Base64 Deflate compressed output with ZLib header (This also works with controlNull) | | Inflate | String | String | Takes Base64 encoded, Deflate compressed input data and returns the decompressed output (This also works with controlNull). Output is limited to 1Megabyte. Equivalent Javascript code:<br>is https://gist.github.com/asidko/9c7064027039411a11323eaf7d8ea2a4#file-gzip-js-L12 but replace 'gzip' with 'deflate' | | StopBrowser | | Nothing | Freezes the currently displayed image (the same image will keep being displayed). Closes the browser and free's all resources of it. This is useful if the Browser is only used to generate a static element and it doesn't need to keep updating it. It saves CPU and Memory resources. | | ResumeBrowser | | Nothing | Unfreezes the browser, and loads the currently set URL (Either that was set before StopBrowser, or which has been set while the browser was paused). Note that when unfreezing, the browser may show one or two black frames while the page is loading. For seemless transition from Paused/Resumed state, you can use a ui2texture and not send any displayUpdate's to it until you consider the resumed browser to be ready. | | SetBrowserInternalSize Arma 3 v2.24 | Scalar, Scalar (width, height) | Nothing | Sets the browsers internal render size. Any display will scale the texture up/down as needed. | | SetControlReference | Control | Nothing | This has moved to ctrlProperty command. You cannot use this version here. |

### `cutFadeOut` [A3 0.50]
- `layer cutFadeOut duration` -> `Nothing` (layer: Number, duration: Number)
- `layerName cutFadeOut duration` -> `Number` (layerName: String, duration: Number) [since arma3 1.58]
Terminates the effect in the given layer by fading it out according to the given duration. If named layer is used and it doesn't exist, it will be allocated. For title layer see titleFadeOut. NOTE: **Arma 3:** For greater efficiency and ease of moddability, it is recommended to use named layers.

### `cutObj` [EL | A3 0.50]
- `cutObj [class, type, speed, showInMap, drawOverHUD]` -> `Nothing` (class: String, type: String, speed?: Number=-1, showInMap?: Boolean=true, drawOverHUD?: Boolean=true)
- `layer cutObj [class, type, speed, showInMap, drawOverHUD]` -> `Nothing` (layer: Number, class: String, type: String, speed?: Number=-1, showInMap?: Boolean=true, drawOverHUD?: Boolean=true)
- `layerName cutObj [class, type, speed, showInMap, drawOverHUD]` -> `Number` (layerName: String, class: String, type: String, speed?: Number=-1, showInMap?: Boolean=true, drawOverHUD?: Boolean=true) [since arma3 1.58]
Displays an object defined in the global config in `CfgTitles`. NOTE: **Arma 3:** For greater efficiency and ease of modability, it is recommended to use named layers with Syntax 3.

### `cutRsc` [EL | A3 0.50]
- `cutRsc [class, effect, speed, showInMap, drawOverHUD]` -> `Nothing` (class: String, effect: String, speed?: Number=-1, showInMap?: Boolean=true, drawOverHUD?: Boolean=true)
- `layer cutRsc [class, effect, speed, showInMap, drawOverHUD]` -> `Nothing | Number` (layer: Number | String, class: String, effect: String, speed?: Number=-1, showInMap?: Boolean=true, drawOverHUD?: Boolean=true)
Display a resource defined in RscTitles of the mission's Description.ext, the campaign's description.ext or the global config. NOTE: **Arma 3:** For greater efficiency and ease of modability, it is recommended to use named layers available with String and Syntax 2. IMPORTANT: To avoid conflicts with existing layers it is recommended to register a layer with BIS_fnc_rscLayer and to start the name with a TAG: `("TAG_myLayer" call BIS_fnc_rscLayer) cutRsc ["myRsc", "PLAIN"]; "TAG_myLayer...`

### `cutText` [EL | A3 0.50]
- `cutText [text, type, speed, showInMap, isStructuredText, drawOverHUD]` -> `Nothing` (text: String, type: String, speed?: Number=1, showInMap?: Boolean=true, isStructuredText?: Boolean=false, drawOverHUD?: Boolean=true)
- `layer cutText [text, type, speed, showInMap, isStructuredText, drawOverHUD]` -> `Nothing | Number` (layer: Number | String, text: String, type: String, speed?: Number=-1, showInMap?: Boolean=true, isStructuredText?: Boolean=false, drawOverHUD?: Boolean=true) [since arma3 1.58]
Displays a text message in the center of the screen. The text can be displayed on multiple lines by using "\n" new line characters: `cutText ["line1\nline2\nline3", "PLAIN"];` NOTE: **Arma 3:** For greater efficiency and ease of modability it is recommended to use named layers through the alternative syntax.

### `dialog` [A3 0.50]
- `dialog` -> `Boolean`
Tests whether any user dialog is open.

### `displayChild` [A3 2.06]
- `displayChild display` -> `Display` (display: Display)
Returns child display of the given display.

### `displayCtrl` [A3 0.50]
- `display displayCtrl idc` -> `Control` (display: Display, idc: Number)
- `displayCtrl idc` -> `Control` (idc: Number) [since arma3 2.06]
Return child control with specified idc.

### `displayNull` [A3 0.50]
*Also in: Variables*
- `displayNull` -> `Display`
A non-existing Display. To compare non-existent displays use isNull or isEqualTo: `displayNull == displayNull; // false isNull displayNull; // true displayNull ...`

### `displayParent` [A3 1.58]
- `displayParent display` -> `Display` (display: Display)
Returns parent display of the given display.

### `displayUniqueName` [A3 2.12]
- `displayUniqueName display` -> `String` (display: Display)
Get the provided display's UI On Texture unique name. NOTE: See findDisplay to get a Display by its unique name.

### `displayUpdate` [A3 2.12]
- `displayUpdate display` -> `Nothing` (display: Display)
Set the provided display to update its UI On Texture render.

### `findDisplay` [A3 0.50]
- `findDisplay idd` -> `Display` (idd: Number)
- `findDisplay displayName` -> `Display` (displayName: String) [since arma3 2.12]
Finds a display by its IDD which can either be defined in missionConfigFile (description.ext) or configFile (config.cpp) or by its UI On Texture's unique name (see displayUniqueName). If the specified display cannot be found, displayNull is returned. IMPORTANT: Dedicated servers and headless clients do not have a primary display (e.g `findDisplay 46` will return displayNull). Detect both with the hasInterface command. NOTE: For a list of (almost) all Arma 3's IDDs, see Arma 3: IDD List.

### `focusedCtrl` [A3 2.04]
- `focusedCtrl display` -> `Control` (display: Display)
Returns display's focused control.

### `getTextWidth` [A3 1.98]
*Also in: Strings*
- `text getTextWidth [font, size]` -> `Number` (text: String, font?: String="" (system font), size?: Number=-1 (system font size))
Returns estimated width of the text based on font type and size. Similar to ctrlTextWidth but does not require a control and can be used to estimate text width for any control including buttons. Result does not include left and right margins (hardcoded at 0.008 each). NOTE: This command always uses unicode (see also forceUnicode).

### `getUserMFDText` [A3 1.78]
- `getUserMFDText vehicle` -> `Array<String>` (vehicle: Object)
Returns array of user text variables used in MFD.

### `htmlLoad` [A3 0.50]
- `control htmlLoad filename` -> `Nothing` (control: Control, filename: String)
Load HTML from file or URI using given control. File path is relative to current mission dir or an absolute path (with drive letter etc.). The command is subject to restrictions, imposed by CfgCommands class. NOTE: **Arma 3:** Since Arma 3 v2.10 the 'title' attribute is supported within <img> and <a> html tags IMPORTANT: For unknown reasons, URL's length is limited to 255 characters.

### `isSteamOverlayEnabled` [A3 2.10]
- `isSteamOverlayEnabled` -> `Boolean`
Returns true if Steam overlay is enabled, otherwise false.

### `isUIContext` [A3 1.76]
*Also in: Program Flow*
- `isUIContext` -> `Boolean`
Returns true if the script originated from some UI control event, for example from "onButtonDown" EH. Exists within parent scope and immediate child scopes.

### `lbTooltip` [A3 2.06]
- `lbTooltip [idc, index]` -> `String` (idc: Number, index: Number)
- `control lbTooltip index` -> `String` (control: Control, index: Number)
Returns tooltip for ListBox, ComboBox and Toolbox

### `preloadTitleObj` [A3 0.50]
- `preloadTitleObj [name, type, speed, showInMap]` -> `Boolean` (name: String, type: String, speed?: Number=-1, showInMap?: Boolean=true)
Preloads data for the given resource object.

### `preloadTitleRsc` [A3 0.50]
- `preloadTitleRsc [name, type, speed, showInMap]` -> `Boolean` (name: String, type: String, speed?: Number, showInMap?: Boolean)
Resource title - preload data. The resource can be defined in the Description.ext file.

### `progressPosition` [A3 0.50]
- `progressPosition control` -> `Number` (control: Control)
Returns the current position in the progress bar.

### `progressSetPosition` [A3 0.50]
- `control progressSetPosition progress` -> `Nothing` (control: Control, progress: Number)
Sets progress position of a progress bar.

### `setUserMFDText` [A3 1.78]
- `vehicle setUserMFDText [index, value]` -> `Nothing` (vehicle: Object, index: Number, value: String)
Stored user text value in MFD, limit is 50, user0...user49

### `sliderPosition` [A3 0.50]
- `sliderPosition idc` -> `Number` (idc: Number)
- `sliderPosition control` -> `Number` (control: Control)
Returns current thumb position of CT_SLIDER or CT_XSLIDER with given idc of topmost user dialog.

### `sliderRange` [A3 0.50]
- `sliderRange idc` -> `Array` (idc: Number)
- `sliderRange control` -> `Array` (control: Control)
Returns limits of CT_SLIDER or CT_XSLIDER.

### `sliderSetPosition` [A3 0.50]
- `sliderSetPosition [idc, pos]` -> `Nothing` (idc: Number, pos: Number)
- `control sliderSetPosition pos` -> `Nothing` (control: Control, pos: Number)
Sets current thumb position of CT_SLIDER or CT_XSLIDER.

### `sliderSetRange` [A3 0.50]
- `sliderSetRange [idc, min, max]` -> `Nothing` (idc: Number, min: Number, max: Number)
- `control sliderSetRange [min, max]` -> `Nothing` (control: Control, min: Number, max: Number)
Sets limits of CT_SLIDER or CT_XSLIDER.

### `sliderSetSpeed` [A3 0.50]
- `sliderSetSpeed [idc, line, page, step]` -> `Nothing` (idc: Number, line: Number, page: Number, step?: Number=0)
- `control sliderSetSpeed [line, page, step]` -> `Nothing` (control: Control, line: Number, page: Number, step?: Number=0)
Sets slider line step and page step delta amount as well as optional step amount of CT_SLIDER or CT_XSLIDER with given idc of topmost user dialog. - Click to arrow - move by line - Click to scale outside thumb - move by page. NOTE: CT_XSLIDER does not use the *page* parameter, it acts as scrollbar when clicked on the bar. It also can only be horizontal.

### `sliderSpeed` [A3 0.50]
- `sliderSpeed idc` -> `Array` (idc: Number)
- `sliderSpeed control` -> `Array` (control: Control)
Returns slider step value for line and page movement of CT_SLIDER or CT_XSLIDER.

### `titleCut` [A3 0.50 | DEPRECATED -> cutText]
- `titleCut [text, type, speed]` -> `Nothing` (text: String, type: String, speed?: Number=1)
Displays text on screen. CAUTION: This information is **obsolete**. Reason: cutText should be used instead.

### `titleFadeOut` [A3 0.50]
- `titleFadeOut duration` -> `Nothing` (duration: Number)
Terminate the title effect and set duration of the fade out phase to the given time. Same as cutFadeOut but for the title layer.

### `titleObj` [A3 0.50]
- `titleObj [class, type, speed, showInMap]` -> `Nothing` (class: String, type: String, speed?: Number=-1, showInMap?: Boolean=true)
Shows object defined in global config in CfgTitles

### `titleRsc` [EL | A3 0.50]
- `titleRsc [text, type, speed, showInMap]` -> `Nothing` (text: String, type: String, speed?: Number=-1, showInMap?: Boolean=true)
Displays a resource defined in RscTitles. Also see cutRsc, with these two commands you can show two different resources at once. NOTE: **Arma 3:** Arma 3 v1.58 Multiple layers and map overlays are possible with cutRsc which provides more options and handles layers better.

### `titleText` [EL | A3 0.50]
- `titleText [text, type, speed, showInMap, isStructuredText]` -> `Nothing` (text: String, type: String, speed?: Number=-1, showInMap?: Boolean=true, isStructuredText?: Boolean=false)
Displays text across the screen. If used along with cutText two different texts (in different type styles) can be shown at once. The text can be displayed on multiple lines by using "\n" new line characters (see Example 3).

**Also in this group:** `ctrlSetFontHeight` *(see GUI Control - HTML)*, `disableSerialization` *(see Namespaces)*, `gearIDCAmmoCount` *(see Unit Inventory)*, `gearSlotAmmoCount` *(see Unit Inventory)*, `gearSlotData` *(see Unit Inventory)*, `image` *(see Strings)*, `uiNamespace` *(see Namespaces)*


## GUI Control - Controls Table

### `ctAddHeader` [AL EL | A3 1.70]
- `ctAddHeader control` -> `Array` (control: Control)
Adds a header line of controls according to the HeaderTemplate class. Note that rows and headers are indexed separately.

### `ctAddRow` [AL EL | A3 1.70]
- `ctAddRow control` -> `Array` (control: Control)
Adds one row of controls according to the RowTemplate class. It returns an array containing row index and array of created controls in a format [<rowIndex>, [<control0>, <control1>...<control n>]]. Note that rows and headers are indexed separately.

### `ctClear` [AL EL | A3 1.70]
- `ctClear ctrl` -> `Nothing` (ctrl: Control)
Removes all the lines from the RscControlsTable. Returns Nothing.

### `ctCurSel` [AL EL | A3 1.70]
- `ctCurSel ctrl` -> `Number` (ctrl: Control)
Returns index of the selected row. Will take only rows, but not headers into account.

### `ctData` [AL EL | A3 1.70]
- `ctrl ctData row` -> `String` (ctrl: Control, row: Number)
Returns metadata associated with a particular row of a CT_CONTROLS_TABLE control.

### `ctFindHeaderRows` [AL EL | A3 1.70]
- `ctrl ctFindHeaderRows index` -> `Array<Number>` (ctrl: Control, index: Number)
Gets array of indices of rows under this header.

### `ctFindRowHeader` [AL EL | A3 1.70]
- `ctrl ctFindRowHeader rowIndex` -> `Number` (ctrl: Control, rowIndex: Number)
Gets index of the closest header above this row.

### `ctHeaderControls` [AL EL | A3 1.70]
- `ctrl ctHeaderControls index` -> `Array<Control>` (ctrl: Control, index: Number)
Returns array of controls on the header with the given index.

### `ctHeaderCount` [AL EL | A3 1.70]
- `ctHeaderCount ctrl` -> `Number` (ctrl: Control)
Returns number of headers (rows not included) in the RscControlsTable.

### `ctRemoveHeaders` [AL EL | A3 1.70]
- `ctrl ctRemoveHeaders indices` -> `Nothing` (ctrl: Control, indices: Array<Number>)
Takes array of header indices as a parameter and removes headers with those indices. Indices of remaining headers will be recomputed.

### `ctRemoveRows` [AL EL | A3 1.70]
- `ctrl ctRemoveRows [index1, index2, ...]` -> `Nothing` (ctrl: Control, indexN: Number)
Takes array of row indices as a parameter and removes rows with those indices. Indices of remaining rows will be recomputed.

### `ctRowControls` [AL EL | A3 1.70]
- `control ctRowControls index` -> `Array<Control>` (control: Control, index: Number)
Returns array of controls on the row with the given index.

### `ctRowCount` [AL EL | A3 1.70]
- `ctRowCount control` -> `Number` (control: Control)
Returns number of rows (headers not included) in the RscControlsTable.

### `ctSetCurSel` [AL EL | A3 1.70]
- `control ctSetCurSel index` -> `Nothing` (control: Control, index: Number)
Selects the line with the given index. Will take only rows, but not headers into account. -1 deselects all. Returns Nothing.

### `ctSetData` [AL EL | A3 1.70]
- `ctrl ctSetData [index, data]` -> `Nothing` (ctrl: Control, index: Number, data: String)
Associates metadata (string) with the row determined by the index. Returns Nothing.

### `ctSetHeaderTemplate` [AL EL | A3 1.70]
- `control ctSetHeaderTemplate config` -> `Nothing` (control: Control, config: Config)
Takes config path to the new header template. Clears the whole RscControlsTable and sets the new header template.

### `ctSetRowTemplate` [AL EL | A3 1.70]
- `control ctSetRowTemplate config` -> `Nothing` (control: Control, config: Config)
Takes config path to the new row template. Clears the whole RscControlsTable and sets the new row template (Deleting all rows and headers is easier to implement than replacing the rows and filling them with new data. IDCs could overflow etc.).

### `ctSetValue` [A3 1.70]
- `control ctSetValue [index, value]` -> `Nothing` (control: Control, index: Number, value: Number)
Associates metadata (number) with the row determined by the index. Returns Nothing.

### `ctValue` [A3 1.70]
- `control ctValue index` -> `Number` (control: Control, index: Number)
Returns metadata (number) associated with a particular row of RscControlsTable.


## GUI Control - Event Handlers

### `ctrlAddEventHandler` [A3 0.50]
*Also in: Event Handlers*
- `control ctrlAddEventHandler [handler, function]` -> `Number` (control: Control, handler: String, function: String | Code)
Add an event handler to the given control. IMPORTANT: - Control event handlers are processed in reversed order, i.e. last added: first, first added: last. So if you have an override it should be set up in the 1st added EH. - When using the event names listed here with the ctrlAddEventHandler, ctrlSetEventHandler, displayAddEventHandler or displaySetEventHandler commands, the prefix "on" in the event name must be removed (e.g. '**ButtonDown'** instead of '**onButtonDown'**).

### `ctrlRemoveAllEventHandlers` [A3 0.50]
*Also in: Event Handlers*
- `control ctrlRemoveAllEventHandlers handlerName` -> `Nothing` (control: Control, handlerName: String)
Remove all event handlers from the given control.

### `ctrlRemoveEventHandler` [A3 0.50]
*Also in: Event Handlers*
- `control ctrlRemoveEventHandler [type, id]` -> `Nothing` (control: Control, type: String, id: Number)
Remove a given event handler from the given control.

### `ctrlSetEventHandler` [A3 0.50 | DEPRECATED -> ctrlAddEventHandler]
*Also in: Event Handlers*
- `controlName ctrlSetEventHandler [handlerName, function]` -> `Nothing` (controlName: Control, handlerName: String, function: String)
CAUTION: This information is **obsolete** as of Arma 2 v1.00. Reason: Use ctrlAddEventHandler instead as it can stack event handlers. Sets given event handler of given control: any previously added event handler is removed. NOTE: - See User Interface Event Handlers for the full list of handler names - See also DIK KeyCodes for a list of key code constants relevant to key-related events like KeyDown and KeyUp IMPORTANT: When using the event names listed here with the ctrlAddEventHandler, ctrlSetEventHandler, displayAddEventHandler or displaySetEventHandler commands, the prefix "on" in the event name must be removed (e.g. '**ButtonDown'** instead of '**onButtonDown'**).

### `displayAddEventHandler` [A3 0.50]
*Also in: Event Handlers*
- `display displayAddEventHandler [eventName, code]` -> `Number` (display: Display, eventName: String, code: String | Code)
Adds an event handler to the given display. See User Interface Event Handlers for the full list of event names. If applicable, see DIK_KeyCodes for a list of key code constants, which are relevant to key related user interface events like: KeyDown & KeyUp. IMPORTANT: Display EHs are processed from last to first added; an input override should be set up in the first added EH. NOTE: The event handler ID can be accessed inside the event handler code using the `_thisEventHandler` magic variable.

### `displayRemoveAllEventHandlers` [A3 0.50]
*Also in: Event Handlers*
- `display displayRemoveAllEventHandlers eventName` -> `Nothing` (display: Display, eventName: String)
Remove all event handlers from the given display.

### `displayRemoveEventHandler` [A3 0.50]
*Also in: Event Handlers*
- `display displayRemoveEventHandler [handlerType, id]` -> `Nothing` (display: Display, handlerType: String, id: Number)
Remove a given event handler from the given display.

### `displaySetEventHandler` [A3 0.50]
*Also in: Event Handlers*
- `display displaySetEventHandler [handlerName, function]` -> `Nothing` (display: Display, handlerName: String, function: String)
Sets given event handler of given display. The return code of the provided function should indicate whether this event was handled correctly. This implies telling the engine whether it is default code should be executed. See User Interface Event Handlers for the full list of handler names. If applicable, see DIK KeyCodes for a list of key code constants, which are relevant to key related user interface events like onKeyDown and onKeyUp. IMPORTANT: When using the event names listed here with the ctrlAddEventHandler, ctrlSetEventHandler, displayAddEventHandler or displaySetEventHandler commands, the prefix "on" in the event name must be removed (e.g. '**ButtonDown'** instead of '**onButtonDown'**).

### `inGameUISetEventHandler` [EL | A3 0.50]
*Also in: Event Handlers, Interaction*
- `inGameUISetEventHandler [handlerName, code]` -> `Nothing` (handlerName: String, code: String)
Sets given event handler of in-game UI. If EH function returns true, performed action is overridden. Event handlers available are: - "PrevAction" - mouse scroll up - "Action" - action key press - "NextAction" - mouse scroll down In order to remove a previously added event handler, set it again with an empty *code* string `""`. NOTE: **Since Arma 3 v2.22 consider using hideActions** IMPORTANT: This is a "set" command, which means event handlers are not stackable and will replace previously set event handlers of the same type. NOTE: **Arma 3:** Since Arma 3 v1.50 the event handler receives an array of the selected/activated action's arguments in `_this` variable: `params ["_target", "_caller", "_index", "_engineName", "_text", "_priority", ...` - _target: Object - target object to which action is attached - _caller: Object - caller object, basically player - _index: Number - index of the action in action menu (0 - top most) - _engineName: String - engine based action name ("User" for user added actions) - _text: String - localized action plain text as seen by the caller - _priority: Number - action *priority* value - _showWindow: Boolean - action *showWindow* value - _hideOnUse: Boolean - action *hideOnUse* value - _shortcut: String - action *shortcut* name or "" - _visibleMenu: Boolean - action menu visibility - on first scroll or action press the menu is still invisible, the menu is shown but no action is performed - _eventName: String - event name


## GUI Control - HTML

### `ctrlHTMLLoaded` [A3 0.50]
- `ctrlHTMLLoaded control` -> `Boolean` (control: Control)
Returns true when HTML content was successfully loaded.

### `ctrlSetFontH1` [A3 0.50]
- `controlName ctrlSetFontH1 fontName` -> `Nothing` (controlName: Control, fontName: String)
Sets H1 font of given HTML control.

### `ctrlSetFontH1B` [A3 0.50]
- `controlName ctrlSetFontH1B fontName` -> `Nothing` (controlName: Control, fontName: String)
Sets H1 bold font of given HTML control.

### `ctrlSetFontH2` [A3 0.50]
- `controlName ctrlSetFontH2 fontName` -> `Nothing` (controlName: Control, fontName: String)
Sets H2 font of given HTML control

### `ctrlSetFontH2B` [A3 0.50]
- `controlName ctrlSetFontH2B fontName` -> `Nothing` (controlName: Control, fontName: String)
Sets H2 bold font of given HTML control.

### `ctrlSetFontH3` [A3 0.50]
- `controlName ctrlSetFontH3 fontName` -> `Nothing` (controlName: Control, fontName: String)
Sets H3 font of given HTML control.

### `ctrlSetFontH3B` [A3 0.50]
- `controlName ctrlSetFontH3B fontName` -> `Nothing` (controlName: Control, fontName: String)
Sets H3 bold font of given HTML control.

### `ctrlSetFontH4` [A3 0.50]
- `controlName ctrlSetFontH4 fontName` -> `Nothing` (controlName: Control, fontName: String)
Sets H4 font of given HTML control.

### `ctrlSetFontH4B` [A3 0.50]
- `controlName ctrlSetFontH4B fontName` -> `Nothing` (controlName: Control, fontName: String)
Sets H4 bold font of given HTML control.

### `ctrlSetFontH5` [A3 0.50]
- `controlName ctrlSetFontH5 fontName` -> `Nothing` (controlName: Control, fontName: String)
Sets H5 font of given HTML control.

### `ctrlSetFontH5B` [A3 0.50]
- `controlName ctrlSetFontH5B fontName` -> `Nothing` (controlName: Control, fontName: String)
Sets H5 bold font of given HTML control.

### `ctrlSetFontH6` [A3 0.50]
- `controlName ctrlSetFontH6 fontName` -> `Nothing` (controlName: Control, fontName: String)
Sets H6 font of given HTML control.

### `ctrlSetFontH6B` [A3 0.50]
- `controlName ctrlSetFontH6B fontName` -> `Nothing` (controlName: Control, fontName: String)
Sets H6 bold font of given HTML control.

### `ctrlSetFontHeight` [A3 0.50]
*Also in: GUI Control*
- `control ctrlSetFontHeight size` -> `Nothing` (control: Control, size: Number)
Sets the `sizeEx` property for most controls as follows: - `CT_MAP` - "sizeExNames" - `CT_HTML` - "P" >> "sizeEx" - Other - "sizeEx" - Arma 3 v2.02 `CT_STRUCTURED_TEXT` - "size"

### `ctrlSetFontHeightH1` [A3 0.50]
- `controlName ctrlSetFontHeightH1 height` -> `Nothing` (controlName: Control, height: Number)
Sets H1 font size of given HTML control.

### `ctrlSetFontHeightH2` [A3 0.50]
- `controlName ctrlSetFontHeightH2 height` -> `Nothing` (controlName: Control, height: Number)
Sets H2 font size of given HTML control.

### `ctrlSetFontHeightH3` [A3 0.50]
- `controlName ctrlSetFontHeightH3 height` -> `Nothing` (controlName: Control, height: Number)
Sets H3 font size of given HTML control.

### `ctrlSetFontHeightH4` [A3 0.50]
- `controlName ctrlSetFontHeightH4 height` -> `Nothing` (controlName: Control, height: Number)
Sets H4 font size of given HTML control.

### `ctrlSetFontHeightH5` [A3 0.50]
- `controlName ctrlSetFontHeightH5 height` -> `Nothing` (controlName: Control, height: Number)
Sets H5 font size of given HTML control.

### `ctrlSetFontHeightH6` [A3 0.50]
- `controlName ctrlSetFontHeightH6 height` -> `Nothing` (controlName: Control, height: Number)
Sets H6 font size of given HTML control.

### `ctrlSetFontP` [A3 0.50]
- `control ctrlSetFontP fontOrSize` -> `Nothing` (control: Control, fontOrSize: String | Number)
Sets P font of given HTML control or its size.

### `ctrlSetFontPB` [A3 0.50]
- `controlName ctrlSetFontPB fontName` -> `Nothing` (controlName: Control, fontName: String)
Sets P bold font of given HTML control.


## GUI Control - ListBox

### `lbAdd` [AL EL | A3 0.50]
- `lbAdd [idc, text]` -> `Number` (idc: Number, text: String)
- `control lbAdd text` -> `Number` (control: Control, text: String)
Adds an item with the given text to the CT_LISTBOX or CT_COMBO or CT_TOOLBOX. NOTE: If using `RscToolBox` as template with ctrlCreate, clear it first with lbClear

### `lbClear` [AL EL | A3 0.50]
- `lbClear idc` -> `Nothing` (idc: Number)
- `lbClear control` -> `Nothing` (control: Control)
Clear all items from a CT_LISTBOX or CT_COMBO control.

### `lbColor` [AL EL | A3 0.50]
- `lbColor [idc, index]` -> `Color` (idc: Number, index: Number)
- `control lbColor index` -> `Color` (control: Control, index: Number)
Returns the text color of the item with the given index of the CT_LISTBOX or CT_COMBO with IDC of the topmost user dialog.

### `lbColorRight` [AL EL | A3 0.50]
- `lbColorRight [idc, index]` -> `Color` (idc: Number, index: Number)
- `control lbColorRight index` -> `Color` (control: Control, index: Number)
Returns the text color of the item (right) with the given index of the listbox or combobox with id idc of the topmost user dialog.

### `lbCurSel` [A3 0.50]
- `lbCurSel idc` -> `Number` (idc: Number)
- `lbCurSel control` -> `Number` (control: Control)
Returns the index of the selected item of the CT_LISTBOX, CT_LISTNBOX, CT_COMBO or CT_TOOLBOX. For CT_LISTBOX with multi selection enabled use lbSelection.

### `lbData` [AL EL | A3 0.50]
- `lbData [idc, index]` -> `String` (idc: Number, index: Number)
- `control lbData index` -> `String` (control: Control, index: Number)
Returns the data set in given index of the CT_LISTBOX or CT_COMBO.

### `lbDelete` [AL EL | A3 0.50]
- `lbDelete [idc, index]` -> `Nothing` (idc: Number, index: Number)
- `control lbDelete index` -> `Nothing` (control: Control, index: Number)
Removes the item with the given index from the CT_LISTBOX, CT_COMBO or CT_TOOLBOX.

### `lbIsSelected` [A3 0.50]
- `control lbIsSelected index` -> `Boolean` (control: Control, index: Number)
Checks whether or not given row of the given listbox is selected.

### `lbPicture` [A3 0.50]
- `lbPicture [idc, index]` -> `String` (idc: Number, index: Number)
- `control lbPicture index` -> `String` (control: Control, index: Number)
Returns the picture name of the item with the given index of the listbox or combobox with id idc of the topmost user dialog.

### `lbPictureRight` [A3 0.50]
- `lbPictureRight [idc, index]` -> `String` (idc: Number, index: Number)
- `control lbPictureRight index` -> `String` (control: Control, index: Number)
Returns the right picture name of the item with the given index of the listbox or combobox with id idc of the topmost user dialog.

### `lbSelection` [A3 0.50]
- `lbSelection control` -> `Array<Number>` (control: Control)
Returns Array of selected rows indices in the given listbox. If listbox is of style LB_MULTI (multi-selection) the array will contain multiple elements, otherwise only a single element. For single selection listbox one can also use lbCurSel. See also lbIsSelected, lbSetSelected

### `lbSetColor` [AL EL | A3 0.50]
- `lbSetColor [idc, index, color]` -> `Nothing` (idc: Number, index: Number, color: Color)
- `control lbSetColor [index, color]` -> `Nothing` (control: Control, index: Number, color: Color)
Sets the color of the item (left) with the given index of the listbox or combobox with id idc of the topmost user Dialog to color.

### `lbSetColorRight` [AL EL | A3 0.50]
- `lbSetColorRight [idc, index, color]` -> `Nothing` (idc: Number, index: Number, color: Color)
- `control lbSetColorRight [index, color]` -> `Nothing` (control: Control, index: Number, color: Color)
Sets the color of the item (right) with the given index of the listbox or combobox with id idc of the topmost user dialog to color.

### `lbSetCurSel` [A3 0.50]
- `lbSetCurSel [idc, index]` -> `Nothing` (idc: Number, index: Number)
- `control lbSetCurSel index` -> `Nothing` (control: Control, index: Number)
Selects the item with the given index in the listbox, listnbox, combobox, xcombobox, xlistbox IMPORTANT: **The following only applies to the Alternative Syntax when used with CT_LISTBOX and CT_LISTNBOX.** To deselect all entries, use -1: `_ctrl lbSetCurSel -1;` For listbox of style LB_MULTI use lbSetSelected instead. CT_COMBO does not allow deselecting entries, it will instead select the first one as it is not a combobox usual behaviour. If you really need to deselect a combobox, see DreadedEntity's note. For the ComboBox you might as well want to explicitly select index 0 to avoid showing ghost row.

### `lbSetData` [A3 0.50]
- `lbSetData [idc, index, data]` -> `Nothing` (idc: Number, index: Number, data: String)
- `control lbSetData [index, data]` -> `Nothing` (control: Control, index: Number, data: String)
Sets the additional text (invisible) in the item with the given index of the listbox or combobox with id idc of the topmost user dialog to the given data. NOTE: See more information on the CT_LISTBOX command family here.

### `lbSetPicture` [AL EL | A3 0.50]
- `lbSetPicture [idc, index, path]` -> `Nothing` (idc: Number, index: Number, path: String)
- `control lbSetPicture [index, path]` -> `Nothing` (control: Control, index: Number, path: String)
Sets the left picture in the row with given index of CT_LISTBOX or CT_COMBO. The picture is searched for in the mission directory, the dtaExt subdirectory of the campaign directory and the dtaExt directory and the data bank (or directory). NOTE: **Arma 3:** In Arma 3 it might be necessary to set the color of the picture as well with lbSetPictureColor as default color `[0,0,0,0]` makes the picture invisible.

### `lbSetPictureColor` [A3 1.22]
- `lbSetPictureColor [idc, index, color]` -> `Nothing` (idc: Number, index: Number, color: Color)
- `control lbSetPictureColor [index, color]` -> `Nothing` (control: Control, index: Number, color: Color)
Sets the color of item's picture (left) with the given index of the listbox with id idc of the topmost user dialog to the given color. Color is in Color (RGBA). Color which consists from only zeros means disable this override.

### `lbSetPictureColorDisabled` [A3 1.20]
- `lbSetPictureColorDisabled [idc, index, color]` -> `Nothing` (idc: Number, index: Number, color: Color)
- `control lbSetPictureColorDisabled [index, color]` -> `Nothing` (control: Control, index: Number, color: Color)
Sets the disabled color of item's picture (left) with the given index of the listbox with id idc of the topmost user dialog to the given color. Color is in Color (RGBA). Color which consists from only zeros means disable this override.

### `lbSetPictureColorSelected` [A3 1.20]
- `lbSetPictureColorSelected [idc, index, color]` -> `Nothing` (idc: Number, index: Number, color: Color)
- `control lbSetPictureColorSelected [index, color]` -> `Nothing` (control: Control, index: Number, color: Color)
Sets the selected color of item's picture (left) with the given index of the listbox with id idc of the topmost user dialog to the given color. Color is in Color (RGBA). Color which consists from only zeros means disable this override.

### `lbSetPictureRight` [AL EL | A3 0.50]
- `lbSetPictureRight [idc, index, path]` -> `Nothing` (idc: Number, index: Number, path: String)
- `control lbSetPictureRight [index, path]` -> `Nothing` (control: Control, index: Number, path: String)
Sets the second (right aligned) picture in the item with the given index of the listbox or combobox with id idc of the topmost user dialog. Name is the picture name. The picture is searched for in the mission directory, the dtaExt subdirectory of the campaign directory and the dtaExt directory and the data bank (or directory). In Arma 3 it might be necessary to set the color of the picture as well with lbSetPictureRightColor as default [0,0,0,0] color makes the picture invisible. NOTE: When trying to select a listBox entry by clicking at the right picture, the control in the background is focused. It seems the width of the control is not extended by adding a right picture.

### `lbSetPictureRightColor` [A3 1.22]
- `control lbSetPictureRightColor [index, color]` -> `Nothing` (control: Control, index: Number, color: Color)
Sets the color of the second (right aligned) picture of the item with the given index of the listbox to the given color. Color which consists from only zeros means disable this override.

### `lbSetPictureRightColorDisabled` [A3 1.20]
- `control lbSetPictureRightColorDisabled [index, color]` -> `Nothing` (control: Control, index: Number, color: Color)
Sets the disabled color of second (right aligned) picture of the item with the given index of the listbox to the given color. Color which consists from only zeros means disable this override.

### `lbSetPictureRightColorSelected` [A3 1.20]
- `control lbSetPictureRightColorSelected [index, color]` -> `Nothing` (control: Control, index: Number, color: Color)
Sets the selected color of the second (right aligned) picture of the item with the given index of the listbox with id idc of the topmost user dialog to the given color. Color which consists from only zeros means disable this override.

### `lbSetSelectColor` [A3 1.46]
- `lbSetSelectColor [idc, index, color]` -> `Nothing` (idc: Number, index: Number, color: Color)
- `control lbSetSelectColor [index, color]` -> `Nothing` (control: Control, index: Number, color: Color)
Sets the select color of the item with the given index of the listbox or combobox with id idc of the topmost user dialog to color.

### `lbSetSelectColorRight` [A3 1.46]
- `lbSetSelectColorRight [idc, index, color]` -> `Nothing` (idc: Number, index: Number, color: Color)
- `control lbSetSelectColorRight [index, color]` -> `Nothing` (control: Control, index: Number, color: Color)
Sets the select color of the of the secondary text (right aligned) of the item with the given index of the listbox or combobox with id idc of the topmost user dialog to color.

### `lbSetSelected` [A3 0.50]
- `control lbSetSelected [index, selected, forceEH]` -> `Nothing` (control: Control, index: Number | Array<Number>, selected: Boolean, forceEH?: Boolean=false)
Sets the selection state of the given row of the given listbox of style LB_MULTI. The command has to be called for every row which is needed to be selected in multi-selection listbox. Use negative index -1 to select/deselect all rows (since Arma 3 v2.12). For single selection listbox use lbSetCurSel instead.

### `lbSetText` [AL EL | A3 0.50]
- `lbSetText [idc, index, name]` -> `Nothing` (idc: Number, index: Number, name: String)
- `control lbSetText [index, name]` -> `Nothing` (control: Control, index: Number, name: String)
Sets the text on the left side of the item with the given index of the listbox or combobox with id idc of the topmost user dialog.

### `lbSetTextRight` [A3 0.50]
- `control lbSetTextRight [row, name]` -> `Nothing` (control: Control, row: Number, name: String)
Sets the text on the right side of the item with the given row index of the listbox or combobox with id idc of the topmost user dialog.

### `lbSetTooltip` [A3 0.58]
- `lbSetTooltip [idc, index, tooltip]` -> `Nothing` (idc: Number, index: Number, tooltip: String)
- `control lbSetTooltip [index, tooltip]` -> `Nothing` (control: Control, index: Number, tooltip: String)
Sets tooltip for item with given index of the listbox or combobox with id idc of the topmost user dialog to the given data.

### `lbSetValue` [A3 0.50]
- `lbSetValue [idc, index, value]` -> `Nothing` (idc: Number, index: Number, value: Number)
- `control lbSetValue [index, value]` -> `Nothing` (control: Control, index: Number, value: Number)
Sets the additional value in the row with the given index of a CT_LISTBOX or CT_COMBO control.

### `lbSize` [AL EL | A3 0.50]
- `lbSize idc` -> `Number` (idc: Number)
- `lbSize control` -> `Number` (control: Control)
Returns the number of items in a CT_LISTBOX or CT_COMBO control. For CT_TOOLBOX size see lnbSize.

### `lbSort` [A3 0.50]
- `lbSort control` -> `Nothing` (control: Control)
- `lbSort [control, sortOrder]` -> `Nothing` (control: Control, sortOrder: String) [since arma3 1.18]
- `lbSort idc` -> `Nothing` (idc: Number) [since arma3 1.68]
- `lbSort [idc, sortOrder]` -> `Nothing` (idc: Number, sortOrder: String) [since arma3 1.68]
Sorts listbox entries alphabetically ascending by their lbText.

### `lbSortBy` [A3 2.06]
- `controlOrIDC lbSortBy [sortByType, reversedOrder, caseSensitive, useTextRight, unicodeOff]` -> `Nothing` (controlOrIDC: Control | Number, sortByType?: String="TEXT", reversedOrder?: Boolean=false, caseSensitive?: Boolean=false, useTextRight?: Boolean=false, unicodeOff?: Boolean=false)
Sorts given ListBox by either lbText, lbValue or lbData in normal or reversed order, using case-sensitive or case-insensitive comparison. This command supports UNICODE characters. When sorting by `"VALUE"`, the rows with the same lbValue will additionally be sorted by lbText in the order specified by `reversedOrder` flag, text specified by `useTextRight` flag and case-sensitivity specified by `caseSensitive` flag. IMPORTANT: - This command supports referencing control via IDC as well, but as with any use of IDC in UI Control commands, a dialog should be present, i.e. UI user interaction is created with createDialog rather than createDisplay. - As this command supports UNICODE by default, which may result in slower sorting, you can switch it off with `unicodeOff` param.

### `lbSortByValue` [A3 0.50]
- `lbSortByValue control` -> `Nothing` (control: Control)
- `lbSortByValue idc` -> `Nothing` (idc: Number) [since arma3 1.68]
Sorts the ListBox entries by lbValue. The entries are sorted in ascending order. Also note that this command will mix up the entries randomly if multiple entries have the same value. In Arma 3 use lbSortBy to avoid this problem.

### `lbText` [AL EL | A3 0.50]
- `lbText [idc, index]` -> `String` (idc: Number, index: Number)
- `control lbText index` -> `String` (control: Control, index: Number)
Returns the shown text of the item with the given index of the CT_LISTBOX or CT_COMBO.

### `lbTextRight` [AL EL | A3 0.50]
- `lbTextRight [idc, index]` -> `String` (idc: Number, index: Number)
- `control lbTextRight index` -> `String` (control: Control, index: Number)
Returns the shown right text in the item with the given index of the listbox or combobox with id idc of the topmost user dialog.

### `lbValue` [AL EL | A3 0.50]
- `lbValue [idc, index]` -> `Number` (idc: Number, index: Number)
- `control lbValue index` -> `Number` (control: Control, index: Number)
Returns the additional integer value of the item with the given index of the CT_LISTBOX or CT_COMBO.

**Also in this group:** `ctrlAutoScrollDelay` *(see GUI Control)*, `ctrlAutoScrollRewind` *(see GUI Control)*, `ctrlAutoScrollSpeed` *(see GUI Control)*


## GUI Control - ListNBox

### `lnbAddArray` [AL EL | A3 0.50]
- `lnbAddArray [ctrl, arrayOfTextAndValues]` -> `Number` (ctrl: Number | Control, arrayOfTextAndValues: Array<Array>)
Adds list of rows of strings.

### `lnbAddColumn` [AL EL | A3 0.50]
- `control lnbAddColumn position` -> `Number | Nothing` (control: Control, position: Number)
- `lnbAddColumn [controlOrIdc, position]` -> `Number | Nothing` (controlOrIdc: Control | Number, position: Number)
Adds a column at given position.

### `lnbAddRow` [AL EL | A3 0.50]
- `lnbAddRow [ctrl, data]` -> `Number` (ctrl: Number | Control, data: Array<String>)
- `ctrl lnbAddRow data` -> `Number` (ctrl: Control, data: Array<String>)
Adds a row of strings.

### `lnbClear` [A3 0.50]
- `lnbClear idc` -> `Nothing` (idc: Number)
- `lnbClear ctrl` -> `Nothing` (ctrl: Control)
Clears all items in the given listbox or combobox.

### `lnbColor` [A3 0.50]
- `lnbColor [idc, [row, column]]` -> `Color` (idc: Number, row: Number, column: Number)
- `control lnbColor [row, column]` -> `Color` (control: Control, row: Number, column: Number)
Returns the text color of the item with the given position of the 2D listbox. The color is returned in Color (RGBA).

### `lnbColorRight` [A3 1.00]
- `lnbColorRight [idc, [row, column]]` -> `Color` (idc: Number, row: Number, column: Number)
- `ctrl lnbColorRight [row, column]` -> `Color` (ctrl: Control, row: Number, column: Number)
Returns the right color of given row.

### `lnbCurSelRow` [A3 0.50]
- `lnbCurSelRow idc` -> `Number` (idc: Number)
- `lnbCurSelRow ctrl` -> `Number` (ctrl: Control)
Returns the index of the selected row id 2D listbox.

### `lnbData` [AL EL | A3 0.50]
- `lnbData [idc, [row, column]]` -> `String` (idc: Number | Control, row: Number, column: Number)
- `ctrl lnbData [row, column]` -> `String` (ctrl: Control, row: Number, column: Number)
Returns the additional text (invisible) in an item with the given position of the 2D listbox.

### `lnbDeleteColumn` [AL EL | A3 0.50]
- `lnbDeleteColumn [idc, index]` -> `Nothing` (idc: Number, index: Number)
- `ctrl lnbDeleteColumn index` -> `Nothing` (ctrl: Control, index: Number)
Removes column with given index from ListNBox control.

### `lnbDeleteRow` [A3 0.50]
- `_ctrl lnbDeleteRow row` -> `Nothing` (_ctrl: Control, row: Number)
- `lnbDeleteRow [idc, row]` -> `Nothing` (idc: Number, row: Number)
Removes row with the given index from the given listbox or combobox.

### `lnbGetColumnsPosition` [AL EL | A3 0.50]
- `lnbGetColumnsPosition _ctrl` -> `Array<Number>` (_ctrl: Control)
- `lnbGetColumnsPosition idc` -> `Array<Number>` (idc: Number)
Returns relative screen X of ListNBox control columns position [0.1,0.3,0.6...]. Use lnbSetColumnsPos to set positions.

### `lnbPicture` [AL EL | A3 0.50]
- `lnbPicture [idc, [row, column]]` -> `String` (idc: Number, row: Number, column: Number)
- `control lnbPicture [row, column]` -> `String` (control: Control, row: Number, column: Number)
Returns the picture name or path of the item with the given position of the 2D listbox.

### `lnbPictureRight` [A3 1.00]
- `lnbPictureRight [idc, [row, column]]` -> `String` (idc: Number, row: Number, column: Number)
- `ctrl lnbPictureRight [row, column]` -> `String` (ctrl: Control, row: Number, column: Number)
Returns the right picture of given row. The *column* parameter does not matter.

### `lnbSetColor` [AL EL | A3 0.50]
- `lnbSetColor [idc, [row, column], color]` -> `Nothing` (idc: Number, row: Number, column: Number, color: Color)
- `ctrl lnbSetColor [[row, column], color]` -> `Nothing` (ctrl: Control, row: Number, column: Number, color: Color)
Sets the color of the item with the given position of the 2D listbox. Color is in Color (RGBA).

### `lnbSetColorRight` [A3 1.00]
- `lnbSetColorRight [idc, [row, column], color]` -> `Nothing` (idc: Number, row: Number, column: Number, color: Color)
- `ctrl lnbSetColorRight [[row, column], color]` -> `Nothing` (ctrl: Control, row: Number, column: Number, color: Color)
Sets the right color.

### `lnbSetColumnsPos` [A3 0.50]
- `lnbSetColumnsPos [idc, positions]` -> `Nothing` (idc: Number, positions: Array<Number>)
- `ctrl lnbSetColumnsPos positions` -> `Nothing` (ctrl: Control, positions: Array<Number>)
Sets relative screen X for ListNBox control columns positions. Setter for lnbGetColumnsPosition.

### `lnbSetCurSelRow` [A3 0.50]
- `lnbSetCurSelRow [idc, index]` -> `Nothing` (idc: Number, index: Number)
- `ctrl lnbSetCurSelRow index` -> `Nothing` (ctrl: Control, index: Number)
Selects the row with the given index of the 2D listbox.

### `lnbSetData` [A3 0.50]
- `lnbSetData [idc, [row, column], data]` -> `Nothing` (idc: Number, row: Number, column: Number, data: String)
- `ctrl lnbSetData [[row, column], data]` -> `Nothing` (ctrl: Control, row: Number, column: Number, data: String)
Sets the additional text (invisible) on the item with the given position of the 2D listbox.

### `lnbSetPicture` [A3 0.50]
- `lnbSetPicture [idc, [row, column], picturePathOrName]` -> `Nothing` (idc: Number, row: Number, column: Number, picturePathOrName: String)
- `ctrl lnbSetPicture [[row, column], picturePathOrName]` -> `Nothing` (ctrl: Control, row: Number, column: Number, picturePathOrName: String)
Sets the picture in the item with the given position of the 2D listbox.The picture is searched in the mission, directory, the dtaExt subdirectory of the campaign directory, and the dtaExt directory and the data bank (or directory).

### `lnbSetPictureColor` [A3 1.42]
- `lnbSetPictureColor [idc, [row, column], colour]` -> `Nothing` (idc: Number, row: Number, column: Number, colour: Color)
- `ctrl lnbSetPictureColor [[row, column], colour]` -> `Nothing` (ctrl: Control, row: Number, column: Number, colour: Color)
Sets the cell picture's colour.

### `lnbSetPictureColorRight` [A3 1.00]
- `lnbSetPictureColorRight [idc, [row, column], color]` -> `Nothing` (idc: Number, row: Number, column: Number, color: Color)
- `ctrl lnbSetPictureColorRight [[row, column], color]` -> `Nothing` (ctrl: Control, row: Number, column: Number, color: Color)
Sets color of the right picture in a CT_LISTNBOX.

### `lnbSetPictureColorSelected` [A3 1.00]
- `lnbSetPictureColorSelected [idc, [row, column], colour]` -> `Nothing` (idc: Number, row: Number, column: Number, colour: Color)
- `ctrl lnbSetPictureColorSelected [[row, column], colour]` -> `Nothing` (ctrl: Control, row: Number, column: Number, colour: Color)
Sets the cell picture's colour on cell selection.

### `lnbSetPictureColorSelectedRight` [A3 1.00]
- `lnbSetPictureColorSelectedRight [idc, [row, column], color]` -> `Nothing` (idc: Number, row: Number, column: Number, color: Color)
- `ctrl lnbSetPictureColorSelectedRight [[row, column], color]` -> `Nothing` (ctrl: Control, row: Number, column: Number, color: Color)
Sets the color of the right picture when it is selected.

### `lnbSetPictureRight` [A3 1.00]
- `lnbSetPictureRight [idc, [row, column], path]` -> `Nothing` (idc: Number, row: Number, column: Number, path: String)
- `ctrl lnbSetPictureRight [[row, column], path]` -> `Nothing` (ctrl: Control, row: Number, column: Number, path: String)
Sets the cell's right-picture. The picture is set to the end of the **row**, the *column* parameter does not matter. NOTE: The picture is searched in the mission, directory, the campaign directory's dtaExt subdirectory, and the data bank (or directory).

### `lnbSetText` [AL EL | A3 0.50]
- `lnbSetText [idc, [row, column], data]` -> `Nothing` (idc: Number, row: Number, column: Number, data: String)
- `ctrl lnbSetText [[row, column], data]` -> `Nothing` (ctrl: Control, row: Number, column: Number, data: String)
Sets the text in the item with the given position of the 2D listbox.

### `lnbSetTextRight` [A3 1.00]
- `lnbSetTextRight [idc, [row, column], text]` -> `Nothing` (idc: Number, row: Number, column: Number, text: String)
- `ctrl lnbSetTextRight [[row, column], text]` -> `Nothing` (ctrl: Control, row: Number, column: Number, text: String)
Sets cell's right-aligned text. Does not replace cell's text.

### `lnbSetTooltip` [A3 1.94]
- `lnbSetTooltip [idc, [row, column], text]` -> `Nothing` (idc: Number, row: Number, column: Number, text: String)
- `ctrl lnbSetTooltip [[row, column], text]` -> `Nothing` (ctrl: Control, row: Number, column: Number, text: String)
Sets tooltip on the item with the given row and column of CT_LISTNBOX. IMPORTANT: By default, tooltips are added for all columns no matter what column index is provided. This behaviour can be overwritten since Arma 3 v2.02 by setting the control's property `tooltipPerColumn` to true. See CT_LISTNBOX documentation.

### `lnbSetValue` [A3 0.50]
- `lnbSetValue [idc, [row, column], value]` -> `Nothing` (idc: Number, row: Number, column: Number, value: Number)
- `control lnbSetValue [[row, column], value]` -> `Nothing` (control: Control, row: Number, column: Number, value: Number)
Sets the additional **integer** value in the item with the position index of the 2D listbox.

### `lnbSize` [A3 0.50]
- `lnbSize controlOrIDC` -> `Array` (controlOrIDC: Control | Number)
Returns size of CT_LISTNBOX. This command supports CT_TOOLBOX control since Arma 3 v2.06. For CT_COMBO or CT_LISTBOX see lbSize.

### `lnbSort` [A3 1.08]
- `lnbSort [idc, column, reversed]` -> `Nothing` (idc: Number, column: Number, reversed?: Boolean=false)
- `control lnbSort [column, reversed]` -> `Nothing` (control: Control, column: Number, reversed?: Boolean=false)
Sorts given multicolumn listbox by lnbText in given column in ascending or descending order. IMPORTANT: This command does not support UNICODE, use lnbSortBy if it is needed instead

### `lnbSortBy` [A3 2.06]
- `[controlOrIDC, column] lnbSortBy [sortByType, reversedOrder, caseSensitive, useTextRight, unicodeOff]` -> `Nothing` (controlOrIDC: Control | Number, column: Number, sortByType?: String="TEXT", reversedOrder?: Boolean=false, caseSensitive?: Boolean=false, useTextRight?: Boolean=false, unicodeOff?: Boolean=false)
Sorts given multi-column ListNBox in the given column by either lnbText, lnbValue or lnbData in normal or reversed order, using case-sensitive or case-insensitive comparison. Unlike the older **lnbSortXXX** commands, this command supports UNICODE characters out of the box. When sorting by `"VALUE"`, the rows with the same lnbValue will additionally be sorted by lnbText in the order specified by the *reversedOrder* flag, text specified by `useTextRight` flag and case-sensitivity specified by `caseSensitive` flag. IMPORTANT: - This command supports referencing control via IDC as well, but as with any use of IDC in UI Control commands, a dialog should be present, i.e. UI user interaction is created with createDialog rather than createDisplay. - As this command supports UNICODE by default, which may result in slower sorting, you can switch it off with `unicodeOff` param.

### `lnbSortByValue` [A3 1.08]
- `lnbSortByValue [idc, column, reversed]` -> `Nothing` (idc: Number, column: Number, reversed?: Boolean=false)
- `control lnbSortByValue [column, reversed]` -> `Nothing` (control: Control, column: Number, reversed?: Boolean=false)
Sorts given multicolumn listbox by lnbValue in given column in ascending or descending order.

### `lnbText` [AL EL | A3 0.50]
- `control lnbText [row, column]` -> `String` (control: Control, row: Number, column: Number)
- `lnbText [idc, [row, column]]` -> `String` (idc: Number, row: Number, column: Number)
Returns the shown text in the item with the given position of the given 2D listbox.

### `lnbTextRight` [A3 1.00]
- `lnbTextRight [idc, [row, column]]` -> `String` (idc: Number, row: Number, column: Number)
- `ctrl lnbTextRight [row, column]` -> `String` (ctrl: Control, row: Number, column: Number)
Returns CT_LISTNBOX's right aligned cell text.

### `lnbValue` [A3 0.50]
- `lnbValue [idc, [row, column]]` -> `Number` (idc: Number, row: Number, column: Number)
- `ctrl lnbValue [row, column]` -> `Number` (ctrl: Control, row: Number, column: Number)
Returns the additional integer value in the item with the given position of the 2D listbox.

**Also in this group:** `ctrlAutoScrollDelay` *(see GUI Control)*, `ctrlAutoScrollRewind` *(see GUI Control)*, `ctrlAutoScrollSpeed` *(see GUI Control)*


## GUI Control - Map

### `ctrlMapAnimAdd` [AL EL | A3 0.50]
- `map ctrlMapAnimAdd [time, zoom, position]` -> `Nothing` (map: Control, time: Number, zoom: Number, position: Position2D | Position3D | Object)
Adds the next frame to the map animation.

### `ctrlMapAnimClear` [AL EL | A3 0.50]
- `ctrlMapAnimClear controlName` -> `Nothing` (controlName: Control)
Clears the map animation.

### `ctrlMapAnimCommit` [AL EL | A3 0.50]
- `ctrlMapAnimCommit mapControl` -> `Nothing` (mapControl: Control)
Plays the map animation.

### `ctrlMapAnimDone` [AL EL | A3 0.50]
- `ctrlMapAnimDone controlName` -> `Boolean` (controlName: Control)
Checks whether the map animation has finished.

### `ctrlMapCursor` [A3 0.50]
- `control ctrlMapCursor [defaultCursor, newCursor]` -> `Nothing` (control: Control, defaultCursor: String, newCursor: String)
Changes the default cursor that appears when interacting with a map control to a custom one. Use an empty string to restore the default cursor. IMPORTANT: Before Arma 3, if the specified cursor does not exist the default is used and no error is produced. In Arma 3, this would result in the following error: `"No entry 'bin\config.bin/CfgWrapperUI/Cursors'"`. The cursor is the name of a config entry from *CfgWrapperUI / Cursors*. This command has the following specifics: - When used on the Main Map (`findDisplay 12 displayCtrl 51`), it is possible to override multiple default cursors. For example, while leaving default "Arrow" intact, it is possible to just override "Scroll" with e.g "Wait" (See Example 3) - When used on a custom map, for example user made Mini Map, there is only one single cursor "" for everything, therefore only this cursor can be overridden (see Example 4 on how to override it) Some possible class names (See ctrlMapCursor/cursors for the whole list): - Arrow - Track - Move - Scroll - Rotate - Track3D - Move3D - Rotate3D - Raise3D - Wait - HC_move - HC_overFriendly - HC_overEnemy - HC_overMission - HC_unsel

### `ctrlMapDir` [A3 2.14]
- `ctrlMapDir ctrl` -> `Number` (ctrl: Control)
Returns the current orientation angle of the map control in degrees.

### `ctrlMapMouseOver` [A3 0.50]
- `ctrlMapMouseOver control` -> `Array` (control: Control)
Returns description of map sign mouse cursor is over. Works with in-game map as well as 2D editor map in edit mode.

### `ctrlMapPosition` [A3 2.08]
- `ctrlMapPosition map` -> `Array` (map: Control)
A getter for ctrlMapSetPosition. Returns map position in format [x, y, w, h]. If map is inside a Controls Group, the x and y position is relative to the Controls Group top left corner.

### `ctrlMapScale` [A3 0.50]
- `ctrlMapScale ctrl` -> `Number` (ctrl: Control)
Returns the current scale of given map control.

### `ctrlMapScreenToWorld` [A3 0.50]
- `control ctrlMapScreenToWorld [x, y]` -> `Position2D` (control: Control, x: Number, y: Number)
Converts map screen coordinates into world coordinates. Unlike posScreenToWorld, this command returns world position is format [x, y], otherwise it is identical to posScreenToWorld.

### `ctrlMapSetPosition` [A3 2.06]
- `map ctrlMapSetPosition [x, y, w, h]` -> `Nothing` (map: Control, x?: Number, y?: Number, w?: Number, h?: Number)
Sets position and size of the given map control and recalculates control center. The effect is immediate and no ctrlCommit is necessary, unlike with ctrlSetPosition command. NOTE: The Map control is different from other controls and normally does not behave well inside Controls Groups. When this command is used on the Map control inside a Controls Group, The *x* and *y* will be treated as relative position to the top left of Controls Group. Use this command to set position before you use ctrlMapAnimAdd. Use this command to update Map control after its position or size had been changed or the Map control was created dynamically (Example 2). If you move Controls Group, use this command to refresh Map control (Example 3).

### `ctrlMapWorldToScreen` [A3 0.50]
- `control ctrlMapWorldToScreen position` -> `Position2D` (control: Control, position: Position2D | Position3D)
Converts world coordinates into map screen coordinates. This command is identical to posWorldToScreen.

### `drawArrow` [A3 0.50]
- `map drawArrow [from, to, color]` -> `Nothing` (map: Control, from: Object | Position2D | Position3D, to: Object | Position2D | Position3D, color: Array)
Draws a single line arrow on the map. As this command needs to be called every frame, it is preferable using the onDraw UI Event Handler. To draw a color filled arrow of custom shape see BIS_fnc_drawArrow.

### `drawEllipse` [A3 0.50]
- `map drawEllipse [centre, a, b, angle, color, fill, alignWithMap]` -> `Nothing` (map: Control, centre: Object | Position2D | Position3D, a: Number, b: Number, angle: Number, color: Color, fill: String, alignWithMap?: Boolean=true)
Draws an ellipse on the map. Just like with marker or trigger area, negative *a* and *b* will result in hexagon.

### `drawIcon` [EL | A3 0.50]
- `map drawIcon [texture, color, position, width, height, angle, text, shadow, textSize, font, align]` -> `Nothing` (map: Control, texture: String, color: Color, position: Object | Position2D | Position3D, width: Number, height: Number, angle: Number, text?: String="", shadow?: Number | Boolean=false, textSize?: Number=-1, font?: String="", align?: String="right")
Draws an icon on the map. As this command needs to be called every frame, it is preferable using the onDraw UI Event Handler. NOTE: Some useful icons can be found in `configFile >> "CfgVehicleIcons"`.

### `drawLine` [A3 0.50]
- `map drawLine [from, to, color, width]` -> `Nothing` (map: Control, from: Object | Position2D | Position3D, to: Object | Position2D | Position3D, color: Color, width?: Number=3)
Draw a line on the map. Can decrease framerate!

### `drawLocation` [A3 0.50]
*Also in: Locations*
- `control drawLocation location` -> `Nothing` (control: Control, location: Location)
Used to draw locations in 2D Editor.

### `drawPolygon` [A3 1.58]
- `map drawPolygon [polygon, color]` -> `Nothing` (map: Control, polygon: Array<Position3D>, color: Color)
Draws given polygon on the given map control with given color. The polygon must consist of at least 3 points. Unlike with other `draw*` commands and due to complexity, this command does not support filling of the polygon with color. Use drawTriangle command to construct and fill polygon shape as a workaround.

### `drawRectangle` [A3 0.50]
- `map drawRectangle [centre, halfWidth, halfHeight, angle, color, fill, alignWithMap]` -> `Nothing` (map: Control, centre: Object | Position2D | Position3D, halfWidth: Number, halfHeight: Number, angle: Number, color: Color, fill: String, alignWithMap?: Boolean=true)
Draws a rectangle on the map.

### `drawTriangle` [A3 1.76]
- `map drawTriangle [vertices, color, fill]` -> `Nothing` (map: Control, vertices: Array<Position>, color: Color, fill?: String=`""`)
Draws one to multiple triangles on the map. NOTE: When `fill` param is absent or is an empty string "", the triangle is drawn with lines of the color set in `color` param. In order to draw color-filled triangle of the same color as `color` param, set `fill` param to opaque white procedural texture`"#(rgb,1,1,1)color(1,1,1,1)"`.

### `drawXPolygon` [A3 2.20]
- `map drawXPolygon [n, centre, a, b, angle, color, fill, alignWithMap]` -> `Nothing` (map: Control, n: Number, centre: Object | Position2D | Position3D, a: Number, b: Number, angle: Number, color: Color, fill: String, alignWithMap?: Boolean=true)
Draws an N sided polygon on the map.

### `mapCenterOnCamera` [A3 0.50]
- `mainmap mapCenterOnCamera enable` -> `Nothing` (mainmap: Control, enable: Boolean)
- `mapCenterOnCamera minimap` -> `PositionASL` (minimap: Control) [since arma3 1.48]
The main syntax enables/disables continuous centering of the main map type control on the camera position. Needs to be executed once. The alternative syntax centers mini map type control on camera. Needs to be executed each frame (preferably inside an `onDraw` event handler).

### `posWorldToScreen` [A3 0.50]
*Also in: Positions*
- `map posWorldToScreen position` -> `Position2D` (map: Control, position: Position2D | Position3D)
Converts world coordinates into map screen coordinates. This command is identical to ctrlMapWorldToScreen.


## GUI Control - Menu

### `menuAction` [A3 1.56]
- `menuAction [idc, path]` -> `String` (idc: Number, path: Tree View Path)
- `control menuAction path` -> `String` (control: Control, path: Tree View Path)
Returns action stored in item on given path in CT_MENU_STRIP control.

### `menuAdd` [A3 1.56]
- `menuAdd [idc, path, text]` -> `Number` (idc: Number, path: Tree View Path, text: String)
- `control menuAdd [path, text]` -> `Number` (control: Control, path: Tree View Path, text: String)
Adds new submenu entry into item on given path.

### `menuChecked` [A3 1.56]
- `menuChecked [idc, path]` -> `Boolean` (idc: Number, path: Tree View Path)
- `control menuChecked path` -> `Boolean` (control: Control, path: Tree View Path)
Returns if item on given path is checked or not.

### `menuClear` [A3 1.56]
- `menuClear idc` -> `Nothing` (idc: Number)
- `menuClear control` -> `Nothing` (control: Control)
Removes all entries from given menu strip.

### `menuCollapse` [A3 1.56]
- `menuCollapse [idc, path]` -> `Nothing` (idc: Number, path: Tree View Path)
- `control menuCollapse path` -> `Nothing` (control: Control, path: Tree View Path)
Collapses item on given path and all its children.

### `menuData` [A3 1.56]
- `menuData [idc, path]` -> `String` (idc: Number, path: Tree View Path)
- `control menuData path` -> `String` (control: Control, path: Tree View Path)
Returns data stored in menu entry on given path.

### `menuDelete` [A3 1.56]
- `menuDelete [idc,path]` -> `Nothing` (idc: Number, path: Tree View Path)
- `control menuDelete path` -> `Nothing` (control: Control, path: Tree View Path)
Deletes menu entry on given path.

### `menuEnable` [A3 1.56]
- `menuEnable [idc, path, enable]` -> `Nothing` (idc: Number, path: Tree View Path, enable?: Boolean=true)
- `control menuEnable [path, enable]` -> `Nothing` (control: Control, path: Tree View Path, enable?: Boolean=true)
- `control menuEnable path` -> `Nothing` (control: Control, path: Tree View Path)
Enables or disables menu entry on given path.

### `menuEnabled` [A3 1.56]
- `menuEnabled [idc, path]` -> `Boolean` (idc: Number, path: Tree View Path)
- `control menuEnabled path` -> `Boolean` (control: Control, path: Tree View Path)
Returns if menu entry on given path is enabled or not.

### `menuExpand` [A3 1.56]
- `menuExpand [idc, path]` -> `Nothing` (idc: Number, path: Tree View Path)
- `control menuExpand path` -> `Nothing` (control: Control, path: Tree View Path)
Expands given menu entry on given path and all its parents so entry is visible.

### `menuHover` [A3 1.56]
- `menuHover idc` -> `Array` (idc: Number)
- `menuHover control` -> `Array` (control: Control)
Returns path to menu entry mouse is currently hovering over.

### `menuPicture` [A3 1.56]
- `menuPicture [idc, path]` -> `String` (idc: Number, path: Tree View Path)
- `control menuPicture path` -> `String` (control: Control, path: Tree View Path)
Returns picture set into item on given path.

### `menuSetAction` [A3 1.56]
- `menuSetAction [idc, path, action]` -> `Nothing` (idc: Number, path: Tree View Path, action: String)
- `control menuSetAction [path, action]` -> `Nothing` (control: Control, path: Tree View Path, action: String)
Sets new action into menu entry on given path.

### `menuSetCheck` [A3 1.56]
- `menuSetCheck [idc, path, checked]` -> `Nothing` (idc: Number, path: Tree View Path, checked: Boolean)
- `control menuSetCheck [path, checked]` -> `Nothing` (control: Control, path: Tree View Path, checked: Boolean)
Sets item on given path to be checked or not. By default menu strip entries are not checkable. Once this command was executed, an entry can become checked and unchecked. If an entry is checked is indicated by a tick to the left of the entry's text. Setting an entry to be checkable will overwrite set picture with menuSetPicture.

### `menuSetData` [A3 1.56]
- `menuSetData [idc, path, data]` -> `Nothing` (idc: Number, path: Tree View Path, data: String)
- `control menuSetData [path, data]` -> `Nothing` (control: Control, path: Tree View Path, data: String)
Sets data into menu entry on given path.

### `menuSetPicture` [A3 1.56]
- `menuSetPicture [idc, path, picture]` -> `Nothing` (idc: Number, path: Tree View Path, picture: String)
- `control menuSetPicture [path, picture]` -> `Nothing` (control: Control, path: Tree View Path, picture: String)
Sets new picture into menu entry on given path. The picture will be replaced by a tick if the entry was set to checkable with menuSetCheck.

### `menuSetShortcut` [A3 2.02]
- `menuSetShortcut [idc, path, shortcut]` -> `Nothing` (idc: Number, path: Tree View Path, shortcut: Number)
- `control menuSetShortcut [path, shortcut]` -> `Nothing` (control: Control, path: Tree View Path, shortcut: Number)
Sets shortcut of given menu strip entry.

### `menuSetText` [A3 2.02]
- `menuSetText [idc, path, text]` -> `Nothing` (idc: Number, path: Tree View Path, text: String)
- `control menuSetText [path, text]` -> `Nothing` (control: Control, path: Tree View Path, text: String)
Sets text of given menu strip entry.

### `menuSetURL` [A3 2.02]
- `menuSetURL [idc, path, link]` -> `Nothing` (idc: Number, path: Tree View Path, link: String)
- `control menuSetURL [path, link]` -> `Nothing` (control: Control, path: Tree View Path, link: String)
Sets weblink (URL) of given menu strip entry, subject to `allowedHTMLLoadURIs[]` whitelisting in CfgCommands config.

### `menuSetValue` [A3 1.56]
- `menuSetValue [idc, path, value]` -> `Nothing` (idc: Number, path: Tree View Path, value: Number)
- `control menuSetValue [path, value]` -> `Nothing` (control: Control, path: Tree View Path, value: Number)
Sets new value into menu entry on given path.

### `menuShortcut` [A3 1.56]
- `menuShortcut [idc, path]` -> `Number` (idc: Number, path: Tree View Path)
- `control menuShortcut path` -> `Number` (control: Control, path: Tree View Path)
Returns shortcut related to menu entry on given path in form of a bitflag. To get the shortcut text use menuShortcutText.

### `menuShortcutText` [A3 1.56 | BROKEN]
*Also in: Broken Commands*
- `menuShortcutText [idc, path]` -> `String` (idc: Number, path: Tree View Path)
- `control menuShortcutText path` -> `String` (control: Control, path: Tree View Path)
Returns a string containing shortcut text for menu item on the given path.

### `menuSize` [A3 1.56]
- `menuSize [idc, path]` -> `Number` (idc: Number, path: Tree View Path)
- `control menuSize path` -> `Number` (control: Control, path: Tree View Path)
Returns how many sub entries is in item on given path.

### `menuSort` [A3 1.56]
- `menuSort [idc, path, sortOrder]` -> `Nothing` (idc: Number, path: Tree View Path, sortOrder: Boolean)
- `control menuSort [path, sortOrder]` -> `Nothing` (control: Control, path: Tree View Path, sortOrder: Boolean)
Sorts subentries of item on given path by their text.

### `menuText` [A3 1.56]
- `menuText [idc, path]` -> `String` (idc: Number, path: Tree View Path)
- `control menuText path` -> `String` (control: Control, path: Tree View Path)
Returns current text set in menu entry on given path.

### `menuURL` [A3 1.56]
- `menuURL [idc, path]` -> `String` (idc: Number, path: Tree View Path)
- `control menuURL path` -> `String` (control: Control, path: Tree View Path)
Returns current URL set in entry on given path.

### `menuValue` [A3 1.56]
- `menuValue [idc, path]` -> `Number` (idc: Number, path: Tree View Path)
- `control menuValue path` -> `Number` (control: Control, path: Tree View Path)
Returns current value set in menu entry on given path.


## GUI Control - Object

### `ctrlAnimateModel` [A3 1.84]
- `control ctrlAnimateModel [source, phase, speed]` -> `Nothing` (control: Control, source: String, phase: Number, speed?: Boolean | Number=false)
Process an animation of 3D Arma: GUI Configuration. Command uses name defined by source property and works similar like animateSource command.

### `ctrlAnimationPhaseModel` [A3 1.84]
- `control ctrlAnimationPhaseModel source` -> `Number` (control: Control, source: String)
Returns current animation phase of given source. Similar to animationSourcePhase.

### `ctrlModel` [A3 1.32]
- `ctrlModel control` -> `String` (control: Control)
Returns model used in 3D-Dialog.

### `ctrlModelDirAndUp` [A3 1.32]
- `ctrlModelDirAndUp control` -> `Array<Vector3D>` (control: Control)
Returns vectorDir and vectorUp of the model used in 3D-Dialogs. Returns [[],[]] if control is null.

### `ctrlModelScale` [A3 1.32]
*Also in: GUI Control - Positioning*
- `ctrlModelScale control` -> `Number` (control: Control)
Returns 3D control model scale.

### `ctrlModelVectorSide` [A3 2.18]
- `ctrlModelVectorSide control` -> `Vector3D` (control: Control)
Get the provided control model's vectorSide in 3D-Dialogs.

### `ctrlSetModel` [A3 1.32]
- `control ctrlSetModel model` -> `Nothing` (control: Control, model: String)
Sets model for 3D-Dialogs (see Arma 3: createSimpleObject/objects for a p3d models' list).

### `ctrlSetModelDirAndUp` [A3 1.32]
- `control ctrlSetModelDirAndUp dirAndUp` -> `Nothing` (control: Control, dirAndUp: Array)
Sets orientation of 3D control model. It is similar to setVectorDirAndUp command for an object.

### `ctrlSetModelScale` [A3 1.32]
*Also in: GUI Control - Positioning*
- `control ctrlSetModelScale scale` -> `Nothing` (control: Control, scale: Number)
Sets 3D control model scale


## GUI Control - Positioning

### `ctrlAngle` [A3 1.52]
- `ctrlAngle control` -> `Array` (control: Control)
Gets rotation info of a control set as `ST_PICTURE`. Supported control types: - CT_STATIC - Arma 3 v2.10 CT_ACTIVETEXT

### `ctrlMousePosition` [A3 2.00]
- `ctrlMousePosition control` -> `Position2D` (control: Control)
Returns position of the mouse on the screen relative to UI Control in UI coordinates. Also works within CT_CONTROLS_GROUPs. In that case, returned position is relative to the position of the group.

### `ctrlPosition` [A3 0.50]
- `ctrlPosition controlName` -> `Array<Number>` (controlName: Control)
Returns the current position of 2D control as `[x, y, w, h]` array. For 3D control it returns relative `[x, z, y]`. If the control is within a CT_CONTROLS_GROUP, the returned position will be relative to the group's position. If the control is a CT_CONTROLS_TABLE header or row the returned position is relative to the table's position.

### `ctrlScale` [A3 0.50]
- `ctrlScale control` -> `Number` (control: Control)
Returns the current scale of the control.

### `ctrlSetMousePosition` [A3 2.02]
- `control ctrlSetMousePosition [x, y]` -> `Nothing` (control: Control, x: Number, y: Number)
Similar to setMousePosition but relative to the given control.

### `ctrlSetPixelPrecision` [A3 1.82]
- `control ctrlSetPixelPrecision mode` -> `Nothing` (control: Control, mode: Number | String)
Switches mode of pixel precision (rounding) in a given control interface.

### `ctrlSetPosition` [A3 0.50]
- `controlName ctrlSetPosition [x, y]` -> `Nothing` (controlName: Control, x: Number, y: Number)
- `controlName ctrlSetPosition [x, y, w, h]` -> `Nothing` (controlName: Control, x: Number, y: Number, w: Number, h: Number)
- `controlName ctrlSetPosition [x, z, y]` -> `Nothing` (controlName: Control, x: Number, z: Number, y: Number)
Sets wanted position and size for 2D control animation. Width and height are optional. ctrlCommit is required to complete the operation. For 3D control, param is relative `[x, z, y]` and no ctrlCommit is required as it cannot be animated. If target control is inside a CT_CONTROLS_GROUP, the position needs to be relative to it. IMPORTANT: This command doesn't work well with CT_MAP control. Use ctrlMapSetPosition instead.

### `ctrlSetPositionH` [A3 1.92]
- `control ctrlSetPositionH h` -> `Nothing` (control: Control, h: Number)
Sets the height of a 2D control. ctrlCommit is required to complete the operation.

### `ctrlSetPositionW` [A3 1.92]
- `control ctrlSetPositionW w` -> `Nothing` (control: Control, w: Number)
Sets the width of a 2D control. ctrlCommit is required to complete the operation.

### `ctrlSetPositionX` [A3 1.92]
- `control ctrlSetPositionX x` -> `Nothing` (control: Control, x: Number)
Sets horizontal position (x) of the 2D control. ctrlCommit is required to complete the operation.

### `ctrlSetPositionY` [A3 1.92]
- `control ctrlSetPositionY y` -> `Nothing` (control: Control, y: Number)
Sets vertical position (y) of a 2D control. ctrlCommit is required to complete the operation.

### `ctrlSetScale` [A3 0.50]
- `control ctrlSetScale scale` -> `Nothing` (control: Control, scale: Number)
Sets scale of a control. Top left corner remains same. This command requires ctrlCommit.

### `getMousePosition` [A3 1.54]
- `getMousePosition` -> `Position2D`
Returns mouse position in UI coordinates.

### `pixelGrid` [A3 1.60]
- `pixelGrid` -> `Number`
Returns grid size based on screen resolution, UI size and configs: uiScaleFactor, uiScaleMaxGrids.

### `pixelGridBase` [A3 1.62]
- `pixelGridBase` -> `Number`
Returns grid size based on screen resolution.

### `pixelGridNoUIScale` [A3 1.62]
- `pixelGridNoUIScale` -> `Number`
Returns grid size based on screen resolution and configs: `uiScaleFactor`, `uiScaleMaxGrids`. As mentioned in the name of this command, **the user interface scale is ignored**.

### `pixelH` [A3 1.60]
- `pixelH` -> `Number`
Returns the height of one pixel for current resolution.

### `pixelW` [A3 1.60]
- `pixelW` -> `Number`
Returns width of one pixel for current resolution.

### `safeZoneH` [A3 0.50]
- `safeZoneH` -> `Number`
Returns the height of the screen in screen measurement units. Taken from top left corner of the default viewport (0,0) of the screen and going in the same direction as the Y axis, the value will be positive but resulting Y will end up beyond the bottom border. Therefore in order to calculate Y of the bottom screen border, the length of safeZoneY must be subtracted from safeZoneH, but because it is negative, it must be added instead. `_screenBottomBorderY = safeZoneH + safeZoneY`. The measurement units depend on the current screen resolution getResolution. See also SafeZone.

### `safeZoneW` [A3 0.50]
- `safeZoneW` -> `Number`
Returns the width of the screen in screen measurement units. Taken from top left corner of the default viewport (0,0) of the screen and going in the same direction as the X axis, the value will be positive but resulting X will end up beyond the right border. Therefore in order to calculate X of the right screen border, the length of safeZoneX must be subtracted from safeZoneW, but because it is negative, it must be added instead. `_screenRightBorderX = safeZoneW + safeZoneX`. The measurement units depend on the current screen resolution getResolution. See also SafeZone.

### `safeZoneWAbs` [A3 0.50]
- `safeZoneWAbs` -> `Number`
Returns absolute safeZoneW including all monitors.

### `safeZoneX` [A3 0.50]
- `safeZoneX` -> `Number`
Returns the X of the left border of the screen, which is also a distance in screen measurement units from top left corner of the default viewport (0,0) of the screen to the left border of the screen. Since it is going in opposite way of the X axis, the value is negative. The measurement units depend on the current screen resolution getResolution. See also SafeZone.

### `safeZoneXAbs` [A3 0.50]
- `safeZoneXAbs` -> `Number`
Returns absolute safeZoneX including all monitors.

### `safeZoneY` [A3 0.50]
- `safeZoneY` -> `Number`
Returns the Y of the top border of the screen, which is also a distance in screen measurement units from top left corner of the default viewport (0,0) of the screen to the top border of the screen. Since it is going in opposite way of the Y axis, the value is negative. The measurement units depend on the current screen resolution getResolution. See also SafeZone.

### `setMousePosition` [A3 0.50]
- `setMousePosition [x, y]` -> `Nothing` (x: Number, y: Number)
Moves mouse pointer to specified position on the screen. **x** and **y** could be any number, but will be clipped so mouse never leaves the screen area.

**Also in this group:** `ctrlModelScale` *(see GUI Control - Object)*, `ctrlSetModelScale` *(see GUI Control - Object)*, `getResolution` *(see System)*


## GUI Control - Tree View

### `tvAdd` [A3 0.74]
- `tvAdd [idc, pathParent, text]` -> `Number` (idc: Number, pathParent: Tree View Path, text: String)
- `control tvAdd [pathParent, text]` -> `Number` (control: Control, pathParent: Tree View Path, text: String)
Adds an item with given text to Tree View control. The position on Tree View where to add the item and the actual path to this item once added are different. If item is added to existing item, then parent item path is used. If no parent exists, empty array [] is used. See Tree View Path for more information.

### `tvClear` [AL EL | A3 0.74]
- `tvClear idc` -> `Nothing` (idc: Number)
- `tvClear control` -> `Nothing` (control: Control)
Removes all items from Tree View with given idc.

### `tvCollapse` [AL EL | A3 0.74]
- `tvCollapse [idc, path]` -> `Nothing` (idc: Number, path: Tree View Path)
- `control tvCollapse path` -> `Nothing` (control: Control, path: Tree View Path)
Collapses tree item pointed to by the path. IDC means id of parent Tree View.

### `tvCollapseAll` [AL EL | A3 0.74]
- `tvCollapseAll idc` -> `Nothing` (idc: Number)
- `tvCollapseAll control` -> `Nothing` (control: Control)
Collapses all tree items for the given Tree View.

### `tvCount` [AL EL | A3 0.74]
- `tvCount [idc, path]` -> `Number` (idc: Number, path: Array<Number>)
- `ctrl tvCount path` -> `Number` (ctrl: Control, path: Array<Number>)
Returns children count on given path. IDC means id of parent Tree View.

### `tvCurSel` [AL EL | A3 0.74]
- `tvCurSel idc` -> `Tree View Path` (idc: Number)
- `tvCurSel control` -> `Tree View Path` (control: Control)
Returns path to currently selected item. IDC means id of parent Tree View.

### `tvData` [A3 0.74]
- `tvData [idc, path]` -> `String` (idc: Number, path: Tree View Path)
- `control tvData path` -> `String` (control: Control, path: Tree View Path)
Returns string data from item on given path. IDC means id of parent CT_TREE.

### `tvDelete` [AL EL | A3 0.74]
- `tvDelete [idc, path]` -> `Nothing` (idc: Number, path: Tree View Path)
- `control tvDelete path` -> `Nothing` (control: Control, path: Tree View Path)
Removes an item with given Tree View Path from Tree View. IMPORTANT: The paths of other items on the same branch after delete operation are updated accordingly; therefore, when deleting multiple entries, start with the one with the highest index and proceed in reverse order.

### `tvExpand` [AL EL | A3 0.74]
- `tvExpand [idc, path]` -> `Nothing` (idc: Number, path: Tree View Path)
- `control tvExpand path` -> `Nothing` (control: Control, path: Tree View Path)
Expands tree item pointed to by the path. IDC means id of parent Tree View.

### `tvExpandAll` [AL EL | A3 0.74]
- `tvExpandAll idc` -> `Nothing` (idc: Number)
- `tvExpandAll control` -> `Nothing` (control: Control)
Expands all tree items for the given Tree View.

### `tvIsSelected` [A3 2.02]
- `control tvIsSelected path` -> `Boolean` (control: Control, path: Tree View Path)
Returns true if given treeview item is selected.

### `tvPicture` [AL EL | A3 0.74]
- `tvPicture [idc, path]` -> `String` (idc: Number, path: Tree View Path)
- `ctrl tvPicture path` -> `String` (ctrl: Control, path: Tree View Path)
Returns name of picture from item pointed to by path. IDC means id of parent Tree View.

### `tvPictureRight` [A3 1.00]
- `tvPictureRight [idc, path]` -> `String` (idc: Number, path: Tree View Path)
- `ctrl tvPictureRight path` -> `String` (ctrl: Control, path: Tree View Path)
Returns the right picture of a CT_TREE on given path.

### `tvSelection` [A3 2.02]
- `tvSelection control` -> `Tree View Path` (control: Control)
Returns array of paths to selected items.

### `tvSetColor` [A3 0.74]
- `control tvSetColor [path, color]` -> `Nothing` (control: Control, path: Tree View Path, color: Color)
Sets text color on given Tree View Item

### `tvSetCurSel` [A3 0.74]
- `tvSetCurSel [idc, path]` -> `Nothing` (idc: Number, path: Array<Number>)
- `control tvSetCurSel path` -> `Nothing` (control: Control, path: Array<Number>)
Sets cursor to given item on given path. IDC means id of parent Tree View. To deselect all items use [-1] for the path param (*available since Arma 3 v1.56*)

### `tvSetData` [AL EL | A3 0.74]
- `tvSetData [idc, path, data]` -> `Nothing` (idc: Number, path: Tree View Path, data: String)
- `ctrl tvSetData [path, data]` -> `Nothing` (ctrl: Control, path: Tree View Path, data: String)
Sets string data to item on given path. IDC means id of parent Tree View.

### `tvSetPicture` [A3 0.74]
- `tvSetPicture [idc, path, name]` -> `Nothing` (idc: Number, path: Tree View Path, name: String)
- `control tvSetPicture [path, name]` -> `Nothing` (control: Control, path: Tree View Path, name: String)
Sets picture to item selected by path. IDC means id of parent Tree View. Name is picture name. The picture is searched in the mission directory. NOTE: - Adding pictures to lists is very slow. In order to prevent the filling of the list to be slowed down, add the pictures in a **scheduled** environment - See Example 3. One drawback of this method is that sorting the entries is not easily possible. - If not all items have a picture but you still want them to be aligned at the front, use a Procedural Texture that is transparent `#(rgb,32,32,3)color(1,1,1,0)`.

### `tvSetPictureColor` [AL EL | A3 0.74]
- `tvSetPictureColor [idc, path, color]` -> `Nothing` (idc: Number, path: Tree View Path, color: Color)
- `ctrl tvSetPictureColor [path, color]` -> `Nothing` (ctrl: Control, path: Tree View Path, color: Color)
Sets the colour of the picture (set via tvSetPicture) under the specified tree view path.

### `tvSetPictureColorDisabled` [A3 1.62]
- `control tvSetPictureColorDisabled [path, color]` -> `Nothing` (control: Control, path: Tree View Path, color: Color)
Sets the color of left picture of a tree item defined by path when that item is disabled.

### `tvSetPictureColorSelected` [A3 1.62]
- `control tvSetPictureColorSelected [path, color]` -> `Nothing` (control: Control, path: Array<Number>, color: Color)
Sets the color of the left picture of a tree item defined by path when item is selected

### `tvSetPictureRight` [A3 1.62]
- `tvSetPictureRight [idc, path, name]` -> `Nothing` (idc: Number, path: Tree View Path, name: String)
- `control tvSetPictureRight [path, name]` -> `Nothing` (control: Control, path: Tree View Path, name: String)
Sets right picture on the tree view item defined by path.

### `tvSetPictureRightColor` [A3 1.62]
- `tvSetPictureRightColor [idc, path, color]` -> `Nothing` (idc: Number, path: Tree View Path, color: Color)
- `control tvSetPictureRightColor [path, color]` -> `Nothing` (control: Control, path: Tree View Path, color: Color)
Sets color of the right picture on the tree view item defined by path

### `tvSetPictureRightColorDisabled` [A3 1.62]
- `control tvSetPictureRightColorDisabled [path, color]` -> `Nothing` (control: Control, path: Tree View Path, color: Color)
Sets the color of the right picture of a tree item defined by path when item is disabled

### `tvSetPictureRightColorSelected` [A3 1.62]
- `control tvSetPictureRightColorSelected [path, color]` -> `Nothing` (control: Control, path: Tree View Path, color: Color)
Sets the color of the right picture of a tree item defined by path when item is selected

### `tvSetSelectColor` [A3 1.00]
- `ctrl tvSetSelectColor [path, color]` -> `Nothing` (ctrl: Control, path: Array<Number>, color: Color)
Sets the select color of given path.

### `tvSetSelected` [A3 2.02]
- `control tvSetSelected [path, selected]` -> `Nothing` (control: Control, path: Tree View Path, selected: Boolean)
Sets the selection state of given treeview item in multi-select control.

### `tvSetText` [A3 1.56]
- `tvSetText [idc, path, text]` -> `Nothing` (idc: Number, path: Array<Number>, text: String)
- `control tvSetText [path, text]` -> `Nothing` (control: Control, path: Array<Number>, text: String)
Sets string text to item on given path. IDC means id of parent Tree View.

### `tvSetTooltip` [AL EL | A3 0.74]
- `tvSetTooltip [idc, path, text]` -> `Nothing` (idc: Number, path: Tree View Path, text: String)
- `ctrl tvSetTooltip [path, text]` -> `Nothing` (ctrl: Control, path: Tree View Path, text: String)
Sets the tooltip text associated with the specified tree view path.

### `tvSetValue` [AL EL | A3 0.74]
- `tvSetValue [idc, path, val]` -> `Nothing` (idc: Number, path: Array<Number>, val: Number)
- `ctrl tvSetValue [path, val]` -> `Nothing` (ctrl: Control, path: Array<Number>, val: Number)
Sets scalar data to item on given path. IDC means id of parent Tree View. If the given value is not integer, it will be converted to integer

### `tvSort` [A3 0.74]
- `control tvSort [path, reversed]` -> `Nothing` (control: Control, path: Tree View Path, reversed?: Boolean=false)
- `tvSort [idc, path, reversed]` -> `Nothing` (idc: Number, path: Tree View Path, reversed?: Boolean=false)
Sorts all children of given path. Text of Tree View entries is used for sorting.

### `tvSortAll` [A3 2.02]
- `control tvSortAll [path, reversed]` -> `Nothing` (control: Control, path: Tree View Path, reversed: Boolean)
Sorts all children, including trees deriving from given path. Text of Tree View entries is used for sorting.

### `tvSortByValue` [A3 0.74]
- `control tvSortByValue [path, ascending]` -> `Nothing` (control: Control, path: Tree View Path, ascending?: Boolean=false)
- `tvSortByValue [idc, path, ascending]` -> `Nothing` (idc: Number, path: Tree View Path, ascending?: Boolean=false)
Sorts all children of given path. Value of Tree View entries is used for sorting. tvSetValue can be used to set the value for a given path.

### `tvSortByValueAll` [A3 2.02]
- `control tvSortByValueAll [path, reversed]` -> `Nothing` (control: Control, path: Tree View Path, reversed: Boolean)
Sorts all children, including trees deriving from given path. Value of Tree View entries is used for sorting.

### `tvText` [A3 0.74]
- `tvText [idc, path]` -> `String` (idc: Number, path: Array<Number>)
- `control tvText path` -> `String` (control: Control, path: Array<Number>)
Returns shown text in the item on given path. IDC means id of parent Tree View.

### `tvTooltip` [AL EL | A3 0.74]
- `tvTooltip [idc, path]` -> `String` (idc: Number, path: Tree View Path)
- `ctrl tvTooltip path` -> `String` (ctrl: Control, path: Tree View Path)
Gets the tooltip text associated with the specified tree view path.

### `tvValue` [AL EL | A3 0.74]
- `tvValue [idc, path]` -> `Number` (idc: Number, path: Array<Number>)
- `ctrl tvValue path` -> `Number` (ctrl: Control, path: Array<Number>)
Returns numeric value set for given tree view path.


## HashMap

### `createHashMap` [A3 2.02]
- `createHashMap` -> `HashMap`
Creates a new empty HashMap.

### `createHashMapFromArray` [A3 2.02]
*Also in: Arrays*
- `createHashMapFromArray [[key1, value1], [key2, value2], ...]` -> `HashMap` (keyN: HashMapKey, valueN: Anything)
- `keys createHashMapFromArray values` -> `HashMap` (keys: Array<HashMapKey>, values: Array<Anything>) [since arma3 2.04]
Creates a new HashMap and initializes it from a key-value pair array

### `createHashMapObject` [A3 2.14]
- `createHashMapObject [classDefinition, constructorArguments]` -> `HashMap` (classDefinition: HashMap | Array<Array>, constructorArguments?: Anything=Nothing)
Create a HashMap with an [Object-Oriented Programming](https://en.wikipedia.org/wiki/Object-oriented_programming) behaviour. Inside a object, Methods (if they are called correctly, either by engine or via call - Syntax 3) will have the objects instance inside the `_self` variable. The Destructor ("#delete" method) will be executed when the last reference to the objects variable gets deleted. (Except when the mission is ended and all variables are deleted at once) Inheritance: HashMap objects support a simple form of Inheritance. It behaves similar to the merge command with overwriteExisting enabled. Sub-class methods and properties with same name, overwrite their Base-class values. Constructor/Destructor/Clone methods will be merged together and executed in sequence. Flags entry will use overwrite behaviour.

### `get` [A3 2.02]
- `hashMap get key` -> `Anything | Nothing` (hashMap: HashMap, key: HashMapKey)
Retrieves a value out of a HashMap after looking it up by its key.

### `getOrDefault` [A3 2.02]
- `hashMap getOrDefault [key, defaultValue, setDefault]` -> `Anything` (hashMap: HashMap, key: HashMapKey, defaultValue?: Anything=nil, setDefault?: Boolean=false)
Retrieves a value out of a HashMap after looking it up by its key. When the HashMap doesn't contain the key, the default value is returned

### `getOrDefaultCall` [A3 2.12]
- `hashMap getOrDefaultCall [key, code, set]` -> `Anything` (hashMap: HashMap, key: HashMapKey, code?: Code=nil, set?: Boolean=false)
Retrieves a value from the HashMap for the given 'key', executes given 'code' if key was not found and returns result. Additionally sets key to the code result value if *set* is true.

### `hashValue` [A3 2.06]
- `hashValue value` -> `String` (value: Array | Boolean | Code | Config | Group | HashMap | Namespace | NaN | Number | Object | Script Handle | Side | String)
Processes provided *value*'s hash, and encodes it using [Base64](https://en.wikipedia.org/wiki/Base64). The hash algorithm is [FNV-1A 64bit](https://en.wikipedia.org/wiki/Fowler%E2%80%93Noll%E2%80%93Vo_hash_function). NOTE: A hash value remains the same between game restarts but for Object and Group type, their hash being based on their netId.

### `insert` [A3 2.02]
*Also in: Arrays, Strings*
- `array insert [index, valuesToInsert, onlyIfUnique]` -> `Nothing` (array: Array<Anything>, index: Number, valuesToInsert: Array<Anything>, onlyIfUnique?: Boolean=false)
- `string insert [index, substring]` -> `String` (string: String, index: Number, substring: String)
- `hashMap insert [[key1, value1], [key2, value2], ...]` -> `Nothing` (hashMap: HashMap, keyN: HashMapKey, valueN: Anything) [since arma3 2.04]
- `hashMap insert [splitArray, [keysAndValues]]` -> `Nothing` (hashMap: HashMap, splitArray: Boolean, keysAndValues: Array) [since arma3 2.04]
Inserts multiple values into Array/String/HashMap. The String variant also supports forceUnicode. In the event of a HashMap, values, if they already exist, are replaced.

### `keys` [A3 2.02]
- `keys hashMap` -> `Array<Anything>` (hashMap: HashMap)
Retrieves a list of all keys in a HashMap.

### `merge` [A3 2.02]
- `hashMap1 merge hashMap2` -> `Nothing` (hashMap1: HashMap, hashMap2: HashMap)
- `hashMap1 merge [hashMap2, overwriteExisting]` -> `Nothing` (hashMap1: HashMap, hashMap2: HashMap, overwriteExisting?: Boolean=false)
Merges two HashMaps.

### `values` [A3 2.04]
- `values hashmap` -> `Array` (hashmap: HashMap)
Returns all values stored in the given HashMap. The order of the returned Array corresponds to the order of the Array returned by the keys command.

**Also in this group:** `+` (op: `+`) *(see Math)*, `apply` *(see Arrays)*, `count` *(see Arrays)*, `deleteAt` *(see Arrays)*, `forEach` *(see Program Flow)*, `in` *(see Strings)*, `set` *(see Arrays)*, `toArray` *(see Arrays)*


## High Command

### `addGroupIcon` [AG EL | A3 0.50]
- `group addGroupIcon [iconClass, offset]` -> `Number` (group: Group, iconClass: String, offset?: Array<Number>=[0,0])
Adds icon to a group leader. Returns icon ID, Control icons visibility with setGroupIconsVisible. Since Arma 3 v2.22 the offset can be set separately for 2d and 3d.

### `clearGroupIcons` [A3 0.50]
- `clearGroupIcons group` -> `Nothing` (group: Group)
Removes all icons from group.

### `getGroupIcon` [AG | A3 0.50]
- `group getGroupIcon id` -> `Array` (group: Group, id: Number)
Get group icon properties. Since Arma 3 v2.22 command also returns 3d offsets.

### `getGroupIconParams` [A3 0.50]
- `getGroupIconParams group` -> `Array` (group: Group)
Returns group icons params used for command bar drawing such as color, text, scale, visibility, waypoint visibility, waypoint color.

### `getGroupIcons` [AG | A3 0.50]
- `getGroupIcons group` -> `Array` (group: Group)
Returns all group icons. Since Arma 3 v2.22 command also returns 3d offsets.

### `groupIconSelectable` [A3 0.50]
- `groupIconSelectable` -> `Boolean`
Returns whether or not group icons raise onGroupIconClick, onGroupIconOverEnter and onGroupIconOverLeave events.

### `groupIconsVisible` [A3 0.50]
- `groupIconsVisible` -> `Array`
Returns array with group icons visibility. A getter for setGroupIconsVisible

### `hcAllGroups` [A3 0.50]
- `hcAllGroups unit` -> `Array<Group>` (unit: Object)
Returns selected groups in high command.

### `hcGroupParams` [A3 0.50]
- `unit hcGroupParams group` -> `Array` (unit: Object, group: Group)
Returns parameters describing group in high command bar. Return value is array in format [groupName, teamName] or [] if error. Possible values for team name: - `"teammain"` (default) - `"teamred"` - `"teamgreen"` - `"teamblue"` - `"teamyellow"`

### `hcLeader` [A3 0.50]
- `hcLeader group` -> `Object` (group: Group)
Returns group's high command commander.

### `hcRemoveAllGroups` [A3 0.50]
- `hcRemoveAllGroups unit` -> `Nothing` (unit: Object)
Remove all groups from unit's high command bar.

### `hcRemoveGroup` [A3 0.50]
- `unit hcRemoveGroup group` -> `Nothing` (unit: Object, group: Group)
Removes group from unit's high command bar.

### `hcSelected` [A3 0.50]
- `hcSelected unit` -> `Array<Group>` (unit: Object)
Returns selected groups in high command.

### `hcSelectGroup` [A3 0.50]
- `unit hcSelectGroup array` -> `Nothing` (unit: Object, array: Array<Group>)
Select given group in high command bar.

### `hcSetGroup` [A3 0.50]
- `unit hcSetGroup [group, groupName, team]` -> `Nothing` (unit: Object, group: Group, groupName?: String, team?: String="teamMain")
Add group to unit's high command bar. NOTE: The previous HC leader should be removed before adding the new one (see **Example 3**).

### `hcShowBar` [A3 0.50]
- `hcShowBar bool` -> `Nothing` (bool: Boolean)
Shows or hides high command bar. There must be some groups under HC command to show HC bar. NOTE: **Arma 3:** Since Arma 3 v1.94 this command returns Nothing as it should

### `hcShownBar` [A3 0.50]
- `hcShownBar` -> `Boolean`
Return whether the High Command bar is shown/active.

### `onGroupIconClick` [A3 0.50]
*Also in: Event Handlers*
- `onGroupIconClick command` -> `Nothing` (command: String | Code)
Defines an action performed when player clicked on group marker (3D or in a map). The code executed once. This EH, unlike onGroupIconOverEnter and onGroupIconOverLeave, has one more param which returns 1 if RMB was pressed, 0 otherwise. NOTE: **Arma 3:** Since Arma 3 v1.58 a Mission Event Handler exists and should be used.

### `onGroupIconOverEnter` [A3 0.50]
*Also in: Event Handlers*
- `onGroupIconOverEnter command` -> `Nothing` (command: String | Code)
Defines an action performed when player moves pointer over group marker (3D or in a map). The code will execute continuously while pointer is over icon. NOTE: **Arma 3:** Since Arma 3 v1.58 a Mission Event Handler exists and should be used.

### `onGroupIconOverLeave` [A3 0.50]
*Also in: Event Handlers*
- `onGroupIconOverLeave command` -> `Nothing` (command: String | Code)
Defines an action performed when pointer, previously positioned over icon, is moved away from it (3D or in a map). The code is executed once. NOTE: **Arma 3:** Since Arma 3 v1.58 a Mission Event Handler exists and should be used.

### `onHCGroupSelectionChanged` [A3 0.50]
*Also in: Event Handlers*
- `onHCGroupSelectionChanged code` -> `Nothing` (code: String | Code)
Defines an action performed when high command group selection has been changed. Command receives 2 variables: - _group: Group - last selected/deselected group - _isSelected: Boolean - new selection state of the specific group The code is executed on every hc group selection change until it is replaced or removed (see Example 3). IMPORTANT: Using the command again will **overwrite** the previously set code. NOTE: Since Arma 3 v1.58 a stackable version of this EH is available: HCGroupSelectionChanged

### `removeGroupIcon` [A3 0.50]
- `group removeGroupIcon iconID` -> `Nothing` (group: Group, iconID: Number)
Remove icon with given ID from group.

### `setGroupIcon` [A3 0.50]
- `group setGroupIcon [id, icon, offset]` -> `Nothing` (group: Group, id: Number, icon: String, offset?: Array<Number>=[0,0])
Sets group icon properties. Since Arma 3 v2.22 the offset can be set separately for 2d and 3d.

### `setGroupIconParams` [AG EL | A3 0.50]
- `group setGroupIconParams properties` -> `Nothing` (group: Group, properties: Array)
Set group icons parameters.

### `setGroupIconsSelectable` [A3 0.50]
- `setGroupIconsSelectable selectable` -> `Nothing` (selectable: Boolean)
Sets if group icons raise onGroupIconClick, onGroupIconOverEnter and onGroupIconOverLeave events.

### `setGroupIconsVisible` [EL | A3 0.50]
- `setGroupIconsVisible [showOnMap, showOnHUD]` -> `Nothing` (showOnMap: Boolean, showOnHUD: Boolean)
Sets if group icons added with addGroupIcon are visible on map and in the HUD.

**Also in this group:** `onCommandModeChanged` *(see Event Handlers)*


## Interaction

### `action` [EG | A3 0.50]
- `unit action actionArray` -> `Nothing` (unit: Object, actionArray: Array)
- `action actionArray` -> `Nothing` (actionArray: Array) [since arma3 2.10]
Make a unit perform an action. See Category:Actions for action names and syntaxes. NOTE: **Arma 3:** Since Arma 3 2.18 it is possible to use actionNow to perform some actions immediately without any animation. However, note that some actions do require animations (for example, opening inventory while on foot), otherwise they will get cancelled. NOTE: - in singleplayer, when user Alt-Tabs the simulation is paused and so the action will also halt until user returns to the game. For example, `player action ["GetInDriver", car];` executed while user is Alt-Tabbed will result in the user seeing the action happening when he returns to the game screen. This does not happen in Multiplayer. - the alternative syntax creates a temporary Logic entity in place of *unit*.

### `actionIDs` [AG EL | A3 1.64]
- `actionIDs entity` -> `Array<Number>` (entity: Object)
Lists the user actions currently on an entity, so they can be inspected with actionParams, changed with setUserActionText or removed with removeAction without keeping track of the IDs addAction returned.

### `actionKeys` [A3 0.50]
- `actionKeys userAction` -> `Array<Number>` (userAction: String)
- `actionKeys [userAction]` -> `Array<String>` (userAction: String) [since arma3 2.08]
Returns Array containing dikCodes of keys, buttons and combos assigned to the given user action. Action names could be found in config class ControllerSchemes or user action names or user profile, for example: `keyWatch[] = { 24 };` To retrieve the value, use the property name without 'key': `actionKeys "Watch"; // 24` In addition, some of the actions are also listed in here: inputAction/actions

### `actionKeysEx` [A3 2.10]
- `actionKeysEx userAction` -> `Array<Array>` (userAction: String)
Gives a broken down version of actionKeys return. Returns an Array containing the breakdowns of the dikCodes of keys, buttons and combos assigned to the given user action. Action names can be found in config class ControllerSchemes or user action names or user profile (see Example 1). In addition, some of the actions are also listed here: inputAction/actions The Key Device can be one of several types: - `"KEYBOARD"` - `"MOUSE_BUTTON"` - `"MOUSE_AXIS"` - `"JOYSTICK_BUTTON"` - `"JOYSTICK_AXIS"` - `"JOYSTICK_POV"` - `"XINPUT"` - (Xbox) Controller Input - `"TRACKER"` - Motion Tracking (TrackIR, Tobii etc)

### `actionKeysImages` [A3 0.50]
- `actionKeysImages userAction` -> `Structured Text` (userAction: String)
- `actionKeysImages [userAction, maxKeys]` -> `Structured Text` (userAction: String, maxKeys: Number)
Returns a list of button images or names assigned to the given user action. A maximum of *maxKeys* keys is listed. You can find the action names in the ControllerSchemes config class or user action names.

### `actionKeysNames` [A3 0.50]
- `actionKeysNames userAction` -> `String` (userAction: String)
- `actionKeysNames [userAction, maxKeys, inputDevicePriority]` -> `String` (userAction: String, maxKeys: Number, inputDevicePriority: String)
Returns a list of button names assigned to the given user action. Action names can be found in config class `ControllerSchemes` or user action names.

### `actionKeysNamesArray` [A3 0.50]
- `actionKeysNamesArray userAction` -> `Array<String>` (userAction: String)
- `actionKeysNamesArray [userAction, maxKeys, inputDevicePriority]` -> `Array<String>` (userAction: String, maxKeys: Number, inputDevicePriority?: String)
Returns a list of button names assigned to the given user action. You can find the action names in config class ControllerSchemes or user action names.

### `actionName` [A3 0.50]
- `actionName action` -> `String` (action: String)
Returns localized name of action.

### `actionNow` [EG | A3 2.18]
- `unit actionNow actionArray` -> `Nothing` (unit: Object, actionArray: Array)
Make a unit perform an action immediately (without any animation/pre-processing). See the action command for more information.

### `actionParams` [A3 1.64]
- `entity actionParams id` -> `Array` (entity: Object, id: Number)
Returns Array with params for given user action id (similar to addAction param array).

### `addAction` [AG EL | A3 0.50]
- `object addAction [title, script, arguments, priority, showWindow, hideOnUse, shortcut, condition, radius, unconscious, selection, memoryPoint]` -> `Number` (object: Object, title: String, script: String | Code, arguments?: Anything=nil, priority?: Number=1.5, showWindow?: Boolean=true, hideOnUse?: Boolean=true, shortcut?: String="", condition?: String="true", radius?: Number=50, unconscious?: Boolean=false, selection?: String="", memoryPoint?: String="")
Adds an entry to the action menu of an object. The action can only be activated when in proximity to the object **and** looking at it. Adding an action to the player makes that action available to the player at all times. For event handling of user interaction see inGameUISetEventHandler.

### `commandingMenu` [A3 0.50]
- `commandingMenu` -> `String`
Returns the name of the topmost commanding menu or "" if the menu is closed. For action menu visibility check see isActionMenuVisible. See Notes for Arma 2/Arma 3 structure.

### `disableUserInput` [EL | A3 0.50]
- `disableUserInput state` -> `Nothing` (state: Boolean)
Disables or enables the keyboard and mouse input. Usually used during cutscenes. WARNING: Be careful and responsible with the usage of this command. Once the user input is disabled, the only option left is to restart the game. Make sure you provide scripted mechanics to resolve this, should you need to disable user input for any reason.

### `drawIcon3D` [EL | A3 0.50]
- `drawIcon3D [texture, color, position, width, height, angle, text, shadow, textSize, font, textAlign, drawSideArrows, offsetX, offsetY]` -> `Nothing` (texture: String, color: Color | Array, position: PositionAGL, width: Number, height: Number, angle: Number, text?: String="", shadow?: Number | Boolean=0, textSize?: Number=size of system, font?: String="RobotoCondensedBold", textAlign?: String="center", drawSideArrows?: Boolean=false, offsetX?: Number=0, offsetY?: Number=0)
- `drawIcon3D icon` -> `Nothing` (icon: HashMap) [since arma3 2.22]
Draws an icon at the given position in the game world. This command has to be executed every frame. Use the Draw3D Mission Event Handler (which is executed every frame if the user can see the icon). In order for the results of this command to be visible through a custom camera, enable HUD with cameraEffectEnableHUD. `showHUD false` will hide the icon drawn by this command. In order for arrows to appear, the icon texture should exist. The arrow size is proportionate to the icon size. NOTE: - To avoid flickering and ensure visual fidelity, always use the visual (render time scope) variant of position commands, such as getPosASLVisual. - The *width* and *height* parameters are multipliers for `activeWidth` and `activeHeight` set in config. So for example, if one needs to create an icon half the screen wide (`safeZoneW / 2`) and half the screen tall (`safeZoneH / 2`), divide these by the according config values: `private _iconWidth = (safeZoneW / 2) / getNumber (configFile >> "CfgInGameUI"...`

### `drawLaser` [EL | A3 2.08]
*Also in: Lights*
- `drawLaser [position, direction, beamColor, dotColor, dotSize, beamThickness, beamMaxLength, isIR]` -> `Nothing` (position: PositionASL, direction: Array<Vector3D>, beamColor: Color, dotColor: Color | Array, dotSize: Number, beamThickness: Number, beamMaxLength?: Number=-1, isIR?: Boolean=true)
Draws a laserbeam and a lightpoint at the impact location of the laser. This command has to be executed every frame - see Arma 3: Mission Event Handlers - Draw3D. Lasers drawn with this command are subject to the same limitations as weapon attachment lasers. These limitations are defined in the `CfgIRLaserSettings` config class.

### `drawLine3D` [EL | A3 0.50]
- `drawLine3D [start, end, color, width]` -> `Nothing` (start: PositionAGL, end: PositionAGL, color: Color, width?: Number=3)
Draws a line of a given colour between two 3D positions in the current frame. To be used mostly in a "Draw3D" mission event handler.

### `getUserMFDValue` [A3 1.70]
- `getUserMFDValue vehicle` -> `Array<Number>` (vehicle: Object)
Returns array of user text variables used in MFD.

### `groupSelectedUnits` [A3 0.50]
- `groupSelectedUnits unit` -> `Array<Object>` (unit: Object)
Returns selected units in source group for normal commanding mode (individual units). For the High Command equivalent, see hcSelected.

### `groupSelectUnit` [A3 0.50]
- `player groupSelectUnit [unit, select]` -> `Nothing` (player: Object, unit: Object, select: Boolean)
Selects a unit from player's group. If player is the leader, the effect of this command is similar to player pressing <kbd>F1</kbd>, <kbd>F2</kbd>, <kbd>F3</kbd> etc to highlight units in his squad, after which the unit command menu is shown. If leader is AI, player will get usual communication menu to interact with the leader.

### `hiddenActions` [A3 2.22]
- `hiddenActions filter` -> `Array` (filter: Array)
IMPORTANT: This command is a work in progress and can evolve until release on stable branch. Getter for hideActions, see also shownAction.

### `hideActions` [A3 2.22]
- `hideActions [mode, actions]` -> `Nothing` (mode: Number | String | Boolean, actions: Array<Number>)
IMPORTANT: This command is a work in progress and can evolve until release on stable branch. Hides/unhides user UI actions given by their enum number (see shownAction). NOTE: This command hides actions for the current player (focusOn), a respawned player will have all actions unhidden so it must be reapplied.

### `hint` [EL | A3 0.50]
*Also in: Structured Text, Strings*
- `hint message` -> `Nothing` (message: String | Structured Text)
Outputs a hint message to the right of the screen (left of the screen in Operation Flashpoint) with a sound (except in Armed Assault). To split message in multiple lines either use Structured Text or `\n` (in lower case). NOTE: **Armed Assault:** Armed Assault hints are silent. For later titles, see hintSilent.

### `hintC` [EL | A3 0.50]
*Also in: Structured Text, Strings*
- `hintC message` -> `Nothing` (message: String)
- `title hintC message` -> `Nothing` (title: String, message: String | Structured Text | Array<String> | Array<Structured Text>)
Displays a very basic message dialog in the center of the screen. Player control is taken away until "Continue" is pressed. The message dialog can be dragged around on the screen. After "Continue" has been pressed, the content of the hintC is repeated in a normal hint. NOTE: In Singleplayer, the game is paused while the message dialog is visible.

### `hintCadet` [EL | A3 0.50]
*Also in: Difficulty*
- `hintCadet text` -> `Nothing` (text: String | Structured Text)
Shows a text hint only when in cadetMode. The text can contain several lines. \n is used to indicate the end of a line.

### `hintSilent` [EL | A3 0.50]
*Also in: Structured Text, Strings*
- `hintSilent text` -> `Nothing` (text: String | Structured Text)
Same as hint, but without a sound.

### `HUDMovementLevels` [A3 0.50]
- `HUDMovementLevels` -> `Array`
Returns movement borders for HUD

### `inputAction` [A3 0.50]
- `inputAction name` -> `Number` (name: String)
Return the state of input devices mapped to given input action. For Arma 3 inputActions and its bindings see: inputAction/actions. For earlier Arma editions see Category:Key Actions.

### `inputController` [A3 2.08]
- `inputController input` -> `Number` (input: Number)
Returns the state of controller inputs. The controller is a standard XBOX controller which is selected with Windows XBOX controller scheme. The input can be: - XBOX_A 0 - XBOX_B 1 - XBOX_X 2 - XBOX_Y 3 - XBOX_Up 4 - XBOX_Down 5 - XBOX_Left 6 - XBOX_Right 7 - XBOX_Start 8 - XBOX_Back 9 - XBOX_LeftBumper 10 - XBOX_RightBumper 11 - XBOX_LeftTrigger 12 - XBOX_RightTrigger 13 - XBOX_LeftThumb 14 - XBOX_RightThumb 15 - XBOX_LeftThumbXRight 16 - XBOX_LeftThumbYUp 17 - XBOX_RightThumbXRight 18 - XBOX_RightThumbYUp 19 - XBOX_LeftThumbXLeft 20 - XBOX_LeftThumbYDown 21 - XBOX_RightThumbXLeft 22 - XBOX_RightThumbYDown 23

### `inputMouse` [A3 2.08]
- `inputMouse button` -> `Number` (button: Number)
- `inputMouse combocode` -> `Boolean` (combocode: String)
Returns the state of mouse button action, alone or in combination with key presses. For more information on codes and combos see Arma_3:_Modded_Keybinding and DIK_KeyCodes but here are some examples of how codes could be hand constructed: - KEYBOARD_COMBO 16777216 (0x1000000) - DEVICE_MOUSE 65536 (0x10000) - HOLD_OFFSET 0 - CLICK_OFFSET 128 (0x80) - DOUBLE_CLICK_OFFSET 256 (0x100) - SPECIAL_COMBINATIONS 1114112 (0x110000) `Click + Hold: BUTTON + DEVICE_MOUSE + HOLD_OFFSET = BUTTON + 65536 + 0 Click:...`

### `isActionMenuVisible` [A3 1.96]
- `isActionMenuVisible` -> `Boolean`
Returns true if scroll menu is visible.

### `openGPS` [A3 2.04]
- `openGPS open` -> `Boolean` (open: Boolean)
Opens or closes minimap if player has `"ItemGPS"` linked in inventory and `"MinimapDisplayComponent"` is not disabled with enableInfoPanelComponent. Returns true on success. If more than one minimap is open (see infoPanels, infoPanel) each call to the command will close only 1 minimap. Visibility of minimap can be checked with visibleGPS command.

### `removeAction` [AG EL | A3 0.50]
- `unit removeAction actionID` -> `Nothing` (unit: Object, actionID: Number)
Removes user added action with given ID. This only removes actions added with the addAction command. You cannot remove default game actions, such as reload.

### `removeAllActions` [AG EL | A3 0.50]
- `removeAllActions obj` -> `Nothing` (obj: Object)
Removes all unit's user added actions. NOTE: This command's syntax was `unit removeAllActions number` from Arma 3 v0.50 to v1.06. IMPORTANT: Usage of this command is usually a bad practice unless justified by the situation; removing all actions in order to remove all actions that *one* added is not a good method as a mod or another script could have added its own actions as well and see them removed. Instead, store the action id returned by addAction either in a script variable or using setVariable.

### `setCompassDeclination` [EL | A3 2.18]
- `setCompassDeclination angleRad` -> `Nothing` (angleRad: Number)
Sets the [declination angle](https://en.wikipedia.org/wiki/Magnetic_declination) of player's compass, which is the difference between magnetic north and true north.

### `setCompassOscillation` [EL | A3 0.50]
- `setCompassOscillation [angle, frequencyMin, frequencyMax]` -> `Nothing` (angle: Number, frequencyMin: Number, frequencyMax: Number)
This command sets random heading on the player's compass (both in map and in 3D view) with given frequency, which is also randomised.

### `setHUDMovementLevels` [A3 0.50]
- `setHUDMovementLevels [minSpeed, maxSpeed, minAlt, maxAlt, minDir, maxDir, targetOrPosition]` -> `Nothing` (minSpeed: Number, maxSpeed: Number, minAlt: Number, maxAlt: Number, minDir: Number, maxDir: Number, targetOrPosition: Object | Position)
Set min/max movement borders displayed in HUD gauges. Use -1 to skip some value.

### `setUserActionText` [AG EL | A3 0.50]
- `object setUserActionText [actionIndex, textMenu, textWindowBackground, textWindowForeground]` -> `Nothing` (object: Object, actionIndex: Number, textMenu: String | Structured Text, textWindowBackground?: String | Structured Text="", textWindowForeground?: String | Structured Text="")
Changes user added action (see addAction) menu item text.

### `setUserMFDValue` [A3 1.70]
- `vehicle setUserMFDValue [index, value]` -> `Nothing` (vehicle: Object, index: Number, value: Number)
When MFD is using user controllers, this command can set values on them. For example, MFD config for Blackfoot has an entry `// ... class Draw { alpha = "user3"; color[] = {"user0","user1","user2"}; // ...` which could control color of the MFD. See Example 2-3-4 on how to set different colors of the Blackfoot MFD NOTE: **Since Arma 3 v2.20:** Vehicles can be configured to support more than 50 user sources with "mfdMaxUserValues = 50" entry in CfgVehicles config class. As of 2.20 the limit is 256. It is recommended to configure this also for vehicles that use fewer MFD sources, it improves performance to only set as many as are being used.

### `showCommandingMenu` [A3 0.50]
- `showCommandingMenu name` -> `Nothing` (name: String)
Create the commanding menu described by the given config class or menu name. When the name is empty, the current menu is hidden. If commanding menu has "expression" set up, the expression will receive the following arguments when user activated the menu item: - Local variable `_target`: Object - Target under the cursor. This works in both 3D and 2D (when cursor is over the unit icon on the map). - Local variable `_pos`: Array - Cursor position. - Local variable `_is3D`: Boolean - false if cursor is over the map, otherwise true.

### `showCompass` [A3 0.50]
- `showCompass show` -> `Nothing` (show: Boolean)
Shows or hides the compass on the map screen, if enabled for the mission and you possess the item. (default true)

### `showGPS` [A3 0.50]
- `showGPS show` -> `Nothing` (show: Boolean)
Shows or hides the GPS receiver on the map screen, if enabled for the mission and you possess the item. (default false). NOTE: This command does nothing in Arma 3. Use the command openGPS that is available since v2.04.

### `showHUD` [EL | A3 0.50]
- `showHUD enable` -> `Nothing` (enable: Boolean)
- `showHUD [scriptedHUD, info, radar, compass, direction, menu, group, cursors, panels, kills, showIcon3D]` -> `Nothing` (scriptedHUD: Boolean, info?: Boolean=true, radar?: Boolean=true, compass?: Boolean=true, direction?: Boolean=true, menu?: Boolean=true, group?: Boolean=true, cursors?: Boolean=true, panels?: Boolean=true, kills?: Boolean=true, showIcon3D?: Boolean=false)
Enable / disable showing of HUD. Defines visibility of weapon crosshair and any informational tags that appear when pointing the weapon at an object as well as availability of the default action menu. Unfortunately, it also hides icons drawn with drawIcon3D. NOTE: **Arma 3:** **Since Arma 3 v1.50** there is a Description.ext's showHUD[] array param that is identical in format to the extended showHUD command. When present, it will disable showHUD command entirely, allowing mission makers to permanently alter visibility of some HUD elements. **Since Arma 3 v2.04** it is possible to force drawing of drawIcon3D icons when HUD is hidden. The icons will also show when custom camera is created and the view is switched to it via switchCamera or cameraEffect provided cameraEffectEnableHUD is enabled. For more information see drawIcon3D.

### `shownAction` [A3 2.22]
- `shownAction` -> `Number`
Get the internal enum of the displayed action (or 0 if none are displayed). Action enums: 1. GetInCommander 1. GetInDriver 1. GetInPilot 1. GetInGunner 1. GetInCargo 1. GetInTurret 1. Heal 1. Repair 1. Refuel 1. Rearm 1. GetOut 1. LightOn 1. LightOff 1. EngineOn 1. EngineOff 1. SwitchWeapon 1. HideWeapon 1. SwitchMagazine 1. UseWeapon 1. LoadMagazine 1. LoadOtherMagazine 1. LoadEmptyMagazine 1. TakeWeapon 1. MountWeaponFromInv 1. UnmountWeaponToInv 1. MountItem 1. UnmountItem 1. TakeItem 1. DropItem 1. UnloadMagazine 1. ChangeUniformWithBody 1. DropItemFromBody 1. ChangeBackpackFromBackpack 1. TakeItemFromBody 1. TakeBackpackFromBody 1. UnmountUniformItem 1. MountUniformItem 1. UseContainerMagazine 1. TakeDropWeapon 1. TakeMagazine 1. TakeDropMagazine 1. TakeFlag 1. ReturnFlag 1. TurnIn 1. TurnOut 1. WeaponInHand 1. WeaponOnBack 1. SitDown 1. Land 1. CancelLand 1. Eject 1. MoveToDriver 1. MoveToPilot 1. MoveToGunner 1. MoveToCommander 1. MoveToCargo 1. MoveToTurret 1. HideBody 1. TouchOff 1. TouchOffMines 1. StartTimer 1. SetTimer 1. Deactivate 1. NVGoggles 1. NVGogglesOff 1. ManualFire 1. ManualFireCancel 1. AutoHover 1. AutoHoverCancel 1. VTOLVectoring 1. VTOLVectoringCancel 1. StrokeFist 1. StrokeGun 1. LadderUp 1. LadderDown 1. LadderOnDown 1. LadderOnUp 1. LadderOff 1. FireInflame 1. FirePutDown 1. LandGear 1. LandGearUp 1. FlapsDown 1. FlapsUp 1. VectoringDown 1. VectoringUp 1. Salute 1. ScudLaunch 1. ScudStart 1. ScudCancel 1. **User** (*via* addAction) 1. DropWeapon 1. PutWeapon 1. DropMagazine 1. PutMagazine 1. UserType 1. HandGunOn 1. HandGunOnStand 1. HandGunOff 1. HandGunOffStand 1. TakeMine 1. ActivateMine 1. DeactivateMine 1. UseMagazine 1. IngameMenu 1. CancelTakeFlag 1. CancelAction 1. MarkEntity 1. MarkWeapon 1. TeamSwitch 1. Gear 1. GearOpen 1. HealSoldier 1. HealSoldierAuto 1. HealSoldierSelf 1. PatchSoldier 1. Surrender 1. GetOver 1. FirstAid 1. OpenBag 1. TakeBag 1. DropBag 1. PutBag 1. AddBag 1. Assemble 1. DisAssemble 1. IRLaserOn 1. IRLaserOff 1. GunLightOn 1. GunLightOff 1. ArtilleryComputer 1. RepairVehicle 1. DragSoldier 1. CarrySoldier 1. CarrySoldierInterrupt 1. DragSoldierInterrupt 1. DropCarried 1. OpenParachute 1. TakeVehicleControl 1. SuspendVehicleControl 1. LockVehicleControl 1. UnlockVehicleControl 1. SearchLightOn 1. SearchLightOff 1. CollisionLightOn 1. CollisionLightOff 1. PutInDriver 1. PutInPilot 1. PutInCargo 1. PutInGunner 1. PutInCommander 1. PutInTurret 1. UnloadFromDriver 1. UnloadFromPilot 1. UnloadFromCargo 1. UnloadFromGunner 1. UnloadFromCommander 1. UnloadFromTurret 1. PeriscopeDepthOn 1. PeriscopeDepthOff 1. UAVTerminalOpen 1. UAVTerminalMakeConnection 1. UAVTerminalReleaseConnection 1. BackFromUAV 1. SwitchToUAVDriver 1. SwitchToUAVGunner 1. UAVTerminalHackConnection 1. ActiveSensorsOn 1. ActiveSensorsOff 1. ListLeftVehicleDisplay 1. ListRightVehicleDisplay 1. ListPrevLeftVehicleDisplay 1. ListPrevRightVehicleDisplay 1. CloseLeftVehicleDisplay 1. CloseRightVehicleDisplay 1. NextModeLeftVehicleDisplay 1. NextModeRightVehicleDisplay 1. UnloadUnconsciousUnits 1. Talk 1. Tell 1. HookCargo 1. UnhookCargo 1. HelicopterAutoTrimOn 1. HelicopterAutoTrimOff 1. HelicopterTrimOn 1. HelicopterTrimOff 1. WheelsBrakeOn 1. WheelsBrakeOff 1. LoadVehicle 1. UnloadVehicle 1. UnloadAllVehicles NOTE: - **91** is the enum number for a user-added action (addAction) - note the difference between `GetInDriver` and `GetInPilot`.

### `shownCompass` [A3 0.50]
- `shownCompass` -> `Boolean`
Checks if client has Compass enabled in description.ext (*showCompass* param) or force enabled with showCompass command.

### `shownGPS` [A3 0.50]
- `shownGPS` -> `Boolean`
Checks if client has GPS receiver enabled in description.ext (*showGPS* param) or force enabled with showGPS command.

### `shownHUD` [A3 1.52]
- `shownHUD` -> `Array`
Returns array of Booleans corresponding to the visibility of various HUD elements (see extended showHUD).

### `shownPad` [A3 0.50]
- `shownPad` -> `Boolean`
Checks if client has Notepad enabled.

### `shownRadio` [A3 0.50]
*Also in: Radio and Chat*
- `shownRadio` -> `Boolean`
Check if player has Radio enabled. NOTE: This command exists in Arma 3 but doesn't do much

### `shownScoretable` [A3 1.60]
- `shownScoretable` -> `Number`
Returns the state of the score table set with showScoretable command.

### `shownWarrant` [A3 0.50]
- `shownWarrant` -> `Boolean`
Check if player has ID card enabled. Obsolete command.

### `shownWatch` [A3 0.50]
- `shownWatch` -> `Boolean`
Checks if client has Watch enabled in description.ext (*showWatch* param) or force enabled with showWatch command.

### `showPad` [A3 0.50]
- `showPad show` -> `Nothing` (show: Boolean)
Shows or hides the notebook on the map screen, if enabled for the mission. (default true). It is no longer relevant to Arma 2.

### `showRadio` [A3 0.50]
*Also in: Radio and Chat*
- `showRadio show` -> `Nothing` (show: Boolean)
Shows or hides the radio on the map screen, if enabled for the mission and you possess the item. (default true). NOTE: This command does nothing in Arma 3.

### `showScoretable` [A3 1.60]
- `showScoretable force` -> `Nothing` (force: Number)
Forces the score table to be shown, hidden or reset to default functionality. Forcing score table will make it show even in SP. When score table is forced opened it cannot be closed manually, when it is force closed, it cannot be opened manually.

### `showWarrant` [A3 0.50 | BROKEN]
*Also in: Broken Commands*
- `showWarrant show` -> `Nothing` (show: Boolean)
Enable ID card. WARNING: Obsolete command.

### `showWatch` [A3 0.50]
- `showWatch show` -> `Nothing` (show: Boolean)
Shows or hides the watch on the map screen, if enabled for the mission and you possess the item. (default true)

### `userInputDisabled` [A3 1.60]
- `userInputDisabled` -> `Boolean`
Returns whether or not user input is disabled. IMPORTANT: The disabled input system internally *counts* how many times `disableUserInput true` has been called - see Example 2.

### `visibleCompass` [A3 1.22]
- `visibleCompass` -> `Boolean`
Checks if the player has compass opened and visible. Keep in mind that the GPS minimap in Arma 3 also shows the direction.

### `visibleGPS` [A3 1.22]
- `visibleGPS` -> `Boolean`
Checks if the player has GPS receiver (minimap) opened and visible.

### `visibleScoretable` [A3 1.64]
- `visibleScoretable` -> `Boolean`
Checks whether the score table is visible.

### `visibleWatch` [A3 1.22]
- `visibleWatch` -> `Boolean`
Checks if the player has watch opened and visible. Keep in mind that the GPS minimap in Arma 3 also shows the time.

**Also in this group:** `forcedMap` *(see Map)*, `forceMap` *(see Map)*, `inGameUISetEventHandler` *(see GUI Control - Event Handlers)*, `openMap` *(see Map)*, `setRadioMsg` *(see Triggers)*, `visibleMap` *(see Map)*


## Leaderboards

### `leaderboardDeInit` [A3 1.56]
- `leaderboardDeInit boardName` -> `Boolean` (boardName: String)
Deletes internal class for the leaderboard with given name. Returns true if the board has been found and deinitialized.

### `leaderboardGetRows` [A3 1.56]
- `leaderboardGetRows boardName` -> `Array<Array>` (boardName: String)
Returns values for the given leaderboard; this can be called after the one of the row request function has been called and successfully finished!

### `leaderboardInit` [A3 1.56]
- `leaderboardInit boardName` -> `Boolean` (boardName: String)
Initialize the leaderboard structure for board with given name. Returns true if board is already initialized.

### `leaderboardRequestRowsFriends` [A3 1.42]
- `leaderboardRequestRowsFriends boardName` -> `Boolean` (boardName: String)
Requests given leaderboard to download friends rows from the given leaderboard

### `leaderboardRequestRowsGlobal` [A3 1.56]
- `leaderboardRequestRowsGlobal [leaderboard, offset, rows]` -> `Boolean` (leaderboard: String, offset: Number, rows: Number)
Requests given leaderboard to download values from global table.

### `leaderboardRequestRowsGlobalAroundUser` [A3 1.56]
- `leaderboardRequestRowsGlobalAroundUser [leaderboard, offset, rows]` -> `Boolean` (leaderboard: String, offset: Number, rows: Number)
Requests given leaderboard to download values around the user position in the table.

### `leaderboardsRequestUploadScore` [A3 1.42]
- `leaderboardsRequestUploadScore [boardName, score, details]` -> `Boolean` (boardName: String, score: Number, details?: Array)
Starts async. operation to upload score to board with given name, value always overwrite the current value in the board. The board has to be initialized before the call.

### `leaderboardsRequestUploadScoreKeepBest` [A3 1.42]
- `leaderboardsRequestUploadScoreKeepBest [boardName, score, details]` -> `Boolean` (boardName: String, score: Number, details?: Array<Number>)
Starts async. operation to upload score to board with given name, value is only stored to board if it is better than one already in the board. The board has to be initialised before the call.

### `leaderboardState` [A3 1.42]
- `leaderboardState boardname` -> `Number` (boardname: String)
Returns the state of the board with the given name.


## Lights

### `diag_lightNewLoad` [A3 1.82]
*Also in: Diagnostic*
- `diag_lightNewLoad path` -> `Nothing` (path: String)
Allows loading of lighting config during the gameplay (effectively changing the current scene lighting). Filename path can be either absolute or relative. The file must contain only the class LightingNew, which should contain lighting configuration.

### `diag_setLightNew` [A3 1.82]
*Also in: Diagnostic*
- `diag_setLightNew config` -> `Nothing` (config: String)
Overrides currently used scene lighting. The operand is config that is placed as a string (not file). The changes may not be applied immediately, but can be forced by the call of simulWeatherSync.

### `enableGunLights` [AL EG | A3 0.50]
*Also in: Weapons*
- `target enableGunLights mode` -> `Nothing` (target: Group | Object, mode: String)
Toggles the target group's gun lights. disableAI "LIGHTS" will disable the use of gun lights. IMPORTANT: This command acts on each unit of the provided group or provided unit's group; there is no need to apply it on each unit.

### `getLighting` [A3 2.00]
- `getLighting` -> `Array`
Gets general environment's light settings.

### `getLightingAt` [A3 2.00]
- `getLightingAt obj` -> `Array` (obj: Object)
Gets provided object's lighting information. NOTE: The command will use local player's night vision state to determine whether to include IR lights in the result or not. On a dedicated server, headless client or if the player is null, the night vision state will always be off.

### `isCollisionLightOn` [AG | A3 1.32]
- `isCollisionLightOn vehicle` -> `Boolean` (vehicle: Object)
Returns true if vehicle collision lights are on otherwise false.

### `isIRLaserOn` [A3 0.50]
- `unit isIRLaserOn weapon` -> `Boolean` (unit: Object, weapon: String)
Returns true if there is a linked and enabled IR on the given weapon.

### `isLightOn` [AG | A3 1.32]
- `isLightOn vehicle` -> `Boolean` (vehicle: Object)
- `isLightOn [vehicle, turret]` -> `Boolean` (vehicle: Object, turret: Turret Path) [since arma3 1.94]
Returns true if vehicle headlights are on otherwise false.

### `lightAttachObject` [AG EL | A3 0.50]
- `light lightAttachObject [object, position]` -> `Nothing` (light: Object, object: Object, position: Position)
Attach light to given object at given position on object.

### `lightDetachObject` [A3 0.50]
- `lightDetachObject light` -> `Nothing` (light: Object)
Detach light from object.

### `lightIsOn` [A3 0.50]
- `lightIsOn lamppost` -> `String` (lamppost: Object)
Check if lampost is on (shining). NOTE: A lamp state is **local** to each client (see switchLight). NOTE: This command was originally designed to only work with CfgNonAIVehicles class "StreetLamp" only; since Arma 3 v1.92 this command was extended to work with street lights.

### `setCollisionLight` [AL EG | A3 1.32]
- `vehicle setCollisionLight set` -> `Nothing` (vehicle: Object, set: Boolean)
Switches collision lights of a vehicle on/off.

### `setLightAmbient` [AL EL | A3 0.50]
- `light setLightAmbient color` -> `Nothing` (light: Object, color: Color)
Set ambient color of light. This includes surfaces that **face away** from the light, unlike setLightColor.

### `setLightAttenuation` [AL EL | A3 0.50]
- `light setLightAttenuation [start, constant, linear, quadratic, hardlimitstart, hardlimitend]` -> `Nothing` (light: Object, start: Number, constant: Number, linear: Number, quadratic: Number, hardlimitstart?: Number, hardlimitend?: Number)
Sets attenuation of light. Standard method of attenuation (1 / (constant + linear*dist + quadratic*dist*dist)). *start* param represents distance where the attenuation starts to take effects (dist = distance - start).

### `setLightBrightness` [AL EL | A3 0.50]
- `light setLightBrightness brightness` -> `Nothing` (light: Object, brightness: Number)
Set brightness of light. Does nothing for light reflector, for light point the formula is setLightIntensity ((brightness * 50) ^ 2) NOTE: This command is outdated. Use setLightIntensity instead.

### `setLightColor` [AL EL | A3 0.50]
- `light setLightColor [r, g, b]` -> `Nothing` (light: Object, r: Number, g: Number, b: Number)
Set diffuse color of light. Illuminates surfaces that are facing the light.

### `setLightConePars` [AL EL | A3 2.06]
- `lightReflector setLightConePars [outerAngle, innerAngle, fadeCoef]` -> `Nothing` (lightReflector: Object, outerAngle: Number, innerAngle: Number, fadeCoef: Number)
Sets the `#lightreflector`'s cone params.

### `setLightDayLight` [AL EL | A3 0.50]
- `light setLightDayLight bool` -> `Nothing` (light: Object, bool: Boolean)
Sets if light can be used during the day.

### `setLightFlareMaxDistance` [AL EL | A3 0.50]
- `light setLightFlareMaxDistance distance` -> `Nothing` (light: Object, distance: Number)
Sets max distance where the flare is visible.

### `setLightFlareSize` [AL EL | A3 0.50]
- `light setLightFlareSize size` -> `Nothing` (light: Object, size: Number)
Sets relative size of the flare for the light.

### `setLightIntensity` [AL EL | A3 0.50]
- `light setLightIntensity value` -> `Nothing` (light: Object, value: Number)
Sets intensity of light directly. setLightBrightness uses setLightIntensity internally, therefore avoid using setLightBrightness alltogether to avoid confusion NOTE: Intensity formula is as follows (IF SET VIA setLightBrightness): `Intensity = Brightness ^ 2 * 2500;` `[4096, 4096, 10] spawn { private _brightness = 1; private _intensity = _brigh...`

### `setLightIR` [AL EL | A3 2.06]
- `light setLightIR value` -> `Nothing` (light: Object, value: Boolean)
Sets lightpoint in infrared range.

### `setLightUseFlare` [AL EL | A3 0.50]
- `light setLightUseFlare bool` -> `Nothing` (light: Object, bool: Boolean)
Sets if light has flare.

### `setLightVolumeShape` [AL EL | A3 2.06]
- `lightReflector setLightVolumeShape [shapePath, scale]` -> `Nothing` (lightReflector: Object, shapePath: String, scale: Array)
Sets the `#lightreflector`'s volume shape. An empty shape will switch the light off.

### `setPilotLight` [AL EG | A3 1.32]
- `vehicle setPilotLight set` -> `Nothing` (vehicle: Object, set: Boolean)
Switches headlights of a vehicle on/off. Note that the vehicle has to be local, for global variant use Arma 3: Actions "LightOn"/"LightOff"

### `switchLight` [EL | A3 0.50]
- `lamp switchLight mode` -> `Nothing` (lamp: Object, mode: String)
Controls whether a lamp is lit or not. NOTE: This command was originally designed to only work with `CfgNonAIVehicles` class `"StreetLamp"` only. Since Arma 3 v1.92 this command was extended to work with street lights and some prop lights, like portable construction light.

**Also in this group:** `apertureParams` *(see Camera Control)*, `drawLaser` *(see Interaction)*, `setAperture` *(see Camera Control)*, `setApertureNew` *(see Camera Control)*


## Localization

**Also in this group:** `diag_localized` *(see Strings)*, `getTextRaw` *(see Config)*, `isLocalized` *(see Strings)*, `localize` *(see Strings)*, `WFSideText` *(see Sides)*


## Locations

### `className` [A3 0.50]
- `className location` -> `String` (location: Location)
Returns short name of location. For config class name, see configName

### `createLocation` [EL | A3 0.50]
- `createLocation [className, position, sizeX, sizeY]` -> `Location` (className: String, position: Position2D | Position3D | Object, sizeX: Number, sizeY: Number)
- `createLocation [location]` -> `Location` (location: Location) [since arma3 2.10]
Creates a location of the specified class and dimensions at the specified position. Classes are defined in `CfgLocationTypes`; for possible location types see Location Types. The alternative syntax allows to convert a non-editable (built-in) terrain location into an editable one, with the following restrictions: - it cannot be deleted (but can be setType to "Invisible" to hide it) - it cannot be moved

### `deleteLocation` [A3 0.50]
- `deleteLocation location` -> `Nothing` (location: Location)
Deletes scripted location.

### `importance` [A3 0.50]
- `importance location` -> `Number` (location: Location)
Returns a location's importance value.

### `locationNull` [A3 0.50]
*Also in: Variables*
- `locationNull` -> `Location`
A non-existing Location. To compare non-existent locations use isNull or isEqualTo: `locationNull == locationNull; // false isNull locationNull; // true locationN...`

### `locationPosition` [A3 0.50]
- `locationPosition location` -> `PositionAGL` (location: Location)
Returns the position of a location. If the location is attached to an object, that object's position is returned.

### `nearestLocation` [A3 0.50]
- `nearestLocation [position, locationType, maxDistance]` -> `Location` (position: Object | PositionAGL | Position2D, locationType: String | Array<String>, maxDistance?: Number)
Return the closest location of specified class to a given position. Checked range is unlimited (i.e. covers the whole map). NOTE: Although locations can be placed in 3D with setPosition, nearestLocations search is conducted in 2D.

### `nearestLocations` [A3 0.50]
- `nearestLocations [centre, locationTypes, radius, sortPosition]` -> `Array<Location>` (centre: Position2D | Position3D | Object, locationTypes: Array<String>, radius: Number, sortPosition?: Position2D | Position3D | Object)
Returns an array of locations of chosen type(s) within the given radius of the given position, sorted from nearest to farthest. NOTE: Although locations can be placed in 3D with setPosition, nearestLocations' search result is sorted in 2D.

### `nearestLocationWithDubbing` [A3 0.50]
- `nearestLocationWithDubbing position` -> `Location` (position: PositionAGL | Position2D)
Find the nearest location having a non-empty speech. NOTE: **Arma 3:** No locations are dubbed in Arma 3.

### `rectangular` [A3 0.50]
- `rectangular location` -> `Boolean` (location: Location)
Checks if a location is rectangular (returns true) or elliptical (returns false).

### `setDirection` [A3 0.50]
- `location setDirection direction` -> `Nothing` (location: Location, direction: Number)
Sets the orientation of a location. The location's area and map icon (if its type uses an icon) will be rotated to this orientation.

### `setImportance` [A3 0.50]
- `location setImportance value` -> `Nothing` (location: Location, value: Number)
Sets the importance value of location.

### `setPosition` [A3 0.50]
- `location setPosition pos` -> `Nothing` (location: Location, pos: Position)
Sets the position of a location.

### `setRectangular` [A3 0.50]
- `location setRectangular set` -> `Nothing` (location: Location, set: Boolean)
Set the shape of a location to be either rectangular or elliptical. Locations default shape is elliptical.

### `setSize` [A3 0.50]
- `location setSize [x,y]` -> `Nothing` (location: Location, x: Number, y: Number)
Sets the size (radius) of a location. The width is 2 * x, the height is 2 * y.

### `setSpeech` [A3 1.12]
- `location setSpeech speech` -> `Nothing` (location: Location, speech: String)
Add speech to location.

### `setText` [A3 0.50]
- `location setText text` -> `Nothing` (location: Location, text: String)
Sets the text associated with a location. This text will be displayed on the game map at the location's position.

### `setType` [A3 0.50]
- `location setType name` -> `Nothing` (location: Location, name: String)
Changes a location to the specified class. Location classes are defined in CfgLocationTypes.

### `size` [A3 0.50]
- `size location` -> `Array` (location: Location)
Returns a location's size.

### `text` [A3 0.50]
*Also in: Strings, Structured Text*
- `text string` -> `Structured Text` (string: String)
- `text location` -> `String` (location: Location)
Creates a structured text containing the given plain text if argument is String. Use setAttributes to set additional attributes on the text. If the argument is location, returns location's text value (see Alt Syntax).

### `type` [A3 0.50]
*Also in: Briefing*
- `type location` -> `String` (location: Location)
- `type task` -> `String` (task: Task)
Returns a string of a Location's class name or Task's name (same as taskName).

**Also in this group:** `attachObject` *(see Object Manipulation)*, `direction` *(see Object Manipulation)*, `drawLocation` *(see GUI Control - Map)*, `in` *(see Strings)*, `inArea` *(see Triggers)*, `inAreaArray` *(see Triggers)*, `inAreaArrayIndexes` *(see Triggers)*, `name` *(see Unit Identity)*, `setName` *(see Unit Identity)*, `setSide` *(see Sides)*


## Map

### `forcedMap` [A3 1.62]
*Also in: Interaction*
- `forcedMap` -> `Array`
Returns if map was forced by using forceMap command or openMap command with force option

### `forceMap` [EL | A3 0.50]
*Also in: Interaction*
- `forceMap show` -> `Nothing` (show: Boolean)
Opens non-interactive main map in background that overrides user screen. To force open interactive map use openMap command. WARNING: When the map is forced open with this command, the user is still able to fire but cannot see the world, just the map. The map cannot be closed manually and the user can get stuck requiring a game restart. Make sure you provide scripted mechanics to de-force the map at a later stage.

### `getElevationOffset` [A3 0.50]
- `getElevationOffset` -> `Number`
Returns the map elevation offset from [map]/config.cpp. Returns 0 if there is no elevationOffset defined in the config of the current world.

### `getObjectID` [A3 2.10]
- `getObjectID object` -> `String` (object: Object)
Returns Visitor ID of the given object. Visitor IDs of static map objects can change if map is in development and updated with new static objects.

### `mapAnimAdd` [EL | A3 0.50]
- `mapAnimAdd [time, zoom, position]` -> `Nothing` (time: Number, zoom: Number, position: Object | Position2D | Position3D)
Add next frame to map animation.

### `mapAnimClear` [AL EL | A3 0.50]
- `mapAnimClear` -> `Nothing`
Clear map animation.

### `mapAnimCommit` [AL EL | A3 0.50]
- `mapAnimCommit` -> `Nothing`
Play map animation.

### `mapAnimDone` [AL EL | A3 0.50]
- `mapAnimDone` -> `Boolean`
Check if map animation is finished.

### `onMapSingleClick` [A3 0.50]
*Also in: Event Handlers*
- `onMapSingleClick command` -> `Nothing` (command: String | Code)
- `params onMapSingleClick command` -> `Nothing` (params: Anything, command: String | Code)
Defines the action performed when user clicks in map by executing command string. The code is executed on every click, until the **command** is - removed via `onMapSingleClick ""`, or - replaced by `onMapSingleClick "SomeOtherCommand(s)"` In Arma 3 the code should return true only if you wish to override default engine handling of the mouse click on map (see Example 4). For older games, when click is processed, code should ultimately return true back to the engine. If false is returned, default processing by the game engine is done. Return value of any other type (including Nothing) is an error. In such case default processing by the game engine is done, and error message may be displayed. NOTE: **Arma 3:** Since Arma 3 v1.58 the stackable MapSingleClick Mission Event Handler is available and should be used instead.

### `openMap` [EL | A3 0.50]
*Also in: Interaction*
- `openMap show` -> `Boolean` (show: Boolean)
- `openMap [show, forced]` -> `Boolean` (show: Boolean, forced: Boolean)
Opens or closes in-game map. WARNING: If `forced` param is set to true and map is set to open, when the map is opened it cannot be closed manually and the user can get stuck requiring the game restart. Make sure you provide scripted mechanics to resolve this, should you need to force the map. Useful when you wish to keep user for example on respawn screen, where they could still interact with the map but cannot enter the game until the time is up.

### `showMap` [A3 0.50]
- `showMap show` -> `Nothing` (show: Boolean)
Enable Map (default true). NOTE: In Arma 2 and later this command no longer works, the map now being an inventory item ("ItemMap" class name). `unitName removeWeapon "ItemMap"; unitName addWeapon "ItemMap";`

### `shownMap` [A3 0.50]
- `shownMap` -> `Boolean`
Checks if client has Map enabled in description.ext (*showMap* param) or force enabled with showMap command.

### `visibleMap` [A3 0.50]
*Also in: Interaction*
- `visibleMap` -> `Boolean`
Return true if the main map is shown (active). In Arma 3 it also returns true if the respawn screen map is visible.

**Also in this group:** `mapGridPosition` *(see Positions)*


## Markers

### `allMapMarkers` [A3 0.50]
- `allMapMarkers` -> `Array<String>`
Returns all map marker names, including user-placed markers. NOTE: - Arma 3 v1.58 User-defined markers have the following name format: `_USER_DEFINED #<PlayerID>/<MarkerID>/<ChannelID>`, where: - <PlayerID> - unique network id of the player in String format, also available as String in the 6th param in "PlayerConnected" and "PlayerDisconnected" Event Handlers - <MarkerID> - an incrementing marker counter id - <ChannelID> - id of the chat channel in which the marker was placed (see currentChannel) - To obtain the custom waypoint's (set with <kbd>⇧ Shift</kbd> + Left Mouse Button) position, see customWaypointPosition.

### `createMarker` [EG | A3 0.50]
- `createMarker [name, position, channel, creator]` -> `String` (name: String, position: Position2D | PositionAGL | Object, channel?: Number=-1, creator?: Object=objNull)
Creates a new map marker at the given position. The marker will be created for every connected player as well as all JIP players. The marker name has to be unique; the command will be ignored if a marker with the given name already exists. IMPORTANT: The marker will be visible only once at least markerType has been defined: `_marker = createMarker ["markername", player]; // Not visible yet. _marker se...` NOTE: If the marker position is given in 3D format, the `z`-coordinate is stored with the marker and will be used when the marker is passed to commands such as createVehicle, createUnit, createAgent, createMine or setVehiclePosition. When a marker is manually placed in the editor, `z` is always 0, which means the marker is placed on the ground. But when the player places a marker on the map in game, it is placed at sea level, so the `z`-coordinate of that marker is `-getTerrainHeightASL markerPos "userMarker";`.

### `createMarkerLocal` [EL | A3 0.50]
- `createMarkerLocal [name, position, channel, creator]` -> `String` (name: String, position: Position2D | PositionAGL | Object, channel?: Number, creator?: Object)
Creates a local marker at the given position - the marker only exists on the machine that created it. The marker name has to be unique, if a marker with the given name exists, the command will be ignored. Use deleteMarkerLocal to delete a local marker. If the position is given in 3D format, `z` coordinate is stored with the marker and will be used when marker is passed to commands like createVehicle, createUnit, createAgent, createMine, setVehiclePosition for example. However getMarkerPos and markerPos will always return 0 for `z`. IMPORTANT: Local markers have their own set of local commands "xxMarkerxxLocal" to work with. If you use global marker commands on a local marker, the local marker will become **global**.

### `deleteMarker` [EG | A3 0.50]
- `deleteMarker name` -> `Nothing` (name: String)
Destroys the given marker.

### `deleteMarkerLocal` [EL | A3 0.50]
- `deleteMarkerLocal markerName` -> `Nothing` (markerName: String)
Destroys the given marker.

### `getMarkerColor` [A3 0.50]
- `getMarkerColor markerName` -> `String` (markerName: String)
Returns marker color for given marker. NOTE: This command is identical to markerColor.

### `getMarkerPos` [EL | A3 0.50]
- `getMarkerPos markerName` -> `PositionAGL` (markerName: String)
- `getMarkerPos [markerName, preserveElevation]` -> `PositionAGL` (markerName: String, preserveElevation?: Boolean=false) [since arma3 1.94]
Returns marker position.

### `getMarkerSize` [AG | A3 0.50]
- `getMarkerSize markerName` -> `Array` (markerName: String)
Returns the size of the given marker. A getter for setMarkerSize and an alias of markerSize.

### `getMarkerType` [AG | A3 0.50]
- `getMarkerType markerName` -> `String` (markerName: String)
Gets type of marker. See CfgMarkers for a list of standard markers.

### `markerAlpha` [AG | A3 0.50]
- `markerAlpha markerName` -> `Number` (markerName: String)
Gets the marker alpha. See setMarkerAlpha.

### `markerBrush` [A3 0.50]
- `markerBrush name` -> `String` (name: String)
Gets the marker brush. See setMarkerBrush.

### `markerChannel` [A3 2.02]
- `markerChannel marker` -> `Number` (marker: String)
Returns the channel to which a marker belongs.

### `markerColor` [A3 0.50]
- `markerColor markerName` -> `String` (markerName: String)
Returns colour of the given marker. See also setMarkerColor/Local.

### `markerDir` [AG | A3 0.50]
- `markerDir markerName` -> `Number` (markerName: String)
Get marker direction.

### `markerDrawPriority` [A3 2.14]
- `markerDrawPriority markerName` -> `Number` (markerName: String)
Returns marker draw priority.

### `markerPolyline` [A3 2.02]
- `markerPolyline marker` -> `Array<Number>` (marker: String)
Returns a polyline marker's path data.

### `markerPos` [A3 0.50]
- `markerPos markerName` -> `PositionAGL` (markerName: String)
- `markerPos [markerName, preserveElevation]` -> `PositionAGL` (markerName: String, preserveElevation?: Boolean=false) [since arma3 1.94]
Returns marker position. See also setMarkerPos.

### `markerShadow` [A3 2.04]
- `markerShadow marker` -> `Boolean` (marker: String)
Returns if the marker is drawn with shadow enabled.

### `markerShape` [AG | A3 0.50]
- `markerShape name` -> `String` (name: String)
Returns the shape of given marker. markerShape#Example_2 NOTE: This command can be used as a fast way to check if a marker exists. See Example 2.

### `markerSize` [AG | A3 0.50]
- `markerSize markerName` -> `Array` (markerName: String)
Returns marker size. This command is identical to getMarkerSize.

### `markerText` [AG | A3 0.50]
- `markerText markerName` -> `String` (markerName: String)
Get marker text.

### `markerType` [AG | A3 0.50]
- `markerType markerName` -> `String` (markerName: String)
Gets type of marker. See CfgMarkers for a list of standard markers.

### `setMarkerAlpha` [EG | A3 0.50]
- `marker setMarkerAlpha alpha` -> `Nothing` (marker: String, alpha: Number)
Sets the marker alpha. This is a modifier to the existing markerColor and will be applied on top of the marker color alpha. The marker is modified on all computers in a network session. When alpha equals `1`, the marker is visible, but if alpha equals `0`, then the marker is invisible. Alpha can be numbers and fractions. NOTE: **Multiplayer optimisation:** Global marker commands always broadcast the *entire* marker state over the network. As such, the number of network messages exchanged when creating or editing a marker can be reduced by performing all but the last operation using local marker commands, then using a global marker command for the last change (and subsequent global broadcast of all changes applied to the marker).

### `setMarkerAlphaLocal` [EL | A3 0.50]
- `marker setMarkerAlphaLocal alpha` -> `Nothing` (marker: String, alpha: Number)
Sets the marker alpha. See setMarkerAlpha.

### `setMarkerBrush` [EG | A3 0.50]
- `markerName setMarkerBrush brush` -> `Nothing` (markerName: String, brush: String)
Selects the fill texture for the marker ("RECTANGLE" or "ELLIPSE"). Brush is the name of the subclass in `CfgMarkerBrushes`. NOTE: **Multiplayer optimisation:** Global marker commands always broadcast the *entire* marker state over the network. As such, the number of network messages exchanged when creating or editing a marker can be reduced by performing all but the last operation using local marker commands, then using a global marker command for the last change (and subsequent global broadcast of all changes applied to the marker).

### `setMarkerBrushLocal` [EL | A3 0.50]
- `markerName setMarkerBrushLocal brush` -> `Nothing` (markerName: String, brush: String)
Selects the fill texture for the marker ("RECTANGLE" or "ELLIPSE"). Brush is the name of the subclass in CfgMarkerBrushes. *brush* can be: - "Solid" - "SolidFull" (A3 only) - "Horizontal" - "Vertical" - "Grid" - "FDiagonal" - "BDiagonal" - "DiagGrid" - "Cross" - "Border" (A2/A3 only) - "SolidBorder" (OA/A3 only)

### `setMarkerColor` [EG | A3 0.50]
- `markerName setMarkerColor colour` -> `Nothing` (markerName: String, colour: String)
Set marker's colour. Arma 3's marker colour names and their corresponding RGBA values can be found here: Arma 3: CfgMarkerColors. NOTE: **Multiplayer optimisation:** Global marker commands always broadcast the *entire* marker state over the network. As such, the number of network messages exchanged when creating or editing a marker can be reduced by performing all but the last operation using local marker commands, then using a global marker command for the last change (and subsequent global broadcast of all changes applied to the marker).

### `setMarkerColorLocal` [AG EL | A3 0.50]
- `markerName setMarkerColorLocal colour` -> `Nothing` (markerName: String, colour: String)
Set marker's colour. Arma 3's marker colour names and their corresponding RGBA values can be found here: Arma 3: CfgMarkerColors.

### `setMarkerDir` [EG | A3 0.50]
- `markerName setMarkerDir angle` -> `Nothing` (markerName: String, angle: Number)
Sets the orientation of the marker. Angle is in degrees. NOTE: **Multiplayer optimisation:** Global marker commands always broadcast the *entire* marker state over the network. As such, the number of network messages exchanged when creating or editing a marker can be reduced by performing all but the last operation using local marker commands, then using a global marker command for the last change (and subsequent global broadcast of all changes applied to the marker).

### `setMarkerDirLocal` [EL | A3 0.50]
- `markerName setMarkerDirLocal angle` -> `Nothing` (markerName: String, angle: Number)
Sets the orientation of the marker.

### `setMarkerDrawPriority` [EL | A3 2.14]
- `markerName setMarkerDrawPriority priority` -> `Nothing` (markerName: String, priority: Number)
Sets marker draw priority. Higher priority markers are drawn on top. Default priority is 0. IMPORTANT: Be aware that this command has **local** effect despite the command name missing the word **local**!

### `setMarkerPolyline` [EG | A3 2.02]
- `marker setMarkerPolyline path` -> `Nothing` (marker: String, path: Array<Number>)
Sets a polyline marker's path. NOTE: **Multiplayer optimisation:** Global marker commands always broadcast the *entire* marker state over the network. As such, the number of network messages exchanged when creating or editing a marker can be reduced by performing all but the last operation using local marker commands, then using a global marker command for the last change (and subsequent global broadcast of all changes applied to the marker).

### `setMarkerPolylineLocal` [EL | A3 2.02]
- `marker setMarkerPolylineLocal path` -> `Nothing` (marker: String, path: Array<Number>)
Sets a polyline marker's path. Works only on the computer that executes this command.

### `setMarkerPos` [EG | A3 0.50]
- `markerName setMarkerPos position` -> `Nothing` (markerName: String, position: Position2D | PositionAGL | Object)
Moves the marker. If position is given in 3D format, `z` coordinate is stored with the marker and will be used when marker is passed to commands like createVehicle, createUnit, createAgent, createMine, setVehiclePosition for example. In case of an object, the object's model [0,0,0] is used. NOTE: **Multiplayer optimisation:** Global marker commands always broadcast the *entire* marker state over the network. As such, the number of network messages exchanged when creating or editing a marker can be reduced by performing all but the last operation using local marker commands, then using a global marker command for the last change (and subsequent global broadcast of all changes applied to the marker).

### `setMarkerPosLocal` [EL | A3 0.50]
- `markerName setMarkerPosLocal position` -> `Nothing` (markerName: String, position: Position2D | PositionAGL | Object)
Moves the marker. If position is given in 3D format, `z` coordinate is stored with the marker and will be used when marker is passed to commands like createVehicle, createUnit, createAgent, createMine, setVehiclePosition for example. In case of an object, the object's model [0,0,0] is used.

### `setMarkerShadow` [EG | A3 2.04]
- `marker setMarkerShadow shadowState` -> `Nothing` (marker: String, shadowState: Boolean)
Sets the shadow property of given marker.

### `setMarkerShadowLocal` [EL | A3 2.04]
- `marker setMarkerShadowLocal shadowState` -> `Nothing` (marker: String, shadowState: Boolean)
Sets the shadow property of given marker.

### `setMarkerShape` [EG | A3 0.50]
- `markerName setMarkerShape shape` -> `Nothing` (markerName: String, shape: String)
Selects shape (actual type) of the marker. Non-existing marker shape defaults to "RECTANGLE".

### `setMarkerShapeLocal` [EL | A3 0.50]
- `markerName setMarkerShapeLocal shape` -> `Nothing` (markerName: String, shape: String)
Selects shape (actual type) of the local marker. Non-existing marker shape defaults to "RECTANGLE".

### `setMarkerSize` [EG | A3 0.50]
- `markerName setMarkerSize [a-axis, b-axis]` -> `Nothing` (markerName: String, a-axis: Number, b-axis: Number)
Sets the marker's size. NOTE: **Multiplayer optimisation:** Global marker commands always broadcast the *entire* marker state over the network. As such, the number of network messages exchanged when creating or editing a marker can be reduced by performing all but the last operation using local marker commands, then using a global marker command for the last change (and subsequent global broadcast of all changes applied to the marker).

### `setMarkerSizeLocal` [EL | A3 0.50]
- `markerName setMarkerSizeLocal [axisA, axisB]` -> `Nothing` (markerName: String, axisA: Number, axisB: Number)
Set marker size.

### `setMarkerText` [EG | A3 0.50]
- `markerName setMarkerText text` -> `Nothing` (markerName: String, text: String)
Sets the text label of an existing marker. NOTE: **Multiplayer optimisation:** Global marker commands always broadcast the *entire* marker state over the network. As such, the number of network messages exchanged when creating or editing a marker can be reduced by performing all but the last operation using local marker commands, then using a global marker command for the last change (and subsequent global broadcast of all changes applied to the marker).

### `setMarkerTextLocal` [EL | A3 0.50]
- `markerName setMarkerTextLocal text` -> `Nothing` (markerName: String, text: String)
Sets the text label of an existing marker.

### `setMarkerType` [EG | A3 0.50]
- `markerName setMarkerType type` -> `Nothing` (markerName: String, type: String)
Sets marker type. Marker type is a class name from CfgMarkers. NOTE: **Multiplayer optimisation:** Global marker commands always broadcast the *entire* marker state over the network. As such, the number of network messages exchanged when creating or editing a marker can be reduced by performing all but the last operation using local marker commands, then using a global marker command for the last change (and subsequent global broadcast of all changes applied to the marker).

### `setMarkerTypeLocal` [EL | A3 0.50]
- `markerName setMarkerTypeLocal type` -> `Nothing` (markerName: String, type: String)
Sets marker type locally. Marker type is a class name in CfgMarkers.

**Also in this group:** `getPlayerID` *(see Multiplayer)*, `inArea` *(see Triggers)*, `inAreaArray` *(see Triggers)*, `inAreaArrayIndexes` *(see Triggers)*


## Math

### `-` (op: `-`) [A3 0.50]
*Also in: Arrays*
- `numberA - numberB` -> `Number` (numberA: Number, numberB: Number)
- `- numberA` -> `Number` (numberA: Number)
- `arrayA - arrayB` -> `Array<Anything>` (arrayA: Array<Anything>, arrayB: Array<Anything>)
Subtracts numbers or arrays from each another, negates a number. For arrays also see deleteAt and deleteRange. NOTE: **Arma 3:** In Arma 3 it is possible to subtract nested arrays.

### `+` (op: `+`) [A3 0.50]
*Also in: Arrays, HashMap, Strings*
- `numberA + numberB` -> `Number` (numberA: Number, numberB: Number)
- `+ number` -> `Number` (number: Number)
- `arrayA + arrayB` -> `Array<Anything>` (arrayA: Array<Anything>, arrayB: Array<Anything>)
- `stringA + stringB` -> `String` (stringA: String, stringB: String)
- `+ array` -> `Array<Anything>` (array: Array<Anything>)
- `+ hashMap` -> `HashMap` (hashMap: HashMap) [since arma3 2.04]
Add two Numbers, concatenate two Arrays or two Strings, or create a copy of an Array or HashMap. WARNING: Array copy methods `ARRAY + []` and `+ ARRAY` have different behaviours: - `ARRAY + []` creates copy of the 1st dimension, but preserves references in other dimensions ([shallow copy](https://en.wikipedia.org/wiki/Object_copying#Shallow_copy)). - `+ ARRAY` clones every element, so if the array is multi-dimensional, the created copy contains no references ([deep copy](https://en.wikipedia.org/wiki/Object_copying#Deep_copy)). See Example 6.

### `a % b` (op: `%`) [A3 0.50]
- `a % b` -> `Number` (a: Number, b: Number)
Remainder of *a* divided by *b*.

### `a * b` (op: `*`) [A3 0.50]
- `a * b` -> `Number` (a: Number, b: Number)
Returns the value of *a* multiplied by *b*.

### `a / b` (op: `/`) [A3 0.50]
*Also in: Config*
- `a / b` -> `Number` (a: Number, b: Number)
- `config / name` -> `Config` (config: Config, name: String) [since arma1 1.00]
Returns the quotient of two numbers. If the divisor is 0 a *Division by zero* error is shown but the script does not stop and the result of such division is assumed to be 0. Alternative syntax returns the Config entry with the given name (alias for >>, slightly slower but with higher precedence).

### `a ^ b` (op: `^`) [A3 0.50]
- `a ^ b` -> `Number` (a: Number, b: Number)
*a* raised to the power of *b*

### `a == b` (op: `==`) [A3 0.50]
*Also in: Variables*
- `a == b` -> `Boolean` (a: Number | Side | String | Object | Group | Structured Text | Config | Display | Control | Location | Diary Record | Namespace | Boolean, b: identical to a's type)
Check if *a* is equal to *b*. String comparison is case-**in**sensitive - use isEqualTo if case sensitivity is needed. IMPORTANT: *a* and *b* types **must** match: comparing e.g String with Number is invalid.

### `a greater b` (op: `>`) [A3 0.50]
*Also in: Variables*
- `a > b` -> `Boolean` (a: Number, b: Number)
Returns true if **a** is greater than **b**, else returns false.

### `a greater= b` (op: `>=`) [A3 0.50]
*Also in: Variables*
- `a >= b` -> `Boolean` (a: Number, b: Number)
Returns if *a* is greater than or equal to *b*.

### `a less b` (op: `<`) [A3 0.50]
*Also in: Variables*
- `a < b` -> `Boolean` (a: Number, b: Number)
Returns if *a* is lesser than *b*.

### `a less= b` (op: `<=`) [A3 0.50]
*Also in: Variables*
- `a <= b` -> `Boolean` (a: Number, b: Number)
Returns true if **a** is less than or equal to **b**, else returns false.

### `a or b` (op: `||`) [A3 0.50]
*Also in: Variables*
- `a || b` -> `Boolean` (a: Boolean, b: Boolean)
- `a || b` -> `Boolean` (a: Boolean, b: Code) [since arma2oa 1.62]
Returns true if one or both conditions are true. In case of the alternative syntax, [lazy evaluation](https://en.wikipedia.org/wiki/Lazy_evaluation#Control_structures) is used. That means that if left operand is true, evaluation of the right side is skipped completely.

### `abs` [A3 0.50]
- `abs x` -> `Number` (x: Number)
Returns absolute (positive) value of a real number.

### `bezierInterpolation` [A3 1.92]
- `progress bezierInterpolation positions` -> `Position3D` (progress: Number, positions: Array<Position3D>)
Gets interpolated value based on [Bézier curve](https://en.wikipedia.org/wiki/Bézier_curve) with given control points (progress value is 0...1 for a curve that starts at pos0 and finishes at posN)

### `ceil` [A3 0.50]
- `ceil x` -> `Number` (x: Number)
The ceil value of x.

### `decayGraphValues` [A3 1.92]
- `decayGraphValues [lowerBoundValues, graphValues, coef]` -> `Array<Number>` (lowerBoundValues: Array<Number>, graphValues: Array<Number>, coef: Number)
Multiplies graph values by the given coefficient. The corresponding lower bound value is used instead if the product is smaller than the bound.

### `exp` [A3 0.50]
- `exp x` -> `Number` (x: Number)
Exponential function with the base [e](https://en.wikipedia.org/wiki/E_(mathematical_constant)). Equal to `e^x`.

### `false` [A3 0.50]
*Also in: Variables*
- `false` -> `Boolean`
Always false.

### `finite` [A3 0.50]
- `finite number` -> `Boolean` (number: Number)
Returns true if the provided number is finite (not infinite and a valid number). NOTE: - Maximum finite Number : 3.40282e+38 - Minimum finite Number : -3.40282e+38

### `floor` [A3 0.50]
- `floor num` -> `Number` (num: Number)
Returns the next **lowest** integer in relation to the provided number.

### `getGraphValues` [A3 1.92]
- `getGraphValues [[graphMinX, graphMaxX, graphMinY, graphMaxY, valueCount, randomOffset], x1, y1, x2, y2, ...]` -> `Array<Array<Number>>` (graphMinX: Number, graphMaxX: Number, graphMinY: Number, graphMaxY: Number, valueCount: Number, randomOffset: Number, xN: Number, yN: Number)
Generate graph y - coordinates of all input values within specific x and y range.

### `linearConversion` [A3 0.50]
- `linearConversion [minFrom, maxFrom, value, minTo, maxTo, clip]` -> `Number` (minFrom: Number, maxFrom: Number, value: Number, minTo: Number, maxTo: Number, clip?: Boolean=false)
Converts given value from given "from" range to wanted "to" range. If clipping is set to true, the resulting value is guaranteed to be within "to" range no matter what. NOTE: **Arma 3:** Faster alternative to BIS_fnc_linearConversion.

### `ln` [A3 0.50]
- `ln x` -> `Number` (x: Number)
Returns the natural logarithm of x.

### `log` [A3 0.50]
- `log x` -> `Number` (x: Number)
Base-10 logarithm of x.

### `matrixMultiply` [A3 1.92]
*Also in: Math - Vectors*
- `matrix1 matrixMultiply matrix2` -> `Array<Array<Number>>` (matrix1: Array<Array<Number>>, matrix2: Array<Array<Number>>)
Returns resulting matrix from the [multiplication](https://en.wikipedia.org/wiki/Matrix_multiplication) of two matrices. First matrix must be of the size n × **k**, while the second must be of the size **k** × m, i.e `columns` matrix1 == `rows` matrix2. The resulting matrix will be of the size n × m. If the shapes do not match, empty array [] will be returned.

### `matrixTranspose` [A3 1.92]
*Also in: Math - Vectors*
- `matrixTranspose matrix` -> `Array<Array<Number>>` (matrix: Array<Array<Number>>)
Returns [transposed](https://en.wikipedia.org/wiki/Transpose) version of the given matrix. The matrix is an Array of rows. Each row is an Array of corresponding column values for the row. The minimum number of rows is 1.

### `max` [A3 0.50]
- `a max b` -> `Number` (a: Number, b: Number)
The greater value of a and b.

### `min` [A3 0.50]
- `a min b` -> `Number` (a: Number, b: Number)
The smaller of a and b.

### `mod` [A3 0.50]
- `a mod b` -> `Number` (a: Number, b: Number)
Remainder of a divided by b.

### `not` [A3 0.50]
*Also in: Variables*
- `not a` -> `Boolean` (a: Boolean)
not a is exactly the same as ! a.

### `or` [A3 0.50]
*Also in: Variables*
- `a or b` -> `Boolean` (a: Boolean, b: Boolean)
- `a or b` -> `Boolean` (a: Boolean, b: Code) [since arma2oa 1.62]
Returns true if one or both conditions are true. In case of the alternative syntax, [lazy evaluation](https://en.wikipedia.org/wiki/Lazy_evaluation#Control_structures) is used. That means that if left operand is true, evaluation of the right side is skipped completely.

### `random` [A3 0.50]
- `random x` -> `Number` (x: Number)
- `random [min, mid, max]` -> `Number` (min: Number, mid: Number, max: Number) [since arma3 1.56]
- `seed random x` -> `Number` (seed: Number, x: Number) [since arma3 1.68]
- `seed random [x, y]` -> `Number` (seed: Number, x: Number, y: Number) [since arma3 1.68]
| | | |---|---| | | | | | | |---|---| | Syntax 1 | generates a random floating point value | | Syntax 2 | generates a [Gaussian Distribution](https://en.wikipedia.org/wiki/Normal_distribution) (ref: Technically, it is a rescaled [Bates distribution](https://en.wikipedia.org/wiki/Bates_distribution) with n = 4.<br>The distribution is split in two at its midpoint and scaled linearly such that its maximum lies at the specified midpoint.). It uses the same method as setTriggerTimeout command and is quite useful for e.g spawning loot, making more valuable items more rare | | Syntax 3 | generates a [seed-based](https://en.wikipedia.org/wiki/Random_seed) random number | | Syntax 4 | generates a [seed-based](https://en.wikipedia.org/wiki/Random_seed) random noise (**not** Perlin) texture based on provided seed and returning the value at supplied coordinates |

### `round` [A3 0.50]
- `round value` -> `Number` (value: Number)
Rounds the provided value to the closest integer.

### `sqrt` [A3 0.50]
- `sqrt x` -> `Number` (x: Number)
Returns square root of x.

### `toFixed` [A3 1.66]
*Also in: Strings*
- `number toFixed decimals` -> `String` (number: Number, decimals: Number)
- `toFixed decimals` -> `Nothing` (decimals: Number) [since arma3 1.72]
Converts a number into a string, keeping the specified number of decimals. If the desired number of decimals is higher than the actual number, nulls are added to create the desired decimal length. This command is almost identical in behaviour to JavaScript [toFixed()](https://developer.mozilla.org/en-US/docs/Web/JavaScript/Reference/Global_Objects/Number/toFixed) The alternative syntax acts as keyword and switches engine's Number to String global conversion into desired format, from the moment it is applied until the end of script. To reset output back to default at any time, use `toFixed -1` - see Example 5. NOTE: Converted number is never presented in scientific notation unlike with other number to string commands. Also Arma's default string conversion limits numbers to 6 [significant figures](https://en.wikipedia.org/wiki/Significant_figures), whereas with this command it is possible to preserve some extra precision - see Example 6.

### `true` [A3 0.50]
*Also in: Variables*
- `true` -> `Boolean`
Always true

**Also in this group:** `! a` (op: `!`) *(see Variables)*, `a != b` (op: `!=`) *(see Variables)*, `a && b` (op: `&&`) *(see Variables)*, `and` *(see Variables)*


## Math - Geometry

### `acos` [A3 0.50]
- `acos x` -> `Number` (x: Number)
ArcCosine of a number, result in Degrees

### `asin` [A3 0.50]
- `asin x` -> `Number` (x: Number)
Arcsine of a number, result in Degrees.

### `atan` [A3 0.50]
- `atan x` -> `Number` (x: Number)
Returns the **arcus tangens**.

### `atan2` [A3 0.50]
- `y atan2 x` -> `Number` (y: Number, x: Number)
ArcTangent of *y/x*. Used to determine the angle of a vector *[y,x]*. Result in Degrees between -180 and 180. NOTE: This command can handle *x* being 0, unlike when using atan, and will return 90 IMPORTANT: This command has higher precedence than the select command, therefore beware of the case below: `_pos select 0 atan2 (_pos select 1) // error (_pos select 0) atan2 (_pos sele...` Alternatively, consider using the # operator: `_pos # 0 atan2 _pos # 1`

### `atg` [A3 0.50]
- `atg x` -> `Number` (x: Number)
Returns the **arcus tangens**.

### `checkVisibility` [A3 1.56]
- `[ignore, LOD, ignore2] checkVisibility [beg, end]` -> `Number` (ignore: Object, LOD: String, ignore2?: Object=objNull, beg: PositionASL, end: PositionASL)
| Affected by | Not affected by | |---|---| | - terrain grid<br>- obstacles<br>- particles<br> (with `blockAIVisibility = 1`) | - daylight<br>- distance<br>- overcast<br>- fog | Checks if one position is visible from another position and how much. NOTE: Particles that have `blockAIVisibility` set to 1 will influence the result, but will never make checkVisibility return 0; an extremely small number will be returned instead.

### `cos` [A3 0.50]
- `cos x` -> `Number` (x: Number)
Cosine of a number, argument in degrees.

### `deg` [A3 0.50]
- `deg value` -> `Number` (value: Number)
Converts given value in radians to degrees. 1 degree equals 0.01745 radians or pi / 180. NOTE: `2 * pi ≙ 360° → 1 rad = 2 * pi / 360°`

### `distance` [AG | A3 0.50]
- `param1 distance param2` -> `Number` (param1: Object | PositionAGL | Position2D, param2: Object | PositionAGL | Position2D)
- `location1 distance location2` -> `Number` (location1: Location | Position | Position2D, location2: Location | Position | Position2D)
- `a distance b` -> `Number` (a: Number, b: Number) [since arma3 2.18]
Returns a distance in meters between Objects, Positions or Locations. IMPORTANT: If positions are supplied as arguments, the coordinates are treated as PositionAGL. If Position2D is supplied, z is assumed 0. If you need distance between two Position3D coordinates, use vectorDistance.

### `distance2D` [AG | A3 1.50]
- `from distance2D to` -> `Number` (from: Object | Position2D | Position3D, to: Object | Position2D | Position3D)
Returns a 2D distance (distance projected to X,Y plane) in meters between Objects and/or Positions.

### `distanceSqr` [A3 0.50]
- `var1 distanceSqr var2` -> `Number` (var1: Object | Position, var2: Object | Position)
- `location1 distanceSqr location2` -> `Number` (location1: Location | Position, location2: Location | Position)
- `a distanceSqr b` -> `Number` (a: Number, b: Number) [since arma3 2.18]
Computes the [squared distance](https://en.wikipedia.org/wiki/Euclidean_distance#Squared_Euclidean_distance) between two objects or positions. This command is faster than distance by saving a square root operation, useful for mass-checking distance without the need of the distance value itself.

### `intersect` [AG | A3 0.50]
- `[object, lodName] intersect [begPos, endPos]` -> `Array` (object: Object, lodName: String, begPos: PositionAGL, endPos: PositionAGL)
Finds named selections in object which are in specified LOD, intersected by given section of a line. Return value is in the form of [selection, distance]. Multiple returned arrays are nested within a single array. No intersection returns []. *lodName* could be one of the following: - "FIRE" - "VIEW" - "GEOM" - "IFIRE" - ("I" stands for Indirect, almost the same as FIRE) - Arma 3 v2.02 "PHYSX" - PhysX geometry LOD

### `lineIntersects` [AG | A3 0.50]
- `lineIntersects [begPos, endPos, objIgnore1, objIgnore2]` -> `Boolean` (begPos: PositionASL, endPos: PositionASL, objIgnore1?: Object=objNull, objIgnore2?: Object=objNull)
- `lineIntersects [[element1, element2, ...]]` -> `Array<Boolean>` (elementN: Array) [since arma3 2.20]
Checks for object intersection with a virtual line between two positions. Since Arma 3 v2.20, there is an alternative syntax that does multiple checks in parallel, faster than multiple calls. NOTE: - Does not work under water. - Max hardcoded distance is 1000m.

### `lineIntersectsObjs` [AG | A3 1.10]
- `lineIntersectsObjs [begPos, endPos, ignoreObj1, ignoreObj2, sortByDistance, flags]` -> `Array<Object>` (begPos: PositionASL, endPos: PositionASL, ignoreObj1?: Object, ignoreObj2?: Object, sortByDistance?: Boolean, flags?: Number)
- `lineIntersectsObjs [[element1, element2, ...]]` -> `Array<Array<Object>>` (elementN: Array) [since arma3 2.20]
Returns a list of objects intersected by the line from *begPos* to *endPos*. Since Arma 3 v2.20, there is an alternative syntax that does multiple checks in parallel, faster than multiple calls.

### `lineIntersectsSurfaces` [AG | A3 1.50]
- `lineIntersectsSurfaces [begPosASL, endPosASL, ignoreObj1, ignoreObj2, sortMode, maxResults, LOD1, LOD2, returnUnique]` -> `Array<Array>` (begPosASL: PositionASL, endPosASL: PositionASL, ignoreObj1?: Object=objNull, ignoreObj2?: Object=objNull, sortMode?: Boolean=true, maxResults?: Number=1, LOD1?: String="VIEW", LOD2?: String="FIRE", returnUnique?: Boolean=true)
- `lineIntersectsSurfaces [[element1, element2, ...]]` -> `Array<Array>` (elementN: Array) [since arma3 2.20]
Returns a list of intersections with surfaces and ground from *begPosASL* to *endPosASL*. Doesn't return intersection with sea surface. Works underwater, unlike lineIntersects. Hardcoded max distance: 5000m. IMPORTANT: - if *begPosASL* is under the ground and *endPosASL* is above it, the command will only return intersection with the ground, this is an engine limitation and none of the intersectXXX commands will work when initiated from under the ground. - only a single LOD is checked for intersection. LOD2 will only be checked if LOD1 is unavailable. Since Arma 3 v2.20, there is an alternative syntax that does multiple checks in parallel, faster than multiple calls.

### `lineIntersectsWith` [AG | A3 0.50]
- `lineIntersectsWith [begPos, endPos, objIgnore1, objIgnore2, sortByDistance]` -> `Array<Object>` (begPos: PositionASL, endPos: PositionASL, objIgnore1?: Object, objIgnore2?: Object, sortByDistance?: Boolean)
- `lineIntersectsWith [[element1, element2, ...]]` -> `Array<Array<Object>>` (elementN: Array) [since arma3 2.20]
Returns objects intersecting with the virtual line from *begPos* to *endPos*. By default, the resulting array of intersecting objects is unsorted (see *sortByDistance*). NOTE: - Does not work under water. - Max hardcoded distance is 1000m. Since Arma 3 v2.20, there is an alternative syntax that does multiple checks in parallel, faster than multiple calls.

### `pi` [A3 0.50]
- `pi` -> `Number`
pi (180 degrees converted to Radians).

### `rad` [A3 0.50]
- `rad value` -> `Number` (value: Number)
Converts given value in degrees to radians. 1 radian equals 180 degrees divided by pi.

### `sin` [A3 0.50]
- `sin x` -> `Number` (x: Number)
Sine of x.

### `tan` [A3 0.50]
- `tan x` -> `Number` (x: Number)
Tangent of x, argument in Degrees.

### `terrainIntersect` [A3 0.50]
- `terrainIntersect [start, end]` -> `Boolean` (start: PositionAGL, end: PositionAGL)
Checks for intersection of terrain between two AGL positions. Returns true if intersects with terrain. For ASL variant see terrainIntersectASL.

### `terrainIntersectASL` [A3 0.50]
- `terrainIntersectASL [start, end]` -> `Boolean` (start: PositionASL, end: PositionASL)
Checks for intersection of terrain between two ASL positions. Returns true if intersects with terrain. For AGL variant, see terrainIntersect.

### `terrainIntersectAtASL` [A3 1.68]
- `terrainIntersectAtASL [start, end]` -> `PositionASL` (start: PositionASL, end: PositionASL)
Checks for intersection of terrain between two ASL positions. Same as terrainIntersectASL but returns the intersection ASL position.

### `tg` [A3 0.50]
- `tg x` -> `Number` (x: Number)
Identical to tan


## Math - Vectors

### `setVectorDir` [AL EG | A3 0.50]
- `object setVectorDir vectorDir` -> `Nothing` (object: Object, vectorDir: Vector3D)
Set object's direction vector. Up vector will remain unchanged.

### `setVectorDirAndUp` [AL EG | A3 0.50]
- `vehicle setVectorDirAndUp [vectorDir, vectorUp]` -> `Nothing` (vehicle: Object, vectorDir: Vector3D, vectorUp: Vector3D)
Sets orientation of an object. The command takes 2 vector arrays, one for vectorDir and one for vectorUp. Default object orientation will always have vectorDir pointing forward (North) along Y axis and vectorUp pointing up along Z axis - [[0,1,0],[0,0,1]], as shown on the diagram below (see also BIS_fnc_transformVectorDirAndUp). When attaching object to an object the axes are relative to the object that gets the attachment. If it is player object for example, then X goes from left to right, Y goes from back to front, and Z goes from down up. The setDir command is incompatible with setVectorDirAndUp and should not be used together on the same object. Using setVectorDirAndUp alone should be sufficient for any orientation.

### `setVectorUp` [AL EG | A3 0.50]
- `object setVectorUp vectorUp` -> `Nothing` (object: Object, vectorUp: Vector3D)
Set object's up vector. Direction of the object remain unchanged. Default object's vectorUp is [0,0,1].

### `vectorAdd` [A3 1.22]
- `vector1 vectorAdd vector2` -> `Array<Number>` (vector1: Array<Number>, vector2: Array<Number>)
Adds two arrays of numbers. Replaces BIS_fnc_vectorAdd. NOTE: **Since Arma 3 v2.14:** Since Arma 3 v2.14 any count of numbers is valid, if one array is larger than the other, the remaining elements are inserted without change. Before Arma 3 v2.14, the first argument had to be vector 3D, or Arma 3 v2.00 2D (Which still returned 3D result, with z coordinate defaulted to 0)

### `vectorCos` [A3 1.22]
- `vector1 vectorCos vector2` -> `Number` (vector1: Vector3D | Vector2D, vector2: Vector3D | Vector2D)
Cosine of angle between two 3D or 2D vectors.

### `vectorCrossProduct` [A3 1.22]
- `vector1 vectorCrossProduct vector2` -> `Vector3D` (vector1: Vector3D | Vector2D, vector2: Vector3D | Vector2D)
Cross product of two 3D vectors. In layman's terms, if you have a polygon (surface) defined by 3 points, you can find a normal to it (just like terrain surfaceNormal). To invert direction of the normal, swap arguments around.

### `vectorDiff` [A3 1.22]
- `vector1 vectorDiff vector2` -> `Array<Number>` (vector1: Array<Number>, vector2: Array<Number>)
Subtracts one 3D vector from another. (vector1 - vector2) NOTE: **Since Arma 3 v2.14:** Since Arma 3 v2.14 any count of numbers is valid, if one array is larger than the other, the remaining elements are inserted without change. Before Arma 3 v2.14, the first argument had to be vector 3D, or Arma 3 v2.00 2D (Which still returned 3D result, with z coordinate defaulted to 0)

### `vectorDir` [AG | A3 0.50]
- `vectorDir object` -> `Vector3D` (object: Object)
Returns an object's direction vector in world space. IMPORTANT: The vector is **not necessarily normalized**. The magnitude of the vector depends on the object's scale. For an object facing one of the cardinal directions on perfectly flat ground (parallel to the XY-plane of the world space), vectorDir returns simple values: - `[0, 1, 0]` if the object is facing directly north - `[1, 0, 0]` if the object is facing directly east - `[0, -1, 0]` if the object is facing directly south - `[-1, 0, 0]` if the object is facing directly west

### `vectorDirVisual` [AG | A3 1.32]
*Also in: Render Time Scope*
- `vectorDirVisual object` -> `Vector3D` (object: Object)
Returns an object's direction vector in world space and render time scope. IMPORTANT: The vector is **not necessarily normalized**. The magnitude of the vector depends on the object's scale. For an object facing one of the cardinal directions on perfectly flat ground (parallel to the XY-plane of the world space), vectorDirVisual returns simple values: - `[0, 1, 0]` if the object is facing directly north - `[1, 0, 0]` if the object is facing directly east - `[0, -1, 0]` if the object is facing directly south - `[-1, 0, 0]` if the object is facing directly west

### `vectorDistance` [A3 1.22]
- `point1 vectorDistance point2` -> `Number` (point1: Position3D | Position2D, point2: Position3D | Position2D)
Returns [Euclidean distance](https://en.wikipedia.org/wiki/Euclidean_distance) between two points.

### `vectorDistanceSqr` [A3 1.22]
- `vector1 vectorDistanceSqr vector2` -> `Number` (vector1: Vector3D | Vector2D, vector2: Vector3D | Vector2D)
Squared distance between two 3D vectors.

### `vectorDotProduct` [A3 1.22]
- `vector1 vectorDotProduct vector2` -> `Number` (vector1: Array<Number>, vector2: Array<Number>)
Dot product of two 3D vectors. NOTE: **Since Arma 3 v2.14:** Since Arma 3 v2.14 any count of numbers is valid, but both arrays must be same length. Before Arma 3 v2.14, the first argument had to be vector 3D, or Arma 3 v2.00 2D (With z coordinate defaulted to 0)

### `vectorFromTo` [A3 1.26]
- `vector1 vectorFromTo vector2` -> `Vector3D` (vector1: Vector3D | Vector2D, vector2: Vector3D | Vector2D)
Unit vector, equal to direction from vector1 to vector2. In other words this command produces normalised vector between given 2 points. To get a non-normalised vector, use vectorDiff.

### `vectorLinearConversion` [A3 1.92]
- `vectorLinearConversion [rangeFrom, rangeTo, rangeValue, vectorFrom, vectorTo, clip]` -> `Vector3D` (rangeFrom: Number, rangeTo: Number, rangeValue: Number, vectorFrom: Vector3D, vectorTo: Vector3D, clip?: Boolean=false)
Interpolates vector between the given *vectorFrom* and *vectorTo* value according to the given range value.

### `vectorMagnitude` [A3 1.22]
- `vectorMagnitude vector` -> `Number` (vector: Array<Number>)
Magnitude of a 3D vector. NOTE: **Since Arma 3 v2.14:** Since Arma 3 v2.14 any count of numbers is valid. Before Arma 3 v2.14, the argument had to be vector 3D, or Arma 3 v2.00 2D (With z coordinate defaulted to 0)

### `vectorMagnitudeSqr` [A3 1.22]
- `vectorMagnitudeSqr vector` -> `Number` (vector: Array<Number>)
Squared magnitude of a 3D vector. NOTE: **Since Arma 3 v2.14:** Since Arma 3 v2.14 any count of numbers is valid. Before Arma 3 v2.14, the argument had to be vector 3D, or Arma 3 v2.00 2D (With z coordinate defaulted to 0)

### `vectorModelToWorld` [A3 1.72]
- `object vectorModelToWorld modelDir` -> `Vector3D` (object: Object, modelDir: Vector3D)
Converts vector direction from model to world space. IMPORTANT: For scaled objects, the resulting vector's magnitude will also be multiplied by the object scale.

### `vectorModelToWorldVisual` [A3 1.72]
*Also in: Render Time Scope*
- `object vectorModelToWorldVisual modelDir` -> `Vector3D` (object: Object, modelDir: Vector3D)
Converts vector from model to world space in render time scope. IMPORTANT: For scaled objects, the resulting vector's magnitude will also be multiplied by the object scale.

### `vectorMultiply` [A3 1.22]
- `numArray vectorMultiply multiplier` -> `Array<Number>` (numArray: Array<Number>, multiplier: Number | Array<Number>)
Multiplies an array of numbers by a scalar or another array of numbers. NOTE: **Since Arma 3 v2.14:** Since Arma 3 v2.14 any count of numbers is valid, if one array is larger than the other, the remaining elements are inserted without change. Before Arma 3 v2.14, the first argument had to be vector 3D, or Arma 3 v2.00 2D (Which still returned 3D result, with z coordinate defaulted to 0)

### `vectorNormalized` [A3 1.26]
- `vectorNormalized vector` -> `Vector3D` (vector: Array<Number>)
Returns normalised vector (unit vector, vectorMagnitude == 1) of given vector. If given vector is 0 result is a 0 vector as well. NOTE: - Arma 3 v2.14 any count of numbers is valid - Arma 3 v2.00 now supports Vector2D (z defaulted to 0) - Arma 3 v1.26 command introduction, only works with Vector3D

### `vectorSide` [AG | A3 2.14]
- `vectorSide object` -> `Vector3D` (object: Object)
Returns an object's side vector in world space. IMPORTANT: The vector is **not necessarily normalized**. The magnitude of the vector depends on the object's scale.

### `vectorSideVisual` [AG | A3 2.14]
*Also in: Render Time Scope*
- `vectorSideVisual object` -> `Vector3D` (object: Object)
Returns an object's side vector in world space and render time scope. IMPORTANT: The vector is **not necessarily normalized**. The magnitude of the vector depends on the object's scale.

### `vectorUp` [AG | A3 0.50]
- `vectorUp object` -> `Vector3D` (object: Object)
Returns an object's up vector in world space. IMPORTANT: The vector is **not necessarily normalized**. The magnitude of the vector depends on the object's scale.

### `vectorUpVisual` [AG | A3 1.32]
*Also in: Render Time Scope*
- `vectorUpVisual object` -> `Vector3D` (object: Object)
Returns an object's up vector in world space and render time scope. IMPORTANT: The vector is **not necessarily normalized**. The magnitude of the vector depends on the object's scale.

### `vectorWorldToModel` [A3 1.72]
- `object vectorWorldToModel worldDir` -> `Vector3D` (object: Object, worldDir: Vector3D)
Converts vector direction from world to model space. IMPORTANT: For scaled objects, the resulting vector's magnitude will be divided by the object scale.

### `vectorWorldToModelVisual` [A3 1.72]
*Also in: Render Time Scope*
- `object vectorWorldToModelVisual worldDir` -> `Vector3D` (object: Object, worldDir: Vector3D)
Converts vector direction from world to model space in render time scope. IMPORTANT: For scaled objects, the resulting vector's magnitude will be divided by the object scale.

**Also in this group:** `matrixMultiply` *(see Math)*, `matrixTranspose` *(see Math)*


## Mines

### `addOwnedMine` [AG EL | A3 1.62]
- `unit addOwnedMine mine` -> `Nothing` (unit: Object, mine: Object)
Sets ownership of a remotely detonatable mine to a unit. If the unit is a player, an action that allows the player to detonate the mine is added to the action menu.

### `allMines` [A3 1.24]
- `allMines` -> `Array<Object>`
Returns an array of all mines in the mission

### `createMine` [A3 0.50]
- `createMine [type, position, markers, placement]` -> `Object` (type: String, position: Object | PositionAGL, markers: Array<String>, placement: Number)
Creates a mine of the given type. If the *markers* array only contains one marker name, it is ignored and the *position* parameter is used instead. If *markers* contains multiple marker names, one of them is chosen randomly and used as the center of the placement area. This command creates objects of the `CfgAmmo` class named in `configFile >> "CfgVehicles" >> _type >> "ammo"`. NOTE: Unit ability to detect mines depends on many factors: The starting value is defined in config, for example `./CfgVehicles/B_soldier_F/detectSkill`, which in this case is 12. Mine specialist value for example, defined in `./CfgVehicles/B_soldier_exp_F/detectSkill` is 38. This value is then dynamically reduced depending on factors such as distance, if a unit is in a vehicle, if it is day or night time, how directly unit is looking at the mine, how fast unit is moving, how inconspicuous is the mine or even if it is visible.

### `detectedMines` [A3 1.24]
- `detectedMines side` -> `Array<Object>` (side: Side)
Returns an array of all mines detected by a given side

### `getAllOwnedMines` [A3 1.62]
- `getAllOwnedMines unit` -> `Array<Object>` (unit: Object)
Gets all mine objects this unit has ownership over.

### `mineActive` [AG | A3 0.50]
- `mineActive obj` -> `Boolean` (obj: Object)
Checks if the given mine is active.

### `mineDetectedBy` [A3 1.24]
- `mine mineDetectedBy side` -> `Boolean` (mine: Object, side: Side)
Returns true if mine has been detected by a given side

### `removeAllOwnedMines` [A3 1.62]
- `removeAllOwnedMines unit` -> `Nothing` (unit: Object)
Removes ownership of all owned mines/explosive devices of the given unit

### `removeOwnedMine` [A3 1.62]
- `unit removeOwnedMine mine` -> `Nothing` (unit: Object, mine: Object)
Removes ownership over a remotely detonatable mine from the unit.

### `revealMine` [A3 0.50]
- `side revealMine mine` -> `Nothing` (side: Side, mine: Object)
Sets given mine as known to the side. (Knowledge about a mine is always shared across all units in a side.)


## Mission Information

### `activateKey` [A3 0.50]
- `activateKey keyname` -> `Nothing` (keyname: String)
Activates the given keyname for the current user profile. The keys are used to unlock missions or campaigns. See `keys`, `keysLimit` and `doneKeys` in the Description.ext#Mission Keys chapter.

### `deActivateKey` [A3 0.50]
- `deActivateKey keyname` -> `Nothing` (keyname: String)
Deactivates the given keyname for the current user profile. The keys are used to unlock missions or campaigns. See keys, keysLimit and doneKeys in the description.ext file of the missions.

### `enableSaving` [A3 0.50]
- `enableSaving enable` -> `Nothing` (enable: Boolean)
- `enableSaving [enable, save]` -> `Nothing` (enable: Boolean, save: Boolean)
Enable / disable saving of the game with an optional autosave.

### `endMission` [AL EL | A3 0.50]
- `endMission endType` -> `Nothing` (endType: String)
Finish the mission. **Mission saves are deleted**. Use failMission if they should not be. NOTE: **Arma 3:** To maintain Arma 3 visual style, it is recommended to use BIS_fnc_endMission instead.

### `failMission` [A3 0.50]
- `failMission endtype` -> `Nothing` (endtype: String)
Finish the mission. If the server is set to run persistent mission, failMission will not end the mission when last player gets kicked to the lobby. Use endMission to end the mission. The end type can be: - "CONTINUE" - this is default type, basically an alias to do nothing - "KILLED" - "LOSER" - "END1" - "END2" - "END3" - "END4" - "END5" - "END6" **Mission saves won't be deleted**. NOTE: **Arma 3:** To maintain Arma 3 visual style, it is recommended to use BIS_fnc_endMission instead.

### `forceEnd` [EL | A3 0.50]
- `forceEnd` -> `Nothing`
Forces mission ending (set with endMission) even if a camera effect or any another condition delays the endMission (mostly in Operation Flashpoint).

### `getMissionDLCs` [A3 1.62]
*Also in: DLC*
- `getMissionDLCs` -> `Array<String>`
Returns list of DLCs that are used in the mission. IMPORTANT: The list is created from units listed in mission.sqm and does **not** detect units later created by scripts.

### `getMissionLayers` [A3 1.56]
- `getMissionLayers` -> `Array<String>`
Returns a list of all layers created in Eden Editor. Designed to be used during a scenario. Default layers (BLUFOR, OPFOR...) are not returned.

### `isKeyActive` [A3 0.50]
- `isKeyActive keyName` -> `Boolean` (keyName: String)
Checks whether the given key is active in the current user profile. See keys, keysLimit and doneKeys in the description.ext file of the missions.

### `isSaving` [A3 2.08]
- `isSaving` -> `Boolean`
Returns the status of autosave request, made when saveGame command is executed. When request is made, the command immediately returns true. The engine then handles the saving and when it is done, the command returns false.

### `isSteamMission` [A3 0.74]
- `isSteamMission` -> `Boolean`
Returns true if the current mission is a Steam Workshop mission.

### `loadGame` [A3 0.50]
- `loadGame` -> `Nothing`
Loads game from the last autosave made with saveGame. If no autosave exists, restarts the mission. When used in campaign it will also deduct 1 life, defined in: `campaignConfigFile >> "Campaign" / "ChapterName" / "MissionName" / "lives"` NOTE: A `"Loaded"` mission event handler is available; it is important that it is added in `preInit` in order for it to fire on load from save.

### `markAsFinishedOnSteam` [A3 0.74]
- `markAsFinishedOnSteam` -> `Boolean`
Marks current mission as finished on Steam. Returns true if Steam query is successfully started or false otherwise.

### `missionEnd` [A3 2.06]
- `missionEnd` -> `Array`
Returns mission end type and how it was ended or an empty array [] is mission was not ended.

### `missionName` [A3 0.50]
- `missionName` -> `String`
Return currently loaded mission file (path to mission.pbo, relative to game exe).

### `missionNameSource` [A3 2.02]
- `missionNameSource` -> `String`
Return workshop-compatible currently loaded mission file (path to mission.pbo, relative to game exe). NOTE: - missionName will return the Workshop user-friendly mission name, whereas missionNameSource will take the information from mission.sqm. - pre-v2.02 missions may return an empty string.

### `missionStart` [A3 0.50]
- `missionStart` -> `Array<Number>`
Returns date and time when mission started. Because this command returns the time of the actual start of the mission, it might not be available in *pre-init* or *init*, but is guaranteed to be available in *post-init* when `time > 0`.

### `missionVersion` [A3 1.56]
- `missionVersion` -> `Number`
Returns the version of the current mission. - Mission from the 2D Editor: 12 - Mission from the Eden Editor: 15 and higher (for example current version for Eden Editor mission in Arma 3 v1.57 is 51)

### `saveGame` [A3 0.50]
- `saveGame` -> `Nothing`
Autosaves the game (used for Retry). The saving is not started immediately, the request for autosave is made instead. To check the status of the request, use isSaving. The game can then be loaded from the last autosave with loadGame. Will not save if the player is null or dead. NOTE: **Arma 3:** Since Arma 3 v1.88 a `"OnSaveGame"` scripted event handler is available.

### `savingEnabled` [A3 0.50]
- `savingEnabled` -> `Boolean`
Check if saving the game is enabled. NOTE: **Arma 3:** If saving is disabled by Eden Editor mission attribute, this command will still return true.

### `selectBestPlaces` [A3 0.50]
- `selectBestPlaces [position, radius, expression, precision, sourcesCount]` -> `Array<Array>` (position: Object | Position3D | Position2D, radius: Number, expression: String, precision: Number, sourcesCount: Number)
Find the places with the maximum value of *expression* in the given area. Places can be on water. Results are sorted by value. Search pattern is randomised every command execution.

### `setDate` [EL | A3 0.50]
*Also in: Environment*
- `setDate date` -> `Nothing` (date: Date)
Sets mission date and time. Players joining after mission start will get the current server date including the year. IMPORTANT: While the game creates February 29th in a leap year, it removes December 31st. For example, `setDate [1980,12,31,12,0]` will result in the game jumping to [1981,1,1,12,0] as 1980 is a leap year.

### `worldName` [A3 0.50]
- `worldName` -> `String`
Return the name of the currently loaded world.

### `worldSize` [A3 1.48]
- `worldSize` -> `Number`
Returns the engine calculated size (terrain side length) of the current world in meters. In Arma, terrains are always square. (BIS_fnc_mapSize may return the same value, but is just a simple look up in config).

**Also in this group:** `dayTime` *(see Environment)*, `enableEndDialog` *(see Camera Control)*, `estimatedEndServerTime` *(see Time)*, `estimatedTimeLeft` *(see Time)*, `getMissionConfig` *(see Config)*, `getMissionConfigValue` *(see Config)*, `getMissionLayerEntities` *(see Eden Editor)*, `getMissionPath` *(see System)*, `loadStatus` *(see Weapon Pool)*, `missionDifficulty` *(see Difficulty)*, `saveStatus` *(see Weapon Pool)*, `serverTime` *(see Time)*, `setTimeMultiplier` *(see Time)*, `time` *(see Time)*, `timeMultiplier` *(see Time)*, `uiTime` *(see Time)*


## Mods and Addons

### `activateAddons` [A3 0.50]
- `activateAddons addonsList` -> `Nothing` (addonsList: Array<String>)
Activates the listed addons.

### `activatedAddons` [A3 1.14]
- `activatedAddons` -> `Array<String>`
Returns a list of all activated addons.

### `addonFiles` [A3 2.00]
- `addonFiles [prefix, fileExtension]` -> `Array<String>` (prefix: String, fileExtension?: String)
Returns a list of files present in the addon. NOTE: Querying protected `.ebo` addons will return an empty array `[]`.

### `allAddonsInfo` [A3 2.00]
- `allAddonsInfo` -> `Array<Array>`
Returns the list of all loaded addons.

### `configSourceAddonList` [A3 1.58]
*Also in: Config*
- `configSourceAddonList config` -> `Array<String>` (config: Config)
Returns an array of addons (CfgPatches) in which the given config class is defined.

### `configSourceMod` [A3 1.38]
- `configSourceMod config` -> `String` (config: Config)
Returns modDir of the mod that given config class was loaded from.

### `configSourceModList` [A3 1.40]
- `configSourceModList config` -> `Array<String>` (config: Config)
Returns an array of mods (CfgMods) in which the given config class is defined.

### `getLoadedModsInfo` [A3 2.00]
- `getLoadedModsInfo` -> `Array<Array>`
Returns information about all loaded modifications. NOTE: The first 7 values are equal to what is printed in RPT on game startup in the `======== mods =======` category.

### `modParams` [A3 1.62]
- `modParams [modClass, options]` -> `Array` (modClass: String, options: Array<String>)
Returns list of mod parameters according to given options, values are in same order as the given options.

### `unitAddons` [A3 1.00]
- `unitAddons className` -> `Array<String>` (className: String)
Returns list with addons the unit belongs to.

### `verifySignature` [A3 0.50]
- `verifySignature filename` -> `Boolean` (filename: String)
Check if file is signed by any key present in game keys folders. On clients, it does not check against the keys accepted by server.


## Multiplayer

### `addMPEventHandler` [AG EG | A3 0.50]
*Also in: Event Handlers*
- `object addMPEventHandler [type, expression]` -> `Number` (object: Object, type: String, expression: String | Code)
Adds a multiplayer event handler (EH) to the given object and returns EH handle. See Event Handlers. IMPORTANT: A Multiplayer Event Handler is **not** saved in a save file and therefore will not be restored on load - use it accordingly.

### `addScore` [AG EG SE | A3 0.50]
- `unit addScore score` -> `Nothing` (unit: Object, score: Number)
Adds a number to the score of a unit. Negative values will remove from the score.

### `admin` [SE | A3 1.70]
- `admin ownerID` -> `Number` (ownerID: Number)
This is dedicated server command, which queries the admin state of any client on the network by their client (owner) id. NOTE: To self-check the admin state of a local client, use BIS_fnc_admin.

### `allPlayers` [A3 1.48]
*Also in: Object Detection*
- `allPlayers` -> `Array<Object>`
Returns a list of all units controlled by connected clients. This includes: - Normal human players (including dead players) - Virtual Entities (see *Systems* → *Logic Entities* → *Virtual Entities* in the Eden Editor) - Headless Clients (`HeadlessClient_F`) - Virtual Curators (`VirtualCurator_F`, `*_VirtualCurator_F`) - Virtual Spectators (`VirtualSpectator_F`) Use BIS_fnc_listPlayers or see Example 1 to only get human players.

### `allUsers` [SE | A3 2.06]
*Also in: Object Detection*
- `allUsers` -> `Array<String>`
Returns a list of player ids of all the users on an MP server. NOTE: This also lists Headless Clients.

### `clientOwner` [A3 1.56]
- `clientOwner` -> `Number`
Returns the machine network ID of the client executing the command.

### `didJIP` [A3 1.50]
- `didJIP` -> `Boolean`
Checks if the current client Joined In Progress.

### `didJIPOwner` [SE | A3 1.50]
- `didJIPOwner object` -> `Boolean` (object: Object)
Checks if the current owner of supplied Object Joined In Progress. Returns false on clients.

### `disableRemoteSensors` [EL | A3 1.52]
- `disableRemoteSensors state` -> `Nothing` (state: Boolean)
This command will halt raycasting calculations (on the local machine only) for all groups which don't contain *any* local entities. Units, that are not in a group with at least one local member, will not check visibility of other units. This will cause, that remote units will not have updated knowsAbout and it will save some CPU time. If a group contains a single local entity then calculations will still be performed for the entire group. These raycasts are used to determine what other entities an entity can see, and they take a lot of CPU time. This is of course a bit of a trick, because rather than a true optimization, it disables part of the simulation. However, there are certainly types of scenarios where these raycasts are not needed. An example is a fully Player-versus-Player scenario, where the visibility between every combination of player entity is not needed. So why not disable this by default? There are cases where you do require these raycasts, for example in stealth scenarios. Without them, commands like knowsAbout, nearTargets and targetKnowledge will only function for local units! The commands themselves are local, can be used on servers and clients, and the state is reset when the scenario ends. So, carefully consider whether your scenario can benefit from this method.

### `forceRespawn` [AL EG | A3 1.04]
- `forceRespawn unit` -> `Nothing` (unit: Object)
Forces the unit to respawn. The effect is as if the player pressed the RESPAWN button in the game pause menu; the unit is killed but there is no "X was killed" message and no score adjustment.

### `getClientState` [A3 1.08]
- `getClientState` -> `String`
Returns client state in network game. Works on both, client and dedicated server. The following states are possible: | getClientStateNumber | getClientState | Description | |---|---|---| | 0 | "NONE" | No client (or singleplayer) | | 1 | "CREATED" | Client is created | | 2 | "CONNECTED" | Client is connected to server, message formats are registered | | 3 | "LOGGED IN" | Identity is created | | 4 | "MISSION SELECTED" | Mission is selected | | 5 | "MISSION ASKED" | Server was asked to send / not send mission | | 6 | "ROLE ASSIGNED" | Role was assigned (and confirmed) | | 7 | "MISSION RECEIVED" | Mission received | | 8 | "GAME LOADED" | Island loaded, vehicles received | | 9 | "BRIEFING SHOWN" | Briefing was displayed | | 10 | "BRIEFING READ" | Ready to play mission | | 11 | "GAME FINISHED" | Game was finished | | 12 | "DEBRIEFING READ" | Debriefing read, ready to continue with next mission |

### `getClientStateNumber` [A3 1.56]
- `getClientStateNumber` -> `Number`
Returns client state in network game. Works on both, client and dedicated server. The following states are possible: | getClientStateNumber | getClientState | Description | |---|---|---| | 0 | "NONE" | No client (or singleplayer) | | 1 | "CREATED" | Client is created | | 2 | "CONNECTED" | Client is connected to server, message formats are registered | | 3 | "LOGGED IN" | Identity is created | | 4 | "MISSION SELECTED" | Mission is selected | | 5 | "MISSION ASKED" | Server was asked to send / not send mission | | 6 | "ROLE ASSIGNED" | Role was assigned (and confirmed) | | 7 | "MISSION RECEIVED" | Mission received | | 8 | "GAME LOADED" | Island loaded, vehicles received | | 9 | "BRIEFING SHOWN" | Briefing was displayed | | 10 | "BRIEFING READ" | Ready to play mission | | 11 | "GAME FINISHED" | Game was finished | | 12 | "DEBRIEFING READ" | Debriefing read, ready to continue with next mission |

### `getPlayerID` [A3 2.02]
*Also in: Markers*
- `getPlayerID unit` -> `String` (unit: Object)
Returns user DirectPlay ID, which can be used with getUserInfo, and is found in allMapMarkers results and in some mission event handlers such as PlayerConnected.

### `getPlayerScores` [A3 1.56]
- `getPlayerScores unitName` -> `Array` (unitName: Object)
Returns the unit's table of scores (infantry kills, soft vehicle kills, armor kills, air kills, deaths, total score) **in multiplayer** or an empty array in singleplayer. IMPORTANT: This command does not work (returns empty array) if the unit's side has been changed (e.g `[player] joinSilent createGroup east`).

### `getPlayerUID` [AG | A3 0.50]
- `getPlayerUID unit` -> `String` (unit: Object)
Return a UniqueID of the given unit (player). NOTE: **Arma 3:** The returned string is the player's steamID64: `private _steamProfileUrl = "http://steamcommunity.com/profiles/" + (getPlayerUID player);` IMPORTANT: Prior to Arma 2: Operation Arrowhead v1.60, the result always consisted of a stringified number (see getPlayerUIDOld), but always had to be considered and processed as a String. Converting it to a Number could cause precision problems, as Number cannot accurately represent integers above 16777216 (224). Moreover, games since Arma 2: Operation Arrowhead v1.61 provide a value that is not all-numeric. NOTE: Prior to Arma 3 v2.02, in some cases the identity of certain player units could fail to propagate to other clients and the server, which caused isPlayer and getPlayerUID to incorrectly return `false` and `""` respectively, where the affected units were not local. See [this bug report (GitHub)](https://github.com/michail-nikolaev/task-force-arma-3-radio/issues/1096) for more info. This was supposedly fixed, but you should remain vigilant toward false negatives nonetheless.

### `getRespawnVehicleInfo` [AG | A3 2.18]
- `getRespawnVehicleInfo vehicle` -> `Array` (vehicle: Object)
- `vehicle getRespawnVehicleInfo index` -> `Anything` (vehicle: Object, index: Number)
Returns various properties for the respawning vehicle (see Vehicle Respawn). All properties are synched over the network and should be the same on every client including JIP.

### `getServerInfo` [SE | A3 2.20]
- `getServerInfo` -> `HashMap`
Get the current server instance's settings from server config. NOTE: Player-hosted (non-dedicated) servers have fewer entries as they do not use a server config file.

### `getUserInfo` [SE | A3 2.06]
*Also in: Object Detection*
- `getUserInfo playerID` -> `Array` (playerID: String)
- `playerID getUserInfo infoIndex` -> `Anything` (playerID: String, infoIndex: Number) [since arma3 2.18]
Returns extended information about given server user.

### `groupOwner` [AG SE | A3 1.40]
- `groupOwner group` -> `Number` (group: Group)
Returns the machine network ID of the client to which the group is local. This command only works when called from the server. When called from a client, it always returns 0.

### `hasInterface` [A3 0.50]
- `hasInterface` -> `Boolean`
Returns true if the computer has an interface (a real player). False for a dedicated server or for a headless client.

### `hostMission` [A3 0.50]
- `hostMission [configEntry, activeDisplay]` -> `Nothing` (configEntry: Config, activeDisplay: Display)
Host the multiplayer mission defined in the config class and opens the lobby with the scenario loaded. Must be called in UI action from a dialog.

### `isDedicated` [A3 0.50]
- `isDedicated` -> `Boolean`
Returns true if the machine executing the command is a dedicated multiplayer server. Returns false in single player.

### `isMultiplayer` [A3 0.50]
- `isMultiplayer` -> `Boolean`
Return true if multiPlayer.

### `isMultiplayerSolo` [A3 1.66]
- `isMultiplayerSolo` -> `Boolean`
Returns true when playing a game in **solo multiplayer** (for example Apex coop campaign PLAY SOLO option).

### `isPlayer` [AG | A3 0.50]
- `isPlayer unit` -> `Boolean` (unit: Object)
- `isPlayer [person]` -> `Boolean` (person: Object) [since arma3 2.06]
Checks if given person is a player. Returns true for headless clients as well. NOTE: Prior to Arma 3 v2.02, in some cases the identity of certain player units could fail to propagate to other clients and the server, which caused isPlayer and getPlayerUID to incorrectly return `false` and `""` respectively, where the affected units were not local. See [this GitHub bug report](https://github.com/michail-nikolaev/task-force-arma-3-radio/issues/1096) for more info. Remain vigilant toward potential false negatives. IMPORTANT: When used on vehicles, this command will return true if effectiveCommander of the vehicle is player. Just because it returns true does not automatically mean we have a player unit. Unlike main syntax, alternative syntax always returns false when used on vehicles, even if they're controlled by a player.

### `isRemoteExecuted` [A3 1.66]
- `isRemoteExecuted` -> `Boolean`
Returns true if the code context is being remote executed by remoteExec or remoteExecCall. In SP always returns false. See also isRemoteExecutedJIP: | command | Single Player | Multiplayer | | |---|---|---|---| | command | Single Player | Direct remoteExec | JIP remoteExec | | isRemoteExecuted | ✗ | ✓ | ✓ | | isRemoteExecutedJIP | ✗ | ✗ | ✓ |

### `isRemoteExecutedJIP` [A3 1.68]
- `isRemoteExecutedJIP` -> `Boolean`
Returns true if the code context is being remote executed from the JIP queue by remoteExec or remoteExecCall (when JIP param was set). It is a subset of isRemoteExecuted: | command | Single Player | Multiplayer | | |---|---|---|---| | command | Single Player | Direct remoteExec | JIP remoteExec | | isRemoteExecuted | ✗ | ✓ | ✓ | | isRemoteExecutedJIP | ✗ | ✗ | ✓ |

### `isServer` [A3 0.50]
- `isServer` -> `Boolean`
Returns true if the machine executing the command is the server in a multiplayer game or is running single player. It will return true for both dedicated and player-hosted server. See also Multiplayer Scripting/machines.

### `local` [AG | A3 0.50]
- `local object` -> `Boolean` (object: Object | Group)
- `local variable = value` -> `Nothing` [since arma2 1.00]
Check if given unit is local on the computer in multiplayer games - see Multiplayer Scripting - Locality. This can be used to determine on which computer some code must be run. In single player all objects are local.

### `logNetwork` [A3 1.56]
*Also in: Diagnostic*
- `logNetwork [logFile, filter]` -> `Number` (logFile: String, filter?: Array<String>)
Registers new log file recording a network traffic and returns handle of the log. The log file is saved inside the Arma 3 root folder. IMPORTANT: logNetwork can potentially create a large log file.

### `logNetworkTerminate` [A3 1.56]
*Also in: Diagnostic*
- `logNetworkTerminate handle` -> `Nothing` (handle: Number)
Terminates a network log file started with logNetwork with the given handle

### `netId` [A3 0.50]
- `netId objOrGroup` -> `String` (objOrGroup: Object | Group)
Get the unique ID of an object or a group.

### `objectFromNetId` [A3 0.50]
- `objectFromNetId id` -> `Object` (id: String)
Get object with given unique ID. For groups, use groupFromNetId.

### `onPlayerConnected` [SE | A3 0.50]
*Also in: Event Handlers*
- `onPlayerConnected code` -> `Nothing` (code: String | Code)
This command will execute the provided code on the server whenever a player connects to a multiplayer session. NOTE: **Arma 3:** Since Arma 3 v1.58 a stackable MissionEventHandler is available and should be used: PlayerConnected. Before that, the functions BIS_fnc_addStackedEventHandler and BIS_fnc_removeStackedEventHandler should be used instead in order to keep compatibility between official and community content.

### `onPlayerDisconnected` [SE | A3 0.50]
*Also in: Event Handlers*
- `onPlayerDisconnected code` -> `Nothing` (code: String | Code)
This command will execute attached code whenever a player is leaving an MP session. The code will receive a number of special variables:

### `owner` [AG SE | A3 0.50]
- `owner object` -> `Number` (object: Object)
On server machine, returns the machine network ID of the client to which the object is local. Otherwise returns 0. For use on clients clientOwner command is available. To find out the owner of a Group, use groupOwner.

### `playableSlotsNumber` [A3 1.06]
- `playableSlotsNumber side` -> `Number` (side: Side)
Returns the number of available slots in mission per side (both empty and taken). In singleplayer mission, it returns number of playable units per side.

### `playableUnits` [A3 0.50]
*Also in: Object Detection*
- `playableUnits` -> `Array<Object>`
Returns a list of playable units in a multiplayer game (occupied by both AI or players), created on the following sides east/opfor, west/blufor, resistance/independent and civilian only. Does not contain units of sideLogic. NOTE: This command returns an empty array in Singleplayer; use switchableUnits instead. IMPORTANT: This command does not include dead players awaiting for respawn.

### `playerRespawnTime` [A3 0.50]
- `playerRespawnTime` -> `Number`
Return the player's remaining time before respawn, or -1 if it is not available (such as when the player is alive).

### `playersNumber` [A3 0.50]
- `playersNumber side` -> `Number` (side: Side)
Returns count of occupied role selection slots for given side. Players who claimed a slot in the lobby but did not start the mission are counted as well. If `disabledAI = 0;` in description.ext or *Enable AI* option is checked in Eden Editor, AI bots will be treated as valid players and will be counted too.

### `publicVariable` [AL EG | A3 0.50]
*Also in: Variables*
- `publicVariable varName` -> `Nothing` (varName: String)
Reliably broadcasts missionNamespace variable and its **current** value to all computers (server/client). Variables broadcast with publicVariable during a mission will be available to JIP clients with the value they held at the time. Such variables are persistent and sent to the JIP client before the first batch of client-side Event Scripts (such as init.sqf) is run. IMPORTANT: Using publicVariable too frequently and/or with a lot of data can cause other aspects of the game to experience bandwidth problems. The following Data Types are supported: | | | | | | | | | | | | |---|---|---|---|---|---|---|---|---|---|---| | Type | Number | Boolean | Object | Group | String | Text | Array | Code | Nothing (nil) | HashMap | | Since | Operation Flashpoint v1.34 | | | | Armed Assault v1.00 | | Armed Assault v1.09 | | Arma 3 v1.26 | Arma 3 v2.02 | IMPORTANT: It is not possible (and illogical) to transfer a local entity reference, such as scripts, displays or local objects. Also, note that Team Member is not supported.

### `publicVariableClient` [A3 0.50]
*Also in: Variables*
- `clientID publicVariableClient varName` -> `Nothing` (clientID: Number, varName: String)
Send the variable value to the client computer - same limitations regarding variable type as publicVariable. The Client ID is the temporary ID given to a connected client for that session. You can find out this ID with the owner command (using it on a player's character, for example, will give you that players client ID). NOTE: **Arma 3:** In Arma 3 it is possible to broadcast nil value

### `publicVariableServer` [A3 0.50]
*Also in: Variables*
- `publicVariableServer varName` -> `Nothing` (varName: String)
Send the variable value to the server - same limitations regarding variable type as publicVariable. NOTE: **Arma 3:** In Arma 3 it is possible to broadcast the nil value.

### `remoteExec` [A3 1.50]
- `params remoteExec [order, targets, JIP]` -> `Nothing | String` (params: Anything, order: String, targets?: Number | Object | String | Side | Group | Array=0, JIP?: Boolean | String | Object=false)
- `remoteExec [functionName, targets, JIP]` -> `Nothing | String` (functionName: String, targets?: Number | Object | String | Side | Group | Array=0, JIP?: Boolean | String | Object | Group=false)
Asks the server to execute the given function or script command on the given target machine(s). - Functions are executed in the scheduled environment; suspension is allowed. - Script commands are executed in the unscheduled environment; suspension is not allowed (see Example 7). Read Arma 3: Remote Execution for more information about remote execution, security features and JIP techniques. NOTE: remoteExec/remoteExecCall can be used in single player as well, as it is considered as player-hosted multiplayer. IMPORTANT: The direct execution of call or spawn via remoteExec (or remoteExecCall) should be avoided to prevent issues in cases where the remote execution of call or spawn is blocked by CfgRemoteExec. It is instead recommended to create a function to be itself remote-executed. WARNING: The order of persistent remote execution for JIP players is not guaranteed, i.e. the order in which multiple calls are added is not necessarily the order they will be executed for joining player.

### `remoteExecCall` [A3 1.50]
- `see remoteExec` -> `see remoteExec` (see remoteExec)
Unscheduled version of remoteExec. The only difference between remoteExec and remoteExecCall is that remoteExecCall will run **functions** in unscheduled environment. IMPORTANT: The "Call" in remoteExecCall only means that the remote execution will take place in unscheduled environment and does **not** mean it will happen right away (see Example 3).

### `remoteExecutedJIPID` [A3 2.18]
- `remoteExecutedJIPID` -> `String`
Returns JIP ID of the persistent call generated from JIP queue for the joining player (see remoteExec).

### `remoteExecutedOwner` [A3 1.70]
- `remoteExecutedOwner` -> `Number`
Returns the machine network ID of the client that initiated Remote Execution. IMPORTANT: Running this command - in a Single Player environment - outside of a remote-executed context - in a remote-executed context received from a Headless Client will return **0** by design. To check if the context is remote executed, use isRemoteExecuted or isRemoteExecutedJIP.

### `removeAllMPEventHandlers` [AG EG | A3 0.50]
- `objectName removeAllMPEventHandlers event` -> `Nothing` (objectName: Object, event: String)
Removes all MP event handlers of the given type which were added by addMPEventHandler. Command needs to be executed only on one PC for MP event handler to be removed globally.

### `removeMPEventHandler` [AG EG | A3 0.50]
*Also in: Event Handlers*
- `unitName removeMPEventHandler [event, index]` -> `Nothing` (unitName: Object, event: String, index: Number)
Removes MP event handler added by addMPEventHandler.

### `respawnVehicle` [AL EG | A3 0.50]
- `vehicle respawnVehicle [respawnDelay, respawnCount, deleteOldWreck, respawnOnServer, respawnFlying, respawnUnit, respawnMode, respawnSide, useRespawnMarkerDir]` -> `Nothing` (vehicle: Object, respawnDelay?: Number=-1, respawnCount?: Number=unlimited respawns, deleteOldWreck?: Boolean=false, respawnOnServer?: Boolean=false, respawnFlying?: Boolean=false, respawnUnit?: Object=objNull, respawnMode?: Number | String=-1, respawnSide?: Side=typical vehicle side, useRespawnMarkerDir?: Boolean=false)
Sets vehicle as respawnable in MP game (see Vehicle Respawn). The vehicle will be spawned at the locality and coordinates it was prior to destruction. If respawn type is set to base respawn (type 3) and vehicle respawn marker is provided (respawn_vehicle_SIDEXXX), vehicle will spawn on the marker. The command must be executed where vehicle is local. If the vehicle is in respawn queue, as long as the vehicle is local it should be possible to update params of the respawning vehicle, i.e change delay, disable respawn, etc.

### `score` [A3 0.50]
- `score unit` -> `Number` (unit: Object)
Returns the person's score in MP.

### `scoreSide` [A3 0.50]
*Also in: Sides*
- `scoreSide side` -> `Number` (side: Side)
Returns score for the given side. MP Only.

### `sendAUMessage` [A3 0.50]
- `sendAUMessage [clientList, command]` -> `Nothing` (clientList: Array, command: String)
Send the command to the list of clients.

### `sendUDPMessage` [A3 0.50]
- `sendUDPMessage [ip, port, message]` -> `Boolean` (ip: String, port: Number, message: String)
Send message to given address using UDP protocol. Returns false if the message has not been delivered WARNING: Disabled in retail version (see the talk page for more info).

### `serverCommand` [A3 0.50]
- `serverCommand command` -> `Boolean` (command: String)
- `password serverCommand command` -> `Boolean` (password: String, command: String) [SE, since arma3 1.40]
Executes the given server command. Requires you to be **logged-in** admin as client to execute on a client, or provide the **serverCommandPassword** with the serverCommand execution as client/server to basically also get logged in admin permissions. NOTE: - Available commands for execution can be found with serverCommandAvailable - Commands that can be executed can be found with serverCommandExecutable IMPORTANT: If serverCommand is executed on a client, it must be executed from UI context, such as "onButtonDown" or similar events (see User Interface Event Handlers).

### `serverCommandAvailable` [A3 0.50]
- `serverCommandAvailable command` -> `Boolean` (command: String)
Returns true if given serverCommand is available on current machine, false if not. NOTE: Execution via RCon is basically being **logged-in** as admin in terms of permissions. | Arma 3 Multiplayer Server Commands | Available to | | | | |---|---|---|---|---| | Arma 3 Multiplayer Server Commands | Client | Voted Admin | Logged Admin | Server Host | | `#login`, `#userlist`, `#beclient`, `#vote` | ✓ | ✓ | ✓ | ✓ | | `#kick`, `#debug` | ✗ | ✓ | ✓ | ✓ | | `#lock`, `#unlock`, `#maxping`, `#maxdesync`, `#maxpacketloss` | ✗ | ✗ | ✓ | ✓ | | `#logout`, `#restart`, `#mission`, `#missions`, `#reassign`, `#monitor`, `#init` | ✗ | ✓ | ✓ | ✗ | | `#shutdown`, `#restartserver`, `#restartserveraftermission`, `#shutdownaftermission`, `#dctimeout`, `#exec`, `#monitords`, `#beserver` | ✗ | ✗ | ✓ | ✗ | | `#logentities`, `#exportjipqueue` | ✗ | ✗ | ✓ | ✓ | | Profiling type builds only: `#captureframe`, `#captureslowframe` | ✗ | ✗ | ✓ | ✓ | To check if a server command can be executed in the current environment, use serverCommandExecutable. NOTE: The table above does not apply to the command's password variant on a dedicated server as everything is available to it.

### `serverCommandExecutable` [A3 1.34]
- `serverCommandExecutable command` -> `Boolean` (command: String)
Returns true if the serverCommand can be performed on the machine and in this exact environment, otherwise false. serverCommand can be executed only from User Interface Event Handlers, and this command also checks if that's the case.

### `serverName` [A3 1.48]
- `serverName` -> `String`
Returns name of the hosting server in MP, "" in SP.

### `setGroupOwner` [SE | A3 1.40]
- `group setGroupOwner clientID` -> `Boolean` (group: Group, clientID: Number)
Changes the ownership of a group (and all its units) to a given client. The group leader must not be a player. This command only works when called from the server. Returns true if locality was changed. For agents use setOwner command.

### `setOwner` [AG SE | A3 0.50]
- `object setOwner clientID` -> `Boolean` (object: Object, clientID: Number)
From server machine, change the ownership of an object to a given client. Using command in an unintended way will log a message to .rpt file. To transfer ownership of all AI units in a group properly, use setGroupOwner instead.

### `setPlayerRespawnTime` [EL | A3 0.50]
- `setPlayerRespawnTime interval` -> `Nothing` (interval: Number)
Sets the time interval (in seconds) that the player must wait before respawn, for the next respawn only. It resets to mission default on mission start. In Single Player or when respawn type is GROUP or SIDE in Multiplayer, setting player respawn time has no effect, and playerRespawnTime will always return -1.

### `switchableUnits` [EL | A3 0.50]
*Also in: Team Switch, Object Detection*
- `switchableUnits` -> `Array<Object>`
Returns a list of playable units available for switching to - Command is relative to the client on which it is executed and will only show playable units for the same side as player's group + player himself - In singleplayer where playable units from all sides will be accessible via this command - Dead and player-controlled units are automatically removed from the resulting array - In order to get all *playable* units regardless of their side, see the playableUnits command

**Also in this group:** `addPlayerScores` *(see Object Manipulation)*, `addPublicVariableEventHandler` *(see Broken Commands)*, `addScoreSide` *(see Sides)*, `estimatedEndServerTime` *(see Time)*, `estimatedTimeLeft` *(see Time)*, `exportJIPMessages` *(see Diagnostic)*, `getVariable` *(see Variables)*, `groupFromNetId` *(see Groups)*, `localNamespace` *(see Namespaces)*, `removeSwitchableUnit` *(see Team Switch)*, `roleDescription` *(see Object Manipulation)*, `selectPlayer` *(see Object Manipulation)*, `serverNamespace` *(see Namespaces)*, `serverTime` *(see Time)*, `setPlayable` *(see Broken Commands)*, `setVariable` *(see Variables)*


## Namespaces

### `allVariables` [A3 1.38]
*Also in: Variables*
- `allVariables namespace` -> `Array<String>` (namespace: Namespace | Object | Group | Task | Location | Team Member | Control | Display)
Returns a list of all variables from the desired namespace.

### `currentNamespace` [A3 1.48]
*Also in: System*
- `currentNamespace` -> `Namespace`
Returns the current global namespace the script runs in. NOTE: Since Arma 3 v2.00, Namespaces can be compared with == and != operators in addition to isEqualTo.

### `disableSerialization` [A3 0.50]
*Also in: GUI Control*
- `disableSerialization` -> `Nothing`
Disable saving of script containing this command. After this, the script can work with data types which do not support serialization (UI types). NOTE: See Namespace serialization for more information. IMPORTANT: **In Arma 2** and up to a certain version of Arma 3, giving a Display or Control to spawned code would raise an error due to the usage of the then non-serializable `_this` variable. Using disableSerialization or uiNamespace wouldn't help; the trick here is to pass the argument inside an array: `_display = findDisplay 46; _display spawn { hint str _this; }; // would raise...`

### `isMissionProfileNamespaceLoaded` [A3 2.10]
*Also in: Variables*
- `isMissionProfileNamespaceLoaded` -> `Boolean`
The missionProfileNamespace variables are loaded at the start of a mission, before 'init.sqf' is executed. If the file with saved variables for current mission exists in user profile and is loaded, the command returns true. It also will return true after the first execution of saveMissionProfileNamespace command, which also creates the file.

### `localNamespace` [A3 2.00]
*Also in: Variables, Multiplayer*
- `localNamespace` -> `Namespace`
Returns local Namespace attached to the mission. Has the same lifetime as missionNamespace but variables **cannot be broadcasted** out of or into this namespace in multiplayer and will not be serialized when game is saved. UI variables can be safely stored in this namespace. Use allVariables command to save the variables elsewhere if required.

### `missionNamespace` [A3 0.50]
*Also in: Variables*
- `missionNamespace` -> `Namespace`
Returns the global namespace attached to mission.

### `missionProfileNamespace` [A3 2.10]
*Also in: Variables*
- `missionProfileNamespace` -> `Namespace`
This namespace has the same lifetime as profileNamespace but is also connected to the mission it is saved from. See saveMissionProfileNamespace for more details.

### `parsingNamespace` [A3 0.50]
*Also in: Variables*
- `parsingNamespace` -> `Namespace`
Returns the global namespace attached to config parser.

### `profileNamespace` [A3 0.50]
*Also in: Variables*
- `profileNamespace` -> `Namespace`
Returns the global namespace attached to the active user profile. Use setVariable and getVariable to save and load data to and from this Namespace. A variable can be deleted by setting its value to nil. By default the variables set in this namespace will exist while the game is running, and variables are saved persistently when the game is closed. Saving can also be forced by using saveProfileNamespace to prevent data loss on e.g game crash. The variables are stored next to the user profile in a file named `myUsername.vars.GAMENAME`.

### `saveMissionProfileNamespace` [EL | A3 2.10]
*Also in: Variables*
- `saveMissionProfileNamespace` -> `Boolean`
missionProfileNamespace provides long-term storage solution for mission variables. When this namespace has variables set with setVariable and is saved, the variables are saved into `missionName.vars` file into the current player's profileName folder. Next time when the same mission is loaded by the client with the same player profile, the saved variables can be read normally with getVariable command. This way each mission maker can create persistent data that is both mission and player profile specific. The file is only created when the save operation is invoked with this command. It is also possible to share the same mission profile variables between several missions. To override the default behaviour, create a `missionGroup` entry in Description.ext, for example `missionGroup = "TAG_MyMissionCollectionName";`. This will create `TAG_MyMissionCollectionName.vars` file instead of the default-named one, which would be loaded into every mission with a matching `missionGroup` entry.

### `saveProfileNamespace` [A3 0.50]
*Also in: Variables*
- `saveProfileNamespace` -> `Nothing`
Saves all variables stored in profileNamespace to the active Profile. NOTE: This command should be used when it is likely that the game will not be closed the usual way (e.g. via <kbd>Alt</kbd> + <kbd>F4</kbd>) or when the data is important and must not be lost due to a game crash. WARNING: - This command triggers a file operation. As file operations are slow (even on SSDs), it is not recommended to use this command too frequently (i.e. several times per second). - Do not save large amounts of data to the profile; the larger the profile file gets, the slower it loads! - The profileNamespace is saved automatically when the game is closed. NOTE: **Take On Helicopters:** Heliport status, used in the Career mode for example, is stored in the file that is modified by this command, so be mindful of this to avoid losing data and progress.

### `serverNamespace` [SE | A3 2.06]
*Also in: Variables, Multiplayer*
- `serverNamespace` -> `Namespace | Nothing`
Returns server's namespace. This namespace is only available on the server for the server's uptime duration (same as uiNamespace). All server event handlers, which are available in server config, use this namespace.

### `uiNamespace` [A3 0.50]
*Also in: Variables, GUI Control*
- `uiNamespace` -> `Namespace`
Returns the global namespace attached to user interface.

**Also in this group:** `getVariable` *(see Variables)*, `setVariable` *(see Variables)*, `with` *(see Program Flow)*


## Object Detection

### `allDead` [A3 0.50]
- `allDead` -> `Array<Object>`
Return a list of all dead units including agents and destroyed vehicles. Dead units may be in vehicles.

### `allDeadMen` [A3 0.50]
- `allDeadMen` -> `Array<Object>`
Return a list of dead units including agents. Dead unit might be inside vehicle.

### `allMissionObjects` [A3 0.50]
- `allMissionObjects type` -> `Array<Object>` (type: String)
Returns all objects of the given type that are currently present in the mission. In some cases, the entities and allObjects commands are much faster alternatives to this command. Some of the special types that can be detected with this command (and with nearestObject): - `""` - returns everything, e.g. agents, bees, mosquitoes, footprints, armed mines, ... - `"all"` - more restrictive than `""`: no ambient insects, only agents such as rabbits and snakes, no footprints, tracks, no armed mines - `"#slop"` - blood drops - `"#mark"` - unit footprints - `"#track"` - vehicle tracks - `"#crater"` - explosion craters on the ground - `"#crateronvehicle"` - bullet marks on vehicles - `"#explosion"` - explosions - `"#objectdestructed"` - building, tree or bush destruction - `"#soundonvehicle"` - sounds created with say3D for example - `"#dynamicsound"` - sound sources created using createSoundSource - `"EmptyDetector"` - all Triggers - `"Logic"` - all game logics IMPORTANT: This command is quite performance heavy. Use with caution!

### `allObjects` [A3 2.10]
- `objectType allObjects objectCollection` -> `Array<Object>` (objectType: Number, objectCollection: Number)
- `objectType allObjects objectCollection` -> `Array<Object>` (objectType: String, objectCollection: Number) [since arma3 2.12]
Returns array of requested objects as fast as the engine allows it. The objects can be requested by object type and simulation kind. NOTE: This command does not return terrain placed objects (except for terrain objects with lights, such as lamp posts, etc. which can be found in the slow entities collection). To get all terrain objects, use nearestTerrainObjects instead.

### `allSimpleObjects` [A3 1.68]
- `allSimpleObjects classes` -> `Array<Object>` (classes: Array<String>)
Returns array of all simple objects that belong to the listed class names. If the array of types is empty [], all simple objects are returned including those without class name. NOTE: - There is no inheritance in simple objects, so only exact class match is allowed. - *className* is not case sensitive.

### `allUnits` [A3 0.50]
- `allUnits` -> `Array<Object>`
Returns a list of all units, **except agents, dead units or units waiting for respawn**, outside and inside vehicles that were created on the following sides east, west, independent and civilian. NOTE: **Arma 3:** To get all units of given side, use `units Side`.

### `countType` [AG | A3 0.50]
- `type countType objects` -> `Number` (type: String, objects: Array<Object>)
Count how many objects in the array are of given type. This command also works with parent classes like "Air", "Tank", and "Car". For a full class reference see Classes.

### `cursorObject` [A3 1.56]
- `cursorObject` -> `Object`
Returns the object under cursor. This command is quite different from cursorTarget as it is more precise in determining the boundaries of the pointed at object and can detect a larger variety of objects including map objects and trees.

### `cursorTarget` [A3 0.50]
- `cursorTarget` -> `Object`
Returns the target pointed at by the player (usually with cross-hairs). The target has to be known to the player to some degree (knowsAbout > 0). If target is completely unknown, command returns objNull. A valid target could belong to an enemy or a friendly side. Buildings are normally known to player and so are valid targets. Try nearTargets to see what else is considered a target. While friendly targets are usually known to the player, enemy targets can be totally unknown, especially if "auto-spotting" (or sometimes called "auto-reporting") is switched off. To check if auto-spotting is enabled: `difficultyEnabled "autospot"`. cursorTarget also returns locked target for the duration of the lock even if there is another target under the cursor. As soon as missile is fired, cursorTarget switches to current known target under cursor or objNull. Targeting (<kbd>T</kbd> in Arma 3) works regardless of the state of "auto-spotting". Adding a target to the known list could be done with reveal command. When auto-spotting is enabled, zooming on the enemy target with cross-hairs usually reveals the target. As friendly targets are always known, zooming on friendly target could improve knowsAbout value. Side Relations can also influence target knowledge. For example east target is unknown target for civilian, but making them friends with setFriend instantly improves civilian knowledge of the east.

### `entities` [A3 0.50]
- `entities type` -> `Array<Object>` (type: String)
- `entities [typesInclude, typesExclude, includeCrews, excludeDead]` -> `Array` (typesInclude: Array<String>, typesExclude: Array<String>, includeCrews?: Boolean=false, excludeDead?: Boolean=false) [since arma3 1.66]
Returns a list of all alive and dead entities of the given type or deriving from the given type. Units in vehicles are ignored with the primary syntax. NOTE: **Optimisation tip**: Keep number of types in both *includeTypes* and *excludeTypes* arrays to a minimum by possibly using parent/base classes. If you have to use several types, arrange them in order so that the more common types go at the beginning of the array.

### `findNearestEnemy` [A3 0.50]
- `object findNearestEnemy position` -> `Object` (object: Object, position: Object | PositionAGL | Position2D)
Finds the nearest enemy to the specified position. Returns a null object if the object's group does not know about any enemies. This command will return nearest object that is known to the unit and is considered enemy. An empty vehicle that is part of enemy group assets (see addVehicle) can be returned as valid nearest target.

### `getCursorObjectParams` [A3 1.70]
- `getCursorObjectParams` -> `Array`
Returns object and named selections under cursor and distance to object's surface (to the point cursor points at). If object surface is further away than 50 meters, selections are always an empty array and distance is 1e10 (10^10).

### `ignoreTarget` [AG | A3 2.18]
- `group ignoreTarget target` -> `Nothing` (group: Object | Group, target: Object)
- `group ignoreTarget [target, isIgnored]` -> `Nothing` (group: Object | Group, target: Object, isIgnored: Boolean)
Sets a target to be ignored by this Group. It will not appear in nearTargets and the group will not notice its presence. targetKnowledge can be used to check if a target is currently ignored. While a unit is ignored, reveal has no effect.

### `nearEntities` [AG | A3 0.50]
- `position nearEntities radius` -> `Array<Object>` (position: Object | PositionAGL | Position2D, radius: Number)
- `position nearEntities [type, radius]` -> `Array<Object>` (position: Object | PositionAGL | Position2D, type: String | Array<String>, radius: Number)
- `area nearEntities [types, matchExactType, aliveOnly, includeCrew]` -> `Array<Object>` (area: String | Object | Array, types: Array<String>, matchExactType?: Boolean=false, aliveOnly?: Boolean=true, includeCrew?: Boolean=false) [since arma3 2.18]
Finds entities inside a sphere with the given radius. If the alternative syntax is used, only entities of given types or subtypes are listed. Entities returned are not sorted by distance. The main syntax does not return dead entities or entities inside vehicles. If you need to return those, use the alternative syntax (with *includeCrew* set to true) or the entities command. NOTE: This command is much faster than nearestObjects for on-foot soldier and vehicle detection.

### `nearestBuilding` [A3 0.50]
- `nearestBuilding position` -> `Object` (position: Object | Position2D | PositionAGL)
Finds the nearest building to a given object or position. A "building" is defined as an object that is of class "House" and contains a path LOD.

### `nearestMines` [A3 2.10]
- `nearestMines [position, types, radius, sort, 2Dmode]` -> `Array` (position: Object | PositionAGL | Position2D, types: Array<String>, radius: Number, sort?: Boolean=true, 2Dmode?: Boolean=false)
Returns a list of nearest mines of the given types to the given position or object, within the specified distance. If more than one mine are found they will be ordered by proximity by default, the closest one will be first in the array. The sorting can be turned off.

### `nearestObject` [A3 0.50]
- `nearestObject [position, type]` -> `Object` (position: Object | Position2D | Position3D, type: String)
- `nearestObject position` -> `Object` (position: Position2D | Position3D)
- `position nearestObject typeOrId` -> `Object` (position: Position3D | Position2D, typeOrId: String)
- `position nearestObject id` -> `Object` (position: Position2D | Position3D, id: Number)
Returns the nearest object of given type (or inherited classes) to given position within a sphere. Hardcoded radius is 50 meters. Unlike with nearestObjects, where distance is measured in 2D space, nearestObject will be closest object in 3D space. NOTE: - in Operation Flashpoint, only objects of the exact provided class are found. - if an object ID is used (Syntax 4, see Example 2) the search range is unlimited

### `nearestObjects` [A3 0.50]
- `nearestObjects [position, types, radius, 2Dmode]` -> `Array<Object>` (position: Object | PositionAGL | Position2D, types: Array<String>, radius: Number, 2Dmode?: Boolean=false)
Returns a list of nearest objects of the given types to the given position or object, within the specified distance. If more than one object is found they will be ordered by proximity, the closest one will be first in the array. If an object is given as the center and the filter criteria applies to it, it will be the first result in the list. Alternatively, you can use nearObjects command, which doesn't sort results. A list of ClassName types (e.g `Tank`) can be found in CfgVehicles. IMPORTANT: This command matches objects using isKindOf comparison instead of direct class name == comparison. As a result, if a class type is a parent, the search will return all objects that inherit from the parent as well as parent itself. This command also only finds objects that are **entities**. If you are looking for non-entity objects, see nearObjects, nearestObject. WARNING: Because of map object streaming, using nearestObjects or similar object finding commands over long distance from player camera may not find what you are looking for, as some objects might not exist at the time of command execution. Use nearestTerrainObjects instead.

### `nearestTerrainObjects` [A3 1.54]
- `nearestTerrainObjects [position, types, radius, sort, 2Dmode]` -> `Array<Object>` (position: Object | PositionAGL | Position2D, types: Array<String>, radius: Number, sort?: Boolean=true, 2Dmode?: Boolean=false)
Returns a list of nearest terrain objects of the given types to the given position or object, within the specified distance. If more than one object is found they will be ordered according to 3D distance to the object (i.e. the closest one will be first in the array). In contrast to nearestObjects this command returns terrain placed objects like trees, rocks and buildings which don't necessarily need an associated config class. Possible type names: - `"BUILDING"` - `"BUNKER"` - `"BUSH"` - `"BUSSTOP"` - `"CHAPEL"` - `"CHURCH"` - `"CROSS"` - `"FENCE"` - `"FOREST BORDER"` - `"FOREST SQUARE"` - `"FOREST TRIANGLE"` - `"FOREST"` - `"FORTRESS"` - `"FOUNTAIN"` - `"FUELSTATION"` - `"HIDE"` - `"HOSPITAL"` - `"HOUSE"` - `"LIGHTHOUSE"` - `"MAIN ROAD"` - `"POWER LINES"` - `"POWERSOLAR"` - `"POWERWAVE"` - `"POWERWIND"` - `"QUAY"` - `"RAILWAY"` - `"ROAD"` - `"ROCK"` - `"ROCKS"` - `"RUIN"` - `"SHIPWRECK"` - `"SMALL TREE"` - `"STACK"` - `"TOURISM"` - `"TRACK"` - `"TRAIL"` - `"TRANSMITTER"` - `"TREE"` - `"VIEW-TOWER"` - `"WALL"` - `"WATERTOWER"` IMPORTANT: The names are / The filter is based on the named property map - not on the named property *class* or any config definition! NOTE: Types which are missing are not present in the given world. Virtual Reality has no terrain objects. Last updated Arma 3 v2.12 Stratis - BUSH: 47974 - CHAPEL: 2 - CROSS: 1 - FENCE: 1728 - FUELSTATION: 3 - HIDE: 70975 - HOUSE: 684 - LIGHTHOUSE: 3 - ROAD: 143 - ROCK: 820 - SHIPWRECK: 11 - TRACK: 2063 - TRANSMITTER: 11 - TREE: 40110 - WALL: 1355 - WATERTOWER: 1 Altis - BUSH: 747193 - CHAPEL: 165 - CHURCH: 54 - CROSS: 48 - FENCE: 47940 - FUELSTATION: 32 - HIDE: 655958 - HOSPITAL: 1 - HOUSE: 17472 - LIGHTHOUSE: 7 - MAIN ROAD: 2061 - POWER LINES: 2224 - POWERSOLAR: 10 - POWERWAVE: 51 - POWERWIND: 128 - ROAD: 4849 - ROCK: 5483 - RUIN: 3 - SHIPWRECK: 43 - TOURISM: 1 - TRACK: 26823 - TRANSMITTER: 23 - TREE: 263630 - WALL: 38943 - WATERTOWER: 10 Malden 2035 - BUSH: 288461 - BUSSTOP: 45 - CHAPEL: 14 - CHURCH: 14 - CROSS: 16 - FENCE: 11189 - FUELSTATION: 24 - HIDE: 192553 - HOUSE: 4062 - LIGHTHOUSE: 15 - MAIN ROAD: 1050 - POWER LINES: 3427 - POWERSOLAR: 1 - ROAD: 1442 - ROCK: 3513 - SHIPWRECK: 23 - TRACK: 3489 - TRANSMITTER: 7 - TREE: 101960 - WALL: 14189 - WATERTOWER: 63 Tanoa - BUSH: 754347 - CHURCH: 21 - FENCE: 2912 - FUELSTATION: 85 - HIDE: 356904 - HOUSE: 13389 - MAIN ROAD: 2921 - POWER LINES: 3985 - POWERSOLAR: 2 - POWERWIND: 19 - RAILWAY: 2138 - ROAD: 1485 - ROCK: 8909 - SHIPWRECK: 58 - TOURISM: 35 - TRACK: 9419 - TRAIL: 6936 - TRANSMITTER: 16 - TREE: 506993 - WALL: 20526 - WATERTOWER: 73 Livonia - BUILDING: 1262 - BUNKER: 40 - BUSH: 473543 - BUSSTOP: 73 - CHAPEL: 8 - CHURCH: 17 - FENCE: 48426 - FOUNTAIN: 36 - FUELSTATION: 7 - HIDE: 474123 - HOUSE: 6762 - MAIN ROAD: 2118 - POWER LINES: 2671 - POWERSOLAR: 2 - POWERWIND: 1 - RAILWAY: 843 - ROAD: 5378 - ROCK: 744 - SHIPWRECK: 4 - STACK: 11 - TRACK: 12834 - TRANSMITTER: 15 - TREE: 1881630 - VIEW-TOWER: 239 - WALL: 4418 - WATERTOWER: 7 Weferlingen - BUILDING: 5072 - BUSH: 731315 - BUSSTOP: 106 - CHAPEL: 13 - CHURCH: 21 - FENCE: 83908 - FUELSTATION: 9 - HIDE: 231818 - HOUSE: 4562 - MAIN ROAD: 1535 - POWER LINES: 1958 - RAILWAY: 2324 - ROAD: 8740 - STACK: 18 - TRACK: 24372 - TRANSMITTER: 1 - TREE: 829449 - VIEW-TOWER: 34 Weferlingen (Winter) - BUILDING: 5072 - BUSH: 519827 - BUSSTOP: 106 - CHAPEL: 13 - CHURCH: 21 - FENCE: 83908 - FUELSTATION: 9 - HIDE: 229792 - HOUSE: 4562 - MAIN ROAD: 1535 - POWER LINES: 1958 - RAILWAY: 2324 - ROAD: 8740 - STACK: 18 - TRACK: 24372 - TRANSMITTER: 1 - TREE: 829449 - VIEW-TOWER: 34 Cam Lao Nam - BUILDING: 390 - BUNKER: 2622 - BUSH: 1852844 - CHURCH: 6 - FENCE: 12346 - FORTRESS: 2 - FOUNTAIN: 3 - FUELSTATION: 32 - HIDE: 309385 - HOUSE: 13319 - LIGHTHOUSE: 3 - MAIN ROAD: 4162 - POWER LINES: 1591 - POWERSOLAR: 5 - POWERWIND: 5 - RAILWAY: 1345 - ROAD: 17621 - ROCK: 60452 - SHIPWRECK: 161 - TOURISM: 18 - TRACK: 6846 - TRAIL: 7726 - TRANSMITTER: 33 - TREE: 1442842 - VIEW-TOWER: 529 - WALL: 19664 - WATERTOWER: 32 Khe Sanh - BUILDING: 91 - BUNKER: 4861 - BUSH: 1299130 - FENCE: 2196 - FOUNTAIN: 2 - FUELSTATION: 3 - HIDE: 228731 - HOUSE: 5754 - POWER LINES: 801 - ROAD: 7755 - ROCK: 33853 - TRACK: 8156 - TRANSMITTER: 3 - TREE: 1145377 - VIEW-TOWER: 227 - WALL: 9078 - WATERTOWER: 13 The Bra - BUILDING: 8 - BUNKER: 265 - BUSH: 179428 - FENCE: 251 - HIDE: 56960 - HOUSE: 522 - POWER LINES: 25 - ROAD: 7 - ROCK: 671 - SHIPWRECK: 2 - TRACK: 584 - TRAIL: 2767 - TRANSMITTER: 1 - TREE: 203443 - VIEW-TOWER: 48 - WALL: 2076 Gabreta - BUILDING: 222 - BUSH: 383449 - BUSSTOP: 18 - CHAPEL: 10 - CHURCH: 11 - CROSS: 17 - FENCE: 25616 - FORTRESS: 149 - FOUNTAIN: 2 - FUELSTATION: 11 - HIDE: 582635 - HOSPITAL: 1 - HOUSE: 6352 - MAIN ROAD: 4427 - POWER LINES: 502 - POWERSOLAR: 2 - RAILWAY: 1923 - ROAD: 8693 - ROCK: 918 - RUIN: 5 - SHIPWRECK: 1 - STACK: 6 - TRACK: 10066 - TRAIL: 1170 - TRANSMITTER: 2 - TREE: 3473175 - VIEW-TOWER: 39 - WALL: 6218 - WATERTOWER: 8 Sefrou-Ramal - BUILDING: 2 - BUSH: 13669 - FENCE: 5199 - FUELSTATION: 2 - HIDE: 23243 - HOUSE: 1963 - MAIN ROAD: 403 - POWER LINES: 565 - POWERWIND: 19 - RAILWAY: 135 - ROAD: 199 - ROCK: 1183 - TRACK: 3286 - TRANSMITTER: 9 - TREE: 7592 - WALL: 3560 - WATERTOWER: 2 Spearhead 1944 Normandy - BUILDING: 2918 - BUNKER: 1703 - BUSH: 608441 - CHURCH: 45 - CROSS: 16 - FENCE: 288630 - FORTRESS: 196 - FOUNTAIN: 1286 - HIDE: 330656 - HOUSE: 12837 - MAIN ROAD: 1981 - RAILWAY: 776 - ROAD: 20237 - ROCK: 837 - RUIN: 1 - SMALL TREE: 20 - TRACK: 29761 - TRAIL: 6365 - TREE: 581549 - VIEW-TOWER: 95 - WALL: 60793 - WATERTOWER: 34 Spearhead 1944 Mortain - BUILDING: 759 - BUNKER: 597 - BUSH: 192944 - CHURCH: 7 - CROSS: 3 - FENCE: 66361 - FORTRESS: 35 - FOUNTAIN: 320 - HIDE: 140143 - HOUSE: 3120 - MAIN ROAD: 551 - RAILWAY: 733 - ROAD: 4276 - ROCK: 1896 - SMALL TREE: 19 - TRACK: 11268 - TRAIL: 996 - TREE: 291745 - VIEW-TOWER: 65 - WALL: 13364 - WATERTOWER: 13 NOTE: Extraction script can be found on the Biki Export Scripts page.

### `nearObjects` [A3 0.50]
- `position nearObjects radius` -> `Array<Object>` (position: Position | Position2D | Object, radius: Number)
- `position nearObjects [typeName, radius]` -> `Array<Object>` (position: PositionAGL | Position2D | Object, typeName: String, radius: Number)
Find objects (Units, Vehicles, Dead, Map Objects) in a sphere with given radius. The first object in the returned array is *not* necessarily the closest one. If you need returned objects to be sorted by distance, use nearestObjects. If typeName is given, only objects of given type (or its subtype) are listed.

### `nearObjectsReady` [A3 0.50]
- `position nearObjectsReady radius` -> `Boolean` (position: Object | PositionAGL | Position2D, radius: Number)
Check whether all data are loaded to nearObjects will return in reasonable time.

### `nearSupplies` [A3 0.50]
- `origin nearSupplies radius` -> `Array<Object>` (origin: Object | PositionAGL | Position2D, radius: Number)
- `origin nearSupplies [typeName, radius]` -> `Array<Object>` (origin: Object | PositionAGL | Position2D, typeName: String, radius: Number)
Find supplies (weapon holders, ammo crates, fuel feeds, other units) in the sphere with given radius.

### `nearTargets` [A3 0.50]
- `unit nearTargets range` -> `Array<Array>` (unit: Object, range: Number)
Returns a list of targets within the defined range. "Targets" are not restricted to enemy units.

### `targetKnowledge` [A3 1.50]
- `unit targetKnowledge target` -> `Array` (unit: Object, target: Object)
Returns unit's knowledge about target.

### `targets` [AG | A3 1.70]
- `unitOrGroup targets [enemyOnly, maxDistance, sides, maxAge, alternateCenter]` -> `Array<Object>` (unitOrGroup: Object | Group, enemyOnly?: Boolean=false, maxDistance?: Number=-1, sides?: Array<Side>=`[]`, maxAge?: Number=0, alternateCenter?: Position2D | Position3D=unitOrGroup's position)
Retrieves list of given unit targets matching specified filter. If the filter is not specified, all targets are returned. NOTE: If a unit is provided, the unit itself will be excluded from results. If a group is provided, its units will be excluded (even if renegades).

### `targetsQuery` [A3 0.50]
- `enquirer targetsQuery [targetIgnore, targetSide, targetType, targetPosition, targetMaxAge]` -> `Array<Array>` (enquirer: Object, targetIgnore: Object, targetSide: Side, targetType: String, targetPosition: Position2D | Position3D, targetMaxAge: Number)
Returns sorted array of targets, **known** to the enquirer (including own troops), where the accuracy coefficient reflects how close the result matches the query. This command could be CPU intensive.

### `unitsBelowHeight` [AG | A3 0.50]
*Also in: Positions*
- `units unitsBelowHeight height` -> `Array<Object>` (units: Array<Object>, height: Number)
- `group unitsBelowHeight height` -> `Array<Object>` (group: Group, height: Number)
Returns units in group/array below given Above Terrain Level (ATL) altitude. NOTE: an object's ATL altitude can be found with `_altitude = (getPosATL _obj) select 2;`.

### `vehicles` [EL | A3 0.50]
- `vehicles` -> `Array<Object>`
Returns an array of all vehicles available to current client. This command returns both empty and crewed vehicles but not soldiers. It will also return "WeaponHolderSimulated" of dead bodies (weapon on the ground). Vehicles created with createVehicleLocal will only be returned on the client that created them.

**Also in this group:** `agents` *(see Teams)*, `allCurators` *(see Curator)*, `allGroups` *(see Groups)*, `allPlayers` *(see Multiplayer)*, `allUnitsUAV` *(see Remote Control)*, `allUsers` *(see Multiplayer)*, `countEnemy` *(see Sides)*, `countSide` *(see Sides)*, `getUserInfo` *(see Multiplayer)*, `nearRoads` *(see Roads and Airports)*, `playableUnits` *(see Multiplayer)*, `switchableUnits` *(see Multiplayer)*, `units` *(see Groups)*


## Object Manipulation

### `addPlayerScores` [SE | A3 1.62]
*Also in: Multiplayer*
- `unit addPlayerScores values` -> `Nothing` (unit: Object, values: Array)
MP server only: Adds player score. | | | | | | | |---|---|---|---|---|---| | Kill Type | infantry | soft | armor | air | killed | | Score Points | 1 | 2 | 3 | 5 | -1 |

### `addRating` [AL EG | A3 0.50]
- `unitName addRating rating` -> `Nothing` (unitName: Object, rating: Number)
Add a number to the rating of a unit - negative values can be used to reduce the rating. This command is usually used to reward for completed mission objectives.The rating is given at the end of the mission and is automatically adjusted when killing enemies or friendlies. When the rating gets below -2000, the unit's side switches to sideEnemy and the unit is attacked by everyone. NOTE: See also ArmA: Armed Assault: Rating Values and Arma 3: Event Handlers - HandleRating.

### `addToRemainsCollector` [AG EG | A3 1.32]
- `addToRemainsCollector remains` -> `Nothing` (remains: Array<Object>)
Adds an array of vehicles/units to disposal manager for automatic wreck/body removal. The disposal manager follows wreck/body removal values set in description.ext

### `addVehicle` [AL | A3 0.50]
- `groupName addVehicle vehicleName` -> `Nothing` (groupName: Group, vehicleName: Object)
Adds a specified vehicle for use by a specified AI led group. NOTE: See AI Group Vehicle Management for more information.

### `aimedAtTarget` [A3 0.50]
*Also in: Weapons*
- `vehicle aimedAtTarget [target, weapon]` -> `Number` (vehicle: Object, target: Object, weapon?: String)
Returns how good a vehicle's weapon is aimed at the target.

### `airplaneThrottle` [A3 1.70]
- `airplaneThrottle airplane` -> `Number` (airplane: Object)
Returns throttle position. Works only on player's vehicle.

### `AISFinishHeal` [A3 0.50]
- `AISFinishHeal [unit, healer, healerCanHeal]` -> `Nothing` (unit: Object, healer: Object, healerCanHeal: Boolean)
Alternative Injury Simulation (AIS) end state. Used to tell engine that script side healing is done when using "HandleHeal" event handler.

### `alive` [AG | A3 0.50]
- `alive object` -> `Boolean` (object: Object)
Check if given vehicle/person/building is alive (i.e. not dead or destroyed).

### `allLODs` [A3 2.06]
- `allLODs objectOrModel` -> `Array` (objectOrModel: Object | String)
Returns the list of object or model LODs.

### `allowCrewInImmobile` [AL EG | A3 0.50]
- `vehicle allowCrewInImmobile allow` -> `Nothing` (vehicle: Object, allow: Boolean)
- `vehicle allowCrewInImmobile [brokenWheels, upsideDown]` -> `Nothing` (vehicle: Object, brokenWheels: Boolean, upsideDown: Boolean) [since arma3 2.10]
If true, units will remain in a vehicle with broken tracks/wheels; they will still eject if the vehicle is drowning, about to explode or upside down for a while. The alternative syntax provides the ability to keep the crew in vehicle when it is upside down.

### `allowDamage` [AL EG | A3 0.50]
- `entity allowDamage allow` -> `Nothing` (entity: Object, allow: Boolean)
Enables / disables an entity's ability to receive damage. This command does not prevent the entity from taking scripted damage from commands such as setDamage, setHit, setHitIndex or setHitPointDamage. NOTE: This command only supports entities (`Entity` is a child class of `Object`, i.e. all entities are objects, but not all objects are entities). Consequently, there are objects that are not affected by this command, for example terrain vegetation such as trees.

### `allowDammage` [AL EG | A3 0.50]
- `object allowDammage allow` -> `Nothing` (object: Object, allow: Boolean)
Allow or prevent an object being damaged (or injured, or killed). The command does not prevent object from taking scripted damage such as setDamage or setHit.

### `allowedService` [AG | A3 2.12]
- `allowedService vehicle` -> `Number` (vehicle: Object)
Returns which types of repair/refuel/rearm service are allowed. The two available types are manual, where the action is displayed to the user, and auto, where the service happens within distance. The engine default is both (manual and auto) for historic reasons.

### `allowFleeing` [AL EG | A3 0.50]
*Also in: Groups*
- `unitOrGroup allowFleeing cowardice` -> `Nothing` (unitOrGroup: Object | Group, cowardice: Number)
Sets the cowardice level (the lack of courage or bravery) of a group or unit. Notes: - Fleeing only affects AI led groups. - Only the group as a whole can flee (or not). - The courage of the AI group is based on the group's leader courage subskill. - Each group has a max strength (summed "armor" of all infantry units - plus armor when inside vehicles). - If the group losses by injury/damage or death/destruction are higher than the max strength, multiplied by leader's courage or allowFleeing level , then the group will start fleeing. - As result primarily the AI flees to a nearby "supply point" (some friendly units - preferably with medic or engineer, or a vehicle with repair/ammo/fuel cargo). Alternatively it will try to find a safe position within a 600m radius from the initial waypoint (danger, distance, amount of cover positions are taken into account). - After the fleeing has been finished the group's initial strength is reset. - Fleeing units in combatMode red, will be set to yellow when fleeing to avoid engaging enemies while doing so. - While fleeing, the group leader will be set to green, to avoid giving engage or fire orders, unless in combatMode blue already. Also speedMode is set to full. - When reaching their flee point/destination, they will change to combatMode yellow and speedMode normal. - With allowFleeing one can make unit's flee earlier (or essentially never flee). Apply it, overrides the courage subskill influence.

### `allowGetIn` [AG EG | A3 0.50]
*Also in: Unit Control*
- `unitArray allowGetIn allow` -> `Nothing` (unitArray: Array<Object>, allow: Boolean)
Set if the units given in the list are allowed to enter vehicles. NOTE: See AI Group Vehicle Management for more information.

### `allowService` [AL EG | A3 2.12]
- `vehicle allowService type` -> `Nothing` (vehicle: Object, type: Number)
Sets which type of repair/refuel/rearm service is allowed. The two available types are manual, where the action is displayed to the user, and auto, where the service happens within distance. The engine default is both (manual and auto) for historic reasons.

### `angularVelocity` [AG | A3 2.18]
- `angularVelocity obj` -> `Vector3D` (obj: Object)
Gets the angular velocity of the object in world space as a 3D vector. The units are in Rad/s (radians per second) and rotations are clockwise.

### `angularVelocityModelSpace` [AG | A3 2.18]
- `angularVelocityModelSpace obj` -> `Vector3D` (obj: Object)
Gets the angular velocity of the object in model space as a 3D vector. The units are in Rad/s (radians per second) and rotations are clockwise.

### `assignedTarget` [AL | A3 0.50]
- `assignedTarget vehicleName` -> `Object` (vehicleName: Object)
Returns the target assigned to an unit or the vehicle's effectiveCommander. The target can be assigned by the group/vehicle/formation leader (as player via quick command menu or "target" complex command menu). To unassign the target use doWatch objNull or commandWatch objNull or as player and group leader order "no target" in the "target" complex command menu. NOTE: - This command does not return the target a unit is actually engaging ("attack unit"). For this information, see getAttackTarget. - If a player is inside a vehicle as the effectiveCommander, the vehicle's crew assignedTarget will always be objNull.

### `assignedTeam` [AG | A3 0.50]
- `assignedTeam unitName` -> `String` (unitName: Object)
Returns the team the unit belongs to.

### `assignedVehicle` [AL | A3 0.50]
- `assignedVehicle unit` -> `Object` (unit: Object)
Returns the vehicle to which a unit is assigned, usually with *assignAsXXX* command. If no vehicle is assigned objNull is returned. NOTE: See AI Group Vehicle Management for more information.

### `assignedVehicleRole` [AG | A3 0.50]
- `assignedVehicleRole unitName` -> `Array` (unitName: Object)
Returns the role a unit is assigned to within its assigned vehicle. NOTE: See AI Group Vehicle Management for more information.

### `attachedObject` [A3 0.50]
- `attachedObject location` -> `Object` (location: Location)
Returns the object a location is attached to. If the location is unattached, then objNull is returned.

### `attachedObjects` [A3 1.14]
- `attachedObjects obj` -> `Array<Object>` (obj: Object)
Returns a list of objects attached to the given object.

### `attachedTo` [AG | A3 1.14]
- `attachedTo obj` -> `Object` (obj: Object)
Returns object the given object is attached to or objNull if the given object is not attached to anything.

### `attachObject` [A3 0.50]
*Also in: Locations*
- `location attachObject object` -> `Nothing` (location: Location, object: Object)
Attaches a location to the specified object. To detach a location, attach it to objNull.

### `attachTo` [AG EG | A3 0.50]
- `object1 attachTo [object2, offset, memPoint, followBoneRotation]` -> `Nothing` (object1: Object, object2: Object | Group, offset?: PositionRelative, memPoint?: String, followBoneRotation?: Boolean)
Attaches an object to another object. - The offset is applied to the object center unless a memory point is provided, in which case the offset will be applied to the memory point position. - If no offset is specified, the current offset between the two objects will be used. NOTE: - All direction commands, such as setDir, setVectorDirAndUp, etc. for an attached object should be used **relative** to the reference object's direction (i.e. in model space), e.g `_attachedObj setDir 0` will make it face the same direction as the reference object, **90** face to the right, **180** face to the back, etc. - Attached triggers only follow the direction of the object to which they are attached, not pitch or roll.

### `boundingBox` [A3 0.50]
- `boundingBox object` -> `PositionRelative` (object: Object)
- `clippingType boundingBox object` -> `PositionRelative` (clippingType: Number, object: Object) [since arma3 1.92]
Returns a bounding box of given object in model coordinate space, adjusted according to destruction/animation of an object. This command is rather generous on the size estimation, for more precise coordinates use boundingBoxReal. NOTE: In Arma 3 v1.92 The output of both syntaxes got extended to include bounding sphere diameter. See also sizeOf.

### `boundingBoxReal` [AG | A3 0.50]
- `boundingBoxReal object` -> `PositionRelative` (object: Object)
- `clippingType boundingBoxReal object` -> `PositionRelative` (clippingType: Number, object: Object) [since arma3 1.92]
- `boundingBoxReal [object, LOD]` -> `PositionRelative` (object: Object, LOD: String | Number) [since arma3 2.14]
Returns a raw bounding box of given object in model coordinates space. This command is similar to boundingBox but gives more precise measurements. The alternative syntax allows to specify clipping type to be used, which in some cases could make the result even more precise.

### `boundingCenter` [A3 0.50]
- `boundingCenter object` -> `PositionRelative` (object: Object)
Returns the position of the original (loaded) center of an object in model coordinates. Despite its name, it has nothing to do with boundingBox or boundingBoxReal, it returns offset where `[0, 0, 0]` was Object Builder / Oxygen 2 when model was created.

### `buildingExit` [A3 0.50]
- `building buildingExit index` -> `Position` (building: Object, index: Number)
Returns the given indexed exit in a building. The returned value is in Position.

### `calculatePath` [A3 1.94]
- `calculatePath [type, behaviour, from, to]` -> `Object` (type: String, behaviour: String, from: Array, to: Array)
Spawns an agent that will execute an AI path calculation and fire the `"PathCalculated"` event handler. The vehicle type to simulate could be one of the following presets: - `"man"`: C_man_1 - `"car"`: C_Offroad_01_F - `"tank"`: B_MBT_01_cannon_F - `"wheeled_APC"`: B_APC_Tracked_01_rcws_F - `"boat"`: C_Rubberboat - `"plane"`: B_Plane_CAS_01_dynamicLoadout_F - `"helicopter"`: B_Heli_Light_01_F If the given vehicle type is not one of the above presets, the exact given type is used. IMPORTANT: In order to guarantee that the event handler is added to the result of this command before the path is calculated, use isNil to run the code in an Unscheduled Environment: `isNil { calculatePath ["man", "safe", _startPos, _endPos] addEventHandler ["P...` NOTE: If an exact path is desired, it is recommended to avoid this command and simply use the PathCalculated event handler. Paths to long distances are typically calculated in segments. This command only gives the first calculated segment.

### `canMove` [AG | A3 0.50]
- `canMove vehicle` -> `Boolean` (vehicle: Object)
Returns if the given vehicle is still able to move. - This command does not check for the amount of fuel the vehicle has, except for helicopters and airplanes. - A helicopter with a damaged tail rotor may return that it cannot move, where a skilled pilot could use it.

### `canStand` [AG | A3 0.50]
- `canStand unit` -> `Boolean` (unit: Object)
Returns if the given soldier is able to stand up. It only checks for the unit's legs and not its alive/dead status - it can return true for a dead unit. NOTE: **Arma 3:** Since Arma 3 v1.60 and the introduction of limping, this command always returns true for humans.

### `canUnloadInCombat` [A3 0.50]
- `canUnloadInCombat vehicle` -> `Boolean` (vehicle: Object)
Returns config value of `unloadInCombat` for a vehicle. Alternatively see getUnloadInCombat

### `captive` [AG | A3 0.50]
*Also in: Sides*
- `captive object` -> `Boolean` (object: Object)
Returns the captive state of the given unit (set with setCaptive). A captive unit will not be attacked by its enemies. IMPORTANT: While a captive unit won't be attacked, it will still attack its enemies – be sure to setBehaviour "CARELESS" / removeAllWeapons accordingly.

### `captiveNum` [AG | A3 0.50]
*Also in: Sides*
- `captiveNum unit` -> `Number` (unit: Object)
Checks whether the unit is a captive. If the unit is a vehicle, its commander is checked instead. If a unit's captivity level was set as a Boolean, then the returned number is either 0 (for false) or 1 (for true).

### `collisionDisabledWith` [AG | A3 2.08]
- `collisionDisabledWith obj` -> `Array` (obj: Object)
Returns the object, given object has collision disabled with and whether or not returned object has also collision disabled with given object.

### `combatPace` [AL | A3 2.22]
- `soldier combatPace [enable, duration]` -> `String` (soldier: Object, enable?: Boolean, duration?: Scalar=-1)
Sets or gets the combat pace for the local player. If the right-hand array is empty, the command will simply return the current combat pace mode without making any changes to combat pace.

### `commander` [AG | A3 0.50]
- `commander vehicle` -> `Object` (vehicle: Object)
In Operation Flashpoint it returns the commander of a vehicle. Since Armed Assault it returns the primary observer. The commander of a vehicle can be found with effectiveCommander.

### `createAgent` [EG | A3 0.50]
- `createAgent [type, position, markers, placement, special]` -> `Object` (type: String, position: Object | PositionAGL | Position2D, markers: Array<String>, placement: Number, special: String)
Creates an agent of the given type. An agent does not have a group or leader or the standard soldier FSM associated with it - for instance, an enemy soldier spawned as an agent has limited AI and will do nothing when fired upon - which can be useful to limit the amount of AI processing being done in a mission with very large numbers of "AI". Animals are also commonly created as agents. NOTE: - Players assigned to an agent using selectPlayer will be able to control the agent, operate weapons and other actions, but will not be able to access their inventory using the gear screen. - To create objects of type `"Logic"`, use createUnit.

### `createSimpleObject` [EG | A3 1.58]
- `createSimpleObject [shapeName, positionWorld, local]` -> `Object` (shapeName: String, positionWorld: PositionASL, local?: Boolean=false)
- `createSimpleObject [className, positionASL, local]` -> `Object` (className: String, positionASL: PositionASL, local?: Boolean=false)
Create object with given shape defined as path to .p3d model. Supported LODs include Geometry, Fire Geometry, Roadway, View Geometry and ShadowVolume. Supported features include collision, texturing, animation, penetration, AI spotting occlusion, and surface specific sounds (like footsteps). Unsupported features include PhysX, damage, AI pathfinding (causes walking through walls), and built-in lights. Given the simulation limitations, global decorative objects can be created with very little network traffic. Objects that could be exclusively created with this command are: trees, bushes, rocks, bridges, roads, vehicle wrecks, custom models in mission, and other objects without a class in config. The height of the placement position might need to be adjusted experimentally. NOTE: - See Arma 3: Simple Objects to learn more about simple objects. - See Arma 3: createSimpleObject/objects for a p3d models' list. - See Arma 3: Livonia Props for Livonia furniture. Please note that: - addAction does not work with simple objects. - objects created with Syntax 1 cannot be textured. Some objects may also have inverted default direction. - objects created with Syntax 2 can be textured. The default direction should match the direction of the object if it was created with createVehicle. - only as of Arma 3 v1.68 do simple objects support getVariable and setVariable.

### `createUnit` [AL EG | A3 0.50]
- `group createUnit [type, position, markers, placement, special]` -> `Object` (group: Group, type: String, position: Object | Group | Position | Position2D, markers: Array<String>, placement: Number, special: String)
- `type createUnit [position, group, init, skill, rank]` -> `Nothing` (type: String, position: Object | Group | Position | Position2D, group: Group, init?: String="", skill?: Number=0.5, rank?: String="PRIVATE")
Create a unit of the provided CfgVehicles class. WARNING: The unit will not be created if the passed group does not exist (a.k.a grpNull); this can happen if createGroup fails because the **group limit has been reached** (see createGroup for respective game limits). | | Syntax 1 | Syntax 2 | |---|---|---| | Group's locality | the provided group *can* be non-local, but a warning will be logged | the provided group **must** be local | | Unit's side | using a classname from a different side than the provided group will result in the unit itself being of a (config-defined) side inside a group of another side - see Example 6 for more information | using a classname from a different side than the provided group will result in the unit being of the same side as the provided group | | Other | the unit's init code will execute after a slight delay if the provided group is not local | this syntax does **not** return a reference to the created unit (see Example 7) | NOTE: **Armed Assault:** Operation Flashpoint v1.34 Armed Assault v1.00 This command was sometimes bugged in Operation Flashpoint or Armed Assault; an additional join may solve the problem. However, some commands such as setUnitPos only work if run before the join.

### `createVehicle` [EG | A3 0.50]
- `type createVehicle position` -> `Object` (type: String, position: Position)
- `createVehicle [type, position, markers, placement, special]` -> `Object` (type: String, position: Object | Position2D | PositionATL | PositionAGL, markers?: Array<String>=`[]`, placement?: Number=0, special?: String="NONE")
Creates an empty object of given classname type. See Arma 3: Assets / Arma 3: createVehicle/vehicles, or Category:CfgVehicles for earlier games. NOTE: - To create objects of type `"Logic"`, use createUnit. - To create an editable Eden Editor entity, see create3DENEntity. NOTE: **Arma 3:** To avoid vehicle randomisation in Arma 3, set the `BIS_enableRandomization` variable immediately after creating the vehicle: `private "_vehicle"; isNil { // run unscheduled _vehicle = "C_Offroad_01_F" cr...` See the Arma 3: Vehicle Customisation page for more information and settings.

### `createVehicleCrew` [AG EG | A3 0.76]
- `createVehicleCrew vehicle` -> `Group` (vehicle: Object)
- `group createVehicleCrew vehicle` -> `Group` (group: Group, vehicle: Object) [since arma3 2.14]
- `side createVehicleCrew vehicle` -> `Group` (side: Side, vehicle: Object) [since arma3 2.14]
Creates vehicle crew corresponding to the provided vehicle's faction. If the vehicle is already occupied, the command will only create missing crew in the existing vehicle's group. To find out which crew will be created, use BIS_fnc_vehicleCrewTurrets. **This command:** | Does | Does not | |---|---| | - Arma 3 v1.26 create a group if one is needed (otherwise uses `group _vehicle`)<br>- create a driver if the vehicle needs one (`hasDriver = 1;` in config)<br>- create all non-FFV turrets gunners (if the turret needs one - config {`hasGunner` without `dontCreateAI`)<br>- create crew with **ranks** - with the driver as `"LIEUTENANT"` and all turret units as `"SERGEANT"`, unlike a crewed vehicle placed in Eden Editor where all units are `"PRIVATE"`. | - add vehicle to the group, unlike a crewed vehicle placed in Eden Editor. See BIS_fnc_spawnVehicle to spawn a crew-full vehicle with group addition<br>- create cargo units. |

### `createVehicleLocal` [EL | A3 0.50]
- `type createVehicleLocal position` -> `Object` (type: String, position: PositionAGL)
- `createVehicleLocal [type, position, markers, placement, special]` -> `Object` (type: String, position: Object | Position2D | PositionATL | PositionAGL, markers?: Array<String>=`[]`, placement?: Number=0, special?: String="NONE") [since arma3 2.14]
Creates an object of the given type. The Created object is not transferred through network in MP games. netId of such vehicle in multiplayer will be "0:0". To disable local vehicle creation, use CfgDisabledCommands to blacklist this command. Alternatively, you can use createSimpleObject with local option enabled where applicable.

### `crew` [AG | A3 0.50]
- `crew vehicleName` -> `Array<Object>` (vehicleName: Object)
Returns the crew (both dead and alive) of the given vehicle.

### `currentPilot` [A3 1.96]
- `currentPilot vehicle` -> `Object` (vehicle: Object)
Returns the person piloting the vehicle. If co-pilot is piloting, co-pilot is returned. If you need current pilot of a UAV or UGV, see UAVControl command.

### `damage` [AG | A3 0.50]
- `damage object` -> `Number` (object: Object)
Return the damage value of an object.

### `deleteCollection` [A3 0.50]
- `deleteCollection object` -> `Nothing` (object: Object)
Delete a collection. As example, used with a soldier, it'll hide the ingame model. *When targetting Arma 2 1.06 or newer, use hideObject instead. This function is a relic from dynamic building destruction development. It is left only for compatibility with scripts created before Arma 2 1.06, and its functionality may be changed or removed in the future.*

### `deleteStatus` [EG | A3 0.50]
- `deleteStatus statusName` -> `Boolean` (statusName: String)
Deletes a status created with saveStatus from the campaign's progress file.

### `deleteVehicle` [AG EG | A3 0.50]
- `deleteVehicle object` -> `Nothing` (object: Object)
- `deleteVehicle objects` -> `Nothing` (objects: Array<Object>) [since arma3 2.18]
Deletes an object. Only objects inserted in the mission editor and objects created during the game's progress can be deleted by this command. Terrain objects and players cannot be deleted. NOTE: The actual object deletion, when the object becomes objNull, happens on the next frame after command execution, but there are some object modifications that happen immediately. For example if the object is a unit in a group, it immediately becomes groupless (`isNull group _unit; // true`).

### `deleteVehicleCrew` [AG EG | A3 1.32]
- `vehicle deleteVehicleCrew unit` -> `Nothing` (vehicle: Object, unit: Object)
- `deleteVehicleCrew vehicle` -> `Nothing` (vehicle: Object) [since arma3 2.06]
Deletes a member of or the whole crew of a vehicle. Human players cannot be deleted. NOTE: This command attempts to move the given crew member out before deleting it. Made especially for deleting dead crew members, as using conventional deleteVehicle leads to all sorts of bugs and ghost objects. While the argument is global, you should take extra steps and execute this where vehicle is local as moving units out of the vehicle happens where vehicle is local and you want this to always precede deletion.

### `detach` [AG EG | A3 0.50]
- `detach object` -> `Nothing` (object: Object)
Detaches previously attached with attachTo object.

### `diag_remainsCollector` [A3 2.18]
- `diag_remainsCollector option` -> `Array` (option: Number)
Returns current settings for the remains collector and the list of monitored units if any.

### `direction` [AG | A3 0.50]
*Also in: Locations*
- `direction object` -> `Number` (object: Object | Location)
Returns the direction an object or a location is facing (differs from getDir in that this also works with locations).

### `disableCollisionWith` [AL EG | A3 0.50]
- `vehicle1 disableCollisionWith vehicle2` -> `Nothing` (vehicle1: Object, vehicle2: Object)
Disable collision between provided objects. The collision is always disabled for both objects in the arguments. IMPORTANT: - this command does not disable collision between PhysX objects - this command has to be executed where objects are local, and as long as they do not change locality, the effect of this command will be global: - if the two objects are not local to the same computer, then it has to be executed on both computers to achieve the desired effect - if one or both objects change locality, the command needs to be executed again on the new owner's machine(s) to maintain the effect - the feature works by having an object registering a reference to the other object; this command stores such reference on both objects - see Example 3

### `driver` [AG | A3 0.50]
- `driver vehicle` -> `Object` (vehicle: Object)
Returns the driver of a vehicle.

### `elevatePeriscope` [A3 2.00]
*Also in: Animations*
- `vehicle elevatePeriscope [turret, elevation, speed, blockUserInput]` -> `Nothing` (vehicle: Object, turret: Turret Path, elevation: Number, speed?: Number | Boolean=-1, blockUserInput?: Boolean=false)
Elevates periscope of a vehicle. Vehicles in Arma 3 which are compatible with this tech are Strider, remote laser designators, the robot arm on Eddie, etc. Please note that SDV submarine has a different periscope, which is just an animated selection and could be raised and lowered with animate command. NOTE: - a user can immediately override any elevation in progress by using assigned keyboard keys. To block user input see the *blockUserInput* parameter. - a PeriscopeElevationChanged entity event handler is also provided.

### `emptyPositions` [A3 0.50]
*Also in: Unit Control*
- `vehicle emptyPositions position` -> `Number` (vehicle: Object, position: String)
- `vehicle emptyPositions [position, ignoreLocked]` -> `Number` (vehicle: Object, position: String, ignoreLocked?: Boolean=false) [since arma3 2.22]
Returns the number of given empty positions in the vehicle. NOTE: To return the actual units in the vehicle use fullCrew. However if only the number is desired, use emptyPositions because it is faster.

### `enableCollisionWith` [AL EG | A3 0.50]
- `vehicle1 enableCollisionWith vehicle2` -> `Nothing` (vehicle1: Object, vehicle2: Object)
Cancels the effects of disableCollisionWith. The collision is always enabled for both objects in the arguments, i.e. vehicle1 with vehicle2 and vehicle2 with vehicle1 WARNING: Each object can contain only 1 reference to the object it disabled collision with. This command sets this reference to null. Therefore the command might not work as expected when trying to enable collisions with some objects but not other.

### `enableCopilot` [AG EL | A3 0.50]
- `vehicle enableCopilot enable` -> `Nothing` (vehicle: Object, enable: Boolean)
Enables copilot actions, toggles availability of the actions related to copilots, such as taking over controls, suspending controls, etc. This command triggers the `"ControlsShifted"` event handler.

### `enableFreeLook` [A3 2.22]
- `enableFreeLook enable` -> `Boolean` (enable: Boolean)
Enables or disables the freelook toggle (2x Alt)

### `enableMimics` [A3 1.22]
- `unit enableMimics enabled` -> `Nothing` (unit: Object, enabled: Boolean)
Enables/disables mimics on a given unit.

### `enableSimulation` [AG EL | A3 0.50]
- `entity enableSimulation state` -> `Nothing` (entity: Object, state: Boolean)
Enables / disables simulation for the given entity, e.g its animation and physics; it will still be able to take damage and report enemies. This command will affect entity simulation only locally. For a global and JIP enabled alternative, see enableSimulationGlobal.

### `enableSimulationGlobal` [AG EG SE | A3 1.12]
- `entity enableSimulationGlobal enable` -> `Nothing` (entity: Object, enable: Boolean)
Enable or disable simulation for given entity, globally. Has the same effect as enableSimulation when used in singleplayer.

### `engineOn` [AL EG | A3 0.50]
- `vehicle engineOn state` -> `Nothing` (vehicle: Object, state: Boolean)
Activates and deactivates the engine of a vehicle.

### `equipmentDisabled` [AG | A3 2.12]
- `equipmentDisabled vehicle` -> `Array` (vehicle: Object)
Returns current state for NVG and TI equipment availability.

### `eyeDirection` [AG | A3 0.50]
- `eyeDirection unit` -> `Vector3D` (unit: Object)
Returns the direction object is watching (eyes, or a vehicle's primary observer).

### `faction` [AG | A3 0.50]
*Also in: Sides*
- `faction unitName` -> `String` (unitName: Object)
Gets unit faction. Factions were introduced in Arma 2 and are defined under *CfgFactionClasses*. | Side | Arma 2 v1.00 | Arma 2: Operation Arrowhead v1.50 | Arma 3 v1.96 | |---|---|---|---| | west/blufor | - `USMC`<br>- `CDF` | - `BIS_US`<br>- `BIS_CZ`<br>- `BIS_GER`<br>- `BIS_BAF` (BAF DLC) | - `BLU_F` (NATO)<br>- `BLU_G_F` (FIA)<br>- `BLU_T_F` (Pacific NATO, Apex Expansion)<br>- `BLU_CTRG_F` (Pacific CTRG, Apex Expansion)<br>- `BLU_GEN_F` (Gendarmerie, Apex Expansion)<br>- `BLU_W_F` (Woodland NATO, Contact Expansion) | | east/opfor | - `INS` (ChDKZ)<br>- `RU` (Russia) | - `BIS_TK` (Takistan army)<br>- `BIS_TK_INS` (TK insurgents) | - `OPF_F` (Iranian CSAT)<br>- `OPF_G_F` (FIA)<br>- `OPF_T_F` (Chinese CSAT, Apex Expansion)<br>- `OPF_R_F` (Spetznatz, Contact Expansion) | | resistance/<br>independent | - `GUE` (Guerilla) | - `BIS_TK_GUE`<br>- `BIS_UN` (United Nations)<br>- `PMC_BAF` (PMC DLC) | - `IND_F` (AAF)<br>- `IND_G_F` (FIA)<br>- `IND_C_F` (Syndikat, Apex Expansion)<br>- `IND_E_F` (LDF, Contact Expansion)<br>- `IND_L_F` (Looters, Contact Expansion) | | civilian | - `CIV`<br>- `CIV_RU` | - `BIS_TK_CIV`<br>- `BIS_CIV_special` | - `CIV_F`<br>- `CIV_IDAP_F` (Laws of War DLC) | NOTE: If a unit's faction is not defined in its config, an empty string is returned.

### `fleeing` [AG | A3 0.50]
- `fleeing unit` -> `Boolean` (unit: Object)
Checks if a unit is fleeing. Notes: - Fleeing only affects AI led groups. - Only the group as a whole can flee (or not). - The courage of the AI group is based on the group's leader courage subskill. - Each group has a max strength (summed "armor" of all infantry units - plus armor when inside vehicles). - If the group losses by injury/damage or death/destruction are higher than the max strength, multiplied by leader's courage or allowFleeing level , then the group will start fleeing. - As result primarily the AI flees to a nearby "supply point" (some friendly units - preferably with medic or engineer, or a vehicle with repair/ammo/fuel cargo). Alternatively it will try to find a safe position within a 600m radius from the initial waypoint (danger, distance, amount of cover positions are taken into account). - After the fleeing has been finished the group's initial strength is reset. - Fleeing units in combatMode red, will be set to yellow when fleeing to avoid engaging enemies while doing so. - While fleeing, the group leader will be set to green, to avoid giving engage or fire orders, unless in combatMode blue already. Also speedMode is set to full. - When reaching their flee point/destination, they will change to combatMode yellow and speedMode normal. - With allowFleeing one can make unit's flee earlier (or essentially never flee). Apply it, overrides the courage subskill influence.

### `flyInHeight` [AL EG | A3 0.50]
- `aircraft flyInHeight altitude` -> `Nothing` (aircraft: Object, altitude: Number)
- `aircraft flyInHeight [altitude, forced]` -> `Nothing` (aircraft: Object, altitude: Number, forced: Boolean) [since arma3 2.14]
Sets the flying altitude for aircraft relatively to the ground surface. Avoid too low altitudes, as helicopters and planes won't evade trees and obstacles on the ground. The default flying altitude is 100 meters. The minimum height is 20 meters. NOTE: Height measurement is relative to the pilot and can be approximated with `ASLToAGL eyePos driver _aircraft;`.

### `flyInHeightASL` [A3 1.62]
- `aircraft flyInHeightASL [standardAltitude, combatAltitude, stealthAltitude]` -> `Nothing` (aircraft: Object, standardAltitude: Number, combatAltitude: Number, stealthAltitude: Number)
Sets the minimal ASL height. Final height is `flyInHeight max flyInHeightASL` - the higher altitude has priority.

### `forceHitPointsDamageSync` [AL EG | A3 2.18]
- `forceHitPointsDamageSync entity` -> `Boolean` (entity: Object)
Synchronises hitpoints values and total damage across current network clients as well as JIP. Possible uses after executing script commands such as setHit, setHitIndex, setHitPointDamage or in conjunction with HandleDamage event handler (see Example 2).

### `forceSpeed` [A3 0.50]
- `object forceSpeed speed` -> `Nothing` (object: Object, speed: Number)
Force the speed limit on given object (object will never attempt to move faster than given by forceSpeed). Use negative value to return to default behaviour. IMPORTANT: This has no effect on players.

### `freeLook` [A3 0.50]
- `freeLook` -> `Boolean`
Returns if freelook is active on the current machine's controlled character.

### `fuel` [AG | A3 0.50]
- `fuel vehicle` -> `Number` (vehicle: Object)
Checks how much fuel is left in the gas tank of a vehicle.

### `fullCrew` [AG | A3 1.34]
- `fullCrew vehicle` -> `Array` (vehicle: Object)
- `fullCrew [vehicle, type, includeEmpty]` -> `Array` (vehicle: Object, type: String, includeEmpty?: Boolean=false)
Returns an array with all crew inside given vehicle, with or without empty seats. IMPORTANT: With the introduction of person turrets (FFV), the returned *cargoIndex* works with moveInCargo but does not with actions such as "GetInCargo" and "MoveToCargo". To find out indexes for actions, use the "cargo" filter (See Example 3).

### `getAimDirectionAndUp` [AG | A3 2.22]
*Also in: Render Time Scope*
- `getAimDirectionAndUp [soldier, isRenderScope]` -> `Array` (soldier: Object, isRenderScope?: Boolean=false)
Returns the aim direction and up vectors of a soldier in model space. It returns where the weapon aim is wanted from the eyePos, not the actual weapon direction. For actual weapon direction, see weaponDirection.

### `getAllHitPointsDamage` [AG | A3 1.50]
- `getAllHitPointsDamage entity` -> `Array` (entity: Object)
Get provided object's hit points damage.

### `getAllUnitTraits` [A3 2.00]
- `getAllUnitTraits unit` -> `Array<Array>` (unit: Object | String)
Returns unit traits (native or set by setUnitTrait).

### `getAnimationsQueue` [AG | A3 2.22]
- `getAnimationsQueue entity` -> `Array` (entity: Object)
Returns the primary and secondary animations queue of the entity. The primary queue contains the full motion path from current animation (animationState) to a target animation, while the secondary queue contains animations that are queued to be played after the target animation in primaryQueue is reached, e.g. due to using playMove or playAction.

### `getAttackTarget` [A3 2.00]
- `getAttackTarget unit` -> `Object` (unit: Object)
Returns the target given unit is engaging.

### `getBleedingRemaining` [A3 0.50]
- `getBleedingRemaining unit` -> `Number` (unit: Object)
Returns how many seconds injured unit will continue leaving blood trail. If unit damage is < 0.1, the return value is 0 and unit doesn't leave any blood trail. Use setBleedingRemaining to set different remaining time.

### `getBoneNames` [A3 2.18]
- `getBoneNames object` -> `Array<String>` (object: Object)
Returns an array of bone names and their parents.

### `getBurningValue` [A3 0.50]
- `getBurningValue unit` -> `Number` (unit: Object)
Returns how much the unit is exposed to fire damage.

### `getCameraViewDirection` [AG | A3 1.58]
- `getCameraViewDirection unit` -> `Vector3D` (unit: Object)
Returns the direction unit is looking in render time scope. While for AI the origin for the view direction vector can be taken from `eyePos unit`, for human player the origin should be taken from player camera position `positionCameraToWorld [0,0,0]`

### `getCargoIndex` [AG | A3 1.26]
- `vehicle getCargoIndex unit` -> `Number` (vehicle: Object, unit: Object)
Returns index of the unit in cargo. -1 if not in cargo.

### `getDammage` [A3 0.50]
- `getDammage object` -> `Number` (object: Object)
Returns the object damage.

### `getDescription` [A3 0.50]
- `getDescription unit` -> `Array<String>` (unit: Object)
Returns the string representation of unit as an four slots array.

### `getDir` [AG | A3 0.50]
- `getDir object` -> `Number` (object: Object)
- `pos1 getDir pos2` -> `Number` (pos1: Object | Position2D | Position3D, pos2: Object | Position2D | Position3D) [since arma3 1.56]
Returns the object heading in the range 0..360. NOTE: **Arma 3:** The alternative syntax gets heading from one object or position to another object or position, and should be used instead of BIS_fnc_dirTo.

### `getDirVisual` [AG | A3 1.32]
*Also in: Render Time Scope*
- `getDirVisual object` -> `Number` (object: Object)
- `pos1 getDirVisual pos2` -> `Number` (pos1: Object | Position2D | Position3D, pos2: Object | Position2D | Position3D) [since arma3 2.12]
Returns object's heading in the range from 0 to 360 in render time scope. NOTE: **Arma 3:** The alternative syntax gets heading from one object or position to another object or position in render time scope, and should be used instead of BIS_fnc_dirTo.

### `getDiverState` [A3 1.96]
- `getDiverState unit` -> `Boolean` (unit: Object)
Returns true when object is in diver state - e.g when the unit would put diving goggles on. NOTE: Diving goggles remove blurriness underwater, however when assigned, they do not appear on the face of the unit until the unit steps into the water. This command allows to detect the moment when the goggles are visible. If the unit doesn't have diving goggles assigned, this command would still return true at appropriate time if the unit steps into the water.

### `getEntityInfo` [A3 2.18]
- `getEntityInfo entity` -> `Array` (entity: Object)
- `entity getEntityInfo index` -> `Anything` (entity: Object, index: Number)
Returns various properties for the given entity. Most properties should be checked where entity is local

### `getForcedSpeed` [A3 2.12]
- `getForcedSpeed entity` -> `Number` (entity: Object)
Returns forced speed set with forceSpeed or -1 if not set.

### `getFuelConsumptionCoef` [AG | A3 2.16]
- `getFuelConsumptionCoef vehicle` -> `Number` (vehicle: Object)
Returns the fuel consumption coefficient, which is a multiplier of the fuel consumption rate in config.

### `getHideFrom` [A3 0.50]
- `object getHideFrom enemy` -> `PositionATL` (object: Object, enemy: Object)
Returns the Position where object believes the enemy to be. If there is no direct line of sight between the object and the enemy, this position is extrapolated based on the last known position and speed of the enemy. A returned position of [0,0,0] implies that object does not know about enemy. If enemy is null it is some position in front of the object or enemy position.

### `getHit` [AG | A3 1.32]
- `vehicle getHit selection` -> `Number` (vehicle: Object, selection: String)
Returns selection damage. Same as getHitPointDamage, only the argument is selection part instead of hit point. NOTE: Some part names are in Czech; see the translation table.

### `getHitIndex` [AG | A3 1.50]
- `vehicle getHitIndex hitPartIndex` -> `Number` (vehicle: Object, hitPartIndex: Number)
Return current level of damage for a specific Hit Point (specified by its hit part index). All hit points can be obtained with getAllHitPointsDamage command. - 0: no damage - 1: full damage

### `getHitPointDamage` [AG | A3 0.50]
- `vehicle getHitPointDamage hitPointName` -> `Number` (vehicle: Object, hitPointName: String)
Return current level of damage in range 0..1 for a specific Hit Point (specified by its config class). If you need to get damage of a selection instead of hit point, use getHit.

### `getLightInfo` [A3 2.22]
- `getLightInfo light` -> `Array` (light: Object)
- `light getLightInfo index` -> `Anything` (light: Object, index: Number)
Returns various properties for the given `#lightpoint` or `#lightreflector`. ConePars and VolumeShapePars are exclusive properties of `#lightreflector` only.

### `getModelInfo` [A3 1.50]
- `getModelInfo object` -> `Array` (object: Object)
Returns object's model info. Model path is suitable for use with createSimpleObject command.

### `getObjectFOV` [A3 1.96]
- `getObjectFOV object` -> `Number` (object: Object)
Returns Field of View of the given object in radians. Static objects return default value, which is 1. FOV of objNull is 0. Object FOV is indirectly connected with optics magnification or player view zoom, the narrower the angle the greater the zoom. NOTE: The FOV returned by this command doesn't change if user has custom FOV set in profile. Use it in combination with getResolution to adjust for the difference if required.

### `getObjectMaterials` [AG | A3 1.38]
- `getObjectMaterials obj` -> `Array<String>` (obj: Object)
- `obj getObjectMaterials sels` -> `Array<String>` (obj: Object, sels: Array<Number | String>) [since arma3 2.20]
Gets all custom materials associated with the object.

### `getObjectScale` [A3 2.02]
- `getObjectScale object` -> `Number` (object: Object)
Returns the render scale of an object relative to the original model.

### `getObjectTextures` [AG | A3 1.38]
- `getObjectTextures obj` -> `Array<String>` (obj: Object)
- `obj getObjectTextures sels` -> `Array<String>` (obj: Object, sels: Array<Number | String>) [since arma3 2.20]
Gets all custom textures (hiddenSelectionsTextures) associated with the object. IMPORTANT: Prior to Arma 3 v2.20 it will return an empty Array when executed on simple objects.

### `getObjectType` [A3 1.50]
- `getObjectType object` -> `Number` (object: Object)
Returns object type as a number: - 1 - Primary - Normal object placed in Visitor, part of landscape - 2 - Network - Road placed in Visitor, part of landscape - 4 - Temporary - Temporary object (like tracks) - 8 - TypeVehicle - Some entity added by game - 16 - TypeTempVehicle - Temporary entity - 32 - LandDecal - Land decal

### `getOpticsMode` [A3 2.10]
- `unit getOpticsMode slot` -> `String` (unit: Object, slot: Number)
Returns the class name of the current optic mode of the current weapon.

### `getOxygenRemaining` [A3 0.50]
- `getOxygenRemaining unit` -> `Number` (unit: Object)
Returns amount of remaining oxygen.

### `getPlateNumber` [A3 1.82]
- `getPlateNumber vehicle` -> `String` (vehicle: Object)
Get the license plates from any vehicle which has plates configured.

### `getPosASLVisual` [AG | A3 1.32]
*Also in: Render Time Scope*
- `getPosASLVisual object` -> `PositionASL` (object: Object)
Returns an object's rendered ASL position (z value above sea level) in render time scope.

### `getPosATLVisual` [AG | A3 1.32]
*Also in: Render Time Scope*
- `getPosATLVisual object` -> `PositionATL` (object: Object)
Returns an object's rendered ATL position (z value above ground) in render time scope.

### `getPosVisual` [AG | A3 1.32]
*Also in: Render Time Scope*
- `getPosVisual object` -> `PositionAGLS` (object: Object)
Returns an object's AGLS position in render time scope. Alias of visiblePosition. IMPORTANT: This command must **not** be used for actual 3D calculations. See getPos for more details.

### `getPosWorldVisual` [AG | A3 1.96]
*Also in: Render Time Scope*
- `getPosWorldVisual object` -> `PositionASL` (object: Object)
Returns the provided object's, model centre position in render version in PositionASL, rather than transformed boundingCenter or LandContact vertices.

### `getRelDir` [AG | A3 1.56]
- `object getRelDir position` -> `Number` (object: Object, position: Object | Position2D | Position3D)
Returns direction, which is relative to object's current direction, from given object to another object or position in the range from 0 to 360, the equivalent of BIS_fnc_relativeDirTo. Taking the current direction of the object into account.

### `getSelectionBones` [A3 2.18]
- `object getSelectionBones [selectionName, LOD]` -> `Array<String>` (object: Object, selectionName: String, LOD: String | Number)
Returns an array of bone names to which the specified selection is attached. IMPORTANT: This command is relatively slow because it searches in all vertices of every bone.

### `getShotInfo` [A3 2.18]
- `getShotInfo shot` -> `Array` (shot: Object)
- `shot getShotInfo index` -> `Anything` (shot: Object, index: Number)
Returns various properties for the given shot.

### `getSpeed` [AG | A3 0.50]
- `object getSpeed speedMode` -> `Number` (object: Object, speedMode: String)
Get the speed for the given speed mode. SpeedMode can be: - "AUTO" - "SLOW" - "NORMAL" - "FAST"

### `getSuppression` [AL | A3 1.42]
- `getSuppression unit` -> `Number` (unit: Object)
Get the suppression value for the given unit. NOTE: Suppression is not calculated for player entities and is always 0, unless it is set with setSuppression. In this case the return value is the set value.

### `getUnitFreefallInfo` [AL | A3 2.10]
- `getUnitFreefallInfo unit` -> `Array` (unit: Object)
Returns a unit's freefall information.

### `getUnitTrait` [AG | A3 1.58]
- `unit getUnitTrait skillName` -> `Boolean | Number | Nothing` (unit: Object, skillName: String)
Gets the current value of a trait of the given unit. NOTE: For the default values see setUnitTrait.

### `getUnloadInCombat` [A3 2.12]
- `getUnloadInCombat vehicle` -> `Array` (vehicle: Object)
A getter for setUnloadInCombat. To return global config value see canUnloadInCombat

### `getVehicleTIPars` [A3 2.00]
- `getVehicleTIPars vehicle` -> `Array` (vehicle: Object)
Returns TI parameters of a vehicle.

### `getWaterFillPercentage` [AL | A3 2.16]
- `getWaterFillPercentage obj` -> `Number` (obj: Object)
Get an object's water filling.

### `getWaterLeakiness` [AG | A3 2.16]
- `getWaterLeakiness obj` -> `Number` (obj: Object)
Get an object's water intake ratio when immersed.

### `gunner` [AG | A3 0.50]
- `gunner vehicle` -> `Object` (vehicle: Object)
Returns the gunner of a vehicle.

### `handsHit` [AG | A3 0.50]
- `handsHit unitName` -> `Number` (unitName: Object)
Checks if a soldier's hands are hit, which results in inaccurate aiming.

### `hideBody` [AL EG | A3 0.50]
- `hideBody unit` -> `Nothing` (unit: Object)
Hides dead body of the given unit. After a short delay, the body slowly sinks into the ground. After awhile, when group of the unit becomes grpNull, the body gets deleted and becomes objNull. If applied to alive unit, nothing happens until unit dies, then the unit's body gets hidden. If a dead unit is human player, the body is hidden but not deleted until player respawns.

### `hideObject` [AG EL | A3 0.50]
- `hideObject object` -> `Nothing` (object: Object)
- `object hideObject hidden` -> `Nothing` (object: Object, hidden: Boolean)
Hide entity. Can be used on soldiers and vehicles, also on static objects.

### `hideObjectGlobal` [AG EG SE | A3 1.12]
- `hideObjectGlobal object` -> `Nothing` (object: Object)
- `object hideObjectGlobal hidden` -> `Nothing` (object: Object, hidden: Boolean)
This command is designed for MP. Hides object on all connected clients as well as JIP. Can be used on static objects. In singleplayer this command behaves just like hideObject.

### `hideSelection` [AL EG | A3 1.58]
- `object hideSelection [selection, hidden]` -> `Nothing` (object: Object, selection: String, hidden: Boolean)
Hides or shows the simple object's provided selection.

### `incapacitatedState` [A3 1.00]
- `incapacitatedState person` -> `String` (person: Object)
Returns the incapacitated sub-state of the given unit, when the lifeState of the unit is "INCAPACITATED".

### `inflame` [AG EG | A3 0.50]
- `fireplace inflame burn` -> `Nothing` (fireplace: Object, burn: Boolean)
Sets the state of a fireplace.

### `inflamed` [AG | A3 0.50]
- `inflamed fireplace` -> `Boolean` (fireplace: Object)
Checks if fireplace is inflamed (burning) or not. To check if a unit is receiving damage from fire, use isBurning command.

### `insideBuilding` [A3 2.12]
- `insideBuilding man` -> `Number` (man: Object)
Returns how much a man is inside a building. The value is the same as normally returned by weapons/ammo sound controller "interior". It is possible to modify an individual object to use sound interior with enableAudioFeature. NOTE: The sound is considered internal when the corresponding surface sound name starts with "int_". An object placed inside a building that does not have model `CfgSurfaces`' soundEviron [sic] parameter named this way would generate external sound inside the building, and insideBuilding on top of this object would return 0.

### `isAbleToBreathe` [A3 0.50]
- `isAbleToBreathe unit` -> `Boolean` (unit: Object)
If unit is diving and doesn't have a rebreather, it returns false. Diving means the unit's head is underwater. If unit is underwater and has a rebreather, the command returns true.

### `isAllowedCrewInImmobile` [AG | A3 2.08]
- `isAllowedCrewInImmobile vehicle` -> `Boolean` (vehicle: Object)
Whether or not units can be in a vehicle with broken tracks/wheels.

### `isAutoHoverOn` [A3 0.50]
- `isAutoHoverOn vehicle` -> `Boolean` (vehicle: Object)
Return true if vehicle has enabled auto hover. (always returns false if the vehicle can't set auto hover)

### `isBleeding` [A3 0.50]
- `isBleeding unit` -> `Boolean` (unit: Object)
Returns whether the unit is bleeding.

### `isBurning` [A3 0.50]
- `isBurning unit` -> `Boolean` (unit: Object)
Returns whether the unit is burning. This returns true only if unit is damaged by nearby fire, it does **not** check whether a fireplace is burning, use inflamed command for that.

### `isCopilotEnabled` [AG | A3 0.50]
- `isCopilotEnabled vehicle` -> `Boolean` (vehicle: Object)
Returns true if copilots actions are enabled.

### `isDamageAllowed` [AG EL | A3 1.70]
- `isDamageAllowed object` -> `Boolean` (object: Object)
A getter for allowDamage command. The command indicates if damage is allowed at current locality, hence local effect of the command. For complete solution for being able to tell whether or not an object can be damaged at current locality see Example 1.

### `isEngineOn` [AG | A3 0.50]
- `isEngineOn vehicle` -> `Boolean` (vehicle: Object)
Returns true if engine is on, false if it is off.

### `isFlashlightOn` [A3 0.50]
*Also in: Weapons*
- `unit isFlashlightOn weapon` -> `Boolean` (unit: Object, weapon: String)
Returns true if there is a linked and enabled flashlight on a given weapon.

### `isHidden` [AG | A3 0.50]
- `isHidden person` -> `Boolean` (person: Object)
Returns whether a person is hidden (reached the hiding position). IMPORTANT: Not to be confused with isObjectHidden, which is returning object visibility set with hideObject

### `isInRemainsCollector` [AG | A3 1.32]
- `isInRemainsCollector remain` -> `Boolean` (remain: Object)
Checks if unit or vehicle is queued for disposal after death.

### `isKindOf` [A3 0.50]
- `object isKindOf typeName` -> `Boolean` (object: Object, typeName: String)
- `class1 isKindOf class2` -> `Boolean` (class1: String, class2: String)
- `class1 isKindOf [class2, targetConfig]` -> `Boolean` (class1: String, class2: String, targetConfig: Config) [since arma3 1.48]
Checks whether the given object or type is (a subtype) of the given type. While Syntax 1 and Syntax 2 only support **CfgVehicles**, Arma 2 v1.00**CfgAmmo** and **CfgNonAIVehicles**, Syntax 3 can be used with any config, including the mission config.

### `isMarkedForCollection` [AG | A3 0.50]
- `isMarkedForCollection object` -> `Boolean` (object: Object)
Checks whether the object is marked for weapons collection.

### `isObjectHidden` [AG EL | A3 1.48]
- `isObjectHidden object` -> `Boolean` (object: Object)
Checks visibility of a given object on the local machine.

### `isSimpleObject` [A3 1.68]
- `isSimpleObject object` -> `Boolean` (object: Object)
Returns true if given object is simple object

### `isTouchingGround` [AG | A3 0.50]
- `isTouchingGround object` -> `Boolean` (object: Object)
Returns true if object is touching the ground.

### `isTurnedOut` [A3 1.42]
- `isTurnedOut unit` -> `Boolean` (unit: Object)
Returns true if given unit is turned out, otherwise false. The output changes to true after unit finished turning out, however will change to false almost immediately after unit is ordered to turn in.

### `isWalking` [AG | A3 0.50]
- `isWalking unitName` -> `Boolean` (unitName: Object)
Returns true if walk is **toggled** (default <kbd>W</kbd> + <kbd>S</kbd> in Arma 3). NOTE: This command can still return true when the unit is sprinting or stopped; it only returns the **toggle** value of walking, not if the unit is walking right now.

### `knowsAbout` [AL | A3 0.50]
*Also in: Sides*
- `who knowsAbout target` -> `Number` (who: Object | Group | Side, target: Object)
Checks if a group or a side knows about target. - Enemy knowledge is instantly shared among the group units - Units in the same group always perfectly know about each others - AI knowledge cannot check beyond current viewDistance and it resets to zero as soon as the target's distance is over it Note: neither fog nor daylight affect this behaviour - Losing sight of a target for more than 120 seconds resets its knowsAbout to zero as well - **Magic number** is the value that must be reached for a unit to shoot at an enemy (used by "Detected by" triggers as well): | | | | | | | | |---|---|---|---|---|---|---| | Game | Operation Flashpoint v1.46 | Operation Flashpoint: Resistance v1.96 | Armed Assault v1.18 | Arma 2 v1.11 | Arma 2: Operation Arrowhead v1.62 | Arma 3 v1.82 | | Magic value | 0.7 | 0.105 | ? | ? | ? | ? |

### `lifeState` [AG | A3 0.50]
- `lifeState unit` -> `String` (unit: Object)
Returns the life state of the given unit. NOTE: **Arma 3:** In Arma 3, lifeState seems to change to "INJURED" when `damage aliveUnit >= 0.1` (0.1 seeming to be the value defined in config under "InjuredTreshold" [sic]). When the state is "INCAPACITATED", a sub-state is available via incapacitatedState command.

### `lock` [AL EG | A3 0.50]
- `vehicleName lock locked` -> `Nothing` (vehicleName: Object, locked: Boolean)
- `vehicleName lock lockstate` -> `Nothing` (vehicleName: Object, lockstate: Number) [since arma3 0.50]
Lock vehicle (disable mounting / dismounting) for player. This command will remove user get in/get out actions but will not stop player getting into or out of vehicle via script commands (e.g moveInCargo). NOTE: Alternative syntax is similar to setVehicleLock but with numbers.

### `lockCargo` [AL EG | A3 0.50]
- `vehicle lockCargo lock` -> `Nothing` (vehicle: Object, lock: Boolean)
- `vehicle lockCargo [index, lock]` -> `Nothing` (vehicle: Object, index: Number, lock: Boolean)
Lock all cargo positions of a vehicle or lock by index. This command will remove user "get in" action (not get out) but will also stop player getting into vehicle via script commands (e.g moveInCargo) unlike lock command.

### `lockDriver` [AL EG | A3 0.50]
- `vehicle lockDriver lock` -> `Nothing` (vehicle: Object, lock: Boolean)
Lock the driver position of the vehicle. This command must be executed where vehicle is local. This command will remove user get in action (not get out) but will also stop player getting into vehicle via script commands unlike lock command

### `locked` [AG | A3 0.50]
- `locked vehicle` -> `Number | Boolean` (vehicle: Object)
Check if vehicle is locked. If it is locked, Persons cannot mount / dismount without order.

### `lockedCargo` [A3 0.50]
- `vehicle lockedCargo cargoIndex` -> `Boolean` (vehicle: Object, cargoIndex: Number)
Check whether cargo position of the vehicle is locked.

### `lockedDriver` [A3 0.50]
- `lockedDriver vehicle` -> `Boolean` (vehicle: Object)
Check whether driver position of the vehicle turret is locked.

### `modelToWorldVisual` [A3 1.32]
*Also in: Render Time Scope*
- `object modelToWorldVisual modelPos` -> `PositionAGL` (object: Object, modelPos: Array)
Converts position from object model space to world space in render time scope. For ASL version see modelToWorldVisualWorld. IMPORTANT: For scaled objects, the relative position will first be multiplied by the object scale. For example, if the object scale is 2, `_obj modelToWorldVisual [0,1,0]` will be offset **2 meters** from the model center (`[0,0,0]`).

### `modelToWorldVisualWorld` [AG | A3 1.70]
*Also in: Render Time Scope*
- `obj modelToWorldVisualWorld modelPos` -> `PositionASL` (obj: Object, modelPos: PositionRelative)
Converts position from object model space to world space in render time scope. For the PositionAGL version see modelToWorldVisual. IMPORTANT: For scaled objects, the relative position will first be multiplied by the object scale. For example, if the object's scale is 2, `_obj modelToWorldVisualWorld [0,1,0]` will be offset **2 meters** from the model center (`[0,0,0]`).

### `morale` [A3 0.50]
- `morale unit` -> `Number` (unit: Object)
Get the provided unit's current morale level.

### `namedProperties` [A3 2.00]
- `namedProperties object` -> `Array<Array<String>>` (object: Object)
- `object namedProperties [LOD]` -> `HashMap` (object: Object, LOD: String | Number) [since arma3 2.14]
Returns a list of named properties on Geometry LOD.

### `nameSound` [A3 1.02]
- `nameSound person` -> `String` (person: Object)
Returns the nameSound of a person.

### `needService` [A3 2.12]
- `needService vehicle` -> `Array` (vehicle: Object)
Returns array with how much vehicle needs repairing, refueling and rearming.

### `objectParent` [A3 1.50]
- `objectParent object` -> `Object` (object: Object)
Returns the parent of an object if said object is a proxy. IMPORTANT: Use objectParent instead of vehicle to get a soldier's vehicle. Apart from being faster it is also more reliable, as when used on dead crew, vehicle command may surprisingly return the unit itself. NOTE: Since Arma 3 v2.18 objectParent can return the creator of a weaponholder if the weaponholder was created through some user action.

### `periscopeElevation` [A3 2.00]
*Also in: Animations*
- `vehicle periscopeElevation turretPath` -> `Array` (vehicle: Object, turretPath: Turret Path)
Returns current periscope elevation value, see also elevatePeriscope.

### `player` [A3 0.50]
- `player` -> `Object`
A person object controlled by user. In Intros and Outros this isn't set by default and must be assigned.

### `playerTargetLock` [A3 2.18]
- `playerTargetLock` -> `Array`
Get the local player's current locked target (with weapons that can lock on).

### `precision` [A3 0.50]
- `precision entity` -> `Number` (entity: Object)
Return the movement precision of the given entity, how is the entity able to be precise when moving to given target. NOTE: See CfgVehicles Config Reference - precision.

### `preloadObject` [A3 0.50]
- `distance preloadObject object` -> `Boolean` (distance: Number, object: Object | String)
Preloads all textures, materials and proxies needed to render given object. Works with objects and classnames - note that classnames require an object instance in the mission.

### `rating` [AG | A3 0.50]
- `rating unitName` -> `Number` (unitName: Object)
Check unit rating. Rating is increased for killing enemies, decreased for killing friendlies (see Rating Values). Can be changed via addRating by the mission designer. The rating of the player is displayed as the "score" at the end of the mission. Via Description.ext one can define how many points it takes to get a perfect score, as well as the number of stars.

### `removeFromRemainsCollector` [AG EG | A3 1.32]
- `removeFromRemainsCollector remains` -> `Nothing` (remains: Array<Object>)
Removes vehicles/units from the garbage collector, so they do not get deleted automatically; added earlier with addToRemainsCollector.

### `reveal` [AG EL | A3 0.50]
- `toWhom reveal target` -> `Nothing` (toWhom: Object | Group, target: Object)
- `toWhom reveal [target, accuracy]` -> `Nothing` (toWhom: Object | Group, target: Object, accuracy: Number) [since arma2oa 1.60]
Reveals a target to a group. If *toWhom* is a unit, unit's group is considered. If *toWhom* is a vehicle, vehicle commander's group is considered. The knowledge value will be set to the highest level any unit of the revealing side has about the revealed target. If the revealing side has *no* knowledge about the revealed target, the value will be set to 1. NOTE: The knowledge level can only be increased by this command, not decreased. Use forgetTarget first if you need to decrease value.

### `roleDescription` [A3 1.48]
*Also in: Multiplayer*
- `roleDescription unit` -> `String` (unit: Object)
Returns unit description set in the editor and visible on role selection screen in multiplayer.

### `scudState` [A3 0.50]
- `scudState scudName` -> `Number` (scudName: Object)
Return the current state of given Scud launcher.

### `selectionNames` [A3 1.58]
- `selectionNames object` -> `Array<String>` (object: Object)
- `object selectionNames LOD` -> `Array<String>` (object: Object, LOD: String | Number) [since arma3 2.00]
Returns the list of model selections. When using default syntax, the named selections are returned from the first LOD only (LOD index 0). Alternative syntax allows to select LOD by name or by LOD resolution. IMPORTANT: Sometimes internally "ViewGeometry" can be equal to "Geometry", and "FireGeometry" could be equal to "ViewGeometry". In order to pinpoint the actual LOD, use allLODs and LOD resolution as argument for selecting the LOD.

### `selectionPosition` [AG | A3 0.50]
*Also in: Render Time Scope*
- `object selectionPosition selectionName` -> `PositionRelative` (object: Object, selectionName: String)
- `object selectionPosition [selectionName, LOD, returnMode]` -> `PositionRelative` (object: Object, selectionName: String, LOD: String | Number, returnMode?: String=`"FirstPoint"`) [since arma3 1.50]
- `selectionPosition [object, selectionName, LODIndex, isVisual, returnMode]` -> `PositionRelative` (object: Object, selectionName: String, LODIndex: Number, isVisual?: Boolean=true, returnMode?: String=`"FirstPoint"`) [since arma3 2.06]
Returns selection position in model space pertaining to the current animation in render time scope. When the default syntax is used, command searches first in Memory LOD, then in Geometry LOD, FireGeometry LOD, LandContact LOD, HitPoints LOD and finally in ViewGeometry LOD and returns the first matching find. The second syntax allows to specify which one of these LODs to search in instead. IMPORTANT: Sometimes internally "ViewGeometry" could be equal to "Geometry", and "FireGeometry" could be equal to "ViewGeometry". In order to pinpoint the actual LOD, use allLODs and LOD resolution as argument for selecting the LOD. Also note that similar models can have different LOD indexes, for example a soldier model differs from a model of civilian in this regard.

### `selectionVectorDirAndUp` [AG | A3 2.06]
- `object selectionVectorDirAndUp [selectionName, LOD]` -> `Array` (object: Object, selectionName: String, LOD: String | Number)
Searches for selection in the object model's LOD level, and returns the Direction and Up vectors in model space.

### `selectNoPlayer` [A3 0.50]
- `selectNoPlayer` -> `Nothing`
Switches player to no unit, makes player return objNull.

### `selectPlayer` [AL EG | A3 0.50]
*Also in: Multiplayer*
- `selectPlayer unitName` -> `Nothing` (unitName: Object)
Move player into given unit. Some usage advices: - Avoid using selectPlayer on editor-placed units in multiplayer, as it may, on occasion, lead to some undefined behaviour. - If you need to selectPlayer into another unit, consider creating a unit dynamically. > [!NOTE] > Before Arma 3 it was possible to selectPlayer another player-controlled unit, leading to control issues. WARNING: Creating and immediately selecting player into newly created unit could cause all sort of problems due to possible delay in unit initialisation. Give the unit some time to propagate properly on the network before using this command on it.

### `setAirplaneThrottle` [AL | A3 1.70]
- `airplane setAirplaneThrottle value` -> `Nothing` (airplane: Object, value: Number)
Sets a wanted throttle position - works only on player's vehicle.

### `setAngularVelocity` [AL EG | A3 2.18]
- `obj setAngularVelocity vector` -> `Nothing` (obj: Object, vector: Vector3D)
Sets the angular velocity of the object in world space as a 3D vector. The units are in Rad/s and rotations are clockwise. IMPORTANT: Angular velocity is limited to a range of +-1000 Rad/s.

### `setAngularVelocityModelSpace` [AL EG | A3 2.18]
- `obj setAngularVelocityModelSpace vector` -> `Nothing` (obj: Object, vector: Vector3D)
Sets the angular velocity of the object in model space as a 3D vector. The units are in Rad/s and rotations are clockwise. IMPORTANT: Angular velocity is limited to a range of +-1000 Rad/s.

### `setBleedingRemaining` [A3 0.50]
- `unit setBleedingRemaining time` -> `Nothing` (unit: Object, time: Number)
Sets for how many seconds injured unit leaves blood trail. The unit damage must be >= 0.1 for this command to have an effect, otherwise, the getBleedingRemaining will return 0 and no blood trail is left behind.

### `setCaptive` [AL EG | A3 0.50]
*Also in: Sides*
- `unitName setCaptive status` -> `Nothing` (unitName: Object, status: Boolean)
- `unitName setCaptive statusNumber` -> `Nothing` (unitName: Object, statusNumber: Number) [since arma2 1.00]
Mark a unit as captive. If unit is a vehicle, commander is marked. A captive unit: - is seen as belonging to the civilian Side - will not be fired upon - will still shoot at its real side's enemies - will make its killer earn/lose score/rating as usual - will not get its weapons removed (see removeAllWeapons) - will not trigger "detected by" conditions for its original Side. NOTE: The number used as status can be retrieved by captiveNum to keep track of the captivity status at a finer resolution (e.g. handcuffed, grouped, etc).

### `setConvoySeparation` [A3 1.68]
- `vehicle setConvoySeparation distance` -> `Nothing` (vehicle: Object, distance: Number)
Sets the distance to keep to the vehicle which is **in front**. - This command has to be applied to all vehicles in a convoy in order to have a separation of, for example, 50 m. - Vehicles in a convoy can also have different distances. - It's recommended that small values (<10m) should only be used for slowly moving convoys, otherwise AI driven vehicles will leave the road frequently to avoid collisions

### `setDamage` [AG EG | A3 0.50]
- `object setDamage damage` -> `Nothing` (object: Object, damage: Number)
- `object setDamage [damage, useEffects, killer, instigator, allowResurrection, shot]` -> `Nothing` (object: Object, damage: Number, useEffects?: Boolean=true, killer?: Object=objNull, instigator?: Object=objNull, allowResurrection?: Boolean=false, shot?: Object=objNull) [since arma3 1.68]
| Event Handler | Triggered | |---|---| | `Hit` | ✗ | | `HandleDamage` | ✗ | | `Killed` | ✓ | | `MPKilled` | ✓ | Sets the damage (or lack thereof) of an object/unit. The alternative syntax allows to skip destruction effects for vehicles and buildings and set a tree/pole/wall fall direction (away from *killer*).

### `setDammage` [AG EG | A3 0.50]
- `object setDammage damage` -> `Nothing` (object: Object, damage: Number)
Entirely identical to setDamage that was introduced to fix a typographical error in the command's name. NOTE: See setDamage for this command's documentation.

### `setDir` [AL EG | A3 0.50]
- `object setDir heading` -> `Nothing` (object: Object, heading: Number)
Sets object heading. Angles are measured in degrees clockwise from north; the regular range goes from 0 to 360 (0° = N, 90° = E, 180° = S, 270° = W). Negative angles represent counter-clockwise angles. IMPORTANT: This command resets the object's velocity and vectorUp! NOTE: In *some* earlier titles (Operation Flashpoint?), this command was Local effect.

### `setDriveOnPath` [A3 1.68]
- `vehicleName setDriveOnPath points` -> `Nothing` (vehicleName: Object, points: Array<Position>)
Sets the path to follow for AI driver. Note that unitReady will return true even if AI is still driving through the points. Using any other *move* command (e.g `_vehicle move getPosATL _vehicle`) or doStop will stop the effect of this command. IMPORTANT: This command does **not** work if the vehicle doesn't have an AI steering component defined in its config, or if the component is disabled. Thus, it never works on air vehicles and boats which don't use steering components. Only land vehicles may be compatible. (cars, tanks, APCs, etc.) NOTE: For the command to work properly, the unit must either be an agent, or in the case of normal AI, have been stopped using doStop.

### `setFeatureType` [AG EL | A3 1.68]
- `object setFeatureType type` -> `Boolean` (object: Object, type: Number)
Enable/disable object as a feature/landmark. Possible feature types: - 0 - Feature disabled - 1 - Object is always visible within object view distance - 2 - Object is always visible within terrain view distance IMPORTANT: The limit is **500** map/static objects and **200** dynamic objects including config features and auto features (flying helicopters, airplanes). The command returns false if the related limit is reached.

### `setFuel` [AL EG | A3 0.50]
- `vehicle setFuel amount` -> `Nothing` (vehicle: Object, amount: Number)
Sets fuel level.

### `setFuelConsumptionCoef` [AL EG | A3 2.16]
- `vehicle setFuelConsumptionCoef coef` -> `Nothing` (vehicle: Object, coef: Number)
Sets the fuel consumption coefficient, which is a multiplier of the fuel consumption rate in config. It doesn't affect fuel leakage or refueling.

### `setHit` [AL EG | A3 0.50]
- `object setHit [part, damage, useEffects, killer, instigator, breakRotor]` -> `Nothing` (object: Object, part: String, damage: Number, useEffects?: Boolean=true, killer?: Object=objNull, instigator?: Object=objNull, breakRotor?: Boolean=false)
| Event Handler | Triggered | |---|---| | `Hit` | ✗ | | `HandleDamage` | ✗ | | `Killed` | ✓ | | `MPKilled` | ✓ | Set damage on a part of an object. NOTE: Some part names are in Czech; see the translation table.

### `setHitIndex` [AL EG | A3 1.50]
- `vehicle setHitIndex [hitPartIndex, damage, useEffects, killer, instigator, breakRotor]` -> `Nothing` (vehicle: Object, hitPartIndex: Number, damage: Number, useEffects?: Boolean=true, killer?: Object=objNull, instigator?: Object=objNull, breakRotor?: Boolean=false)
Sets the current level of damage for a specific Hit Point. All hit points can be obtained with getAllHitPointsDamage command.

### `setHitPointDamage` [AL EG | A3 0.50]
- `vehicle setHitPointDamage [hitPointName, damage, useEffects, killer, instigator, breakRotor]` -> `Nothing` (vehicle: Object, hitPointName: String, damage: Number, useEffects?: Boolean=true, killer?: Object=objNull, instigator?: Object=objNull, breakRotor?: Boolean=false)
| Event Handler | Triggered | |---|---| | `Hit` | ✗ | | `HandleDamage` | ✗ | | `Killed` | ✓ | | `MPKilled` | ✓ | Set the current level of damage for a specific Hit Point (specified by its config class). This command has no effect when allowDamage is set to false. NOTE: See also BIS_fnc_setHitPointDamage for setting hit with dependency.

### `setMimic` [AG EL | A3 0.50]
*Also in: Unit Identity*
- `person setMimic mimic` -> `Nothing` (person: Object, mimic: String)
Sets person's facial expression. To set it back to default, use "". NOTE: **Arma 3:** Prior to Arma 3 v2.01.146630 Mimics must be written in all lower case letters.

### `setMissileTarget` [A3 1.92]
*Also in: Weapons*
- `munition setMissileTarget target` -> `Boolean` (munition: Object, target: Object)
- `munition setMissileTarget [target, force]` -> `Boolean` (munition: Object, target: Object, force: Boolean) [since arma3 2.18]
Sets a guided missile target. Does not work for all types of missiles. If the target is dead, it is ignored. The target has to be inside the missile's configured targeting cone for the command to work.

### `setMissileTargetPos` [A3 1.92]
*Also in: Weapons*
- `munition setMissileTargetPos position` -> `Nothing` (munition: Object, position: PositionATL)
Sets a guided munition target position. The munition must have `manualControl` config entry to use this command. The target position has to be inside the missile's configured targeting cone for the command to work.

### `setObjectMaterial` [AG EL | A3 0.50]
- `obj setObjectMaterial [selectionNumber, material]` -> `Nothing` (obj: Object, selectionNumber: Number | String, material: String)
Sets material of object selection. The selection number is defined through the hiddenselection[] = {} array in the vehicle's config (starting with 0).

### `setObjectMaterialGlobal` [AG EG | A3 1.54]
- `obj setObjectMaterialGlobal [selection, material]` -> `Nothing` (obj: Object, selection: Number | String, material: String)
Set the material of the given selection on all computers in a network session.

### `setObjectScale` [AL EG | A3 2.02]
- `object setObjectScale scale` -> `Nothing` (object: Object, scale: Number)
Scales an attached object or a Simple Object's model - see Example 3 for various configurations' examples.

### `setObjectTexture` [AG EL | A3 0.50]
- `object setObjectTexture [selection, texture]` -> `Nothing` (object: Object, selection: Number | String, texture: String)
Applies given texture to object's selection. See also Procedural Textures and Retexturing with setObjectTexture. NOTE: - Not all objects can be textured this way. To find out, run getObjectTextures command on an object. Empty array `[]` usually indicates it cannot be textured. - All textures must have a resolution of 2a × 2b (e.g. 16×16, 16×32, 64×256, 512×512, ...). The largest texture size supported by the RV engine is 4096×4096. - Supported formats: .pac, .paa, .jpg, .jpeg, .ogg, .ogv

### `setObjectTextureGlobal` [AG EG | A3 1.06]
- `object setObjectTextureGlobal [selection, texture]` -> `Nothing` (object: Object, selection: Number | String, texture: String)
Set the texture of the given selection on all computers in a network session. NOTE: - Not all objects can be textured this way. To find out, run getObjectTextures command on an object. Empty array `[]` usually indicates it cannot be textured. - All textures must have a resolution of 2a × 2b (e.g. 16×16, 16×32, 64×256, 512×512, ...). The largest texture size supported by the RV engine is 4096×4096. - Supported formats: .pac, .paa, .jpg, .jpeg, .ogg, .ogv

### `setOpticsMode` [A3 2.10]
- `unit setOpticsMode mode` -> `Nothing` (unit: Object, mode: String | Number | Array)
Sets the optic mode of the current weapon to the given class name or the index.

### `setOxygenRemaining` [A3 0.50]
- `unit setOxygenRemaining value` -> `Nothing` (unit: Object, value: Number)
Sets oxygen remaining. It has no effect when soldier is not diving.

### `setPlateNumber` [AL EG | A3 1.82]
- `vehicle setPlateNumber string` -> `Nothing` (vehicle: Object, string: String)
Change the license plates on any vehicle which has plates configured. Max 15 characters are allowed!

### `setRandomLip` [AG EL | A3 0.50]
- `unit setRandomLip bool` -> `Nothing` (unit: Object, bool: Boolean)
Enables/Disables random lip. When enabled, the unit continuously moves its lips as if it is talking.

### `setSuppression` [AL | A3 1.42]
- `unit setSuppression value` -> `Nothing` (unit: Object, value: Number)
Sets the given suppression value for the given unit.

### `setTargetAge` [A3 0.50]
- `object setTargetAge age` -> `Nothing` (object: Object, age: String)
Sets how the target is known to the other centers. They behave like the target was seen age seconds ago.

### `setUnconscious` [AL EG | A3 0.50]
- `unit setUnconscious set` -> `Nothing` (unit: Object, set: Boolean)
In Arma 2 and since Arma 3 v1.64, this command sets unit into incapacitated state. lifeState results: - Arma 2: "UNCONSCIOUS" - Arma 3: "INCAPACITATED" NOTE: **Arma 3:** The unit goes in ragdoll mode and animation played while incapacitated depends on the injuries received.

### `setUnitFreefallHeight` [AL EG | A3 2.10]
- `unit setUnitFreefallHeight minHeight` -> `Nothing` (unit: Object, minHeight: Number)
Sets minimum freefall height AGL per unit, at which the unit assumes HALO pose. Engine default is 100m. Use -1 to reset the height to default.

### `setUnitRecoilCoefficient` [A3 0.50]
- `unitName setUnitRecoilCoefficient coefficient` -> `Nothing` (unitName: Object, coefficient: Number)
Proportionaly increase/decrease unit's recoil. Drives muzzle up with every shot when supplied positive number and down when negative. 0 cancels recoil.

### `setUnitTrait` [AL EG | A3 1.58]
- `unit setUnitTrait [skillName, value, isCustom]` -> `Nothing` (unit: Object, skillName: String, value: Boolean | Number, isCustom?: Boolean)
Enables or disables a trait or alters a trait of the given unit. Unit traits consist of unit abilities, which are Booleans and modifiers, which are Numbers. Custom trait can only be a bool. NOTE: The command can also be used on vehicles (and drones), and it will get applied to the effectiveCommander of the vehicle. In addition, if the effectiveCommander has a trait, it will get applied to the entire vehicle (for example, the vehicle can become harder to spot due to low **camouflageCoef**) Abilities: - Boolean **engineer** - Ability to partially repair vehicles with toolkit, equivalent to `engineer = 1;` in CfgVehicles - Boolean **explosiveSpecialist** - Ability to defuse mines with toolkit, equivalent to `canDeactivateMines = 1;` in CfgVehicles - Boolean **medic** - Ability to treat self and others with medikit, equivalent to `attendant = 1;` in CfgVehicles - Boolean **UAVHacker** - Ability to hack enemy and friendly drones, equivalent to `uavHacker = 1;` in CfgVehicles Modifiers: - Number **audibleCoef** - A lower value means the unit is harder to hear - Number **camouflageCoef** - A lower value means the unit is harder to spot - Number **loadCoef** - Equipment weight multiplier affecting stamina regeneration and max stamina - Number **staminaDrainCoef** - Since Arma 3 v2.22, Influences how quickly stamina is drained. **Do not set negative values!**

### `setVehicleArmor` [AL EG | A3 0.50]
- `vehicleName setVehicleArmor value` -> `Nothing` (vehicleName: Object, value: Number)
Sets the armor (or health for men) state of the vehicle (a value from 0 to 1). Works like setDamage, but the other way around: 1 is full health - see Example 2.

### `setVehicleId` [A3 0.50 | BROKEN]
*Also in: Broken Commands*
- `vehicleName setVehicleId id` -> `Nothing` (vehicleName: Object, id: Number)
Sets ID to vehicle. By this ID vehicle is referenced by triggers and waypoints. WARNING: This command is **not** to be used.

### `setVehicleLock` [AL EG | A3 0.50]
- `vehicleName setVehicleLock lockState` -> `Nothing` (vehicleName: Object, lockState: String)
Sets vehicle lock. Possible values: - "UNLOCKED" - "DEFAULT" - "LOCKED" - "LOCKEDPLAYER"

### `setVehicleTIPars` [AG EL | A3 0.50]
- `vehicle setVehicleTIPars [engine, wheels, weapon]` -> `Nothing` (vehicle: Object, engine: Number, wheels: Number, weapon: Number)
Sets the "heat" state of different vehicle parts for Thermal Imaging detection. This allows simulation of heated up parts of a vehicle without it actually having to utilize them - on a 0..1 range - 0 being cold, 1 being hot. NOTE: This command does not work on infantry weapons.

### `setVehicleVarName` [AG EL | A3 0.50]
- `object setVehicleVarName name` -> `Nothing` (object: Object, name: String)
Sets string representation of an object to a custom string. When a vehicle is created and named in the editor, the name becomes both the variable containing the vehicle object and the string representation of the vehicle object. In scripts an extra step is needed to achieve the same effect - see Example 1. NOTE: This does not work with Simple Objects.

### `setVelocity` [AL EG | A3 0.50]
- `object setVelocity vector` -> `Nothing` (object: Object, vector: Vector3D)
Sets velocity vector of an object in m/s. IMPORTANT: Since Arma 3 v2.06 each velocity component is limited to the range +-5000 m/s.

### `setVelocityModelSpace` [AL EG | A3 1.68]
- `vehicle setVelocityModelSpace velocity` -> `Nothing` (vehicle: Object, velocity: Vector3D)
Sets the velocity (i.e. speed) vector of the given vehicle relative to its model. IMPORTANT: Since Arma 3 v2.06, each velocity component is limited to ±5000 m/s.

### `setVelocityTransformation` [AL EG | A3 0.50]
- `object setVelocityTransformation [fromPosASL, toPosASL, fromVelocity, toVelocity, fromVectorDir, toVectorDir, fromVectorUp, toVectorUp, interval, customCenter]` -> `Nothing` (object: Object, fromPosASL: PositionASL, toPosASL: PositionASL, fromVelocity: Vector3D, toVelocity: Vector3D, fromVectorDir: Vector3D, toVectorDir: Vector3D, fromVectorUp: Vector3D, toVectorUp: Vector3D, interval: Number, customCenter?: PositionRelative=placing point of the model (see getModelInfo))
Interpolates and applies PositionASL, velocity, vectorDir and vectorUp to the given object based on the interval value. When interval is 0 the "fromXXX" values are used for the beginning of the interpolation. When interval is 1, the "toXXX" values are used for the end of interpolation. When interval value is in between, interpolated values are used (see diagram below). The interpolation is linear and along straight line between "from" and "to" positions. If curve is needed, then it should be constructed from multiple straight sections or by dynamically changing value of position params during the interpolation cycle, similar to [Quadratic Curve animation](https://en.wikipedia.org/wiki/B%C3%A9zier_curve#Quadratic_curves) (see Example 3). The velocity param does not do much in SP, but in MP, provided the velocity component is set correctly, it helps the engine to figure out what the next position of the moving object should be on other clients. The actual approximate interpolation formula for this command is: `_vecCurrent = _vecFrom vectorAdd (_vecTo vectorDiff _vecFrom vectorMultiply _...` NOTE: For continuous movement this command should be executed each frame while changing the interval value. For example to apply interpolation for 10 seconds one could use the following command to translate 10 seconds into 0..1 interval: `t1 = time; t2 = time + 10;` Later inside some on frame event... `_interval = linearConversion [t1, t2, time, 0, 1];`

### `setWaterFillPercentage` [AL EL | A3 2.16]
- `obj setWaterFillPercentage level` -> `Nothing` (obj: Object, level: Number)
Set an object's water filling.

### `setWaterLeakiness` [AL EG | A3 2.16]
- `obj setWaterLeakiness leakiness` -> `Nothing` (obj: Object, leakiness: Number)
Set an object's water intake ratio when immersed.

### `simulationEnabled` [AG | A3 0.50]
- `simulationEnabled entity` -> `Boolean` (entity: Object)
Check if the entity has enabled simulation. IMPORTANT: The entity could be local or remote but the result returned by this command will be for the entity simulation set up locally on the client that executed the command. See enableSimulation for more info.

### `sizeOf` [A3 0.50]
- `sizeOf classname` -> `Number` (classname: String)
Returns the diameter of bounding sphere of the object of given classname in meters. If you need to estimate the size of the object more precisely, use boundingBox or boundingBoxReal. IMPORTANT: At least one object of the given classname has to be present in the current mission otherwise zero will be returned.

### `speed` [A3 0.50]
- `speed object` -> `Number` (object: Object)
Object speed (in km/h). Returns relative speed of given object along Y axis. An equivalent to: `3.6 * (velocityModelSpace _obj select 1)`

### `squadParams` [AG | A3 1.18]
*Also in: System*
- `squadParams unit` -> `Array` (unit: Object)
Returns data about squad of given unit loaded from squad.xml as well as the unit itself. NOTE: This command returns an empty array in single player.

### `synchronizedObjects` [AL | A3 0.50]
- `synchronizedObjects unit` -> `Array<Object>` (unit: Object)
Return the list of objects synchronized with the given unit. NOTE: synchronizedObjects only works on triggers and entities with AI (logics, soldiers/players, or vehicles that contain soldiers as the effective commander)

### `synchronizeObjectsAdd` [AG EG | A3 0.50]
- `unit synchronizeObjectsAdd objects` -> `Nothing` (unit: Object, objects: Array<Object>)
Add given objects to the unit's list of synchronized objects.

### `synchronizeObjectsRemove` [AG EG | A3 0.50]
- `unit synchronizeObjectsRemove objects` -> `Nothing` (unit: Object, objects: Array<Object>)
Removes given objects from the unit's list of synchronized objects.

### `targetsAggregate` [A3 0.50]
- `[speaker, side, classname, position, timeMax] targetsAggregate candidates` -> `Array` (speaker: Object, side: Side, classname: String, position: Position, timeMax: Number, candidates: Array<Array>)
Aggregate candidates.

### `triggerAmmo` [AL | A3 1.92]
- `triggerAmmo munition` -> `Nothing` (munition: Object)
- `triggerAmmo [munition, timeLeft, distanceLeft]` -> `Nothing` (munition: Object, timeLeft?: Number=-1 - ignore, distanceLeft?: Number=-1 - ignore) [since arma3 2.22]
Triggers a munition such as shells, bullets, missiles, rockets, mines and bombs (*shotSubmunition/shotShell/shotBullet/shotMissile/shotRocket*) as if it did hit. If ammo uses submunition, then creation of submunition will be triggered. Since Arma 3 v 2.22 it is possible to manipulate mine timer, cook grenades and alter missile trigger distance.

### `typeOf` [A3 0.50]
- `typeOf target` -> `String` (target: Object | Control | Display)
Returns the class name of given target.

### `unassignVehicle` [AL EG | A3 0.50]
*Also in: Unit Control*
- `unassignVehicle unitName` -> `Nothing` (unitName: Object)
Unassigns individual unit from a vehicle, usually previously assigned with *assignAsXXX* command, i.e removes assignedVehicleRole of the unit. If the unit is currently in that vehicle, the group leader will issue an order to disembark. NOTE: See AI Group Vehicle Management for more information.

### `underwater` [A3 0.50]
- `underwater object` -> `Boolean` (object: Object)
Returns whether the object is fully underwater. NOTE: This command works well with Arma 3 mini-submarines, which was most likely the primary design goal.

### `unitAimPosition` [AG | A3 1.64]
*Also in: Positions*
- `unitAimPosition unit` -> `PositionAGL` (unit: Object)
Returns the position on the unit other units can aim at. Same as aimPos only returns position in PositionAGL format and has render scope alternative unitAimPositionVisual.

### `unitAimPositionVisual` [AG | A3 1.64]
*Also in: Render Time Scope*
- `unitAimPositionVisual unit` -> `PositionAGL` (unit: Object)
Returns the position on the unit other units can aim at in render scope. See also aimPos, unitAimPosition.

### `unitRecoilCoefficient` [A3 0.50]
- `unitRecoilCoefficient soldier` -> `Number` (soldier: Object)
Returns recoil coefficient of a soldier.

### `vehicle` [AG | A3 0.50]
- `vehicle unitName` -> `Object` (unitName: Object)
Vehicle in which given unit is mounted. If none, unit is returned. Alternatively, use objectParent IMPORTANT: While vehicle may return the vehicle the unit is in for **alive** units, for dead units which are groupless, this command returns the unit itself - use objectParent instead.

### `vehicleMoveInfo` [A3 1.98]
*Also in: Unit Control*
- `vehicleMoveInfo vehicle` -> `Array` (vehicle: Object)
Returns current vehicle move/turn info (a getter for sendSimpleCommand) in format [moveInfo, turnInfo]. Possible values: | moveInfo | turnInfo | |---|---| | - `"FORMATION"` - vehicle is stationary<br>- `"FORWARD"` - vehicle (also steerable parachute) is moving forward<br>- `"FAST"` - vehicle (also steerable parachute) is fast moving forward<br>- `"SLOW"` - vehicle (also steerable parachute) is slow moving forward<br>- `"STOP"` - vehicle is stationary<br>- `"BACK"` - vehicle is reversing<br>- `"DirectByComander"` [sic] - keyboard pilot is used, i.e. player is in the vehicle and is the effectiveCommander pressing any driving key (WASD or arrows).<br>- `"MOVE"`<br>- `"CONVOY"`<br>- `"SIMPLE"` | - `"LEFT"` - vehicle (also steerable parachute) is turning left (use "STOPTURNING" to cancel)<br>- `"RIGHT"` - vehicle (also steerable parachute) is turning right (use "STOPTURNING" to cancel)<br>- `"NONE"` - vehicle (also steerable parachute) is not turning (when script command is used)<br>- `"ABS"` - vehicle is not turning (when keyboard pilot is used) |

### `vehicleVarName` [AG | A3 0.50]
- `vehicleVarName object` -> `String` (object: Object)
Returns the variable name that contains a primary editor reference to this object. This is the variable given in the *Insert Unit dialog / name field* in the editor. It can be changed using setVehicleVarName. NOTE: Respawned unit will have the same vehicleVarName as the corpse left behind, however actual missionNamespace variable of the same name will only contain respawned unit.

### `velocity` [A3 0.50]
- `velocity object` -> `Vector3D` (object: Object)
Returns the velocity of the object as vector in m/s.

### `velocityModelSpace` [A3 0.50]
- `velocityModelSpace vehicle` -> `Vector3D` (vehicle: Object)
Returns the velocity (speed vector) of the vehicle as an array with format [x, y, z] in metre per second. Vector is in model space.

### `waterDamaged` [AG | A3 2.14]
- `waterDamaged object` -> `Boolean` (object: Object)
Checks if the engine was water damaged. When a vehicle is Drowned, the engine gets water damaged and might need full repair either with setDamage or setHitPointDamage to be able to start.

### `weaponLowered` [A3 0.50]
*Also in: Weapons*
- `weaponLowered unit` -> `Boolean` (unit: Object)
Returns true if given soldier's weapon is lowered. IMPORTANT: This command will **always** return false if player is sprinting, even without a weapon. Alternatively, the weapon raised state could be obtained via animationState command `...slow...` vs `...sras...`

**Also in this group:** `assignedCargo` *(see Unit Control)*, `assignedCommander` *(see Unit Control)*, `assignedDriver` *(see Unit Control)*, `assignedGunner` *(see Unit Control)*, `getCorpse` *(see Unit Inventory)*, `getCorpseWeaponholders` *(see Unit Inventory)*, `getCruiseControl` *(see Unit Control)*, `limitSpeed` *(see Unit Control)*, `setCruiseControl` *(see Unit Control)*, `setFlagOwner` *(see Flags)*, `setVehiclePosition` *(see Positions)*


## Particles

### `drop` [AG EL | A3 0.50]
- `drop parameters` -> `Nothing | Object` (parameters: ParticleArray)
Creates a particle effect. This command is used to create smoke, fire and similar effects. The particles are single polygons with single textures that always face the player. They can be set to dynamically change their position, size, direction, can be set to different weights and to be more or less dependent on the wind.

### `particlesQuality` [EL | A3 0.50]
- `particlesQuality` -> `Number`
Returns current user settings for particles quality (configure->video->general->particles). 0-low, 1-normal, 2-high

### `setDropInterval` [AG EL | A3 0.50]
- `particleSource setDropInterval interval` -> `Nothing` (particleSource: Object, interval: Number)
Set interval of emitting particles from particle source. In Arma 3 hardcoded limit of how many particles can exist at the same time is [18000](http://forums.bistudio.com/showthread.php?177797-Ruin-your-copy-of-Arma-and-your-PC#post2691090). Correspondence between CfgCloudlets class param name and command param: `particleSource setDropInterval interval;`

### `setParticleCircle` [AG EL | A3 0.50]
- `particleSource setParticleCircle [circleRadius, circleVelocity, ignoreSurfaces]` -> `Nothing` (particleSource: Object, circleRadius: Number, circleVelocity: Vector3D, ignoreSurfaces?: Boolean=false)
Updates particle source, creates particles in circle with given radius. Velocity is transformed and added to total velocity. The random particle positioning is calculated in relation to the nearest surface. Since Arma 3 2.22, this could be overridden (will also override onSurface = true).

### `setParticleClass` [AG EL | A3 0.50]
- `source setParticleClass className` -> `Nothing` (source: Object, className: String)
Sets particle source parameters using existing particle config from `CfgCloudlets` class. Use setParticleParams subsequently if you need to overwrite some values. IMPORTANT: If `CfgCloudlets` class contains simple expressions, they will not be evaluated by this command, which might make the whole class unusable in script.

### `setParticleFire` [AG EL | A3 1.08]
- `source setParticleFire [coreIntensity, coreDistance, damageTime]` -> `Nothing` (source: Object, coreIntensity: Number, coreDistance: Number, damageTime: Number)
Set fire parameters to particle effect. Note: You need to create emitter at first. Basic parameters of particle effect must be defined too. You can use script commands setParticleClass or setParticleParams to do so (see example). Correspondence between CfgCloudlets class param names and command array of params: `particleSource setParticleFire [ coreIntensity, coreDistance, damageTime ];`

### `setParticleParams` [AG EL | A3 0.50]
- `particleSource setParticleParams array` -> `Nothing` (particleSource: Object, array: ParticleArray)
Set parameters to particle source. Array is in format ParticleArray. Since Arma 3 version 1.11.114706 you can use this command to overwrite many values set by setParticleClass, particularity those defined in ParticleArray. Correspondence between CfgCloudlets class param names and command array of params: `particleSource setParticleParams [ /* String or Array - If string then the na...`

### `setParticleRandom` [AG EL | A3 0.50]
- `particleSource setParticleRandom [lifeTime, position, moveVelocity, rotationVelocity, size, color, directionPeriod, directionIntensity, angle, bounceOnSurface]` -> `Nothing` (particleSource: Object, lifeTime: Number, position: Array<Number>, moveVelocity: Array<Number>, rotationVelocity: Number, size: Number, color: Color, directionPeriod: Number, directionIntensity: Number, angle?: Number, bounceOnSurface?: Number)
Sets randomization of particle source parameters. Correspondence between CfgCloudlets class param names and command array of params: `particleSource setParticleRandom [ lifeTimeVar, positionVar, moveVelocityVar,...`


## Performance Profiling

**Also in this group:** `diag_captureFrame` *(see Diagnostic)*, `diag_captureFrameToFile` *(see Diagnostic)*, `diag_captureSlowFrame` *(see Diagnostic)*, `diag_codePerformance` *(see Diagnostic)*, `diag_fps` *(see Diagnostic)*, `diag_fpsMin` *(see Diagnostic)*, `diag_frameNo` *(see Diagnostic)*, `diag_scope` *(see Diagnostic)*, `diag_testScriptSimpleVM` *(see Diagnostic)*


## PhysX

### `addForce` [AG EG | A3 1.72]
- `object addForce [force, position, setUnconscious]` -> `Nothing` (object: Object, force: Vector3D, position: PositionRelative, setUnconscious?: Boolean=true)
Applies given force for one frame (essentially an impulse) to unit or given PhysX object at given position. NOTE: For more information see [NVIDIA docs](http://docs.nvidia.com/gameworks/content/gameworkslibrary/physx/apireference/files/classPxRigidBody.html).

### `addTorque` [AG EG | A3 1.72]
- `object addTorque torque` -> `Nothing` (object: Object, torque: Vector3D)
Applies torque (rotation momentum) to the center of mass of the given object. Torque force is defined as vector [x, y, z] applied in world space. If you need to define torque in model space, convert the torque vector first by vectorModelToWorld or vectorModelToWorldVisual command. The torque applied as impulse. Diagram below explain which way the object would rotate. For more information see [NVIDIA docs](http://docs.nvidia.com/gameworks/content/gameworkslibrary/physx/apireference/files/classPxRigidBody.html#acb04ffc816d45afff2d04e93d7446e79) NOTE: A single application of torque would produce one impulse, which may not be enough. In this case consider applying a series of continuous impulses, for example to make a quad bike to roll forward: `onEachFrame { quad addTorque (quad vectorModelToWorld [100,0,0]) };` IMPORTANT: This command doesn't follow convention for torque direction, which obeys right-hand rule. To comply, negate all values in the vector.

### `attachChild` [AL EG | A3 2.22]
- `[parent, child] attachChild [jointType, localFrameParent, localFrameChild, miscFlags, jointDescription]` -> `Nothing` (parent: Object, child: Object, jointType: String, localFrameParent: Array, localFrameChild: Array, miscFlags: Array, jointDescription: Array)
Attaches a child object to a parent, similar to attachTo but instead of a rigid/forced attachment its using a PhysX joint. NOTE: For more information see [NVIDIA docs](https://docs.nvidia.com/gameworks/content/gameworkslibrary/physx/guide/Manual/Joints.html). Note that the joint parameters XYZ orientations, are according to the localFrame of the joint. swingZ/swingY/twist being Yaw/Roll/Pitch, can be changed if the joint itself is rotated, because the joint rotation moves the whole axis.

### `awake` [AG EL | A3 2.08]
- `object awake awake` -> `Nothing` (object: Object, awake: Boolean)
Wakes up sleeping PhysX object or puts a PhysX object to sleep. In 2.10 this command can be used on corpses of type `Man` and has no effect on alive units. When unit gets killed it goes into ragdoll state for a short while, then the units get frozen and any simulation and collision is removed to save system resources. As a result, corpses do not react to their surrounding any more. Using this command will temporarily re-enable ragdoll state of a corpse to the same state it was when unit died. If this command is used in "enable/disable" sequence on a dead body, it gives the corpse a visible nudge (See example 3). NOTE: This command won't have lasting effect on vehicles as vehicles are actively simulated, but it works rather well on smaller PhysX enabled objects.

### `brakesDisabled` [AG | A3 2.08]
- `brakesDisabled transport` -> `Boolean` (transport: Object)
Returns the status of autobrake (see disableBrakes).

### `childAttached` [AL | A3 2.22]
- `childAttached parent` -> `Object` (parent: Object)
Get the child that has been attached via attachChild

### `detachChild` [AL EG | A3 2.22]
- `detachChild parent` -> `Nothing | Object` (parent: Object)
Detaches previously attached with attachChild object.

### `disableBrakes` [AL EG | A3 2.08]
- `transport disableBrakes disable` -> `Nothing` (transport: Object, disable: Boolean)
Disables autobrake, which is engaged when vehicle is stationary and stops wheels from rotating freely when vehicle is pushed.

### `getCenterOfMass` [AG | A3 1.12]
- `getCenterOfMass object` -> `PositionRelative` (object: Object)
Returns center of mass of an object.

### `getMass` [AG | A3 1.12]
- `getMass object` -> `Number` (object: Object)
Returns mass of a PhysX object.

### `getPhysicsCollisionFlag` [AG | A3 2.18]
- `getPhysicsCollisionFlag object` -> `Array<Boolean>` (object: Object)
Returns the currently set physics collision flags.

### `getTowParent` [AL | A3 2.12]
*Also in: Ropes and Sling Loading*
- `getTowParent towedVehicle` -> `Object` (towedVehicle: Object)
Get the vehicle towing the provided one.

### `isAwake` [AG | A3 2.08]
- `isAwake object` -> `Boolean` (object: Object)
Returns resting state of a PhysX (EPE) object. Some EPE objects are deliberately put to sleep by the engine to save resources. This command returns true when object is simulating and false when it is put to sleep. With units of type `Man` the behaviour is slightly different. As units never get put to sleep, the command outputs ragdoll state of a unit instead. There are 6 states for the output of the command: - EPE object is simulating - true - EPE object is put to sleep - false - Unit is alive, ragdoll is active - false - Unit is alive, ragdoll is NOT active - true - Arma 3 v2.10 Unit is NOT alive, ragdoll is active - true - Arma 3 v2.10 Unit is NOT alive, ragdoll is NOT active - false

### `parentAttached` [AL | A3 2.22]
- `parentAttached child` -> `Object` (child: Object)
Get the parent of a attachChild attached child.

### `setCenterOfMass` [AL EG | A3 1.02]
- `myObject setCenterOfMass [centerOfMass, time]` -> `Nothing` (myObject: Object, centerOfMass: PositionRelative, time: Number)
- `myObject setCenterOfMass centerOfMass` -> `Nothing` (myObject: Object, centerOfMass: PositionRelative)
Changes the center of mass of an object smoothly during the given time (in seconds). A time of zero (or using the alternative syntax) means an immediate change.

### `setJointDriveAngularVelocity` [AL EL | A3 2.22]
- `joint setJointDriveAngularVelocity velocity` -> `Nothing` (joint: Object | NetObject, velocity: Vector3D)
Requires that a swing+twist or SLERP "drive" has been configured in attachChild. Sets the joints target angular velocity (orientation relative to the joint's own orientation). The drive will then behave like a spring (springParameters are configured in the drive), trying to accelerate the child object to the desired velocity.

### `setJointDriveLinearVelocity` [AL EL | A3 2.22]
- `joint setJointDriveLinearVelocity velocity` -> `Nothing` (joint: Object | NetObject, velocity: Vector3D)
Requires that a linear "drive" has been configured in attachChild. Sets the joints target velocity (orientation relative to the joint's own orientation). The drive will then behave like a spring (springParameters are configured in the drive), trying to accelerate the child object to the desired velocity. Similar to setVelocityModelSpace

### `setJointDriveOrientation` [AL EL | A3 2.22]
- `joint setJointDriveOrientation [angle, axis]` -> `Nothing` (joint: Object | NetObject, angle: Number, axis: Vector3D)
- `joint setJointDriveOrientation [vectorDir, vectorUp]` -> `Nothing` (joint: Object | NetObject, vectorDir: Vector3D, vectorUp: Vector3D)
Requires that a swing+twist or SLERP "drive" has been configured in attachChild. Sets the joints target orientation (relative to the joint's own orientation). The drive will then behave like a spring (springParameters are configured in the drive), trying to pull the child object to the desired orientation.

### `setJointDrivePosition` [AL EL | A3 2.22]
- `joint setJointDrivePosition pos` -> `Nothing` (joint: Object | NetObject, pos: Vector3D)
Requires that a linear "drive" has been configured in attachChild. Sets the joints target position (relative to the joint's own position). The drive will then behave like a spring (springParameters are configured in the drive), trying to pull the child object to the desired position.

### `setMass` [AL EG | A3 1.02]
- `myObject setMass mass` -> `Nothing` (myObject: Object, mass: Number)
- `myObject setMass [mass, time]` -> `Nothing` (myObject: Object, mass: Number, time: Number)
Changes the mass of a PhysX object. When using the alternative syntax the mass change is gradual during the given time. A time of zero means immediate change. IMPORTANT: When main syntax is used on local vehicle, the change is global. When alternative syntax is used with time transition on local vehicle, the gradual mass change doesn't happen on remote clients, only final mass is applied after the given time. If you need gradual change on remote clients too, remote execute setMass globally.

### `setPhysicsCollisionFlag` [AG EL | A3 2.18]
- `object setPhysicsCollisionFlag value` -> `Nothing` (object: Object, value: Boolean)
Sets physics collision flags for PhysX and geometry LODs. Roadway LOD interactions remain. For example, if collision is disabled for a house, it is now possible to walk through its walls but still possible to walk on its floors. NOTE: Use the allLODs command to check if an object has a roadway LOD (normally, if an object is intended to be walkable, it does have a roadway LOD).

### `setTowParent` [AL EG | A3 2.06]
*Also in: Ropes and Sling Loading*
- `towedVehicle setTowParent towingVehicle` -> `Nothing` (towedVehicle: Object, towingVehicle: Object)
| Simulation | Towable | Can Tow | |---|---|---| | CarX | ✓ | ✓ | | TankX | ✗ | ✓ | | AirplaneX | ✗ | ✗ | | BoatX | ✗ | ✗ | Allows a vehicle to be towed by another. This loosens the towed vehicle's brakes and turns its steering wheels toward the towing vehicle. Supposed to be used together with a rope connecting both vehicles.


## Pilot Camera

### `getPilotCameraDirection` [AL | A3 1.64]
- `getPilotCameraDirection object` -> `Vector3D` (object: Object)
Returns model space vector of the object airplane or helicopter pilotCamera .

### `getPilotCameraOpticsMode` [AL | A3 2.14]
- `getPilotCameraOpticsMode object` -> `Number` (object: Object)
Returns the optics mode index (zoom) for the pilotCamera

### `getPilotCameraPosition` [AG | A3 1.64]
- `getPilotCameraPosition object` -> `PositionRelative` (object: Object)
Returns model space coordinates of the object airplane or helicopter pilotCamera.

### `getPilotCameraRotation` [AL | A3 1.64]
- `getPilotCameraRotation object` -> `Array<Number>` (object: Object)
Returns rotation (relative to the centered camera position) of the object airplane or helicopter pilotCamera .

### `getPilotCameraTarget` [AL | A3 1.64]
- `getPilotCameraTarget object` -> `Array` (object: Object)
Returns the target of the object airplane or helicopter pilotCamera tracking. Returns `[false, [0,0,0], objNull]` if camera is not in a tracking mode or if object has no pilotCamera.

### `hasPilotCamera` [AG | A3 1.64]
- `hasPilotCamera object` -> `Boolean` (object: Object)
Returns true if the object airplane or helicopter has a pilotCamera.

### `setPilotCameraDirection` [AL | A3 1.64]
- `object setPilotCameraDirection vector3D` -> `Nothing` (object: Object, vector3D: Vector3D)
Sets the direction of airplane's or helicopter's pilotCamera.

### `setPilotCameraOpticsMode` [AL | A3 2.14]
- `object setPilotCameraOpticsMode index` -> `Nothing` (object: Object, index: Number)
Sets the optics mode index (zoom) for the pilotCamera

### `setPilotCameraRotation` [AL | A3 1.64]
- `object setPilotCameraRotation rotation` -> `Nothing` (object: Object, rotation: Array)
Sets rotation (relative to the centered camera position) of the object airplane or helicopter pilotCamera .

### `setPilotCameraTarget` [AL | A3 1.64]
- `object setPilotCameraTarget target` -> `Boolean` (object: Object, target: Object | PositionASL)
Sets an area or target to be tracked by the object airplane or helicopter pilotCamera. To track an object the vehicle has to have appropriate sensors (scanners) that can detect the given target type. Using objNull will unlock the camera


## Positions

### `AGLToASL` [A3 1.50]
- `AGLToASL posAGL` -> `PositionASL` (posAGL: PositionAGL)
Converts position from PositionAGL to PositionASL.

### `aimPos` [AG | A3 0.50]
- `aimPos unit` -> `PositionASL` (unit: Object)
Returns the position of the object other units can aim to.

### `ASLToAGL` [A3 1.50]
- `ASLToAGL posASL` -> `PositionAGL` (posASL: PositionASL)
Converts position from PositionASL to PositionAGL

### `ASLToATL` [A3 0.50]
- `ASLToATL pos` -> `PositionATL` (pos: PositionASL)
Converts a position from PositionASL to PositionATL

### `ATLToASL` [A3 0.50]
- `ATLToASL pos` -> `PositionASL` (pos: PositionATL)
Converts a position from PositionATL to PositionASL

### `buildingPos` [AG | A3 0.50]
- `building buildingPos index` -> `PositionAGL` (building: Object, index: Number)
Returns position of a given indexed position in a building.

### `eyePos` [AG | A3 0.50]
- `eyePos object` -> `PositionASL` (object: Object)
Returns the object's eyes / main turret position.

### `findEmptyPosition` [A3 0.50]
- `center findEmptyPosition [areaRadius, maxDistance, vehicleType]` -> `Position3D` (center: Position2D | Position3D, areaRadius: Number, maxDistance: Number, vehicleType?: String)
Searches for an empty area around the specified position, starting from the *center* looking for an empty *areaRadius* and looks as far away as *areaRadius* + *maxDistance*. This command ignores moving objects present within the search area. The search area can be preloaded with findEmptyPositionReady command. NOTE: This command does not work outside of world dimensions and will always return the provided *center*. Objects outside the world dimensions will not be considered in the detection either.

### `findEmptyPositionReady` [A3 0.50]
- `center findEmptyPositionReady [radius, maxDistance]` -> `Boolean` (center: Position2D | Position3D, radius: Number, maxDistance: Number)
Preloads area to be used with findEmptyPosition command and returns true when area is ready. The size of the area preloaded is from `center - radius - maxDistance` to `center + radius + maxDistance` IMPORTANT: Preloading large areas may take a long time, we are talking minutes. However once preloaded, it stays preloaded even after mission restart.

### `formationPosition` [A3 0.50]
- `formationPosition unit` -> `Position` (unit: Object)
Return position of unit in the formation.

### `getPos` [AG | A3 0.50]
- `getPos object` -> `PositionAGLS` (object: Object)
- `getPos location` -> `PositionAGL` (location: Location)
- `origin getPos [distance, heading]` -> `PositionAGLS` (origin: Object | Position2D | Position3D, distance: Number, heading: Number) [since arma3 1.56]
Returns object or location position. If the argument is an object, the return value is in PositionAGLS. The alternative syntax gets the position given distance and heading away from provided object or position - the command equivalent of BIS_fnc_relPos. IMPORTANT: Do **not** use this command's first syntax to get an object's position in 3D format: - the Z value from this command is **relative** to the surface underneath, and there is no compatible setter command to use it with; the commonly misused code: `_obj1 setPos getPos _obj2` is **absolutely wrong** - this command is significantly **slower** than other position commands because it has to calculate the surface below a position from objects in the (2D) area; its performance therefore suffers from areas with a high density of objects such as cities, and can easily be ~20x slower than other, simpler position commands - see this benchmark. The **only** correct usage of this command is to determine the altitude of an object **from the surface below it** (see Example 4).

### `getPosASL` [AG | A3 0.50]
- `getPosASL object` -> `PositionASL` (object: Object)
Returns the object position height above sea level.

### `getPosASLW` [AG | A3 0.50]
- `getPosASLW obj` -> `PositionASLW` (obj: Object)
Returns the object position height above water surface (waves and pond objects included).

### `getPosATL` [AG | A3 0.50]
- `getPosATL object` -> `PositionATL` (object: Object)
Returns the position of an object relative to the terrain.

### `getPosWorld` [AG | A3 1.32]
- `getPosWorld object` -> `PositionASL` (object: Object)
Returns the provided object's model centre position ([0,0,0]) in PositionASL, rather than the transformed boundingCenter or LandContact vertices.

### `getRelPos` [AG | A3 1.56]
- `object getRelPos [distance, direction]` -> `PositionAGL` (object: Object, distance: Number, direction: Number)
- `obj1 getRelPos obj2` -> `PositionRelative` (obj1: Object, obj2: Object) [since arma3 2.14]
Returns position that is given distance and relative direction away from original object. The alternative syntax available from Arma 3 v 2.14, returns the position offset of the attached object. If the animated memory point is used for attachment, the offset is calculated in render scope.

### `getTerrainHeight` [A3 2.10]
- `getTerrainHeight positionWorld` -> `Number` (positionWorld: Position2D | Position3D)
Returns terrain height at the specified location. NOTE: Unlike getTerrainHeightASL which returns the exact position's height, this command returns the height at the closest terrain grid pixel to the provided position: `private _cellWidth = getTerrainInfo # 2; getTerrainHeightASL (_pos apply { _c...`

### `getTerrainHeightASL` [A3 0.50]
- `getTerrainHeightASL position` -> `Number` (position: Position2D | Position3D)
Returns the terrain height above the sea for the given position.

### `getTerrainInfo` [A3 2.10]
- `getTerrainInfo` -> `Array`
Returns the terrain heightmap information, as well as sea level offset (due to tides, if available).

### `inPolygon` [A3 1.54]
- `position inPolygon polygon` -> `Boolean` (position: Position3D | Object, polygon: Array<Position3D>)
Checks whether position is inside given polygon. The polygon is only checked in 2 dimensions, i.e. the value of Z is ignored.

### `isFlatEmpty` [A3 0.50]
- `position isFlatEmpty [minDistance, mode, maxGradient, maxGradientRadius, overLandOrWater, shoreLine, ignoreObject]` -> `PositionASL | Array` (position: PositionAGL, minDistance?: Number=-1, mode?: Number=-1, maxGradient?: Number=-1, maxGradientRadius?: Number=1, overLandOrWater?: Number=0, shoreLine?: Boolean=false, ignoreObject?: Object=objNull)
Checks given position against given filter params. Filter includes checks for: - If there are any objects closer than given distance from given position (in 2D) - If the area around position is flat enough to match given gradient - If the given position is over water or land - If the given position is over shore line The gradient seems to correlate with general hill steepness: 0.1 (10%) ~6°, 0.5 (50%) ~27°, 1.0 (100%) ~45°, etc. NOTE: See also BIS_fnc_findSafePos.

### `mapGridPosition` [A3 0.50]
*Also in: Map*
- `mapGridPosition param` -> `String` (param: Object | Position)
Returns the map grid position of an object or position. The format is determined by the Grid format specified in the CfgWorlds for the current world. Eg: "024577" or "De82" or similar.

### `modelToWorld` [AG | A3 0.50]
- `model modelToWorld position` -> `PositionAGL` (model: Object, position: PositionRelative)
Translates relative position from object model space to world space in PositionAGL format. This command will take into account vectorUp of the object when calculating relative coordinates. For the PositionASL version of this command, see modelToWorldWorld. IMPORTANT: For scaled objects, the relative position will first be multiplied by the object scale. For example, if the object scale is 2, `_obj modelToWorld [0,1,0]` will be offset **2 meters** from the model center (`[0,0,0]`).

### `modelToWorldWorld` [AG | A3 1.70]
- `obj modelToWorldWorld modelPos` -> `PositionASL` (obj: Object, modelPos: PositionRelative)
Converts position from object model space to world space in PositionASL format from the object's centre position. IMPORTANT: For scaled objects, the relative position will first be multiplied by the object scale. For example, if the object scale is 2, `_obj modelToWorldWorld [0,1,0]` will be offset **2 meters** from the model center (`[0,0,0]`).

### `position` [A3 0.50]
- `position object` -> `PositionAGLS` (object: Object)
- `position location` -> `PositionAGL` (location: Location)
Returns position of an object (alias of getPos) or location (alias of locationPosition). IMPORTANT: Do **not** use this command to get an object's position in 3D. See getPos for an explanation and alternatives.

### `posScreenToWorld` [A3 0.50]
- `map posScreenToWorld [x, y]` -> `Position3D` (map: Control, x: Number, y: Number)
Converts map screen coordinates into world coordinates. Unlike ctrlMapScreenToWorld, this command returns world position is format [x, y, 0], otherwise it is identical to it.

### `screenToWorld` [A3 0.50]
- `screenToWorld screen` -> `PositionAGL` (screen: Array)
- `camera screenToWorld position` -> `PositionAGL` (camera: Object, position: Array) [since arma3 2.18]
Returns the position on landscape (PositionAGL) corresponding to the given point on screen (in UI coordinates). NOTE: This command performs an intersection with the ground/water surface, from the camera position along the screenToWorldDirection vector up to `viewDistance` for terrain intersection and `2 * viewDistance` for water intersection. In other words, it is similar to doing: `private _p1 = AGLToASL positionCameraToWorld [0, 0, 0]; // camera position AS...`

### `screenToWorldDirection` [A3 2.18]
- `screenToWorldDirection screen` -> `Vector3D` (screen: Array)
- `camera screenToWorldDirection position` -> `Vector3D` (camera: Object, position: Array)
Returns the 3D vector in world corresponding to the given point on the screen (in UI coordinates), as if the vector was aiming from the camera to the screen position.

### `setPos` [AG EG | A3 0.50]
- `object setPos pos` -> `Nothing` (object: Object, pos: PositionAGL | Position2D)
Sets object position to PositionAGLS (over surface). The Z value is used to calculate the nearest surface below the provided position. If the surface is close, it uses the Z position of the surface. Otherwise, Z value becomes the offset from that surface. IMPORTANT: It is recommended to **avoid** this command when placing objects above other objects, due to the unpredictable behavior described above.

### `setPosASL` [AG EG | A3 0.50]
- `object setPosASL pos` -> `Nothing` (object: Object, pos: PositionASL)
Sets the object position above sea level. Given position must be in PositionASL format.

### `setPosASLW` [AG EG | A3 0.50]
- `obj setPosASLW pos` -> `Nothing` (obj: Object, pos: PositionASLW)
Sets the object position above sea surface. The pos array uses the PositionASLW format.

### `setPosATL` [AG EG | A3 0.50]
- `object setPosATL pos` -> `Nothing` (object: Object, pos: PositionATL)
Sets the position of an object relative to the terrain.

### `setPosWorld` [AG EG | A3 1.32]
- `object setPosWorld position` -> `Nothing` (object: Object, position: PositionASL)
Sets position of an object based on the model's centre position (see getPosWorld).

### `setTerrainHeight` [EG SE | A3 2.10]
- `setTerrainHeight [positionAndAltitudeArray, adjustObjects]` -> `Nothing` (positionAndAltitudeArray: Array<PositionASL>, adjustObjects?: Boolean=true)
Set the current terrain's altitude on provided location(s). IMPORTANT: - Heightmap changes: - are internally converted (rounded) to heightmap coordinates - are stored in the JIP queue - are **not** removed from the JIP queue if the values are set back to terrain's default value - are updated in the JIP queue for updated positions **if** the same group of positions are edited (order does not matter, but amount does); editing positions by terrain *sections* is good for multiplayer optimisation (see Example 2) - are **not** updated and sent twice (old one then new one) if position edits are not exactly the same (see point above and Example 2). - Edited terrain heights are **not** saved inside savegames, they need to be restored manually on savegame load. - Known issues: - Terrain sections can become invisible if the change is too extreme - Walking on the edge of extreme height changes can catapult the player away

### `setVehiclePosition` [AG EG | A3 0.50]
*Also in: Object Manipulation*
- `object setVehiclePosition [position, markers, placement, special]` -> `Boolean` (object: Object, position: PositionATL | PositionAGL | Position2D | Object, markers: Array<String>, placement: Number, special?: String="NONE")
Moves the object to a given position (same as createVehicle placement algorithm). Uses either the position that's defined by the *position* param, or one of the marker positions from the markers array. The object is placed inside a circle with *position* as its center and *placement* as its radius. The type of placement could also be controlled with *special*. If position is in water and the vehicle can float, it is placed on water surface, otherwise it is placed on the ground, even if the ground is under water. If roof surfaces support walking, units will be placed on roofs if such position is given.

### `surfaceIsWater` [A3 0.50]
- `surfaceIsWater position` -> `Boolean` (position: Position2D | Position3D)
Returns whether there is water at given position. In Arma 3, it also detects pond objects, but only if they are loaded in memory (normally only true if the objects are within the object view distance)

### `surfaceNormal` [A3 0.50]
- `surfaceNormal position` -> `Vector3D` (position: Position2D | Position3D)
Returns terrain's [surface normal](https://en.wikipedia.org/wiki/Normal_(geometry)) on given position.

### `surfaceTexture` [A3 2.00]
- `surfaceTexture [x, y, useLayerMask]` -> `String` (x: Number, y: Number, useLayerMask: Number | Boolean)
Same as surfaceType, but returns texture path to ground texture as string. NOTE: The texture returned is of the ground, even if there is a road at that position. To get road texture use getRoadInfo command.

### `surfaceType` [A3 0.50]
- `surfaceType [x, y, z or useLayerMask]` -> `String` (x: Number, y: Number, z or useLayerMask?: Number | Boolean)
Returns what surface type is at the given position. For surface texture see surfaceTexture command. NOTE: The command returns surface type of the ground, even underneath objects such as buildings and roads - #GRASSSOUTH - #GRASSGENERAL - #SANDGENERAL - #UTGRASS - for natural surfaces - #UTCONCRETE - for urban surfaces - BuildingRubble - BuildingRubble_exp - cardboard - cardboard_exp - carpet - carpet_exp - carpet_inside - carpet_in_exp - concrete - concrete_exp - concrete_hall - concrete_hall_exp - concrete_inside - concrete_in_exp - concrete_out - Default - dirtrunway - floor - floor_exp - floor_inside - floor_in_exp - GdtAsphalt - GdtBeach - GdtCliff - GdtConcrete - GdtDead - GdtDesert - GdtDirt - GdtField - GdtForest - GdtForestMalden - GdtForestPine - GdtGrassDry - GdtGrassGreen - GdtGrassLong - GdtGrassShort - GdtGrassTall - GdtGrassWild - GdtKLCobblestone - GdtKLDirt - GdtKlField - GdtKLForestCon - GdtKLForestDec - GdtKLGrass1 - GdtKLGrass2 - GdtKlSoil - GdtKlStubble - GdtKlTarmac - GdtKlWeatheredTarmac - GdtMarsh - GdtMud - GdtRedDirt - GdtRock - GdtRubble - GdtSeabed - GdtSeabedExp - GdtSoil - GdtStony - GdtStonyThistle - GdtStratisBeach - GdtStratisConcrete - GdtStratisDirt - GdtStratisDryGrass - GdtStratisForestPine - GdtStratisGreenGrass - GdtStratisRocky - GdtStratisSeabed - GdtStratisSeabedCluttered - GdtStratisThistles - GdtThorn - GdtVolcano - GdtVolcanoBeach - GdtVRsurface01 - GdtWeed - GdtWildField - grid - grid_exp - lino - lino_exp - lino_in_exp - mat_in_exp - metalPlate - metalPlatePressed_exp - metalPlate_exp - metalPlate_in_exp - mud - mud_exp - parquet - planks - planks_exp - planks_inside - planks_in_exp - road - road_exp - roof_tiles_exp - rubble - rubble_exp - sand - sand_exp - softwood_in_exp - steel - steel_exp - stones - stones_exp - straw_exp - SurfIntConcrete - SurfIntMetal - SurfIntTiles - SurfIntWood - surfint_concrete - surfint_metal - surfint_tiles - surfint_wood - SurfMetal - SurfRoadConcrete - SurfRoadConcrete_exp - SurfRoadDirt - SurfRoadDirt_Enoch - SurfRoadDirt_exp - SurfRoadTarmac - SurfRoadTarmac1_Enoch - SurfRoadTarmac2_Enoch - SurfRoadTarmac3_Enoch - SurfRoadTarmac_exp - SurfRoofTiles - SurfRoofTin - SurfTrailDirt_Enoch - SurfTrailDirt_exp - SurfWater - SurfWood - surf_metal - surf_roadconcrete - surf_roaddirt - surf_roadtarmac - surf_rooftiles - surf_rooftin - surf_wood - TEST_SurfNormal - tiling - trash - trash_exp - Water - wavyMetal - wavyMetal_exp - woodenFloor

### `visiblePosition` [A3 0.50]
*Also in: Render Time Scope*
- `visiblePosition object` -> `PositionAGLS` (object: Object)
Returns an object's rendered position (z value above surface underneath) in render time scope. Same as getPosVisual. IMPORTANT: This command must **not** be used for actual 3D calculations. See getPos for an explanation.

### `visiblePositionASL` [A3 0.50]
*Also in: Render Time Scope*
- `visiblePositionASL object` -> `PositionASL` (object: Object)
Returns an object's rendered ASL position (z value above sea level) in render time scope.

### `worldToModel` [A3 0.50]
- `model worldToModel position` -> `PositionRelative` (model: Object, position: PositionAGL | Position2D)
Converts position from world space to object model space. IMPORTANT: For scaled objects, the relative position will be divided by the object scale.

### `worldToModelVisual` [A3 1.32]
*Also in: Render Time Scope*
- `object worldToModelVisual worldPosition` -> `PositionRelative` (object: Object, worldPosition: PositionAGL | Position2D)
Converts position from world space to object model space in render time scope. IMPORTANT: For scaled objects, the relative position will be divided by the object scale.

### `worldToScreen` [A3 0.50]
- `worldToScreen position` -> `Array` (position: Position2D | PositionAGL)
- `camera worldToScreen position` -> `Array` (camera: Object, position: Position2D | PositionAGL) [since arma3 2.18]
Converts position in world space into screen (UI) space. If a specified position is not within the current screen view, an empty array is returned. NOTE: SafeZones should be considered: - the result can be out of the [0,0]..[1,1] range - the result can be a filled array even if the position is not displayed on screen if it would appear on a triplescreen setup

**Also in this group:** `inArea` *(see Triggers)*, `inAreaArray` *(see Triggers)*, `inAreaArrayIndexes` *(see Triggers)*, `positionCameraToWorld` *(see Camera Control)*, `posWorldToScreen` *(see GUI Control - Map)*, `setPosASL2` *(see Broken Commands)*, `unitAimPosition` *(see Object Manipulation)*, `unitsBelowHeight` *(see Object Detection)*


## Program Flow

### `a : b` (op: `:`) [A3 0.50]
- `a : b` -> `Nothing` (a: Switch Type, b: Code)
See switch

### `assert` [A3 0.50]
- `assert condition` -> `Boolean` (condition: Boolean)
Tests a condition and if the condition is false, displays error on screen (if -showscripterrors enabled) and logs error into .rpt file. It does not interrupt the script execution. If script was pre-processed with preprocessFileLineNumbers, it will also show/log the error line number and the file name.

### `break` [A3 2.02]
- `break` -> `Nothing`
Skips all loop iterations (for, forEach, while, findIf etc).

### `breakOut` [A3 0.50]
- `breakOut name` -> `Nothing` (name: String)
- `value breakOut name` -> `Anything` (value: Anything, name: String) [since arma3 1.48]
Breaks out of the scope with given **name**. - An unknown scopeName name will cause the script error `Generic error in expression` - If multiple scopes with the same **name** exist, the command will break out the nearest scope. See Example 3.

### `breakTo` [A3 0.50]
- `breakTo name` -> `Nothing` (name: String)
Breaks block to scope named *name*. Scope name can be assigned using the scopeName command.

### `breakWith` [A3 2.02]
- `breakWith return` -> `Anything` (return: Anything)
Skips all loop iterations and immediately returns the given value.

### `call` [A3 0.50]
- `call code` -> `Anything` (code: Code)
- `args call code` -> `Anything` (args: Anything, code: Code)
- `hashMapObj call [methodName, arguments]` -> `Anything` (hashMapObj: HashMap, methodName: String, arguments?: Anything=parent scope's `_this`) [since arma3 2.14]
Adds given set of compiled instructions to the current stack and waits for it to finish and return, provides an option to pass arguments to the executed Code. See Scheduler to learn more about how the code is executed and behaves.

### `canSuspend` [A3 1.58]
- `canSuspend` -> `Boolean`
Returns true if sleep, uiSleep or waitUntil commands can be used in the current scope. Usually when suspension is not allowed but used, for example when code is executed in unscheduled environment, the script engine would ignore any suspension command and throw error: "Suspending not allowed in this context". Using canSuspend command allows to detect the correct environment for the code. NOTE: The definition of scheduled and unscheduled environment is not the same as whether or not the script execution can or cannot be suspended. For example while .*sqs* and .*fsm* scripts are scheduled (i.e. added to the scheduler: diag_activeSQSScripts, diag_activeMissionFSMs), they cannot use sleep or be suspended like execVM or spawn scripts can, therefore canSuspend for these types of scripts will return false.

### `case` [A3 0.50]
- `case b` -> `Switch Type` (b: Anything)
This command is used as a keyword inside a switch structure to define a value case. IMPORTANT: This command **must** be written and used inside a switch construct, never stored in a variable, otherwise its behaviour is not guaranteed - see https://foxhound.international/arma-3-sqf-grammar.html for further explanation.

### `catch` [A3 0.50]
- `tryBlock catch code` -> `Anything` (tryBlock: Exception handling, code: Code)
Processes code when an exception is thrown in a try block. The exception caught can be found in the *_exception* variable.

### `continue` [A3 2.02]
- `continue` -> `Nothing`
Skips current loop iteration and continues with the next one.

### `continueWith` [A3 2.02]
- `continueWith return` -> `Anything` (return: Anything)
- `scriptHandle continueWith code` -> `Nothing` (scriptHandle: Script Handle, code: Code) [since arma3 2.22]
- `scriptHandle continueWith [code, args]` -> `Nothing` (scriptHandle: Script Handle, code: Code, args: Anything) [since arma3 2.22]
Skips the current loop iteration, continues with the next one and returns the given value.

### `default` [A3 0.50]
- `default a` -> `Nothing` (a: Code)
Defines a Switch Type default case - does **not** need a colon to define its block. See switch for more information.

### `do` [A3 0.50]
- `construct do code` -> `Anything` (construct: While Type | With Type | For Type | Switch Type, code: Code)
Executes *code*. Used as part of a construct, such as while, with, for and switch. The *code* is always executed in missionNamespace unless do is used with with as an argument.

### `else` [A3 0.50]
- `thenCode else elseCode` -> `Array` (thenCode: Code, elseCode: Code)
Executes else code when if condition returns false.

### `exec` [A3 0.50]
- `argument exec script` -> `Nothing` (argument: Anything, script: String)
Execute a script using (the deprecated but still available) SQS Syntax. SQF Syntax (and execVM) is the most recent scripting language. The magic variable _time used within the script contains the elapsed time in seconds since the script started. NOTE: To see the active SQS scripts currently in the scheduler, use diag_activeSQSScripts command.

### `execFSM` [A3 0.50]
- `arguments execFSM fsmFilePath` -> `Number` (arguments: Anything, fsmFilePath: String)
- `execFSM fsmFilePath` -> `Number` (fsmFilePath: String)
- `arguments execFSM [fsmFilePath, allowTermination]` -> `Number` (arguments: Anything, fsmFilePath: String, allowTermination?: Boolean=false) [since arma3 2.18]
- `execFSM [fsmFilePath, allowTermination]` -> `Number` (fsmFilePath: String, allowTermination?: Boolean=false) [since arma3 2.18]
Execute scripted FSM and return the FSM handle or 0 when failed. The FSM file is first searched in the mission folder, then in the campaign scripts folder and finally in the global scripts folder. Argument (if any) are available in `_this` variable inside FSM. Variables set inside FSMs can be read/modified externally, using setFSMVariable and getFSMVariable commands. The return value is the FSM handle; it can be used to determine (via completedFSM) when the FSM has finished. NOTE: **Arma 3:** In Arma 3, the FSM handle is also available within the FSM through the `_thisFSM` variable. Scripted FSMs are added into the scheduler just like exec scripts, execVM scripts and spawn scripts. To see what FSMs are currently in the scheduler, use diag_activeMissionFSMs command. IMPORTANT: While the code placed into any of the sections of FSM cannot be suspended (canSuspend is false), the FSM itself is suspended every simulation between the state's `init` and `precondition` (exception is the **init state**). This is the only place where scripted FSM is suspended/resumed. The usual difference between the state's `init` and `precondition` is 1 frame but if the scheduler is busy it can take longer. See FSM for more information about FSM's structure.

### `execVM` [AG EL | A3 0.50]
- `arguments execVM filename` -> `Script Handle` (arguments: Anything, filename: String)
- `execVM filename` -> `Script Handle` (filename: String)
Compiles and adds an SQF script to the scheduler queue and returns script handle (see also Example 4). The script does not execute immediately upon running execVM command but with some delay depending on the VM's scripts queue and engine load. NOTE: - If the same script is to be executed more than one time, declaring it as a Function is recommended to avoid recompiling and wasting performance with every execution. - The script is searched for in the following directories in that order: - mission directory - campaign scripts directory - global scripts directory. - To see what VM scripts are currently in the scheduler, use diag_activeSQFScripts command. IMPORTANT: - The `.sqf` file extension is not mandatory but is strongly recommended as using non-standard extensions may cause problems during binarisation - If the script file is not prepared using UTF-8 encoding and contains some characters with codes > 127, they might convert incorrectly.

### `exit` [A3 0.50]
- `exit` -> `Nothing`
Stops the execution of a SQS script. It is ignored in SQF Scripts.

### `exitWith` [A3 0.50]
- `ifType exitWith code` -> `Anything` (ifType: If Type, code: Code)
Exits the **current** code scope. Often used for exiting do, for, count, forEach or the whole script. NOTE: See Variables - Local Variables Scope for more information.

### `fileExists` [A3 2.02]
- `fileExists path` -> `Boolean` (path: String)
Checks if file on given path exists. Uses same path resolve code as loadFile. NOTE: Absolute paths are not supported, such as those generated using getMissionPath. Attempting to check an absolute path will result in this error in RPT logs: `Invalid path (only relative paths supported): 'C:\...'`

### `for` [A3 0.50]
- `for arguments` -> `For Type` (arguments: String)
- `for [init, condition, codeToExecute]` -> `For Type` (init: Code, condition: Code, codeToExecute: Code)
This operator creates a For Type which is used in the for-constructs. WARNING: The alternative syntax `for _array do _code` is slower than the first syntax because the condition is checked in every iteration, and it has a few bugs. It is only kept for backward compatibility; always use the first syntax `for "_i" from 0 to _end do _code`.

### `forEach` [A3 0.50]
*Also in: Arrays, HashMap*
- `code forEach array` -> `Anything` (code: Code | String, array: Array)
- `code forEach hashMap` -> `Anything` (code: Code, hashMap: HashMap) [since arma3 2.02]
Executes the given command(s) on every item of an Array or a HashMap. NOTE: **Arma 2:** Since Arma 2, the variable _x is always private to the forEach block so it is safe to nest them (see Example 8).

### `forEachMember` [A3 0.50]
- `command forEachMember team` -> `Nothing` (command: Code, team: Team Member)
Executes the given command recursively for both teams and agents that are members of the given team. For teams only use forEachMemberTeam. For agents only use forEachMemberAgent.

### `forEachMemberAgent` [A3 0.50]
- `command forEachMemberAgent team` -> `Nothing` (command: Code, team: Team Member)
Executes the given command recursively for each agent that is a member of the given team. For just teams use forEachMemberTeam. For both teams and agents use forEachMember.

### `forEachMemberTeam` [A3 0.50]
- `command forEachMemberTeam team` -> `Nothing` (command: Code, team: Team Member)
Executes the given command recursively for each team that is a member of the given team. For just agents use forEachMemberAgent. For both teams and agents use forEachMember.

### `forEachReversed` [A3 2.14]
*Also in: Arrays*
- `code forEachReversed array` -> `Anything` (code: Code, array: Array)
Executes the given command(s) on every item of an Array in reversed order, compared to forEach.

### `from` [A3 0.50]
- `for from b` -> `For Type` (for: For Type, b: Number)
Continue sequence of for construct. It sets the start value of the index variable.

### `goto` [A3 0.50]
- `goto label` -> `Nothing` (label: String)
Break script flow and go to given label (defined by **#** - **NOT** to be confused with SQF's hash sign!) WARNING: This command only works in SQS Syntax. NOTE: Note that labels are not case sensitive and are searched for from the top of the script, so multiple occurrences of a label will only result in the topmost one ever being found.

### `halt` [A3 0.50 | BROKEN]
*Also in: Broken Commands*
- `halt` -> `Boolean`
This command was meant to break the script into debugger, however currently **it does not do anything** except displaying and logging the following error: `Error Debugger breakpoint hit`.

### `if` [A3 0.50]
- `if condition` -> `If Type` (condition: Boolean)
This operator creates a If Type which is used in the if-construct as described here.

### `loadFile` [A3 0.50]
- `loadFile fileName` -> `String` (fileName: String)
Returns the content of given files. If you plan to compile said string, be aware that the file should not contain comments or compile will throw an error. If there are comments, use preprocessFile/preprocessFileLineNumbers instead. WARNING: If the file is not prepared using UTF-8 encoding and contains some characters with codes > 127, they might convert incorrectly.

### `scopeName` [A3 0.50]
- `scopeName name` -> `Nothing` (name: String)
Defines name of current scope. Name is visible in debugger, and name is also used as reference in some commands like breakOut and breakTo. Scope name should be defined only once per scope. Trying to set a different name on the scope that has already defined scope name will result in error.

### `scriptDone` [A3 0.50]
- `scriptDone handle` -> `Boolean` (handle: Script Handle)
Check if a script is finished running using the Script Handle returned by execVM or spawn.

### `scriptName` [A3 0.50]
- `scriptName name` -> `Nothing` (name: String)
Assign a user friendly name to the VM script this command is executed from. IMPORTANT: Once a name is assigned, it cannot be changed.

### `sleep` [A3 0.50]
- `sleep delay` -> `Nothing` (delay: Number)
Suspends code execution for given time in seconds. The sleep precision is given by a framerate, the delay given is the minimal delay expected. Must be called inside of a context which is interruptible, i.e. a script executed by execVM or spawn. NOTE: - this command will suspend the code for ***at least*** the given amount of time, and can be way more if the script scheduler is busy. - this command will suspend the script as the game gets paused in single player (and will resume with it). To avoid this, use uiSleep.

### `spawn` [A3 0.50]
- `arguments spawn code` -> `Script Handle` (arguments: Anything, code: Code)
- `spawn code` -> `Script Handle` (code: Code) [since arma3 2.22]
- `spawn name` -> `Script Handle` (name: String) [since arma3 2.22]
Adds given set of compiled instructions to the scheduler. Exactly when the code will be executed is unknown, it depends on how busy is the engine and how filled up is the scheduler. Therefore spawn does not wait for the supplied code to finish, instead, spawn returns a Script handle to the scheduler task. scriptDone command can be used to check the code completion. Additional arguments are passed to the code in local variable _this. Since Arma 3 v1.56 the script handle also exists inside the code in `_thisScript` variable. To see what spawned scripts are currently in the scheduler, use diag_activeSQFScripts command. WARNING: When multiple Code is spawned in an order, there is no guarantee that the spawned Code will execute in the same order (see Example 2). If the order is important, use BIS_fnc_spawnOrdered.

### `step` [A3 0.50]
- `for step stepSize` -> `For Type` (for: For Type, stepSize: Number)
Optional step value. A countdown can be made with a negative value. If not set, the default step is 1.

### `switch` [A3 0.50]
- `switch value` -> `Switch Type` (value: Anything)
Checks if the given parameter matches any case. If so, the code block of that case will be executed. After that the switch ends so no further cases will be checked. If a case has no code block the code of the next case will automatically be executed, making it possible to formulate a logical "or" for cases which would otherwise contain the exact same code (see Example 2). The default block will be executed **only** if no case matches, no matter its position inside the code block. It is not a case, and will **never** be entered by fallthrough. NOTE: - String comparison is case-sensitive. Use toUpper, toLower, toLowerANSI or toUpperANSI to force all strings to the same case. - if no default block is provided and no case is matched, the switch block returns the default value true, otherwise it returns what the valid case block returns.

### `terminate` [A3 0.50]
- `terminate scriptHandle` -> `Nothing` (scriptHandle: Script Handle)
- `terminate FSMHandle` -> `Nothing` (FSMHandle: Number) [since arma3 2.18]
- `scriptHandle terminate result` -> `Nothing` (scriptHandle: Script Handle, result: Anything) [since arma3 2.22]
Terminates (aborts) spawned or execVMed script. IMPORTANT: The given script will not terminate immediately upon terminate command execution, it will do so the next time the script is processed by the scheduler

### `then` [A3 0.50]
- `ifType then thenCode` -> `Anything` (ifType: If Type, thenCode: Code | Array<Code>)
Links an If Type with Code to be executed if said If Type's condition is true; otherwise, "else" code is executed if provided. The alternative syntax allows to set "then" code and "else" code in one array. NOTE: Variables declared inside *thenCode* are private to that code block - see Variables - Local Variables Scope.

### `throw` [A3 0.50]
- `throw exception` -> `Nothing` (exception: Anything)
- `ifType throw exception` -> `Nothing` (ifType: If Type, exception: Anything) [since arma3 1.54]
Throws an exception. The exception is processed by first catch block. This command will terminate further execution of the code. IMPORTANT: Avoid using alternative shorthand syntax if you are planning on preparing your exception information dynamically, as it will have to be generated first regardless of the condition of the if statement before it, as shown in Example 3.

### `to` [A3 0.50]
- `forType to b` -> `For Type` (forType: For Type, b: Number)
Continue sequence of for construct. It sets the end value of the index variable.

### `try` [A3 0.50]
- `try code` -> `Exception handling` (code: Code)
- `args try code` -> `Exception handling` (args: Anything, code: Code) [since arma3 1.54]
Defines a try-catch structure. This sets up an exception handling block. Any thrown exception in a try block is caught in a catch block. The structured exception block has the following form: `try { /* block that can throw exception */ } catch { /* block that processes ...`

### `uiSleep` [A3 0.50]
- `uiSleep delay` -> `Nothing` (delay: Number)
Suspend execution of script for given uiTime. uiSleep is a sleep method to delay script execution where script time/simulation time is stopped. uiSleep is basically using the system time (uiTime more specifically) and not simulation time. So in the cases where sleep would get stuck indefinitely, uiSleep can still be used to effectively delay script execution for example in pause or in a mission briefing or an editor or when simulation is paused in general.

### `waitUntil` [A3 0.50]
- `waitUntil condition` -> `Anything` (condition: Code)
- `waitUntil [condition, timeout, interval]` -> `Anything` (condition: Code, timeout: Number, interval?: Number=0) [since arma3 2.22]
- `waitUntil scriptHandle` -> `Anything` (scriptHandle: Script Handle) [since arma3 2.22]
- `waitUntil [scriptHandle, timeout]` -> `Anything` (scriptHandle: Script Handle, timeout: Number) [since arma3 2.22]
Suspends execution of scheduled script until the given condition satisfied. - This command will loop and call the code inside `{}` **mostly every frame**, depends on complexity of the condition and the overall engine load, until the code returns true - If the very first execution of the code returns true the command will exit immediately, therefore it will not produce any "Suspending not allowed in this context" error when used inside non-scheduled script. For all other uses it must be executed in environment that allows suspension (canSuspend), such as spawned or execVMed code - Avoid doing `waitUntil { time > 20 };` and use `sleep 20;` instead! - If you can, add a sleep to the condition to save some cpu cycles `waitUntil { sleep 1; !alive player };` NOTE: **Arma 3:** Since Arma 3 v1.94, a *condition* returning anything other than true or false **will** result in an appropriate type error.

### `while` [A3 0.50]
- `while condition` -> `While Type` (condition: Code)
Repeats Code while the given condition is true. A part of while-do construct. IMPORTANT: - A while loop does not have any suspension, meaning that if used in scheduled environment without any suspension (sleep or uiSleep) the code will run multiple times per frame and consumes the 3 ms per frame scheduler execution limit. This should be avoided if not intended (see Example 3). - In non-scheduled environment, while do loop is limited to 10,000 iterations, after which it exits even if condition is still true.

### `with` [A3 0.50]
*Also in: Namespaces*
- `with namespace` -> `With Type` (namespace: Namespace)
Creates a With Type that is used inside a do construct in order to execute code inside a given namespace. IMPORTANT: To avoid the below-mentioned issue error (whether in scheduled or unscheduled environment) use setVariable/getVariable with the desired Namespace.

**Also in this group:** `isUIContext` *(see GUI Control)*


## Radio and Chat

### `channelEnabled` [A3 1.42]
- `channelEnabled channelID` -> `Array` (channelID: Number)
Returns Array of Booleans in format [enabledChat, enabledVoN] for the given channel. For more information about enabling/disabling of chat channels see enableChannel. | Channel ID number correspondence | | | | | | | | | | | | | | | | |---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---| | Default Channels | | | | | | Custom Channels | | | | | | | | | | | Global | Side | Command | Group | Vehicle | Direct | CC 1 | CC 2 | CC 3 | CC 4 | CC 5 | CC 6 | CC 7 | CC 8 | CC 9 | CC 10 | | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 | 13 | 14 | 15 |

### `clearRadio` [EL | A3 0.50]
- `clearRadio` -> `Nothing`
Clean up the content of radio protocol history.

### `commandChat` [AG EL | A3 0.50]
*Also in: Sounds*
- `unit commandChat chatText` -> `Nothing` (unit: Object, chatText: String)
- `[side, identity] commandChat chatText` -> `Nothing` (side: Side, identity: String, chatText: String)
Types text to the command radio channel. The text will be visible only on the PC where command was executed. If you need the message to show on all computers, you have to execute it globally (see remoteExec). Use clearRadio to clear chat history IMPORTANT: The unit must have an assigned radio item (such as ***"ItemRadio"***) to see or transmit the messages. A radio item must have the property `simulation = "ItemRadio";` in its CfgWeapons config.

### `commandRadio` [AG EL | A3 0.50]
*Also in: Sounds*
- `unit commandRadio radioName` -> `Nothing` (unit: Object, radioName: String)
- `[side, identity] commandRadio radioName` -> `Nothing` (side: Side, identity: String, radioName: String)
Sends the audio message to the command radio channel. The message is defined in CfgRadio in the description.ext file or config radio protocol. The transmission will play only on the PC where command was executed. If you need the transmission to play on all computers, you have to execute it globally (see remoteExec). IMPORTANT: The unit must have an assigned radio item (such as ***"ItemRadio"***) to see or transmit the messages. A radio item must have the property `simulation = "ItemRadio";` in its CfgWeapons config. NOTE: When transmitting unit gets killed, transmission will be interrupted. However when receiving unit gets killed, the transmission continues to play.

### `conversationDisabled` [A3 2.06]
- `conversationDisabled unit` -> `Boolean` (unit: Object)
A getter for disableConversation.

### `currentChannel` [A3 1.42]
- `currentChannel` -> `Number`
Returns currently selected user chat channel on the UI (selected with <kbd><</kbd> and <kbd>></kbd> in multiplayer). | channel ID number correspondence | | | | | | | | | | | | | |---|---|---|---|---|---|---|---|---|---|---|---|---| | N/A | Global | Side | Command | Group | Vehicle | Direct | Custom1 | .. | Custom10 | Arma 3 v2.22 Custom11 | .. | Custom50 | | -1 | 0 | 1 | 2 | 3 | 4 | 5 | 6 | .. | 15 | 26 | .. | 65 | For Custom Radio, see radioChannelCreate.

### `customChat` [AG EL | A3 0.50]
*Also in: Custom Radio and Chat*
- `unit customChat [customChannelID, message]` -> `Nothing` (unit: Object, customChannelID: Number, message: String)
Sends the chat message to the custom radio channel. The radio channel needs to be created on the server before hand, with radioChannelCreate command. Use clearRadio to clear chat history IMPORTANT: The unit must have an assigned radio item (such as ***"ItemRadio"***) to see or transmit the messages. A radio item must have the property `simulation = "ItemRadio";` in its CfgWeapons config.

### `customRadio` [AG EL | A3 0.50]
*Also in: Sounds, Custom Radio and Chat*
- `unit customRadio [customChannelID, message]` -> `Nothing` (unit: Object, customChannelID: Number, message: String)
Sends the message to the custom radio channel. The message is defined in the description.ext file or radio protocol. IMPORTANT: The unit must have an assigned radio item to the radio inventory slot (such as ***"ItemRadio"***) to see or transmit the messages. A radio item must have the property `simulation = "ItemRadio";` in its CfgWeapons config. NOTE: When transmitting unit gets killed, transmission will be interrupted. However when receiving unit gets killed, the transmission continues to play.

### `directSay` [AG EL | A3 0.50]
*Also in: Sounds*
- `unit directSay radioName` -> `Nothing` (unit: Object, radioName: String)
Sends given audio message to the direct channel. Command operates just like xxxxRadio commands, but the sound is played over direct channel and is independent of fadeSound. The message is defined in CfgRadio in the description.ext file or config radio protocol or a kbAddTopic. The transmission will play only on the PC where command was executed. If you need the transmission to play on all computers, you have to execute it globally (see remoteExec). Use clearRadio to clear chat history NOTE: When transmitting unit gets killed, transmission will be interrupted. However when receiving unit gets killed, the transmission continues to play.

### `disableConversation` [A3 0.50]
- `unitName disableConversation disable` -> `Nothing` (unitName: Object, disable: Boolean)
In theory disables the ability to talk to other people. In actuality, if true is given, the command increases unit's kbTell *IsSpeaking* status by 1, thus stopping unit from having a conversation. If false is given, the command decreases unit's kbTell *IsSpeaking* status by 1. The unit "is speaking" if *IsSpeaking > 0*. IMPORTANT: kbTell *IsSpeaking* is a number that is increased or decreased by 1 internally. Default is 0, but it can be any positive or negative value. disableConversation allows to increase or decrease this number. When executed multiple times this can present an unexpected problem. Use conversationDisabled which returns true if this number > 0, to reset this number to 0 if necessary: `while {!conversationDisabled _unit} do {_unit disableConversation true}; whil...`

### `enableChannel` [EL | A3 1.42]
- `channelID enableChannel enable` -> `Nothing` (channelID: Number, enable: Boolean)
- `channelID enableChannel [chat, VoN, enableMapMarkers, enableMapDrawing]` -> `Nothing` (channelID: Number, chat: Boolean, VoN: Boolean, enableMapMarkers?: Boolean=true, enableMapDrawing?: Boolean=true) [since arma3 1.60]
Enables/disables UI functionality which is responsible for sending text or voice chat to the given chat channel. NOTE: This command: - can override Description.ext or server config's channel setting - cannot disable Global channel for the admin or server host, because Global channel is always available for the admin - does not disable *incoming* text or voice - actively interrupts (since Arma 3 v2.02) the current communication in progress - does not affect chat related scripting commands such as vehicleChat, globalRadio etc. | Channel ID number correspondence | | | | | | | | | | | | | | | | |---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---| | Default Channels | | | | | | Custom Channels | | | | | | | | | | | Global | Side | Command | Group | Vehicle | Direct | CC 1 | CC 2 | CC 3 | CC 4 | CC 5 | CC 6 | CC 7 | CC 8 | CC 9 | CC 10 | | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 | 13 | 14 | 15 |

### `enableRadio` [EL | A3 0.50]
*Also in: Sounds*
- `enableRadio state` -> `Nothing` (state: Boolean)
Enable and disable radio messages to be heard and shown in the left lower corner of the screen - the order-giving unit can still be heard direct-talking when in its vicinity. The AI will still follow orders. This command can be helpful during cutscenes.

### `enableSentences` [EL | A3 0.50]
*Also in: Sounds*
- `enableSentences enable` -> `Nothing` (enable: Boolean)
Enables radio transmissions to be heard and seen on screen. It does not affect KBTell conversations.

### `getPlayerChannel` [AG | A3 1.42]
- `getPlayerChannel player` -> `Number` (player: Object)
Returns channel number for given player, **provided that player is SPEAKING**, otherwise -1. Having mic on is not enough, player has to make a sound. There are several limitations to this command: - It does not work on dedicated server, the return is always -1, only client can detect other client talking. - Prior to Arma 3 v2.01.146856 did not detect when someone talked on direct chat at all anywhere. - The client on which command is executed has to able to receive transmission before the transmission channel can be detected. For example if a player is not in the same group as a speaker and the speaker speaks on Group Channel, the player cannot hear the speaker and therefore cannot detect what channel the speaker is on. In short, this command mimics the speaking icon from the UI. Correspondence between channel and number: | channel ID number correspondence | | | | | | | | | | | | | |---|---|---|---|---|---|---|---|---|---|---|---|---| | N/A | Global | Side | Command | Group | Vehicle | Direct | Custom1 | .. | Custom10 | Arma 3 v2.22 Custom11 | .. | Custom50 | | -1 | 0 | 1 | 2 | 3 | 4 | 5 | 6 | .. | 15 | 26 | .. | 65 |

### `getPlayerVoNVolume` [AG | A3 2.00]
- `getPlayerVoNVolume unit` -> `Number` (unit: Object)
Gets provided player's Voice over Network (VoN) volume.

### `getSubtitleOptions` [A3 1.94]
- `getSubtitleOptions` -> `Array<Boolean>`
Returns subtitles settings.

### `globalChat` [AG EL | A3 0.50]
- `unit globalChat chatText` -> `Nothing` (unit: Object, chatText: String)
Types text to the global radio channel. The text will be visible only on the PC where command was executed. If you need the message to show on all computers, you have to execute it globally (see remoteExec). Use clearRadio to clear chat history

### `globalRadio` [AG EL | A3 0.50]
*Also in: Sounds*
- `unit globalRadio radioName` -> `Nothing` (unit: Object, radioName: String)
Sends the audio message to the global radio channel. The message is defined in CfgRadio in the description.ext file or config radio protocol. The transmission will play only on the PC where command was executed. If you need the transmission to play on all computers, you have to execute it globally (see remoteExec). NOTE: When transmitting unit gets killed, transmission will be interrupted. However when receiving unit gets killed, the transmission continues to play.

### `groupChat` [AG EL | A3 0.50]
- `unit groupChat chatText` -> `Nothing` (unit: Object, chatText: String)
Types text to the group radio channel. The text will be visible only on the PC where command was executed. If you need the message to show on all computers, you have to execute it globally (see remoteExec). Use clearRadio to clear chat history IMPORTANT: The unit must have an assigned radio item (such as ***"ItemRadio"***) to see or transmit the messages. A radio item must have the property `simulation = "ItemRadio";` in its CfgWeapons config.

### `groupRadio` [AG EL | A3 0.50]
*Also in: Sounds*
- `unit groupRadio radioName` -> `Nothing` (unit: Object, radioName: String)
Sends the audio message to the group radio channel. The message is defined in CfgRadio in the description.ext file or config radio protocol. IMPORTANT: The unit must have an assigned radio item (such as ***"ItemRadio"***) to see or transmit the messages. A radio item must have the property `simulation = "ItemRadio";` in its CfgWeapons config. NOTE: When the transmitting unit gets killed, the transmission is interrupted. However when the receiving unit gets killed, the transmission continues to play.

### `radioChannelAdd` [EG | A3 0.50]
*Also in: Custom Radio and Chat*
- `customChannelID radioChannelAdd units` -> `Nothing` (customChannelID: Number, units: Array<Object>)
Add the units to the custom channel.

### `radioChannelCreate` [AG EG SE | A3 0.50]
*Also in: Custom Radio and Chat*
- `radioChannelCreate [color, label, callSign, units, sentenceType]` -> `Number` (color: Color, label: String, callSign: String | Array<String>, units: Array<Object>, sentenceType?: Boolean=true)
Create a custom radio channel with the given color, label, call sign and registered characters. The **custom channel ID** returned can be used to manipulate the created channel later. There are **50** slots (10 slots before Arma 3 v2.22) for custom radio channels which would correspond to channels 6..15 and 26..65 (see getPlayerChannel). The command will find an unused index in this range and create it when found.

### `radioChannelInfo` [A3 2.00]
*Also in: Custom Radio and Chat*
- `radioChannelInfo customChannelID` -> `Array` (customChannelID: Number)
- `radioChannelInfo option` -> `Array<Array>` (option: Boolean) [since arma3 2.22]
Obtains custom radio channel's details. if 'customChannelID' is invalid, the return is either the first custom radio channel (customChannelID < firstCCChannel) or the last (customChannelID > lastCCChannel). 'inUse' true indicates if the channel was made available using radioChannelCreate, false means it can be created.

### `radioChannelRemove` [A3 0.50]
*Also in: Custom Radio and Chat*
- `customChannelID radioChannelRemove units` -> `Nothing` (customChannelID: Number, units: Array<Object>)
Remove the units from the custom radio channel.

### `radioChannelSetCallSign` [AG EG | A3 0.50]
*Also in: Custom Radio and Chat*
- `customChannelID radioChannelSetCallSign callSign` -> `Nothing` (customChannelID: Number, callSign: String | Array)
Set the custom radio chat channel's callsign / VoN callsign.

### `radioChannelSetLabel` [A3 0.50]
*Also in: Custom Radio and Chat*
- `customChannelID radioChannelSetLabel label` -> `Nothing` (customChannelID: Number, label: String)
Set the custom radio channel's label.

### `radioEnabled` [A3 2.06]
- `radioEnabled` -> `Boolean`
A getter for enableRadio.

### `sentencesEnabled` [A3 2.06]
- `sentencesEnabled` -> `Boolean`
A getter for enableSentences.

### `setCurrentChannel` [EL | A3 1.42]
- `setCurrentChannel channelID` -> `Boolean` (channelID: Number)
Sets given channel as current chat channel. Scripted way of selecting desired channel on the UI. The given channel may be disabled (see enableChannel), this is why this command returns boolean, true on success or false on failure. | channel ID number correspondence | | | | | | | | | | | | | |---|---|---|---|---|---|---|---|---|---|---|---|---| | N/A | Global | Side | Command | Group | Vehicle | Direct | Custom1 | .. | Custom10 | Arma 3 v2.22 Custom11 | .. | Custom50 | | -1 | 0 | 1 | 2 | 3 | 4 | 5 | 6 | .. | 15 | 26 | .. | 65 |

### `setPlayerVoNVolume` [AG EL | A3 2.00]
- `unit setPlayerVoNVolume volume` -> `Nothing` (unit: Object, volume: Number)
Sets provided player's Voice over Network (VoN) volume.

### `showChat` [EL | A3 0.50]
- `showChat bool` -> `Nothing` (bool: Boolean)
Shows/hides the whole chat window.

### `shownChat` [A3 1.36]
- `shownChat` -> `Boolean`
Returns true if chat window is enabled. Chat window can be disabled with showChat command.

### `shownSubtitles` [A3 2.06]
- `shownSubtitles` -> `Boolean`
A getter for showSubtitles.

### `showSubtitles` [EL | A3 0.50]
- `showSubtitles enable` -> `Boolean` (enable: Boolean)
Enables / disables showing of subtitles in a chat. Only scripted/engine chatter is affected, player manual chat is unaffected. Returns the previous state.

### `sideChat` [AG EL | A3 0.50]
- `unit sideChat chatText` -> `Nothing` (unit: Object, chatText: String)
- `[side, identity] sideChat chatText` -> `Nothing` (side: Side, identity: String, chatText: String)
Types text to the side radio channel by the specified unit. Use clearRadio to clear chat history IMPORTANT: The unit must have an assigned radio item (such as ***"ItemRadio"***) to see or transmit the messages. A radio item must have the property `simulation = "ItemRadio";` in its CfgWeapons config.

### `sideRadio` [AG EL | A3 0.50]
*Also in: Sounds*
- `unit sideRadio radioName` -> `Nothing` (unit: Object, radioName: String)
- `[side, identity] sideRadio radioName` -> `Nothing` (side: Side, identity: String, radioName: String)
Sends the audio message to the side radio channel. The message is defined in CfgRadio in the description.ext file or config radio protocol. The transmission will play only on the PC where command was executed. If you need the transmission to play on all computers, you have to execute it globally (see remoteExec). IMPORTANT: The unit must have an assigned radio item (such as ***"ItemRadio"***) to see or transmit the messages. A radio item must have the property `simulation = "ItemRadio";` in its CfgWeapons config. NOTE: When transmitting unit gets killed, transmission will be interrupted. However when receiving unit gets killed, the transmission continues to play.

### `systemChat` [EL | A3 0.50]
- `systemChat text` -> `Nothing` (text: String)
Types text to the system radio channel. The text will be visible only on the PC where command was executed. If you need the message to show on all computers, you have to execute it globally (see remoteExec). Use clearRadio to clear chat history

### `vehicleChat` [AG EL | A3 0.50]
- `vehicle vehicleChat chatText` -> `Nothing` (vehicle: Object, chatText: String)
Types text to the vehicle radio channel. The text will be visible only on the PC where command was executed. If you need the message to show on all computers, you have to execute it globally, see remoteExec. Use clearRadio to clear chat history NOTE: - Object parameter must be a vehicle, not a player - If you are in a crew seat (i.e. driver, gunner or commander), then it will include that role in the chat name output (Eg: Driver (you_name): "Message")

### `vehicleRadio` [AG EL | A3 0.50]
*Also in: Sounds*
- `unit vehicleRadio radioName` -> `Nothing` (unit: Object, radioName: String)
Sends the audio message to the vehicle radio channel. The message is defined in CfgRadio in the description.ext file or config radio protocol. The transmission will play only on the PC where command was executed. If you need the transmission to play on all computers, you have to execute it globally (see remoteExec). NOTE: When transmitting unit gets killed, transmission will be interrupted. However when receiving unit gets killed, the transmission continues to play.

**Also in this group:** `shownRadio` *(see Interaction)*, `showRadio` *(see Interaction)*


## Remote Control

### `allUnitsUAV` [A3 0.76]
*Also in: Object Detection*
- `allUnitsUAV` -> `Array<Object>`
Return a list of all UAV vehicles.

### `connectTerminalToUAV` [AG EG | A3 0.76]
- `person connectTerminalToUAV uav` -> `Boolean` (person: Object, uav: Object)
Connect person with UAV terminal to UAV unit. UAV Terminal item needs to be assigned to GPS slot. In MP the connection is handled locally, therefore it is possible for multiple MP clients to connect to the same UAV. However, each UAV can only have one connection to a terminal per MP client, so if UAV is already connected to another terminal on the same MP client, this new connection will fail.

### `disableUAVConnectability` [EL | A3 1.24]
- `object disableUAVConnectability [uav, checkAllItems]` -> `Nothing` (object: Object, uav: Object, checkAllItems: Boolean)
Disables unit's AV terminal(s) connecting to UAV.

### `enableUAVConnectability` [EL | A3 1.24]
- `object enableUAVConnectability [uav, checkAllItems]` -> `Nothing` (object: Object, uav: Object, checkAllItems: Boolean)
Enables unit's AV terminal(s) connecting to UAV.

### `getConnectedUAV` [AL | A3 0.76]
- `getConnectedUAV person` -> `Object` (person: Object)
Returns UAV/UGV vehicle if person has connection to some UAV. To return the AI unit which player controls, see getConnectedUAVUnit.

### `getConnectedUAVUnit` [AL | A3 2.08]
- `getConnectedUAVUnit person` -> `Object` (person: Object)
Returns UAV/UGV AI unit, which player is controlling. To return UAV vehicle, see getConnectedUAV

### `isAutonomous` [AG | A3 1.16]
- `isAutonomous uav` -> `Boolean` (uav: Object)
Returns whether the UAV is in autonomous mode or not.

### `isRemoteControlling` [AL | A3 2.14]
- `isRemoteControlling person` -> `Boolean` (person: Object)
Returns true if the given player is remote-controlling a unit. IMPORTANT: See also Remote Control Tutorial.

### `isUAVConnectable` [A3 1.24]
- `object isUAVConnectable [uav, checkAllItems]` -> `Boolean` (object: Object, uav: Object | Array, checkAllItems: Boolean)
Returns true if UAV is connectable by AV terminal(s).

### `isUAVConnected` [AG EL | A3 0.76]
- `isUAVConnected uav` -> `Boolean` (uav: Object)
Returns true if UAV is connected to some terminal. Terminal connection is handled locally, therefore the result of this command will be returned only for the client on which this command is executed.

### `remoteControl` [AL EG | A3 0.50]
- `who remoteControl whom` -> `Nothing` (who: Object, whom: Object)
Switches on remote control of the unit. The command was Global argument prior to Arma 3 v2.14). For more info see Remote Control Tutorial. If the drone is remote it will get transferred to the player's PC. NOTE: See also remoteControlled, isRemoteControlling, and Example 4 for a getter workaround for earlier game versions. WARNING: Always use switchCamera first (when needed) before using remoteControl as doing it after may lead to unpredictable results.

### `remoteControlled` [AL | A3 2.14]
- `remoteControlled unitOrPlayer` -> `Object` (unitOrPlayer: Object)
Returns the player controlling the given unit if the argument is the unit, or the unit controlled by the player if the argument is the player. IMPORTANT: See also Remote Control Tutorial.

### `setAutonomous` [AG EL | A3 1.16]
- `uav setAutonomous bool` -> `Boolean` (uav: Object, bool: Boolean)
Sets UAV autonomous mode.

### `shownUAVFeed` [A3 1.16]
*Also in: Custom Panels*
- `shownUAVFeed` -> `Boolean`
Returns true if video feed transmitted from UAV is shown. A getter for showUAVFeed.

### `showUAVFeed` [A3 1.16]
*Also in: Custom Panels*
- `showUAVFeed show` -> `Boolean` (show: Boolean)
Shows/hides video feed transmitted from UAV in its custom info panel.

### `UAVControl` [AG | A3 1.00]
- `UAVControl uav` -> `Array` (uav: Object)
- `UAVControl [uav, option]` -> `Array<Object>` (uav: Object, option: String) [since arma3 2.22]
Returns array with current operator of UAV and his vehicle role in UAV. If nobody is controlling the UAV, the command tries to find if player has terminal connected to this UAV. If nobody is connected, objNull is used as returned operator (see Example 2). The possible outputs are: - [objNull, ""] - nobody is controlling UAV but there maybe an abandoned terminal connected to the UAV, which will auto-disconnect when a new connection to the UAV is made - [somePlayer1, "DRIVER"] - some player (could be remote) is a pilot, the gunner seat is empty - [somePlayer2, "GUNNER"] - some player (could be remote) is a gunner, the pilot seat is empty - [somePlayer1, "DRIVER", somePlayer2, "GUNNER"] - some players (could be remote) control both the pilot and the gunner seats - [player, ""] - local player has terminal connected to this UAV The UAV terminals are local to the players so only local terminal connections are returned. NOTE: This command works only for vehicles, to get a unit remote-controlling a unit, see remoteControlled and remoteControl - Example 4. While main syntax can only return remote players when they are controlling either pilot or gunner, the alternative syntax can also return all remote players connected with terminals to given UAV.

### `unitIsUAV` [A3 1.64]
- `unitIsUAV object` -> `Boolean` (object: Object)
Returns whether or not the given transport object is a drone (UAV, UGV), regardless of if it has a crew or if it is empty, corresponding to the `isUAV` transport parameter. Arma 3 v2.14 The command can be used to check if the provided unit is a UAV unit.

**Also in this group:** `cameraOn` *(see Camera Control)*, `enableUAVWaypoints` *(see Waypoints)*, `focusOn` *(see Camera Control)*, `waypointsEnabledUAV` *(see Waypoints)*


## Render Time Scope

**Also in this group:** `getAimDirectionAndUp` *(see Object Manipulation)*, `getDirVisual` *(see Object Manipulation)*, `getPosASLVisual` *(see Object Manipulation)*, `getPosATLVisual` *(see Object Manipulation)*, `getPosVisual` *(see Object Manipulation)*, `getPosWorldVisual` *(see Object Manipulation)*, `modelToWorldVisual` *(see Object Manipulation)*, `modelToWorldVisualWorld` *(see Object Manipulation)*, `selectionPosition` *(see Object Manipulation)*, `unitAimPositionVisual` *(see Object Manipulation)*, `vectorDirVisual` *(see Math - Vectors)*, `vectorModelToWorldVisual` *(see Math - Vectors)*, `vectorSideVisual` *(see Math - Vectors)*, `vectorUpVisual` *(see Math - Vectors)*, `vectorWorldToModelVisual` *(see Math - Vectors)*, `visiblePosition` *(see Positions)*, `visiblePositionASL` *(see Positions)*, `worldToModelVisual` *(see Positions)*


## Roads and Airports

### `allAirports` [A3 1.76]
- `allAirports` -> `Array`
Returns all map airports, both static and dynamic.

### `assignToAirport` [A3 0.50]
- `plane assignToAirport id` -> `Nothing` (plane: Object, id: Number)
- `plane assignToAirport target` -> `Nothing` (plane: Object, target: Object) [since arma3 1.68]
Assigns a plane to an airport ID or object.

### `getRoadInfo` [A3 2.00]
- `getRoadInfo road` -> `Array` (road: Object)
Returns road piece information. NOTE: - Bridges are special case. Only large bridges are part of Road Net. Small pedestrian bridges are not recognized as roads. Bridge "mapType" is `"ROAD"` so the best way to detect bridges is to check "isBridge" value. Bridges are not part of new roads and don't have the same info as other new roads, so only "mapType", "texture" (maybe "textureEnd"), "begPos", "endPos" and "isBridge" are updated. - Pedestrian roads "mapType" is usually `"TRAIL"`. They are part of Road Net but excluded from path finding. Use roadsConnectedTo with alternative flag to find the connections between pedestrian roads.

### `isOnRoad` [AG | A3 0.50]
- `isOnRoad position` -> `Boolean` (position: Object | PositionAGL | Position2D)
Checks if given position is inside road segment. Same as roadAt, only return is boolean instead of road object.

### `nearRoads` [A3 0.50]
*Also in: Object Detection*
- `pos nearRoads radius` -> `Array<Object>` (pos: Object | PositionAGL | Position2D, radius: Number)
Find the road segments within the circle of given radius.

### `roadAt` [AG | A3 1.58]
- `roadAt position` -> `Object` (position: Object | PositionAGL | Position2D)
Returns a road segment containing given position, objNull otherwise. Same as isOnRoad only returns the actual road object instead of boolean.

### `roadsConnectedTo` [A3 0.50]
- `roadsConnectedTo roadSegment` -> `Array<Object>` (roadSegment: Object)
- `roadsConnectedTo [roadSegment, extended]` -> `Array<Object>` (roadSegment: Object, extended?: Boolean=false) [since arma3 2.00]
Find the road segments connected to the given road segment. IMPORTANT: - Pedestrian roads such as `"TRAIL"`s are missing connection information by design, therefore the primary syntax will return empty array for those - use the alternative syntax to return pedestrian roads. - Road connection is not bidirectional; e.g road segment Y can be connected to road segment Z, but road segment Z can lack a connection with road segment Y.

### `setAirportSide` [A3 0.50]
*Also in: Sides*
- `id setAirportSide side` -> `Nothing` (id: Number, side: Side)
- `target setAirportSide side` -> `Nothing` (target: Object, side: Side) [since arma3 1.68]
Set owning side of the airport. ID is the number to identify which airport on the island you want to check.

**Also in this group:** `airportSide` *(see Sides)*, `landAt` *(see Unit Control)*


## Ropes and Sling Loading

### `canSlingLoad` [A3 1.34]
- `heli canSlingLoad cargo` -> `Boolean` (heli: Object, cargo: Object)
- `typeOfHeli canSlingLoad typeOfCargo` -> `Boolean` (typeOfHeli: String, typeOfCargo: String) [since arma3 2.12]
Returns true if setSlingLoad is possible.

### `enableRopeAttach` [AL EG | A3 1.34]
- `entity enableRopeAttach enable` -> `Nothing` (entity: Object, enable: Boolean)
Enables or disables the ability to be attached to a rope end for the given entity.

### `getSlingLoad` [A3 1.34]
- `getSlingLoad vehicle` -> `Object` (vehicle: Object)
Return object which is sling loaded by vehicle

### `ropeAttachedObjects` [A3 1.34]
- `ropeAttachedObjects ropesOwner` -> `Array<Object>` (ropesOwner: Object)
Returns an array of all entities that are attached to the transport with ropes. This command is the opposite of ropeAttachedTo.

### `ropeAttachedTo` [A3 1.34]
- `ropeAttachedTo cargo` -> `Object` (cargo: Object)
Returns the owner of the first rope - the transport to which other entities are attached with ropes. This command is the opposite of ropeAttachedObjects. To return all owners see ropesAttachedTo.

### `ropeAttachEnabled` [A3 1.34]
- `ropeAttachEnabled entity` -> `Boolean` (entity: Object)
Returns true if entity can be attached to a rope end.

### `ropeAttachTo` [A3 1.34]
- `[entity, toPoint, ropeEndDownVector] ropeAttachTo rope` -> `Nothing` (entity: Object, toPoint?: String | Array, ropeEndDownVector?: String | Array=[0,0,-1], rope: Object)
- `entity ropeAttachTo rope` -> `Nothing` (entity: Object, rope: Object) [since arma3 2.10]
Attaches entity to the rope end with optional offset. For detach operation use ropeDetach.

### `ropeCreate` [EG | A3 1.34]
- `ropeCreate [fromObject, fromPoint, toObject, toPoint, length, ropeStart, ropeEnd, ropeType, nSegments]` -> `Object` (fromObject: Object, fromPoint: String | PositionRelative, toObject: Object, toPoint: String | PositionRelative, length?: Number=-1, ropeStart?: Array=["", [0,0,-1]], ropeEnd?: Array=["", [0,0,-1]], ropeType?: String="Rope", nSegments?: Number=-1)
- `ropeCreate [fromObject, fromPoint, length, ropeStart, ropeEnd, ropeType, nSegments]` -> `Object` (fromObject: Object, fromPoint: String | PositionRelative, length: Number, ropeStart?: Array=["", [0,0,-1]], ropeEnd?: Array=["", [0,0,-1]], ropeType?: String="Rope", nSegments?: Number=-1)
Creates a PhysX rope with given params. Since Arma 3 v2.14 the optional arguments can be skipped by setting them to nil. NOTE: - *fromObject* has to be transport vehicle, alive with rope attachment enabled, *toObject* has to be an entity, alive with rope attachment enabled. - `ropeEndType` is defined in config under `"CfgNonAIVehicles" >> "RopeEnd"`; see Arma 3: Ropes. Currently this is a hook that will be created on the end of the rope, and `ropeEndDownVector` is its orientation, [0,0,-1] for example. The `"RopeEnd"` is only shown when the rope is created object to object, it does not show on the open ended rope for some reason. There is currently no `"RopeStart"`. - The rope creation is limited to 63 segments.

### `ropeCut` [A3 1.34]
- `ropeCut [rope, length]` -> `Nothing` (rope: Object, length: Number)
Cuts the given rope to the specified length. If some entity was attached to the end of the rope, it will be detached. The rope remains attached to its parent transport and if the length is set to 0 or even negative does not get destroyed. Use ropeDestroy to remove it completely. NOTE: The rope could only be shortened. If the cut length is greater than current rope length, nothing happens

### `ropeDestroy` [A3 1.34]
- `ropeDestroy rope` -> `Nothing` (rope: Object)
Destroys the given rope. If the rope is attached to a vehicle, it will be detached and then destroyed.

### `ropeDetach` [A3 1.34]
- `attachedObject ropeDetach rope` -> `Nothing` (attachedObject: Object, rope: Object)
Detaches attached object from rope (i.e. detaches rope end from attached to it entity). See ropeAttachTo for attach operation.

### `ropeEndPosition` [A3 1.34]
- `ropeEndPosition rope` -> `Array` (rope: Object)
Returns start and end positions for the given rope. If command fails, empty array `[]` is returned.

### `ropeLength` [A3 1.34]
- `ropeLength rope` -> `Number` (rope: Object)
Return rope length in meters (set by ropeCreate, ropeCut, ropeUnwind). NOTE: Returned rope length will remain the same, even if the rope is stretched.

### `ropes` [A3 1.34]
- `ropes ropesOwner` -> `Array<Object>` (ropesOwner: Object)
Returns all ropes attached to a ropes owner transport vehicle.

### `ropesAttachedTo` [A3 2.10]
- `ropesAttachedTo cargo` -> `Array<Object>` (cargo: Object)
Returns the owners of all ropes attached to the cargo - the transports to which other entities are attached with ropes.

### `ropeSegments` [A3 2.04]
- `ropeSegments rope` -> `Array<Object>` (rope: Object)
Returns provided rope's segments. Arma 3 v2.12 use objectParent to return the rope parent from a rope segment.

### `ropeUnwind` [AL EG | A3 1.34]
- `ropeUnwind [rope, speed, length, relative]` -> `Nothing` (rope: Object, speed: Number, length: Number, relative?: Boolean)
Increases or decreases the rope length by the given amount. Use relative parameter for changing rope length +/- from current length. NOTE: Rope length can be in range 0.5..100 metres.

### `ropeUnwound` [A3 1.34]
- `ropeUnwound rope` -> `Boolean` (rope: Object)
Returns false if rope length changing animation is in progress. Returns true if animation is done.

### `setSlingLoad` [A3 1.34]
- `heli setSlingLoad cargo` -> `Boolean` (heli: Object, cargo: Object)
Creates a sling loading from a helicopter to an entity if possible. To unload cargo, pass objNull as second param. NOTE: FROM object has to be a helicoper, alive with rope attachment enabled, TO object has to be an entity, alive with rope attachment enabled.

### `slingLoadAssistantShown` [A3 1.34]
- `slingLoadAssistantShown` -> `Boolean`
Returns true if Sling Load Assistant is open.

**Also in this group:** `getTowParent` *(see PhysX)*, `setTowParent` *(see PhysX)*


## RTD

### `addForceGeneratorRTD` [A3 1.34]
- `addForceGeneratorRTD parameters` -> `Number` (parameters: Array)
Adds force generator to world. NOTE: **Advanced Helicopter Flight Model:** For this command to have any effect, the Advanced Flight Model (AFM) has to be enabled. AFM status can be checked with difficultyEnabledRTD.

### `airDensityCurveRTD` [A3 1.34]
- `airDensityCurveRTD` -> `Array<Array>`
Returns array with air density data. NOTE: **Advanced Helicopter Flight Model:** For this command to have any effect, the Advanced Flight Model (AFM) has to be enabled. AFM status can be checked with difficultyEnabledRTD.

### `airDensityRTD` [A3 1.34]
- `airDensityRTD altitude` -> `Number` (altitude: Number)
Returns air density in given altitude. NOTE: **Advanced Helicopter Flight Model:** For this command to have any effect, the Advanced Flight Model (AFM) has to be enabled. AFM status can be checked with difficultyEnabledRTD.

### `clearForcesRTD` [A3 1.34]
- `clearForcesRTD` -> `Nothing`
Removes all force generators from world. NOTE: **Advanced Helicopter Flight Model:** For this command to have any effect, the Advanced Flight Model (AFM) has to be enabled. AFM status can be checked with difficultyEnabledRTD.

### `collectiveRTD` [A3 1.34]
- `collectiveRTD helicopterRTD` -> `Number` (helicopterRTD: Object)
Returns the current position of a helicopter's collective pitch control. - 0: fully lowered - 1: fully raised NOTE: **Advanced Helicopter Flight Model:** For this command to have any effect, the Advanced Flight Model (AFM) has to be enabled. AFM status can be checked with difficultyEnabledRTD.

### `difficultyEnabledRTD` [A3 1.34]
*Also in: Difficulty*
- `difficultyEnabledRTD` -> `Boolean`
Returns true if Advanced Flight Model is enabled. Forcing of rotorlib simulation could be done with mission param forceRotorLibSimulation.

### `enableAutoStartUpRTD` [A3 1.34]
- `helicopterRTD enableAutoStartUpRTD enable` -> `Nothing` (helicopterRTD: Object, enable: Boolean)
Toggle availability of the automated helicopter start-up and shutdown sequences. NOTE: **Advanced Helicopter Flight Model:** For this command to have any effect, the Advanced Flight Model (AFM) has to be enabled. AFM status can be checked with difficultyEnabledRTD.

### `enableAutoTrimRTD` [A3 1.34]
- `helicopterRTD enableAutoTrimRTD enable` -> `Boolean` (helicopterRTD: Object, enable: Boolean)
Toggle auto-trim for RTD helicopters. NOTE: **Advanced Helicopter Flight Model:** For this command to have any effect, the Advanced Flight Model (AFM) has to be enabled. AFM status can be checked with difficultyEnabledRTD.

### `enableStressDamage` [AL EL | A3 1.34]
- `enableStressDamage state` -> `Nothing` (state: Boolean)
Toggles stress damage in Advanced Flight Model, which otherwise could be manually toggles in game setting: `Options > Game > Helicopter Flight Model > Advanced > Stress Damage`. NOTE: **Advanced Helicopter Flight Model:** For this command to have any effect, the Advanced Flight Model (AFM) has to be enabled. AFM status can be checked with difficultyEnabledRTD.

### `enginesIsOnRTD` [A3 1.34]
- `enginesIsOnRTD RTD_helicopter` -> `Array<Boolean>` (RTD_helicopter: Object)
Returns which engines are producing some work. NOTE: **Advanced Helicopter Flight Model:** For this command to have any effect, the Advanced Flight Model (AFM) has to be enabled. AFM status can be checked with difficultyEnabledRTD.

### `enginesPowerRTD` [A3 1.34]
- `enginesPowerRTD RTD_helicopter` -> `Array<Number>` (RTD_helicopter: Object)
Returns power produced by engines in Watts. NOTE: **Advanced Helicopter Flight Model:** For this command to have any effect, the Advanced Flight Model (AFM) has to be enabled. AFM status can be checked with difficultyEnabledRTD.

### `enginesRpmRTD` [A3 1.34]
- `enginesRpmRTD RTD_helicopter` -> `Array<Number>` (RTD_helicopter: Object)
Returns all engines RPM. NOTE: **Advanced Helicopter Flight Model:** For this command to have any effect, the Advanced Flight Model (AFM) has to be enabled. AFM status can be checked with difficultyEnabledRTD.

### `enginesTorqueRTD` [A3 1.34]
- `enginesTorqueRTD RTD_helicopter` -> `Array<Number>` (RTD_helicopter: Object)
Torque produced by engines in **N·m** (Newton × meter). NOTE: **Advanced Helicopter Flight Model:** For this command to have any effect, the Advanced Flight Model (AFM) has to be enabled. AFM status can be checked with difficultyEnabledRTD.

### `forceAtPositionRTD` [A3 1.34]
- `forceAtPositionRTD position` -> `Array` (position: Array)
Adds force generator to world. NOTE: **Advanced Helicopter Flight Model:** For this command to have any effect, the Advanced Flight Model (AFM) has to be enabled. AFM status can be checked with difficultyEnabledRTD.

### `forceGeneratorRTD` [A3 1.34]
- `forceGeneratorRTD index` -> `Array` (index: Number)
Adds force generator to world. NOTE: **Advanced Helicopter Flight Model:** For this command to have any effect, the Advanced Flight Model (AFM) has to be enabled. AFM status can be checked with difficultyEnabledRTD.

### `getEngineTargetRPMRTD` [A3 1.34]
- `getEngineTargetRPMRTD helicopter` -> `Array<Number>` (helicopter: Object)
Returns RPM of all engines. NOTE: **Advanced Helicopter Flight Model:** For this command to have any effect, the Advanced Flight Model (AFM) has to be enabled. AFM status can be checked with difficultyEnabledRTD.

### `getRotorBrakeRTD` [A3 1.34]
- `getRotorBrakeRTD helicopter` -> `Number` (helicopter: Object)
Returns the state of the rotor brake. NOTE: **Advanced Helicopter Flight Model:** For this command to have any effect, the Advanced Flight Model (AFM) has to be enabled. AFM status can be checked with difficultyEnabledRTD.

### `getTrimOffsetRTD` [A3 1.34]
- `getTrimOffsetRTD RTD_helicopter` -> `Array` (RTD_helicopter: Object)
Returns controls trim offset. NOTE: **Advanced Helicopter Flight Model:** For this command to have any effect, the Advanced Flight Model (AFM) has to be enabled. AFM status can be checked with difficultyEnabledRTD.

### `getWingsOrientationRTD` [A3 1.34]
- `getWingsOrientationRTD RTD_helicopter` -> `Number` (RTD_helicopter: Object)
Returns orientation of horizontal stabilizers. NOTE: **Advanced Helicopter Flight Model:** For this command to have any effect, the Advanced Flight Model (AFM) has to be enabled. AFM status can be checked with difficultyEnabledRTD.

### `getWingsPositionRTD` [A3 1.34]
- `getWingsPositionRTD RTD_helicopter` -> `Number` (RTD_helicopter: Object)
Returns position of stabilizers. NOTE: **Advanced Helicopter Flight Model:** For this command to have any effect, the Advanced Flight Model (AFM) has to be enabled. AFM status can be checked with difficultyEnabledRTD.

### `isAutoStartUpEnabledRTD` [A3 1.34]
- `isAutoStartUpEnabledRTD helicopter` -> `Boolean` (helicopter: Object)
Returns state of automatic start up action. NOTE: **Advanced Helicopter Flight Model:** For this command to have any effect, the Advanced Flight Model (AFM) has to be enabled. AFM status can be checked with difficultyEnabledRTD.

### `isAutoTrimOnRTD` [A3 1.34]
- `isAutoTrimOnRTD helicopter` -> `Boolean` (helicopter: Object)
Returns state of auto trim functionality. NOTE: **Advanced Helicopter Flight Model:** For this command to have any effect, the Advanced Flight Model (AFM) has to be enabled. AFM status can be checked with difficultyEnabledRTD.

### `isObjectRTD` [A3 1.34]
- `isObjectRTD helicopter` -> `Boolean` (helicopter: Object)
Returns true if RTD model is loaded. NOTE: **Advanced Helicopter Flight Model:** For this command to have any effect, the Advanced Flight Model (AFM) has to be enabled. AFM status can be checked with difficultyEnabledRTD.

### `isStressDamageEnabled` [AL EL | A3 1.34]
- `isStressDamageEnabled` -> `Boolean`
Returns true if stress damage is enabled in the game settings. A getter for enableStressDamage. NOTE: **Advanced Helicopter Flight Model:** For this command to have any effect, the Advanced Flight Model (AFM) has to be enabled. AFM status can be checked with difficultyEnabledRTD.

### `numberOfEnginesRTD` [A3 1.34]
- `numberOfEnginesRTD helicopterRTD` -> `Number` (helicopterRTD: Object)
Returns the number of engines a helicopter has. NOTE: **Advanced Helicopter Flight Model:** For this command to have any effect, the Advanced Flight Model (AFM) has to be enabled. AFM status can be checked with difficultyEnabledRTD.

### `rotorsForcesRTD` [A3 1.34]
- `rotorsForcesRTD helicopter` -> `Array<Array<Number>>` (helicopter: Object)
Returns force produced by rotors. NOTE: **Advanced Helicopter Flight Model:** For this command to have any effect, the Advanced Flight Model (AFM) has to be enabled. AFM status can be checked with difficultyEnabledRTD.

### `rotorsRpmRTD` [A3 1.34]
- `rotorsRpmRTD RTD_helicopter` -> `Array<Number>` (RTD_helicopter: Object)
Returns rotors RPM. NOTE: **Advanced Helicopter Flight Model:** For this command to have any effect, the Advanced Flight Model (AFM) has to be enabled. AFM status can be checked with difficultyEnabledRTD.

### `setActualCollectiveRTD` [A3 1.34]
- `helicopterRTD setActualCollectiveRTD value` -> `Nothing` (helicopterRTD: Object, value: Number)
Sets the collective pitch control to a specific position, regardless of input devices (until those are changed). - 0: collective fully down - ~0.7: approximate stable hover position - 1: collective fully up NOTE: **Advanced Helicopter Flight Model:** For this command to have any effect, the Advanced Flight Model (AFM) has to be enabled. AFM status can be checked with difficultyEnabledRTD.

### `setBrakesRTD` [A3 1.34]
- `helicopterRTD setBrakesRTD [value, wheelIndex]` -> `Nothing` (helicopterRTD: Object, value: Number, wheelIndex: Number)
Enable landing gear wheel brakes for a helicopter. - value 0: brakes off - value 1: brakes on - index 1: left wheels - index 2: right wheels - index 3: both sides NOTE: **Advanced Helicopter Flight Model:** For this command to have any effect, the Advanced Flight Model (AFM) has to be enabled. AFM status can be checked with difficultyEnabledRTD. NOTE: This command is implemented, but not fully supported.

### `setCustomWeightRTD` [A3 1.34]
- `helicopterRTD setCustomWeightRTD weight` -> `Nothing` (helicopterRTD: Object, weight: Number)
Add virtual custom weight to a helicopter's center of gravity. This can be used to simulate added internal payload for specific scenarios, and affects the flight model. NOTE: **Advanced Helicopter Flight Model:** For this command to have any effect, the Advanced Flight Model (AFM) has to be enabled. AFM status can be checked with difficultyEnabledRTD.

### `setEngineRpmRTD` [A3 1.34]
- `helicopter setEngineRpmRTD [rpm, engineIndex]` -> `Nothing` (helicopter: Object, rpm: Number, engineIndex: Number)
Sets the RPM of given engines. NOTE: **Advanced Helicopter Flight Model:** For this command to have any effect, the Advanced Flight Model (AFM) has to be enabled. AFM status can be checked with difficultyEnabledRTD.

### `setForceGeneratorRTD` [A3 1.34]
- `value setForceGeneratorRTD arr` -> `Nothing` (value: Number, arr: Array)
NOTE: **Advanced Helicopter Flight Model:** For this command to have any effect, the Advanced Flight Model (AFM) has to be enabled. AFM status can be checked with difficultyEnabledRTD.

### `setRotorBrakeRTD` [A3 1.34]
- `helicopterRTD setRotorBrakeRTD enable` -> `Nothing` (helicopterRTD: Object, enable: Number)
Toggles a helicopter's rotor brake. NOTE: **Advanced Helicopter Flight Model:** For this command to have any effect, the Advanced Flight Model (AFM) has to be enabled. AFM status can be checked with difficultyEnabledRTD.

### `setWantedRPMRTD` [A3 1.34]
- `helicopterRTD setWantedRPMRTD [value, time, engineIndex]` -> `Nothing` (helicopterRTD: Object, value: Number, time: Number, engineIndex: Number)
Tell the helicopter engine RPMs to reach the given value within a period of time. The simulation will try to reach the RPMs, but it does not guarantee it will reach the precise value! - engine index 0: engine #1 - engine index 1: engine #2 - engine index 2: engine #3 - engine index -1: all engines NOTE: **Advanced Helicopter Flight Model:** For this command to have any effect, the Advanced Flight Model (AFM) has to be enabled. AFM status can be checked with difficultyEnabledRTD.

### `setWingForceScaleRTD` [A3 1.34]
- `helicopterRTD setWingForceScaleRTD [leftHorizontal, rightHorizontal, vertical]` -> `Nothing` (helicopterRTD: Object, leftHorizontal: Number, rightHorizontal: Number, vertical: Number)
Set effectivity of wings. NOTE: **Advanced Helicopter Flight Model:** For this command to have any effect, the Advanced Flight Model (AFM) has to be enabled. AFM status can be checked with difficultyEnabledRTD.

### `stopEngineRTD` [A3 1.34]
- `stopEngineRTD heli` -> `Nothing` (heli: Object)
Instant engines stop. NOTE: **Advanced Helicopter Flight Model:** For this command to have any effect, the Advanced Flight Model (AFM) has to be enabled. AFM status can be checked with difficultyEnabledRTD.

### `weightRTD` [A3 1.34]
- `weightRTD helicopter` -> `Array` (helicopter: Object)
NOTE: **Advanced Helicopter Flight Model:** For this command to have any effect, the Advanced Flight Model (AFM) has to be enabled. AFM status can be checked with difficultyEnabledRTD. Returns weight of RTD helicopter.

### `windRTD` [A3 1.34]
- `windRTD` -> `Array`
Returns wind strength and direction. NOTE: **Advanced Helicopter Flight Model:** For this command to have any effect, the Advanced Flight Model (AFM) has to be enabled. AFM status can be checked with difficultyEnabledRTD.

### `wingsForcesRTD` [A3 1.34]
- `wingsForcesRTD RTD_helicopter` -> `Array` (RTD_helicopter: Object)
NOTE: **Advanced Helicopter Flight Model:** For this command to have any effect, the Advanced Flight Model (AFM) has to be enabled. AFM status can be checked with difficultyEnabledRTD. Returns force produced by wings.


## Sensors

### `confirmSensorTarget` [A3 1.70]
- `vehicle confirmSensorTarget [side, isConfirmed]` -> `Nothing` (vehicle: Object, side: Side, isConfirmed: Boolean)
Sets for which Side the entity becomes a "confirmed hostile" target - a target that becomes highlighted red on the sensors display.

### `enableVehicleSensor` [AG EL | A3 1.72]
- `vehicle enableVehicleSensor [componentName, enabled]` -> `Nothing` (vehicle: Object, componentName: String, enabled: Boolean)
Enable/disable given sensor

### `getRemoteSensorsDisabled` [A3 1.52]
- `getRemoteSensorsDisabled` -> `Boolean`
Get status of disabled raycasts for remote entities. See disableRemoteSensors for detailed description.

### `getSensorTargets` [AL | A3 2.06]
- `getSensorTargets vehicle` -> `Array<Array>` (vehicle: Object)
Returns vehicle sensors' potential targets.

### `getSensorThreats` [AL | A3 2.06]
- `getSensorThreats vehicle` -> `Array<Array>` (vehicle: Object)
Returns vehicle sensors' threats.

### `isSensorTargetConfirmed` [A3 1.72]
- `unit isSensorTargetConfirmed side` -> `Boolean` (unit: Object, side: Side)
Returns if given unit is confirmed target for given side.

### `isVehicleRadarOn` [A3 1.72]
- `isVehicleRadarOn vehicle` -> `Boolean` (vehicle: Object)
Returns true if vehicle has active sensors on.

### `isVehicleSensorEnabled` [A3 1.72]
- `vehicle isVehicleSensorEnabled componentName` -> `Array` (vehicle: Object, componentName: String)
Returns class name (to identify list based on component name) and info if given sensor is enabled.

### `listRemoteTargets` [A3 1.72]
- `listRemoteTargets side` -> `Array<Array>` (side: Side)
Return list of datalink targets and time for which they will be/were known.

### `listVehicleSensors` [A3 1.72]
- `listVehicleSensors vehicle` -> `Array<Array<String>>` (vehicle: Object)
Returns an array of the sensors in the given vehicle's config (configFile >> "CfgVehicles" >> *vehicle* >> "Components" >> "SensorsManagerComponent" >> "Components").

### `reportRemoteTarget` [AL | A3 1.70]
- `side reportRemoteTarget [target, time]` -> `Nothing` (side: Side, target: Object, time: Number)
Shares the target vehicle via datalink to the Side center for a given time.

### `setTargetSize` [AG EL | A3 2.22]
- `vehicle setTargetSize [visualTargetSize, irTargetSize, radarTargetSize]` -> `Array` (vehicle: Object, visualTargetSize: Number, irTargetSize: Number, radarTargetSize: Number)
Sets target size (see `irTargetSize` and others from vehicle config) override on vehicle. NOTE: Passing an empty array returns the current values without modifying them, so this commands works as both getter and setter.

### `setVehicleRadar` [A3 1.70]
- `vehicle setVehicleRadar rule` -> `Nothing` (vehicle: Object, rule: Number)
Sets the AI rule of Radar usage (Emission Control). Automatic means Radar switched on only when in Combat. The command doesn't affect player-controlled vehicles.

### `setVehicleReceiveRemoteTargets` [A3 1.70]
- `vehicle setVehicleReceiveRemoteTargets bool` -> `Nothing` (vehicle: Object, bool: Boolean)
Sets that the vehicle will be able to receive targets acquired by someone else via datalink from the Side center.

### `setVehicleReportOwnPosition` [A3 1.70]
- `vehicle setVehicleReportOwnPosition report` -> `Nothing` (vehicle: Object, report: Boolean)
Sets that the vehicle will share its own position via datalink to the Side center.

### `setVehicleReportRemoteTargets` [A3 1.70]
- `vehicle setVehicleReportRemoteTargets bool` -> `Nothing` (vehicle: Object, bool: Boolean)
Sets that the vehicle will share targets that were acquired by its own sensors via datalink to the Side center.

### `vehicleReceiveRemoteTargets` [A3 1.70]
- `vehicleReceiveRemoteTargets vehicle` -> `Boolean` (vehicle: Object)
Gets whether the vehicle can acquire targets via datalink from the Side center.

### `vehicleReportOwnPosition` [A3 1.70]
- `vehicleReportOwnPosition vehicle` -> `Boolean` (vehicle: Object)
Gets whether the vehicle shares its own position via datalink with the Side center.

### `vehicleReportRemoteTargets` [A3 1.70]
- `vehicleReportRemoteTargets vehicle` -> `Boolean` (vehicle: Object)
Gets whether the vehicle shares acquired targets via datalink with the Side center.


## Sides

### `addScoreSide` [AG EG SE | A3 1.12]
*Also in: Multiplayer*
- `side addScoreSide value` -> `Nothing` (side: Side, value: Number)
Adds side score. This is shown in the MP score tab as the total score. **MP only**.

### `airportSide` [A3 0.50]
*Also in: Roads and Airports*
- `airportSide id` -> `Side` (id: Number)
- `airportSide target` -> `Side` (target: Object) [since arma3 1.68]
Gets the side of an airport, set by setAirportSide. Default side is sideUnknown. NOTE: See Arma: Airport IDs for a list of airport ids.

### `blufor` [A3 0.50]
- `blufor` -> `Side`
Pre-defined variable for the blufor side.

### `civilian` [A3 0.50]
- `civilian` -> `Side`
Pre-defined variable for the civilian side. When used in a format statement (`hint format ["%1", civilian]`), the string returned is `"CIV"`.

### `countEnemy` [AG | A3 0.50]
*Also in: Object Detection*
- `unit countEnemy others` -> `Number` (unit: Object, others: Array<Object>)
Count how many units in the array are considered enemy to the given unit.

### `countFriendly` [AG | A3 0.50]
- `unit countFriendly others` -> `Number` (unit: Object, others: Array<Object>)
Count how many units in the array are considered friendly to the given unit.

### `countSide` [AG | A3 0.50]
*Also in: Object Detection*
- `side countSide array` -> `Number` (side: Side, array: Array<Object | Group>)
Returns how many units in the given array belong to given side.

### `countUnknown` [AG | A3 0.50]
- `unit countUnknown others` -> `Number` (unit: Object, others: Array<Object>)
Count how many units in the array are unknown to the given unit.

### `createCenter` [EG | A3 0.50]
- `createCenter side` -> `Side` (side: Side)
Instanciate a Side center. A Side center is required to be able to create groups of this side. Centers can only be created for east, west, resistance, civilian and sideLogic sides. Created sides must have their "side-friendship" defined with setFriend. NOTE: In Armed Assault and Arma 2, only Mission.sqm's units side centers are created; e.g if no resistance unit has been placed in the editor you must use createCenter before being able to create a resistance group. NOTE: **Arma 3:** In Arma 3, centers for all sides are all created by the engine.

### `deleteCenter` [EG | A3 0.50]
- `deleteCenter side` -> `Nothing` (side: Side)
In a nutshell, this command removes gaming Side (see createCenter). If a side has >0 Groups it cannot be deleted. Center can only be created for: east, west, resistance, civilian and sideLogic, therefore only centers from the mentioned sides can be deleted. **Old description:** Destroys the AI center of the given side.

### `east` [A3 0.50]
- `east` -> `Side`
Pre-defined variable for the eastern side.

### `getFriend` [AG | A3 0.50]
- `side1 getFriend side2` -> `Number` (side1: Side, side2: Side)
Returns if sides are friendly or hostile. For a value smaller than 0.6 it results in being enemy, otherwise it is friendly. See also Side Relations.

### `independent` [A3 0.50]
- `independent` -> `Side`
Pre-defined variable for the independent side.

### `opfor` [A3 0.50]
- `opfor` -> `Side`
Pre-defined variable for the opfor side.

### `playerSide` [A3 0.50]
- `playerSide` -> `Side`
Returns the player's side. This is valid even when the player controlled person is dead (a difference from side player). NOTE: playerSide will not change automatically if player joins a group on different side. However, selectPlayer command can and does change playerSide - see Example 3 for information.

### `resistance` [A3 0.50]
- `resistance` -> `Side`
Pre-defined variable for the resistance side.

### `setFriend` [EG SE | A3 0.50]
- `side1 setFriend [side2, value]` -> `Nothing` (side1: Side, side2: Side, value: Number)
Sets how friendly a side is with another. The friendliness is set for one side, not for the other. See also Side Relations. NOTE: **Arma 3:** Since Arma 3 this command can be used mid-mission. Before that it was intended to be used on mission start only, as changing value during mission could cause unexpected errors in AI behaviour (especially for groups already knowing about "switched to enemy" groups).

### `setSide` [A3 0.50]
*Also in: Locations*
- `location setSide side` -> `Nothing` (location: Location, side: Side)
Sets a location's side. The default side is Unknown. IMPORTANT: To change a *unit*'s side, see Notes.

### `side` [AG | A3 0.50]
- `side target` -> `Side` (target: Object | Group | Location)
Returns the side of a unit, vehicle, object or location. - side of a renegade soldier is sideEnemy - side of an empty vehicle is civilian - side of a crewed vehicle is, if present, commander's > gunner's > driver's or > cargo's side, in this order - side of a captive or dead unit is civilian. Use `side group _unit` to get the underlying side (see Example 2) - you can use playerSide to know the real player's side NOTE: Converting a side to string will **not** always return the side command text: e.g `str resistance; // returns "GUER"`. See Side page to see the return value of all side commands.

### `sideAmbientLife` [A3 1.58]
- `sideAmbientLife` -> `Side`
Returns side of ambient life, for example ambient life placed in Eden Editor.

### `sideEmpty` [A3 1.58]
- `sideEmpty` -> `Side`
Returns empty side, for example static buildings in Eden Editor.

### `sideEnemy` [A3 0.50]
- `sideEnemy` -> `Side`
The enemy side which is used for renegades. Units of this side are hostile to everyone. - To join sideEnemy, you can attack members of your own side or use addRating. - When below a rating of -2000 units switch automatically to this side.

### `sideFriendly` [A3 0.50]
- `sideFriendly` -> `Side`
The Friendly side - friendly to all, see Side Relations.

### `sideLogic` [A3 0.50]
- `sideLogic` -> `Side`
The Logic side. Side of Game Logics and Modules.

### `sideUnknown` [A3 0.50]
- `sideUnknown` -> `Side`
The unknown side. Used when the side of a unit is unknown, e.g. for spotted targets with insufficient information.

### `west` [A3 0.50]
- `west` -> `Side`
West (BLUFOR) side.

### `WFSideText` [A3 0.50]
*Also in: Localization*
- `WFSideText value` -> `String` (value: Object | Group | Side)
Returns the unlocalized text value of a side or an object's/group's side. | | | | | | | | | | | | |---|---|---|---|---|---|---|---|---|---|---| | Side | east / opfor | west / blufor | resistance / independent | civilian | sideUnknown | sideEnemy | sideFriendly | sideLogic | sideEmpty | sideAmbientLife | | Result | "East" | "West" | "Resistance" | "Civilian" | "Unknown" | | | | | | NOTE: *WF* stands for **Warfare**, an Armed Assault/Arma 2 official game mode.

**Also in this group:** `allSites` *(see Broken Commands)*, `captive` *(see Object Manipulation)*, `captiveNum` *(see Object Manipulation)*, `createSite` *(see Broken Commands)*, `faction` *(see Object Manipulation)*, `knowsAbout` *(see Object Manipulation)*, `scoreSide` *(see Multiplayer)*, `setAirportSide` *(see Roads and Airports)*, `setCaptive` *(see Object Manipulation)*


## Sounds

### `allEnv3DSoundSources` [A3 2.08]
- `allEnv3DSoundSources` -> `Array<Object>`
Returns all environmental 3D sound sources (Objects) like trees and houses in camera vicinity.

### `createSoundSource` [AG EG | A3 0.50]
- `createSoundSource [type, position, markers, placement]` -> `Object` (type: String, position: Object | PositionAGL | Position2D, markers: Array<String>, placement: Number)
Creates a sound source of the given type (type is the name of the subclass of CfgVehicles which is pointing to the sound defined in CfgSFX). The actual sound object created is of type `"#dynamicsound"` and could be detected with allMissionObjects. If the markers array contains several marker names, the position of a random one is used, otherwise, the given position is used. The sound source is placed inside a circle with this position as its center and placement as its radius. Some of the vanilla classes pre-configured in Arma 3: - `"Sound_Alarm"` - `"Sound_Alarm2"` - `"Sound_BattlefieldExplosions"` - `"Sound_BattlefieldFirefight"` - `"Sound_Fire"` - `"Sound_SmokeWreck1"` - `"Sound_SparklesWreck1"` - `"Sound_SparklesWreck2"` - `"Sound_Stream"` Since Arma 3 v1.70 it is possible to define sounds for use with createSoundSource in Description.ext. As mentioned earlier, the sounds needed for this command should be defined inside CfgVehicles class, which itself references CfgSFX class. If given class searched in main config and is not found, the search will continue in description.ext - see Example 3. NOTE: A sound created by createSoundSource will always be looping. NOTE: **Arma 3:** In earlier Arma 3 versions, the sound created was greatly attenuated if the player was in first person view inside a vehicle at the moment of execution.

### `createSoundSourceLocal` [AG EL | A3 2.18]
- `see createSoundSource` -> `see createSoundSource` (see createSoundSource)
Same as createSoundSource but with local effect - the created sound is not transferred to other clients.

### `enableAudioFeature` [AG EL | A3 1.64]
- `enableAudioFeature [feature, enable]` -> `Boolean` (feature: String, enable?: Boolean)
- `object enableAudioFeature [feature, enable]` -> `Boolean` (object: Object, feature: String, enable?: Boolean) [since arma3 2.14]
Get the state of **or** enable/disable an audio feature. Available features are `"lowpass"` and `"building_interior"`. - Arma 3 v2.14 it is possible to enable `"building_interior"` on an object placed in a building. - Arma 3 v2.14 if 'enable' argument is omitted, the command returns the current state of the feature.

### `environmentVolume` [A3 2.04]
- `environmentVolume` -> `Number`
Returns the current environment volume (set by fadeEnvironment)

### `fadeEnvironment` [EL | A3 2.04]
- `time fadeEnvironment volume` -> `Nothing` (time: Number, volume: Number)
Changes the master environment volume smoothly within the given time and is different from enableEnvironment global mute option. The default volume is 1. Influenced sounds, among others, are: - forest sounds (birds, crickets, ...) - waves - wind - rain - object sounds (air conditioners, ...) - Arma 3 v2.06 thunder

### `fadeMusic` [EL | A3 0.50]
- `time fadeMusic volume` -> `Nothing` (time: Number, volume: Number)
Changes the current music volume to the given value smoothly within the given time. NOTE: The player's in-game setting is not changed by this command: `Final Volume = Client Setting * Scripted Volume`.

### `fadeRadio` [EL | A3 0.50]
- `time fadeRadio volume` -> `Nothing` (time: Number, volume: Number)
Changes the radio volume smoothly within the given time. NOTE: The player's in-game setting is not changed by this command: `Final Volume = Client Setting * Scripted Volume`.

### `fadeSound` [EL | A3 0.50]
- `time fadeSound volume` -> `Nothing` (time: Number, volume: Number)
Changes the sound volume smoothly within the given time. NOTE: The player's in-game setting is not changed by this command: `Final Volume = Client Setting * Scripted Volume`.

### `fadeSpeech` [EL | A3 0.50]
- `time fadeSpeech volume` -> `Nothing` (time: Number, volume: Number)
Changes the master speech volume smoothly within the given time. The default volume is 1.0. Some of the sounds that play through speech channel are: - Tactical Ping sound - playSound when *isSpeech* argument is true - say3D when *isSpeech* argument is true

### `getAllEnv3DSoundControllers` [A3 2.08]
- `getAllEnv3DSoundControllers object` -> `Array<Array>` (object: Object)
Returns an array containing the names and values of environmental 3D sound controllers, variables that can be used in simple expressions when configuring sounds. IMPORTANT: - Controller names are case sensitive - Wind param difference: - `wind` is for **3D** controller - `windy` is for **2D** controller (getAllEnvSoundControllers)

### `getAllEnvSoundControllers` [A3 1.64]
- `getAllEnvSoundControllers position` -> `Array<Array>` (position: Position)
Returns an array containing the names and values of environmental 2D sound controllers, variables that can be used in simple expressions when configuring sounds. IMPORTANT: - Controller names are case sensitive - Please note that the name for the wind param for **2D** controller is 'windy', 'wind' being the name for the **3D** controller getAllEnv3DSoundControllers.

### `getAllSoundControllers` [A3 1.64]
- `getAllSoundControllers vehicle` -> `Array<Array>` (vehicle: Object)
Returns an array containing names and values of the sound controllers that can be used in simple expressions when configuring sounds.

### `getAudioOptionVolumes` [A3 1.94]
- `getAudioOptionVolumes` -> `Array`
Returns profile audio volumes.

### `getCustomSoundController` [A3 1.86]
- `getCustomSoundController [vehicle, controller]` -> `Number` (vehicle: Object, controller: String)
Returns current value set to the controller (see setCustomSoundController).

### `getCustomSoundControllerCount` [A3 1.86]
- `getCustomSoundControllerCount vehicle` -> `Number` (vehicle: Object)
Returns current number of custom sound controllers supported by the engine for the given vehicle (currently 32)

### `getEnv3DSoundController` [A3 2.08]
- `object getEnv3DSoundController controller` -> `Number` (object: Object, controller: String)
Returns value of the specified 3D controller, see getAllEnv3DSoundControllers.

### `getEnvSoundController` [A3 1.64]
- `position getEnvSoundController controller` -> `Number` (position: Position, controller: String)
Returns value of the specified controller, see getAllEnvSoundControllers

### `getMusicPlayedTime` [A3 1.78]
- `getMusicPlayedTime` -> `Number`
Returns elapsed time in seconds for currently playing music track.

### `getSoundController` [A3 1.64]
- `vehicle getSoundController controller` -> `Number` (vehicle: Object, controller: String)
Returns value of the given sound controller.

### `getSoundControllerResult` [A3 1.64]
- `vehicle getSoundControllerResult config` -> `Number` (vehicle: Object, config: Config)
Returns the calculated value of simple expression defined in config. Config could be any config entry, even mission config entry. It is more important that the vehicle is a transport and not any object. If the expression contains sound controllers, the controller values will be taken from the given vehicle.

### `musicVolume` [A3 0.50]
- `musicVolume` -> `Number`
Returns the current music volume (set by fadeMusic)

### `onBriefingNotes` [A3 0.50]
*Also in: Briefing, Event Handlers*
- `onBriefingNotes soundName` -> `Nothing` (soundName: String)
Select a sound declared in the Description.ext of the mission to be played the first time the Notes tab is selected in the briefing.

### `playMusic` [EL | A3 0.50]
- `playMusic musicName` -> `Nothing` (musicName: String)
- `playMusic [musicName, start]` -> `Nothing` (musicName: String, start: Number)
Plays music defined in Description.ext's CfgMusic or config.cpp. If the *musicName* could not be found a message is logged into the .rpt file: `Music <musicName> not found`. - Arma 3: CfgMusic - Arma 2: CfgMusic - ArmA: Armed Assault: CfgMusic - Operation Flashpoint: CfgMusic NOTE: To stop the music, use `playMusic "";`.

### `playSound` [EL | A3 0.50]
- `playSound soundName` -> `Object` (soundName: String)
- `playSound [soundName, isSpeech, offset]` -> `Object` (soundName: String, isSpeech?: Boolean | Number=false, offset?: Number=0)
Plays a sound from CfgSounds. Sound can be defined in missionConfigFile, configFile or campaignConfigFile.

### `playSound3D` [AG EG | A3 0.50]
- `playSound3D [filename, soundSource, isInside, soundPosition, volume, soundPitch, distance, offset, local, loop]` -> `Number` (filename: String, soundSource: Object, isInside?: Boolean=false, soundPosition?: PositionASL=nil, volume?: Number=1, soundPitch?: Number=1, distance?: Number=0, offset?: Number=0, local?: Boolean=false, loop?: Boolean=false)
Plays positional sound with given *filename* on every computer on network. To stop the sound use stopSound

### `playSoundUI` [EL | A3 2.10]
- `playSoundUI [sound, volume, soundPitch, isEffect, offset, loop]` -> `Number` (sound: String, volume?: Number=1, soundPitch?: Number=1, isEffect?: Boolean=false, offset?: Number=0, loop?: Boolean=false)
Plays given CfgSounds sound or a sound file given by file path through a dedicated UI sound channel unaffected by the global mixer volumes. If the file path is given, the leading slash will be ignored. To stop the sound use stopSound

### `preloadSound` [A3 0.50]
- `preloadSound soundName` -> `Boolean` (soundName: String)
Makes sure that a sound can start playing without any delay once it is needed. Command works in Arma 3 but might not be implemented in earlier Arma installments.

### `radioVolume` [A3 0.50]
- `radioVolume` -> `Number`
Returns the current radio volume (set by fadeRadio).

### `say` [AG EL | A3 0.50]
- `from say sound` -> `Nothing` (from: Object | Array<Object>, sound: String | Array)
Make unit say given sound. The sound is defined in CfgSounds. If the unit is a person, it will also perform the corresponding lipsync effect provided an appropriate .lip file has been created for this sound. - A dead or non-existent unit obviously cannot say anything. - If the camera is not within given range, title is not shown and the sound will not be heard. - See also playSound in order to play a sound wherever the camera/player is. NOTE: say will mimic either say2D or say3D depending on whether it is executed in a cutscene or in a game scene.

### `say2D` [AG EL | A3 0.50]
- `from say2D sound` -> `Nothing` (from: Object | Array, sound: String | Array)
Plays given sound in 2D.

### `say3D` [AG EL | A3 0.50]
- `from say3D sound` -> `Object` (from: Object | Array<Object>, sound: String | Array)
Lets an object say given sound in 3D space. This allows broadcasting of positional music or sound from a source, without having to script a fade sound or music command. The source has to be alive. Compare this with say2D which will always play a sound at the location of the player after he has been in the vicinity of a broadcasting sound. Sound is defined in "CfgSounds" of the Description.ext or main config. NOTE: The name of the command is the clue to its usage. It is meant for playing short sounds within short range. Consecutive execution of the command queues the sounds, the next sound would not start until the previous sound is finished, hence the need for the short sounds. The simulation of speed of sound would delay next sound and might mess with the timing of the queued sounds, especially if used globally. Additionally the sounds are not synced for JIP players. A long playing sound will not be heard by newly joined payers. To summarise: - An object can only "say" **one** sound at a time - In order to stop a say3D sound: delete the returned **sound source** with deleteVehicle, or kill the **sound source** with e.g setDamage. - Forcing the speed of sound simulation may delay the queued sound to play right after the previous sound, even if the second sound does not simulate sound delay (e.g sound 1 plays with a 5s delay, ends, *then* sound 2 plays). If the queued sound uses speed of sound simulation, it will be delayed from the end of the first sound (they will not follow "as expected"). Makes the *offset* parameter ignored. - **Do use** it for short distance short sounds with speed of sound simulation off. - When used with 'isGlobal' option, a null NetObject is returned. To stop such sound globally, destroy the sound source 'from' object.

### `setCustomSoundController` [A3 1.86]
- `setCustomSoundController [vehicle, controller, value]` -> `Boolean` (vehicle: Object, controller: String, value: Number)
Sets value of the specified custom sound controller to be used in simple expressions in config. Returns true if value was set to the controller, false if command fails, for example if vehicle is not a transport or controller name is not recognised. IMPORTANT: Custom sound controller name is case sensitive and of the following format: `format ["CustomSoundController%1", _number];` Where `_number` is a number from 1 to getCustomSoundControllerCount (currently 32)

### `setMusicEffect` [A3 0.50]
*Also in: Triggers, Waypoints*
- `trigger setMusicEffect track` -> `Nothing` (trigger: Object, track: String)
- `waypoint setMusicEffect track` -> `Nothing` (waypoint: Waypoint, track: String)
Defines a music track played on activation. If another track is playing already, this will stop it and start the new track. Track is a subclass name of CfgMusic. In addition, "$STOP$" (stops the current music track) or use `playMusic ""`. When used in a trigger, the track starts on activation but does not automatically stop on deactivation.

### `setSoundEffect` [A3 0.50]
*Also in: Triggers, Waypoints*
- `trigger setSoundEffect [sound, voice, soundEnv, soundDet]` -> `Nothing` (trigger: Object, sound: String, voice: String, soundEnv: String, soundDet: String)
- `waypoint setSoundEffect [sound, voice]` -> `Nothing` (waypoint: Waypoint, sound: String, voice: String)
Defines the different sound effects for a trigger or a waypoint. To stop any sound, deactivate the trigger (might take up to 0.5 seconds to stop) or delete the trigger/waypoint (immediate).

### `soundParams` [A3 2.12]
- `soundParams sound` -> `Array | Array<Number>` (sound: Number | Object)
Returns various params for the given sound. The sound has to be playing otherwise command returns empty array []. In case of say3D, the sound is put in the queue so unless the sound is started instantly with 'playMode' 1 or 2, it will also return [].

### `soundVolume` [A3 0.50]
- `soundVolume` -> `Number`
Returns the current sound volume (set by fadeSound).

### `speechVolume` [A3 2.04]
- `speechVolume` -> `Number`
Returns the current speech volume (set by fadeSpeech)

### `stopSound` [EL | A3 2.12]
- `stopSound sound` -> `Nothing` (sound: Number | Object)
Terminates the given sound. If sound object provided, such as say3D and there is .lip file playback attached, this playback will also terminate.

**Also in this group:** `addMusicEventHandler` *(see Event Handlers)*, `commandChat` *(see Radio and Chat)*, `commandRadio` *(see Radio and Chat)*, `customRadio` *(see Radio and Chat)*, `directSay` *(see Radio and Chat)*, `enableEnvironment` *(see Environment)*, `enableRadio` *(see Radio and Chat)*, `enableSentences` *(see Radio and Chat)*, `environmentEnabled` *(see Environment)*, `globalRadio` *(see Radio and Chat)*, `groupRadio` *(see Radio and Chat)*, `onBriefingGroup` *(see Briefing)*, `onBriefingPlan` *(see Event Handlers)*, `onBriefingTeamSwitch` *(see Briefing)*, `pitch` *(see Unit Identity)*, `removeAllMusicEventHandlers` *(see Event Handlers)*, `removeMusicEventHandler` *(see Event Handlers)*, `setMusicEventHandler` *(see Event Handlers)*, `setPitch` *(see Unit Identity)*, `setSpeaker` *(see Unit Identity)*, `sideRadio` *(see Radio and Chat)*, `speaker` *(see Unit Identity)*, `vehicleRadio` *(see Radio and Chat)*


## Stamina System

### `allowSprint` [AL EL | A3 1.54]
- `unit allowSprint state` -> `Nothing` (unit: Object, state: Boolean)
Force player to run/jog if set to false.

### `enableAimPrecision` [A3 1.62]
- `unit enableAimPrecision enable` -> `Nothing` (unit: Object, enable: Boolean)
Set whether animation's aim precision affects weapon sway.

### `enableFatigue` [AL EG | A3 0.50]
- `unit enableFatigue enable` -> `Nothing` (unit: Object, enable: Boolean)
Enables/Disables the person's fatigue.

### `enableStamina` [AL EG | A3 1.54]
- `unit enableStamina enabled` -> `Nothing` (unit: Object, enabled: Boolean)
Enable/disable stamina system

### `forceWalk` [AL | A3 0.50]
- `unit forceWalk value` -> `Nothing` (unit: Object, value: Boolean)
Forces unit to walk even if run or sprint is selected.

### `getAimingCoef` [A3 1.62]
- `getAimingCoef unit` -> `Number` (unit: Object)
Get current aiming coefficient (higher ~ less precise, default is 1)

### `getCustomAimCoef` [AG | A3 1.54]
- `getCustomAimCoef unit` -> `Number` (unit: Object)
Returns aimPrecision from animation state with custom value that will directly affects weapon sway size and speed.

### `getFatigue` [AG | A3 0.50]
- `getFatigue unit` -> `Number` (unit: Object)
Returns fatigue of given unit.

### `getStamina` [A3 1.54]
- `getStamina unit` -> `Number` (unit: Object)
Get current stamina (~ seconds until depletion)

### `getWeaponSway` [A3 1.62]
*Also in: Weapons*
- `getWeaponSway unit` -> `Number` (unit: Object)
Returns current size of weapon sway of a given unit, in radians. This command may still return a value greater 0 even if sway was effectively set to 0 with `player setCustomAimCoef 0;`.

### `isAimPrecisionEnabled` [A3 1.54]
- `isAimPrecisionEnabled unit` -> `Boolean` (unit: Object)
Returns true if procedural aiming precision affects weapon sway.

### `isForcedWalk` [A3 0.50]
- `isForcedWalk unitName` -> `Boolean` (unitName: Object)
Returns true if player is forced to walk with forceWalk.

### `isSprintAllowed` [AL | A3 1.54]
- `isSprintAllowed unit` -> `Boolean` (unit: Object)
Returns true if player is allowed to sprint

### `isStaminaEnabled` [AG | A3 1.54]
- `isStaminaEnabled unit` -> `Boolean` (unit: Object)
Check if stamina depletion is enabled.

### `setCustomAimCoef` [AL EL | A3 1.54]
- `unit setCustomAimCoef coef` -> `Nothing` (unit: Object, coef: Number)
Set custom aim precision coefficient for weapon sway

### `setFatigue` [AG EL | A3 0.50]
- `unit setFatigue value` -> `Nothing` (unit: Object, value: Number)
Sets the person's fatigue, from 0 to 1.

### `setStamina` [AL EL | A3 1.54]
- `unit setStamina stamina` -> `Nothing` (unit: Object, stamina: Number)
Set units' stamina (seconds until depletion)

### `setStaminaScheme` [A3 1.54]
- `setStaminaScheme scheme` -> `Nothing` (scheme: String)
Sets the scheme used for the Stamina system.

**Also in this group:** `getAnimAimPrecision` *(see Animations)*, `getAnimSpeedCoef` *(see Animations)*, `setAnimSpeedCoef` *(see Animations)*


## Strings

### `comment` [A3 0.50]
- `comment text` -> `Nothing` (text: String)
Defines a comment. See SQF Syntax - Comments to learn more about comments. WARNING: This command is evaluated during execution, and as such is infinitely slower than other SQF comment methods (`// comment` or `/* comment */`) which get preprocessed and do not exist at runtime). See SQF Syntax for additional documentation on comments. NOTE: This command is only used to place comments in unpreprocessed codes, such as trigger On Activation field, object init field, etc. Alternatively, one can use a plain string followed by a semicolon as a way to comment; e.g `"Some comment";`.

### `compile` [A3 0.50]
- `compile expression` -> `Code` (expression: String)
Compiles String expression into Code.

### `compileFinal` [A3 0.56]
- `compileFinal expression` -> `Code | HashMap` (expression: String | Code | HashMap)
Compiles an expression / takes an existing HashMap and makes it final, preventing it from being modified or overwritten (by = assignation, publicVariable, set or any other command). NOTE: This feature is only available in the retail version of Arma 3.

### `composeText` [A3 0.50]
*Also in: Structured Text*
- `composeText arguments` -> `Structured Text` (arguments: Array<String | Structured Text>)
Creates a Structured Text by joining the given structured or plain text arguments.

### `diag_localized` [A3 2.04]
*Also in: Localization*
- `diag_localized stringtable` -> `Array<String>` (stringtable: String)
Returns array with all localized keys from the given stringtable or the array of all stringtables names if empty string `""` is given. Common stringtables are: `"Global"`, `"Mission"`, `"Campaign"`.

### `endl` [A3 1.70]
- `endl` -> `String`
Creates a string containing a line break, similar to lineBreak for text. The name is inspired by c++ std::endl (**end** **l**ine). The command returns `"\r\n"`, which contains control characters rather than printable characters: `hint str count "\r\n"; // 4 hint str count endl; // 2` The line break works for diag_log and ctrlSetText. It does not work with the hint because hint interprets printable "\n" as line break instead. Alternatively one can use toString command to get other characters.

### `find` [A3 0.50]
*Also in: Arrays*
- `array find element` -> `Number` (array: Array, element: Anything)
- `string find substring` -> `Number` (string: String, substring: String) [since arma3 1.28]
- `string find [substring, indexStart]` -> `Number` (string: String, substring: String, indexStart: Number) [since arma3 2.02]
Searches for an array element within an array or an ANSI string within an ANSI string. NOTE: **Arma 3:** If Unicode support is desired, see forceUnicode. IMPORTANT: Search is cASe-seNsItiVE!

### `forceUnicode` [A3 2.02]
- `forceUnicode mode` -> `Anything` (mode: Number)
List of the commands that work with forceUnicode - copyFromClipboard - copyToClipboard - count - find - in - insert - reverse - select - splitString - trim - regexFind - regexMatch - regexReplace Sets the Unicode flag which forces some of the string manipulation commands to switch to [Unicode](https://en.wikipedia.org/wiki/Unicode). The Unicode flag is always set right after forceUnicode command execution, but is reset depending on the command mode (see *mode*). When the flag is set it will also affect all scopes within the script including child scopes (see diag_scope). There are many other string manipulation commands like ctrlSetText, getTextWidth, etc. that support Unicode by design so no additional forcing is needed.

### `format` [A3 0.50]
- `format [formatString, var1, var2, ...]` -> `String` (formatString: String, varN: Anything)
Composes a string containing other variables or other variable types. Converts any variable type to a string. IMPORTANT: - To convert a string back to a number, see parseNumber. - joinString can be a bit faster, without string length limitation. NOTE: - the maximum length of the string is 8,388,608 characters (was *8191* before) - two consecutive percent symbols will be formatted to a single percent symbol in the final string (see Example 3) Since Arma 3 v2.18

### `formatText` [A3 0.50]
*Also in: Structured Text*
- `formatText [format, argument1, argument2, ...]` -> `Structured Text` (format: String, argumentN: Anything)
Creates a Structured Text similar to format command.

### `fromJSON` [A3 2.18]
- `fromJSON jsonValue` -> `HashMap | Array | Number | String | Boolean | Nothing` (jsonValue: String)
Obtain the game value from the provided [JSON](https://en.wikipedia.org/wiki/JSON)-formatted string.

### `image` [A3 0.50]
*Also in: GUI Control, Structured Text*
- `image filename` -> `Structured Text` (filename: String)
Creates a structured text containing the given image. Use setAttributes to set additional attributes on the image.

### `in` [A3 0.50]
*Also in: Arrays, Locations, HashMap, Unit Control*
- `value in array` -> `Boolean` (value: Anything, array: Array)
- `unit in vehicle` -> `Boolean` (unit: Object, vehicle: Object)
- `position in location` -> `Boolean` (position: Position2D | Position3D, location: Location) [since arma3 0.50]
- `needle in haystack` -> `Boolean` (needle: String, haystack: String) [since arma3 1.96]
- `key in hashMap` -> `Boolean` (key: HashMapKey, hashMap: HashMap) [since arma3 2.02]
Checks whether value is in array, unit is in vehicle, position is inside location or ANSI string is part of other ANSI string. If Unicode support is desired, see forceUnicode. NOTE: String comparison is case-sensitive (see Examples **2** and **6**).

### `isLocalized` [A3 0.50]
*Also in: Localization*
- `isLocalized stringName` -> `Boolean` (stringName: String)
Checks whether given *stringName* is localized.

### `joinString` [A3 1.50]
- `array joinString separator` -> `String` (array: Array<Anything>, separator: String)
Joins *array* into String with provided *separator*. Array can be of mixed types, all elements will be converted to String prior to joining, but the fastest operation is on the array of Strings.

### `lineBreak` [A3 0.50]
*Also in: Structured Text*
- `lineBreak` -> `Structured Text`
Creates a structured text containing a line break.

### `localize` [A3 0.50]
*Also in: Localization*
- `localize stringName` -> `String` (stringName: String)
Used to internationalise text messages. The provided translation key is looked up in Stringtable.xml (or Stringtable.csv).

### `parseNumber` [A3 0.50]
- `parseNumber value` -> `Number` (value: String | Boolean | Anything)
Parses the string, interpreting its content as a floating point number. IMPORTANT: This command does **not** work with strings representing hexadecimal numbers (e.g `"0xCF"`). `parseNumber "512 + 0x2F"; // 512, WRONG! "512 + 0x2F" call BIS_fnc_parseNumbe...` NOTE: Starting whitespaces are discarded, then as many valid characters are used to be interpreted as a number until an invalid character is found then the rest of the string is ignored.

### `parseSimpleArray` [A3 1.68]
*Also in: Arrays*
- `parseSimpleArray stringArray` -> `Array` (stringArray: String)
Converts given, formatted as simple array, String into a valid Array. Simple array is array consisting of Numbers, Strings, Booleans and Arrays of all of the above. This command is almost **4× faster** than similar uncached call compile method. And because call compile is not required, it is also **more secure** and primarily intended for use with callExtension to parse the String output into Array. NOTE: Since Arma 3 v1.96 the command tolerates extra spaces and supports single quotes. The only recognised keywords (case **in**sensitive) are: - `true` - translates into true - `false` - translates into false - `nil` - translates into nil - `null` - translates into nil - `<null>` - translates into nil (*not* objNull) - `any` - translates into nil

### `parseText` [A3 0.50]
*Also in: Structured Text*
- `parseText text` -> `Structured Text` (text: String)
Creates a structured text by parsing the given XML description. Do not use parseText when displaying a localized text from Stringtable.xml. A detailed explanation of all formatting possibilities can be found at Structured Text.

### `setAttributes` [A3 0.50]
*Also in: Structured Text*
- `text setAttributes [name1, value1, name2, value2, ...]` -> `Structured Text` (text: String | Structured Text, nameN: String, valueN: String)
Returns a Structured Text created from the given structured text and sets attributes to the given values. IMPORTANT: Even though command accepts plain String too, the argument should be Structured Text in order for the set attributes to have an effect. Additionally the result of the command should be fed to composeText (See Example 1) or formatText.

### `splitString` [A3 1.50]
- `str splitString delimiters` -> `Array<String>` (str: String, delimiters: String)
Splits the provided **ANSI** string into an array of tokens according to given delimiters. NOTE: For Unicode support, see forceUnicode.

### `str` [A3 0.50]
- `str value` -> `String` (value: Anything)
Converts any value into a string, depending on its type. If an Object has a vehicleVarName, it is returned (see Example 4).

### `toJSON` [A3 2.18]
- `toJSON data` -> `String` (data: Boolean | Number | String | Array | HashMap | Nothing)
Converts data to [JSON](https://en.wikipedia.org/wiki/JSON).

### `toLower` [A3 0.50]
- `toLower string` -> `String` (string: String)
Converts the supplied Unicode string to all lowercase characters. If the string doesn't have characters with codes > 255, use toLowerANSI.

### `toLowerANSI` [A3 1.96]
- `toLowerANSI string` -> `String` (string: String)
Converts the supplied string to all lower case characters fast (could be 3× faster than toLower). [ANSI](https://stackoverflow.com/questions/701882/what-is-ansi-format/701920) in this case refers to [ISO-8859-1](https://en.wikipedia.org/wiki/ISO/IEC_8859-1) code page. The command is primary designed to convert characters with codes 0...127 however it will also convert other characters in 128...255 range as long as they are present in ISO-8859-1 codepage. For Unicode alternative see toLower.

### `toString` [A3 0.50]
*Also in: Arrays*
- `toString array` -> `String` (array: Array<Number>)
- `toString code` -> `String` (code: Code) [since arma3 2.02]
Converts the supplied Array of Numbers into a String through [Unicode](https://en.wikipedia.org/wiki/Unicode) characters representation conversion, or provided Code to compilable String.

### `toUpper` [A3 0.50]
- `toUpper string` -> `String` (string: String)
Converts the supplied Unicode string to all uppercase characters. If the string doesn't have characters with codes > 255, use toUpperANSI.

### `toUpperANSI` [A3 1.96]
- `toUpperANSI string` -> `String` (string: String)
Converts the supplied string to all upper case characters fast (could be 3x faster than toUpper). [ANSI](https://stackoverflow.com/questions/701882/what-is-ansi-format/701920) in this case refers to [ISO-8859-1](https://en.wikipedia.org/wiki/ISO/IEC_8859-1) code page. The command is primary designed to convert characters with codes 0...127 however will also convert other characters in 128...255 range as long as they are present in ISO-8859-1 codepage. For Unicode alternative see toUpper.

### `trim` [A3 2.02]
- `trim stringValue` -> `String` (stringValue: String)
- `string trim [chars, where]` -> `String` (string: String, chars: String, where: Number)
Trims a string.

**Also in this group:** `+` (op: `+`) *(see Math)*, `copyFromClipboard` *(see System)*, `copyToClipboard` *(see System)*, `count` *(see Arrays)*, `getTextWidth` *(see GUI Control)*, `hint` *(see Interaction)*, `hintC` *(see Interaction)*, `hintSilent` *(see Interaction)*, `insert` *(see HashMap)*, `select` *(see Arrays)*, `text` *(see Locations)*, `toArray` *(see Arrays)*, `toFixed` *(see Math)*


## Strings - Regular Expression

### `regexFind` [A3 2.06]
- `haystack regexFind [pattern, startOffset]` -> `Array<Array<Array>>` (haystack: String, pattern: String, startOffset?: Number=0)
Searches in a string with a regular expression. NOTE: See Arma 3: Regular Expressions.

### `regexMatch` [A3 2.06]
- `haystack regexMatch pattern` -> `Boolean` (haystack: String, pattern: String)
Returns whether the *haystack* matches the *pattern*.

### `regexReplace` [A3 2.06]
- `haystack regexReplace [pattern, replaceString]` -> `String` (haystack: String, pattern: String, replaceString: String)
Searches given *haystack* with given *pattern* and replaces all matches with given *replaceString*.


## Structured Text

**Also in this group:** `composeText` *(see Strings)*, `ctrlSetStructuredText` *(see GUI Control)*, `formatText` *(see Strings)*, `hint` *(see Interaction)*, `hintC` *(see Interaction)*, `hintSilent` *(see Interaction)*, `image` *(see Strings)*, `lineBreak` *(see Strings)*, `parseText` *(see Strings)*, `setAttributes` *(see Strings)*, `text` *(see Locations)*


## System

### `addLiveStats` [A3 0.50]
- `unit addLiveStats score` -> `Nothing` (unit: Object, score: Number)
Adds score to the Xbox Live Statistics score for the given unit (or the commander unit of the given vehicle).

### `allExtensions` [A3 2.18]
- `allExtensions` -> `Array<HashMap>`
Returns information about all loaded Extensions

### `armoryPoints` [A3 0.50]
- `armoryPoints` -> `Number`
Returns, stored in [USERNAME].ArmaXProfile, value of *armoryPoints* entry. If the entry doesn't exist, it returns 0.

### `benchmark` [A3 0.50]
- `benchmark` -> `Number`
Returns the value of "3D Performance" in OFP Preferences (flashpoint.cfg). This can be used to estimate the computer performance to adapt CPU and GPU demanding settings like view distance dynamically in missions.

### `buldozer_enableRoadDiag` [A3 1.26]
- `buldozer_enableRoadDiag enable` -> `Nothing` (enable: Boolean)
Enables road diagnostics in buldozer.

### `buldozer_isEnabledRoadDiag` [A3 1.26]
- `buldozer_isEnabledRoadDiag` -> `Boolean`
Returns if road diagnostics are enabled in buldozer.

### `buldozer_loadNewRoads` [A3 0.50]
- `buldozer_loadNewRoads path` -> `Boolean` (path: String)
Generates new roads. Working only in buldozer.

### `buldozer_reloadOperMap` [A3 0.50]
- `buldozer_reloadOperMap` -> `Nothing`
Reload oper map visible in costMap diag tool. Working only in buldozer.

### `calculatePlayerVisibilityByFriendly` [A3 1.84]
- `calculatePlayerVisibilityByFriendly calculate` -> `Nothing` (calculate: Boolean)
Sets if friendly units will calculate player's visibility or not. Default value is false.

### `callExtension` [A3 0.50]
- `extension callExtension function` -> `String` (extension: String, function: String)
- `extension callExtension [function, arguments]` -> `Array` (extension: String, function: String, arguments: Array<Anything>) [since arma3 1.68]
Calls custom .dll also known as Extension. The name of the extension is the name of the extension .dll without ".dll" part (or without "_x64.dll" part on 64-bit Arma). For example if the file is 'myExtension.dll' the name of the extension will be "myExtension". For 64-bit extensions, the name of the extension doesn't need to change and is still "myExtension". The game will automatically look for 'myExtension_x64.dll' when you use 64-bit Arma exe. This command is blocking, meaning that the game will wait for the extension to return before continuing. This may cause FPS drop if extension is not optimised. If extension takes too long, consider making asynchronous extension, where the result of the work of the extension is collected in a separate call. Currently there is no limit how much data you can send to the extension. However there is a limit on how much data you can return from extension in one call. The limit is known to the extension and is passed in `int outputSize`. The limit may or may not change in the future and is currently 10240 bytes. It is up to extension designer to handle multipart results if returned data exceeds output limit. Since Arma 3 v1.68 it is possible to pass array of arguments to extensions. The array of arguments could be anything and all elements will be converted to strings, however you might want to only send simple types like Booleans, Strings, Numbers and Arrays of all of the above. There is currently a limit on how many arguments can be sent and it is 2048 (since Arma 3 v1.92; previous limit: 1024). However an argument could be an Array itself, in this case extension maker will have to provide additional methods for parsing such arguments. Possible error codes: - 101: SYNTAX_ERROR_WRONG_PARAMS_SIZE - 102: SYNTAX_ERROR_WRONG_PARAMS_TYPE - 201: PARAMS_ERROR_TOO_MANY_ARGS - 301: EXECUTION_WARNING_TAKES_TOO_LONG - Arma 3 v2.22 400: EXTENSION_LOAD_FAILED - Arma 3 v2.22 403: EXTENSION_BLOCKED_BY_BATTLEYE - Arma 3 v2.22 404: EXTENSION_NOT_FOUND - Arma 3 v2.22 412: EXTENSION_BLOCKED_BY_SCRIPT - Arma 3 v2.22 415: EXTENSION_WRONG_ARCHITECTURE Each error will have entry in .rpt file with more details. The extension execution timeout, after which `301: EXECUTION_WARNING_TAKES_TOO_LONG` warning is issued, is hardcoded on clients and is 1000.0 milliseconds (1 second). On the server the default limit is also 1 second, however it is possible to set custom limit with `callExtReportLimit` param (see Server Options). If an extension with the given name cannot be found (or it is found but doesn't implement the required interface properly / at all) the following error will be written into the RPT (In this example the given dll-name was "MyExtension"): `14:27:07 CallExtension 'MyExtension' could not be found` If an extension is not whitelisted with BattlEye (see Extensions for more info) it will be blocked on clients running with enabled BattlEye protection. RPT message outputted however is a little obscure: `21:35:04 Call extension 'MyExtension' could not be loaded: Insufficient syste...` Since Arma 3 v1.70, `RVExtensionVersion` interface (see source code example below) has been added, which is called by the engine on extension load and expects extension version. This interface is designed to work with both, Linux and Windows. The max buffer size is 32 bytes. The version information will then appear in .rpt file like so: `19:06:36 CallExtension loaded: test_extension (.\test_extension.dll) [1.0.0.1]` For more information see Extensions. Linux specific While on Windows the extension name is case-insensitive, on Linux the extension name is case-sensitive and should match the name of the .so file exactly (minus ".so" part). IMPORTANT: If a user has **anti-virus software real time protection running**, this could cause brand new extension to stutter the game and return with `EXECUTION_WARNING_TAKES_TOO_LONG` when executed for the first time, because of the AV software scanning. After the extension is whitelisted by AV this should go away until a new version of the extension is installed. Perhaps a dummy call to the extension on init should be considered as a feature of implementation to account for that. **Extension Context** Since Arma 3 v2.12 the engine will call the `RVExtensionContext` method (if it exists, see Example 4) and pass the following data: - `steamID` of the client calling extension getPlayerUID or "0" - `fileSource` from which the extension was executed or "" if done on the fly - `missionName` missionNameSource - `serverName` serverName

### `cheatsEnabled` [A3 0.50]
- `cheatsEnabled` -> `Boolean`
Checks whether cheats are enabled (whether the designers' version is running).

### `compileScript` [A3 2.02]
- `compileScript [path, final, prefixHeader]` -> `Code` (path: String, final?: Boolean=false, prefixHeader?: String="")
This command is an alias for `compile(Final) (prefixHeader + preprocessFileLineNumbers path)`. See description of preprocessFileLineNumbers for more details. In addition, this command can also compile SQF Bytecode files, which can reduce compilation time. If both a .sqf file and .sqfc file are pressing in the the path, this command will automatically compile the .sqfc file.

### `completedFSM` [A3 0.50]
- `completedFSM fsmHandle` -> `Boolean` (fsmHandle: Number)
Checks whether the given FSM is completed. The FSM handle is the number returned by the execFSM command.

### `connectToServer` [A3 2.00]
- `connectToServer [ip, port, password]` -> `Nothing` (ip: String, port: Number, password: String)
Connects the client to the provided server. NOTE: - only works on the Main Menu. - must be executed from UI context, such as *onButtonDown* or similar events (see User Interface Event Handlers). NOTE: **Since Arma 3 v2.20:** If port is 0, the IP will be resolved as a SRV DNS Record. ["domain.com", 0, "password"] will be resolved as "_arma3._udp.domain.com". Only the first found record will be used, there is no support for multiple records with priority/weights.

### `copyFromClipboard` [A3 0.50]
*Also in: Strings*
- `copyFromClipboard` -> `String`
Return ANSI content of the (text) clipboard. If Unicode support is desired, see forceUnicode.

### `copyToClipboard` [SE | A3 0.50]
*Also in: Strings*
- `copyToClipboard text` -> `Nothing` (text: String)
Copies ANSI text string to the clipboard. If Unicode support is desired, see forceUnicode.

### `distributionRegion` [A3 0.50]
- `distributionRegion` -> `Number`
Returns the numerical index for the distribution region of this copy of Armed Assault. 1. USA 1. Rest of the world

### `enableCaustics` [A3 0.50]
- `enableCaustics bool` -> `Nothing` (bool: Boolean)
Enable/disable caustics drawing.

### `enableSatNormalOnDetail` [A3 1.00]
- `enableSatNormalOnDetail state` -> `Nothing` (state: Boolean)
Enables/Disables satellite normal map or detail maps.

### `endLoadingScreen` [EL | A3 0.50]
- `endLoadingScreen` -> `Nothing`
Finishes loading screen started by startLoadingScreen. NOTE: **Arma 3:** - Use BIS_fnc_endLoadingScreen to prevent potential usage conflicts. - Arma 3 v2.18 The loading screen can be force-ended with the ENDLOAD cheat code.

### `exportLandscapeXYZ` [A3 0.50]
- `exportLandscapeXYZ filename` -> `Nothing` (filename: String)
Exports landscape as XYZ file. WARNING: Not available in Retail Version!

### `finishMissionInit` [A3 0.50]
- `finishMissionInit` -> `Nothing`
Finish world initialisation before mission is launched.

### `freeExtension` [A3 2.12]
- `freeExtension extension` -> `Boolean | Nothing` (extension: String)
Unloads given extension loaded previously with callExtension so that extension developer could rapidly tweak developed extension without restarting the game. IMPORTANT: This command was introduced in Arma 3 dev v2.11.149751 and for security reasons is only effective in DevBranch; it does nothing in stable branch.

### `getCalculatePlayerVisibilityByFriendly` [A3 1.84]
- `getCalculatePlayerVisibilityByFriendly` -> `Boolean`
Returns true if visibility of player by friendly units is calculated.

### `getFieldManualStartPage` [A3 1.18]
- `getFieldManualStartPage display` -> `Array` (display: Display)
Returns array of the starting topic and hint the given field manual should display.

### `getMissionOptions` [A3 2.18]
- `getMissionOptions` -> `HashMap`
Returns various mission options

### `getMissionPath` [A3 1.96]
*Also in: Mission Information*
- `getMissionPath filename` -> `String` (filename: String)
Returns mission root plus the filename in a form of filepath to be used with commands requiring absolute path such as playSound3D, drawIcon3D, createSimpleObject, etc. Any leading "\" in the filename will be stripped as the mission root includes one already.

### `getObjectViewDistance` [A3 1.48]
*Also in: Environment*
- `getObjectViewDistance` -> `Array`
Gets the values of rendering distances of objects and shadows.

### `getPiPViewDistance` [EL | A3 2.08]
- `getPiPViewDistance` -> `Number`
Get the set PiP (Picture-in-Picture) view distance (that can be set by setPiPViewDistance).

### `getResolution` [A3 0.50]
*Also in: GUI Control - Positioning*
- `getResolution` -> `Array`
Returns an array containing all information about current client screen resolution. NOTE: **Arma 3:** **Render resolution** is not returned by this command. A sampling setting of **50%** means half of native width *and* half of native height, resulting in a render resolution of ***25%*** the original resolution. IMPORTANT: The engine default value for `fovTop` is **0.75** in case it is needed to calculate difference with custom FOV. NOTE: The `aspectRatio` is calculated as `fovLeft / fovTop` and should be the same as `screenW / screenH` for undistorted image if the FOV is custom. Some of the common values: | 16/9 | 16/10 | 5/4 | 4/3 | 16/9 triple screen | |---|---|---|---|---| | 1.777777(…) | 1.6 | 1.25 | 1.333333(…) | 5.333333(…) |

### `getShadowDistance` [A3 1.00]
*Also in: Environment*
- `getShadowDistance` -> `Number`
Gets the shadows rendering distance.

### `getStatValue` [A3 1.18]
- `getStatValue name` -> `Number` (name: String)
Returns value of the given stat. A list of possible StatNames can be found here: Arma 3: Stat Names

### `getSteamFriendsServers` [A3 2.00]
- `getSteamFriendsServers` -> `Array<Array<String>>`
Returns servers information of Steam friends currently playing the game.

### `getTerrainGrid` [A3 1.60]
*Also in: Environment*
- `getTerrainGrid` -> `Number`
A getter for setTerrainGrid, returns the current terrain grid.

### `getTextureInfo` [A3 2.06]
- `getTextureInfo texture` -> `Array` (texture: String)
- `getTextureInfo [texture, sizeH]` -> `Array` (texture: String, sizeH: Number) [since arma3 2.22]
Return texture information - resolution in pixels (mipmap level 0) and average colour. Multiply the pixel values by pixelW and pixelH to get screen coordinates.

### `getVideoOptions` [A3 2.12]
- `getVideoOptions` -> `HashMap`
Obtain the current system's video settings.

### `isAutotest` [A3 1.24]
- `isAutotest` -> `Boolean`
Returns true if game was started with autotest parameter

### `isFilePatchingEnabled` [A3 1.56]
*Also in: Diagnostic*
- `isFilePatchingEnabled` -> `Boolean`
Returns true if file patching is enabled otherwise false

### `isGameFocused` [A3 1.96]
- `isGameFocused` -> `Boolean`
Returns the state of game focus changed by pressing <kbd>Alt</kbd> + <kbd>↹ Tab</kbd> or similar action.

### `isGamePaused` [A3 1.96]
- `isGamePaused` -> `Boolean`
Returns the state of game simulation. Simulation can get paused by pressing <kbd>Alt</kbd> + <kbd>↹ Tab</kbd> or a system dialog opening (e.g. <kbd>Esc</kbd> menu). Simulation will not get paused if `-noPause` startup parameter is used. NOTE: onEachFrame event and `"EachFrame"` event handler continue to execute when the simulation is paused, which could result in undesired backlog. Use isGamePaused to skip loop if needed.

### `isPiPEnabled` [A3 0.50]
- `isPiPEnabled` -> `Boolean`
Returns whether Picture-In-Picture video option (Render to Texture) is enabled or not.

### `isStreamFriendlyUIEnabled` [A3 0.70]
- `isStreamFriendlyUIEnabled` -> `Boolean`
Returns the status of STREAM FRIENDLY UI setting in UI (OPTIONS >> GAME >> GENERAL >> STREAM FRIENDLY UI).

### `keyImage` [A3 0.50]
- `keyImage dikCode` -> `Structured Text` (dikCode: Number | String)
Returns a structured text, containing an image or name (if no image is found) of the button, on the keyboard, mouse or joystick, with the given code.

### `keyName` [A3 0.50]
- `keyName dikCode` -> `String` (dikCode: Number | String)
Returns the name of a button with extra quotation marks (on the keyboard, mouse or joystick) with the given code.

### `language` [A3 0.50]
- `language` -> `String`
Returns current game language.

### `libraryCredits` [A3 0.50]
- `libraryCredits` -> `Array`
Returns the credits for the libraries used by the game.

### `libraryDisclaimers` [A3 0.50]
- `libraryDisclaimers` -> `Array`
Returns the library disclaimers.

### `openSteamApp` [A3 1.78]
- `openSteamApp appID` -> `Boolean` (appID: Number)
Opens a Steam application, returns false if it was not possible to run the application.

### `openYoutubeVideo` [A3 1.22]
- `openYoutubeVideo youTubeUrl` -> `Boolean` (youTubeUrl: String)
Opens Steam overlay with given YT video. Video URL is the end part of the YT URL, starting with **watch?v=...**. If the user has Steam overlay disabled, the command will display appropriate message to the user and return false.

### `playMission` [A3 0.50]
- `playMission [campaign, mission, skipBriefing]` -> `Nothing` (campaign: String, mission: String | Config, skipBriefing?: Boolean)
The mission is launched (from the main menu).

### `playScriptedMission` [A3 0.50]
- `playScriptedMission [world, expression, config, ignoreChildWindow]` -> `Nothing` (world: String, expression: Code, config?: Config, ignoreChildWindow?: Boolean)
Load the given world, launch an empty mission, and execute the given expression. If provided, *config* can reference to the config entry, replacing Description.ext for this mission.

### `preprocessFile` [A3 0.50]
- `preprocessFile fileName` -> `String` (fileName: String)
Reads and processes the content of the specified file. Preprocessor is C-like, supports comments using `//` or `/*` and `*/` and PreProcessor Commands. Due to the hard-drive access this command executes and the lack of caching this command should not be used in time-critical script loops. WARNING: If the file you are loading is not prepared using UTF-8 encoding and contains some characters with codes > 127, they might convert incorrectly.

### `preprocessFileLineNumbers` [A3 0.50]
- `preprocessFileLineNumbers fileName` -> `String` (fileName: String)
Returns the preprocessed content of the given file. The preprocessor is C-like, it supports comments using /* */ and PreProcessor Commands. The preprocessor also adds a default debug entrypoint for compiler at the begining of script: `#line 1 "aFilename"` The **#line** keyword can be used in any script that are not preprocess, or with preprocess script with extra macro to protect reserverd sharp character. The format is: `#line <number> "<name>"` followed by new line. <number> could be only positive integer and <name> could be any name. This will be used only if an error occurs in the script. The error will contain the line: `File <filename>, line <linenumber>` where <filename> will be the <name> you set and <linenumber> will be <number> + how many lines it is from the **#line** line. If the error happened on the line right under **#line** it will add 0 to <number>, if on second line, it will add 1 etc. It is possible to use more than one **#line** keywords, but it seems having just one at the top for little script is enough to pinpoint position of the error easily. WARNING: If the file you are loading is not prepared using UTF-8 encoding and contains some characters with codes > 127, they might convert incorrectly

### `productVersion` [A3 0.50]
- `productVersion` -> `Array`
Returns the product's friendly name, identifier, version and build number. NOTE: **Arma 3:** The command has been upgraded to also returns branch identifier, whether or not the game was launched using mods, the platform and the architecture.

### `profileName` [A3 0.50]
- `profileName` -> `String`
Returns currently chosen user profile name. For Steam profile name see profileNameSteam.

### `profileNameSteam` [A3 1.46]
- `profileNameSteam` -> `String`
Returns name of the current Steam profile. For currently chosen user profile name see profileName

### `progressLoadingScreen` [EL | A3 0.50]
- `progressLoadingScreen progress` -> `Nothing` (progress: Number)
If loading screen is shown, sets progress bar to the given value (interval is from 0 to 1]). NOTE: **Arma 3:** The loading screen can be force-ended with the ENDLOAD cheat code.

### `requiredVersion` [A3 0.50]
- `requiredVersion version` -> `Boolean` (version: String)
Check if version of application is available. If the current version is older than the required one, a warning message is shown and false is returned. Version of format **Major.Minor**, e.g. **1.30**

### `reversedMouseY` [A3 0.50]
- `reversedMouseY` -> `Boolean`
Returns true if mouse vertical axe is inverted.

### `runInitScript` [EL | A3 0.50]
- `runInitScript` -> `Nothing`
Fades in mission screen and re-executes init.sqf and init.sqs scripts. In Eden Editor the code inside the "Init" mission attribute is executed.

### `saveJoysticks` [A3 0.50]
- `saveJoysticks` -> `Nothing`
Saves joysticks key mappings into the joysticks.cfg file. Engine add these joysticks to the Joystick Scheme mapping dialog in options controls section.

### `screenshot` [A3 1.60]
- `screenshot filename` -> `Boolean` (filename: String)
| Post-Process Effect | Active in<br>screenshot | |---|---| | ColorInversion | ✗ | | FilmGrain | ✗ | | ColorCorrections | ✗ | | DynamicBlur | ✓ | | WetDistortion | ✓ | | ChromaticAberration | ✓ | | RadialBlur | ✓ | | SSAO | Unknown | | Resolution | ✓ | Takes a screenshot of the 3D scene and saves it to the provided filename. - Only the 3D scene is captured, no GUI/cursor - Sampling is taken in consideration: a 200% sampling value on a 1920x1080 resolution takes a 3840x2160 screenshot - PNG is the only available format The file is saved in the *Screenshots* folder in the Profile directory. The folder is by default limited to **250 MB** to prevent abuse. To increase the limit, add the following line at the end of the profile file: `maxScreenShotFolderSizeMB = 2000; // 2 GB`

### `setArmoryPoints` [A3 0.50]
- `setArmoryPoints points` -> `Nothing` (points: Number)
Stores passed number into [USERNAME].ArmaXProfile file, where it assigns it as a value to *armoryPoints* entry. If entry doesn't exist, it is created.

### `setDetailMapBlendPars` [EL | A3 1.02]
- `setDetailMapBlendPars [fullDetail, noDetail]` -> `Nothing` (fullDetail: Number, noDetail: Number)
Sets the detail texture map blend pars. Allows for smooth transition between detailed and undetailed terrain texture at distance. - If *noDetail* > *fullDetail*, the texture detail will incur smooth transition in the area between the thresholds. - If *noDetail* <= *fullDetail*, there will be obvious visible edge between texture detail changes at *fullDetail* distance.

### `setFSMVariable` [A3 0.50]
- `handle setFSMVariable [name, value]` -> `Nothing` (handle: Number, name: String, value: Anything)
Set variable to given value in the variable space of given FSM. The FSM handle is the number returned by the execFSM command.

### `setMissionOptions` [EL | A3 2.18]
- `setMissionOptions options` -> `Nothing` (options: HashMap)
Sets various mission options. The options are automatically reset between missions and are saved/restored with the save system. Available Options: - IgnoreNoDamage: Boolean - (default false) true to filter out no change in damage from HandleDamage calls - IgnoreFakeHeadHit: Boolean - (default false) true to filter out FakeHeadHit context from HandleDamage calls - IgnoreUpsideDownDamage: Boolean - (default false) true to ignore some minor upside down damage accumulation for a helicopter - Arma 3 v2.20 SnakesCanOpenDoors: Boolean - (default false) true to revert to legacy behaviour when snakes would open doors when entering houses - Arma 3 v2.20 AIThinkOnlyLocal: Boolean - (default false) true to disable processing targetting data for remote AI units, knowsAbout, targets and similar commands will cease to work on remote units. For a gain in client performance because they no longer have to calculate all AI units. - Arma 3 v2.24 MapSymbolIsHiddenWithTheObject: Boolean - (default true) true to hide map symbol when terrain object is hidden. - Arma 3 v2.24 MapHideForests: Boolean - (default false) true to hide map symbols for forests. - Arma 3 v2.24 MapHideRockFormations: Boolean - (default false) true to hide map symbols for rock formations. - Arma 3 v2.24 MapHideTowns: Boolean - (default false) true to hide map symbols for towns. - Arma 3 v2.24 MapHideRoads: Boolean - (default false) true to hide map symbols for roads. - Arma 3 v2.24 MapHideRivers: Boolean - (default false) true to hide map symbols for rivers. - Arma 3 v2.24 MapHideSigns: Boolean - (default false) true to hide map icons for objects. - Arma 3 v2.24 MapHideSmallSigns: Boolean - (default false) true to hide map icons for trees, bushes, rocks. - Arma 3 v2.24 MapHideLocations: Boolean - (default false) true to hide map icons for trees, bushes, rocks. Providing a empty HashMap will reset all options to defaults.

### `setObjectViewDistance` [EL | A3 0.50]
*Also in: Environment*
- `setObjectViewDistance objectDistance` -> `Nothing` (objectDistance: Number)
- `setObjectViewDistance [objectDistance, shadowDistance]` -> `Nothing` (objectDistance: Number, shadowDistance: Number)
Sets the rendering distance of objects and shadows.

### `setPiPViewDistance` [EL | A3 2.08]
- `setPiPViewDistance distance` -> `Nothing` (distance: Number)
Set the PiP (Picture-in-Picture) view distance. This has no impact if PiP is disabled (see isPiPEnabled).

### `setShadowDistance` [EL | A3 0.50]
*Also in: Environment*
- `setShadowDistance value` -> `Nothing` (value: Number)
Sets the shadows rendering distance.

### `setStatValue` [A3 1.18]
- `setStatValue [name, value]` -> `Boolean` (name: String, value: Number)
Sets a value to a given stat. A list of possible StatNames can be found here: Arma 3: Stat Names Its important to note that most Stats are restricted to scripts and missions in certain paths. For example "ExpWarlockDown" is restricted to scripts in any subdirectory of `"a3\Missions_F_Exp\Campaign\Missions\"`

### `setSystemOfUnits` [EL | A3 0.50 | BROKEN]
*Also in: Broken Commands*
- `setSystemOfUnits value` -> `Nothing` (value: Number)
Set system of units. This will only impact gauges from advanced flight model. IMPORTANT: This command is buggy: any value other than 0 (metric) will display both units at the same time.

### `setTerrainGrid` [EL | A3 0.50]
*Also in: Environment*
- `setTerrainGrid grid` -> `Nothing` (grid: Number)
Sets the desired terrain resolution in meters.

### `setViewDistance` [EL | A3 0.50]
*Also in: Environment*
- `setViewDistance distance` -> `Nothing` (distance: Number)
Set rendering distance. Setting view distance to <= 0 resets the value to the client's options (set in `Options → Video → General → Visibility → Overall`). NOTE: In previous versions, client's max view distance was limited by the server's view distance. IMPORTANT: View distance also defines the maximum distance between a unit and any other unit they can know about. Higher view distance will involve more AI simulation cycles for every unit, which causes low performance. See Arma 3: Performance Optimisation. | Game | min. scripted | min. UI | default | max. UI | max. scripted | |---|---|---|---|---|---| | Arma 3 | 200 | 500 | **1600** | 12000 | 40000 | | Arma 2: Operation Arrowhead | 200 | 500 | **2500** | 10000 | 15000 | | Arma 2 | 200 | 500 | **3000** | 10000 | 15000 | | Armed Assault | 200 | 500 | **1200** | 10000 | 15000 | | Operation Flashpoint | 500 | 500 | **900** | 5000 | 5000 |

### `startLoadingScreen` [A3 0.50]
- `startLoadingScreen [text, resource]` -> `Nothing` (text: String, resource?: String)
Shows loading screen with the given text, using the given resource. While loading screen is shown, simulation and scene drawing is disabled, user control is disabled, mouse cursor is hidden, scripts run at full speed (50ms per frame instead of 3ms per frame for Scheduled Scripts). NOTE: By default, startLoadingScreen will use "RscDisplayNotFreeze" resource. A custom resource can be defined in Description.ext, and a full black background will be used by default - the following controls are supported by the engine: - idc = 101 - text (type = 0) or picture (type = 48). The text will be set to the value provided by the command argument. - idc = 103 - progress (type = 8) or animated texture (type = 45). This control indicates global hardcoded mission loading progress and is useless after the mission is loaded. - idc = 104 - progress (type = 8). This control's progress is initially set to 0 and can be manipulated with progressLoadingScreen command. Resource can be defined in Description.ext; it must NOT be defined as `RscTitles`! `// basic defines - pre "import" keyword in v2.02 class RscText { type = 0; id...` WARNING: - The loading screen does **not** end by itself and absolutely needs a call to endLoadingScreen command - Game simulation is disabled during Loading Screen operation (at least in single player): - do **not** use the sleep command between startLoadingScreen and endLoadingScreen as **it may freeze the game** - use uiSleep instead - waitUntil *can* be used to wait for variable initialisation or script loading NOTE: **Arma 3:** - Use BIS_fnc_startLoadingScreen to prevent potential usage conflicts. - The loading screen can be force-ended with the ENDLOAD cheat code.

### `steamGameRecordingEvent` [A3 2.20]
- `steamGameRecordingEvent parameters` -> `String` (parameters: Array)
Triggers a [Steam Timeline](https://partner.steamgames.com/doc/features/timeline) event within the [Game Recording](https://store.steampowered.com/gamerecording) feature. Read Arma 3: Steam Game Recording for more information and a list of all available event icons.

### `supportInfo` [A3 0.50]
- `supportInfo mask` -> `Array<String>` (mask: String)
Creates a list of supported operators and type. Each field of array has the format: "x:name" Where x can be: - 't' - type - 'n' - nullar operator - 'u' - unary operator - 'b' - binary operator. 'name' is the operator or type name (in case operator, type of input operands is included). *mask* parameter can be an empty string, or one of field. In this case, function returns empty array, if operator is not included in the list. Limited wildcard support is available. Type *x* may be replaced with ***, meaning all types. For the *mask* partial match may be used, like *abc**, meaning any operators starting with 'abc' are reported, for example: - `""` - list all types and commands - `"t:*"` - list all types - `"*:<command>*"` - list all entries for script *<command>* - Arma 3 v2.00 `"i:<command>"` - extended information about script *<command>*, Array of Array of Strings in format: [type, lowerCaseName, camelCaseName, description, example, result, resultType, leftArgType, rightArgType, Arma 3 v2.02 syntax] NOTE: `"i:*"` is not a wildcard but returns information about the multiplication operator instead.

### `systemOfUnits` [A3 0.50]
- `systemOfUnits` -> `Number`
Returns the currently selected system of units. - 0: Metric - 1: Mixed (ground vehicles use Metric / air vehicles use Imperial) - 2: Imperial

### `useAIOperMapObstructionTest` [A3 1.64 | diag]
- `useAIOperMapObstructionTest state` -> `Nothing` (state: Boolean)
Toggle secondary obstruction test on road paths.

### `viewDistance` [A3 0.50]
*Also in: Environment*
- `viewDistance` -> `Number`
Returns the rendering distance.

### `webRequest` [A3 2.24 | dev]
- `webRequest request` -> `Script Handle` (request: HashMap)
Create a web request returning an SQF promise, allowing communication with web servers in game. NOTE: See WebAPI for a full tutorial.

**Also in this group:** `currentNamespace` *(see Namespaces)*, `setHorizonParallaxCoef` *(see Camera Control)*, `squadParams` *(see Object Manipulation)*, `unlockAchievement` *(see Broken Commands)*


## Team Switch

### `addSwitchableUnit` [A3 0.50]
- `addSwitchableUnit unit` -> `Nothing` (unit: Object)
Adds a unit to the list of units available for Team Switch. Units marked as playable in editor are automatically switchable. This command adds non-playable unit into array of switchableUnits and makes them available for teamSwitch. **Singleplayer only!**

### `enableTeamSwitch` [A3 0.50]
- `enableTeamSwitch enable` -> `Nothing` (enable: Boolean)
Enable / disable Team Switch. The default setting is enabled.

### `onTeamSwitch` [A3 0.50 | DEPRECATED]
*Also in: Event Handlers*
- `onTeamSwitch commandset` -> `Nothing` (commandset: String | Code)
Defines an action performed when the team switch is finished. Commandset receives the following special variables: *_from* object previous unit, *_to* object current unit. Consecutive use of onTeamSwitch command will overwrite previously set commandset. IMPORTANT: This command is deprecated. Since **Arma 3** *v1.57* a stackable version of this EH is available: TeamSwitch NOTE: When player switches and leaves behind AI unit, you need to enable "TeamSwitch" AI on it (with `onTeamSwitch { _from enableAI "TeamSwitch" };`) so that the unit continues with waypoints.

### `removeSwitchableUnit` [A3 0.50]
*Also in: Multiplayer*
- `removeSwitchableUnit unitName` -> `Nothing` (unitName: Object)
Remove a unit from the list of units available for Team Switch.

### `teamSwitch` [A3 0.50]
- `teamSwitch` -> `Nothing`
Invoke the Team Switch dialog (force it even when conditions are not met). There has to be at least one playable unit for team switch to work, and for this command to work in MP, respawn type in description.ext should be 5 (SIDE). NOTE: When player switches and leaves behind AI unit, you need to enable "TeamSwitch" AI on it `_unit enableAI "TeamSwitch"` so that the unit continues with waypoints.

### `teamSwitchEnabled` [A3 0.50]
- `teamSwitchEnabled` -> `Boolean`
Check if Team Switch is currently enabled. Team Switch is enabled by default.

**Also in this group:** `onBriefingTeamSwitch` *(see Briefing)*, `switchableUnits` *(see Multiplayer)*


## Teams

### `addResources` [AG EL | A3 0.50]
- `teamMember addResources [resource1, resource2, ...]` -> `Nothing` (teamMember: Team Member, resourceN: String)
Adds resources to a team member.

### `addTeamMember` [AL EL | A3 0.50]
- `team addTeamMember member` -> `Nothing` (team: Team Member, member: Team Member)
Add given member to given team. Effect is local, unless both member and team are local to PC on which command is executed, then effect is global. The same Team Member can be member of several different teams at the same time.

### `agent` [A3 0.50]
- `agent teamMember` -> `Object` (teamMember: Team Member)
Return a person for a given agent.

### `agents` [A3 0.50]
*Also in: Object Detection*
- `agents` -> `Array<Team Member>`
Return a list of agents in the current mission.

### `createTeam` [A3 0.50]
- `createTeam [type, name]` -> `Team Member` (type: String, name: String)
Creates a Team and names it.

### `deleteResources` [AG EL | A3 0.50]
- `teamMember deleteResources resources` -> `Nothing` (teamMember: Team Member, resources: Array<String>)
Delete (unregister) resources of the team member. Resources are deleted in the order they were added. Case insensitive.

### `deleteTeam` [A3 0.50]
- `deleteTeam team` -> `Nothing` (team: Team Member)
Destroy given team.

### `isAgent` [A3 0.50]
- `isAgent teamMember` -> `Boolean` (teamMember: Team Member)
Check if team member is an agent.

### `members` [A3 0.50]
- `members team` -> `Array` (team: Team Member)
Return a list of members in given team.

### `removeTeamMember` [AL EL | A3 0.50]
- `team removeTeamMember member` -> `Nothing` (team: Team Member, member: Team Member)
Remove given member from given team. Effect is local, unless both member and team are local to PC on which command is executed, then effect is global.

### `resources` [AG EL | A3 0.50]
- `resources member` -> `Array` (member: Team Member)
Returns the resources of a team member. Results are local to the PC on which command was executed.

### `setLeader` [AL EL | A3 0.50]
- `team setLeader leader` -> `Nothing` (team: Team Member, leader: Team Member)
IMPORTANT: To set a Group leader, see selectLeader. Set the leader of the given Team. Effect is local, unless both leader unit and team are local to PC on which command is executed, then effect is global.

### `teamMember` [A3 0.50]
- `teamMember person` -> `Team Member` (person: Object)
Return an agent for given person.

### `teamMemberNull` [A3 0.50]
- `teamMemberNull` -> `Team Member`
A non-existent Team Member. To compare non-existent team members use isNull or isEqualTo: `teamMemberNull == teamMemberNull; // false isNull teamMemberNull; // true tea...`

### `teamName` [A3 0.50]
- `teamName team` -> `String` (team: Team Member)
Return a name of given team.

### `teams` [A3 0.50]
- `teams` -> `Array<Team Member>`
Return a list of teams in the current mission.

### `teamType` [A3 0.50]
- `teamType team` -> `String` (team: Team Member)
Returns a type of given team.

**Also in this group:** `createTask` *(see Briefing)*, `currentTasks` *(see Briefing)*, `registeredTasks` *(see Briefing)*, `registerTask` *(see Briefing)*, `sendTask` *(see Briefing)*


## Time

### `accTime` [A3 0.50]
- `accTime` -> `Number`
Returns the current simulation acceleration factor.

### `estimatedEndServerTime` [A3 0.50]
*Also in: Mission Information, Multiplayer*
- `estimatedEndServerTime` -> `Number`
Estimated end of MP game in seconds converted to serverTime.

### `estimatedTimeLeft` [EG SE | A3 0.50]
*Also in: Mission Information, Multiplayer*
- `estimatedTimeLeft seconds` -> `Nothing` (seconds: Number)
Sets the estimated time left in the game that is shown in the "Game in progress" screen or in the master browser. NOTE: This command will force the server to broadcast serverTime to all clients without waiting for the next broadcast window (usually every 5 minutes).

### `serverTime` [EG | A3 0.50]
*Also in: Mission Information, Multiplayer*
- `serverTime` -> `Number`
Returns the time since latest server (re)start in seconds. IMPORTANT: The time returned is different to the time returned by time and diag_tickTime commands on server. NOTE: Known issues before Arma 3 v1.86: both server and clients showed the same value when synced, but the only time it was not synced was on the server, right after server restart and only for the first 300 seconds. Client-side it was synced from the start.

### `setAccTime` [A3 0.50]
- `setAccTime accFactor` -> `Nothing` (accFactor: Number)
Set simulation acceleration coefficient. May also be used to slow time in cutscenes.

### `setTimeMultiplier` [EG SE | A3 1.26]
*Also in: Mission Information, Environment*
- `setTimeMultiplier value` -> `Nothing` (value: Number)
Sets a time multiplier for in-game time. The command range is capped at 0.1 - 120 to avoid performance problems.

### `skipTime` [SE | A3 0.50]
*Also in: Environment*
- `skipTime duration` -> `Nothing` (duration: Number)
Jumps the specified number of hours forward or backward. The time of day and tides are adjusted, but no changes are made to any units. If present, the lower level of clouds instantly jump to the position they would be in if time had passed normally.

### `systemTime` [A3 2.00]
- `systemTime` -> `Array<Number>`
Returns system time.

### `systemTimeUTC` [A3 2.00]
- `systemTimeUTC` -> `Array`
Returns systemTime according to **U**niversal **T**ime **C**oordinated time scale.

### `time` [A3 0.50]
*Also in: Mission Information*
- `time` -> `Number`
Returns time elapsed since mission started (in seconds). The value is different on each client. If you need unified time, use serverTime. Unlike uiTime the time stops when game is paused.

### `timeMultiplier` [A3 1.26]
*Also in: Mission Information, Environment*
- `timeMultiplier` -> `Number`
Returns the value set with setTimeMultiplier.

### `uiTime` [A3 2.20]
*Also in: Mission Information*
- `uiTime` -> `Number`
Returns UI time elapsed since mission started (in seconds). Unlike time the uiTime does not stop when game is paused.

**Also in this group:** `dayTime` *(see Environment)*, `diag_deltaTime` *(see Diagnostic)*, `diag_tickTime` *(see Diagnostic)*


## Triggers

### `createTrigger` [A3 0.50]
- `createTrigger [type, position, makeGlobal]` -> `Object` (type: String, position: Position2D | Position3D | Object, makeGlobal?: Boolean=true)
Creates a trigger of the given type and at the given position. The type must be a class name in *CfgNonAIVehicles* or *CfgVehicles* with `simulation = detector`. An array containing all units that have activated the trigger is available via `list triggerobj`. Since triggers are **Objects**, commands such as getPosASL, setPosASL, deleteVehicle etc. work on them. IMPORTANT: Triggers are always created on the road surface (AGL) at provided x, y coordinates. The z param is ignored. In order to place the trigger with a custom z, use a 'setPosXXX' command after trigger creation. NOTE: Since Arma 3 v1.54 triggers can be disabled/enabled using enableSimulation command. Triggers are created with default parameters: - `a`: 50 - `b`: 50 - `c`: -1 - `angle`: 0 - `rectangular`: false - `activationBy`: None - `activationType`: Present - `repeating`: false - `timeoutMin`: 0 - `timeoutMid`: 0 - `timeoutMax`: 0 - `interruptable`: true - `type`: None - `text`: "" - `name`: "" - `expCond`: "this" - `expActiv`: "" - `expDesactiv`: "" - Arma 3 v1.98 `interval`: 0.5

### `inArea` [A3 1.58]
*Also in: Markers, Locations, Positions*
- `position inArea area` -> `Boolean` (position: Object | Position2D | Position3D | PositionAGL, area: Object | String | Location)
- `position inArea [center, a, b, angle, isRectangle, c, usePosWorld]` -> `Boolean` (position: Object | Position, center: Position2D | Position3D | Object | Group, a: Number, b: Number, angle?: Number=0, isRectangle?: Boolean=false, c?: Number=-1 (unlimited), usePosWorld?: Boolean=false)
Checks whether given position or object is inside given area. Use inAreaArray to check multiple positions/objects within area. IMPORTANT: By default all positions given as Array or as objects are treated as PositionAGL. Since Arma 3 v2.20 there is an option to force them to PositionWorld format. NOTE: This command also supports hexagon area which can be created from ellipse when both a and b are negative. Hexagon ellipses are also supported by both marker creation and drawEllipse.

### `inAreaArray` [A3 1.66]
*Also in: Markers, Locations, Positions*
- `positions inAreaArray area` -> `Array<Object | Position>` (positions: Array<Object | Position>, area: Object | Location | String)
- `positions inAreaArray [centre, a, b, angle, isRectangle, c, usePosWorld]` -> `Array<Object | Position>` (positions: Array<Object | Position>, centre: Position2D | PositionAGL | Object | Group, a: Number, b: Number, angle?: Number=0, isRectangle?: Boolean=false, c?: Number=-1: unlimited, usePosWorld?: Boolean=false)
- `positions inAreaArray [pos1, pos2, pos3,...]` -> `Array<Object | Position>` (positions: Array<Object | Position>, posN: Position) [since arma3 2.20]
Returns given list of Objects and/or Positions that are in the given area, area defined by a trigger, marker, location or array. IMPORTANT: By default all positions given as Array or as objects are treated as PositionAGL. Since Arma 3 v2.20 there is an option to force them to PositionWorld format.

### `inAreaArrayIndexes` [A3 2.14]
*Also in: Markers, Locations, Positions, Groups*
- `positions inAreaArrayIndexes area` -> `Array<Number>` (positions: Array<Object | Position>, area: Object | Location | String)
- `positions inAreaArrayIndexes [centre, a, b, angle, isRectangle, c, usePosWorld]` -> `Array<Number>` (positions: Array<Object | Position>, centre: Position | Object | Group, a: Number, b: Number, angle?: Number=0, isRectangle?: Boolean=false, c?: Number=-1: unlimited, usePosWorld?: Boolean=false)
- `positions inAreaArrayIndexes [pos1, pos2, pos3,...]` -> `Array<Number>` (positions: Array<Object | Position>, posN: Position)
Returns indices of positions that are within the provided area. IMPORTANT: Unlike inAreaArray, all positions sent to this command are treated as PositionASL but the center as PositionAGL. IMPORTANT: Since Arma 3 v2.20 this command is fully compatible with inAreaArray, i.e by default all positions given as Array or as objects are treated as PositionAGL. There is also an option to force them to PositionWorld format.

### `list` [AG EL | A3 0.50]
- `list trigger` -> `Nothing | Array<Object>` (trigger: Object)
List of units that would activate given Trigger. It returns nothing before the simulation started, i.e. in (undelayed) init.sqf files. Returns a **pointer** to the trigger's list after the simulation started. Since this is just a *reference* this means that the value in your local variable will change as the content of the trigger area changes. To permanently copy the returned list to a different variable, use `_mylist = +(list triggerOne)`. The second example can be used inside the trigger (in that case, no need to name your trigger). The list returned for trigger of type "Not present" is the same as that returned for type "present". IMPORTANT: While the command can query any trigger, local or remote, the result will be only for the trigger condition set on the local client. See createTrigger for more info.

### `setEffectCondition` [A3 0.50]
- `trigger setEffectCondition statement` -> `Nothing` (trigger: Object, statement: String)
- `waypoint setEffectCondition statement` -> `Nothing` (waypoint: Waypoint, statement: String)
The statement is executed when the trigger or waypoint is activated and the effects are launched depending on the result. - If the result is a boolean and true, the effect is launched. - If the result is an object, the effect is launched if the result is the player or the player vehicle. - If the result is an array, the effect is launched if the result contains the player or the player vehicle.

### `setRadioMsg` [EL | A3 0.50]
*Also in: Interaction*
- `index setRadioMsg text` -> `Nothing` (index: Number, text: String)
Sets radio trigger menu title text (0 -> 0 -> map radio). Use "NULL" to disable radio slot. Use "" to restore default title. NOTE: The same effect could be achieved by using setTriggerText (see Example 2)

### `setTitleEffect` [A3 0.50]
*Also in: Waypoints*
- `triggerOrWaypoint setTitleEffect [type, effect, text]` -> `Nothing` (triggerOrWaypoint: Object | Waypoint, type: String, effect: String, text: String)
Defines the title effect to show on activation via [Type, Effect, Text] where 'Type' The title effect does not disappear on deactivation, this should be done manually if required.

### `setTriggerActivation` [AG EL | A3 0.50]
- `trigger setTriggerActivation [by, type, repeating, persistent]` -> `Nothing` (trigger: Object, by: String, type: String, repeating: Boolean, persistent?: Boolean=true)
Defines the trigger activation type. See ArmA:Mission Editor - Triggers for a thorough overview of triggers and its fields for activation, effects, etc.

### `setTriggerArea` [AG EL | A3 0.50]
- `trigger setTriggerArea [a, b, angle, isRectangle, c]` -> `Nothing` (trigger: Object, a: Number, b: Number, angle: Number, isRectangle: Boolean, c?: Number=-1)
Defines the area monitored by the given trigger. The area could be either rectangular or elliptical. NOTE: Just like with a and b dimensions, c dimension will alter area in opposite directions from the trigger position along z axis. Therefore if the trigger position is on the surface, half of the trigger area will be above the surface and half below. To place the whole area above the surface, adjust trigger position (move it up c meters). If c is not specified or <= 0, the trigger's height is considered infinite like 2D triggers.

### `setTriggerInterval` [AG EL | A3 1.98]
- `trigger setTriggerInterval interval` -> `Nothing` (trigger: Object, interval: Number)
Sets the interval in seconds for trigger condition check. NOTE: Triggers are configured to check condition approx. every 0.5 second by default. This command allows either to slow down or to speed up default check interval per trigger. Setting interval to 0 will make the trigger check its condition every frame. However, when trigger is attached to some object, the trigger will inherit the simulation frequency of the object it is attached to. This command cannot change the interval of the attached trigger. The trigger can also be "frozen" with enableSimulation command.

### `setTriggerStatements` [AG EL | A3 0.50]
- `trigger setTriggerStatements [condition, activation, deactivation]` -> `Nothing` (trigger: Object, condition: String, activation: String, deactivation: String)
Defines trigger condition, activation and deactivation statements. Trigger condition has to return Boolean. true will activate the trigger, false will deactivate it (only if activation is set to repeat). thisList returns the same result as list command, which includes all entities in the trigger area that are capable of activating the trigger. Dead entities are excluded as well as crew in vehicles, vehicles themselves are included.

### `setTriggerText` [AG EL | A3 0.50]
- `trigger setTriggerText text` -> `Nothing` (trigger: Object, text: String)
Sets the text label attached to the trigger object. This is used for example as a radio slot label for radio activated triggers.

### `setTriggerTimeout` [AG EL | A3 0.50]
- `trigger setTriggerTimeout [min, mid, max, interruptable]` -> `Nothing` (trigger: Object, min: Number, mid: Number, max: Number, interruptable: Boolean)
Defines the time between condition satisfaction and trigger activation (randomly from min to max, with an average value mid). If the last argument is true, the condition must be fullfilled all the time. For a normal trigger, *min*, *mid* and *max* are used to generate random duration according to [Gaussian Distribution](https://en.wikipedia.org/wiki/Normal_distribution) (ref: Technically, it is a rescaled [Bates distribution](https://en.wikipedia.org/wiki/Bates_distribution) with n = 4. The distribution is split in two at its midpoint and scaled linearly such that its maximum lies at the specified midpoint.). For a "Seized" type of trigger, the duration value is generated using side ruling power

### `setTriggerType` [AG EL | A3 0.50]
- `trigger setTriggerType action` -> `Nothing` (trigger: Object, action: String)
Sets the type of action processed by the trigger after activation (no action, a waypoints switch or an end of mission): - `"NONE"` - `"EAST G"` - Guarded by OPFOR - (It is better to use createGuardedPoint instead) - `"WEST G"` - Guarded by BLUFOR - (It is better to use createGuardedPoint instead) - `"GUER G"` - Guarded by Independent - (It is better to use createGuardedPoint instead) - `"SWITCH"` - Switch waypoints/break loop (see Triggers) - `"END1"` - End #1 - `"END2"` - End #2 - `"END3"` - End #3 - `"END4"` - End #4 - `"END5"` - End #5 - `"END6"` - End #6 - `"LOOSE"` - (Meant to say LOSE but is misspelt in the game engine). - `"WIN"` - (Not in editor. Valid enum name but when set, defaults to `"END1"`)

### `synchronizedTriggers` [A3 0.50]
- `synchronizedTriggers waypoint` -> `Array<Object>` (waypoint: Waypoint)
Returns the list of triggers synchronized with a given waypoint.

### `synchronizeTrigger` [A3 0.50]
*Also in: Waypoints*
- `trigger synchronizeTrigger waypoints` -> `Nothing` (trigger: Object, waypoints: Array<Waypoint>)
Synchronizes the trigger with zero or more waypoints.

### `triggerActivated` [AG | A3 0.50]
- `triggerActivated trigger` -> `Boolean` (trigger: Object)
Returns true if the trigger has been activated.

### `triggerActivation` [AG | A3 0.50]
- `triggerActivation trigger` -> `Array` (trigger: Object)
Returns trigger activation. IMPORTANT: The trigger could be local or remote but the result returned by this command will be for the trigger activation set up locally on the client that executed the command. See createTrigger for more info.

### `triggerArea` [AG | A3 0.50]
- `triggerArea trigger` -> `Array` (trigger: Object)
Returns currently monitored trigger area. Since Arma 3 v1.60, the command returns 3rd dimension for the monitored area. If height is not set, the value for it would be -1. IMPORTANT: The trigger could be local or remote but the result returned by this command will be for the trigger area set up locally on the client that executed the command. See createTrigger for more info.

### `triggerAttachedVehicle` [AG | A3 0.50]
- `triggerAttachedVehicle trigger` -> `Object` (trigger: Object)
Returns vehicle attached to the trigger (for example using triggerAttachVehicle). IMPORTANT: The trigger could be local or remote but the result returned by this command will be for the vehicle attached locally on the client that executed the command. See createTrigger for more info.

### `triggerAttachObject` [A3 0.50]
- `triggerName triggerAttachObject objectId` -> `Nothing` (triggerName: Object, objectId: Number)
Assigns a static object to the trigger. The activation source is changed to "STATIC".

### `triggerAttachVehicle` [AG EL | A3 0.50]
- `triggerName triggerAttachVehicle objects` -> `Nothing` (triggerName: Object, objects: Array<Object>)
Specifies the entity which will activate the selected trigger. - If **[]** is given, the trigger is decoupled from the assigned vehicle (example 2). - If the activation source is **"VEHICLE"**, **"GROUP"**, **"LEADER"** or **"MEMBER"**, it is changed to **"NONE"**. - If **[vehicle]** is given, the trigger is coupled to the vehicle or its group. - When the source is **"GROUP"**, **"LEADER"** or **"MEMBER"**, it is coupled to the group, otherwise it is coupled to the vehicle and the source is changed to **"VEHICLE"**.

### `triggerInterval` [AG | A3 1.98]
- `triggerInterval trigger` -> `Number` (trigger: Object)
Returns trigger condition check frequency in seconds. IMPORTANT: The trigger could be local or remote but the result returned by this command will be for the trigger interval set up locally on the client that executed the command. See createTrigger for more info.

### `triggerStatements` [AG | A3 0.50]
- `triggerStatements trigger` -> `Array` (trigger: Object)
Returns trigger statements.

### `triggerText` [AG | A3 0.50]
- `triggerText trigger` -> `String` (trigger: Object)
Returns trigger text.

### `triggerTimeout` [AG | A3 0.50]
- `triggerTimeout trigger` -> `Array` (trigger: Object)
Returns trigger timeout. IMPORTANT: The trigger could be local or remote but the result returned by this command will be for the trigger timeout set up locally on the client that executed the command. See createTrigger for more info.

### `triggerTimeoutCurrent` [AG | A3 1.08]
- `triggerTimeoutCurrent trigger` -> `Number` (trigger: Object)
Returns current timeout of the given trigger or -1 if countdown is not in progress. IMPORTANT: The trigger could be local or remote but the result returned by this command will be for the current trigger timeout local to the client that executed the command. See createTrigger for more info.

### `triggerType` [AG | A3 0.50]
- `triggerType trigger` -> `String` (trigger: Object)
Returns the trigger type. IMPORTANT: The trigger could be local or remote but the result returned by this command will be for the trigger type set up locally on the client that executed the command. See createTrigger for more info.

**Also in this group:** `setMusicEffect` *(see Sounds)*, `setSoundEffect` *(see Sounds)*, `synchronizedWaypoints` *(see Waypoints)*, `synchronizeWaypoint` *(see Waypoints)*


## Turrets

### `addMagazinesTurret` [AL EG | A3 2.20]
- `vehicle addMagazinesTurret [magazineName, turretPath, quantity]` -> `Nothing` (vehicle: Object, magazineName: String, turretPath: Turret Path, quantity: Number)
Adds given number of a magazine to the given turret. Use turret path `[-1]` for driver's turret.

### `addMagazineTurret` [AL EG | A3 0.50]
- `vehicle addMagazineTurret [magazineName, turretPath, ammoCount]` -> `Nothing` (vehicle: Object, magazineName: String, turretPath: Turret Path, ammoCount?: Number=0)
Adds a magazine to the turret. Use turret path `[-1]` for driver's turret. IMPORTANT: Invalid combinations may be created by using this command, for example by adding 20 grenades. In these cases, behaviour is undefined.

### `addWeaponTurret` [AL EG | A3 1.32]
- `vehicle addWeaponTurret [weaponName, turretPath]` -> `Nothing` (vehicle: Object, weaponName: String, turretPath: Turret Path)
Adds a weapon to the turret. Use turret path [-1] for driver's turret.

### `allTurrets` [A3 1.34]
- `allTurrets vehicle` -> `Array<Turret Path>` (vehicle: Object)
- `allTurrets [vehicle, includeFFV]` -> `Array<Turret Path>` (vehicle: Object, includeFFV: Boolean)
Returns array of available turret paths from vehicle object. NOTE: - to look up turrets from config, use BIS_fnc_allTurrets - to get config from turret path, use BIS_fnc_turretConfig

### `assignAsTurret` [A3 0.50]
- `unit assignAsTurret [vehicle, turretPath]` -> `Nothing` (unit: Object, vehicle: Object, turretPath: Turret Path)
Assigns the soldier to turret. NOTE: See AI Group Vehicle Management for more information.

### `currentMagazineDetailTurret` [A3 1.12]
- `vehicle currentMagazineDetailTurret turretPath` -> `String` (vehicle: Object, turretPath: Turret Path)
Returns the class name of currently used magazine on specified turret. Use turret path [-1] for driver's turret. Note that a turret is not loaded until unit enters it, so this command will return "".

### `currentMagazineTurret` [A3 1.12]
- `vehicle currentMagazineTurret turretPath` -> `String` (vehicle: Object, turretPath: Turret Path)
Returns the name of the type of the currently using magazine on specified turret. Use turret path [-1] for driver's turret. Note that a turret is not loaded until unit enters it, so this command will return "".

### `currentWeaponTurret` [A3 1.12]
- `vehicle currentWeaponTurret turretPath` -> `String` (vehicle: Object, turretPath: Turret Path)
Returns the name of the currently selected weapon on specified turret. Use turret path [-1] for driver's turret.

### `enablePersonTurret` [A3 1.34]
- `vehicle enablePersonTurret [turretPath, enable]` -> `Nothing` (vehicle: Object, turretPath: Turret Path, enable: Boolean)
Enables or disables firing from a vehicle cargo position. To get the turret path use assignedVehicleRole or getCargoIndex command.

### `getTurretLimits` [AG | A3 2.12]
- `vehicle getTurretLimits turret` -> `Array` (vehicle: Object, turret: Turret Path)
Returns the rotation and elevation limits for the given turret.

### `getTurretOpticsMode` [AL | A3 2.10]
- `getTurretOpticsMode obj` -> `Number` (obj: Object)
- `obj getTurretOpticsMode turretPath` -> `Number` (obj: Object, turretPath: Turret Path)
Get the current optics mode of the optics in the turret occupied by the specified unit. The alternative syntax allows a vehicle and turret path to be specified without needing a unit. Optic modes refer to the different fields of view (FOV) or zoom levels of an optic.

### `lockedTurret` [A3 0.50]
- `vehicle lockedTurret turretPath` -> `Boolean` (vehicle: Object, turretPath: Turret Path)
Check whether gunner position of the vehicle turret is locked.

### `lockTurret` [AL EG | A3 0.50]
- `vehicle lockTurret [turretPath, lock]` -> `Nothing` (vehicle: Object, turretPath: Turret Path, lock: Boolean)
Lock the gunner position of the vehicle turret. This command will remove user "get in" action (not "get out") but will also stop player getting into vehicle via script commands unlike lock command.

### `magazinesAllTurrets` [AG | A3 1.52]
- `magazinesAllTurrets vehicle` -> `Array<Array>` (vehicle: Object)
- `magazinesAllTurrets [vehicle, excludePersonTurrets]` -> `Array<Array>` (vehicle: Object, excludePersonTurrets: Boolean) [since arma3 2.08]
Returns all magazines (including empty) from all vehicle turrets (including driver turret [-1]) and their ammo counts. Since Arma 3 v2.08.148327 it is possible to exclude person turrets from returned results.

### `magazinesTurret` [AG | A3 0.50]
- `vehicle magazinesTurret turretPath` -> `Array<String>` (vehicle: Object, turretPath: Turret Path)
- `vehicle magazinesTurret [turretPath, includeEmpty]` -> `Array<String>` (vehicle: Object, turretPath: Turret Path, includeEmpty?: Boolean=true) [since arma3 2.02]
Returns all magazines of given turret. Use turret path [-1] for driver's turret. Alternatively, use magazinesAllTurrets. NOTE: When main syntax is used, command excludes empty magazines for driver turret [-1] but returns empty magazines for all the other turrets.

### `magazineTurretAmmo` [A3 1.34]
- `vehicle magazineTurretAmmo [magazineClass, turretPath]` -> `Number` (vehicle: Object, magazineClass: String, turretPath: Turret Path)
Returns ammo count of given magazine from given turret (see setMagazineTurretAmmo for more info)

### `moveInTurret` [AL EG | A3 0.50]
- `unitName moveInTurret [vehicle, turretPath]` -> `Nothing` (unitName: Object, vehicle: Object, turretPath: Turret Path)
Moves the soldier into the vehicle's turret. (Immediately, without animation). NOTE: See AI Group Vehicle Management for more information. IMPORTANT: If the unit is already in a vehicle, nothing will happen. You should use moveOut to move the unit out of his vehicle before trying to move him into a new (or same) vehicle.

### `removeAllMagazinesTurret` [AL EG | A3 2.20]
- `vehicle removeAllMagazinesTurret turretPath` -> `Nothing` (vehicle: Object, turretPath: Turret Path)
Removes all magazines from the given turret or from all turrets. Use turret path [-1] for driver's turret or [] for all turrets.

### `removeMagazinesTurret` [AL EG | A3 0.50]
- `vehicle removeMagazinesTurret [magazineName, turretPath]` -> `Nothing` (vehicle: Object, magazineName: String, turretPath: Turret Path)
Removes all magazines of the given type from given vehicle. Use turret path [-1] for driver's turret.

### `removeMagazineTurret` [AL EG | A3 0.50]
- `vehicle removeMagazineTurret [magazineName, turretPath]` -> `Nothing` (vehicle: Object, magazineName: String, turretPath: Turret Path)
Removes the magazine from the turret. Use turret path [-1] for driver's turret. Note: you may create invalid combinations by using this function. When doing so, application behaviour is undefined.

### `removeWeaponTurret` [AL EG | A3 1.32]
- `vehicle removeWeaponTurret [weaponName, turretPath]` -> `Nothing` (vehicle: Object, weaponName: String, turretPath: Turret Path)
Removes weapon from the turret. Use turret path [-1] for driver's turret.

### `selectWeaponTurret` [A3 1.12]
- `vehicle selectWeaponTurret [weapon, turretPath, muzzle, firemode]` -> `Nothing` (vehicle: Object, weapon: String, turretPath: Turret Path, muzzle?: String, firemode?: String)
Selects the given weapon on the specified turret. Use turret path [-1] for the driver's turret.

### `setMagazineTurretAmmo` [A3 1.34]
- `vehicle setMagazineTurretAmmo [magazineClass, ammoCount, turretPath]` -> `Nothing` (vehicle: Object, magazineClass: String, ammoCount: Number, turretPath: Turret Path)
Sets ammo count to given amount for given turret magazine. NOTE: Arma 3 v2.18 The magazine is first checked if it is loaded into the turret weapon, if not, the command falls back to old behaviour of selecting the first magazine from the list of available magazines. In most cases it will be the loaded magazine. IMPORTANT: The turret itself **must** be local (see turretLocal, turretOwner).

### `setTurretLimits` [AL EG | A3 2.12]
- `vehicle setTurretLimits [turret, minTurn, maxTurn, minElev, maxElev, soft]` -> `Nothing` (vehicle: Object, turret: Turret Path, minTurn: Number, maxTurn: Number, minElev: Number, maxElev: Number, soft?: Boolean=false)
- `vehicle setTurretLimits [turret]` -> `Nothing` (vehicle: Object, turret: Turret Path)
Sets the rotation and elevation limits for the given turret. The limits are relative to model orientation of the turret. For example to allow 360 degree turning it is enough to set turn limits to (-180, 180). The limits can only be set within the limits defined in config and cannot exceed them. To reset to config defaults pass the turret argument only (Example 2).

### `setTurretOpticsMode` [AL EL | A3 2.10]
- `obj setTurretOpticsMode mode` -> `Nothing` (obj: Object, mode: Number)
- `obj setTurretOpticsMode [turretPath, opticModeIndex]` -> `Nothing` (obj: Object, turretPath: Turret Path, opticModeIndex: Number)
Set the current optics mode of the optics in the turret occupied by the specified unit. Alternatively, you can specify a vehicle and turret path instead of a unit. Optic modes refer to the different fields of view (FOV) or zoom levels of an optic.

### `turretLocal` [AG | A3 1.32]
- `vehicle turretLocal turretPath` -> `Boolean` (vehicle: Object, turretPath: Turret Path)
Checks if a turret is local.

### `turretOwner` [AG SE | A3 1.38]
- `vehicle turretOwner turretPath` -> `Number` (vehicle: Object, turretPath: Turret Path)
Returns id of the turret's owner. Returns 0 on non-server and SP.

### `turretUnit` [A3 0.50]
- `vehicle turretUnit turretPath` -> `Object` (vehicle: Object, turretPath: Turret Path)
Returns the unit in the vehicle turret. To find turret path of known unit, see unitTurret.

### `unitTurret` [A3 2.00]
- `vehicle unitTurret gunner` -> `Turret Path` (vehicle: Object, gunner: Object)
Returns the turret path the given vehicle's gunner is in. To get the turret's unit see turretUnit.

### `weaponsTurret` [AG | A3 0.50]
- `vehicle weaponsTurret turretPath` -> `Array<String>` (vehicle: Object, turretPath: Turret Path)
Returns all weapons of a given turret. Use turret path [-1] for driver's turret.

**Also in this group:** `directionStabilizationEnabled` *(see Camera Control)*, `enableDirectionStabilization` *(see Camera Control)*, `enableGunStabilization` *(see Camera Control)*, `loadMagazine` *(see Weapons)*


## Unit Control

### `assignAsCargo` [AG EG | A3 0.50]
- `unitName assignAsCargo vehicleName` -> `Nothing` (unitName: Object, vehicleName: Object)
Assign a unit as cargo of a vehicle. Used together with orderGetIn to order a unit to get in as cargo into a specific vehicle. Before usage of this command a subordinate unit has not got the option to get into the cargo space of the vehicle. NOTE: See AI Group Vehicle Management for more information.

### `assignAsCargoIndex` [A3 0.50]
- `character assignAsCargoIndex [vehicle, index]` -> `Nothing` (character: Object, vehicle: Object, index: Number)
Assigns the character to a specific cargo / passenger index of the given vehicle. NOTE: See AI Group Vehicle Management for more information.

### `assignAsCommander` [AG EG | A3 0.50]
- `unitName assignAsCommander vehicleName` -> `Nothing` (unitName: Object, vehicleName: Object)
Assign a unit as commander of a vehicle. Used together with orderGetIn to order subordinate units to get in as commander of a specific vehicle. Before usage of this command a subordinate unit has not got the option to get into the commander place of the vehicle. NOTE: See AI Group Vehicle Management for more information.

### `assignAsDriver` [AG EG | A3 0.50]
- `unitName assignAsDriver vehicleName` -> `Nothing` (unitName: Object, vehicleName: Object)
Assign a unit as driver of a vehicle. Used together with orderGetIn to order subordinate units to get in as driver of a specific vehicle. Before usage of this command a subordinate unit has not got the option to get into the driver place of the vehicle. NOTE: See AI Group Vehicle Management for more information.

### `assignAsGunner` [AG EG | A3 0.50]
- `unitName assignAsGunner vehicleName` -> `Nothing` (unitName: Object, vehicleName: Object)
Assign a unit as gunner of a vehicle. Used together with orderGetIn to order subordinate units to get in as gunner of a specific vehicle. Before usage of this command a subordinate unit has not got the option to get into the gunner place of the vehicle. NOTE: See AI Group Vehicle Management for more information.

### `assignedCargo` [A3 0.50]
*Also in: Object Manipulation*
- `assignedCargo vehicle` -> `Array<Object>` (vehicle: Object)
Returns the list of soldiers assigned to the given vehicle as a cargo.

### `assignedCommander` [A3 0.50]
*Also in: Object Manipulation*
- `assignedCommander vehicle` -> `Object` (vehicle: Object)
Returns the soldier assigned to the given vehicle as a commander.

### `assignedDriver` [A3 0.50]
*Also in: Object Manipulation*
- `assignedDriver vehicle` -> `Object` (vehicle: Object)
Returns the soldier assigned to the given vehicle as a driver.

### `assignedGunner` [A3 0.50]
*Also in: Object Manipulation*
- `assignedGunner vehicle` -> `Object` (vehicle: Object)
Returns the soldier assigned to the given vehicle as a gunner.

### `commandFire` [AL EL | A3 0.50]
- `unit commandFire target` -> `Nothing` (unit: Object | Array<Object>, target: Object)
Order the given unit to fire on the given target (via the radio). If the target is objNull, the unit is ordered to fire on its current target (set with doTarget or commandTarget).

### `commandFollow` [AL | A3 0.50]
- `unit commandFollow unitLead` -> `Nothing` (unit: Object | Array<Object>, unitLead: Object)
Order the given unit(s) to follow another from his own group (via radio). It can also be used to resume unit formation after e.g doStop.

### `commandFSM` [A3 0.50]
- `unitName commandFSM [fsmFile, position, target]` -> `Nothing` (unitName: Object | Array<Object>, fsmFile: String, position: Position, target: Object)
Orders a unit to process command defined by FSM file (via the radio).

### `commandGetOut` [AL EG | A3 0.50]
- `commandGetOut unit(s)` -> `Nothing` (unit(s): Object | Array<Object>)
Orders one or multiple units to get out from the vehicle (via the radio). Same as doGetOut with latter being silent. NOTE: - Works for both AI and player entities - AI unit gets back in - unless is under player command or combined with other sqf commands (orderGetIn false, allowGetIn false or leaveVehicle) - Ignores vehicle's lock state - unlike action "Eject" and moveOut - AI waits for execution until vehicle has stopped/is no longer flying (unclear if any timeout exists for order to be discarded) - unlike action "Eject" and moveOut - Plays the vehicle's position's get out animation (same as action "Eject") - unlike moveOut - When execute for multiple units, it waits till the action is completed, before the next to take his turn (same as action "Eject") - unlike moveOut - AI gets back into formation afterwards - Works only on alive units - unlike action "Eject" (one after another) or moveOut (instantly) - Does not work on unconscious units - unless the AI is under player command. Unlike moveOut or action "Eject" (but one after another)

### `commandSuppressiveFire` [AL EG | A3 1.60]
- `unit commandSuppressiveFire target` -> `Nothing` (unit: Object | Array<Object>, target: Object | PositionASL)
Orders the given unit or a group of units to suppress the given position or target (with radio messages, see doSuppressiveFire if you do not want messages). - When an Array of units is passed as param, only units from the same Group as the first unit in array are considered. - The unit (units) starts firing at the given target or position random amount of shots (exact formula unknown, but seems to depend on amount of ammo unit has) after which it stops. - currentCommand shows `"Suppress"` and there is no way of stopping unit before it completes random amount of rounds. - If a position is passed as target param, it stays fixed. - If an object is passed as target param, it depends on what kind of object: - If it is considered a proper target by the unit, it is tracked by the unit dynamically. - If it is not, the position gets obtained via getPosWorld, which could be different from PositionASL of the object, and it is fixed even if the target is able to change position later.

### `commandWatch` [AL EG | A3 0.50]
- `units commandWatch target` -> `Nothing` (units: Object | Array<Object>, target: Position | Object)
Orders the unit(s) to watch the given position or target (via the radio). Use objNull as the target to order a unit to stop watching a position/target.

### `currentCommand` [A3 0.50]
- `currentCommand vehicleName` -> `String` (vehicleName: Object)
Return the current command type (empty string when no command) for the commander of given vehicle (or for a given soldier).

### `doFire` [AL EG | A3 0.50]
- `unit doFire target` -> `Nothing` (unit: Object | Array<Object>, target: Object)
Order the given unit(s) to fire on the given target (without radio messages). The target is set with doTarget or commandTarget. The target can be a unit or a vehicle, but not an object.

### `doFollow` [AL EG | A3 0.50]
- `unit doFollow unitLead` -> `Nothing` (unit: Object | Array<Object>, unitLead: Object)
Order the given unit(s) to follow another from his own group as his formation leader (without radio messages). It is also used to order the unit to **return to formation** after e.g doStop even if it is the leader himself that should return to formation (see Example 2).

### `doFSM` [A3 0.50]
- `unit doFSM [fsmName, position, target]` -> `Nothing` (unit: Object | Array<Object>, fsmName: String, position: Position, target: Object)
Orders a unit to process command defined by FSM file (silently). Unlike with execFSM where *_this* is passed to the FSM, the following parameters are passed when using doFSM/commandFSM: _leader: leader of subgroup with this command _destination: command destination/position _target: command target _units: list of all persons in subgroup

### `doGetOut` [AL EG | A3 0.50]
- `doGetOut units` -> `Nothing` (units: Object | Array<Object>)
Orders one or multiple units to get out from the vehicle (silently). Same as commandGetOut with latter being shown via radio chat. Notes: - Works for both AI and player entities - AI unit gets back in - unless is under player command or combined with other sqf commands (orderGetIn false, allowGetIn false or leaveVehicle) - Ignores vehicle's lock state - unlike action "Eject" and moveOut - AI waits for execution until vehicle has stopped/is no longer flying (unclear if any timeout exists for order to be discarded) - unlike action "Eject" and moveOut - Plays the vehicle's position's get out animation (same as action "Eject") - unlike moveOut - When execute for multiple units, it waits till the action is completed, before the next to take his turn (same as action "Eject") - unlike moveOut - AI gets back into formation afterwards - Works only on alive units - unlike action "Eject" (one after another) or moveOut (instantly) - Does not work on unconscious - unless the AI is under player command. Unlike moveOut or action "Eject" (but one after another))

### `doMove` [AL EG | A3 0.50]
- `unit(s) doMove position` -> `Nothing` (unit(s): Object | Array<Object>, position: Position)
Order the given unit(s) to move to the given position (without radio messages). Upon reaching its destination, if it is the group leader it will order the group to form around it's new position. If it is not the leader, it will immediately be ordered to return to formation by the group leader and begin moving back to the group. Use doStop to stop units returning to formation. moveToCompleted will return true when a unit issued this command reaches its destination.

### `doStop` [AG EG | A3 0.50]
- `doStop unit(s)` -> `Nothing` (unit(s): Object | Array<Object>)
Order the given unit(s) to stop (without radio messages). The units stopped in this way will leave the groups formation. It will prevent them from moving around with their group (or formation leader), while still being able to turn around and even move to a new position if they see fit. The units will still respond to orders from their group leader (like engage, rearm, board a vehicle), but all of their actions will be separate from the group formation. To resume group default behaviour, use doFollow command. For example: `units _group doFollow leader _group;`

### `doSuppressiveFire` [AL EG | A3 1.60]
- `unit doSuppressiveFire target` -> `Nothing` (unit: Object | Array<Object>, target: Object | PositionASL)
Orders the given unit or a group of units to suppress the given position or target (without radio messages, see commandSuppressiveFire is you need messages). - When an Array of units is passed as param, only units from the same Group as the first unit in array are considered. - The unit (units) starts firing at the given target or position random amount of shots (exact formula unknown, but seems to depend on amount of ammo unit has) after which it stops. - currentCommand shows `"Suppress"` and there is no way of stopping unit before it completes random amount of rounds. - If position is passed as target param, it stays fixed. - If object is passed as target param, it depends on what kind of object. If it is considered a proper target by the unit, it is tracked by the unit dynamically. If it is not, the position gets obtained via getPosWorld, which could be different from PositionASL of the object, and it is fixed even if the target is able to change position later.

### `doTarget` [AL EG | A3 0.50]
- `unit doTarget target` -> `Nothing` (unit: Object | Array<Object>, target: Object)
Order the given unit(s) to target the given target (without radio messages). Targeting can be stopped by `_unit doWatch objNull;` or `_unit commandWatch objNull;`

### `doWatch` [AL EG | A3 0.50]
- `unit(s) doWatch position` -> `Nothing` (unit(s): Object | Array<Object>, position: Position)
- `unit(s) doWatch target` -> `Nothing` (unit(s): Object | Array<Object>, target: Object)
Order the given unit(s) to watch the given position or target (without radio messages). Use objNull as the target to order a unit to stop watching a position/target.

### `effectiveCommander` [A3 0.50]
- `effectiveCommander vehicle` -> `Object` (vehicle: Object)
Returns the effective commander of the vehicle. Effective commander is the player whom driver AI will listen to. So if in a tank there is a gunner and a commander and AI driver, if the effectiveCommander is gunner, then gunner pressing <kbd>W</kbd> <kbd>A</kbd> <kbd>S</kbd> <kbd>D</kbd> will give AI orders to move. If gunner jumps out and then enters a tank again, the effectiveCommander role most likely has changed to commander that remained in tank. Also the assignment seems to work on first come first served basis.

### `expectedDestination` [AL | A3 0.50]
*Also in: AI Behaviour*
- `expectedDestination person` -> `Array` (person: Object)
Return expected destination of unit as an array.

### `fire` [AL EG | A3 0.50]
*Also in: Weapons*
- `unit fire muzzle` -> `Nothing` (unit: Object, muzzle: String)
- `unit fire [muzzle, mode, magazine]` -> `Nothing` (unit: Object, muzzle: String, mode: String, magazine?: String)
Forces a unit to fire the given weapon. NOTE: Just like with forceWeaponFire it is possible to pass remote unit as argument, but this could be unreliable. Considering this command might need to be used in combination with selectWeapon, which takes only local arguments, it would make sense to execute the fire command where the unit is local as well.

### `fireAtTarget` [A3 0.50]
*Also in: Weapons*
- `sourceVehicle fireAtTarget [targetVehicle, weaponMuzzleName]` -> `Boolean` (sourceVehicle: Object, targetVehicle: Object, weaponMuzzleName?: String)
Remotely forces a unit to fire the given weapon. See also BIS_fnc_fire.

### `forceFollowRoad` [A3 1.64]
- `vehicle forceFollowRoad state` -> `Nothing` (vehicle: Object, state: Boolean)
Forces the vehicle to stay on road.

### `forceWeaponFire` [AL EG | A3 0.50]
*Also in: Weapons*
- `unit forceWeaponFire [muzzle, firemode]` -> `Nothing` (unit: Object, muzzle: String, firemode: String)
The unit will be forced to fire weapon from the given muzzle. The weapon will not fire if firemode passed as parameter is not supported by the given muzzle. The muzzle could belong to a vehicle weapon and unit in this case will be the unit operating this weapon. Doesnt't seem to work for units in FFV positions. Works on player. See also: BIS_fnc_fire

### `forgetTarget` [AL EG | A3 1.70]
*Also in: Groups*
- `group forgetTarget target` -> `Nothing` (group: Group | Object, target: Object)
Resets the info a group has about a target, forcing knowsAbout value to 0.

### `formationLeader` [A3 0.50]
- `formationLeader unitName` -> `Object` (unitName: Object)
Return leader of the formation.

### `formLeader` [AG | A3 0.50]
- `formLeader unitName` -> `Object` (unitName: Object)
Returns the formation leader of a given unit. This is often the same as the group leader, but not always, for example in cases when a unit is ordered to follow another unit.

### `getCruiseControl` [AL EL | A3 2.06]
*Also in: Object Manipulation*
- `getCruiseControl vehicle` -> `Array` (vehicle: Object)
Returns cruise control settings set with setCruiseControl command.

### `getLeaning` [AG | A3 2.18]
- `getLeaning unit` -> `Number` (unit: Object)
Returns the leaning factor of the given unit.

### `glanceAt` [A3 0.50]
- `unit(s) glanceAt position` -> `Nothing` (unit(s): Object | Array<Object>, position: Object | Position)
Control what the unit(s) is/are glancing at (target or Position). If target is used, it will get revealed fully. How frequently the unit(s) is/are glancing there depends on behaviour.

### `land` [AL EG | A3 0.50]
- `helicopter land mode` -> `Nothing` (helicopter: Object, mode: String)
Forces a helicopter landing. If there is a helipad nearby, the helicopter will attempt to land on it. VTOL he other hand will just land somewhere. To make helicopter or VTOL land on a specific helipad use landAt.

### `landAt` [AL EG | A3 0.50]
*Also in: Roads and Airports*
- `plane landAt ID` -> `Nothing` (plane: Object, ID: Number)
- `plane landAt airportObject` -> `Nothing` (plane: Object, airportObject: Object) [since arma3 1.68]
- `heli landAt [position, mode, waitTime, putOnSurface]` -> `Boolean` (heli: Object, position: Object | PositionWorld, mode: String, waitTime?: Number=-1, putOnSurface?: Boolean=false) [since arma3 2.18]
- `landAt heli` -> `Array` (heli: Object) [since arma3 2.20]
Order an AI airplane to land at a given airport. **ID** is the number to identify which map airport you want the airplane to land at. See Arma: Airport IDs for more information. See also land. NOTE: **Arma 3:** - Arma 3 v1.68 it is possible to also make the airplane land at a dynamic airport object (e.g. aircraft carrier, makeshift runway...) – see Example 2 - Arma 3 v2.18 it is also possible to make a helicopter land at a specific helipad. NOTE: Since Arma 3 v2.20 landAt command has been extended. Helicopter can now be landed not only on a helipad but also at arbitrary position, provided that it is empty and can accomodate the helicopter. In "Land" landing mode the helicopter lands permanently, while in "GetIn" and "GetOut" landing mode the helicopter performs a short touch down before going to the next waypoint. In order to make helicopter wait, the 'waitTime' param can be used. Landing mode "None" cancels both, the landing in progress and waiting in progress. Waiting time is available with landAt getter variant. When helicopter is landing, the time shown is the set time for wating, however when helicopter is landed, this time start counting down to 0, after which helicopter will take off if it has a waypoint to go to. The AI pilot state can be monitored with getUnitState command. The helicopter has to be local to the machine executing the command. VTOL waiting time is not supported

### `landResult` [A3 0.50]
- `landResult helicopter` -> `String` (helicopter: Object)
Return the result of helicopter landing position searching (performed after the land command).

### `leaveVehicle` [AL EL | A3 0.50]
*Also in: Groups*
- `group leaveVehicle vehicle` -> `Nothing` (group: Group | Object, vehicle: Object)
Ceases the using of the vehicle by a group and unassigns vehicle from the group. If the argument is a single unit, the vehicle will be unassigned from unit's group. After vehicle is unassigned from the group, each individual crew member then unassigned from the vehicle. In short the command could be hypothetically presented as: `leaveVehicle = un-addVehicle + unassignVehicle forEach crew` However, to make it more reliable, it is best to move unit out of the vehicle manually with moveOut and force unassign the vehicle with unassignVehicle. NOTE: See AI Group Vehicle Management for more information.

### `limitSpeed` [A3 0.50]
*Also in: Object Manipulation*
- `objectName limitSpeed speed` -> `Nothing` (objectName: Object, speed: Number | Boolean)
Limit the speed of an AI-driven vehicle or AI person to given value. It has continuous effect and AI will not break through the speed limitation until one is contacted, engaged or regrouped.

### `lookAt` [A3 0.50]
- `unit(s) lookAt position` -> `Nothing` (unit(s): Object | Array<Object>, position: Object | PositionAGL)
Control what the unit(s) is/are looking at (target or Position). If target is used, it will get revealed fully.

### `move` [AL EG | A3 0.50]
- `group move position` -> `Nothing` (group: Object | Group, position: Position2D | PositionATL)
Let group move to given position. Active waypoints will be ignored when command is used.

### `moveInAny` [AG EG | A3 1.18]
- `unit moveInAny vehicle` -> `Boolean` (unit: Object, vehicle: Object)
- `unit moveInAny [vehicle, positions, ignoreLocked]` -> `Boolean` (unit: Object, vehicle: Object, positions: Array<String>, ignoreLocked?: Boolean=false) [since arma3 2.22]
Moves unit to the first available seat in the specified vehicle. The order of priorities is the same order used in squad command when you order subordinates to get in vehicle to any position and is the same order used in Zeus when you drag units to a vehicle. Seat assignment seems to use the following priority logic: driver (moveInDriver) → commander (moveInCommander) → gunner (moveInGunner) → turrets (moveInTurret) → cargo (moveInCargo). IMPORTANT: If the unit is already in a vehicle, nothing will happen. You should use moveOut to move the unit out of his vehicle before trying to move him into a new (or same) vehicle. NOTE: This command will move player into the locked vehicle or seat just as well.

### `moveInCargo` [AL EG | A3 0.50]
- `unit moveInCargo vehicle` -> `Nothing` (unit: Object, vehicle: Object)
- `unit moveInCargo [vehicle, cargoIndex, canReassign]` -> `Nothing` (unit: Object, vehicle: Object, cargoIndex: Number, canReassign?: Boolean=true)
Moves a unit into a vehicle cargo position (immediately and without animation). NOTE: See AI Group Vehicle Management for more information. IMPORTANT: If the unit is already in a vehicle, nothing will happen. You should use moveOut to move the unit out of his vehicle before trying to move him into a new (or same) vehicle.

### `moveInCommander` [AL EG | A3 0.50]
- `unitName moveInCommander vehicle` -> `Nothing` (unitName: Object, vehicle: Object)
Move soldier into vehicle commander position (Immediate, no animation). IMPORTANT: If the unit is already in a vehicle, nothing will happen. You should use moveOut to move the unit out of his vehicle before trying to move him into a new (or same) vehicle.

### `moveInDriver` [AL EG | A3 0.50]
- `unit moveInDriver vehicle` -> `Nothing` (unit: Object, vehicle: Object)
Moves soldier into vehicle driver position (immediate, no animation). NOTE: See AI Group Vehicle Management for more information. IMPORTANT: If the unit is already in a vehicle, nothing will happen unless moveOut (since Arma 2) is used first to move the unit out of their vehicle (see Example 2).

### `moveInGunner` [AL EG | A3 0.50]
- `unitName moveInGunner vehicle` -> `Nothing` (unitName: Object, vehicle: Object)
Move the unit into vehicle gunner position (immediate, no animation). NOTE: See AI Group Vehicle Management for more information. IMPORTANT: If the unit is already in a vehicle, nothing will happen. You should use moveOut to move the unit out of his vehicle before trying to move him into a new (or same) vehicle.

### `moveOut` [AG EG | A3 0.50]
- `moveOut soldier` -> `Nothing` (soldier: Object)
- `soldier moveOut vehicle` -> `Nothing` (soldier: Object, vehicle: Object) [since arma3 2.06]
Moves the soldier out of the vehicle. Notes: - Works for both AI and player entities - AI unit gets back in - unless is under player command or combined with other sqf commands (orderGetIn false, allowGetIn false or leaveVehicle) - Respects the vehicle's lock state (same as action "Eject") - unlike doGetOut, commandGetOut. It will work for player entities regardless though - Still executes when the vehicle is moving/flying (same as action "Eject") - unlike doGetOut, commandGetOut - Without vehicle's position's get out animation - unlike action eject, doGetOut, commandGetOut - Immediately - unlike action eject, doGetOut, commandGetOut - Works also on dead units (same as action "Eject" (but one after another)) - unlike doGetOut, commandGetOut - Does not work for UAV crew - Does not work for remoteControlled units - Works on unconscious (same as action "Eject" (but one after another)) - unlike doGetOut, commandGetOut (unless AI under player command)

### `moveTo` [AL EG | A3 0.50]
- `unit moveTo position` -> `Nothing` (unit: Object, position: PositionATL)
Low level command to person to move to given position. It is good to check first if AI pilot unit state is COMPLETED moveToCompleted first as this command will set unit into WAIT state waiting for instruction, but only if the unit has COMPLETED.

### `moveToCompleted` [A3 0.50]
- `moveToCompleted person` -> `Boolean` (person: Object)
Check if latest low level moveTo command is finished. Returns true if given AI pilot unit state == COMPLETED

### `moveToFailed` [A3 0.50]
- `moveToFailed unit` -> `Boolean` (unit: Object)
Check if latest low level moveTo command failed.

### `orderGetIn` [AL EG | A3 0.50]
- `unitArray orderGetIn order` -> `Nothing` (unitArray: Array<Object>, order: Boolean)
Force all units in the array to get in or out of their assigned vehicles. Units must be assigned to a vehicle before this command will do anything. NOTE: See AI Group Vehicle Management for more information.

### `playAction` [AL EG | A3 0.50]
*Also in: Animations*
- `soldier playAction action` -> `Nothing` (soldier: Object, action: String)
When used on a person, a smooth transition to the given action will be initiated. For Arma 3 actions see: playAction/actions.

### `pose` [AG | A3 2.08]
- `pose unit` -> `String` (unit: Object)
Returns the pose of the given unit.

### `sendSimpleCommand` [A3 0.50]
- `vehicleName sendSimpleCommand command` -> `Nothing` (vehicleName: Object, command: String)
Sends a simple command to the vehicle's driver / gunner (air vehicles ignore it). See also vehicleMoveInfo. IMPORTANT: Doesn't seem to work if AI driver is alone, needs another unit in the vehicle (could be another AI or player) that is set as setEffectiveCommander. If driver is effectiveCommander it will refuse any drive commands. NOTE: **Arma 3:** Due to some sort of a bug when vehicle is ordered turning ("LEFT" or "RIGHT"), it locks the vehicle ability to respond to any other commands properly. Always use "STOPTURNING" to cancel turning before issuing other move commands | Gunner commands | Driver Move commands | Driver Turn commands | |---|---|---| | - `"FIRE"`<br>- `"CEASE FIRE"`<br>- `"MANUAL FIRE"`<br>- `"CANCEL MANUAL FIRE"`<br>- `"KEY FIRE"` | - `"FORWARD"` - move forward<br>- `"FAST"` - move forward, fast<br>- `"SLOW"` - move forward, slow<br>- `"STOP"` - stop moving forward or backward<br>- `"BACK"` - move backward<br>- `"KEY UP"`<br>- `"KEY DOWN"`<br>- `"KEY FAST"`<br>- `"KEY SLOW"` | - `"LEFT"` - turn left, while moving or not<br>- `"RIGHT"` - turn right, while moving or not<br>- Arma 3 v1.78 `"STOPTURNING"` cancel turning (special case, normally would be called by the engine when LEFT or RIGHT turn key is released by the player) |

### `setCruiseControl` [AL EL | A3 2.06]
*Also in: Object Manipulation*
- `vehicle setCruiseControl [speed, autoThrust]` -> `Nothing` (vehicle: Object, speed: Number, autoThrust: Boolean)
Limits or sets **local player-controlled** vehicle's speed through cruise control. NOTE: - this command only works on CarX, TankX, ShipX simulation vehicles - this command is implemented using a PID controller overwriting the vehicle's thrust/brakes input | Speed Limiter | Cruise Control | |---|---| | - the vehicle does not accelerate by itself<br>- manually accelerating is required to move forward<br>- accelerating beyond set speed limit is restricted by the PID controller<br>- applying brakes does not disable Speed Limiter<br>- behaviour:<br> - if the speed is over 120% the set limit, the vehicle will apply 100% of braking and limit acceleration to 0%<br> - if the speed is below 80% the set limit, the acceleration and braking are untouched<br> - between 80 and 120%, the PID controller limits the acceleration and applies brakes if required | - the vehicle accelerates by itself<br>- manually accelerating is possible<br>- accelerating above set speed limit is possible<br>- applying brakes disables Cruise Control<br>- behaviour:<br> - if the speed is over 120% the set limit, the vehicle will apply 100% of braking<br> - if the speed is below 80% the set limit, the vehicle will apply 100% of acceleration<br> - between 80 and 120%, the PID controller manages the speed | IMPORTANT: This command should only be called to *change* values and **not** be called every frame, as it resets the PID controller.

### `setDestination` [AL EG | A3 0.50]
- `object setDestination [position, planningMode, forceReplan]` -> `Nothing` (object: Object, position: Position, planningMode: String, forceReplan: Boolean)
Set the destination for path planning of the pilot. Possible values for planningMode are: - "DoNotPlan" - used when not moving - "DoNotPlanFormation" - used in formation when simple path testing is used - "LEADER PLANNED" - used for formation leader (full path finding used) - "LEADER DIRECT" - used for DirectGo (like getin, supply) - "FORMATION PLANNED" - used in formation when full path finding is used - "VEHICLE PLANNED" - used for vehicle driver Works best when used on agents. Using "LEADER PLANNED" will trigger `"PathCalculated"` Event Handler

### `setEffectiveCommander` [AG EL | A3 1.96]
- `vehicle setEffectiveCommander person` -> `Nothing` (vehicle: Object, person: Object)
Sets effectiveCommander of the given vehicle. Effective commander is the person who commands the vehicle, i.e. gives commands to the driver. Every time a person gets in or out of a vehicle, effective commander eligibility is recalculated by the engine based on the current crew. Use this command to force desired effective commander.

### `setFormationTask` [A3 0.50]
- `unit setFormationTask task` -> `Nothing` (unit: Object, task: String)
Set the current task of the formation member. NOTE: This command is not available in Arma 2.

### `setUnitPos` [AL EG | A3 0.50]
- `unit setUnitPos mode` -> `Nothing` (unit: Object, mode: String)
Set unit position rules. This command will not change the stance of the human player, even though it will change the output of unitPos command. To change player stance use playAction or playActionNow: `player playAction "PlayerProne"; // DOWN player playAction "PlayerStand"; // ...`

### `setUnitPosWeak` [AL EG | A3 0.50]
- `unit setUnitPosWeak mode` -> `Nothing` (unit: Object, mode: String)
Set unit position rules. This command is the lowest level of priority for setting unit position and to be used in scripted FSM's. Priorities are: 1. Unit pos commanded (from the commanding menu, higher priority). 1. Unit pos scripted (from setUnitPos scripting command, medium priority). 1. Unit pos FSM / **setUnitPosWeak** (used in the formation FSM, lowest priority).

### `setUnloadInCombat` [AL EG | A3 1.36]
- `vehicle setUnloadInCombat [allowCargo, allowTurrets]` -> `Nothing` (vehicle: Object, allowCargo: Boolean, allowTurrets: Boolean)
Sets whether or not cargo or turret units *should* get out of vehicle when in combat. If **true**, vehicle will stop and units will dismount. Vehicle must be local. The command resets last time unit had reacted to an enemy as well as forcing orderGetIn false if canUnloadInCombat is permitted by config

### `stance` [AG | A3 0.50]
- `stance unit` -> `String` (unit: Object)
Returns the stance of the given unit.

### `stop` [AL EG | A3 0.50]
- `unitName stop toggle` -> `Nothing` (unitName: Object, toggle: Boolean)
Stop an AI unit from turning or moving, preventing it to follow a watched object or engage an enemy properly - although if properly aligned, the unit -will- shoot the enemy. In essense, this is a scripted flag to suppress some of the AI procedures (to check the flag use stopped). It may still change the stance if deemed appropriate (e.g. under fire). Use disableAI to disable specific AI capabilities.

### `stopped` [A3 0.50]
- `stopped unitName` -> `Boolean` (unitName: Object)
Check if unit is stopped by stop command.

### `suppressFor` [A3 0.50]
- `unit suppressFor duration` -> `Nothing` (unit: Object, duration: Number)
Force suppressive fire from the unit.

### `swimInDepth` [A3 0.50]
- `unit swimInDepth value` -> `Nothing` (unit: Object, value: Number)
Sets the target depth level for swimming soldier. Depth should be a negative number.

### `switchAction` [A3 0.50]
*Also in: Animations*
- `soldier switchAction action` -> `Nothing` (soldier: Object, action: String)
When used on a person, the given action is started immediately (there is no transition). Use switchmove "" to switch back to the default movement if there is no transition back, otherwise the person may be stuck.

### `unitPos` [AG | A3 0.50]
- `unitPos unit` -> `String` (unit: Object)
Return the unit position rules. The return value is always "Auto" unless the unit has gotten a setUnitPos command. In that case the value is the last stance the unit was ordered to. Available modes are listed at setUnitPos.

### `unitReady` [A3 0.50]
- `unitReady unitName` -> `Boolean` (unitName: Object)
Check if the unit is ready. Unit is busy when it is given some command like move, until the command is finished.

**Also in this group:** `allowGetIn` *(see Object Manipulation)*, `attackEnabled` *(see Groups)*, `emptyPositions` *(see Object Manipulation)*, `enableAttack` *(see Groups)*, `in` *(see Strings)*, `unassignVehicle` *(see Object Manipulation)*, `vehicleMoveInfo` *(see Object Manipulation)*, `weaponDirection` *(see Weapons)*


## Unit Identity

### `deleteIdentity` [EL | A3 0.50]
- `deleteIdentity identityName` -> `Boolean` (identityName: String)
Deletes an identity created with saveIdentity from the campaign's progress file.

### `face` [A3 1.02]
- `face person` -> `String` (person: Object)
Returns the face class of a person as it is written in 'CfgFaces'.

### `hasCustomFace` [AG | A3 2.18]
- `hasCustomFace person` -> `Boolean` (person: Object)
Get whether or not a player has an available custom face file. NOTE: To check if this custom face is currently being used, use face (returns "Custom" in that case).

### `loadIdentity` [A3 0.50]
- `unit loadIdentity name` -> `Boolean` (unit: Object, name: String)
Loads person's identity from Objects.sav file in campaign directory (from entry name).

### `lockIdentity` [A3 1.56]
- `lockIdentity unit` -> `Boolean` (unit: Object)
Locks the identity of a person. This will disable default identity.

### `name` [A3 0.50]
*Also in: Locations*
- `name object` -> `String` (object: Object)
- `name location` -> `String` (location: Location) [since arma1 1.08]
- `name namespace` -> `String` (namespace: Namespace) [since arma3 2.18]
- `name scriptHandle` -> `String` (scriptHandle: Script Handle) [since arma3 2.22]
When argument is Object, the command returns the name given to a unit using the setIdentity instruction or selected randomly by the game engine if setIdentity has not been used on the unit. If used on vehicle, name of first crew member (in order commander, driver, gunner). If used on an object, "Error: No unit" is being returned.

### `pitch` [A3 1.02]
*Also in: Sounds*
- `pitch person` -> `Number` (person: Object)
Returns the pitch of a persons voice.

### `rank` [AG | A3 0.50]
- `rank unit` -> `String` (unit: Object)
Returns the rank of the given unit.

### `rankId` [AG | A3 0.50]
- `rankId unit` -> `Number` (unit: Object)
Return the rank of the given unit for comparison. Value may be: - **0** - Private - **1** - Corporal - **2** - Sergeant - **3** - Lieutenant - **4** - Captain - **5** - Major - **6** - Colonel

### `saveIdentity` [A3 0.50]
- `unit saveIdentity name` -> `Boolean` (unit: Object, name: String)
Saves units's identity to Objects.sav file in campaign directory as entry name.

### `setFace` [AG EL | A3 0.50]
- `person setFace face` -> `Nothing` (person: Object, face: String)
Set person's face. For a list of available faces, check CfgIdentities Category or `CfgFaces` config. If the face is non-existent, the face is set to 'Default' and the error is logged in the .rpt file. - Operation Flashpoint faces - Armed Assault faces - Arma 2 faces - Arma 3 faces - Take On Helicopters faces

### `setIdentity` [AG EL | A3 0.50]
- `person setIdentity identity` -> `Nothing` (person: Object, identity: String)
Sets identity of a person. The identities could be defined in a custom config in Description.ext or in the main config. For a list of available main config values see CfgIdentities. This command is an aggregate of the following commands: setName, setFace, setSpeaker, setNameSound, setPitch, only the values are loaded from the given config. It also includes value for glasses for which currently there is no direct command, instead there is an inventory command addGoggles.

### `setName` [AG EL | A3 0.50]
*Also in: Locations*
- `thing setName name` -> `Nothing` (thing: Location | Object, name: String)
- `unit setName [name, firstName, lastName]` -> `Nothing` (unit: Object, name: String, firstName: String, lastName: String) [since arma3 1.02]
Sets the name of a location or a person (person only in single player).

### `setNameSound` [AG EL | A3 1.02]
- `person setNameSound name` -> `Nothing` (person: Object, name: String)
Sets the nameSound of a person. By default, when giving orders, the units are addressed by their number. When nameSound is set, it will be used instead to address the unit. For example instead of "Two, hold fire!", one can have "Miller, hold fire!". NOTE: See Arma 3: CfgIdentities - NameSounds for common values. Note that any word from `configFile >> "RadioProtocolENG" >> "Words"` is accepted (e.g `"veh_infantry_Sniper_s"`).

### `setPitch` [AG EL | A3 1.02]
*Also in: Sounds*
- `person setPitch pitch` -> `Nothing` (person: Object, pitch: Number)
Sets the pitch of a persons voice.

### `setRank` [AL EG | A3 0.50]
- `unitName setRank rank` -> `Nothing` (unitName: Object, rank: String)
Sets rank of given unit. NOTE: **Arma 3:** Before Arma 3 v1.68 and in previous titles, this command was Global argument Local effect.

### `setSpeaker` [AG EL | A3 1.02]
*Also in: Sounds*
- `person setSpeaker speaker` -> `Nothing` (person: Object, speaker: String)
Sets the speaker of a person.

### `setUnitRank` [AG EG | A3 0.50]
- `unitName setUnitRank rank` -> `Nothing` (unitName: Object, rank: String)
Sets rank of given unit. Possible rank values, and the associated rating that is **set** (not added, the value replaces previous rating) with it: | Ranks | | PRIVATE | CORPORAL | SERGEANT | LIEUTENANT | CAPTAIN | MAJOR | COLONEL | |---|---|---|---|---|---|---|---|---| | Ratings | ArmA<br>Arma 2<br>Arma 2:OA<br>TKOH | 0 | 500 | 1500 | 2500 | 3500 | 5000 | 7500 | | Ratings | Arma 3 (ca 2015) | 0 | 50 | 150 | 250 | 350 | 500 | 750 | | Ratings | Arma 3 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | NOTE: **Arma 3:** Before Arma 3 v1.68 and in previous titles, this command was Global argument Local effect.

### `speaker` [A3 1.02]
*Also in: Sounds*
- `speaker unit` -> `String` (unit: Object)
Returns the speaker class name of a unit.

**Also in this group:** `setMimic` *(see Object Manipulation)*


## Unit Inventory

### `addBackpackGlobal` [AG EG | A3 1.32]
- `unit addBackpackGlobal backpack` -> `Nothing` (unit: Object, backpack: String)
Adds a backpack to a unit - global variant of addBackpack. WARNING: The backpack added with this command will be created on the PC local to the unit you are adding it to, even if executed on the server. Because of this, if non-local unit is the target and one tries to immediately access added backpack, the backpack returned will be null. When adding backpack dynamically to a remote unit, wait until the backpack is added (See Example 2).

### `addBinocularItem` [AL EG | A3 2.02]
- `unit addBinocularItem item` -> `Nothing` (unit: Object, item: String)
Adds weapon item, including magazine, directly to the binocular weapon. This is used for infantry weapons.

### `addGoggles` [A3 0.50]
- `unit addGoggles type` -> `Nothing` (unit: Object, type: String)
Create a new item and try to link it into goggles (glasses) slot. NOTE: This command does **not** add NVGs, which are hmd slot items (see linkItem instead). The glasses could be one of the following modes: `_mode = getNumber(configFile >> "CfgGlasses" >> "G_Diving" >> "mode"); // 1 /...`

### `addHandgunItem` [AL EG | A3 0.50]
- `unit addHandgunItem item` -> `Nothing` (unit: Object, item: String)
Adds weapon item, including magazine, directly to the handgunWeapon. This is used for infantry weapons.

### `addHeadgear` [AG EG | A3 0.50]
- `unit addHeadgear item` -> `Nothing` (unit: Object, item: String)
Creates a headgear item and tries to link it to headgear slot. If slot is occupied with another item, the item in the slot will be replaced.

### `addItem` [AG EG | A3 0.50]
- `unit addItem item` -> `Nothing` (unit: Object, item: String)
Creates new item and tries to add it into inventory. Inventory must have enough space to accomodate new item or command will fail.The item can also be a weapon or a magazine.

### `addItemToUniform` [AG EG | A3 1.04]
- `unit addItemToUniform item` -> `Nothing` (unit: Object, item: String)
Create new item and store it to soldier's uniform. The item can also be a weapon or a magazine.

### `addItemToVest` [AG EG | A3 1.04]
- `unit addItemToVest item` -> `Nothing` (unit: Object, item: String)
Create new item and store it to soldier's vest. The item can also be a weapon or a magazine.

### `addMagazine` [A3 0.50]
- `unitName addMagazine magazineName` -> `Nothing` (unitName: Object, magazineName: String)
- `unitName addMagazine [magazineName, ammoCount]` -> `Nothing` (unitName: Object, magazineName: String, ammoCount: Number) [since arma2oa 1.62]
Adds a magazine to a person. Infantry units can only carry a specific number of magazines, once the magazine slots are filled (or uniform/vest/bagpack are full in Arma 3), any further addMagazine commands are ignored. If class of magazine does not exist, an error message is printed in .rpt: `player addMagazine "dasdsa"; // .rpt: Given magazine[dasdsa] not found` NOTE: Use addMagazine *before* addWeapon for the weapon to be loaded with the magazine automatically.

### `addMagazineGlobal` [AG EG | A3 0.76]
- `unit addMagazineGlobal magazineName` -> `Nothing` (unit: Object, magazineName: String)
Adds magazine to a unit regardless of locality. This command can also be used to add magazine to a vehicle, like a static gun, for example.

### `addMagazines` [AG EG | A3 0.50]
- `unit addMagazines [magazineName, count]` -> `Nothing` (unit: Object, magazineName: String, count: Number)
Adds multiple magazines to the unit. For cargo containers use addMagazineCargoGlobal command. NOTE: This command is meant to be used on human units. If used on vehicles, this command is Local argument Global effect.

### `addPrimaryWeaponItem` [AL EG | A3 0.50]
- `unit addPrimaryWeaponItem item` -> `Nothing | Boolean` (unit: Object, item: String)
Adds weapon item, including magazine, directly to the primaryWeapon. This is used for infantry weapons.

### `addSecondaryWeaponItem` [AL EG | A3 0.50]
- `unit addSecondaryWeaponItem item` -> `Nothing` (unit: Object, item: String)
Adds weapon item, including magazine, directly to the secondaryWeapon. This is used for infantry weapons.

### `addUniform` [AG EG | A3 0.50]
- `unit addUniform type` -> `Nothing` (unit: Object, type: String)
Create a new uniform and try to link it into uniform slot (given uniform has to be supported by allowedUniforms list of target soldier). NOTE: To check if a uniform is allowed use isUniformAllowed, and to force an incompatible uniform use forceAddUniform.

### `addVest` [AG EG | A3 0.50]
- `unit addVest type` -> `Nothing` (unit: Object, type: String)
Create a new vest and try to link it into vest slot.

### `addWeapon` [AL EG | A3 0.50]
*Also in: Vehicle Inventory*
- `object addWeapon weapon` -> `Nothing` (object: Object, weapon: String)
- `object addWeapon [weapon, autoselect]` -> `Nothing` (object: Object, weapon: String, autoselect?: Boolean=true) [since arma3 2.20]
Add a weapon to a unit. For a global version of this command see addWeaponGlobal. Infantry units can only carry a specific number of weapons, once the weapon slots are filled, any further addWeapon commands are ignored. NOTE: a **magazine** must be added first for the added weapon to be loaded. WARNING: In Arma 3 this command can also link items to the inventory slots, the functionality is identical to linkItem command, which it global and thus differ in how it should be used.

### `addWeaponItem` [AL EG | A3 1.38]
- `unit addWeaponItem [weaponName, itemName, instant]` -> `Nothing` (unit: Object, weaponName: String, itemName: String, instant?: Boolean=false)
- `unit addWeaponItem [weaponName, [itemName, ammoCount, muzzleName], instant]` -> `Nothing` (unit: Object, weaponName: String, itemName: String, ammoCount?: Number, muzzleName?: String, instant?: Boolean=false)
Adds a weapon item to the specified weapon. The item can be weapon magazine, in which case the amount of ammo and target muzzle could also be specified. Since Arma 3 2.22 it is possible to add a magazine directly into a 'Throw' muzzle provided it is configured with `keepInInventory = 0;`. To remove such magazine see removeWeaponItem.

### `ammo` [AG | A3 0.50]
- `unit ammo muzzle` -> `Number` (unit: Object, muzzle: String)
Check how many rounds are left in the currently loaded magazine in the given muzzle. NOTE: In older titles and before Arma 3 v1.56, the command did not return ammo for units in vehicles.

### `assignedItems` [A3 0.50]
- `assignedItems unit` -> `Array<String>` (unit: Object)
- `assignedItems [unit, allItems, includeBinocs]` -> `Array<String>` (unit: Object, allItems: Boolean, includeBinocs: Boolean) [since arma3 2.14]
Get array with assigned items. The resulting Array order is not guaranteed. To check availability of a particular slot item use getSlotItemName. To return stored items see items and itemsWithMagazines.

### `assignItem` [AG EG | A3 0.50]
- `unit assignItem item` -> `Nothing` (unit: Object, item: String)
Assigns existing item from inventory (uniform, vest, backpack) to a correct slot. If the slot is occupied by another item, it gets replaced. See also linkItem.

### `backpacks` [AG | A3 2.14]
- `backpacks unit` -> `Array<String>` (unit: Object)
Returns an array of all backpack names a unit has in its inventory, excluding the one it carries on the back.

### `binocular` [A3 1.12]
- `binocular unit` -> `String` (unit: Object)
Returns class name of currently used binocular weapon.

### `binocularItems` [AG | A3 2.02]
- `binocularItems unit` -> `Array` (unit: Object)
Returns array with all items assigned to the binocular weapon except magazines. Use binocularMagazine command for the latter. This command is used for infantry weapons only.

### `binocularMagazine` [AG | A3 2.02]
- `binocularMagazine unit` -> `Array<String>` (unit: Object)
Collects all loaded magazines from all binocular muzzles and returns them in Array, otherwise it returns []. This command is used for infantry weapons only.

### `canAdd` [A3 0.70]
- `object canAdd item` -> `Boolean` (object: Object, item: String)
- `object canAdd [item, count, ignoreSoldierMaxLoad]` -> `Boolean` (object: Object, item: String, count: Number, ignoreSoldierMaxLoad?: Boolean=false) [since arma3 1.56]
- `weapon canAdd item` -> `Boolean` (weapon: String, item: String) [since arma3 2.10]
- `weapon canAdd [attachment, slot]` -> `Boolean` (weapon: String, attachment: String, slot: String) [since arma3 2.10]
- `weapon canAdd [magazine, muzzle]` -> `Boolean` (weapon: String, magazine: String, muzzle: String) [since arma3 2.10]
Checks if given object can be stored in inventory of given object or any inventory container (uniform, vest, backpack) of given unit. Before Arma 3 v2.10 this comment verified only the biggest container when multiple items were queried; now it checks all containers. IMPORTANT: Avoid passing an empty string `""` to this command as it will create a warning dialog: Warning Message: Bad vehicle type This message will show once per mission restart.

### `canAddItemToUniform` [A3 1.04]
- `unit canAddItemToUniform item` -> `Boolean` (unit: Object, item: String)
- `unit canAddItemToUniform [item, count, ignoreSoldierMaxLoad]` -> `Boolean` (unit: Object, item: String, count: Number, ignoreSoldierMaxLoad?: Boolean=false) [since arma3 1.56]
Checks if given object can be stored into soldier's uniform. IMPORTANT: Avoid passing an empty string `""` to this command as it will create a warning dialog: Warning Message: Bad vehicle type This message will show once per mission restart.

### `canAddItemToVest` [A3 1.04]
- `unit canAddItemToVest item` -> `Boolean` (unit: Object, item: String)
- `unit canAddItemToVest [item, count, ignoreSoldierMaxLoad]` -> `Boolean` (unit: Object, item: String, count: Number, ignoreSoldierMaxLoad?: Boolean=true) [since arma3 1.56]
Checks if given object can be stored into soldier's vest. IMPORTANT: Avoid passing an empty string `""` to this command as it will create a warning dialog: Warning Message: Bad vehicle type This message will show once per mission restart.

### `currentMagazine` [A3 0.50]
*Also in: Vehicle Inventory*
- `currentMagazine vehicle` -> `String` (vehicle: Object)
Returns class name of currently loaded vehicle's / unit's magazine.

### `currentMagazineDetail` [A3 0.50]
*Also in: Vehicle Inventory*
- `currentMagazineDetail object` -> `String` (object: Object)
Returns description of vehicle's currently loaded magazine, its ammo count (current/default) and its id.

### `gearIDCAmmoCount` [A3 0.50]
*Also in: GUI Control*
- `gearIDCAmmoCount idc` -> `Number` (idc: Number)
Returns ammo count of assigned magazine.

### `gearSlotAmmoCount` [A3 0.50]
*Also in: GUI Control*
- `gearSlotAmmoCount control` -> `Number` (control: Control)
Returns ammo count of assigned magazine.

### `gearSlotData` [A3 0.50]
*Also in: GUI Control*
- `gearSlotData control` -> `String` (control: Control)
Returns gear slot item name.

### `getContainerMaxLoad` [A3 1.62]
- `getContainerMaxLoad containerClass` -> `Number` (containerClass: String)
Returns max load value of given uniform, vest or backpack container. For other types of containers, use maxLoad command

### `getCorpse` [A3 2.12]
*Also in: Object Manipulation*
- `getCorpse weaponholder` -> `Object` (weaponholder: Object)
Returns the corpse associated with given weaponholder. When unit is killed and had a weapon, the weapon is placed inside "WeaponHolderSimulated" and dropped together with the unit. This command returns the dead body associated with this weaponholder.

### `getCorpseWeaponholders` [A3 2.18]
*Also in: Object Manipulation*
- `getCorpseWeaponholders corpse` -> `Array<Object>` (corpse: Object)
Returns primary and secondary weapon holders of a dead unit. If a unit had weapons at the moment of death, primary weapon is dropped into primary weaponholder and secondary weapon is dropped into secondary.

### `getSlotItemName` [A3 2.14]
- `unit getSlotItemName slot` -> `String` (unit: Object, slot: Number)
Returns the name of assigned item in given slot or the empty string.

### `getUnitLoadout` [A3 1.58]
- `getUnitLoadout unit` -> `Unit Loadout Array` (unit: Object)
- `getUnitLoadout [unit, fullMagazines]` -> `Unit Loadout Array` (unit: Object, fullMagazines: Boolean)
- `getUnitLoadout name` -> `Unit Loadout Array` (name: String)
- `getUnitLoadout config` -> `Unit Loadout Array` (config: Config)
Returns a **Unit Loadout Array** with all assigned items, weapons, containers and their stored items. NOTE: The config should contain the following standard entries: `class MyLoadout { uniformClass = "U_B_CombatUniform_mcam"; backpack = "B_Assa...`

### `goggles` [AG | A3 0.50]
- `goggles unit` -> `String` (unit: Object)
Returns name of currently used goggles (for NVGoggles use hmd).

### `handgunItems` [AG | A3 0.50]
- `handgunItems unit` -> `Array` (unit: Object)
Returns array with all items assigned to the handgunWeapon except magazines. Use handgunMagazine command for the latter. This command is used for infantry weapons only.

### `handgunMagazine` [AG | A3 0.70]
- `handgunMagazine unit` -> `Array<String>` (unit: Object)
Collects all loaded magazines from all handgunWeapon muzzles and returns them in Array, otherwise it returns []. This command is used for infantry weapons only.

### `handgunWeapon` [AG | A3 0.50]
- `handgunWeapon unit` -> `String` (unit: Object)
Returns the name of a unit's handgun (an empty string if there is none).

### `headgear` [AG | A3 0.50]
- `headgear unit` -> `String` (unit: Object)
Returns headgear of unit.

### `hmd` [AG | A3 1.12]
- `hmd unit` -> `String` (unit: Object)
Returns class name of currently used Head Mounted Display. Returns an empty string if the slot is empty. NOTE: If hmd returns "" this doesn't immediately mean unit has no hmd, some items like Special Helmet ("H_HelmetO_ViperSP_ghex_F") can have built-in hmd so you might want to check the type of headgear as well

### `isSwitchingWeapon` [AG | A3 2.20]
- `isSwitchingWeapon unit` -> `Boolean` (unit: Object)
Returns wether or not the unit is in the process of switching weapon.

### `isUniformAllowed` [AG | A3 1.22]
- `unit isUniformAllowed type` -> `Boolean` (unit: Object, type: String)
Check whether given uniform can be dressed by target soldier.

### `items` [AG | A3 0.50]
- `items unit` -> `Array<String>` (unit: Object)
Returns an array of names of all unit's stored items, including weapons but excluding magazines (see itemsWithMagazines) and assignedItems.

### `itemsWithMagazines` [AG | A3 1.04]
- `itemsWithMagazines unit` -> `Array<String>` (unit: Object)
Returns combined array including all unit's stored items and all unit's stored magazines and all unit's **stored** weapons. Loaded magazines such as currentMagazine, primaryWeaponMagazine, secondaryWeaponMagazine, handgunMagazine, binocularMagazine as well as assignedItems are excluded.

### `linkItem` [AG EG | A3 0.50]
- `unit linkItem item` -> `Nothing` (unit: Object, item: String)
Create and assign item to the correct slot. If there is an item in the targeted slot, it gets replaced. See also assignItem.

### `load` [A3 0.50]
- `load unit` -> `Number` (unit: Object)
Returns the percentage of fullness of a unit's cargo. Output is usually in range 0..1, but can be higher after using certain scripting commands (like addWeaponWithAttachmentsCargoGlobal) which ignore load values when adding items. NOTE: See Example 2 for load calculation.

### `loadAbs` [A3 0.50]
- `loadAbs unit` -> `Number` (unit: Object)
Returns current sum of mass from items stored in all unit's containers, linked items and weapons.

### `loadUniform` [A3 0.50]
- `loadUniform unit` -> `Number` (unit: Object)
Returns current percentage of mass from items stored in a uniform relative to the maximum capacity of the uniform. It is equivalent to this formula: `private _loadUniform = massOfAllItemsInUniform / getContainerMaxLoad uniform ...`

### `loadVest` [A3 0.50]
- `loadVest unit` -> `Number` (unit: Object)
Returns current percentage of mass from items stored in a vest relative to the maximum capacity of the vest. It is equivalent to this formula: `_loadVest = massOfAllItemsInVest / getContainerMaxLoad vest player;`

### `lockedInventory` [A3 2.00]
- `lockedInventory vehicle` -> `Boolean` (vehicle: Object)
Get a vehicle's inventory lock state. Can also be used on a unit's backback (see lockInventory).

### `lockInventory` [AG EL | A3 2.00]
- `vehicle lockInventory lock` -> `Nothing` (vehicle: Object, lock: Boolean)
Lock or unlock a vehicle's inventory access. This command can also lock backpack a unit is wearing to prevent access by a third party. If set to true (locked), the inventory cannot be accessed via hotkey or action menu.

### `magazines` [A3 0.50]
*Also in: Vehicle Inventory*
- `magazines vehicle` -> `Array<String>` (vehicle: Object)
- `magazines [vehicle, includeEmpty]` -> `Array<String>` (vehicle: Object, includeEmpty?: Boolean=false) [since arma3 2.00]
Returns array of type names of all vehicle's magazines. When applied to a unit, the command behaves differently and will omit magazines already loaded into unit's weapons. Use currentMagazine to get this information for a currently loaded magazine.

### `magazinesAmmo` [A3 0.76]
*Also in: Vehicle Inventory*
- `magazinesAmmo vehicle` -> `Array<Array>` (vehicle: Object)
- `magazinesAmmo [vehicle, includeEmpty]` -> `Array<Array>` (vehicle: Object, includeEmpty?: Boolean=false) [since arma3 2.00]
Returns all vehicle's magazines and their ammo count (also works on supply boxes). When applied to a unit (soldier), the command behaves differently and will omit magazines already loaded into unit's weapons. Use magazinesAmmoFull to return all magazines.

### `magazinesAmmoFull` [A3 0.76]
*Also in: Vehicle Inventory*
- `magazinesAmmoFull entity` -> `Array<Array>` (entity: Object)
- `magazinesAmmoFull [vehicle, includeEmpty]` -> `Array<Array>` (vehicle: Object, includeEmpty?: Boolean=false) [since arma3 2.00]
Returns array of arrays of all unit's or vehicle's magazines with extended information about them. The magazines returned are for primary gunner. If you need magazines for all turrets, see magazinesAllTurrets. IMPORTANT: This command does not return empty magazines from containers, only from the weapon. Use magazinesAmmoCargo instead.

### `magazinesDetail` [A3 0.50]
*Also in: Vehicle Inventory*
- `magazinesDetail vehicle` -> `Array<String>` (vehicle: Object)
- `magazinesDetail [vehicle, includeEmpty, includeLoaded]` -> `Array<String>` (vehicle: Object, includeEmpty?: Boolean=false, includeLoaded?: Boolean=false) [since arma3 2.00]
Returns an array of strings with description of all vehicle's magazines, their ammo count (current/default) and their ids for the primary gunner. When applied to a unit (soldier), the command behaves differently and will omit magazines already loaded into unit's weapons. Use currentMagazineDetail to get this information for a currently loaded magazine.

### `magazinesDetailBackpack` [A3 1.04]
- `magazinesDetailBackpack unit` -> `Array<String>` (unit: Object)
- `magazinesDetailBackpack [unit, includeEmpty, includeLoaded]` -> `Array<String>` (unit: Object, includeEmpty?: Boolean=false, includeLoaded?: Boolean=false) [since arma3 2.00]
Returns an array with the type names of all the unit's backpack magazines.

### `magazinesDetailUniform` [A3 1.04]
- `magazinesDetailUniform unit` -> `Array<String>` (unit: Object)
- `magazinesDetailUniform [unit, includeEmpty, includeLoaded]` -> `Array<String>` (unit: Object, includeEmpty?: Boolean=false, includeLoaded?: Boolean=false) [since arma3 2.00]
Returns an array with the type names of all the unit's uniform magazines.

### `magazinesDetailVest` [A3 1.04]
- `magazinesDetailVest unit` -> `Array<String>` (unit: Object)
- `magazinesDetailVest [unit, includeEmpty, includeLoaded]` -> `Array<String>` (unit: Object, includeEmpty?: Boolean=false, includeLoaded?: Boolean=false) [since arma3 2.00]
Returns an array with the type names of all the unit's vest magazines.

### `maxLoad` [A3 2.08]
- `maxLoad container` -> `Number` (container: Object)
Returns maximum load limit for a unit, uniform/vest/backpack containers, vehicle cargo, supply boxes and weapon holders.

### `primaryWeapon` [AG | A3 0.50]
- `primaryWeapon unit` -> `String` (unit: Object)
Returns name of unit's primary weapon. This command will also return a weapon class name if the weapon is not used by the player, for example, it is on the unit's back. Use currentWeapon to get the weapon the unit is using.

### `primaryWeaponItems` [AG | A3 0.50]
- `primaryWeaponItems unit` -> `Array` (unit: Object)
Returns array with all items assigned to the primaryWeapon except magazines. Use primaryWeaponMagazine command for the latter. This command is used for infantry weapons only.

### `primaryWeaponMagazine` [A3 0.70]
- `primaryWeaponMagazine unit` -> `Array<String>` (unit: Object)
Collects all loaded magazines from all primaryWeapon muzzles and returns them in Array, otherwise it returns []. This command is used for infantry weapons only.

### `removeAllAssignedItems` [AL EG | A3 0.50]
- `removeAllAssignedItems unit` -> `Nothing` (unit: Object)
- `removeAllAssignedItems [unit, allItems, includeBinocs]` -> `Nothing` (unit: Object, allItems: Boolean, includeBinocs: Boolean) [since arma3 2.14]
Unassigns and deletes all linked items from inventory. The commands operates on assignedItems array, which does not include goggles or headgear but includes binoculars, which is a weapon. Use removeGoggles and removeHeadgear for those.

### `removeAllBinocularItems` [AL EG | A3 2.02]
- `removeAllBinocularItems unit` -> `Nothing` (unit: Object)
Removes all items from binocular weapon, except magazine.

### `removeAllContainers` [A3 0.50]
- `removeAllContainers unit` -> `Nothing` (unit: Object)
Removes all containers (vest, uniform, backpack) from the provided unit.

### `removeAllHandgunItems` [AL EG | A3 0.70]
- `removeAllHandgunItems unit` -> `Nothing` (unit: Object)
Removes all items from handgunWeapon, except magazine.

### `removeAllItems` [AL EG | A3 0.50]
- `removeAllItems unit` -> `Nothing` (unit: Object)
Removes all special items from the unit.

### `removeAllItemsWithMagazines` [A3 1.04]
*Also in: Containers*
- `removeAllItemsWithMagazines unit` -> `Nothing` (unit: Object)
Removes all itemsWithMagazines from the uniform, vest and backpack. Command essentially clears all unit's containers.

### `removeAllMagazines` [AL EG | A3 2.20]
- `removeAllMagazines unit` -> `Nothing` (unit: Object)
Removes all magazines from the unit.

### `removeAllPrimaryWeaponItems` [AL EG | A3 0.70]
- `removeAllPrimaryWeaponItems unit` -> `Nothing` (unit: Object)
Removes all items from primaryWeapon, except magazine.

### `removeAllSecondaryWeaponItems` [AL EG | A3 2.02]
- `removeAllSecondaryWeaponItems unit` -> `Nothing` (unit: Object)
Removes all items from secondaryWeapon, except magazine.

### `removeAllWeapons` [AL EG | A3 0.50]
- `removeAllWeapons unit` -> `Nothing` (unit: Object)
Removes all weapons and magazines from the given unit. Does not remove items like map, compass, radio (see removeWeapon for this). NOTE: Does not quite work with vehicles. If you need to remove all weapons from a vehicle, remove each weapon individually (see removeWeapon).

### `removeBackpackGlobal` [AG EG | A3 1.32]
- `removeBackpackGlobal unit` -> `Nothing` (unit: Object)
Removes backpack from a unit. (even non-local)

### `removeBinocularItem` [AL EG | A3 2.02]
- `unit removeBinocularItem item` -> `Nothing` (unit: Object, item: String)
Removes given weapon item, including magazine, from the binocular weapon.

### `removeGoggles` [AG EG | A3 0.50]
- `removeGoggles unit` -> `Nothing` (unit: Object)
Removes goggles from unit (diver goggles for example). This command does not remove NVGoggles. Use unassignItem and removeItem or just unlinkItem for latter.

### `removeHandgunItem` [AL EG | A3 0.70]
- `unit removeHandgunItem item` -> `Nothing` (unit: Object, item: String)
Removes given weapon item, including magazine, from the handgunWeapon

### `removeHeadgear` [AG EG | A3 0.50]
- `removeHeadgear unit` -> `Nothing` (unit: Object)
Removes headgear from a unit. If unit has no headgear command quietly fails.

### `removeItem` [AG EG | A3 0.50]
- `unit removeItem item` -> `Nothing` (unit: Object, item: String)
Removes item from the inventory. The removal order by containers is uniform → vest → backpack.

### `removeItems` [AG EG | A3 0.50]
- `unit removeItems item` -> `Nothing` (unit: Object, item: String)
Removes all items with given class name from the inventory.

### `removeMagazine` [AL | A3 0.50]
- `unitName removeMagazine magazineName` -> `Nothing` (unitName: Object, magazineName: String)
Remove magazine from the unit or static weapon.

### `removeMagazineGlobal` [AG EG | A3 0.76]
- `unit removeMagazineGlobal magazineName` -> `Nothing` (unit: Object, magazineName: String)
Removes the magazine from the unit.

### `removeMagazines` [AL EG | A3 0.50]
- `unitName removeMagazines magazineName` -> `Nothing` (unitName: Object, magazineName: String)
Removes all magazines of given type from the unit. If magazine class does not exist, nothing happens, not even .rpt message, unlike with addMagazine command.

### `removePrimaryWeaponItem` [AL EG | A3 0.70]
- `unit removePrimaryWeaponItem item` -> `Nothing` (unit: Object, item: String)
Removes given weapon item, including magazine, from the primaryWeapon.

### `removeSecondaryWeaponItem` [AL EG | A3 1.38]
- `unit removeSecondaryWeaponItem item` -> `Nothing` (unit: Object, item: String)
Removes given weapon item, including magazine, from the secondaryWeapon.

### `removeWeapon` [AL EG | A3 0.50]
*Also in: Vehicle Inventory*
- `unit removeWeapon weapon` -> `Nothing` (unit: Object, weapon: String)
- `object removeWeapon [weapon, autoselect]` -> `Nothing` (object: Object, weapon: String, autoselect?: Boolean=true) [since arma3 2.20]
Remove weapon from a unit. The unit must be local to the computer where command is executed. For a global version of this command, see removeWeaponGlobal. NOTE: It is possible to create invalid combinations with this command (e.g attempting to remove a weapon that a unit does not possess). When doing so, application behaviour is undefined.

### `removeWeaponGlobal` [AG EG | A3 0.76]
*Also in: Vehicle Inventory*
- `unit removeWeaponGlobal weapon` -> `Nothing` (unit: Object, weapon: String)
- `object removeWeaponGlobal [weapon, autoselect]` -> `Nothing` (object: Object, weapon: String, autoselect?: Boolean=true) [since arma3 2.20]
Remove a weapon from a unit. An attempt to remove a weapon, which is not in unit's possession, is simply ignored.

### `removeWeaponItem` [AL EG | A3 2.22]
- `unit removeWeaponItem [muzzle, magazine]` -> `Nothing` (unit: Object, muzzle: String, magazine: String)
Removes magazine from the specified muzzle. It is possible to remove magazine directly from 'Throw' muzzle provided it is configured with `keepInInventory = 0;`. NOTE: To add such magazine, see addWeaponItem.

### `secondaryWeapon` [A3 0.50]
- `secondaryWeapon unit` -> `String` (unit: Object)
Returns the name of a unit's secondary weapon (launcher). To detect the weapon which is **currently** being used by the unit use currentWeapon.

### `secondaryWeaponItems` [A3 0.50]
- `secondaryWeaponItems unit` -> `Array<String>` (unit: Object)
Returns array with all items assigned to the secondaryWeapon except magazines. Use secondaryWeaponMagazine command for the latter. This command is used for infantry weapons only.

### `secondaryWeaponMagazine` [A3 0.70]
- `secondaryWeaponMagazine unit` -> `Array<String>` (unit: Object)
Collects all loaded magazines from all secondaryWeapon muzzles and returns them in Array, otherwise it returns []. This command is used for infantry weapons only.

### `setAmmo` [AL EG | A3 0.50]
*Also in: Vehicle Inventory*
- `unit setAmmo [weaponOrMuzzle, count]` -> `Nothing` (unit: Object, weaponOrMuzzle: String, count: Number)
Sets custom ammo count in the currently loaded magazine of the specified weapon or muzzle.

### `setMaxLoad` [SE | A3 2.08]
- `container setMaxLoad maxLoadValue` -> `Nothing` (container: Object, maxLoadValue: Number)
Sets maximum load limit for a uniform/vest/backpack containers, vehicle cargo, supply boxes and weapon holders. In MP this command should be executed on the server and will persist on given container for JIP. NOTE: Cannot be set on a unit, as unit max load value is static config type

### `setUnitLoadout` [AG EG | A3 1.58]
- `unit setUnitLoadout loadout` -> `Nothing` (unit: Object, loadout: Array)
- `unit setUnitLoadout [loadout, fullMagazines]` -> `Nothing` (unit: Object, loadout: Array, fullMagazines: Boolean)
- `unit setUnitLoadout name` -> `Nothing` (unit: Object, name: String)
- `unit setUnitLoadout config` -> `Nothing` (unit: Object, config: Config)
Creates a loadout from given inventory structure and applies it to a unit. When String for class name is supplied, the command will search `CfgVehicles` for the given class in order to extract the loadout from config. If Config is given, it will search given config (including mission config) for the loadout information. In either case, the config should contain the following entries, which is standard for any unit class, for example: `class MyLoadout { uniformClass = "U_B_CombatUniform_mcam"; backpack = "B_Assa...` IMPORTANT: Since Arma 3 v2.20 if the command is executed while the unit is in the process of switching weapon, the command will be aborted. To check if unit is switching weapon use isSwitchingWeapon.

### `setVehicleAmmoDef` [AL EG | A3 0.50]
*Also in: Vehicle Inventory*
- `unit setVehicleAmmoDef value` -> `Nothing` (unit: Object, value: Number)
Sets how much ammunition (compared to the configuration of magazines defined in the vehicle's class) the vehicle has. Note that the ammo will only be added to local turrets. To check the locality of turret use turretLocal.

### `soldierMagazines` [A3 0.50]
- `soldierMagazines unit` -> `Array<String>` (unit: Object)
Get array with all magazines of the given unit.

### `someAmmo` [A3 0.50]
- `someAmmo unitName` -> `Boolean` (unitName: Object)
Check if unit has some ammo.

### `unassignItem` [AG EG | A3 0.50]
- `unit unassignItem item` -> `Nothing` (unit: Object, item: String)
Unassigns existing item and tries to put it into inventory. If there is no space in inventory the item simply disappears. See also unlinkItem.

### `uniformItems` [A3 0.50]
- `uniformItems unit` -> `Array<String>` (unit: Object)
Get array with all items (of any kind, even weapons) from uniform.

### `uniqueUnitItems` [AG | A3 2.06]
- `uniqueUnitItems unit` -> `HashMap` (unit: Object)
- `uniqueUnitItems [unit, weaponsItems, uniformItems, vestItems, backpackItems, assignedItems]` -> `HashMap` (unit: Object, weaponsItems?: Number=2, uniformItems?: Number=2, vestItems?: Number=2, backpackItems?: Number=2, assignedItems?: Boolean=true)
Returns hashmap of all items in units inventory as [classname, count] pairs. NOTE: - *weaponItems*, *uniformItems*, *vestItems*, *backpackItems* arguments use the following Number values: - 0: do not return value - 1: returns container only (weapon or container) - 2: returns container and its content - weapons/containers that are stored inside containers (e.g weapon in backpack) always return all contents if contents for the parent container are enabled.

### `unlinkItem` [AG EG | A3 1.00]
- `unit unlinkItem item` -> `Nothing` (unit: Object, item: String)
Unassign and delete existing item from its assigned slot. Nothing happens if the item does not exist or is not assigned. See also unassignItem.

### `vestItems` [A3 0.50]
- `vestItems unit` -> `Array<String>` (unit: Object)
Get array with all items (of any kind, even weapons) from vest.

### `vestMagazines` [A3 0.50]
- `vestMagazines unit` -> `Array<String>` (unit: Object)
Get array with all magazines from vest of the given unit.

### `weaponAccessories` [A3 0.50]
- `unit weaponAccessories weapon` -> `Array` (unit: Object, weapon: String)
Get array with all items linked to a given weapon. IMPORTANT: This command does not return loaded magazines, see weaponsItems

### `weapons` [A3 0.50]
*Also in: Vehicle Inventory*
- `weapons unit` -> `Array<String>` (unit: Object)
Returns array of names of all unit's weapons.

### `weaponsItems` [A3 0.76]
*Also in: Vehicle Inventory*
- `weaponsItems vehicle` -> `Array<Array>` (vehicle: Object)
- `weaponsItems [vehicle, extended]` -> `Array<Array>` (vehicle: Object, extended: Boolean) [since arma3 2.14]
Returns an array with subarrays contains class names and also names of connected items of all the vehicle's weapons. NOTE: This command can return weapon magazine(s) if any are present. Or an empty array if weapon is stored without a magazine in it. - Arma 3 v1.22 it is possible to query weapon holders and ammo crates with this command. If the argument is a vehicle, the command will return vehicle's weapons. If the argument is a container, the command will act identical to weaponsItemsCargo. - Arma 3 v1.96 the returned array always contains secondary muzzle magazine info and consistent with getUnitLoadout format for weapon items. - Arma 3 v2.02 the returned array can contains binocular weapon items.

**Also in this group:** `addWeaponGlobal` *(see Vehicle Inventory)*, `backpackMagazines` *(see Containers)*, `currentThrowable` *(see Weapons)*, `currentWeapon` *(see Weapons)*, `forceAddUniform` *(see Containers)*, `hasWeapon` *(see Weapons)*, `isThrowable` *(see Weapons)*, `removeUniform` *(see Containers)*, `removeVest` *(see Containers)*, `selectThrowable` *(see Weapons)*, `throwables` *(see Weapons)*, `uniform` *(see Containers)*, `uniformContainer` *(see Containers)*, `uniformMagazines` *(see Containers)*, `vest` *(see Containers)*, `vestContainer` *(see Containers)*, `weaponAccessoriesCargo` *(see Vehicle Inventory)*, `weaponCargo` *(see Vehicle Inventory)*


## Variables

### `! a` (op: `!`) [A3 0.50]
*Also in: Math*
- `! a` -> `Boolean` (a: Boolean)
Returns the negation of a Boolean expression. This means `true` becomes `false` and vice versa.

### `a != b` (op: `!=`) [A3 0.50]
*Also in: Math*
- `a != b` -> `Boolean` (a: Number | Side | String | Object | Group | Structured Text | Config | Display | Control | Location | Diary Record | Namespace | Boolean, b: identical to a's type)
Returns whether one value is **not** equal to another. String comparison is case-**in**sensitive (e.g `"STRINGtext" != "stringTEXT" // returns false - strings are equivalent`). IMPORTANT: *a* and *b* types **must** match: comparing e.g String with Number is invalid.

### `a && b` (op: `&&`) [A3 0.50]
*Also in: Math*
- `booleanA && booleanB` -> `Boolean` (booleanA: Boolean, booleanB: Boolean)
- `boolean && code` -> `Boolean` (boolean: Boolean, code: Code) [since arma2oa 1.62]
Returns true only if both conditions are true. In case of the alternative syntax, [lazy evaluation](https://en.wikipedia.org/wiki/Lazy_evaluation#Control_structures) is used - if left operand is false, evaluation of the right side is ignored.

### `a = b` (op: `=`) [A3 0.50]
- `variable = value` -> `Nothing` (variable: Anything, value: Anything)
Assigns the result of expression on the right to the variable on the left. Technically this is not a command and it is not listed in supportInfo; this is more of a compiler instruction. IMPORTANT: The following structure is invalid: `a = b = c = 4;`.

### `a hash b` (op: `#`) [A3 1.82]
- `array # index` -> `Anything` (array: Array<Anything>, index: Number)
Selects an element from an Array, same as select command for arrays, but has higher precedence. NOTE: **#** has higher precedence than all binary operators, but it has lower precedence than unary operators (see Example 3).

### `and` [A3 0.50]
*Also in: Math*
- `a and b` -> `Boolean` (a: Boolean, b: Boolean)
- `a and b` -> `Boolean` (a: Boolean, b: Code) [since arma2oa 1.62]
Returns true only if both conditions are true. In case of the alternative syntax, [lazy evaluation](https://en.wikipedia.org/wiki/Lazy_evaluation#Control_structures) is used - if left operand is false, evaluation of the right side is ignored.

### `configNull` [A3 1.56]
*Also in: Config*
- `configNull` -> `Config`
A non-existing Config. IMPORTANT: Unlike other null values (objNull, grpNull, etc), configNull returns true when compared to itself. `configNull == configNull; // returns true isNull configNull; // returns true ...`

### `getFSMVariable` [A3 0.50]
- `FSMhandle getFSMVariable name` -> `Anything` (FSMhandle: Number, name: String)
- `FSMhandle getFSMVariable [name, defaultValue]` -> `Anything` (FSMhandle: Number, name: String, defaultValue: Anything) [since arma3 1.68]
Return the value of variable in the variable space of given FSM. The FSM handle is the number returned by the execFSM command.

### `getVariable` [AG | A3 0.50]
*Also in: Namespaces, Multiplayer*
- `varspace getVariable name` -> `Anything | Nothing` (varspace: Namespace | Object | Display | Control | Group | Location | Task | Team Member, name: String)
- `varspace getVariable [name, defaultValue]` -> `Anything` (varspace: Namespace | Object | Display | Control | Group | Location | Task | Team Member, name: String, defaultValue: Anything)
Returns the value of variable in the variable space assigned to various data types. All available data types combinations: | Primary syntax (String) | | Alternative syntax (Array) | | |---|---|---|---| | **Code** | **Since** | **Code** | **Since** | | Namespace getVariable String | - | Namespace getVariable Array | Arma 2: Operation Arrowhead v1.60 | | Object getVariable String | - | Object getVariable Array | - | | Group getVariable String | - | Group getVariable Array | - | | Team Member getVariable String | - | Team Member getVariable Array | - | | Task getVariable String | - | Task getVariable Array | Arma 3 v1.68 | | Location getVariable String | - | Location getVariable Array | Arma 3 v1.68 | | Control getVariable String | - | Control getVariable Array | Arma 3 v1.56 | | Display getVariable String | Arma 3 v1.56 | Display getVariable Array | Arma 3 v1.56 | IMPORTANT: When variable is set on a Task, it is not actually set on the task itself, but on the FSM attached to the task. If there is no FSM, getVariable will not work. NOTE: **Arma 3:** In the case of Alt Syntax usage in Arma 3, *defaultValue* will be returned if: - Requested variable is either undefined or nil - Variable namespace is null (objNull, grpNull, etc.)

### `import` [A3 2.18]
- `import variableName` -> `Nothing` (variableName: String | Array<String>)
Imports one or multiple local variables from the parent scope, and defines them as private variables in the current scope. It can bypass privateAll. NOTE: For the config keyword, see import (Config).

### `isEqualRef` [A3 2.12]
- `val1 isEqualRef val2` -> `Boolean` (val1: Anything, val2: Anything)
Compares two values by reference, returns true if equal.

### `isEqualTo` [A3 1.16]
- `val1 isEqualTo val2` -> `Boolean` (val1: Anything, val2: Anything)
Performs strict comparison between var1 and var2 and returns true if equal, otherwise false. Strict means that it would check that both arguments are of the same data type and then compare the values. Some differences between isEqualTo and ==: - It performs case sensitive comparison on Strings - It doesn't throw error when comparing different types, i.e. ("eleven" isEqualTo 11) - It can compare Arrays, Script Handles and Booleans (alive player isEqualTo true) - It can compare non-existent game objects (grpNull isEqualTo grpNull) - It is slightly faster than ==, especially when comparing Strings - Arma 3 v1.48 It can compare Namespaces NOTE: A compiled code is not equal to the same compiled code made final: `_a = compile "123"; _b = compileFinal "123"; _a isEqualTo _b; // false` WARNING: When comparing Arrays, if an array contains nil element, the comparison will return false. For example: `private _array1 = [1, nil, 2]; private _array2 = [1, nil, 2]; _array1 isEqual...` UNLESS the compared arrays are the same array: `private _array1 = [1, nil, 2]; private _array2 = _array1; _array1 isEqualTo _...` See: isEqualRef and BIS_fnc_areEqual vs BIS_fnc_areEqualNotNil

### `isEqualType` [A3 1.54]
- `val1 isEqualType val2` -> `Boolean` (val1: Anything, val2: Anything)
Compares two values' types. A much faster alternative to `typeName a == typeName b`.

### `isEqualTypeAll` [A3 1.54]
*Also in: Arrays*
- `arr isEqualTypeAll val` -> `Boolean` (arr: Anything, val: Anything)
Compares types of all elements of an array to the type of a single value. Since Arma 3 v2.09.149634 no additional check is needed to make sure the first argument is an Array. IMPORTANT: An empty array will return `false` (see Example 2).

### `isEqualTypeAny` [A3 1.54]
- `val isEqualTypeAny types` -> `Boolean` (val: Anything, types: Array<Anything>)
Compares type of given value to every type in the given array and if match is found, true is returned.

### `isEqualTypeArray` [A3 1.54]
*Also in: Arrays*
- `arr1 isEqualTypeArray arr2` -> `Boolean` (arr1: Anything, arr2: Array<Anything>)
Compares types of all elements of one array to types of all elements of another array. Since Arma 3 v2.09.149634 no additional check is needed to make sure the first argument is an Array.

### `isEqualTypeParams` [A3 1.54]
- `input isEqualTypeParams template` -> `Boolean` (input: Anything, template: Array<Anything>)
Compares types of all elements of input array to types of all elements of template array. Similar to isEqualTypeArray however this command is designed for fast validation of functions params, so there are differences: - Input can be anything but will be expected to be an Array, otherwise false is returned - Input array can be longer but not shorter than template array, will return false if shorter - nil could be used in template type array as a wild card to allow any type match

### `isFinal` [A3 2.00]
- `isFinal variable` -> `Boolean` (variable: Code | String | Array | HashMap)
Checks if Code or a variable was compiled final with compileFinal.

### `isNil` [A3 0.50]
- `isNil variableName` -> `Boolean` (variableName: String)
- `isNil code` -> `Boolean` (code: Code)
- `namespace isNil variableName` -> `Boolean` (namespace: Namespace | Object | Group | HashMap | Control | Display, variableName: String) [since arma3 2.18]
Tests whether a variable is nil or undefined from its identifier, or whether the given expression evaluates to nil or Nothing. NOTE: This command does not exist in Operation Flashpoint/Arma: Cold War Assault but can be emulated (see Example 5).

### `isNotEqualRef` [A3 2.12]
- `val1 isNotEqualRef val2` -> `Boolean` (val1: Anything, val2: Anything)
Compares two values by reference, returns true if not equal.

### `isNotEqualTo` [A3 2.02]
- `val1 isNotEqualTo val2` -> `Boolean` (val1: Anything, val2: Anything)
Performs strict comparison between var1 and var2 and returns false if equal, otherwise true.

### `isNull` [AG | A3 0.50]
- `isNull entity` -> `Boolean` (entity: Object | Control | Display | Group | Location | Task | Script Handle | Config | Diary Record | Team Member)
Checks whether the tested item is null. Which null type the item has to be equal to depends on the type of game entity tested: | | | | | | | | | | | | |---|---|---|---|---|---|---|---|---|---|---| | Type | Object | Group | Control | Display | Location | Task | Script | Config | Diary Record | Team Member | | Null value | objNull | grpNull | controlNull | displayNull | locationNull | taskNull | scriptNull | configNull | diaryRecordNull | teamMemberNull | | Since | Operation Flashpoint v1.00 | | Armed Assault v1.00 | | Arma 2 v1.00 | | Arma 3 v1.30 | Arma 3 v1.54 | Arma 3 v2.00 | Arma 3 v2.10 | IMPORTANT: A test via == does **not** work because a null value is not equal to anything, not even itself (configNull being the exception). See also isEqualTo.

### `netObjNull` [A3 1.00]
- `netObjNull` -> `NetObject`
A non-existent NetObject. To compare non-existent objects use isNull or isEqualTo: `netObjNull == netObjNull; // false netObjNull != netObjNull; // true isNull n...` . NOTE: This command always returned false prior to Arma 3 2.24

### `nil` [A3 0.50]
- `nil` -> `Nothing`
Nil value. This value can be used to undefine existing variables.

### `objNull` [A3 0.50]
- `objNull` -> `Object`
A non-existent Object. To compare non-existent objects use isNull or isEqualTo: `objNull == objNull; // false objNull != objNull; // true isNull objNull; // t...`

### `param` [A3 1.48]
*Also in: Arrays*
- `param [index, defaultValue, expectedDataTypes, expectedArrayCount]` -> `Anything` (index: Number, defaultValue?: Anything, expectedDataTypes?: Array, expectedArrayCount?: Number | Array)
- `argument param [index, defaultValue, expectedDataTypes, expectedArrayCount]` -> `Anything` (argument: Anything, index: Number, defaultValue?: Anything, expectedDataTypes?: Array, expectedArrayCount?: Number | Array)
Extracts a single value with given index from input argument, similar to BIS_fnc_param. When used without argument, as shown in main syntax, internal variable _this, which is usually available inside functions and event handlers, is used as argument. If input argument is not an array, it will be converted to 1 element array. If extracted item of input with given index is undefined, of the wrong type or of the wrong length (if the item is an array), default value is used instead. Since Arma 3 v1.54, onscreen errors are displayed for when the input is of the wrong type or size.

### `params` [A3 1.48]
*Also in: Arrays*
- `params [element1, element2, ...]` -> `Boolean` (elementN: String | Array)
- `argument params [element1, element2, ...]` -> `Boolean` (argument: Anything, elementN: String | Array)
Parses input argument into array of private variables. When used without argument, as shown in main syntax, internal variable _this, which is usually available inside functions and event handlers, is used as argument. In addition to simple parsing directly into variables, input can be tested in case it is undefined, of the wrong type or of the wrong size (if array) and substituted if necessary with default values. Since Arma 3 v1.54, onscreen errors are displayed for when the input is of the wrong type or size. WARNING: All variables names must start with underscore and be enclosed in quotes: `params ["_myVar1", "_myVar2"];` NOTE: It is a good practice to make your local variables **private** (through private or params) in order to avoid overwriting a local variable of the same name.

### `private` [A3 0.50]
- `private variableName` -> `Nothing` (variableName: String)
- `private variableNameList` -> `Nothing` (variableNameList: Array<String>)
- `private _identifier = value` -> `Nothing` (_identifier: underscored variable name, for example `_myVar`, value: Anything) [since arma3 1.54]
Sets a variable to the innermost scope. See also param and params. WARNING: - private variables **must** start with an underscore: `private _myVar1 = "myVar";` - see Identifier. - **Always** make your local variables **private** (through private or params) in order to avoid overwriting a local variable of the same name.

### `privateAll` [A3 2.18]
- `privateAll` -> `Nothing`
Disables the implicit inheritance of local variables, as defined in the parent scope. By default, any local variables defined in a parent scope are available to the lower scope code. After using privateAll, parent scope variables can no longer be accessed implicitly. However, it is still possible to explicitly access parent scope variables using the import command.

### `saveVar` [A3 0.50]
- `saveVar varname` -> `Nothing` (varname: String)
Save variable value into the campaign space. This variable is available to all following missions in the campaign.

### `scriptNull` [A3 1.32]
- `scriptNull` -> `Script Handle`
A non-existing or completed Script Handle. To compare non-existent scripts use isNull or isEqualTo: `scriptNull == scriptNull; // ERROR! == cannot be used with script object isNu...`

### `setVariable` [AG EL | A3 0.50]
*Also in: Namespaces, Multiplayer*
- `varspace setVariable [name, value, public]` -> `Nothing` (varspace: Namespace | Object | Group | Location | Team Member | Task | Control | Display, name: String, value: Anything, public?: Boolean | Number | Array<Number>=false)
Set variable to given value in the variable space of given element. Can be used to broadcast variables over the network. To remove a variable, set it to nil (see Example 5) - note that this does not work on Object and scripted Location namespaces (the variable will be set to nil but will remain listed by allVariables). WARNING: missionNamespace, uiNamespace, parsingNamespace and profileNamespace variables **cannot** be named as commands - e.g `missionNamespace setVariable ["west", 123];` conflicts with the west command and will result in a `Reserved variable in expression` error, west being a scripting command (other namespaces do not have such limitation). See also all available script commands.

### `typeName` [A3 0.50]
- `typeName anything` -> `String` (anything: Anything)
Returns the Data Type of an expression. The type is returned as on of the following all-uppercase strings: - "ARRAY" - "BOOL" - "CODE" - "CONFIG" - "CONTROL" - "DISPLAY" - "GROUP" - "OBJECT" - "SCALAR" (and "NaN") - "SCRIPT" - "SIDE" - "STRING" - "TEXT" - Armed Assault v1.08 "LOCATION" - Arma 2 v1.00 "TEAM_MEMBER" - Arma 2 v1.00 "NAMESPACE" - Arma 2 v1.00 "DIARY_RECORD" - Arma 2 v1.00 "TASK" - Arma 3 v2.02 "HASHMAP" - Arma 3 v2.24 "NetObject" They represent the available Data Types in Arma. NOTE: **Arma 3:** For type comparison, use isEqualType command instead.

**Also in this group:** `a == b` (op: `==`) *(see Math)*, `a greater b` (op: `>`) *(see Math)*, `a greater= b` (op: `>=`) *(see Math)*, `a less b` (op: `<`) *(see Math)*, `a less= b` (op: `<=`) *(see Math)*, `a or b` (op: `||`) *(see Math)*, `addPublicVariableEventHandler` *(see Broken Commands)*, `allVariables` *(see Namespaces)*, `diaryRecordNull` *(see Briefing)*, `displayNull` *(see GUI Control)*, `false` *(see Math)*, `isMissionProfileNamespaceLoaded` *(see Namespaces)*, `localNamespace` *(see Namespaces)*, `locationNull` *(see Locations)*, `missionNamespace` *(see Namespaces)*, `missionProfileNamespace` *(see Namespaces)*, `not` *(see Math)*, `or` *(see Math)*, `parsingNamespace` *(see Namespaces)*, `profileNamespace` *(see Namespaces)*, `publicVariable` *(see Multiplayer)*, `publicVariableClient` *(see Multiplayer)*, `publicVariableServer` *(see Multiplayer)*, `saveMissionProfileNamespace` *(see Namespaces)*, `saveProfileNamespace` *(see Namespaces)*, `serverNamespace` *(see Namespaces)*, `taskNull` *(see Briefing)*, `true` *(see Math)*, `uiNamespace` *(see Namespaces)*


## Vehicle in Vehicle Transport

### `canVehicleCargo` [A3 1.62]
- `vehicle canVehicleCargo cargo` -> `Array<Boolean>` (vehicle: Object, cargo: Object)
Returns bool array if it is possible to load cargo inside vehicle and if possible to load cargo into empty vehicle

### `enableVehicleCargo` [A3 1.62]
- `vehicle enableVehicleCargo enable` -> `Nothing` (vehicle: Object, enable: Boolean)
Enable/disable option to transport other vehicles (if configured) or be transported.

### `getVehicleCargo` [AG EG | A3 1.62]
- `getVehicleCargo storingVehicle` -> `Array<Object>` (storingVehicle: Object)
Get a list of vehicles loaded as cargo inside this vehicle. The returned array is in the order the cargo vehicles were added to containing vehicle.

### `isVehicleCargo` [A3 1.62]
- `isVehicleCargo cargo` -> `Object` (cargo: Object)
Despite a misleading name, returns the vehicle that is transporting given vehicle in cargo. If the given vehicle is not in vehicle cargo, objNull is returned.

### `setVehicleCargo` [EG | A3 1.62]
- `vehicle setVehicleCargo cargo` -> `Boolean` (vehicle: Object, cargo: Object)
Load cargo vehicle inside vehicle if possible, returns bool based on whether the vehicle was able to be loaded. Can also be used to unload a specific loaded vehicle or all loaded vehicles.

### `vehicleCargoEnabled` [A3 1.62]
- `vehicleCargoEnabled vehicle` -> `Boolean` (vehicle: Object)
Check if the vehicle has enabled transporting other vehicles or not.


## Vehicle Inventory

### `addItemCargo` [AL EL | A3 0.50]
- `box addItemCargo [item, count]` -> `Nothing` (box: Object, item: String, count: Number)
Creates new items and stores them in given container. Works with items, weapons, magazines, equipment and glasses but not backpacks. In the latter case use addBackpackCargo instead. For the global variant, see addItemCargoGlobal.

### `addItemCargoGlobal` [AG EG | A3 0.50]
- `box addItemCargoGlobal [item, count]` -> `Nothing` (box: Object, item: String, count: Number)
Global variant of addItemCargo.

### `addMagazineAmmoCargo` [AG EG | A3 1.32]
- `cargospace addMagazineAmmoCargo [magazine, quantity, ammocount]` -> `Nothing` (cargospace: Object, magazine: String, quantity: Number, ammocount: Number)
Adds magazines with specified ammo count to the cargo space of a vehicle or a container.

### `addWeaponGlobal` [AG EG | A3 0.76]
*Also in: Unit Inventory*
- `object addWeaponGlobal weapon` -> `Nothing` (object: Object, weapon: String)
- `object addWeaponGlobal [weapon, autoselect]` -> `Nothing` (object: Object, weapon: String, autoselect?: Boolean=true) [since arma3 2.20]
Add a weapon to a unit. Infantry units can only carry weapons in their respective slots (primary, secondary and handgun), the addWeaponGlobal command will replace the weapon currently in a slot with the added weapon if it shares the same slot. This command can link items to respective slots as well, in which case the functionality is identical to linkItem. To make sure the added weapon is loaded and ready, add the magazine first. NOTE: This command was broken when used on dedicated server and fixed on Arma 3 v2.00.

### `addWeaponWithAttachmentsCargo` [AG EL | A3 1.94]
- `container addWeaponWithAttachmentsCargo [weaponConfiguration, weaponsCount]` -> `Nothing` (container: Object, weaponConfiguration: Array, weaponsCount: Number)
Adds a weapon into the cargo space of a vehicle / box with given attachments / magazines. Ignores available cargo space. If the weapon class has any pre-attached items (LinkedItems), they are removed and new items, supplied via command arguments, are added.

### `addWeaponWithAttachmentsCargoGlobal` [AG EG | A3 1.94]
- `container addWeaponWithAttachmentsCargoGlobal [weaponConfiguration, weaponsCount]` -> `Nothing` (container: Object, weaponConfiguration: Array, weaponsCount: Number)
Adds a weapon into the cargo space of a vehicle / box with given attachments / magazines. Ignores available cargo space. If the weapon class has any pre-attached items (LinkedItems), they are removed and new items, supplied via command arguments, are added.

### `everyContainer` [A3 1.22]
- `everyContainer object` -> `Array<Array>` (object: Object)
Returns array of all containers (uniforms, vests, backpacks) stored in given crate or vehicle. Used for accessing containers content stored in ammo box or ground holder.

### `getAmmoCargo` [AG | A3 0.56]
- `getAmmoCargo vehicle` -> `Number` (vehicle: Object)
Returns the amount (1 is full) of ammo resources in the cargo space of a rearm vehicle.

### `getFuelCargo` [AG | A3 0.56]
- `getFuelCargo vehicle` -> `Number` (vehicle: Object)
Returns the fuel amount (1 is full) in the cargo space of a refueling vehicle. NOTE: Since Arma 3 v1.96 the return value for vehicles that are not configured to have ability to refuel other vehicles is -1. (Prior to that the value was negative infinity)

### `getItemCargo` [AG | A3 0.50]
- `getItemCargo box` -> `Array` (box: Object)
Returns all items names and count from ammo box (or any general weapon holder container).

### `getMagazineCargo` [AG | A3 0.50]
*Also in: Containers*
- `getMagazineCargo object` -> `Array` (object: Object)
Returns all magazines types and count from the cargo space

### `getRepairCargo` [AG | A3 0.56]
- `getRepairCargo vehicle` -> `Number` (vehicle: Object)
Returns the amount (1 is full) of repair resources in the cargo space of a repair vehicle. NOTE: Since Arma 3 v1.96 the return value for vehicles that are not configured to have ability to repair other vehicles is -1. (Prior to that the value was negative infinity)

### `getWeaponCargo` [AG | A3 0.50]
*Also in: Containers*
- `getWeaponCargo object` -> `Array` (object: Object)
Returns all weapons types and count from the cargo space

### `itemCargo` [AG | A3 0.50]
- `itemCargo object` -> `Array<String>` (object: Object)
Get array with items from ammo box (or any general weapon holder container).

### `magazineCargo` [A3 0.50]
*Also in: Containers*
- `magazineCargo object` -> `Array<String>` (object: Object)
Get array with magazines from ammo box (or any general weapon holder container).

### `magazinesAmmoCargo` [A3 1.22]
- `magazinesAmmoCargo vehicle` -> `Array<Array>` (vehicle: Object)
Returns an array of subarrays with the type names and ammo left of all the vehicle's cargo or container magazines.

### `removeWeaponAttachmentCargo` [A3 1.22]
- `object removeWeaponAttachmentCargo [weaponID,creatorID,attachment]` -> `Nothing` (object: Object, weaponID: Number, creatorID: Number, attachment: String)
Remove attachment linked to a weapon from the vehicle cargo space. WARNING: This is unofficial documentation. All Information here is as it exists in the Engine. It might not reflect the reality.

### `removeWeaponCargo` [A3 1.22]
- `object removeWeaponCargo [weaponID,creatorID]` -> `Nothing` (object: Object, weaponID: Number, creatorID: Number)
Remove weapon from the vehicle cargo space. WARNING: This is unofficial documentation. All Information here is as it exists in the Engine. It might not reflect the reality.

### `setAmmoCargo` [AL EG | A3 0.50]
- `vehicleName setAmmoCargo ammoCargo` -> `Nothing` (vehicleName: Object, ammoCargo: Number)
Set amount of ammo resources in cargo space of a rearm vehicle. Ammo resource is used to resupply vehicles that take ammo. Soldiers use individual magazines instead. The actual **quantity** to work with is determined by the model's class in CfgVehicles

### `setFuelCargo` [AL EG | A3 0.50]
- `vehicle setFuelCargo amount` -> `Nothing` (vehicle: Object, amount: Number)
Sets fuel amount in cargo space of refuel vehicles. Note that the carrying capacity of each side's refuel trucks differ.

### `setRepairCargo` [AL EG | A3 0.50]
- `vehicleName setRepairCargo amount` -> `Nothing` (vehicleName: Object, amount: Number)
Set amount of repair resources in cargo space of repair vehicle. Amount 1 is full cargo.

### `setVehicleAmmo` [AL EG | A3 0.50]
- `vehicleName setVehicleAmmo value` -> `Nothing` (vehicleName: Object, value: Number)
Sets how much ammunition (compared to a full state defined by the vehicle type) the vehicle has. Note that the ammo will be added only to local turrets. To check locality of turret use turretLocal.

### `weaponAccessoriesCargo` [A3 1.22]
*Also in: Containers, Unit Inventory*
- `container weaponAccessoriesCargo [weaponId, creatorId]` -> `Array` (container: Object, weaponId: Number, creatorId: Number)
Returns array with all items assigned to the given weapon in given cargo container. WARNING: This is unofficial documentation. All Information here is as it exists in the Engine. It might not reflect the reality.

### `weaponCargo` [A3 0.50]
*Also in: Unit Inventory, Containers*
- `weaponCargo box` -> `Array<String>` (box: Object)
Get array with weapons from ammo box (or any general weapon holder container).

**Also in this group:** `addWeapon` *(see Unit Inventory)*, `currentMagazine` *(see Unit Inventory)*, `currentMagazineDetail` *(see Unit Inventory)*, `magazines` *(see Unit Inventory)*, `magazinesAmmo` *(see Unit Inventory)*, `magazinesAmmoFull` *(see Unit Inventory)*, `magazinesDetail` *(see Unit Inventory)*, `removeWeapon` *(see Unit Inventory)*, `removeWeaponGlobal` *(see Unit Inventory)*, `setAmmo` *(see Unit Inventory)*, `setVehicleAmmoDef` *(see Unit Inventory)*, `weapons` *(see Unit Inventory)*, `weaponsItems` *(see Unit Inventory)*, `weaponsItemsCargo` *(see Containers)*


## Vehicle Loadouts

### `ammoOnPylon` [A3 1.70]
- `vehicle ammoOnPylon pylon` -> `Number | Boolean` (vehicle: Object, pylon: String | Number)
Returns ammo count on given pylon (or false on failure).

### `getAllPylonsInfo` [A3 2.02]
- `getAllPylonsInfo vehicle` -> `Array<Array>` (vehicle: Object)
Return an array with the vehicle's all pylons info. Note that the podObject can only be used for very few operations. It is not a real Entity. Note until Arma 3 v2.22 the relativeDir orientation was inverted.

### `getCompatiblePylonMagazines` [A3 1.72]
- `vehicle getCompatiblePylonMagazines pylon` -> `Array<String> | Array<Array<String>>` (vehicle: Object | String, pylon: Number | String)
Get array of compatible pylon magazines

### `getPylonMagazines` [A3 1.70]
- `getPylonMagazines vehicle` -> `Array<String>` (vehicle: Object)
Return array of magazines on pylons.

### `pylonAction` [AL EL | A3 2.22]
- `pylonAction [vehicle, pylon, actionPath, arguments]` -> `Anything` (vehicle: Object, pylon: Number | String, actionPath: String, arguments?: Anything)
Executes an action on a specific pylon. MP effect and locality depend on the specific action. Components and their actions: CameraComponent - SetLightState (arg bool, ret none) - GetLightState (arg none, ret bool) TransportPylonsComponent (pylon index -1, no component name, no component index) - GetLastFiredPylonIndex (no arg, ret scalar), returns the pylon index (note this is script index, which is 1-based) that last fired the gun, or -1 if the last firing was not from a pylon (can be used in Fired eventhandler) All pylons (Not on a component) - animateSource - Arg local, effect global. See animateSource pylonAction [vehicle player, 1, "animateSource", ["extendBoxSource", 1]];

### `setAmmoOnPylon` [A3 1.70]
- `vehicle setAmmoOnPylon [pylon, ammocount]` -> `Nothing` (vehicle: Object, pylon: Number | String, ammocount: Number)
Set count of ammo in magazine on pylon (supports pylon name since Arma 3 v1.94)

### `setPylonLoadout` [AL EL | A3 1.70]
- `vehicle setPylonLoadout [pylon, magazine, forced, turret]` -> `Boolean` (vehicle: Object, pylon: Number | String, magazine: String, forced?: Boolean=false, turret?: Turret Path=`[]`)
Adds/overrides loadout to a vehicle pylon. `TransportPylonsComponent` in vehicle config and `pylonWeapon` in the magazine config are required to run. NOTE: This command also adds the corresponding weapon if the vehicle does not have one, but will not remove one that is no longer used.

### `setPylonsPriority` [A3 1.70]
- `vehicle setPylonsPriority priorities` -> `Nothing` (vehicle: Object, priorities: Array<Number>)
Overrides default pylons priorities.

**Also in this group:** `animateBay` *(see Animations)*, `animatePylon` *(see Animations)*


## Waypoints

### `addWaypoint` [AG EG | A3 0.50]
- `groupName addWaypoint [center, radius, index, name]` -> `Waypoint` (groupName: Group, center: PositionAGL | PositionASL | Object, radius: Number, index?: Number=-1, name?: String="")
Adds (or inserts when index is given) a new waypoint to a group. The waypoint is placed randomly within a circle with the given center and radius. NOTE: For older titles and prior to Arma 3 v1.90, use setWaypointPosition if you need exact waypoint placement.

### `copyWaypoints` [A3 0.50]
- `groupTo copyWaypoints groupFrom` -> `Nothing` (groupTo: Group, groupFrom: Group)
Copy the chain of waypoints from source to target group. The target group will start to process waypoints from the first one.

### `createGuardedPoint` [A3 0.50]
- `createGuardedPoint [side, position, objectMapID, vehicle]` -> `Nothing` (side: Side, position: Object | Group | Position2D | Position3D, objectMapID: Number, vehicle: Object)
Adds a point guarded by the given side (scripted way of adding equivalent of "GUARDED BY" trigger in Editor). A closest AI group in the given side with assigned "GUARD" waypoint will attempt to secure this guard point. The actual guarded position is determined via the following rules: - Given "position" is always considered. It could be Object, Group, Position2D or Position3D. In every case, z coordinate will be ignored and point will be placed on nearest surface. - If "objectMapID" is not negative, the position of the object with the given ID is used (Overrides "position"). -1 to ignore this argument. z of the object position will be intact. - If the given "vehicle" is valid, the position of the vehicle is extracted and guarded (Overrides both "position" and "objectMapID"). objNull to ignore. z of the vehicle position will be intact. To be used with "GUARD" waypoint. NOTE: To know how does the "GUARD" waypoint work, see Waypoint:Guard.

### `currentWaypoint` [A3 0.50]
- `currentWaypoint groupName` -> `Number` (groupName: Group)
Returns the *index* of the current waypoint (**not** the waypoint in Waypoint Array format). - To determine the validity of the index, compare it to the waypoints count. - If all waypoints are completed, then the index is 1 greater than the last valid index. - If there are no waypoints, then the index is 0. By default, a group has one already-completed waypoint at their starting position, making the first waypoint number one, not zero.

### `customWaypointPosition` [A3 1.92]
- `customWaypointPosition` -> `Position`
Returns player's custom waypoint (<kbd>⇧ Shift</kbd> + Left Mouse Button) position.

### `deleteWaypoint` [AG EG | A3 0.50]
- `deleteWaypoint [group, index]` -> `Nothing` (group: Group, index: Number)
Removes the specified waypoint. NOTE: - When a waypoint is deleted, all other group waypoints are immediately re-indexed. See Example 2 for a deletion of all group's waypoints. - Deleting a group's current waypoint will *not* stop the group on its tracks.

### `enableUAVWaypoints` [A3 1.40]
*Also in: Remote Control*
- `uav enableUAVWaypoints enable` -> `Nothing` (uav: Object, enable: Boolean)
Enables/disables the option for player to set waypoints for UAV in AV terminal.

### `getWPPos` [AG | A3 0.50]
- `getWPPos [groupOrUnit, index]` -> `Position3D` (groupOrUnit: Group | Object, index: Number)
Returns the position of a selected waypoint of a given group. Waypoints include only those which were placed in the mission editor.

### `lockWP` [AL EL | A3 0.50]
- `groupName lockWP lock` -> `Nothing` (groupName: Object | Group, lock: Boolean)
Disable switching to next waypoint (current waypoint will never complete while lockwp is used). Sometimes used during cut-scenes.

### `setCurrentWaypoint` [AL | A3 0.50]
- `groupName setCurrentWaypoint waypoint` -> `Nothing` (groupName: Group, waypoint: Waypoint)
Sets the currently active waypoint for a group.

### `setWaypointBehaviour` [EG SE | A3 0.50]
- `waypoint setWaypointBehaviour mode` -> `Nothing` (waypoint: Waypoint, mode: String)
Switches the unit behaviour when the waypoint becomes active. See the AIBehaviour page for details of the effect of this command on AI units.

### `setWaypointCombatMode` [A3 0.50]
- `waypoint setWaypointCombatMode mode` -> `Nothing` (waypoint: Waypoint, mode: String)
Changes a group's combat mode when the waypoint becomes active.

### `setWaypointCompletionRadius` [A3 0.50]
- `waypoint setWaypointCompletionRadius radius` -> `Nothing` (waypoint: Waypoint, radius: Number)
The completion radius allows units to call the waypoint completed once they are inside of the given circle. If the given radius is less than unit’s or vehicle’s configured 'precision' then the latter is used. For example tank precision is 10m, if the given radius is 5m, the final radius will be 10m. For units in player’s group there is an additional multiplier x5 to the configured precision. Units that are fleeing and are not in player's Group will ignore the completion radius and would not be able to complete by proximity until they stop fleeing.

### `setWaypointDescription` [A3 0.50]
- `waypoint setWaypointDescription text` -> `Nothing` (waypoint: Waypoint, text: String)
Sets the description shown in the HUD while the waypoint is active.

### `setWaypointForceBehaviour` [A3 1.58]
- `waypoint setWaypointForceBehaviour state` -> `Nothing` (waypoint: Waypoint, state: Boolean)
Forces the behavior of waypoint, disables AUTOCOMBAT.

### `setWaypointFormation` [EG SE | A3 0.50]
- `waypoint setWaypointFormation formation` -> `Nothing` (waypoint: Waypoint, formation: String)
Switches the group formation when the waypoint becomes active.

### `setWaypointHousePosition` [A3 0.50]
- `waypoint setWaypointHousePosition pos` -> `Nothing` (waypoint: Waypoint, pos: Number)
For waypoints attached to a house, this defines the target buildingPos index.

### `setWaypointLoiterAltitude` [A3 2.00]
- `waypoint setWaypointLoiterAltitude loiterAltitude` -> `Nothing` (waypoint: Waypoint, loiterAltitude: Number)
Assigns loiter altitude to the provided waypoint.

### `setWaypointLoiterRadius` [A3 1.00]
- `waypoint setWaypointLoiterRadius radius` -> `Nothing` (waypoint: Waypoint, radius: Number)
Assignes loiter radius to waypoint

### `setWaypointLoiterType` [A3 1.00]
- `waypoint setWaypointLoiterType type` -> `Nothing` (waypoint: Waypoint, type: String)
Sets the waypoint loiter type.

### `setWaypointName` [A3 0.50]
- `waypoint setWaypointName name` -> `Nothing` (waypoint: Waypoint, name: String)
Changes the waypoint name.

### `setWaypointPosition` [A3 0.50]
- `waypoint setWaypointPosition [center, radius]` -> `Nothing` (waypoint: Waypoint, center: Object | PositionAGL | PositionASL, radius: Number)
Attempts to move given waypoint to a random position inside a circle with the given center and radius. The waypoint will be placed similar to `"NONE"` attribute in setVehiclePosition, even if the radius is 0, which means it could still be off center. In order to force waypoint to the exact position, similar to `"CAN_COLLIDE"` attribute, use a negative radius (see Example 2).

### `setWaypointScript` [A3 0.50]
- `waypoint setWaypointScript command` -> `Nothing` (waypoint: Waypoint, command: String)
Attaches a script to a scripted waypoint. In early versions of Arma, command consisted of a script name and additional script arguments and the script had to use SQS Syntax. The script receives the following arguments in _this variable: [group, position, target] + [the optional passed arguments]. The optional arguments are appended to the end of the arguments array. NOTE: **Arma 3:** In Arma 3, *command* argument can be a reference to .sqf script (it will have to explicitly end with **`.sqf`**) or a reference to `.sqs` script.

### `setWaypointSpeed` [EG SE | A3 0.50]
- `waypoint setWaypointSpeed mode` -> `Nothing` (waypoint: Waypoint, mode: String)
Switches the group speed mode when the waypoint becomes active.

### `setWaypointStatements` [A3 0.50]
- `waypoint setWaypointStatements [condition, statement]` -> `Nothing` (waypoint: Waypoint, condition: String, statement: String)
The waypoint is done only when the condition is fulfilled. When the waypoint is done, the statement expression is executed. Within the Condition & Statement code string: - this refers to the group leader - thisList refers to the group's units IMPORTANT: The **Condition** code is evaluated on the group owner's machine. When condition returns true, for some strange reason, the condition is evaluated one more time. The **OnActivation** code is executed **globally**, a.k.a on every client! See Waypoints.

### `setWaypointTimeout` [A3 0.50]
- `waypoint setWaypointTimeout [min, mid, max]` -> `Nothing` (waypoint: Waypoint, min: Number, mid: Number, max: Number)
Defines the time between condition satisfaction and waypoint finish (randomly from min to max, with an average value mid).

### `setWaypointType` [A3 0.50]
- `waypoint setWaypointType type` -> `Nothing` (waypoint: Waypoint, type: String)
Sets the waypoint type of given waypoint. More details at Waypoints.

### `setWaypointVisible` [EG | A3 0.50]
- `waypoint setWaypointVisible visible` -> `Nothing` (waypoint: Waypoint, visible: Boolean)
Sets the visibility of the given waypoint in 3D HUD view (for map visibility see showWaypoint).

### `setWPPos` [A3 0.50]
- `waypoint setWPPos pos` -> `Nothing` (waypoint: Waypoint, pos: PositionAGL)
Sets waypoint position. NOTE: This command is identical to `setWaypointPosition [pos, -1]` (see setWaypointPosition description for more information).

### `showWaypoint` [A3 0.50]
- `waypoint showWaypoint show` -> `Nothing` (waypoint: Waypoint, show: String)
Defines how waypoints are shown to the player in map view. For 3D HUD visibility see setWaypointVisible.

### `showWaypoints` [A3 1.00]
- `showWaypoints enabled` -> `Nothing` (enabled: Boolean)
Shows/Hides task HUD markers and waypoints that will fade out in time. Dependable on difficulty settings.

### `synchronizedWaypoints` [A3 0.50]
*Also in: Triggers*
- `synchronizedWaypoints obj` -> `Array<Waypoint>` (obj: Object | Waypoint)
Returns the list of waypoints synchronized with a given trigger or waypoint.

### `synchronizeWaypoint` [A3 0.50]
*Also in: Triggers*
- `triggerOrWaypoint synchronizeWaypoint waypoints` -> `Nothing` (triggerOrWaypoint: Object | Waypoint, waypoints: Array<Waypoint>)
Synchronizes the trigger or the waypoint with an array of waypoints.

### `waypointAttachedObject` [A3 0.50]
- `waypointAttachedObject waypoint` -> `Object` (waypoint: Waypoint)
Gets the object attached to the waypoint.

### `waypointAttachedVehicle` [A3 0.50]
- `waypointAttachedVehicle waypoint` -> `Object` (waypoint: Waypoint)
Gets the vehicle attached to the waypoint. A vehicle can be attached to a waypoint by - creating the waypoint on top of the vehicle in the 2D Editor - using waypointAttachVehicle

### `waypointAttachObject` [A3 0.50]
- `waypoint waypointAttachObject objectID` -> `Nothing` (waypoint: Waypoint, objectID: Number)
- `waypoint waypointAttachObject object` -> `Nothing` (waypoint: Waypoint, object: Object)
Attaches a static object via its numeric ID to the given waypoint. Not to be confused with synchronizeWaypoint! IMPORTANT: - The main syntax doesn't work in Arma 3 anymore. - The alternative syntax is (at least) available since Arma 2.

### `waypointAttachVehicle` [A3 0.50]
- `waypoint waypointAttachVehicle vehicleName` -> `Nothing` (waypoint: Waypoint, vehicleName: Object)
Attaches the Waypoint to the provided vehicle Object. IMPORTANT: Use this command to associate a transport with `"GETIN"` waypoint, other types of waypoints might or might not work. See also setWaypointType to set the waypoint type to "GETIN".

### `waypointBehaviour` [A3 0.50]
- `waypointBehaviour waypoint` -> `String` (waypoint: Waypoint)
Gets the waypoint behavior.

### `waypointCombatMode` [A3 0.50]
- `waypointCombatMode waypoint` -> `String` (waypoint: Waypoint)
Gets the waypoint's combat mode setting.

### `waypointCompletionRadius` [A3 0.50]
- `waypointCompletionRadius waypoint` -> `Number` (waypoint: Waypoint)
Gets the radius around the waypoint where the waypoint is completed.

### `waypointDescription` [A3 0.50]
- `waypointDescription waypoint` -> `String` (waypoint: Waypoint)
Gets the waypoint description.

### `waypointForceBehaviour` [A3 1.58]
- `waypointForceBehaviour waypoint` -> `Boolean` (waypoint: Waypoint)
Returns true if the waypoint behavior is forced.

### `waypointFormation` [A3 0.50]
- `waypointFormation waypoint` -> `String` (waypoint: Waypoint)
Gets the waypoint formation.

### `waypointHousePosition` [A3 0.50]
- `waypointHousePosition waypoint` -> `Number` (waypoint: Waypoint)
Returns buildingPos index assigned to the waypoint.

### `waypointLoiterAltitude` [A3 2.00]
- `waypointLoiterAltitude waypoint` -> `Number` (waypoint: Waypoint)
Gets the waypoint loiter altitude.

### `waypointLoiterRadius` [A3 1.00]
- `waypointLoiterRadius waypoint` -> `Number` (waypoint: Waypoint)
Gets the waypoint's loiter radius.

### `waypointLoiterType` [A3 1.00]
- `waypointLoiterType waypoint` -> `String` (waypoint: Waypoint)
Gets the waypoint loiter type. Waypoint uses format Waypoint.

### `waypointName` [A3 0.50]
- `waypointName waypoint` -> `String` (waypoint: Waypoint)
Gets the waypoint name.

### `waypointPosition` [A3 0.50]
- `waypointPosition [groupOrUnit, index]` -> `PositionAGL` (groupOrUnit: Group | Object, index: Number)
Get provided waypoint's position.

### `waypoints` [AG | A3 0.50]
- `waypoints groupName` -> `Array<Waypoint>` (groupName: Group | Object)
Returns an array of waypoints for the specified unit/group.

### `waypointScript` [A3 0.50]
- `waypointScript waypoint` -> `String` (waypoint: Waypoint)
Gets the waypoint script.

### `waypointsEnabledUAV` [A3 1.40]
*Also in: Remote Control*
- `waypointsEnabledUAV uav` -> `Boolean` (uav: Object)
Checks if the UAV has waypoints enabled.

### `waypointShow` [A3 0.50]
- `waypointShow waypoint` -> `String` (waypoint: Waypoint)
A getter for showWaypoint command.

### `waypointSpeed` [A3 0.50]
- `waypointSpeed waypoint` -> `String` (waypoint: Waypoint)
Gets the waypoint speed.

### `waypointStatements` [A3 0.50]
- `waypointStatements waypoint` -> `Array` (waypoint: Waypoint)
Gets the waypoint statements.

### `waypointTimeout` [A3 0.50]
- `waypointTimeout waypoint` -> `Array` (waypoint: Waypoint)
Gets the waypoint timeout values.

### `waypointTimeoutCurrent` [A3 1.08]
- `waypointTimeoutCurrent group` -> `Number` (group: Group)
Gets the current timeout for currentWaypoint of a group or -1 if countdown is not in progress.

### `waypointType` [A3 0.50]
- `waypointType waypoint` -> `String` (waypoint: Waypoint)
Gets the waypoint type. NOTE: See Waypoints - Waypoint Types for more information.

### `waypointVisible` [A3 0.50]
- `waypointVisible waypoint` -> `Boolean` (waypoint: Waypoint)
A getter for setWaypointVisible command. WARNING: Returns **0** (Number) instead of Booleanfor an invalid waypoint.

**Also in this group:** `setMusicEffect` *(see Sounds)*, `setSoundEffect` *(see Sounds)*, `setTitleEffect` *(see Triggers)*, `synchronizeTrigger` *(see Triggers)*


## Weapon Pool

### `addItemPool` [A3 1.04]
- `addItemPool [itemName, count]` -> `Nothing` (itemName: String, count: Number)
Adds count items of type name into the weapon pool (used in the campaign to transfer items to the next mission)

### `addMagazinePool` [A3 0.50]
- `addMagazinePool [magazineName, count]` -> `Nothing` (magazineName: String, count: Number)
Adds magazines to the magazine pool, of which the player may choose in the following mission. Available in campaigns only.

### `addWeaponPool` [A3 0.50]
- `addWeaponPool [weaponName, count]` -> `Nothing` (weaponName: String, count: Number)
Add weapons to the weapon pool, of which the player may choose in the following mission. Available in campaigns only.

### `clearItemPool` [A3 1.00]
- `clearItemPool` -> `Nothing`
Removes all items from the weapon pool (used in campaigns to transfer items to the next mission).

### `clearMagazinePool` [A3 0.50]
- `clearMagazinePool` -> `Nothing`
Removes all magazines from the magazine pool, of which the player may choose in the following missions. Available in campaigns only.

### `clearWeaponPool` [A3 0.50]
- `clearWeaponPool` -> `Nothing`
Remove all weapons from the weapon pool, of which the player may choose in the following missions. Available in campaigns only.

### `fillWeaponsFromPool` [A3 0.50]
- `fillWeaponsFromPool unit` -> `Nothing` (unit: Object)
Adds magazines from the campaign pool to the given unit, depending on his weapons. Available in campaigns only.

### `loadStatus` [A3 0.50]
*Also in: Mission Information*
- `object loadStatus entryName` -> `Boolean` (object: Object, entryName: String)
Loads object's properties from Objects.sav file in campaign directory (from entry name).

### `pickWeaponPool` [A3 0.50]
- `pickWeaponPool object` -> `Nothing` (object: Object)
Transfers weapons and magazines from cargo of object into the weapon pool. This is used in the campaign to transfer weapons into the next mission.

### `putWeaponPool` [A3 0.50]
- `putWeaponPool object` -> `Nothing` (object: Object)
Transfers weapons and magazines from weapon pool into cargo of given object. Used in campaign to transfer weapons into next mission.

### `queryItemsPool` [A3 1.12]
- `queryItemsPool name` -> `Number` (name: String)
Returns the number of items of type in the weapon pool (used in campaigns to transfer weapons to the next mission).

### `queryMagazinePool` [A3 0.50]
- `queryMagazinePool name` -> `Number` (name: String)
Return number of magazines of type name in magazine pool (used in campaign to transfer magazines into next mission).

### `queryWeaponPool` [A3 0.50]
- `queryWeaponPool name` -> `Number` (name: String)
Return number of weapons of type name in weapon pool (used in campaign to transfer weapons into next mission).

### `saveStatus` [A3 0.50]
*Also in: Mission Information*
- `object saveStatus name` -> `Boolean` (object: Object, name: String)
Saves object's properties to Objects.sav file in campaign directory as entry name.


## Weapons

### `canDeployWeapon` [AL | A3 2.06]
- `canDeployWeapon unit` -> `Boolean` (unit: Object)
Returns true if a unit's weapon can be deployed.

### `canFire` [AG | A3 0.50]
- `canFire unitName` -> `Boolean` (unitName: Object)
Returns true if the given vehicle is still able to fire. For the command to return true, vehicle must be alive, have weapon operator and the weapon cannot be damaged ≥ 0.9 but can be empty due to running out of ammo. If mission starts with vehicle having no ammo or setVehicleAmmo 0 command is executed on the vehicle, then canFire will always report false for it.

### `compatibleItems` [A3 2.10]
- `compatibleItems weapon` -> `Array<String>` (weapon: String)
- `compatibleItems [weapon, slot]` -> `Array<String>` (weapon: String, slot: String)
Returns all items (attachments) that can be mounted on the given weapon.

### `compatibleMagazines` [A3 2.10]
- `compatibleMagazines weaponOrAmmo` -> `Array<String>` (weaponOrAmmo: String)
- `compatibleMagazines [weapon, muzzle]` -> `Array<String>` (weapon: String, muzzle: String)
Returns all magazines that can be loaded in the given weapon or all magazines containing the provided ammo. No compatible magazines are returned for submunition or missiles.

### `compatibleWeapons` [A3 2.22]
- `compatibleWeapons name` -> `Array<Array>` (name: String)
Returns all compatible weapons for given weapon item, weapon magazine or weapon slot.

### `currentMuzzle` [A3 0.50]
- `currentMuzzle unit` -> `String` (unit: Object)
Returns a unit's current weapon muzzle. Does not work on vehicles.

### `currentThrowable` [A3 1.48]
*Also in: Unit Inventory*
- `currentThrowable unit` -> `Array` (unit: Object)
Returns currently selected throwable (and the muzzle it is loaded into), which will be launched if the user presses <kbd>G</kbd>.

### `currentVisionMode` [AG | A3 0.50]
- `currentVisionMode entity` -> `Number` (entity: Object)
- `currentVisionMode [entity]` -> `Array` (entity: Object) [since arma3 2.08]
- `vehicle currentVisionMode turretPath` -> `Array` (vehicle: Object, turretPath: Turret Path) [since arma3 2.08]
- `unit currentVisionMode weapon` -> `Array` (unit: Object, weapon: String) [since arma3 2.08]
Returns current vision mode of unit's weapon. Vision mode could be one of: - 0 - normal vision - 1 - night vision - 2 - thermal vision Alternative syntaxes additionally return FLIR index (see setCamUseTI) of the thermal vision mode (See also "VisionModeChanged" entity event handler)

### `currentWeapon` [A3 0.50]
*Also in: Unit Inventory*
- `currentWeapon vehicle` -> `String` (vehicle: Object)
Return the name of the currently selected weapon (on the primary turret for vehicles).

### `currentWeaponMode` [A3 0.50]
- `currentWeaponMode gunner` -> `String` (gunner: Object)
Returns current weapon mode of unit's weapon. WARNING: This command will return 0 Number if given object is a vehicle instead of a person. You can alternatively use `_muzzle = weaponState player select 2;`

### `currentZeroing` [AL | A3 0.50]
- `currentZeroing object` -> `Number` (object: Object)
- `object currentZeroing [weaponClass, muzzleClass]` -> `Array` (object: Object, weaponClass: String, muzzleClass?: String=currently active muzzle or first that is found) [since arma3 2.04]
Returns current zeroing.

### `disableNVGEquipment` [AG EG | A3 1.52]
- `vehicle disableNVGEquipment state` -> `Nothing` (vehicle: Object, state: Boolean)
Enables or disables transport NV (Night Vision). To disable TI (Thermal Imaging) use disableTIEquipment.

### `disableTIEquipment` [AG EG | A3 0.50]
- `vehicle disableTIEquipment state` -> `Nothing` (vehicle: Object, state: Boolean)
Disables TI (Thermal Imaging) equipment for given vehicle. NOTE: In older versions of Arma this command would also disable NV (Night Vision), but since Arma 3 v1.54 this command disables only TI. Use disableNVGEquipment to disable NV.

### `enableIRLasers` [AL EG | A3 0.50]
- `unitOrGroup enableIRLasers value` -> `Nothing` (unitOrGroup: Object | Group, value: Boolean)
Allows the AI to use IR lasers. Units should be in "Combat" behaviour.

### `enableReload` [AG EL | A3 0.50]
- `object enableReload enable` -> `Nothing` (object: Object, enable: Boolean)
Enable / disable auto-reload (including AI) when magazine is empty. Default - enabled.

### `enableWeaponDisassembly` [AG EG | A3 1.68]
- `enableWeaponDisassembly enable` -> `Nothing` (enable: Boolean)
- `entity enableWeaponDisassembly enable` -> `Nothing` (entity: Object, enable: Boolean)
Enables or disables disassembly of static weapons. Could be applied to local player, to another unit or to static weapon directly.

### `getShotParents` [A3 1.62]
- `getShotParents projectile` -> `Array` (projectile: Object)
Returns shot information for the given projectile. If shot was fired by a soldier on foot or in FFV position in vehicle, the soldier is returned for the vehicle.

### `hasWeapon` [AG | A3 0.50]
*Also in: Unit Inventory*
- `unitName hasWeapon weaponName` -> `Boolean` (unitName: Object, weaponName: String)
Checks if a unit has the given weapon in hands or on back/in holster. Weapons inside unit containers such as vest and backpack are not counted.

### `isLaserOn` [AL EG | A3 1.78]
- `isLaserOn entity` -> `Boolean` (entity: Object)
- `vehicle isLaserOn turret` -> `Boolean` (vehicle: Object, turret: Turret Path) [since arma3 2.12]
Returns true if the vehicle has its laser turned on. Not to be confused with isIRLaserOn which is for units. Main syntax is for primary gunner turret.

### `isManualFire` [AG | A3 0.50]
- `isManualFire vehicleName` -> `Boolean` (vehicleName: Object)
Returns true if manual fire is on. Manual fire could either be selected in vehicle action menu (if available) or with action "ManualFire" and "ManualFireCancel". Always returns false for a soldier.

### `isThrowable` [A3 2.18]
*Also in: Unit Inventory*
- `isThrowable magazine` -> `Boolean` (magazine: String)
Returns true if the given magazine is a throwable.

### `isWeaponDeployed` [AG | A3 1.42]
- `isWeaponDeployed unit` -> `Boolean` (unit: Object)
- `isWeaponDeployed [unit, onGround]` -> `Boolean` (unit: Object, onGround?: Boolean) [since arma3 2.06]
Returns true if weapon is currently deployed.

### `isWeaponRested` [AL | A3 1.42]
- `isWeaponRested unit` -> `Boolean` (unit: Object)
Returns true if weapon is currently rested.

### `laserTarget` [AG | A3 0.50]
- `laserTarget entity` -> `Object` (entity: Object)
- `vehicle laserTarget turret` -> `Object` (vehicle: Object, turret: Turret Path) [since arma3 2.12]
Returns the laser target object created by given unit (vehicle or soldier) when using a laser targeting device. The main syntax targets the primary gunner turret.

### `loadMagazine` [A3 0.50]
*Also in: Turrets*
- `transport loadMagazine [turretPath, weaponName, magazineName]` -> `Nothing` (transport: Object, turretPath: Turret Path, weaponName: String, magazineName: String)
Initiates the loading action on given weapon of the turret of a transport. So the new magazine is not available instantly, yet according to the reloadTime. The turret has to be manned. One can also change the magazine if its respective weapon is not selected.

### `missileState` [A3 2.18]
- `missileState munition` -> `Array` (munition: Object)
Get the provided *guided* missile's engine, target lock and flight profile states.

### `missileTarget` [A3 1.92]
- `missileTarget munition` -> `Object` (munition: Object)
Returns a guided missile's target.

### `missileTargetPos` [A3 1.92]
- `missileTargetPos munition` -> `PositionASL` (munition: Object)
Returns a guided missile's target position.

### `needReload` [A3 0.50]
- `needReload entity` -> `Number` (entity: Object)
- `entity needReload muzzle` -> `Number` (entity: Object, muzzle: String) [since arma3 2.22]
Returns how much vehicle wants to reload its weapons.

### `reload` [A3 0.50]
- `reload unitName` -> `Nothing` (unitName: Object)
- `unit reload [muzzle, magazine]` -> `Boolean` (unit: Object, muzzle?: String=currentMuzzle, magazine?: String=given muzzle magazine) [since arma3 2.08]
Main syntax: Reload first found muzzle that needs reloading (with some inconsistencies). Alternative syntax: this syntax allows to reload given muzzle with given magazine while playing proper animation. If *param* is omitted or is empty string, default value is used. The default behaviour is to find the best matching magazine for the provided muzzle from the pool of available magazines. If specific magazine is requested, the reload will fail if unit has run out of this type of magazines. If an empty array `[]` is given, the behaviour is similar to pressing the "Reload" key. The command reloads the given muzzle but does not select it. In case of throwable muzzles, each throwable has its own muzzle, they are autoreloaded after throw. Using reload on the throwable muzzle will just swap throwable for another one of the same type from inventory.

### `reloadEnabled` [A3 0.50]
- `reloadEnabled unitName` -> `Boolean` (unitName: Object)
A getter for enableReload. The value returned is wether or not auto-reload is enabled for current client only.

### `selectThrowable` [A3 2.18]
*Also in: Unit Inventory*
- `unit selectThrowable throwable` -> `Boolean` (unit: Object, throwable: String)
Selects current throwable, which will be launched if the user presses <kbd>G</kbd>.

### `selectWeapon` [AL EG | A3 0.50]
- `unitName selectWeapon muzzleName` -> `Nothing` (unitName: Object, muzzleName: String)
- `unit selectWeapon [weapon, muzzle, firemode]` -> `Boolean | Nothing` (unit: Object, weapon: String, muzzle: String, firemode: String) [since arma3 2.08]
Selects the given weapon. NOTE: Passing empty string will not deselect current weapon. Use 'SwitchWeapon' action instead: `player action ["SwitchWeapon", player, player, -1]`

### `setShotParents` [AG EG SE | A3 1.66]
- `projectile setShotParents [vehicle, instigator]` -> `Nothing` (projectile: Object, vehicle: Object, instigator: Object)
Sets vehicle and instigator pair for the given projectile.

### `setWeaponReloadingTime` [AL EL | A3 0.50]
- `vehicle setWeaponReloadingTime [gunner, muzzleName, reloadTime]` -> `Boolean` (vehicle: Object, gunner: Object, muzzleName: String, reloadTime: Number)
Sets reloading **phase** on the given weapon's current ammo round. IMPORTANT: This command does **not** change a weapon's (e.g soldier's rifle) *magazine* reloading time but changes **the ammo reloading state** before the next round is shot.

### `setWeaponZeroing` [A3 2.04]
- `object setWeaponZeroing [weaponClass, muzzleClass, zeroingIndex]` -> `Boolean` (object: Object, weaponClass: String, muzzleClass: String, zeroingIndex: Number)
Sets zeroing of given weapon and muzzle for given unit or vehicle.

### `throwables` [A3 2.18]
*Also in: Unit Inventory*
- `throwables unit` -> `Array<Array>` (unit: Object)
- `throwables [unit, includeEmpty]` -> `Array<Array>` (unit: Object, includeEmpty?: Boolean=false) [since arma3 2.22]
Returns all throwables in unit inventory in currentThrowable format.

### `weaponDirection` [AG | A3 0.50]
*Also in: Unit Control*
- `vehicleName weaponDirection weaponName` -> `Vector3D` (vehicleName: Object, weaponName: String)
Returns the direction that the vehicle weapon is aiming in. For addons the weapon name must be an entry in CfgWeapons. NOTE: Turret and gun angle in degrees can also be obtained using animationSourcePhase or animationPhase commands.

### `weaponDisassemblyEnabled` [AG | A3 2.14]
- `weaponDisassemblyEnabled entity` -> `Boolean` (entity: Object)
Returns if weapon disassembly is enabled. As disassembly can be enabled/disabled on both player and weapon, it might be necessary to check both. IMPORTANT: Beware that when the weapon disassembly is disabled on the player, it is tracking the unit itself. If the player leaves the server and another player joins into the same playable unit, they will not have the option to disassemble either.

### `weaponInertia` [A3 1.48]
- `weaponInertia unit` -> `Array` (unit: Object)
Returns current rate of how much the weapon view is distorted because of quick aiming.

### `weaponReloadingTime` [A3 2.06]
- `vehicle weaponReloadingTime [gunner, muzzleName]` -> `Number` (vehicle: Object, gunner: Object, muzzleName: String)
Returns current ammo round reloading phase. For a magazine reloading phase see weaponState command.

### `weaponsInfo` [A3 2.10]
- `unit weaponsInfo [weaponOrMuzzle, onlyLoaded]` -> `Array<Array>` (unit: Object, weaponOrMuzzle: String, onlyLoaded?: Boolean=false)
Returns entity's weapons information including weapon index and firemode.

### `weaponState` [A3 0.50]
- `weaponState unit` -> `Array` (unit: Object)
- `weaponState [vehicle, turretPath, weapon, muzzle, firemode]` -> `Array` (vehicle: Object, turretPath: Turret Path, weapon?: String=`""`, muzzle?: String=`""`, firemode?: String=`""`)
- `unit weaponState weaponOrMuzzle` -> `Array` (unit: Object, weaponOrMuzzle: String) [since arma3 2.06]
Returns the given or currently selected weapon state for unit or vehicle. With Syntax 2, if no optional arguments are present, currently selected weapon is queried. NOTE: **Arma 3:** Since Arma 3 v1.70 this command has been improved and extended: - A vehicle's weapon query doesn't need a weapon operator provided the weapon or muzzle is specified in optional param. (keep in mind that by default a vehicle has no weapons selected) - Driver turret can now be accessed as well with turret path [-1]. - Muzzle name is supported as well as weapon name. The command searches for weapon first, then if not found, muzzle is searched for.

**Also in this group:** `aimedAtTarget` *(see Object Manipulation)*, `enableGunLights` *(see Lights)*, `fire` *(see Unit Control)*, `fireAtTarget` *(see Unit Control)*, `forceWeaponFire` *(see Unit Control)*, `getWeaponSway` *(see Stamina System)*, `isFlashlightOn` *(see Object Manipulation)*, `setMissileTarget` *(see Object Manipulation)*, `setMissileTargetPos` *(see Object Manipulation)*, `weaponLowered` *(see Object Manipulation)*

