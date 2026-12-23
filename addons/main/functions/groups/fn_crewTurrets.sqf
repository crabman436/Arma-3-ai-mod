/*
 * Name: AIC_fnc_crewTurrets
 * Description:
 *   The turrets of a vehicle that belong to its crew: every ordinary turret,
 *   and those seats to fire from ("person turrets") that the game mans when
 *   it gives the vehicle a crew. That mark alone does not make a passenger's
 *   seat: the commanders of the Marshall, the Slammer and others have it,
 *   and the gunner of the BTR-K, because they can turn out and use their
 *   rifle. The real seats for passengers say "dontCreateAI" in the config.
 *   Kept per vehicle class (AIC_ns "crewTurretClasses"); the lists of
 *   older versions, "turretPathsClasses", come along with a saved game and lack
 *   the gun of the BTR-K).
 *
 * Parameters:
 *   0: OBJECT - vehicle
 *
 * Returns:
 *   ARRAY - turret paths, the driver's [-1] first (the kept list itself:
 *           do not change it)
 *
 * Example:
 *   private _guns = ([_veh] call AIC_fnc_crewTurrets) select { (_veh weaponsTurret _x) isNotEqualTo [] };
 */

params [["_veh", objNull, [objNull]]];

if (isNull _veh) exitWith { [[-1]] };

if (isNil "AIC_ns") then { call AIC_fnc_preInit; };
private _cache = AIC_ns get "crewTurretClasses";
if (isNil "_cache") then {
    _cache = createHashMap;
    AIC_ns set ["crewTurretClasses", _cache];
};
private _class = typeOf _veh;
if (_class in _cache) exitWith { _cache get _class };

private _plain = allTurrets [_veh, false];
private _paths = [[-1]] + ((allTurrets [_veh, true]) select {
    _x in _plain || {
        private _cfg = configOf _veh;
        // (a path counts the turrets a class lists itself, not those it only inherits, as in BIS_fnc_turretConfig)
        { _cfg = ("true" configClasses (_cfg >> "Turrets")) param [_x, configNull] } forEach _x;
        !isNull _cfg && { getNumber (_cfg >> "dontCreateAI") != 1 }
    }
});
_cache set [_class, _paths];
_paths
