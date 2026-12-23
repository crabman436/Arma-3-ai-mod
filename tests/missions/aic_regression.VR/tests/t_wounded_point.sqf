// the collecting point for the wounded (setting "woundedPoint", AIC_fnc_woundedPoint,
// AIC_fnc_woundedCycle, AIC_fnc_treatMan): three wounded men of two squads in an attack are carried to
// one place behind the assembly area and fetched in one trip, which goes on to a fourth near by
#include "\z\aic\addons\main\script_component.hpp"

private _id = "POINT";
private _c = [west, [
    ["woundedCare", true], ["woundedPoint", true], ["limitedSupplies", true], ["jevEnabled", false], ["useHeadlessClients", false], ["useAir", false], ["useTransport", false]
]] call AIC_T_cmd;
private _at = { params ["_x", "_y"]; [1500 + _x, 1000 + _y] call AIC_T_at };
private _target = [500, 0] call _at;
private _stage = [-20, 0] call _at;
private _squads = [-25, 25] apply { [west, [0, _x] call _at, 6] call AIC_T_squad };
(["B_Truck_01_transport_F", [-650, 0] call _at] call AIC_T_veh) params ["_truck", "_tg"];
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _gd = _c get "groupData";
private _tRec = _gd getOrDefault [hashValue _tg, createHashMap];
_c set ["assaults", createHashMapFromArray [["TOWN", createHashMapFromArray [["id", "TOWN"], ["pos", _target], ["stage", _stage], ["state", "GO"]]]]];
private _fnc_enemy = {
    _c set ["knownEnemies", _this apply { createHashMapFromArray [["group", grpNull], ["pos", _x], ["power", 4], ["lastSeen", time], ["type", "INF"], ["err", 0]] }];
    _c set ["threatGridTime", -1];
    _c set ["threatRev", (_c getOrDefault ["threatRev", 0]) + 1];
};
[[460, 0] call _at] call _fnc_enemy;
private _fnc_entry = { params ["_u"]; private _l = _c getOrDefault ["wounded", []]; private _i = _l findIf { (_x get "unit") isEqualTo _u }; if (_i < 0) then { createHashMap } else { _l select _i } };
private _fnc_hit = {
    params ["_u"];
    _u setVariable ["AIC_fate", [time, true]];
    [_u, "head", 1.5, objNull, "", -1, objNull, "", true, 0] call AIC_fnc_manHit;
};
private _bearers = 0;
private _trips = 0;
private _was = "";
private _fnc_until = {
    params ["_code", "_max"];
    private _t = time;
    waitUntil {
        sleep 3;
        [_c] call AIC_fnc_updateGroups;
        [_c] call AIC_fnc_woundedCycle;
        { private _g = _x; _bearers = _bearers max ({ _x getVariable ["AIC_bearer", false] } count units _g); } forEach _squads;
        private _now = (_tRec getOrDefault ["errand", createHashMap]) getOrDefault ["kind", ""];
        if (_now isNotEqualTo _was) then { _was = _now; if (_now isEqualTo "EVAC") then { _trips = _trips + 1 } };
        call _code || { time - _t > _max }
    };
    round (time - _t)
};

// ---------------------------------------------------------------- carried there
private _men = [(units (_squads select 0)) select 1, (units (_squads select 0)) select 2, (units (_squads select 1)) select 1];
{ [_x] call _fnc_hit; } forEach _men;
sleep 2;
[_c] call AIC_fnc_woundedCycle;
private _points = _men apply { ([_x] call _fnc_entry) getOrDefault ["point", []] };
private _point = _points select 0;
[_id, _point isNotEqualTo [] && { (_points findIf { _x isNotEqualTo _point }) < 0 }, format ["the three have one collecting point (%1)", _points]] call AIC_T_check;
if (_point isEqualTo []) exitWith {};
[_id, (_point distance2D _target) > (_stage distance2D _target) + 50 && { (_point distance2D _stage) < 200 }, format ["it lies %1 m behind the assembly area", round (_point distance2D _stage)]] call AIC_T_check;
private _from = _men apply { round (_x distance2D _point) };
private _there = { (_men findIf { !alive _x || { (_x distance2D _point) > 25 } || { !isNull attachedTo _x } }) < 0 };
private _s = [_there, 270] call _fnc_until;
[_id, call _there, format ["all three are carried there after %1 s (%2 m, now %3 m)", _s, _from, _men apply { round (_x distance2D _point) }]] call AIC_T_check;
[_id, _bearers == 1, format ["one bearer a squad at a time (%1)", _bearers]] call AIC_T_check;

