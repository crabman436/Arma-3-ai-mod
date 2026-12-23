/*
 * Name: AIC_fnc_vehicleType
 * Description:
 *   Group type a crewed vehicle stands for. The one decision tree shared by
 *   AIC_fnc_classifyGroup and AIC_fnc_groupPower, so classification and
 *   power estimate can never disagree:
 *     Plane                                  -> PLANE
 *     Helicopter / other Air                 -> HELI
 *     Ship                                   -> NAVAL
 *     artilleryScanner = 1                   -> ARTY
 *     StaticWeapon                           -> STATIC
 *     Wheeled_APC_F / Tracked_APC            -> MECH
 *     Tank the editor lists with the tanks   -> ARMOR
 *     Tank (APC / IFV subcategory or >= 6 seats) -> MECH
 *     other Tank                             -> ARMOR
 *     anything else                          -> MOTOR
 *
 * Parameters:
 *   0: OBJECT - vehicle
 *
 * Returns:
 *   STRING - "PLANE", "HELI", "NAVAL", "ARTY", "STATIC", "MECH", "ARMOR" or
 *            "MOTOR" ("MOTOR" for objNull)
 *
 * Example:
 *   private _vType = [objectParent player] call AIC_fnc_vehicleType;
 */

params [["_veh", objNull, [objNull]]];

if (isNull _veh) exitWith {"MOTOR"};

// the type comes from the class: looked up once per class (AIC_ns "vehicleTypeClasses")
if (isNil "AIC_ns") then {call AIC_fnc_preInit};
private _cache = AIC_ns getOrDefault ["vehicleTypeClasses", createHashMap];
AIC_ns set ["vehicleTypeClasses", _cache];
private _class = typeOf _veh;
if (_class in _cache) exitWith {_cache get _class};

private _cfg = configOf _veh;
private _type = call {
    if (_veh isKindOf "Plane") exitWith {"PLANE"};
    if (_veh isKindOf "Helicopter" || {_veh isKindOf "Air"}) exitWith {"HELI"};
    if (_veh isKindOf "Ship") exitWith {"NAVAL"};
    if (getNumber (_cfg >> "artilleryScanner") == 1) exitWith {"ARTY"};
    if (_veh isKindOf "StaticWeapon") exitWith {"STATIC"};
    if (_veh isKindOf "Wheeled_APC_F" || {_veh isKindOf "Tracked_APC"}) exitWith {"MECH"};
    if (_veh isKindOf "Tank") exitWith {
        // (the editor's own list or one of another mod: "rhs_EdSubcat_ifv", "CUP_EdSubCat_APC_...";
        // a tank with seats behind, like the Slammer, is still a tank)
        private _list = toLowerANSI getText (_cfg >> "editorSubcategory");
        if ("tank" in _list) exitWith {"ARMOR"};
        ["ARMOR", "MECH"] select (
            "_apc" in _list || {"_ifv" in _list}
            || {getNumber (_cfg >> "transportSoldier") >= 6}
        )
    };
    "MOTOR"
};
_cache set [_class, _type];
_type
