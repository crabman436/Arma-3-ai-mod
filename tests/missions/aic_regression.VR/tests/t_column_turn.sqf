// who waits for whom in a column (AIC_fnc_columnWatch): an assault that has its hour does not wait for
// a truck that still loads, and no further columns are made for it; a vehicle that waited behind another
// one drives on when that one leaves the column; one that stands in front of another does not wait for it
#include "\z\aic\addons\main\script_component.hpp"

private _id = "COLTURN";
private _c = [west, [["orderOfMarch", true], ["useHeadlessClients", false], ["useAir", false], ["jevEnabled", false], ["cacheDistance", 0], ["manageDynSim", false]]] call AIC_T_cmd;
private _place = [2500, 0] call AIC_T_at;
private _obj = [_c, _place, "CtTarget", 200, 1, "MARKER"] call AIC_fnc_addObjective;
_obj set ["owner", east];
private _oid = _obj get "id";
private _assaults = _c getOrDefault ["assaults", createHashMap, true];
// cars that face the target: three 12 m one behind the other, one by itself, two more 12 m apart, the rear one first
private _cars = [[0, 0], [-12, 0], [-24, 0], [-200, 0], [-400, 200], [-388, 200]] apply {
    private _p = _x call AIC_T_at;
    private _r = ["B_MRAP_01_F", _p] call AIC_T_veh;
    (_r select 0) setDir 90;
    (_r select 0) setPosATL [_p select 0, _p select 1, 0.1];
    _r
};
private _squad = [west, [-200, 15] call AIC_T_at, 3] call AIC_T_squad;
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _gd = _c get "groupData";
private _fnc_held = { ((_cars select _this) select 0) getVariable ["AIC_columnHeld", false] };
private _fnc_columns = { count (_c getOrDefault ["columns", []]) };

// --- a truck still loads when the assault gets its hour ------------------------------------------
(_cars select 3) params ["_truck", "_truckG"];
(_gd get hashValue _truckG) set ["task", "TRANSPORT"];
_truck setVariable ["AIC_loadCargo", [_squad], true];
_assaults set [_oid, createHashMapFromArray [["id", _oid], ["state", "STAGE"]]];
private _in = [_c, _truckG, _place, _oid] call AIC_fnc_joinColumn;
sleep 3;
private _before = _c getOrDefault ["columnCounter", 0];
(_assaults get _oid) set ["hHour", time + 60];
sleep 8;
private _made = (_c getOrDefault ["columnCounter", 0]) - _before;
[_id, _in && { _before == 1 } && { _made == 0 } && { (call _fnc_columns) == 0 } && { !(3 call _fnc_held) },
    format ["the assault has its hour: a truck that still loads is let go, no further column is made (%1 more, %2 left)", _made, call _fnc_columns]] call AIC_T_check;
_truck setVariable ["AIC_loadCargo", nil, true];
(_gd get hashValue _truckG) set ["task", "IDLE"];

// --- the one in front leaves the column ------------------------------------------------------------
_assaults set [_oid, createHashMapFromArray [["id", _oid], ["state", "STAGE"]]];
{ [_c, (_cars select _x) select 1, _place, _oid] call AIC_fnc_joinColumn } forEach [0, 1, 2];
sleep 3;
private _all = ([0, 1, 2] findIf { !(_x call _fnc_held) }) < 0;
(_assaults get _oid) set ["hHour", time + 60];
// (nobody here has a waypoint, so the first one stands; the second one's turn comes after AIC_COLUMN_TURN s)
sleep (AIC_COLUMN_TURN + 10);
private _waits = !(0 call _fnc_held) && { 1 call _fnc_held };
[(_cars select 0) select 1] call AIC_fnc_clearWaypoints;
sleep 5;
[_id, _all && { _waits } && { !(1 call _fnc_held) }, format ["all three wait (%1), the second one waits behind the first (%2) and is let go when that one has another order (held: %3)", _all, _waits, 1 call _fnc_held]] call AIC_T_check;

// --- the second one stands in front of the first ---------------------------------------------------
{ [_c, (_cars select _x) select 1, _place] call AIC_fnc_joinColumn } forEach [4, 5];
private _t = time;
private _stood = false;
waitUntil { sleep 1; _stood = _stood || { 5 call _fnc_held }; time - _t > 8 };
[_id, ({ (_x get "objective") isEqualTo "" && { count (_x get "members") == 2 } } count (_c getOrDefault ["columns", []])) == 1 && { !_stood }, "one that stands in front of the vehicle before it in the column does not wait for it"] call AIC_T_check;
