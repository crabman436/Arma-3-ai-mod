// order of march (AIC_fnc_loadingPlace, AIC_fnc_joinColumn, AIC_fnc_columnWatch): six squads with
// a vehicle each and two tanks leave the airfield for Stavros, 2.3 km away. They get on at one place,
// leave together, tanks first, keep their distances, arrive together, and the trucks go home together
#include "\z\aic\addons\main\script_component.hpp"
private _id = "COLUMN";
private _place = [12950, 15041, 0];
private _hq = [14566, 16654, 0];
{
    _x params ["_n", "_p", "_r"];
    private _m = createMarker [_n, _p];
    _m setMarkerShape "ELLIPSE";
    _m setMarkerSize [_r, _r];
} forEach [["aic_base_west", _hq, 400]];
independent setFriend [west, 0];
west setFriend [independent, 0];
private _c = [west, [["orderOfMarch", true], ["useAir", false], ["useArtillery", false], ["useAirlift", false], ["dynamicSquads", false], ["cacheDistance", 0], ["manageDynSim", false], ["useRecon", false], ["fortifyObjectives", false]]] call AIC_T_cmd;
private _gd = _c get "groupData";
private _obj = [_c, _place, "Stavros", 200, 3, "MARKER"] call AIC_fnc_addObjective;
_obj set ["owner", independent];
_obj set ["ownerTime", time];
private _objId = _obj get "id";
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };

// the vehicles stand along the roads of the airfield, the squads on the side that faces the target
private _side = _hq getPos [200, _hq getDir _place];
private _rides = [];
{
    _x params ["_cls", "_n"];
    private _r = [_hq getPos [120 + 25 * _forEachIndex, 60 * _forEachIndex], 200] call AIC_fnc_roadPos;
    ([_cls, _r] call AIC_T_veh) params ["_v", "_g"];
    private _sq = if (_n > 0) then { [west, _side getPos [120, 60 * _forEachIndex], _n] call AIC_T_squad } else { grpNull };
    _rides pushBack [_v, _g, _sq];
} forEach [["B_Truck_01_transport_F", 9], ["B_APC_Wheeled_01_cannon_F", 8], ["B_Truck_01_transport_F", 9], ["B_Truck_01_transport_F", 9], ["B_APC_Wheeled_01_cannon_F", 8], ["B_Truck_01_transport_F", 9], ["B_MBT_01_cannon_F", 0], ["B_MBT_01_cannon_F", 0]];
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _ordered = 0;
{
    _x params ["_v", "_g", "_sq"];
    if (isNull _sq) then {
        if ([_c, _g, "ATTACK", _place, _objId, true] call AIC_fnc_issueOrder) then { _ordered = _ordered + 1 };
    } else {
        if ([_c, _g, _sq, _place, "ATTACK", _place, _objId] call AIC_fnc_orderTransport) then { _ordered = _ordered + 1 };
    };
} forEach _rides;
[_id, _ordered == 8, format ["%1 of 8 vehicles have their orders", _ordered]] call AIC_T_check;

// --- one loading place
private _at = (_rides select { !isNull (_x select 2) }) apply { ((_x select 1) call _fnc_rec) getOrDefault ["pickupPos", [0, 0, 0]] };
private _wide = 0;
private _close = 1e9;
{ private _p = _x; { if (_x isNotEqualTo _p) then { _wide = _wide max (_x distance2D _p); _close = _close min (_x distance2D _p) } } forEach _at } forEach _at;
[_id, _wide < 200 && { _close > 12 }, format ["the squads get on at one place: spots %1 to %2 m apart, at %3", round _close, round _wide, _at apply { _x apply { round _x } }]] call AIC_T_check;
private _fnc_column = {
    params ["_for"];
    private _all = (_c getOrDefault ["columns", []]) select { (_x get "objective") isEqualTo _for };
    if (_all isEqualTo []) exitWith { createHashMap };
    private _n = selectMax (_all apply { count (_x get "members") });
    _all select (_all findIf { count (_x get "members") == _n })
};
[_id, count (([_objId] call _fnc_column) getOrDefault ["members", []]) == 8, format ["all are in one column (%1)", count (([_objId] call _fnc_column) getOrDefault ["members", []])]] call AIC_T_check;

