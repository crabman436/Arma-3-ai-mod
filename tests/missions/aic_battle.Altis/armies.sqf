// the two armies of the battle mission, shared by its tests (call compile
// preprocessFileLineNumbers): 113 BLUFOR groups at the main airfield, 102
// independent groups in Kavala. Sets AIC_B_west, AIC_B_town (the two centres),
// AIC_B_start (men per side) and AIC_B_men (code: living men of a side).
params ["_id"];
west setFriend [independent, 0];
independent setFriend [west, 0];

AIC_B_west = [14566, 16654, 0];
AIC_B_town = [3616, 13075, 0];
{
    _x params ["_name", "_pos", "_text"];
    private _m = createMarker [_name, _pos];
    _m setMarkerShape "ELLIPSE";
    _m setMarkerSize [600, 600];
    _m setMarkerText _text;
} forEach [["aic_base_west", AIC_B_west, "West base"], ["aic_obj_town_p5", AIC_B_town, "Kavala"]];

// --- the armies ----------------------------------------------------------------
// (places on a spiral round the centre, so every run starts from the same layout)
private _fnc_place = {
    params ["_centre", "_radius", "_i", "_n", "_room"];
    private _p = _centre getPos [_radius * sqrt ((_i + 0.5) / _n), _i * 137.508];
    private _q = [_p, 0, 120, _room, 0, 0.35, 0, [], [_p, _p]] call BIS_fnc_findSafePos;
    [_q select 0, _q select 1, 0]
};
// [class or men, groups, room needed (m)], air vehicles first: they need the most room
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
                private _g = ([_what, _at] call AIC_T_veh) select 1;
                if ((side _g) isNotEqualTo _side) then {
                    private _g2 = createGroup [_side, true];
                    (units _g) joinSilent _g2;
                };
            } else {
                [_side, _at, _what] call AIC_T_realSquad;
            };
        };
    } forEach _mix;
};
private _t0 = diag_tickTime;
[west, AIC_B_west, 850, [
    ["B_Heli_Transport_01_F", 6, 14], ["B_Heli_Transport_03_F", 4, 18], ["B_Heli_Attack_01_dynamicLoadout_F", 8, 14],
    ["B_APC_Wheeled_01_cannon_F", 8, 8], ["B_MRAP_01_hmg_F", 14, 7], ["B_Truck_01_transport_F", 10, 8],
    [12, 10, 3], [8, 45, 3], [4, 8, 3]
]] call _fnc_army;
[independent, [3661, 13256, 0], 600, [
    ["I_APC_Wheeled_03_cannon_F", 14, 7], ["I_MRAP_03_hmg_F", 20, 6], ["I_Mortar_01_F", 3, 4],
    [10, 5, 2], [8, 25, 2], [4, 19, 2], [2, 16, 2]
]] call _fnc_army;
// (men of parked squads the commander stored as data are alive too: AIC_fnc_cacheGroup)
AIC_B_stored = {
    params ["_s"];
    private _n = 0;
    { _n = _n + count (_x getOrDefault ["cache", []]); } forEach values (([_s] call AIC_fnc_getCommander) getOrDefault ["groupData", createHashMap]);
    _n
};
AIC_B_men = { params ["_s"]; ({ alive _x && { side group _x isEqualTo _s } } count allUnits) + ([_s] call AIC_B_stored) };
AIC_B_start = [west, independent] apply { [_x] call AIC_B_men };
diag_log text format ["AIC_TEST|%1|INFO|spawned %2 west groups (%3 men), %4 independent groups (%5 men), %6 vehicles in %7 s", _id,
    count groups west, AIC_B_start select 0, count groups independent, AIC_B_start select 1, count vehicles, round (diag_tickTime - _t0)];
