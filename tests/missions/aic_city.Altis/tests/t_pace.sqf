// an attack keeps its pace: squads that go into a town (AIC_fnc_orderAssault) walk in steadily
// while nobody is there, are in COMBAT at the edge of a place the enemy owns (for a while), when he is
// known at their goal or shoots at them, and go on when he has been gone for a minute (AIC_fnc_attackPace)
private _id = "PACE";
private _loc = (nearestLocations [[16780, 12600, 0], ["NameCityCapital", "NameCity", "NameVillage"], 1500]) param [0, locationNull];
if (isNull _loc) exitWith { [_id, "no town near Pyrgos' grid on this map"] call AIC_T_skip; };
private _pos = locationPosition _loc;
_pos = [_pos select 0, _pos select 1, 0];
private _r = 250;
private _c = [west, [["useArtillery", false], ["useAir", false], ["nightAssaults", false], ["dynamicSquads", false]]] call AIC_T_cmd;
private _obj = [_c, _pos, text _loc, _r, 3, "LOCATION"] call AIC_fnc_addObjective;
_obj set ["owner", east];
private _objId = _obj get "id";
private _from = [_pos, [300, 450, 560, 680, 800], 30, 14] call AIC_T_dryDir;
if (_from < 0) exitWith { [_id, "no dry way into the town"] call AIC_T_skip; };
private _squads = [-12, 12] apply { [west, [_pos getPos [520, _from + _x], 60] call AIC_fnc_roadPos, 8] call AIC_T_squad };
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
{ [_c, _x, "ATTACK", _pos, _objId, true] call AIC_fnc_issueOrder; } forEach _squads;
private _a = (_c getOrDefault ["assaults", createHashMap]) getOrDefault [_objId, createHashMap];
_a set ["state", "GO"];
_a set ["goTime", time];
{ [_c, _x, "ATTACK", _pos, _objId, true] call AIC_fnc_issueOrder; } forEach _squads;
{ { _x allowDamage false; } forEach (units _x); } forEach _squads;

// (the man in the middle of the squad, not the leader who runs ahead)
private _fnc_mid = {
    params ["_g", "_to"];
    private _ds = (units _g) apply { _x distance2D _to };
    _ds sort true;
    _ds select floor ((count _ds) / 2)
};
private _fnc_in = { (waypointType [_this, currentWaypoint _this]) isEqualTo "SAD" };
// switched off: in COMBAT from the start line on, as before
private _fnc_asks = {
    private _w = (waypoints _this) select { (waypointType _x) isEqualTo "SAD" };
    [count _w > 0, _w apply { [waypointBehaviour _x, waypointCombatMode _x] }]
};
private _was = (_squads select 0) call _fnc_asks;
(_c get "settings") set ["steadyAssaults", false];
private _orders = [["ATTACK", _pos, _objId], ["REINFORCE", _pos, ""]] apply {
    [_c, _squads select 0, _x select 0, _x select 1, _x select 2, true] call AIC_fnc_issueOrder;
    (_squads select 0) call _fnc_asks
};
(_c get "settings") set ["steadyAssaults", true];
[_c, _squads select 0, "ATTACK", _pos, _objId, true] call AIC_fnc_issueOrder;
[_id, _was select 0 && { ((_was select 1) findIf { _x isNotEqualTo ["AWARE", "YELLOW"] }) < 0 }, format ["the attack waypoints ask for a steady pace (%1)", _was select 1]] call AIC_T_check;
[_id, (_orders findIf { !(_x select 0) || { ((_x select 1) findIf { _x isNotEqualTo ["COMBAT", "RED"] }) >= 0 } }) < 0, format ["with steadyAssaults off they ask for COMBAT, RED (%1)", _orders apply { _x select 1 }]] call AIC_T_check;

private _t = time;
private _fnc_start = {
    _t = time;
    waitUntil { sleep 1; (_squads findIf { !(_x call _fnc_in) }) < 0 || { time - _t > 120 } };
    (_squads findIf { !(_x call _fnc_in) }) < 0
};
private _there = call _fnc_start;
[_id, _there, format ["both squads are at their start line (after %1 s)", round (time - _t)]] call AIC_T_check;

