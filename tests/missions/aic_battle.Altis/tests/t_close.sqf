// close: a battle in which everything meets. 46 BLUFOR groups at the main airfield attack four
// places 2 to 4 km away that 41 independent groups hold, both with every part of the commander
// switched on (feints, reserves, ambushes, mines, medics, ammunition, air defences, moving
// guns, prisoners ...). t_battle has the size, but its armies start 11.7 km apart and hardly meet.
// Rows every 60 s, "AIC_TEST|CLOSE|RESULT|<name>|<value>" at the end; what each part did stands in
// the log lines of the mod. Give it time (SOAK=2700). The watcher (common/watch.sqf) ends it at the
// first sign of trouble, so a short run is worth something too.
private _id = "CLOSE";
private _tFile = time;
private _dur = missionNamespace getVariable ["AIC_T_SOAK", 2700];
private _fnc_result = {
    params ["_name", "_value"];
    diag_log text format ["AIC_TEST|CLOSE|RESULT|%1|%2", _name, _value];
};
west setFriend [independent, 0];
independent setFriend [west, 0];

// --- the places --------------------------------------------------------------------------------
private _base = [14566, 16654, 0];
private _town = [12502, 14337, 0];
private _places = [["neochori", _town, "Neochori", 400], ["stavros", [12950, 15041, 0], "Stavros", 200], ["lakka", [12282, 15732, 0], "Lakka", 200], ["athira", [14039, 18730, 0], "Athira", 300]];
private _far = [9259, 15881, 0]; // the independents' base
{
    _x params ["_name", "_pos", "_text", "_r"];
    private _m = createMarker [_name, _pos];
    _m setMarkerShape "ELLIPSE";
    _m setMarkerSize [_r, _r];
    _m setMarkerText _text;
} forEach ((_places apply { ["aic_obj_" + (_x select 0), _x select 1, _x select 2, _x select 3] }) + [["aic_base_west_airfield", _base, "West base", 600], ["aic_base_guer_west", _far, "Independent base", 300]]);

// --- the armies ----------------------------------------------------------------------------------
private _fnc_place = {
    params ["_centre", "_radius", "_i", "_n", "_room"];
    private _p = _centre getPos [_radius * sqrt ((_i + 0.5) / _n), _i * 137.508];
    private _q = [_p, 0, 120, _room, 0, 0.35, 0, [], [_p, _p]] call BIS_fnc_findSafePos;
    [_q select 0, _q select 1, 0]
};
private _fnc_army = {
    params ["_side", "_centre", "_radius", "_mix"];
    private _n = 0;
    { _n = _n + (_x select 1) } forEach _mix;
    private _i = 0;
    {
        _x params ["_what", "_count", "_room"];
        for "_k" from 1 to _count do {
            private _at = [_centre, _radius, _i, _n, _room] call _fnc_place;
            _i = _i + 1;
            if (_what isEqualType "") then {
                [_what, _at] call AIC_T_veh;
            } else {
                private _g = [_side, _at, _what] call AIC_T_realSquad;
                // (one in three squads has a man who can lay and clear mines)
                { _x setUnitTrait ["engineer", _forEachIndex == 1 && { _k % 3 == 0 }] } forEach units _g;
            };
        };
    } forEach _mix;
};
[west, _base, 500, [
    ["B_Heli_Attack_01_dynamicLoadout_F", 2, 14], ["B_Heli_Transport_01_F", 2, 14],
    ["B_MBT_01_cannon_F", 2, 8], ["B_APC_Wheeled_01_cannon_F", 4, 8], ["B_MRAP_01_hmg_F", 5, 7],
    ["B_Truck_01_transport_F", 4, 8], ["B_Truck_01_ammo_F", 1, 8], ["B_Mortar_01_F", 2, 4],
    [10, 6, 3], [8, 18, 3]
]] call _fnc_army;
[independent, _town, 300, [["I_APC_Wheeled_03_cannon_F", 2, 7], ["I_MRAP_03_hmg_F", 3, 6], ["I_LT_01_AA_F", 1, 6], ["I_Mortar_01_F", 1, 4], [10, 3, 2], [8, 6, 2]]] call _fnc_army;
[independent, (_places select 1) select 1, 120, [["I_MRAP_03_hmg_F", 1, 6], [8, 4, 2]]] call _fnc_army;
[independent, (_places select 2) select 1, 120, [[8, 4, 2]]] call _fnc_army;
[independent, (_places select 3) select 1, 150, [["I_MRAP_03_hmg_F", 1, 6], [8, 3, 2]]] call _fnc_army;
[independent, _far, 200, [["I_Truck_02_transport_F", 3, 8], ["I_Truck_02_ammo_F", 1, 8], ["I_APC_Wheeled_03_cannon_F", 2, 7], [8, 6, 2]]] call _fnc_army;
private _sides = [west, independent];
private _fnc_men = {
    params ["_s"];
    private _n = 0;
    { _n = _n + count (_x getOrDefault ["cache", []]) } forEach values (([_s] call AIC_fnc_getCommander) getOrDefault ["groupData", createHashMap]);
    _n + ({ alive _x && { side group _x isEqualTo _s } } count allUnits)
};
private _start = _sides apply { [_x] call _fnc_men };
diag_log text format ["AIC_TEST|%1|INFO|%2 west groups (%3 men), %4 independent groups (%5 men)", _id, count groups west, _start select 0, count groups independent, _start select 1];
sleep 20;

