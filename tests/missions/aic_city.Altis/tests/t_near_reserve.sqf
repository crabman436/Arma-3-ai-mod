// a reserve close behind the front (setting "nearReserve", AIC_fnc_nearReserve), with the towns of a battle in which
// Athira fell while 16 squads stood in a place 4.7 km away: 20 squads hold Athira, Lakka, Stavros and Neochori, the
// enemy a place north of Athira. Two of them wait behind it; they go in when it will not hold or has fallen, move
// when another place is in front, are the reserve of an operation once there is one, and go home when it is switched
// off. The reserve of an operation helps a place near the one it waits at. Nobody walks far here: who is chosen, where
// they are sent and what the planner does with them. Not tested: more than two squads, a reserve on trucks
#include "\z\aic\addons\main\script_component.hpp"
private _id = "NEARRESERVE";
private _c = [west, [["nearReserve", false], ["manageGarrisons", true], ["garrisonPerPriority", 8], ["useAir", false], ["useArtillery", false], ["useTransport", false], ["useQRF", false],
    ["dynamicSquads", false], ["cacheDistance", 0], ["manageDynSim", false], ["jevEnabled", false], ["useMorale", false], ["orderDelay", 0], ["useRecon", false],
    ["useHeadlessClients", false], ["fortifyObjectives", false], ["aggression", 0.5]]] call AIC_T_cmd;
private _set = _c get "settings";
private _fnc_place = {
    params ["_name", "_at", "_owner"];
    private _o = [_c, _at, _name, 200, 1, "MARKER"] call AIC_fnc_addObjective;
    { _o set _x } forEach [["owner", _owner], ["urban", false], ["estPower", 0], ["ownerTime", time]];
    _o
};
private _athira = ["NrAthira", [14039, 18730, 0], west] call _fnc_place;
private _lakka = ["NrLakka", [12282, 15732, 0], west] call _fnc_place;
private _stavros = ["NrStavros", [12950, 15041, 0], west] call _fnc_place;
private _neochori = ["NrNeochori", [12502, 14337, 0], west] call _fnc_place;
private _foe = ["NrFoe", [14700, 20900, 0], east] call _fnc_place;
private _towns = [_athira, _lakka, _stavros, _neochori];
private _fnc_squads = {
    params ["_o", "_n"];
    private _r = [];
    for "_i" from 1 to _n do {
        private _p = (_o get "pos") getPos [60, 360 * _i / _n];
        private _free = _p findEmptyPosition [0, 40, "B_Soldier_F"];
        _r pushBack ([west, if (_free isEqualTo []) then { _p } else { _free }, 6] call AIC_T_squad);
    };
    _r
};
private _ofAthira = [_athira, 4] call _fnc_squads;
private _behind = ([_lakka, 4] call _fnc_squads) + ([_stavros, 4] call _fnc_squads) + ([_neochori, 8] call _fnc_squads);
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c] call AIC_fnc_garrisonCycle; // (homes; everybody defends or patrols there)
private _gd = _c get "groupData";
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
private _all = _ofAthira + _behind;
private _fnc_marked = { _all select { ((_x call _fnc_rec) getOrDefault ["opReserve", false]) isEqualTo true } };
private _fnc_state = { _c getOrDefault ["nearReserve", createHashMap] };
private _fnc_cycle = { [_c] call AIC_fnc_garrisonStatus; [_c] call AIC_fnc_nearReserve };
private _fnc_job = { private _r = _this call _fnc_rec; [_r getOrDefault ["task", ""], _r getOrDefault ["objective", ""]] };
private _aid = _athira get "id";

// --- off -------------------------------------------------------------------------------------------------
private _n = call _fnc_cycle;
[_id, _n == 0 && { (call _fnc_marked) isEqualTo [] } && { count (call _fnc_state) == 0 }, "off: nobody is taken"] call AIC_T_check;

