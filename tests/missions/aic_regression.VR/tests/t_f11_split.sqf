// F11: groups split off by AIC_fnc_splitPassengers keep AIC_noDynSim / AIC_keep
private _id = "F11";
private _c = [east] call AIC_T_cmd;

// path 1: a truck crew with a squad riding in the back
private _vc = ["O_Truck_02_transport_F", [600, -300] call AIC_T_at] call AIC_T_veh;
_vc params ["_truck", "_g"];
for "_i" from 1 to 6 do {
    private _p = _g createUnit ["O_Soldier_F", getPosATL _truck, [], 5, "NONE"];
    _p moveInCargo _truck;
};
_g setVariable ["AIC_noDynSim", true];
_g setVariable ["AIC_keep", true];

// path 2: one group driving two unarmed trucks (and one man on foot)
private _v1 = ["O_Truck_02_transport_F", [900, -300] call AIC_T_at] call AIC_T_veh;
private _v2 = ["O_Truck_02_transport_F", [900, -350] call AIC_T_at] call AIC_T_veh;
private _g2 = _v1 select 1;
(units (_v2 select 1)) joinSilent _g2;
_g2 createUnit ["O_Soldier_F", getPosATL (_v1 select 0), [], 5, "NONE"];
_g2 setVariable ["AIC_noDynSim", true];
_g2 setVariable ["AIC_keep", true];
sleep 1;
[_id, ({ (_truck getCargoIndex _x) >= 0 } count units _g) == 6, "setup: 6 passengers in the truck"] call AIC_T_check;

private _before = allGroups;
private _created = [_c, [_g, _g2]] call AIC_fnc_splitPassengers;
private _new = allGroups - _before;
[_id, count _new >= 2, format ["two groups split off (passengers, second truck): %1", count _new]] call AIC_T_check;
{
    [_id, (_x getVariable ["AIC_noDynSim", false]) && { _x getVariable ["AIC_keep", false] },
        format ["new group %1 (%2 men) inherits AIC_noDynSim and AIC_keep", groupId _x, count units _x]] call AIC_T_check;
} forEach _new;

// without the flags the new groups have none; groups that opted out of
// splitting or of command stay whole
private _fnc_loaded = {
    params ["_x0"];
    (["O_Truck_02_transport_F", [_x0, -600] call AIC_T_at] call AIC_T_veh) params ["_v", "_lg"];
    for "_i" from 1 to 4 do { (_lg createUnit ["O_Soldier_F", getPosATL _v, [], 5, "NONE"]) moveInCargo _v; };
    _lg
};
private _plain = [600] call _fnc_loaded;
private _noSplit = [700] call _fnc_loaded;
private _excl = [800] call _fnc_loaded;
_noSplit setVariable ["AIC_noSplit", true];
_excl setVariable ["AIC_exclude", true];
sleep 1;
private _sizes = [_noSplit, _excl] apply { count units _x };
_before = allGroups;
[_c, [_plain, _noSplit, _excl]] call AIC_fnc_splitPassengers;
_new = allGroups - _before;
[_id, count _new == 1 && { !((_new select 0) getVariable ["AIC_noDynSim", false]) } && { !((_new select 0) getVariable ["AIC_keep", false]) },
    format ["a group without the flags is split into one without them (%1 new)", count _new]] call AIC_T_check;
[_id, ([_noSplit, _excl] apply { count units _x }) isEqualTo _sizes, "groups with AIC_noSplit or AIC_exclude stay whole"] call AIC_T_check;

// a new team gets the hash of a deleted group (the engine reuses them), but not the part that one had in an assault
private _squad = [east, [1000, -300] call AIC_T_at, 8] call AIC_T_squad;
sleep 0.5;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _roles = createHashMap;
private _dead = [];
for "_i" from 1 to 5 do { _dead pushBack (createGroup east) };
{ _roles set [hashValue _x, "RESERVE"]; deleteGroup _x; } forEach _dead;
(_c getOrDefault ["assaults", createHashMap, true]) set ["F11_ROLES", createHashMapFromArray [["roles", _roles]]];
private _hashes = keys _roles;
private _teams = [_c, _squad, 2] call AIC_fnc_splitGroup;
private _reused = _teams select { (hashValue _x) in _hashes };
(_c get "assaults") deleteAt "F11_ROLES";
if (_reused isEqualTo []) then {
    [_id, format ["the new team did not get the hash of a deleted group (%1 teams)", count _teams]] call AIC_T_skip;
} else {
    [_id, (_reused findIf { (hashValue _x) in _roles }) < 0, "a new team does not take over a dead group's part in an assault"] call AIC_T_check;
};
