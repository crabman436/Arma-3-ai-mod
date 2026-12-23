// supply in a battle: 15 squads, 12 vehicles and a transport helicopter a side, a fuel, a repair and an
// ammunition truck at each base. Everybody starts with 30 % of his ammunition and
// little fuel, every third vehicle damaged, two a side unable to move behind their own lines. Counts who
// needed something, who drove to a fixed point for it, who had a truck sent, who was towed, how
// long it took until he was back on his task, and who never got it and why.
// "AIC_TEST|SUPPLYBATTLE|RESULT|<name>|<value>" at the end. 16 minutes (SOAK=1000).
private _id = "SUPPLYBATTLE";
private _dur = (missionNamespace getVariable ["AIC_T_SOAK", 1000]) min 1000;
private _tFile = time;
private _fnc_result = {
    params ["_name", "_value"];
    diag_log text format ["AIC_TEST|SUPPLYBATTLE|RESULT|%1|%2", _name, _value];
};
west setFriend [independent, 0];
independent setFriend [west, 0];

// --- the places: the bases 5 km apart, two towns between them -----------------------------------------
private _baseW = [14566, 16654, 0];
private _baseI = [9259, 15881, 0];
private _lakka = [12282, 15732, 0];
private _stavros = [12950, 15041, 0];
{
    _x params ["_name", "_pos", "_text", "_r"];
    private _m = createMarker [_name, _pos];
    _m setMarkerShape "ELLIPSE";
    _m setMarkerSize [_r, _r];
    _m setMarkerText _text;
} forEach [
    ["aic_obj_lakka", _lakka, "Lakka", 200], ["aic_obj_stavros", _stavros, "Stavros", 200],
    ["aic_base_west_airfield", _baseW, "West base", 600], ["aic_base_guer_west", _baseI, "Independent base", 300]
];

// --- the armies ----------------------------------------------------------------------------------------
private _fnc_near = {
    params ["_centre", "_min", "_max", "_room"];
    private _q = [_centre, _min, _max, _room, 0, 0.3, 0, [], [_centre, _centre]] call BIS_fnc_findSafePos;
    [_q select 0, _q select 1, 0]
};
private _vehs = []; // [vehicle, side, where it starts]
private _fnc_vehs = {
    params ["_side", "_centre", "_min", "_max", "_where", "_list"];
    {
        ([_x, [_centre, _min, _max, 9] call _fnc_near] call AIC_T_veh) params ["_v"];
        _vehs pushBack [_v, _side, _where];
    } forEach _list;
};
private _squads = [];
private _fnc_squads = {
    params ["_side", "_centre", "_min", "_max", "_n"];
    for "_i" from 1 to _n do { _squads pushBack ([_side, [_centre, _min, _max, 3] call _fnc_near, 8] call AIC_T_realSquad) };
};
[west, _baseW, 50, 450, "base", ["B_MBT_01_cannon_F", "B_MBT_01_cannon_F", "B_APC_Wheeled_01_cannon_F", "B_APC_Wheeled_01_cannon_F", "B_MRAP_01_hmg_F", "B_MRAP_01_hmg_F", "B_MRAP_01_hmg_F", "B_Truck_01_transport_F", "B_Truck_01_transport_F"]] call _fnc_vehs;
[west, _baseW, 950, 1300, "field", ["B_APC_Wheeled_01_cannon_F", "B_MRAP_01_hmg_F", "B_Truck_01_transport_F"]] call _fnc_vehs;
[west, _baseW, 50, 450, 15] call _fnc_squads;
[independent, _baseI, 30, 280, "base", ["I_APC_Wheeled_03_cannon_F", "I_MRAP_03_hmg_F", "I_MRAP_03_hmg_F", "I_Truck_02_transport_F", "I_Truck_02_transport_F"]] call _fnc_vehs;
[independent, _lakka, 20, 180, "town", ["I_APC_Wheeled_03_cannon_F", "I_MRAP_03_hmg_F"]] call _fnc_vehs;
[independent, _stavros, 20, 180, "town", ["I_APC_Wheeled_03_cannon_F", "I_MRAP_03_hmg_F"]] call _fnc_vehs;
[independent, _baseI, 600, 1000, "field", ["I_APC_Wheeled_03_cannon_F", "I_MRAP_03_hmg_F", "I_Truck_02_transport_F"]] call _fnc_vehs;
[independent, _baseI, 30, 280, 5] call _fnc_squads;
[independent, _lakka, 10, 150, 5] call _fnc_squads;
[independent, _stavros, 10, 150, 5] call _fnc_squads;
private _trucks = [];
{
    _x params ["_side", "_centre", "_r", "_list", "_heli"];
    { _trucks pushBack [([_x, [_centre, 20, _r, 9] call _fnc_near] call AIC_T_veh) select 0, _side] } forEach _list;
    _vehs pushBack [([_heli, [_centre, 60, _r, 18] call _fnc_near] call AIC_T_veh) select 0, _side, "heli"];
} forEach [
    [west, _baseW, 400, ["B_Truck_01_fuel_F", "B_Truck_01_Repair_F", "B_Truck_01_ammo_F"], "B_Heli_Transport_01_F"],
    [independent, _baseI, 260, ["I_Truck_02_fuel_F", "I_Truck_02_box_F", "I_Truck_02_ammo_F"], "I_Heli_light_03_unarmed_F"]
];
sleep 5;
// what they lack (fuel below the 25 % at which the mod sees a need: with 30 % nobody would lack any)
{
    _x params ["_v", "", "_where"];
    _v setVehicleAmmo 0.3;
    _v setFuel ([0.2, 0.3] select (_forEachIndex % 3 == 1 && { _where isNotEqualTo "heli" }));
    if (_forEachIndex % 3 == 0) then { _v setDamage 0.4 };
    if (_where isEqualTo "field" && { !(_v isKindOf "Truck_F") }) then { _v setHitPointDamage ["HitEngine", 1] };
} forEach _vehs;
sleep 3;
diag_log text format ["AIC_TEST|%1|INFO|%2 squads, %3 vehicles, %4 supply trucks; cannot move: %5", _id, count _squads, count _vehs, count _trucks, (_vehs select { !canMove (_x select 0) }) apply { typeOf (_x select 0) }];