// --- who and where ---------------------------------------------------------------------------------------
_set set ["nearReserve", true];
call _fnc_cycle;
private _pos = (call _fnc_state) getOrDefault ["pos", []];
[_id, ((call _fnc_state) getOrDefault ["place", ""]) isEqualTo _aid && { count _pos >= 2 }, format ["Athira is the place in front (%1), they wait at %2", (call _fnc_state) getOrDefault ["place", ""], _pos]] call AIC_T_check;
if (count _pos < 2) exitWith {};
private _far = _pos distance2D (_athira get "pos");
[_id, _far >= AIC_NEAR_DIST - 200 && { _far <= AIC_NEAR_DIST + 200 } && { (_pos distance2D (_foe get "pos")) >= ((_athira get "pos") distance2D (_foe get "pos")) } && { !surfaceIsWater _pos },
    format ["that is %1 m from Athira, on the side away from the enemy", round _far]] call AIC_T_check;
[_id, (_pos nearRoads (AIC_NEAR_ROAD + 20)) isNotEqualTo [], format ["a road is near (%1)", count (_pos nearRoads (AIC_NEAR_ROAD + 20))]] call AIC_T_check;
private _two = call _fnc_marked;
[_id, count _two == 1 && { !((_two select 0) in _ofAthira) } && { ((_two select 0) call _fnc_job) isEqualTo ["DEFEND", ""] }, format ["one squad in the first cycle, not from Athira (%1)", _two apply { (_x call _fnc_rec) get "home" }]] call AIC_T_check;
call _fnc_cycle;
[_id, count (call _fnc_marked) == 1, "no second one in the same minute"] call AIC_T_check;
(call _fnc_state) set ["next", time - 1];
call _fnc_cycle;
(call _fnc_state) set ["next", time - 1];
call _fnc_cycle;
_two = call _fnc_marked;
[_id, count _two == 2, format ["20 squads: two and no more (%1)", count _two]] call AIC_T_check;
if (count _two != 2) exitWith {};
private _status = [_c] call AIC_fnc_garrisonStatus;
private _short = _towns select { ((_status getOrDefault [_x get "id", createHashMap]) getOrDefault ["surplus", -1]) < 0 };
[_id, _short isEqualTo [], format ["every place still has what it wants (short: %1)", _short apply { _x get "name" }]] call AIC_T_check;

// (they stand there from now on)
{ private _g = _x; { _x setPosATL (_pos getPos [10 + random 20, random 360]) } forEach units _g } forEach _two;
private _fnc_wait = { // both are back at their waiting place
    params ["_mark"];
    {
        private _r = _x call _fnc_rec;
        { _r set _x } forEach [["task", "DEFEND"], ["objective", ""], ["taskPos", +_pos], ["taskTime", time]];
        if (_mark) then { _r set ["opReserve", true] } else { _r deleteAt "opReserve" };
    } forEach _two;
    { _athira set _x } forEach [["owner", west], ["posture", ""], ["prevOwner", west]];
    _athira deleteAt "helpNeed";
    { (call _fnc_state) set _x } forEach [["place", _aid], ["pos", +_pos], ["at", ""], ["used", -1e6], ["next", time + 1000]];
};

// --- the planner leaves them alone, the mark comes back --------------------------------------------------
_c set ["stance", "BALANCED"];
[_c] call AIC_fnc_scoreObjectives;
private _plan = [_c] call AIC_fnc_allocateForces;
[_id, (_plan findIf { (_x get "group") in _two }) < 0, "the planner gives them no other order"] call AIC_T_check;
[false] call _fnc_wait;
call _fnc_cycle;
[_id, (_two - (call _fnc_marked)) isEqualTo [], "who waits there without the mark (an operation is over) gets it back"] call AIC_T_check;

// (one that was set idle on its way and is on patrol at home again, with the mark)
private _stray = (_two select 0) call _fnc_rec;
private _home = [_c, _stray get "home"] call AIC_fnc_getObjective;
{ _stray set _x } forEach [["task", "PATROL"], ["objective", _home get "id"], ["taskPos", +(_home get "pos")], ["opReserve", true]];
call _fnc_cycle;
[_id, (call _fnc_marked) isEqualTo [_two select 1], format ["one on patrol at home loses the mark, the other one keeps it (%1 have it)", count (call _fnc_marked)]] call AIC_T_check;
[true] call _fnc_wait;