// --- the commanders --------------------------------------------------------------------------------
private _killLog = call AIC_T_killLog;
AIC_ns set ["profile", true];
private _tStart = time;
private _cw = [west, createHashMapFromArray [["aggression", 0.8], ["autoObjectives", false], ["jevEnabled", false]]] call AIC_fnc_createCommander;
private _ci = [independent, createHashMapFromArray [["aggression", 0.3], ["autoObjectives", false], ["jevEnabled", false]]] call AIC_fnc_createCommander;
private _cmds = [_cw, _ci];
call compile preprocessFileLineNumbers "watch.sqf";
private _watch = [_cmds] call AIC_T_watch;
private _fnc_tasks = {
    params ["_c"];
    private _n = createHashMap;
    { private _t = _y getOrDefault ["task", "IDLE"]; _n set [_t, (_n getOrDefault [_t, 0]) + 1] } forEach (_c get "groupData");
    private _r = (keys _n) apply { [_n get _x, _x] };
    _r sort false;
    (_r apply { format ["%1 %2", _x select 1, _x select 0] }) joinString ", "
};
private _fnc_held = {
    params ["_s"];
    ((_cw get "objectives") select { (_x getOrDefault ["owner", sideUnknown]) isEqualTo _s }) apply { _x get "name" }
};
// what the squads have left to shoot with: [squads, mean, lowest, below the shares for a base and for a truck], in %
private _fnc_ammo = {
    params ["_c"];
    private _left = [];
    {
        private _g = _y getOrDefault ["group", grpNull];
        if ((_y getOrDefault ["type", ""]) isNotEqualTo "INF" || { isNull _g } || { (_y getOrDefault ["cache", []]) isNotEqualTo [] } || { ((units _g) findIf { alive _x }) < 0 }) then { continue };
        _left pushBack round (100 * ([_g] call AIC_fnc_squadAmmo));
    } forEach (_c get "groupData");
    if (_left isEqualTo []) exitWith { "no squads" };
    private _sum = 0;
    { _sum = _sum + _x } forEach _left;
    format ["%1 squads, mean %2, lowest %3, below 70: %4, below 40: %5", count _left, round (_sum / count _left), selectMin _left, { _x < 70 } count _left, { _x < 40 } count _left]
};
private _fps = [];
private _still = _cmds apply { createHashMap };
private _next = 60;
private _firstTaken = -1;
waitUntil {
    sleep 5;
    private _t = time - _tStart;
    _fps pushBack diag_fps;
    { [_x, _still select _forEachIndex] call AIC_T_standstill } forEach _cmds;
    if (_firstTaken < 0 && { count ([west] call _fnc_held) > 1 }) then { _firstTaken = _t };
    if (_t >= _next) then {
        diag_log text format ["AIC_TEST|SOAKSTAT|%1 min|west %2 men, guer %3 men, %4 fps, west holds %5|west: %6|guer: %7", round (_next / 60), [west] call _fnc_men, [independent] call _fnc_men, round diag_fps,
            [west] call _fnc_held, [_cw] call _fnc_tasks, [_ci] call _fnc_tasks];
        // (once he has a place: why those who do not attack do not)
        if (_firstTaken >= 0 && { _next % 120 == 0 }) then { [_cw, format ["%1 min", round (_next / 60)]] call AIC_T_why };
        if (_next % 300 == 0) then { diag_log text format ["AIC_TEST|SOAKSTAT|%1 min|ammunition left, west: %2|guer: %3", round (_next / 60), [_cw] call _fnc_ammo, [_ci] call _fnc_ammo] };
        _next = _next + 60;
    };
    (time - _tFile) > _dur || { _watch get "stopped" }
};
_watch call AIC_T_watchStop;