// --- a squad that is held in COMBAT on its way in and moves little is not stuck: it keeps its order
private _recs = _squads apply { (_c get "groupData") get (hashValue _x) };
// (the setting off is the proof that such a squad would get its order again)
private _new = [true, false] apply {
    (_c get "settings") set ["steadyAssaults", _x];
    { _x setBehaviourStrong "COMBAT"; } forEach _squads;
    sleep 1;
    {
        private _r = _recs select _forEachIndex;
        { _r set _x; } forEach [["lastPos", getPosATL (leader _x)], ["lastMoveTime", time - 400], ["lastEngaged", -1e6], ["stuckCount", 0]];
    } forEach _squads;
    private _tokens = _squads apply { _x getVariable ["AIC_orderToken", 0] };
    [_c] call AIC_fnc_monitorOrders;
    [0, 1] apply { ((_squads select _x) getVariable ["AIC_orderToken", 0]) != (_tokens select _x) }
};
(_c get "settings") set ["steadyAssaults", true];
[_id, (_new select 0) isEqualTo [false, false], format ["in COMBAT and slow is not stuck: no new order (%1 m from the middle)", _squads apply { round ((leader _x) distance2D _pos) }]] call AIC_T_check;
[_id, (_new select 1) isEqualTo [true, true], format ["(without the pace script it would be: new orders %1)", _new select 1]] call AIC_T_check;
{ [_c, _x, "ATTACK", _pos, _objId, true] call AIC_fnc_issueOrder; } forEach _squads;
_there = call _fnc_start;
[_id, _there, format ["both are back on their way in (after %1 s)", round (time - _t)]] call AIC_T_check;

// --- nobody there, and not the enemy's: in at a steady pace
_obj set ["owner", sideUnknown];
// (the first one met somebody there before and was thrown back, the second one met nobody)
{ _x set ["paceGuess", [_objId, time, _forEachIndex == 0]]; } forEach _recs;
{ _x setBehaviourStrong "AWARE"; } forEach _squads;
private _to = _squads apply { waypointPosition [_x, currentWaypoint _x] };
private _d0 = []; { _d0 pushBack ([_x, _to select _forEachIndex] call _fnc_mid); } forEach _squads;
private _near = +_d0;
private _looks = 0;
private _aware = 0;
_t = time;
waitUntil {
    sleep 5;
    { private _i = _forEachIndex; _near set [_i, (_near select _i) min ([_x, _to select _i] call _fnc_mid)]; } forEach _squads;
    { _looks = _looks + 1; if ((behaviour (leader _x)) isEqualTo "AWARE") then { _aware = _aware + 1; }; } forEach _squads;
    time - _t > 75 || { (_near findIf { _x > 50 }) < 0 }
};
private _way = [0, 1] apply { (_d0 select _x) - (_near select _x) };
[_id, _aware >= _looks * 0.9 && { ([0, 1] findIf { (_near select _x) > 50 && { (_way select _x) < 45 } }) < 0 }, format ["nobody there: in at a steady pace (%1 m in %2 s, %3 m to go, AWARE at %4 of %5 looks)", _way apply { round _x }, round (time - _t), _near apply { round _x }, _aware, _looks]] call AIC_T_check;

[_id, !("paceGuess" in (_recs select 0)) && { "paceGuess" in (_recs select 1) }, "outside again: the one who met somebody there will be careful the next time, the other keeps his time"] call AIC_T_check;
// (two orders in one frame: one script goes on, not two)
isNil { { [_c, _squads select 0, "ATTACK", _pos, _objId, true] call AIC_fnc_issueOrder; } forEach [1, 2]; true };
private _stale = [_c, _squads select 0, _recs select 0, ((_squads select 0) getVariable ["AIC_orderToken", 0]) - 1] spawn AIC_fnc_attackPace;
sleep 7;
[_id, scriptDone _stale, "the pace script of an older order ends"] call AIC_T_check;
private _scripts = { "attackPace" in (str _x) } count diag_activeSQFScripts;
[_id, _scripts <= 2, format ["one pace script per squad, also after two orders at once (%1 for 2 squads)", _scripts]] call AIC_T_check;
(_recs select 1) deleteAt "paceGuess";