// --- the commanders --------------------------------------------------------------------------------------
private _killLog = call AIC_T_killLog;
private _start = time;
private _cw = [west, createHashMapFromArray [["aggression", 0.6], ["autoObjectives", false], ["jevEnabled", false]]] call AIC_fnc_createCommander;
private _ci = [independent, createHashMapFromArray [["aggression", 0.3], ["autoObjectives", false], ["jevEnabled", false]]] call AIC_fnc_createCommander;
private _cmds = [_cw, _ci];
private _fnc_cmd = { [_cw, _ci] select (_this isEqualTo independent) };
// (what a man carries when he comes under command counts as his full load: it is taken away after that)
private _s = time;
waitUntil { sleep 1; (_cmds findIf { ((values (_x get "groupData")) findIf { "ammoAt" in _x }) < 0 }) < 0 || { time - _s > 90 } };
{
    private _g = _x;
    {
        private _u = _x;
        private _own = (compatibleMagazines [primaryWeapon _u, "this"]) apply { toLowerANSI _x };
        private _mags = (magazines _u) select { (toLowerANSI _x) in _own };
        { _u removeMagazine _x } forEach (_mags select [floor (0.3 * count _mags)]);
    } forEach (units _g);
    { ((_x get "groupData") getOrDefault [hashValue _g, createHashMap]) deleteAt "ammoAt" } forEach _cmds;
} forEach _squads;

