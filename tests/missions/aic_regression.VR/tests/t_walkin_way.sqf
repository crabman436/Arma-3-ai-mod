// a place thought empty behind places the enemy holds ("carefulWalkIns"): no squad goes there
// alone when no way on foot leads round them (AIC_fnc_footWay), one already on its way comes back,
// and nobody follows a squad that broke or died on the way (AIC_fnc_walkInLost). Of two places thought
// empty, one behind the other, the nearer one is walked into first
#include "\z\aic\addons\main\script_component.hpp"

private _id = "WALKINWAY";
private _c = [west, [
    ["manageGarrisons", true], ["garrisonPerPriority", 1], ["useAir", false], ["useAirlift", false], ["useParadrop", false], ["useQRF", false],
    ["useMorale", true], ["useRecon", false], ["jevEnabled", false], ["aggression", 1], ["orderDelay", 0], ["useHeadlessClients", false],
    ["useArtillery", false], ["blockAssaults", false], ["nightAssaults", false], ["useTransport", false], ["operations", false], ["carefulWalkIns", true], ["walkRound", true]
]] call AIC_T_cmd;
private _set = _c get "settings";
private _fnc_obj = {
    params ["_name", "_at", "_radius", "_prio", "_owner"];
    private _o = [_c, _at call AIC_T_at, _name, _radius, _prio, "MARKER"] call AIC_fnc_addObjective;
    _o set ["owner", _owner];
    _o set ["urban", false];
    _o
};
private _base = ["WwBase", [-2500, 0], 300, 1, west] call _fnc_obj;
_base set ["isBase", true];
private _basePos = _base get "pos";
private _village = ["WwVillage", [1500, 0], 200, 1, sideUnknown] call _fnc_obj;
private _vid = _village get "id";
private _vPos = _village get "pos";
// (so the empty village is not the only aim: that one gets the main force)
private _town = ["WwTown", [1500, 3500], 300, 3, east] call _fnc_obj;
{ _town set _x } forEach [["ownerTime", time], ["reconTime", time], ["reconContacts", 0], ["estPower", 5]];

private _squads = [];
for "_i" from 0 to 11 do { _squads pushBack ([west, _basePos vectorAdd [(_i % 6) * 40 - 100, floor (_i / 6) * 40 - 80, 0], 8] call AIC_T_squad) };
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c, true] call AIC_fnc_garrisonCycle;
private _gd = _c get "groupData";
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
private _fnc_home = {
    {
        private _r = _x call _fnc_rec;
        { _r deleteAt _x } forEach ["consolidateUntil", "opReserve", "walkIn"];
        { _r set _x } forEach [["task", "DEFEND"], ["objective", _base get "id"], ["taskPos", _basePos], ["home", _base get "id"], ["taskTime", time - 1000], ["staged", false]];
    } forEach (_squads select { ({ alive _x } count units _x) > 0 });
};
// who is to go to the village
private _fnc_sent = {
    _c set ["stance", "OFFENSIVE"];
    [_c] call AIC_fnc_scoreObjectives;
    (([_c] call AIC_fnc_allocateForces) select { (_x get "task") == "ATTACK" && { (_x get "objective") == _vid } }) apply { _x get "group" }
};
private _fnc_way = { params ["_from"]; ([_c, _from, _vPos, _vid] call AIC_fnc_footWay) select 0 };
call _fnc_home;

private _sent = call _fnc_sent;
[_id, count _sent == 1 && { (_village getOrDefault ["walkIn", false]) isEqualTo true }, format ["nothing in the way: the empty village gets one squad (%1)", count _sent]] call AIC_T_check;

