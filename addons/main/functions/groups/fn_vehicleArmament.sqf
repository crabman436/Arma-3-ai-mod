/*
 * Name: AIC_fnc_vehicleArmament
 * Description:
 *   How heavily a vehicle is armed, from its real weapons
 *   (AIC_fnc_vehicleWeapons: horns, smoke, flares, ... ignored), once per
 *   vehicle class (cached in AIC_ns "armamentClasses"):
 *     0 - unarmed (truck, car, transport helicopter without guns)
 *     1 - machine guns only (door gunners, a roof MG)
 *     2 - a cannon, grenade launcher (GMG), rockets or missiles, or any tracked vehicle
 *   The one armament rule shared by AIC_fnc_findTransport (unarmed and
 *   lightly armed vehicles are taken for rides first), AIC_fnc_updateGroups
 *   (a group that only crews unarmed vehicles is transport-only) and
 *   AIC_fnc_supportCycle (machine-gun helicopters are transports, not CAS).
 *
 * Parameters:
 *   0: OBJECT - vehicle
 *
 * Returns:
 *   NUMBER - 0, 1 or 2 (0 for objNull)
 *
 * Example:
 *   if (([_veh] call AIC_fnc_vehicleArmament) < 2) then { ... };
 */

params [["_veh", objNull, [objNull]]];

if (isNull _veh) exitWith {0};

// the weapons come from the class: looked up once per class (AIC_ns "armamentClasses")
if (isNil "AIC_ns") then {call AIC_fnc_preInit};
private _cache = AIC_ns getOrDefault ["armamentClasses", createHashMap];
AIC_ns set ["armamentClasses", _cache];
private _class = typeOf _veh;
if (_class in _cache) exitWith {_cache get _class};

private _level = [0, 2] select (_veh isKindOf "Tank");
{
    private _wCfg = configFile >> "CfgWeapons" >> _x;
    private _sound = toLowerANSI getText (_wCfg >> "nameSound");
    private _wLow = toLowerANSI _x;
    private _dLow = toLowerANSI getText (_wCfg >> "displayName");
    private _heavy = _sound in ["cannon", "rockets", "missiles", "grenade", "gmg"]
        || {(_wLow find "gmg") >= 0}
        || {(_dLow find "gmg") >= 0}
        || {(_dLow find "grenade") >= 0}
        || {
            (getArray (_wCfg >> "magazines")) findIf {
                private _ammo = getText (configFile >> "CfgMagazines" >> _x >> "ammo");
                private _aCfg = configFile >> "CfgAmmo" >> _ammo;
                getNumber (_aCfg >> "explosive") > 0 && {getNumber (_aCfg >> "indirectHit") > 2}
            } >= 0
        };
    _level = _level max ([1, 2] select _heavy);
} forEach ([_veh, false] call AIC_fnc_vehicleWeapons);

_cache set [_class, _level];
_level