// --- watched ----------------------------------------------------------------------------------------------
// per vehicle: when it needed something, set out for a point, had a truck or a tower sent, was served (and how), was back
private _seen = createHashMap;
private _fnc_recOf = {
    params ["_v", "_c"];
    private _m = ((crew _v) select { alive _x }) param [0, objNull];
    if (isNull _m) then { _m = _v getVariable ["AIC_T_man", objNull] } else { _v setVariable ["AIC_T_man", _m] };
    if (isNull _m) exitWith { createHashMap };
    (_c get "groupData") getOrDefault [hashValue (group _m), createHashMap]
};
private _next = 120;
waitUntil {
    sleep 3;
    {
        _x params ["_v", "_side"];
        private _c = _side call _fnc_cmd;
        private _k = hashValue _v;
        private _e = _seen getOrDefault [_k, createHashMap, true];
        private _rec = [_v, _c] call _fnc_recOf;
        private _needs = _c getOrDefault ["needs", createHashMap];
        if (_k in _needs && { !("need" in _e) }) then { _e set ["need", time] };
        if ("resupply" in _rec && { !("drove" in _e) }) then { _e set ["drove", time] };
        if (!isNull (_v getVariable ["AIC_towBy", grpNull]) && { !("tow" in _e) }) then { _e set ["tow", time] };
        if ("need" in _e && { alive _v } && { !("served" in _e) } && { ([_v] call AIC_fnc_vehicleNeeds) isEqualTo [] }) then {
            _e set ["served", time];
            _e set ["how", switch (true) do {
                case ("tow" in _e): { "towed" };
                case ("resupply" in _rec): { "point" };
                case ("sent" in _e): { "truck" };
                default { "other" };
            }];
        };
        if ("served" in _e && { !("back" in _e) } && { !((_rec getOrDefault ["task", ""]) in ["", "RESUPPLY", "TOW"]) } && { canMove _v }) then { _e set ["back", time] };
    } forEach _vehs;
    {
        _x params ["_t", "_side"];
        private _rec = [_t, _side call _fnc_cmd] call _fnc_recOf;
        private _target = _rec getOrDefault ["supplyTarget", objNull];
        if (!isNull _target) then {
            private _e = _seen getOrDefault [hashValue _target, createHashMap, true];
            if !("sent" in _e) then { _e set ["sent", time] };
            if (_target isKindOf "Air") then { _t setVariable ["AIC_T_out", true] };
        } else {
            // (home: it stands in the place it was given, and has got there)
            if (alive _t && { _t getVariable ["AIC_T_out", false] } && { _t getVariable ["AIC_vehPosted", false] }
                && { (_t distance2D ((_t getVariable ["AIC_vehPost", [[0, 0, 0]]]) select 0)) < 15 }) then { _t setVariable ["AIC_T_home", true] };
        };
    } forEach _trucks;
    if ((time - _start) > _next) then {
        { diag_log text format ["AIC_TEST|SOAKSTAT|%1 min|%2|%3", round (_next / 60), _x get "side", [_x] call AIC_T_needsText] } forEach _cmds;
        _next = _next + 120;
    };
    (time - _tFile) > _dur - 20
};

