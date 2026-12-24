// a badly wounded man with nobody near him (AIC_fnc_woundedSearch): a medic comes from a squad 260 m
// away, one man at a time; not with the setting off, an enemy near him, a place of the enemy on the way
// or that squad under fire. A squad in an assault sends nobody, one in its assembly area only to its own
// men; a helper goes on when his squad gets a new order for the place where it is, and turns round when
// it falls back
#include "\z\aic\addons\main\script_component.hpp"

private _id = "WOUNDSEARCH";
private _c = [west, [
    ["woundedCare", true], ["woundedPoint", false], ["jevEnabled", false], ["useHeadlessClients", false], ["useAir", false], ["useTransport", false], ["manageDynSim", false],
    ["useMorale", false]
]] call AIC_T_cmd;
private _at = [1100, 0] call AIC_T_at;
private _far = _at getPos [260, 0];
private _squad = [west, _far, 6] call AIC_T_squad;
private _medic = _squad createUnit ["B_medic_F", _far getPos [6, 90], [], 0, "NONE"];
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _rec = (_c get "groupData") get (hashValue _squad);
private _fnc_entry = { params ["_u"]; private _l = _c getOrDefault ["wounded", []]; private _i = _l findIf { (_x get "unit") isEqualTo _u }; if (_i < 0) then { createHashMap } else { _l select _i } };
private _fnc_state = { ([_this] call _fnc_entry) getOrDefault ["state", ""] };
private _fnc_down = {
    params ["_u", ["_to", []]];
    _u setVariable ["AIC_fate", [time, true]];
    private _r = [_u, "head", 1.5, objNull, "", -1, objNull, "", true, 0] call AIC_fnc_manHit;
    if (isNil "_r") then { _u setDamage 1 };
    sleep 2;
    if (_to isNotEqualTo []) then { _u setPosATL _to };
};
private _fnc_out = { (units _squad) select { _x getVariable ["AIC_helping", false] } };
private _fnc_long = { { ([_x] call _fnc_entry) set ["since", time - AIC_WOUND_FAR_AFTER - 5] } forEach _this };
private _fnc_until = {
    params ["_code", "_max"];
    private _t = time;
    waitUntil { sleep 3; [_c] call AIC_fnc_updateGroups; [_c] call AIC_fnc_woundedCycle; call _code || { time - _t > _max } };
    round (time - _t)
};
private _fnc_enemy = {
    _c set ["knownEnemies", if (_this isEqualTo []) then { [] } else { [createHashMapFromArray [["group", grpNull], ["pos", _this], ["power", 4], ["lastSeen", time], ["type", "INF"], ["err", 0]]] }];
    _c set ["threatGridTime", -1];
    _c set ["threatRev", (_c getOrDefault ["threatRev", 0]) + 1];
};

// --- two men of a squad that is gone ------------------------------------------------------------
private _lost = [west, _at, 2] call AIC_T_squad;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c] call AIC_fnc_woundedCycle;
private _two = units _lost;
{ [_x] call _fnc_down } forEach _two;
[_id, (_two findIf { !alive _x || { (_x call _fnc_state) isNotEqualTo "BLEED" } }) < 0 && { (leader _squad) distance2D _at > 200 }, format ["setup: two men lie %1 m from the next squad", round (_at distance2D leader _squad)]] call AIC_T_check;
_two call _fnc_long;
[_c] call AIC_fnc_woundedCycle;
[_id, (call _fnc_out) isEqualTo [], "setting off: nobody goes"] call AIC_T_check;
(_c get "settings") set ["woundedSearch", true];
(_at getPos [100, 180]) call _fnc_enemy;
[_c] call AIC_fnc_woundedCycle;
[_id, (call _fnc_out) isEqualTo [], "nor with an enemy known 100 m from them"] call AIC_T_check;
[] call _fnc_enemy;
_rec set ["lastHit", time - AIC_WOUND_CALM - 5];
[_c] call AIC_fnc_woundedCycle;
[_id, (call _fnc_out) isEqualTo [], "nor from a squad hit half a minute ago"] call AIC_T_check;
_rec set ["lastHit", -1e6];
{ ([_x] call _fnc_entry) set ["since", time - 10] } forEach _two;
[_c] call AIC_fnc_woundedCycle;
[_id, (call _fnc_out) isEqualTo [], "nor before they have lain there for a while"] call AIC_T_check;
_two call _fnc_long;
private _place = [_c, _at getPos [130, 0], "Between", 60, 1, "MARKER"] call AIC_fnc_addObjective;
_place set ["owner", east];
[_c] call AIC_fnc_woundedCycle;
[_id, (call _fnc_out) isEqualTo [], "nor through a place the enemy holds"] call AIC_T_check;
_place set ["owner", west];
[_c] call AIC_fnc_woundedCycle;
[_c] call AIC_fnc_woundedCycle;
sleep 0.5;
[_id, (call _fnc_out) isEqualTo [_medic] && { ({ (_x call _fnc_state) isEqualTo "TREAT" } count _two) == 1 }, format ["then the medic goes, and nobody else (%1)", (call _fnc_out) apply { typeOf _x }]] call AIC_T_check;
private _firstTrip = [_two param [_two findIf { (_x call _fnc_state) isEqualTo "TREAT" }, objNull]] call _fnc_entry;
sleep 5;
// (every new order sends all men back to their leader)
[_c, _squad, "DEFEND", _far, "", true] call AIC_fnc_issueOrder;
[_squad, false] call AIC_fnc_setMarch;
private _s = [{ ({ _x in units _squad } count _two) >= 1 }, 200] call _fnc_until;
[_id, ({ _x in units _squad } count _two) >= 1, format ["the squad is told to hold where it is: he goes on, and the first is on his feet after %1 s", _s]] call AIC_T_check;
[_id, (_firstTrip getOrDefault ["tripEnd", ""]) isEqualTo "reached him", format ["how his way ended is written down (%1)", _firstTrip getOrDefault ["tripEnd", "nothing"]]] call AIC_T_check;
_s = [{ ({ _x in units _squad } count _two) == 2 }, 240] call _fnc_until;
[_id, ({ _x in units _squad } count _two) == 2, format ["the second %1 s later", _s]] call AIC_T_check;
_s = [{ (_medic distance2D leader _squad) < 50 && { !(_medic getVariable ["AIC_helping", false]) } }, 150] call _fnc_until;
[_id, (_medic distance2D leader _squad) < 50 && { !(_medic getVariable ["AIC_postRun", false]) }, format ["the medic is back after %1 s (%2 m from the leader, still running %3)", _s, round (_medic distance2D leader _squad), _medic getVariable ["AIC_postRun", false]]] call AIC_T_check;

