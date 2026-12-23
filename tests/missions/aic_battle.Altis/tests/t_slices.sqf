// slices: the opening of a large army gives its orders in several short frames (setting "openingSlice"). The same
// 90 groups at the same places are made three times: opening in one go, once more in one go (how much differs by
// chance alone), opening in slices. The orders must be the same, the longest frame must be shorter.
// (needs no SOAK; about 2 minutes)
private _id = "SLICES";
west setFriend [independent, 0];
independent setFriend [west, 0];
private _towns = nearestLocations [[14000, 16000, 0], ["NameCityCapital", "NameCity", "NameVillage"], 9000];
_towns = (_towns apply { private _p = locationPosition _x; [_p select 0, _p select 1, 0] }) select { !surfaceIsWater _x };
_towns = _towns select [0, 12];
_towns sort true;
{
    private _m = createMarker [["aic_obj_slices" + str _forEachIndex, "aic_base_west_slices"] select (_forEachIndex == 11), _x];
    _m setMarkerShape "ELLIPSE";
    _m setMarkerSize [300, 300];
} forEach _towns;

// where everybody stands, worked out once: the eastern eight places ours, four men in each of the others
private _spots = [];
for "_i" from 0 to 89 do {
    private _c = _towns select (4 + (_i % 8));
    private _p = [_c, 0, 300, 7, 0, 0.4, 0, [], [_c, _c]] call BIS_fnc_findSafePos;
    _spots pushBack [_p select 0, _p select 1, 0];
};
{ { _x disableAI "MOVE"; _x allowDamage false } forEach units ([independent, _x, 4] call AIC_T_realSquad) } forEach (_towns select [0, 4]);

AIC_T_frame = [0, diag_tickTime, []];
private _eh = addMissionEventHandler ["EachFrame", {
    private _n = diag_tickTime;
    private _d = _n - (AIC_T_frame select 1);
    AIC_T_frame set [0, (AIC_T_frame select 0) max _d];
    if (_d > 0.06) then { (AIC_T_frame select 2) pushBack round (1000 * _d) };
    AIC_T_frame set [1, _n];
}];

// [orders as "task objective" -> how many groups, longest frame ms, s until the opening is over, groups without an order,
// the order of each group, all frames over 60 ms in their sequence]
private _fnc_run = {
    params ["_slice"];
    private _groups = [];
    {
        private _g = switch (true) do {
            case (_forEachIndex % 10 == 1): { (["B_MRAP_01_hmg_F", _x] call AIC_T_veh) select 1 };
            case (_forEachIndex % 20 == 3): { (["B_Truck_01_transport_F", _x] call AIC_T_veh) select 1 };
            default { [west, _x, 5] call AIC_T_realSquad };
        };
        _groups pushBack _g;
    } forEach _spots;
    sleep 5;
    AIC_T_frame set [0, 0];
    AIC_T_frame set [2, []];
    private _t = diag_tickTime;
    private _c = [west, createHashMapFromArray [["aggression", 0.6], ["autoObjectives", false], ["jevEnabled", false], ["loopInterval", 120],
        ["replanOnContact", false], ["openingSlice", _slice]]] call AIC_fnc_createCommander;
    // (the key is there from the start, with a time long before the mission)
    waitUntil { sleep 0.05; ((_c get "lastPlanTime") >= 0 && { !("opening" in _c) }) || { diag_tickTime - _t > 60 } };
    private _took = diag_tickTime - _t;
    sleep 0.2;
    private _long = round (1000 * (AIC_T_frame select 0));
    private _frames = +(AIC_T_frame select 2);
    private _each = [];
    private _orders = createHashMap;
    private _gd = _c get "groupData";
    private _idle = 0;
    {
        private _rec = _gd getOrDefault [hashValue _x, createHashMap];
        private _task = _rec getOrDefault ["task", "none"];
        if (_task in ["none", "IDLE"]) then { _idle = _idle + 1 };
        private _key = format ["%1 %2", _task, _rec getOrDefault ["objective", ""]];
        _orders set [_key, (_orders getOrDefault [_key, 0]) + 1];
        _each pushBack _key;
    } forEach _groups;
    [west] call AIC_fnc_removeCommander;
    {
        private _g = _x;
        private _vehs = (units _g apply { objectParent _x }) select { !isNull _x };
        { deleteVehicle _x } forEach units _g;
        { deleteVehicle _x } forEach (_vehs arrayIntersect _vehs);
        deleteGroup _g;
    } forEach (_groups + ((groups west) - _groups)); // (also the two men of the command post's staff, a group of their own by now)
    // (the next run finds the places as this one did)
    { deleteVehicle _x } forEach allMines;
    { deleteVehicle _x } forEach ((allMissionObjects "All") select { (_x getVariable ["AIC_fortSide", sideUnknown]) isNotEqualTo sideUnknown });
    sleep 5;
    [_orders, _long, _took, _idle, _each, _frames]
};
// how many groups have another order in the second than in the first
private _fnc_differ = {
    params ["_a", "_b"];
    private _n = 0;
    { _n = _n + ((_y - (_b getOrDefault [_x, 0])) max 0) } forEach _a;
    _n
};
private _slice = ([] call AIC_fnc_defaultSettings) get "openingSlice";
private _one = [0] call _fnc_run;
private _again = [0] call _fnc_run;
private _cut = [_slice] call _fnc_run;
removeMissionEventHandler ["EachFrame", _eh];

private _chance = [_one select 0, _again select 0] call _fnc_differ;
private _differ = [_one select 0, _cut select 0] call _fnc_differ;
diag_log text format ["AIC_TEST|SLICES|RESULT|in one go: longest frame %1 and %2 ms, over after %3 and %4 s; in slices of %5 s: %6 ms, %7 s",
    _one select 1, _again select 1, (_one select 2) toFixed 2, (_again select 2) toFixed 2, _slice, _cut select 1, (_cut select 2) toFixed 2];
{ diag_log text format ["AIC_TEST|SLICES|ORDERS|%1", _x select 0] } forEach [_one, _again, _cut];
// (which piece is the longest: the plan comes first, then the orders, the garrisons, the rest)
{ diag_log text format ["AIC_TEST|SLICES|FRAMES|%1: %2", ["in one go", "in one go", "in slices"] select _forEachIndex, _x select 5] } forEach [_one, _again, _cut];
private _fnc_same = { params ["_a", "_b"]; private _n = 0; { if (_x isEqualTo (_b select _forEachIndex)) then { _n = _n + 1 } } forEach _a; _n };
diag_log text format ["AIC_TEST|SLICES|RESULT|group by group: %1 of 90 have the same order in both runs in one go, %2 in one go and in slices",
    [_one select 4, _again select 4] call _fnc_same, [_one select 4, _cut select 4] call _fnc_same];
[_id, (_one select 3) < 9 && { (_cut select 3) <= (_one select 3) + 2 }, format ["groups without an order after the opening: %1 and %2 in one go, %3 in slices", _one select 3, _again select 3, _cut select 3]] call AIC_T_check;
[_id, _differ <= _chance + 4, format ["%1 of 90 groups have another order with slices, %2 by chance alone", _differ, _chance]] call AIC_T_check;
[_id, (_cut select 1) < 0.7 * ((_one select 1) min (_again select 1)), format ["the longest frame is shorter (%1 ms, in one go %2 and %3)", _cut select 1, _one select 1, _again select 1]] call AIC_T_check;