// --- it is the enemy's: careful at its edge, but not for ever
private _b = _squads select 1;
private _recB = (_c get "groupData") get (hashValue _b);
_obj set ["owner", east];
_t = time;
waitUntil { sleep 1; (behaviour (leader _b)) isEqualTo "COMBAT" || { time - _t > 60 } };
[_id, (behaviour (leader _b)) isEqualTo "COMBAT" && { "paceGuess" in _recB }, format ["at the edge of a place of the enemy's: as in a fight (%1 s, %2 m from the middle)", round (time - _t), round ((leader _b) distance2D _pos)]] call AIC_T_check;
// (the commander's look at squads that stay in COMBAT for no reason leaves it alone)
[_c] call AIC_fnc_monitorOrders;
sleep 2;
[_id, (behaviour (leader _b)) isEqualTo "COMBAT", "and the commander's next look does not change that"] call AIC_T_check;
_recB set ["paceGuess", [_objId, time - 300, false]];
_t = time;
waitUntil { sleep 1; (behaviour (leader _b)) isEqualTo "AWARE" || { time - _t > 90 } };
[_id, (behaviour (leader _b)) isEqualTo "AWARE" && { time - _t > 45 }, format ["nobody met there: at a walk again (%1 s)", round (time - _t)]] call AIC_T_check;

// --- an enemy is reported at its goal: careful again
_c set ["knownEnemies", [createHashMapFromArray [["pos", waypointPosition [_b, currentWaypoint _b]], ["lastSeen", time], ["type", "INF"], ["power", 4], ["group", grpNull]]]];
_t = time;
waitUntil { sleep 1; (behaviour (leader _b)) isEqualTo "COMBAT" || { time - _t > 20 } };
[_id, (behaviour (leader _b)) isEqualTo "COMBAT" && { (combatMode _b) isEqualTo "RED" }, format ["an enemy reported at its goal: the squad goes in as in a fight (%1 s)", round (time - _t)]] call AIC_T_check;
[_id, (_recB getOrDefault ["paceGuess", ["", 0, false]]) select 2, "that counts as somebody met there"] call AIC_T_check;
_c set ["knownEnemies", []];
_obj set ["owner", sideUnknown];

