// enemy power estimate and the retreat at a lost HQ: one enemy group near
// several hostile villages counts once (AIC_fnc_effectiveEnemyPower), the
// trend told to Jev does not follow own losses (AIC_fnc_jevState), and with
// the HQ lost and nothing else held damaged groups there hold where they are
// (AIC_fnc_allocateRetreats)
#include "\z\aic\addons\main\script_component.hpp"

private _id = "ENEMY_POWER";
private _settings = [
    ["aggression", 0.5], ["garrisonPerPriority", 8], ["objectiveRadius", 200],
    ["useRecon", false], ["jevEnabled", false], ["useMorale", false]
];

// ---------------------------------------------------------------- one group, three villages
// (no units on the map: the villages keep their owner, the contacts are set by hand)
private _c = [west, _settings] call AIC_T_cmd;
private _villages = [[-800, 1000], [0, 1000], [800, 1000]] apply {
    private _o = [_c, _x call AIC_T_at, format ["Village %1", _x select 0], 300, 1, "MARKER"] call AIC_fnc_addObjective;
    _o set ["owner", east];
    _o set ["ownerTime", time];
    _o
};
private _fnc_contact = {
    params ["_dx", "_dy", "_power"];
    createHashMapFromArray [
        ["group", grpNull], ["pos", [_dx, _dy] call AIC_T_at], ["err", 0], ["type", "INF"], ["power", _power], ["lastSeen", time]
    ]
};
private _fnc_ests = { _villages apply { _x getOrDefault ["estPower", 0] } };
_c set ["ownPower", 50];
_c set ["enemyPower", 24];

// it was seen at the western village, now it stands at the eastern one
_c set ["knownEnemies", [[-1500, 1000, 24] call _fnc_contact]];
[_c] call AIC_fnc_updateObjectives;
_c set ["knownEnemies", [[1500, 1000, 24] call _fnc_contact]];
[_c] call AIC_fnc_updateObjectives;
private _ests = call _fnc_ests;
[_id, (_ests select 0) > 23 && { (_ests select 1) == 0 } && { (_ests select 2) == 24 },
    format ["setup: the group that moved left an old estimate behind (%1)", _ests]] call AIC_T_check;
private _eff = [_c] call AIC_fnc_effectiveEnemyPower;
[_id, abs ((_eff select 0) - 24) < 0.1, format ["a group that moved to the next village counts once (est %1, want 24)", _eff select 0]] call AIC_T_check;

// it stands in the middle, within range of all three
_c set ["knownEnemies", [[0, 1000, 24] call _fnc_contact]];
[_c] call AIC_fnc_updateObjectives;
_ests = call _fnc_ests;
[_id, _ests isEqualTo [24, 24, 24], format ["setup: every village has the group in its estimate (%1)", _ests]] call AIC_T_check;
_eff = [_c] call AIC_fnc_effectiveEnemyPower;
[_id, abs ((_eff select 0) - 24) < 0.1 && { (_eff select 1) > 2 },
    format ["one group near three villages counts once (est %1, want 24; ratio %2)", _eff select 0, _eff select 1]] call AIC_T_check;
_c set ["stance", "BALANCED"];
private _stance = [_c] call AIC_fnc_determineStance;
[_id, _stance isEqualTo "OFFENSIVE", format ["twice the enemy's power is no reason to defend (stance %1)", _stance]] call AIC_T_check;

// a village out of reach of the others has a garrison of its own: added
private _far = [_c, [0, -2000] call AIC_T_at, "Far village", 300, 1, "MARKER"] call AIC_fnc_addObjective;
_far set ["owner", east];
_far set ["ownerTime", time];
_far set ["estPower", 10];
_eff = [_c] call AIC_fnc_effectiveEnemyPower;
[_id, abs ((_eff select 0) - 34) < 0.1, format ["the estimate of a separate place still adds up (est %1, want 34)", _eff select 0]] call AIC_T_check;

// ---------------------------------------------------------------- the trend told to Jev
// nobody has looked at the villages for long: the assumed garrisons (4 x 12)
// are capped at a share of own power
{
    _x set ["estPower", 0];
    _x set ["priority", 3];
    _x set ["ownerTime", -1e6];
    _x set ["reconTime", -1e6];
} forEach (_villages + [_far]);
_c set ["knownEnemies", []];
// [state, trend] with these powers, 30 s after the last snapshot
private _fnc_trend = {
    params ["_own", "_enemy"];
    private _snap = _c getOrDefault ["lastEnemyPow", []];
    if (count _snap >= 2) then { _snap set [1, diag_tickTime - 30]; };
    _c set ["ownPower", _own];
    _c set ["enemyPower", _enemy];
    private _s = [_c] call AIC_fnc_jevState;
    [_s getOrDefault ["enemy_est", -1], _s getOrDefault ["opp_trend", ""]]
};
private _t0 = [40, 10] call _fnc_trend;
private _t1 = [30, 10] call _fnc_trend;
private _t2 = [50, 10] call _fnc_trend;
private _t3 = [50, 20] call _fnc_trend;
private _t4 = [50, 5] call _fnc_trend;
[_id, (_t0 select 1) isEqualTo "unknown" && { (_t0 select 0) == 34 } && { (_t1 select 0) < 28 } && { (_t2 select 0) > 40 },
    format ["setup: the assumed garrisons follow own power (est %1, %2, %3), no trend at first (%4)", _t0 select 0, _t1 select 0, _t2 select 0, _t0 select 1]] call AIC_T_check;