// --- another place thought empty on the way there --------------------------------------------------
private _nearer = ["WwNearer", [-300, 200], 200, 1, sideUnknown] call _fnc_obj;
private _fnc_both = { // -> squads that are to go to the nearer one, to the village behind it
    call _fnc_home;
    private _v = count (call _fnc_sent);
    [{ (_x get "task") == "ATTACK" && { (_x get "objective") == (_nearer get "id") } } count (_c getOrDefault ["plan", []]), _v]
};
private _both = call _fnc_both;
[_id, _both isEqualTo [1, 0], format ["nobody has looked at the nearer place yet: a squad goes there, none past it (%1)", _both]] call AIC_T_check;
_set set ["carefulWalkIns", false];
_both = call _fnc_both;
_set set ["carefulWalkIns", true];
[_id, _both isEqualTo [1, 1], format ["setting off: a squad to each (%1)", _both]] call AIC_T_check;
_nearer set ["ownerTime", time];
_both = call _fnc_both;
[_id, _both isEqualTo [1, 1], format ["somebody has looked, there is nobody: a squad to each (%1)", _both]] call AIC_T_check;
_nearer deleteAt "ownerTime";
_nearer set ["unseenSince", time - AIC_EST_HALF_LIFE - 1];
_both = call _fnc_both;
[_id, _both isEqualTo [1, 1], format ["a quarter of an hour later nobody has come near it: the village waits no longer (%1)", _both]] call AIC_T_check;
_nearer deleteAt "unseenSince";
_nearer set ["pos", [-300, 1200] call AIC_T_at];
_both = call _fnc_both;
[_id, _both isEqualTo [1, 1], format ["it lies well beside the way: a squad to each (%1)", _both]] call AIC_T_check;
{ (_x select 0) set ["pos", (_x select 1) call AIC_T_at]; (_x select 0) deleteAt "unseenSince" } forEach [[_nearer, [1500, 300]], [_village, [1500, -300]]];
_both = call _fnc_both;
[_id, (_both select 0) + (_both select 1) >= 1, format ["two places side by side do not wait for each other (%1)", _both]] call AIC_T_check;
_village set ["pos", +_vPos];
_nearer set ["failedUntil", time + 9999];
call _fnc_home;

// --- five places in a row across the way, all held; nobody is to attack them here ------------------
private _wall = [-2000, -1000, 0, 1000, 2000] apply { [format ["WwWall%1", _x], [-500, _x], 300, 1, east] call _fnc_obj };
private _fnc_hold = { params ["_owner", "_places"]; { _x set ["owner", _owner]; _x set ["ownerTime", time]; _x set ["failedUntil", time + 9999] } forEach _places };
[east, _wall] call _fnc_hold;
call _fnc_home;
private _way = [_basePos] call _fnc_way;
[_id, _way isEqualTo "NONE", format ["setup: no way round the row (%1)", _way]] call AIC_T_check;
_sent = call _fnc_sent;
[_id, _sent isEqualTo [], format ["the village lies behind them: no squad goes there alone (%1)", count _sent]] call AIC_T_check;

_set set ["carefulWalkIns", false];
_sent = call _fnc_sent;
[_id, count _sent == 1, format ["setting off: one squad goes (%1)", count _sent]] call AIC_T_check;
_set set ["carefulWalkIns", true];

// a gap in it: there is a way
[sideUnknown, _wall select [3, 2]] call _fnc_hold;
call _fnc_home;
_way = [_basePos] call _fnc_way;
_sent = call _fnc_sent;
[_id, _way isEqualTo "ROUND" && { count _sent == 1 }, format ["a gap in the row: one squad goes (way %1, %2 sent)", _way, count _sent]] call AIC_T_check;
// (where one on its way found no way past these very places nobody is sent for a while, or he goes to and fro)
private _now4 = ([_c, AIC_FOOT_OFF] call AIC_fnc_enemyPlaces) apply { _x select 0 };
private _tries = [[time, _now4], [time - AIC_EST_HALF_LIFE - 1, _now4], [time, _now4 select [1]]] apply {
    _village set ["walkShut", _x];
    count (call _fnc_sent)
};
_village deleteAt "walkShut";
[_id, _tries isEqualTo [0, 1, 1], format ["one found no way there just now: nobody goes round; later, or with other places held, one does (%1)", _tries]] call AIC_T_check;
_set set ["walkRound", false];
_sent = call _fnc_sent;
[_id, _sent isEqualTo [], format ["squads do not walk round (setting off): no squad goes (%1)", count _sent]] call AIC_T_check;
_set set ["walkRound", true];

// --- a squad on its way when the gap closes ----------------------------------------------------------
private _first = _squads select 0;
[_first, [-2000, 0] call AIC_T_at] call AIC_T_put;
[_c, _first, "ATTACK", _vPos, _vid] call AIC_fnc_issueOrder;
_sent = call _fnc_sent;
[_id, _sent isEqualTo [_first], format ["the squad on its way keeps the order (%1 sent)", count _sent]] call AIC_T_check;
[east, _wall] call _fnc_hold;
_sent = call _fnc_sent;
// (home, or to the attack on the town, which takes every squad that is free: what counts is that it gets
// another order, without one it would walk on)
private _next = ((_c getOrDefault ["plan", []]) select { (_x get "group") isEqualTo _first }) apply { [_x get "task", _x get "objective"] };
[_id, _sent isEqualTo [] && { count _next == 1 } && { ((_next select 0) select 1) in [_base get "id", _town get "id"] },
    format ["the gap closes: it does not walk on to the village (%1 sent, its next order %2)", count _sent, _next]] call AIC_T_check;