// --- the numbers --------------------------------------------------------------------------------------------
removeMissionEventHandler ["EntityKilled", _killLog];
private _fnc_mid = {
    params ["_l"];
    if (_l isEqualTo []) exitWith { "-" };
    _l sort true;
    format ["%1 s", _l select floor (count _l / 2)]
};
private _atBase = [0, 0];   // vehicles at the bases that lacked something, those served
private _points = 0;
private _towed = 0;
private _helis = [0, 0];    // served by a truck, trucks back at their place
{
    private _c = _x;
    private _side = _c get "side";
    private _es = (_vehs select { (_x select 1) isEqualTo _side }) apply { [_x select 0, _x select 2, _seen getOrDefault [hashValue (_x select 0), createHashMap]] };
    private _short = _es select { "need" in (_x select 2) };
    private _got = _short select { "served" in (_x select 2) };
    private _fnc_count = { params ["_list", "_key"]; { _key in (_x select 2) } count _list };
    private _fnc_how = { params ["_w"]; { ((_x select 2) getOrDefault ["how", ""]) isEqualTo _w } count _got };
    private _fnc_secs = { params ["_list", "_key"]; [_list apply { round (((_x select 2) get _key) - ((_x select 2) get "need")) }] call _fnc_mid };
    private _back = _got select { "back" in (_x select 2) };
    [format ["vehicles_%1", _side], format ["%1 of %2 lacked something; %3 drove to a point, %4 had a truck sent, %5 a tower", count _short, count _es, [_short, "drove"] call _fnc_count, [_short, "sent"] call _fnc_count, [_short, "tow"] call _fnc_count]] call _fnc_result;
    [format ["served_%1", _side], format ["%1: at a point %2, by a truck %3, towed home %4, otherwise %5; after %6 (the middle one); back on their task %7, after %8; lost before %9", count _got,
        ["point"] call _fnc_how, ["truck"] call _fnc_how, ["towed"] call _fnc_how, ["other"] call _fnc_how, [_got, "served"] call _fnc_secs, count _back, [_back, "back"] call _fnc_secs,
        { !alive (_x select 0) && { !("served" in (_x select 2)) } } count _short]] call _fnc_result;
    // those who never got it, and why
    private _pts = [_c] call AIC_fnc_supplyPoints;
    {
        _x params ["_v", "_where", "_e"];
        private _rec = [_v, _c] call _fnc_recOf;
        private _needs = [_v] call AIC_fnc_vehicleNeeds;
        private _base = [_c, [_c, getPosATL _v] call AIC_fnc_nearestBase] call AIC_fnc_getObjective;
        [format ["waits_%1", _side], format ["%1 (%2) needs %3 for %4 s: task %5, last contact %6 s ago, can move %7, crew %8, %9 m from its base, %10 points for it within 4 km, enemy within 400 m %11, set out %12, truck sent %13, tower %14",
            typeOf _v, _where, _needs joinString "+", round (time - (_e get "need")), _rec getOrDefault ["task", "-"], round (time - (_rec getOrDefault ["lastEngaged", _start])), canMove _v, { alive _x } count (crew _v),
            round (_v distance2D (_base getOrDefault ["pos", [0, 0, 0]])), { ((_x select 0) distance2D _v) < 4000 && { ((_x select 1) arrayIntersect _needs) isNotEqualTo [] } } count _pts,
            ([_c, getPosATL _v, 400] call AIC_fnc_nearestThreat) isNotEqualTo [], "drove" in _e, "sent" in _e, "tow" in _e]] call _fnc_result;
    } forEach (_short select { alive (_x select 0) && { !("served" in (_x select 2)) } });
    [format ["needs_%1", _side], [_c] call AIC_T_needsText] call _fnc_result;
    [format ["wounded_%1", _side], [_c] call AIC_T_woundedText] call _fnc_result;
    private _heli = ((_es select { (_x select 1) isEqualTo "heli" }) select 0) select 2;
    private _out = (_trucks select { (_x select 1) isEqualTo _side && { (_x select 0) getVariable ["AIC_T_out", false] } }) apply { _x select 0 };
    private _home = { _x getVariable ["AIC_T_home", false] } count _out;
    [format ["helicopter_%1", _side], format ["lacked something %1, truck sent %2, served %3 (%4); trucks that went to it %5, back at their place %6", "need" in _heli, "sent" in _heli, "served" in _heli, _heli getOrDefault ["how", "-"], count _out, _home]] call _fnc_result;
    _helis = [(_helis select 0) + parseNumber ((_heli getOrDefault ["how", ""]) isEqualTo "truck"), (_helis select 1) + _home];
    private _there = _short select { (_x select 1) isEqualTo "base" };
    _atBase = [(_atBase select 0) + count _there, (_atBase select 1) + ([_there, "served"] call _fnc_count)];
    _points = _points + (["point"] call _fnc_how);
    _towed = _towed + (["towed"] call _fnc_how);
} forEach _cmds;
[_id, (_atBase select 0) >= 8 && { (_atBase select 1) > 0.5 * (_atBase select 0) }, format ["of %1 vehicles at the bases that lacked something %2 got it", _atBase select 0, _atBase select 1]] call AIC_T_check;
[_id, _points > 0, format ["%1 vehicles drove to a point and were served there", _points]] call AIC_T_check;
[_id, _towed > 0, format ["%1 vehicles were towed home and repaired", _towed]] call AIC_T_check;
[_id, (_helis select 0) > 0 && { (_helis select 1) > 0 }, format ["%1 of 2 helicopters were served by trucks that came to them, %2 trucks went back to their place", _helis select 0, _helis select 1]] call AIC_T_check;