// --- Athira is not given up while they stand behind it ---------------------------------------------------
[_c] call AIC_fnc_updateGroups;
private _fnc_power = { private _s = 0; { _s = _s + ((_x call _fnc_rec) getOrDefault ["power", 0]) } forEach _this; _s };
private _ratio = linearConversion [0, 1, 0.5, AIC_FRONT_GIVE_LOW, AIC_FRONT_GIVE_HIGH, true];
private _there = _ofAthira call _fnc_power;
private _more = _two call _fnc_power;
private _fnc_pressed = {
    _c set ["knownEnemies", [createHashMapFromArray [["pos", (_athira get "pos") getPos [300, 0]], ["seenPos", (_athira get "pos") getPos [300, 0]], ["known", []], ["type", "INF"], ["power", _ratio * (_there + 0.5 * _more)],
        ["count", 1], ["side", east], ["lastSeen", time], ["airborne", false], ["group", grpNull]]]];
    { (_x call _fnc_rec) set ["lastHit", time] } forEach _ofAthira;
    _athira set ["giveSince", time - AIC_FRONT_GIVE_TIME - 1];
    [_c] call AIC_fnc_frontPostures;
    _athira getOrDefault ["posture", ""]
};
private _posture = call _fnc_pressed;
[_id, _posture isEqualTo "HOLD", format ["the enemy there is too strong for %1 power, not for %2: it is held (%3)", round _there, round (_there + _more), _posture]] call AIC_T_check;

// --- it will not hold, or has fallen: all of them go in -----------------------------------------------------
_n = call _fnc_cycle;
[_id, _n == 2 && { (_two findIf { (_x call _fnc_job) isNotEqualTo ["REINFORCE", _aid] }) < 0 } && { (call _fnc_marked) isEqualTo [] }, format ["Athira will not hold: both go in, without the mark (%1)", _two apply { _x call _fnc_job }]] call AIC_T_check;
_athira set ["posture", ""];
_c set ["knownEnemies", []];
(call _fnc_state) set ["next", time - 1];
call _fnc_cycle;
[_id, (call _fnc_marked) isEqualTo [], "no new ones right after that"] call AIC_T_check;
[true] call _fnc_wait;
{ _athira set _x } forEach [["owner", east], ["prevOwner", west]];
_n = call _fnc_cycle;
[_id, _n == 2 && { (_two findIf { (_x call _fnc_job) isNotEqualTo ["REINFORCE", _aid] }) < 0 }, format ["Athira has fallen: both go there at once (%1)", _two apply { _x call _fnc_job }]] call AIC_T_check;

// --- another place in front ------------------------------------------------------------------------------------
[true] call _fnc_wait;
private _old = _foe get "pos";
_foe set ["pos", [10900, 16700, 0]]; // (1.7 km from Lakka)
call _fnc_cycle;
[_id, ((call _fnc_state) get "pos") isEqualTo _pos, "Lakka is nearer to him now: they do not move at once"] call AIC_T_check;
(call _fnc_state) set ["other", [_lakka get "id", time - AIC_NEAR_FRONT - 1]];
call _fnc_cycle;
private _to = (call _fnc_state) getOrDefault ["pos", []];
[_id, ((call _fnc_state) get "place") isEqualTo (_lakka get "id") && { count _to >= 2 } && { (_two findIf { (((_x call _fnc_rec) getOrDefault ["taskPos", [0, 0, 0]]) distance2D _to) > AIC_NEAR_SAME }) < 0 },
    format ["after five minutes they do, both of them (%1 m from Lakka, at '%2')", if (count _to < 2) then { -1 } else { round (_to distance2D (_lakka get "pos")) }, (call _fnc_state) getOrDefault ["at", ""]]] call AIC_T_check;
_foe set ["pos", _old];