[_id, count ((_village getOrDefault ["walkShut", [0, []]]) select 1) >= 5, "the commander remembers that it found no way past these places"] call AIC_T_check;
// one that walks round these very places keeps its way, also where a new answer would be none
private _list = ([_c, AIC_FOOT_OFF] call AIC_fnc_enemyPlaces) apply { _x select 0 };
(_first call _fnc_rec) set ["walkRound", [_first getVariable ["AIC_orderToken", 0], _list, [-500, 690] call AIC_T_at, _vPos select [0, 2], _list]];
_way = [getPosATL leader _first] call _fnc_way;
_sent = call _fnc_sent;
private _more = ["WwMore", [-500, 3000], 300, 1, east] call _fnc_obj;
[east, [_more]] call _fnc_hold;
private _then = call _fnc_sent;
[_id, _way isEqualTo "NONE" && { count _list >= 5 } && { _sent isEqualTo [_first] } && { _then isEqualTo [] }, format ["on a way round that was found it goes on although there is none from here (%1 sent, %2 places), with one more place held it comes back (%3 sent)", count _sent, count _list, count _then]] call AIC_T_check;
[sideUnknown, [_more]] call _fnc_hold;
(_first call _fnc_rec) deleteAt "walkRound";
// past them already: it goes on
[_first, [500, 0] call AIC_T_at] call AIC_T_put;
_sent = call _fnc_sent;
[_id, _sent isEqualTo [_first], format ["past the row it goes on (%1 sent)", count _sent]] call AIC_T_check;
// (nor does the memory of the others keep one at home that has nothing in its way. The town comes
// after the village this time, or it takes the squad: it stands nearest to it)
call _fnc_home;
_town set ["priority", 0.1];
_village set ["walkShut", [time, ([_c, AIC_FOOT_OFF] call AIC_fnc_enemyPlaces) apply { _x select 0 }]];
_way = [getPosATL leader _first] call _fnc_way;
_sent = call _fnc_sent;
_village deleteAt "walkShut";
_town set ["priority", 3];
[_id, _way isEqualTo "DIRECT" && { _sent isEqualTo [_first] }, format ["one found no way just now, but a squad on this side of the row has a clear one (%1): it goes (%2 sent)", _way, count _sent]] call AIC_T_check;

// --- lost on the way ---------------------------------------------------------------------------------
[sideUnknown, _wall] call _fnc_hold;
{ deleteVehicle _x } forEach units _first;
sleep 1;
[_c] call AIC_fnc_registerGroups;
{ _village deleteAt _x } forEach ["walkInLost"];
call _fnc_home;
_sent = call _fnc_sent;
[_id, count _sent == 1, format ["setup: the way is free again, one squad goes (%1)", count _sent]] call AIC_T_check;

// broken: five of eight fall
private _second = _squads select 1;
[_second, [-1500, 0] call AIC_T_at] call AIC_T_put;
[_c, _second, "ATTACK", _vPos, _vid] call AIC_fnc_issueOrder;
[_c] call AIC_fnc_updateGroups;
{ if (_forEachIndex > 2) then { _x setDamage 1 } } forEach units _second;
sleep 2;
[_c] call AIC_fnc_updateGroups;
private _r2 = _second call _fnc_rec;
[_id, (_r2 getOrDefault ["brokenUntil", -1]) > time, format ["setup: the squad broke (morale %1)", _r2 getOrDefault ["morale", -1]]] call AIC_T_check;
_sent = (call _fnc_sent) - [_second];
[_id, "walkInLost" in _village && { count _sent != 1 }, format ["its squad broke on the way: no other one follows alone (%1 sent)", count _sent]] call AIC_T_check;

// a scout has looked since and saw nobody
sleep 1;
{ _village set _x } forEach [["reconTime", time], ["reconContacts", 0]];
call _fnc_home;
_sent = call _fnc_sent;
[_id, count _sent == 1, format ["a scout saw nobody there: one squad goes again (%1)", count _sent]] call AIC_T_check;

// nobody left of it
private _third = _squads select 2;
_village deleteAt "walkInLost";
[_third, [-1500, 0] call AIC_T_at] call AIC_T_put;
[_c, _third, "ATTACK", _vPos, _vid] call AIC_fnc_issueOrder;
{ _x setDamage 1 } forEach units _third;
sleep 3;
[_c] call AIC_fnc_registerGroups;
[_id, "walkInLost" in _village, "nobody is left of a squad on its way there: noted"] call AIC_T_check;