// --- a squad in an attack ------------------------------------------------------------------------------
deleteVehicle _medic;
// (nobody of the squad is nearer to the next ones than its leader)
{ _x setPosATL ((getPosATL leader _squad) getPos [6 + 3 * _forEachIndex, 0]) } forEach _two;
_rec set ["task", "ATTACK"];
_rec deleteAt "staged";
private _other = [west, _at getPos [300, 180], 1] call AIC_T_squad;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c] call AIC_fnc_woundedCycle;
private _o = leader _other;
[_o, (getPosATL leader _squad) getPos [220, 180]] call _fnc_down;
[_o] call _fnc_long;
[_c] call AIC_fnc_woundedCycle;
[_id, (_o call _fnc_state) isEqualTo "BLEED" && { (call _fnc_out) isEqualTo [] }, "a squad in an attack sends nobody to a man of another one"] call AIC_T_check;
deleteVehicle _o;
private _own = ((units _squad) - [leader _squad]) select 0;
[_own, (getPosATL leader _squad) getPos [220, 180]] call _fnc_down;
[_own] call _fnc_long;
// (a man who goes down counts as a hit on his squad, and that one sends nobody for a while)
_rec set ["lastHit", -1e6];
[_c] call AIC_fnc_woundedCycle;
[_id, (call _fnc_out) isEqualTo [], "nor to one of its own while the assault goes in"] call AIC_T_check;
_rec set ["staged", true];
[_c] call AIC_fnc_woundedCycle;
sleep 0.5;
private _h = (call _fnc_out) param [0, objNull];
[_id, !isNull _h && { (_own call _fnc_state) isEqualTo "TREAT" }, "but it does from its assembly area"] call AIC_T_check;
sleep 10;
_rec set ["task", "RETREAT"];
sleep 4;
[_id, (_own call _fnc_state) isEqualTo "BLEED" && { alive _h } && { !(_h getVariable ["AIC_postRun", false]) }, format ["he turns round when his squad falls back (%1, he is %2 m from him)", _own call _fnc_state, round (_h distance2D _own)]] call AIC_T_check;
private _ended = ([_own] call _fnc_entry) getOrDefault ["tripEnd", "nothing"];
[_id, _ended isEqualTo "called back", format ["and that is written down (%1)", _ended]] call AIC_T_check;
_rec set ["task", "ATTACK"];
([_own] call _fnc_entry) deleteAt "searchAt";
([_own] call _fnc_entry) deleteAt "tryAt";
_s = [{ (_own call _fnc_state) isEqualTo "STABLE" }, 200] call _fnc_until;
[_id, (_own call _fnc_state) isEqualTo "STABLE" && { alive _own }, format ["the next one bandages him, after %1 s", _s]] call AIC_T_check;

// --- a squad in one group with its tank (a group of type ARMOR) ------------------------------------------------
(["B_MBT_01_cannon_F", [-1200, 0] call AIC_T_at] call AIC_T_veh) params ["", "_both"];
for "_i" from 1 to 6 do { _both createUnit ["B_Soldier_F", [-1200 + 3 * _i, 20] call AIC_T_at, [], 0, "NONE"] };
private _doc = _both createUnit ["B_medic_F", [-1200, 20] call AIC_T_at, [], 0, "NONE"];
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c] call AIC_fnc_woundedCycle;
private _rb = (_c get "groupData") getOrDefault [hashValue _both, createHashMap];
private _foot = (units _both) select { isNull objectParent _x && { _x isNotEqualTo _doc } };
[_id, (_rb getOrDefault ["type", ""]) isEqualTo "ARMOR" && { count _foot == 6 }, format ["setup: a tank with a squad in its group (%1, %2 men on foot and the medic)", _rb getOrDefault ["type", ""], count _foot]] call AIC_T_check;
{
    _x params ["_man", "_m"];
    [_man, (getPosATL _doc) getPos [_m, 0]] call _fnc_down;
    [_man] call _fnc_long;
    private _was = _man call _fnc_state;
    _rb set ["lastHit", -1e6];
    [_c] call AIC_fnc_woundedCycle;
    sleep 0.5;
    [_id, _was isEqualTo "BLEED" && { (_man call _fnc_state) isEqualTo "TREAT" } && { _doc getVariable ["AIC_helping", false] }, format ["its medic goes to a man %1 m away (%2, then %3)", _m, _was, _man call _fnc_state]] call AIC_T_check;
    // (that is enough: nobody waits until he is on his feet)
    _man setDamage 1;
    private _t0 = time;
    waitUntil { sleep 0.5; !(_doc getVariable ["AIC_helping", false]) || { time - _t0 > 15 } };
} forEach [[_foot select 0, 15], [_foot select 1, 150]];