// --- two men open fire from the houses ahead of the first squad, then they are out of sight
private _g = _squads select 0;
private _at = [];
{
    private _d = _x;
    {
        private _p = (leader _g) getPos [_d, ((leader _g) getDir _pos) + _x];
        if (_at isEqualTo [] && { !surfaceIsWater _p } && { ([objNull, "VIEW"] checkVisibility [AGLToASL [_p select 0, _p select 1, 1.5], eyePos (leader _g)]) > 0.6 }) then { _at = _p; };
    } forEach [0, 15, -15, 30, -30, 45, -45, 60, -60, 90, -90];
} forEach [80, 60, 100, 40, 25];
if (_at isEqualTo []) then { _at = (leader _g) getPos [40, (leader _g) getDir _pos]; };
private _foe = createGroup [east, true];
for "_i" from 0 to 1 do {
    private _u = _foe createUnit ["O_Soldier_F", _at getPos [2 * _i, 90], [], 0, "NONE"];
    _u allowDamage false; _u disableAI "PATH"; _u setUnitPos "UP";
    _u doWatch (leader _g);
};
_foe setBehaviourStrong "COMBAT"; _foe setCombatMode "RED";
{ _foe reveal [_x, 4]; } forEach (units _g);
{ _g reveal [_x, 4]; } forEach (units _foe);
private _rec = (_c get "groupData") get (hashValue _g);
private _fought = false;
private _burst = 0;
_t = time;
waitUntil {
    sleep 1;
    // (an order a second would keep them aiming and never firing)
    if (time > _burst) then { _burst = time + 8; { _x doSuppressiveFire (eyePos (leader _g)); } forEach (units _foe); };
    _fought = _fought || { (behaviour (leader _g)) isEqualTo "COMBAT" && { ((_rec getOrDefault ["lastHit", -1e6]) max (_rec getOrDefault ["lastPassed", -1e6])) > _t } };
    (_fought && { time - _t > 20 }) || { time - _t > 60 }
};
[_id, _fought, format ["shot at from %2 m, the squad fights (%1 s)", round (time - _t), round (_at distance2D (leader _g))]] call AIC_T_check;
_foe setCombatMode "BLUE";
{ _x setPosATL (_pos getPos [3500, _from + 10 * _forEachIndex]); } forEach (units _foe);
private _knows = ((units _foe) findIf { (_g knowsAbout _x) > 0 }) >= 0;
// (he stays AWARE: the engine may change that for a moment when it takes up a waypoint)
private _ahead = waypointPosition [_g, currentWaypoint _g];
private _d1 = [_g, _ahead] call _fnc_mid;
private _least = _d1;
private _calm = -1;
private _since = -1;
private _row = 0;
private _chasing = [];
_t = time;
waitUntil {
    sleep 1;
    private _dist = [_g, _ahead] call _fnc_mid;
    _least = _least min _dist;
    if ((behaviour (leader _g)) isEqualTo "AWARE") then { if (_since < 0) then { _since = time - _t; }; } else { _since = -1; };
    if (_calm < 0 && { _since >= 0 } && { time - _t - _since > 6 }) then { _calm = _since; };
    // (how many are still sent after men who are not there any more: that is the engine's leader, for the log)
    if (_calm >= 0 && { time - _t - _calm > 10 }) then { _chasing pushBack ({ (currentCommand _x) isEqualTo "ATTACK" } count (units _g)); };
    if (time > _row) then {
        _row = time + 15;
        diag_log text format ["AIC_TEST|PACE|INFO|t=%1: %2 %3, %4 m to go, last shot at %5 s ago, wp %6 of %7", round (time - _t), behaviour (leader _g), combatMode _g, round _dist, round (time - ((_rec getOrDefault ["lastHit", -1e6]) max (_rec getOrDefault ["lastPassed", -1e6]))), currentWaypoint _g, count (waypoints _g)];
    };
    count _chasing > 10 || { time - _t > 170 }
};
[_id, _calm > 35 && { _calm < 110 }, format ["he is gone: no longer in COMBAT after %1 s (still known: %2)", round _calm, _knows]] call AIC_T_check;
// (no check: its leader may keep the men on the attack after somebody who is gone, and nothing tried so far ends that)
diag_log text format ["AIC_TEST|PACE|INFO|then it came %1 m nearer in %2 s, %3 m to go; men still sent to attack, every second: %4", round (_d1 - _least), round (time - _t), round _least, _chasing select [0, 20]];

// (all its waypoints done, and then somebody shows up beside it: it fights)
for "_i" from (count (waypoints _g) - 1) to 0 step -1 do { deleteWaypoint [_g, _i]; };
sleep 7;
_g setCombatMode "YELLOW";
_c set ["knownEnemies", [createHashMapFromArray [["pos", (leader _g) getPos [60, 0]], ["lastSeen", time], ["type", "INF"], ["power", 4], ["group", grpNull]]]];
_t = time;
waitUntil { sleep 1; ((behaviour (leader _g)) isEqualTo "COMBAT" && { (combatMode _g) isEqualTo "RED" }) || { time - _t > 15 } };
[_id, (behaviour (leader _g)) isEqualTo "COMBAT" && { (combatMode _g) isEqualTo "RED" }, format ["no waypoint left (%1 of %2) and an enemy beside it: %3 %4 (%5 s)", currentWaypoint _g, count (waypoints _g), behaviour (leader _g), combatMode _g, round (time - _t)]] call AIC_T_check;
_c set ["knownEnemies", []];
// (the mission takes the squad: the script lets go of it)
_g setVariable ["AIC_exclude", true];
private _before = { "attackPace" in (str _x) } count diag_activeSQFScripts;
[_c] call AIC_fnc_registerGroups;
sleep 7;
private _after = { "attackPace" in (str _x) } count diag_activeSQFScripts;
[_id, _after == _before - 1, format ["taken by the mission: the script ends (scripts %1 -> %2)", _before, _after]] call AIC_T_check;
{ _x set ["task", "IDLE"]; } forEach _recs;