// --- an operation has a reserve: theirs -----------------------------------------------------------------------------
[true] call _fnc_wait;
_c set ["operation", createHashMapFromArray [
    ["n", 1], ["main", _foe get "id"], ["supports", []], ["place", _lakka get "id"], ["start", time], ["men", createHashMap], ["lossShare", 0], ["reserveTo", ""], ["reserveWhy", ""]
]];
_n = call _fnc_cycle;
[_id, _n == 0 && { count (call _fnc_marked) == 2 }, "an operation has a reserve: these two are it, no others are taken"] call AIC_T_check;
// (it waits at Lakka; Stavros, 1 km from there, will not hold)
{ private _r = _x call _fnc_rec; { _r set _x } forEach [["task", "DEFEND"], ["objective", _lakka get "id"], ["taskPos", _lakka get "pos"]] } forEach _two;
_stavros set ["posture", "HOLD"];
_c set ["threats", [createHashMapFromArray [
    ["pos", (_stavros get "pos") getPos [300, 180]], ["power", 150], ["groundPower", 150], ["armorPower", 0], ["aaLevel", 0], ["hasArty", false], ["vel", [0, 0, 0]],
    ["newestSeen", time], ["minErr", 5], ["count", 3], ["contacts", []]
]]];
_c set ["threatGridTime", -1];
_c set ["threatRev", (_c getOrDefault ["threatRev", 0]) + 1];
private _fnc_helps = {
    params ["_on"];
    _set set ["nearReserve", _on];
    { (_x call _fnc_rec) set ["opReserve", true] } forEach _two;
    private _p = [_c] call AIC_fnc_allocateForces;
    { private _g = _x; (_p findIf { (_x get "group") isEqualTo _g && { (_x get "objective") isEqualTo (_stavros get "id") } }) >= 0 } count _two
};
// F44: against 150 the planner needs at least 90 infantry power (15 squads) just to try.
// The other garrisons cannot spare that many. Even with the setting on the reserve stays put.
private _tooStrong = [true] call _fnc_helps;
[_id, _tooStrong == 0 && { count (call _fnc_marked) == 2 }, "against 150 the defence is infeasible: both keep the reserve mark"] call AIC_T_check;

// Let only the reserve leave home. DEFEND asks for 1.2 times the threat and counts infantry
// at 1.2, so the defenders at Stavros need half the reserve to make up the difference.
private _guards = _all - _two;
{ _x setVariable ["AIC_hold", true] } forEach _guards;
private _locals = _guards select { ((_x call _fnc_rec) get "home") isEqualTo (_stavros get "id") };
private _pressure = (_locals call _fnc_power) + 0.5 * _more;
private _threat = (_c get "threats") select 0;
_threat set ["power", _pressure];
_threat set ["groundPower", _pressure];
_c set ["threatGridTime", -1];
_c set ["threatRev", (_c get "threatRev") + 1];
private _without = [false] call _fnc_helps;
private _with = [true] call _fnc_helps;
{ _x setVariable ["AIC_hold", nil] } forEach _guards;
[_id, _without == 0 && { _with > 0 } && { count (call _fnc_marked) == 2 - _with }, format ["the reserve at Lakka helps Stavros next to it (%1 of 2, off: %2), without the mark from then on", _with, _without]] call AIC_T_check;
_stavros set ["posture", ""];
_c set ["threats", []];
_c set ["threatRev", (_c get "threatRev") + 1];
_c set ["operation", createHashMap];

// --- switched off: home -------------------------------------------------------------------------------------------------
[true] call _fnc_wait;
_set set ["nearReserve", false];
call _fnc_cycle;
[_id, (call _fnc_marked) isEqualTo [] && { count (call _fnc_state) == 0 } && { (_two findIf { (_x call _fnc_job) isNotEqualTo ["DEFEND", (_x call _fnc_rec) get "home"] }) < 0 },
    format ["switched off: both go home (%1)", _two apply { _x call _fnc_job }]] call AIC_T_check;

// (last, because the squads of Athira leave) the same enemy, nobody behind it: it is given up
_posture = call _fnc_pressed;
[_id, _posture isEqualTo "GIVE", format ["without them the same enemy is too strong for Athira: it is given up (%1)", _posture]] call AIC_T_check;
