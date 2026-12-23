// who gets which place in a garrison (setting "rolePosts", AIC_fnc_manRole): a real squad of eight with
// two machine guns to man, the threat in the east. Riflemen take the guns, a marksman or a rifleman
// stands sentry, the machine gunner and the man with the launcher look towards the threat.
// Then a gun is empty beside a machine gunner, with a rifleman 25 m farther away
private _id = "ROLES";
private _loc = (nearestLocations [[14000, 18700, 0], ["NameCity"], 3000]) param [0, locationNull];
if (isNull _loc) exitWith { [_id, "no town there on this map"] call AIC_T_skip };
private _c = locationPosition _loc;
_c = [_c select 0, _c select 1, 0];
private _on = [west, [["cacheDistance", 0], ["fortifyObjectives", false]]] call AIC_T_cmd;
private _fnc_diff = { params ["_a", "_b"]; abs (((_a - _b + 540) % 360) - 180) };

private _g = [west, _c, 8] call AIC_T_realSquad;
private _roles = (units _g) apply { [_x] call AIC_fnc_manRole };
[_id, _roles isEqualTo ["RIFLE", "RIFLE", "LAUNCHER", "MEDIC", "MG", "RIFLE", "RIFLE", "MARKSMAN"], format ["what the men of a squad are: %1", _roles]] call AIC_T_check;

private _guns = [60, 200] apply {
    private _p = [_c getPos [40, _x], 0, 30, 4, 0, 0.5, 0, [], [_c, _c]] call BIS_fnc_findSafePos;
    createVehicle ["B_HMG_01_high_F", [_p select 0, _p select 1, 0], [], 0, "NONE"]
};
private _threat = _c getPos [700, 90];
[_g, _c, 150, _threat, true, 90] call AIC_fnc_garrisonBuildings;
private _fnc_who = {
    params ["_role"];
    private _i = (units _g) findIf { ([_x] call AIC_fnc_manRole) isEqualTo _role };
    (units _g) select _i
};
private _gunners = (units _g) select { alive (_x getVariable ["AIC_gunnerOf", objNull]) };
private _sentries = (units _g) select { _x getVariable ["AIC_sentry", false] };
{
    private _spot = _x getVariable ["AIC_buildingPos", []];
    diag_log text format ["AIC_TEST|%1|INFO|%2: gun %3, sentry %4, house %5, %6 m up, looks %7", _id, [_x] call AIC_fnc_manRole, _x in _gunners, _x in _sentries,
        typeOf (_x getVariable ["AIC_building", objNull]), if (_spot isEqualTo []) then { -1 } else { round (((AGLToASL _spot) select 2) - getTerrainHeightASL _spot) }, _x getVariable ["AIC_garrisonWatch", -1]];
} forEach (units _g);
[_id, count _gunners == 2 && { (_gunners findIf { ([_x] call AIC_fnc_manRole) isNotEqualTo "RIFLE" }) < 0 }, format ["at the guns: %1", _gunners apply { [_x] call AIC_fnc_manRole }]] call AIC_T_check;
[_id, _sentries isNotEqualTo [] && { (_sentries findIf { !(([_x] call AIC_fnc_manRole) in ["MARKSMAN", "RIFLE"]) }) < 0 }, format ["on watch: %1", _sentries apply { [_x] call AIC_fnc_manRole }]] call AIC_T_check;
private _front = ["MG", "LAUNCHER"] apply { [_x] call _fnc_who };
[_id, (_front findIf { private _w = _x getVariable ["AIC_garrisonWatch", -1]; _w < 0 || { ([_w, 90] call _fnc_diff) > 75 } }) < 0,
    format ["machine gunner and launcher look %1 with the threat in the east", _front apply { _x getVariable ["AIC_garrisonWatch", -1] }]] call AIC_T_check;
{ deleteVehicle _x } forEach (_guns + units _g);
deleteGroup _g;

// --- the next man for an empty gun ------------------------------------------------------------------------------
private _obj = [_on, _c, text _loc, 200, 3, "LOCATION"] call AIC_fnc_addObjective;
_obj set ["owner", west];
private _g = [west, _c, 8] call AIC_T_realSquad;
sleep 1;
[_on] call AIC_fnc_registerGroups;
[_on] call AIC_fnc_updateGroups;
private _rec = (_on get "groupData") get (hashValue _g);
{ _rec set _x } forEach [["task", "DEFEND"], ["objective", _obj get "id"], ["taskPos", _c], ["home", _obj get "id"]];
private _gun = createVehicle ["B_HMG_01_high_F", _c getPos [30, 0], [], 0, "NONE"];
private _at = getPosATL _gun;
{ _x disableAI "MOVE"; _x setPosATL (_at getPos [90, 45 * _forEachIndex]) } forEach (units _g);
(["MG"] call _fnc_who) setPosATL (_at getPos [10, 0]);
private _rifle = (units _g) select 1;
_rifle setPosATL (_at getPos [35, 180]);
sleep 1;
private _man = [_on, _obj, _gun] call AIC_fnc_manGun;
[_id, _man isEqualTo _rifle, format ["an empty gun gets a %1 from %2 m, the machine gunner stood 10 m away", if (isNull _man) then { "nobody" } else { [_man] call AIC_fnc_manRole }, round (_man distance2D _at)]] call AIC_T_check;
deleteVehicle _gun;