// --- the numbers --------------------------------------------------------------------------------------
removeMissionEventHandler ["EntityKilled", _killLog];
["minutes", round ((time - _tStart) / 60)] call _fnc_result;
["first_place_taken_s", round _firstTaken] call _fnc_result;
["west_holds", [west] call _fnc_held] call _fnc_result;
// (the time an attacker stands still after a success)
{ [format ["after_a_success_%1", _x get "side"], [_x, _still select _forEachIndex, _tStart] call AIC_T_standstillText] call _fnc_result } forEach _cmds;
{ [format ["men_%1", _x], format ["%1 of %2", [_x] call _fnc_men, _start select _forEachIndex]] call _fnc_result } forEach _sides;
{
    private _c = _x;
    [format ["ammo_left_%1", _c get "side"], [_c] call _fnc_ammo] call _fnc_result;
    [format ["needs_%1", _c get "side"], [_c] call AIC_T_needsText] call _fnc_result;
    [format ["wounded_%1", _c get "side"], [_c] call AIC_T_woundedText] call _fnc_result;
    [format ["counts_%1", _c get "side"], (["surrendered", "prisonersTaken"] apply { format ["%1 %2", _x, _c getOrDefault [_x, 0]] })] call _fnc_result;
} forEach _cmds;
private _sum = 0;
{ _sum = _sum + _x } forEach _fps;
["fps_avg", round (_sum / count _fps)] call _fnc_result;
["fps_min", round (selectMin _fps)] call _fnc_result;
{
    private _stats = _x getOrDefault ["profile", createHashMap];
    private _total = 0;
    { _total = _total + 1000 * (_y select 1) / ((_y select 0) max 1) } forEach _stats;
    [format ["cycle_ms_%1", _x get "side"], round _total] call _fnc_result;
    [_id, (_x getOrDefault ["enabled", false]) && { !scriptDone (_x getOrDefault ["loopHandle", scriptNull]) }, format ["%1 commander still running", _x get "side"]] call AIC_T_check;
} forEach _cmds;
// (what the running loop measures is mostly waiting: the cost of every step, in one frame)
[_id, _cmds] call AIC_T_cycleCost;
AIC_ns set ["profile", false];
// (it took them 846 to 1381 s so far: a run shorter than half an hour says nothing about it)
if (_firstTaken < 0 && { _dur < 1800 || { _watch get "stopped" } }) exitWith { [_id, format ["no place taken yet, the battle lasted only %1 s", round (time - _tStart)]] call AIC_T_skip };
[_id, _firstTaken >= 0, format ["the attackers take a place (the first after %1 s)", round _firstTaken]] call AIC_T_check;
