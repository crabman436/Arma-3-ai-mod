// I05: per-vehicle loadout cache invalidation and refresh across same-class vehicles
private _id = "I05";
if !(isClass (configFile >> "CfgVehicles" >> "B_MRAP_01_hmg_F")
    && { isClass (configFile >> "CfgVehicles" >> "O_APC_Tracked_02_AA_F") }) exitWith {
    [_id, "missing B_MRAP_01_hmg_F or O_APC_Tracked_02_AA_F class"] call AIC_T_skip;
};

private _m1 = ["B_MRAP_01_hmg_F", [-400, 0] call AIC_T_at] call AIC_T_veh;
private _m2 = ["B_MRAP_01_hmg_F", [-420, 0] call AIC_T_at] call AIC_T_veh;
_m1 params ["_v1", "_g1"];
_m2 params ["_v2", "_g2"];
sleep 0.5;

private _w1 = [_v1, false] call AIC_fnc_vehicleWeapons;
private _a1 = [_v1] call AIC_fnc_vehicleArmament;
private _t2 = [_v2, false, true] call AIC_fnc_vehicleWeapons;
private _a2Before = [_v2] call AIC_fnc_vehicleArmament;
[_id, _w1 isNotEqualTo [] && { _a1 == 1 } && { _t2 isNotEqualTo [] } && { _a2Before == 1 },
    format ["setup: both B_MRAP_01_hmg_F armed (%1, level %2/%3)", _w1, _a1, _a2Before]] call AIC_T_check;

// strip turret weapons on second MRAP and verify per-instance differentiation
private _removedMrap = [];
{
    _x params ["_path", "_weps"];
    {
        _v2 removeWeaponTurret [_x, _path];
        _removedMrap pushBack [_x, _path];
    } forEach _weps;
} forEach _t2;

private _w1After = [_v1, false] call AIC_fnc_vehicleWeapons;
private _a1After = [_v1] call AIC_fnc_vehicleArmament;
private _w2Stripped = [_v2, false] call AIC_fnc_vehicleWeapons;
private _a2Stripped = [_v2] call AIC_fnc_vehicleArmament;
[_id, _w1After isEqualTo _w1 && { _a1After == 1 } && { _w2Stripped isEqualTo [] } && { _a2Stripped == 0 },
    format ["stripped MRAP differs per instance (v1=%1/%2, v2=%3/%4)", _w1After, _a1After, _w2Stripped, _a2Stripped]] call AIC_T_check;

// re-add weapon with addWeaponTurret and verify cache refresh
{
    _x params ["_wep", "_path"];
    _v2 addWeaponTurret [_wep, _path];
} forEach _removedMrap;

private _w2Restored = [_v2, false] call AIC_fnc_vehicleWeapons;
private _a2Restored = [_v2] call AIC_fnc_vehicleArmament;
[_id, _w2Restored isEqualTo _w1 && { _a2Restored == 1 },
    format ["addWeaponTurret refreshes vehicleWeapons/vehicleArmament cache (%1, level %2)", _w2Restored, _a2Restored]] call AIC_T_check;

// isAntiAir per-instance test on two O_APC_Tracked_02_AA_F
private _aaPair1 = ["O_APC_Tracked_02_AA_F", [-400, 60] call AIC_T_at] call AIC_T_veh;
private _aaPair2 = ["O_APC_Tracked_02_AA_F", [-420, 60] call AIC_T_at] call AIC_T_veh;
_aaPair1 params ["_aa1", "_aag1"];
_aaPair2 params ["_aa2", "_aag2"];
sleep 0.5;

private _aa1Before = [_aa1] call AIC_fnc_isAntiAir;
private _aa2Before = [_aa2] call AIC_fnc_isAntiAir;
[_id, _aa1Before && { _aa2Before },
    format ["setup: both O_APC_Tracked_02_AA_F report isAntiAir=true (%1/%2)", _aa1Before, _aa2Before]] call AIC_T_check;

private _aaTurrets2 = [_aa2, false, true] call AIC_fnc_vehicleWeapons;
{
    _x params ["_path", "_weps"];
    { _aa2 removeWeaponTurret [_x, _path]; } forEach _weps;
} forEach _aaTurrets2;

private _aa1After = [_aa1] call AIC_fnc_isAntiAir;
private _aa2After = [_aa2] call AIC_fnc_isAntiAir;
[_id, _aa1After && { !_aa2After },
    format ["isAntiAir differs per instance when turret weapons stripped (aa1=%1, aa2=%2)", _aa1After, _aa2After]] call AIC_T_check;

// an APC whose launcher could take anti-air missiles but carries anti-tank ones is no
// anti-air vehicle (the Gorgon, the Kamysh); one that lost its missiles stays one
private _launchers = [["I_APC_Wheeled_03_cannon_F", false], ["O_APC_Tracked_02_cannon_F", false], ["B_static_AT_F", false],
    ["B_static_AA_F", true], ["B_APC_Tracked_01_AA_F", true], ["I_LT_01_AA_F", true]];
{
    _x params ["_cls", "_want"];
    if !(isClass (configFile >> "CfgVehicles" >> _cls)) then { continue };
    private _v = createVehicle [_cls, [-440 - 20 * _forEachIndex, 60] call AIC_T_at, [], 0, "NONE"];
    private _is = [_v] call AIC_fnc_isAntiAir;
    [_id, _is isEqualTo _want, format ["%1 is %2an anti-air vehicle (%3)", _cls, ["not ", ""] select _want, _is]] call AIC_T_check;
    if (_want) then {
        _v setVehicleAmmo 0;
        _v setVariable ["AIC_weaponCache", nil];
        [_id, [_v] call AIC_fnc_isAntiAir, format ["%1 shot empty still is one", _cls]] call AIC_T_check;
    };
    deleteVehicle _v;
} forEach _launchers;

{
    _x params ["_veh", "_grp"];
    { deleteVehicle _x; } forEach (crew _veh);
    deleteVehicle _veh;
    if (!isNull _grp) then {
        if (local _grp) then {
            deleteGroup _grp;
        } else {
            _grp remoteExecCall ["deleteGroup", groupOwner _grp];
        };
    };
} forEach [[_v1, _g1], [_v2, _g2], [_aa1, _aag1], [_aa2, _aag2]];
