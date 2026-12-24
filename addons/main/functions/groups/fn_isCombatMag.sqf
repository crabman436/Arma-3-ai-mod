/*
 * Name: AIC_fnc_isCombatMag
 * Description:
 *   Checks whether a magazine class holds lethal combat ammunition. Returns
 *   false for empty names or magazines whose lowercase class name contains
 *   smoke, flare, chaff, or laserbatteries, or whose ammunition hurts nobody
 *   (AIC_fnc_magKind "SMOKE", "ILLUM" or "NONE"). Otherwise resolves
 *   CfgMagazines >> _mag >> "ammo" and checks CfgAmmo for hit > 0 or
 *   indirectHit > 0, following submunitionAmmo (string or array of strings,
 *   skipping empty/non-string entries) up to depth 2. With optional
 *   _groundOnly true, ammo classes with airLock >= 2 (air-to-air-only
 *   missiles) are skipped.
 *
 * Parameters:
 *   0: STRING - magazine class name
 *   1: BOOL   - (optional) exclude air-to-air-only ordnance (airLock >= 2), default false
 *
 * Returns:
 *   BOOL - true if the magazine resolves to lethal combat ammo
 *
 * Example:
 *   if ([_mag] call AIC_fnc_isCombatMag) then { ... };
 *   if ([_mag, true] call AIC_fnc_isCombatMag) then { ... };
 */

params [["_mag", "", [""]], ["_groundOnly", false, [false]]];

if (_mag isEqualTo "") exitWith { false };
// (asked for every magazine of every vehicle in every cycle: one answer per class)
if (isNil "AIC_ns") then { call AIC_fnc_preInit; };
private _cache = AIC_ns getOrDefault [["combatMagClasses", "combatMagGroundClasses"] select _groundOnly, createHashMap, true];
if (_mag in _cache) exitWith { _cache get _mag };
private _cmWords = ["smoke", "flare", "chaff", "laserbatteries"];
private _mLow = toLowerANSI _mag;
if ((_cmWords findIf { (_mLow find _x) >= 0 }) >= 0 || { ([_mag] call AIC_fnc_magKind) in ["SMOKE", "ILLUM", "NONE"] }) exitWith {
    _cache set [_mag, false];
    false
};

private _ammo = getText (configFile >> "CfgMagazines" >> _mag >> "ammo");
if (_ammo isEqualTo "") exitWith { _cache set [_mag, false]; false };

private _ammoRoot = configFile >> "CfgAmmo";
private _visited = createHashMap;
private _frontier = [_ammo];
private _lethal = false;

for "_depth" from 0 to 2 do {
    if (_frontier isEqualTo []) then { break; };
    private _next = [];
    {
        private _key = toLowerANSI _x;
        if !(_key in _visited) then {
            _visited set [_key, true];
            private _aCfg = _ammoRoot >> _x;
            if (isClass _aCfg) then {
                if (_groundOnly && { (getNumber (_aCfg >> "airLock")) >= 2 }) then { continue };
                if ((getNumber (_aCfg >> "hit")) > 0 || { (getNumber (_aCfg >> "indirectHit")) > 0 }) then {
                    _lethal = true;
                    break;
                };
                if (_depth < 2) then {
                    private _sub = _aCfg >> "submunitionAmmo";
                    if (isText _sub) then {
                        private _s = getText _sub;
                        if (_s isNotEqualTo "") then { _next pushBack _s; };
                    } else {
                        if (isArray _sub) then {
                            {
                                if (_x isEqualType "" && { _x isNotEqualTo "" }) then {
                                    _next pushBack _x;
                                };
                            } forEach (getArray _sub);
                        };
                    };
                };
            };
        };
    } forEach _frontier;
    if (_lethal) then { break; };
    _frontier = _next;
};

_cache set [_mag, _lethal];
_lethal
