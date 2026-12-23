// next town: what the attacker does once he has his first town. The armies of t_close at the moment
// Athira falls: 15 worn BLUFOR squads with their vehicles in and near it, 8 fresh ones at the base,
// the enemy in three other places 2 to 4 km away and a few men of his still near Athira. Both sides
// with every part of the commander switched on. A line per minute says for every group why it does
// not attack (AIC_T_why); "AIC_TEST|NEXTTOWN|RESULT|<name>|<value>" at the end. 14 minutes (SOAK=840).
private _id = "NEXTTOWN";
private _dur = missionNamespace getVariable ["AIC_T_SOAK", 840];
private _fnc_result = {
    params ["_name", "_value"];
    diag_log text format ["AIC_TEST|NEXTTOWN|RESULT|%1|%2", _name, _value];
};
west setFriend [independent, 0];
independent setFriend [west, 0];
private _base = [14566, 16654, 0];
private _town = [14039, 18730, 0];
private _places = [["neochori", [12502, 14337, 0], "Neochori", 400], ["stavros", [12950, 15041, 0], "Stavros", 200], ["lakka", [12282, 15732, 0], "Lakka", 200], ["athira", _town, "Athira", 300]];
private _far = [9259, 15881, 0]; // the independents' base
{
    _x params ["_name", "_pos", "_text", "_r"];
    private _m = createMarker [_name, _pos];
    _m setMarkerShape "ELLIPSE";
    _m setMarkerSize [_r, _r];
    _m setMarkerText _text;
} forEach ((_places apply { ["aic_obj_" + (_x select 0), _x select 1, _x select 2, _x select 3] }) + [["aic_base_west_airfield", _base, "West base", 600], ["aic_base_guer_west", _far, "Independent base", 300]]);

// --- the armies: [class or number of men, count, room] in circles round a point -----------------------
private _fnc_army = {
    params ["_side", "_centre", "_radius", "_mix"];
    private _all = [];
    private _n = 0;
    { _n = _n + (_x select 1) } forEach _mix;
    {
        _x params ["_what", "_count", "_room"];
        for "_k" from 1 to _count do {
            private _p = _centre getPos [_radius * sqrt ((count _all + 0.5) / _n), (count _all) * 137.508];
            private _at = [_p, 0, 120, _room, 0, 0.35, 0, [], [_p, _p]] call BIS_fnc_findSafePos;
            _at = [_at select 0, _at select 1, 0];
            private _g = if (_what isEqualType "") then { ([_what, _at] call AIC_T_veh) select 1 } else { [_side, _at, _what] call AIC_T_realSquad };
            if !(_what isEqualType "") then { { _x setUnitTrait ["engineer", _forEachIndex == 1 && { _k % 3 == 0 }] } forEach units _g };
            _all pushBack _g;
        };
    } forEach _mix;
    _all
};
private _in = [west, _town, 220, [["B_MBT_01_cannon_F", 1, 8], ["B_APC_Wheeled_01_cannon_F", 3, 8], [8, 12, 2]]] call _fnc_army;
private _near = [west, _town getPos [650, 180], 100, [[8, 3, 2]]] call _fnc_army;
[west, _base, 400, [
    ["B_Heli_Transport_01_F", 2, 14], ["B_MBT_01_cannon_F", 1, 8], ["B_APC_Wheeled_01_cannon_F", 1, 8], ["B_MRAP_01_hmg_F", 4, 7],
    ["B_Truck_01_transport_F", 4, 8], ["B_Truck_01_ammo_F", 1, 8], ["B_Mortar_01_F", 2, 4], [8, 8, 3]
]] call _fnc_army;
[independent, (_places select 0) select 1, 300, [["I_APC_Wheeled_03_cannon_F", 2, 7], ["I_MRAP_03_hmg_F", 2, 6], ["I_Mortar_01_F", 1, 4], [8, 6, 2]]] call _fnc_army;
[independent, (_places select 1) select 1, 120, [["I_MRAP_03_hmg_F", 1, 6], [8, 3, 2]]] call _fnc_army;
[independent, (_places select 2) select 1, 120, [[8, 3, 2]]] call _fnc_army;
[independent, _far, 200, [["I_Truck_02_transport_F", 2, 8], ["I_APC_Wheeled_03_cannon_F", 1, 7], [8, 4, 2]]] call _fnc_army;
// those who got away: they keep being seen from the town
[independent, _town getPos [850, 300], 30, [[4, 1, 2]]] call _fnc_army;
sleep 15;