// --- on the way: [vehicle, goal, set out at, stands since, longest stand, arrived at]
private _track = _rides apply {
    private _r = (_x select 1) call _fnc_rec;
    private _stage = _r getOrDefault ["stagePos", []];
    [_x select 0, _r getOrDefault ["dropPos", [_stage, _place] select (_stage isEqualTo [])], -1, -1, 0, -1]
};
private _t = time;
private _cycle = -100;
private _log = -100;
private _left = -1;
private _order = [];
private _gaps = [];
private _homeN = 0;
private _doneAt = -1;
waitUntil {
    sleep 1;
    if (time - _cycle > 12) then {
        _cycle = time;
        [_c] call AIC_fnc_updateGroups;
        [_c] call AIC_fnc_transportCycle;
        [_c] call AIC_fnc_freeVehicles;
        [_c] call AIC_fnc_monitorOrders;
        [_c] call AIC_fnc_assaultCycle;
    };
    private _col = [_objId] call _fnc_column;
    private _members = _col getOrDefault ["members", []];
    if (_left < 0 && { (_col getOrDefault ["state", ""]) isEqualTo "GO" }) then {
        _left = time - _t;
        _order = _members apply { typeOf (_x get "veh") };
    };
    // (from half a minute after the last one has set out)
    private _between = [];
    if (count _members > 1 && { (_members findIf { (_x get "out") < 0 }) < 0 } && { (_members findIf { time - (_x get "out") < 30 }) < 0 }) then {
        for "_i" from 1 to (count _members - 1) do { _between pushBack (((_members select _i) get "veh") distance2D ((_members select (_i - 1)) get "veh")) };
        _gaps append _between;
    };
    {
        _x params ["_v", "_goal", "_out", "_still", "_long", "_there"];
        if (_out < 0 && { _left >= 0 } && { (_v distance2D _hq) > 60 } && { abs (speed _v) > 8 }) then { _x set [2, time - _t]; _out = 0 };
        if (_there < 0 && { (_v distance2D _goal) < AIC_COLUMN_END + 50 }) then { _x set [5, time - _t]; _there = 0 };
        if (_out >= 0 && { _there < 0 }) then {
            if (abs (speed _v) > 3) then { _x set [3, -1] } else {
                if (_still < 0) then { _x set [3, time] } else { _x set [4, _long max (time - _still)] };
            };
        };
    } forEach _track;
    _homeN = _homeN max count (([""] call _fnc_column) getOrDefault ["members", []]);
    if (time - _log > 10) then {
        _log = time;
        diag_log text format ["AIC_TEST|%1|INFO|t=%2 column %3 with %4, gaps %5; km/h %6; m to go %7; %8 on the way home together", _id, round (time - _t), _col getOrDefault ["state", "-"], count _members, _between apply { round _x },
            _track apply { round (speed (_x select 0)) }, _track apply { round ((_x select 0) distance2D (_x select 1)) }, count (([""] call _fnc_column) getOrDefault ["members", []])];
    };
    if (_doneAt < 0 && { (_track findIf { (_x select 5) < 0 }) < 0 }) then { _doneAt = time };
    (_doneAt >= 0 && { _homeN >= 3 || { time - _doneAt > 75 } }) || { time - _t > 340 }
};
[_id, _left >= 0 && { _left < 200 }, format ["the column leaves after %1 s: %2", round _left, _order]] call AIC_T_check;
[_id, count _order == 8 && { ((_order select [0, 2]) findIf { _x isNotEqualTo "B_MBT_01_cannon_F" }) < 0 }, "all eight at once, the tanks in front"] call AIC_T_check;
private _good = { _x >= 30 && { _x <= 150 } } count _gaps;
[_id, _gaps isNotEqualTo [] && { _good >= 0.85 * count _gaps }, format ["the gaps stay between 30 and 150 m (%1 of %2 looks, %3 to %4 m)", _good, count _gaps, if (_gaps isEqualTo []) then { "-" } else { round (selectMin _gaps) }, if (_gaps isEqualTo []) then { "-" } else { round (selectMax _gaps) }]] call AIC_T_check;
[_id, selectMax (_track apply { _x select 4 }) <= 60, format ["nobody stands for more than a minute (%1 s)", _track apply { round (_x select 4) }]] call AIC_T_check;
private _times = _track apply { _x select 5 };
[_id, selectMin _times >= 0 && { selectMax _times - selectMin _times < 180 }, format ["all arrive, within three minutes of each other (after %1 s)", _times apply { round _x }]] call AIC_T_check;
[_id, _homeN >= 3, format ["the trucks go home together (%1)", _homeN]] call AIC_T_check;
[_id, (_rides findIf { !alive (_x select 0) || { !canMove (_x select 0) } }) < 0, "all vehicles are whole"] call AIC_T_check;