[_id, (_t1 select 1) isEqualTo "steady", format ["own losses are no shrinking enemy (trend %1)", _t1 select 1]] call AIC_T_check;
[_id, (_t2 select 1) isEqualTo "steady", format ["own reinforcements are no growing enemy (trend %1)", _t2 select 1]] call AIC_T_check;
[_id, (_t3 select 1) isEqualTo "growing" && { (_t4 select 1) isEqualTo "shrinking" },
    format ["known enemies coming and going are the trend (%1, %2)", _t3 select 1, _t4 select 1]] call AIC_T_check;

// ---------------------------------------------------------------- the HQ lost, nothing else held
[west] call AIC_fnc_removeCommander;
_c = [west, _settings] call AIC_T_cmd;
private _hq = +(_c get "hq");
private _hqObj = [_c, AIC_BASE_ID] call AIC_fnc_getObjective;
private _e = [east, _hq, 6] call AIC_T_squad;
{ _x allowDamage false; } forEach units _e;
sleep 0.5;
[_c] call AIC_fnc_updateObjectives;
// (the captors go again, so nobody shoots during the checks; a base keeps its owner)
{ deleteVehicle _x; } forEach units _e;
sleep 1;

private _g = [west, _hq getPos [220, 0], 4] call AIC_T_squad;
private _gFar = [west, _hq getPos [1000, 180], 4] call AIC_T_squad;
{ _x allowDamage false; _x disableAI "MOVE"; } forEach (units _g + units _gFar);
(leader _g) setPosATL (_hq getPos [220, 0]);
private _hv = ["B_Heli_Light_01_F", _hq getPos [300, 90]] call AIC_T_veh;
_hv params ["_heli", "_hg"];
_heli allowDamage false;
_heli setFuel 0;
_heli engineOn false;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c] call AIC_fnc_updateObjectives;
_c set ["knownEnemies", []];
_c set ["threats", []];
private _gd = _c get "groupData";
private _recs = [_g, _gFar, _hg] apply { _gd getOrDefault [hashValue _x, createHashMap] };
// (damaged groups: the plan reads the record)
{ _x set ["strength", 0.2]; } forEach _recs;
private _dG = (leader _g) distance2D _hq;
private _dH = _heli distance2D _hq;
[_id, (_hqObj getOrDefault ["owner", sideUnknown]) isEqualTo east && { ((_c get "hq") distance2D _hq) < 1 }
    && { ((_c get "objectives") findIf { (_x getOrDefault ["owner", sideUnknown]) isEqualTo west }) < 0 },
    format ["setup: BASE_HQ is lost (%1), nothing else is held, the hq stays", _hqObj getOrDefault ["owner", sideUnknown]]] call AIC_T_check;
[_id, (_recs apply { _x getOrDefault ["type", ""] }) isEqualTo ["INF", "INF", "HELI"] && { _dG > 200 } && { _dG < AIC_NEAR_HQ_GROUND } && { _dH < AIC_NEAR_HQ_HELI },
    format ["setup: damaged squad %1 m and helicopter %2 m from the lost HQ (%3)", round _dG, round _dH, _recs apply { _x getOrDefault ["type", ""] }]] call AIC_T_check;

private _fnc_entry = {
    params ["_plan", "_grp"];
    private _i = _plan findIf { (_x get "group") isEqualTo _grp };
    if (_i < 0) then { createHashMap } else { _plan select _i }
};
private _plan = [_c] call AIC_fnc_allocateForces;
private _p1 = [_plan, _g] call _fnc_entry;
private _pos1 = _p1 getOrDefault ["pos", [0, 0, 0]];
[_id, (_p1 getOrDefault ["task", ""]) isEqualTo "DEFEND" && { (_p1 getOrDefault ["objective", "?"]) isEqualTo "" } && { (_pos1 distance2D leader _g) < 20 },
    format ["a damaged squad at the lost HQ holds where it is (task '%1', %2 m from it)", _p1 getOrDefault ["task", ""], round (_pos1 distance2D leader _g)]] call AIC_T_check;
private _ph = [_plan, _hg] call _fnc_entry;
[_id, count _ph == 0, format ["a damaged helicopter down at the lost HQ stays down (task '%1')", _ph getOrDefault ["task", ""]]] call AIC_T_check;
private _pf = [_plan, _gFar] call _fnc_entry;
[_id, (_pf getOrDefault ["task", ""]) isEqualTo "RETREAT" && { ((_pf getOrDefault ["pos", [0, 0, 0]]) distance2D _hq) < 1 },
    format ["one far away still falls back (task '%1')", _pf getOrDefault ["task", ""]]] call AIC_T_check;

// the next cycles give it the same order, also when it took its position
// farther out (vehicles hold up to 150 m from the place they were given)
[_c, _g, _p1 getOrDefault ["task", "RETREAT"], _pos1, ""] call AIC_fnc_issueOrder;
{ _x setPosATL (_hq getPos [320, 0]); } forEach units _g;
sleep 0.5;
private _p2 = [[_c] call AIC_fnc_allocateForces, _g] call _fnc_entry;
private _again = [_c, _g, _p2 getOrDefault ["task", "RETREAT"], _p2 getOrDefault ["pos", _hq], _p2 getOrDefault ["objective", ""]] call AIC_fnc_issueOrder;
[_id, (_p2 getOrDefault ["task", ""]) isEqualTo "DEFEND" && { ((_p2 getOrDefault ["pos", [0, 0, 0]]) distance2D _pos1) < 1 } && { !_again },
    format ["the next cycle keeps the order (task '%1', new order given: %2)", _p2 getOrDefault ["task", ""], _again]] call AIC_T_check;