// --- the commanders, his first operation running --------------------------------------------------------
AIC_ns set ["profile", true];
private _fnc_make = {
    params ["_side", "_aggression"];
    [_side, createHashMapFromArray [["aggression", _aggression], ["autoObjectives", false], ["jevEnabled", false]]] call AIC_fnc_createCommander
};
private _cw = [west, 0.8] call _fnc_make;
terminate (_cw get "loopHandle");
private _ci = [independent, 0.3] call _fnc_make;
private _gd = _cw get "groupData";
[_cw] call AIC_fnc_registerGroups;
[_cw] call AIC_fnc_updateGroups;
private _athira = ((_cw get "objectives") select { ((_x get "pos") distance2D _town) < 50 }) param [0, createHashMap];
if (count _athira == 0) exitWith { [_id, false, "setup: the town is an objective"] call AIC_T_check };
private _oid = _athira get "id";
{ _athira set _x } forEach [["owner", independent], ["ownerTime", time], ["score", 1000]];
_cw set ["stance", "OFFENSIVE"];
_cw set ["operation", createHashMapFromArray [["n", 1], ["main", _oid], ["supports", []], ["place", "BASE_HQ"], ["start", time], ["men", createHashMap], ["lossShare", 0], ["reserveTo", _oid], ["reserveWhy", ""]]];
_cw set ["operationCount", 1];
{ [_cw, _x, "ATTACK", _town, _oid, true] call AIC_fnc_issueOrder } forEach (_in + _near);
// what the assault has cost: 27 of 120 men
{
    private _g = _in select (4 + _forEachIndex);
    { _x setDamage 1 } forEach ((units _g) select [8 - _x, _x]);
} forEach [0, 0, 1, 1, 2, 2, 3, 3, 3, 3, 4, 5];
_cw set ["loopHandle", [_cw] spawn AIC_fnc_commanderLoop];

// --- the time after it --------------------------------------------------------------------------------
private _t0 = -1;
private _next = 60;
private _op2 = -1;
private _searched = -1;
private _relieved = createHashMap;
private _rows = [];
private _fps = [];
private _still = createHashMap;
private _tFile = time;
waitUntil {
    sleep 5;
    _fps pushBack diag_fps;
    [_cw, _still] call AIC_T_standstill;
    if (_t0 < 0) then { if ((_athira get "owner") isEqualTo west) then { _t0 = time } } else {
        private _t = time - _t0;
        if (_op2 < 0 && { ((_cw getOrDefault ["operation", createHashMap]) getOrDefault ["n", 0]) > 1 }) then { _op2 = _t };
        if (_searched < 0 && { _athira getOrDefault ["searched", false] }) then { _searched = _t };
        { if (((_y getOrDefault ["recover", createHashMap]) getOrDefault ["place", ""]) isEqualTo _oid) then { _relieved set [_x, true] } } forEach _gd;
        if (_t >= _next) then {
            private _n = round (_next / 60);
            _next = _next + 60;
            private _s = [_cw, format ["%1 min", _n]] call AIC_T_why;
            _rows pushBack [_n, round (_s select 0), round (_s select 1), round (_s select 2)];
        };
    };
    (_t0 >= 0 && { (time - _t0) > _dur }) || { _t0 < 0 && { time - _tFile > 180 } }
};
if (_t0 < 0) exitWith { [_id, false, "setup: the town is taken"] call AIC_T_check };

["minute_power_attacking_free", _rows] call _fnc_result;
["next_operation_s", round _op2] call _fnc_result;
["after_a_success", [_cw, _still, _t0] call AIC_T_standstillText] call _fnc_result;
["next_operation", ((_cw getOrDefault ["operation", createHashMap]) getOrDefault ["main", "-"])] call _fnc_result;
["searched_s", round _searched] call _fnc_result;
["relieved", count _relieved] call _fnc_result;
["fps", [round (selectMin _fps), round ((_fps call BIS_fnc_arithmeticMean))]] call _fnc_result;
AIC_ns set ["profile", false];
[_id, _op2 >= 0, format ["the next operation begins %1 s after the town was taken", round _op2]] call AIC_T_check;
[_id, _searched >= 0, format ["the town is searched (after %1 s) although enemies are seen from it", round _searched]] call AIC_T_check;
[_id, count _relieved > 0, format ["worn-out squads go back for new men (%1)", count _relieved]] call AIC_T_check;
