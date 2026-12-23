/*
 * Name: AIC_fnc_magKind
 * Description:
 *   What a magazine does, read from its ammunition and not from its name, so
 *   that it holds for the ammunition of other mods too:
 *     "SMOKE"  - smoke (the shell itself, or what it lets go)
 *     "ILLUM"  - illumination, visible or infrared
 *     "MINE"   - lays mines and nothing else
 *     "GUIDED" - needs a laser on the target, or a shell that lets a guided
 *                missile go
 *     "NONE"   - hurts nobody: countermeasures, laser rangefinders, the
 *                placeholders of switches and jammers, "fake" ammunition
 *     "LETHAL" - everything else that does damage
 *   Looks at CfgAmmo "simulation", "hit", "indirectHit", "laserLock" and
 *   follows "submunitionAmmo" two steps down. One answer per class (AIC_ns
 *   "magKinds").
 *
 * Parameters:
 *   0: STRING - magazine class name
 *
 * Returns:
 *   STRING - see above ("NONE" for an unknown magazine)
 *
 * Example:
 *   private _isSmoke = ([_mag] call AIC_fnc_magKind) isEqualTo "SMOKE";
 */

params [["_mag", "", [""]]];

if (_mag isEqualTo "") exitWith { "NONE" };
if (isNil "AIC_ns") then { call AIC_fnc_preInit; };
private _cache = AIC_ns getOrDefault ["magKinds", createHashMap, true];
private _known = _cache get _mag;
if (!isNil "_known") exitWith { _known };

private _root = configFile >> "CfgAmmo";
private _ammo = getText (configFile >> "CfgMagazines" >> _mag >> "ammo");
private _soft = "";    // "SMOKE" or "ILLUM": something of it does that ...
private _blast = false; // ... but it bursts as well, or lets go something that does: no smoke shell
private _frontier = [_ammo];
private _kind = "";
private _hurts = false;
private _guided = false;
private _mines = 0;
private _others = 0;

for "_depth" from 0 to 2 do {
    private _next = [];
    {
        private _cfg = _root >> _x;
        if (_x isEqualTo "" || { !isClass _cfg }) then { continue };
        private _sim = toLowerANSI getText (_cfg >> "simulation");
        private _low = toLowerANSI _x;
        if ((_depth == 0 && { _sim in ["shotcm", "laserdesignate"] })
            || { (_low find "fake") >= 0 && { (_low find "ammo") >= 0 } }) then { _kind = "NONE"; break };
        if (_sim in ["shotsmoke", "shotsmokex"]) then { _soft = "SMOKE"; continue };
        if (_sim isEqualTo "shotilluminating") then { _soft = "ILLUM"; continue };
        if (getNumber (_cfg >> "indirectHit") > 10) then { _blast = true; };
        if (getNumber (_cfg >> "laserLock") > 0 || { _depth > 0 && { _sim isEqualTo "shotmissile" } }) then { _guided = true; };
        if (getNumber (_cfg >> "hit") > 0 || { getNumber (_cfg >> "indirectHit") > 0 }) then { _hurts = true; };

        private _sub = _cfg >> "submunitionAmmo";
        private _subs = [[getText _sub], getArray _sub] select (isArray _sub);
        _subs = _subs select { _x isEqualType "" && { _x isNotEqualTo "" } };
        if (_subs isEqualTo []) then {
            // the last of the chain says what stays on the ground
            if (_sim in ["shotmine", "shotboundingmine", "shotdirectionalbomb", "shottimebomb"]) then {
                _mines = _mines + 1;
            } else {
                _others = _others + 1;
            };
        } else {
            _next append _subs;
        };
    } forEach _frontier;
    if (_kind isNotEqualTo "" || { _next isEqualTo [] }) then { break };
    // (deeper than two steps: not mines only)
    if (_depth == 2) then { _others = _others + 1; };
    _frontier = _next;
};

if (_kind isEqualTo "") then {
    _kind = call {
        if (_soft isNotEqualTo "" && { !_blast }) exitWith { _soft };
        if (_mines > 0 && { _others == 0 }) exitWith { "MINE" };
        if (!_hurts) exitWith { "NONE" };
        ["LETHAL", "GUIDED"] select _guided
    };
};

_cache set [_mag, _kind];
_kind