// ---------------------------------------------------------------- fetched in one trip
_s = [{ _was isEqualTo "EVAC" }, 30] call _fnc_until;
[_id, _was isEqualTo "EVAC" && { ((_tRec get "errand") get "pos") distance2D _point < 5 }, "then the truck sets out for the point"] call AIC_T_check;
// (a fourth man lies apart, nobody near him)
private _lone = (units (_squads select 1)) select 2;
[_lone] call _fnc_hit;
sleep 2;
private _e = [_lone] call _fnc_entry;
_lone setPosATL (_point getPos [330, 180]);
{ _e set _x; } forEach [["state", "STABLE"], ["since", time], ["point", []], ["pointAt", time + 300]];
_s = [{ (_men findIf { (objectParent _x) isNotEqualTo _truck }) < 0 }, 150] call _fnc_until;
[_id, (_men findIf { (objectParent _x) isNotEqualTo _truck }) < 0 && { _trips == 1 }, format ["all three are aboard after %1 s, in one trip", _s]] call AIC_T_check;
_s = [{ (objectParent _lone) isEqualTo _truck }, 120] call _fnc_until;
[_id, (objectParent _lone) isEqualTo _truck && { _trips == 1 }, format ["it goes on to the fourth, aboard after %1 s more", _s]] call AIC_T_check;
[_id, (_tRec getOrDefault ["task", ""]) isEqualTo "RTB", format ["and home with them (%1)", _tRec getOrDefault ["task", ""]]] call AIC_T_check;

// ---------------------------------------------------------------- the enemy comes while a man is carried there, and switched off
private _last = (units (_squads select 1)) select 3;
[_last] call _fnc_hit;
sleep 2;
// (his squad has too few men left for it, the other one has four)
private _carried = { (_squads findIf { ((units _x) findIf { _x getVariable ["AIC_bearer", false] }) >= 0 }) >= 0 };
[_carried, 120] call _fnc_until;
[_id, call _carried && { (([_last] call _fnc_entry) getOrDefault ["point", []]) isEqualTo _point }, "another man is carried to the same point"] call AIC_T_check;
[[460, 0] call _at, _point getPos [300, 0]] call _fnc_enemy;
_s = [{ (([_last] call _fnc_entry) getOrDefault ["point", []]) isNotEqualTo _point }, 75] call _fnc_until;
[_id, alive _last && { (([_last] call _fnc_entry) getOrDefault ["point", []]) isNotEqualTo _point }, format ["the bearer does not go on to a point with the enemy near (after %1 s, %2 m short of it)", _s, round (_last distance2D _point)]] call AIC_T_check;
[_c] call AIC_fnc_woundedCycle;
[_id, ((_c get "woundedPoints") findIf { (_x get "pos") isEqualTo _point }) < 0 && { (([_last] call _fnc_entry) getOrDefault ["point", []]) isNotEqualTo _point }, "with the enemy near it the point is given up"] call AIC_T_check;
(_c get "settings") set ["woundedPoint", false];
[_c] call AIC_fnc_woundedCycle;
[_id, (_c get "woundedPoints") isEqualTo [] && { !("point" in ([_last] call _fnc_entry)) || { (([_last] call _fnc_entry) get "state") isEqualTo "TREAT" } }, "with the setting off there is none"] call AIC_T_check;
