/*
    Function: AIC_fnc_artilleryMagScore

    Description:
        Scores an artillery magazine for a fire mission of a kind: "HE"
        (default) HE-like magazines first, never smoke / illumination /
        flares / mines / laser-guided or guided rounds or an atomic shell
        (score -1); "SMOKE" only smoke rounds; "ILLUM" only visible
        illumination rounds (flares; IR flares score -1). The name counts and
        what the ammunition does (AIC_fnc_magKind): the shells of other mods
        carry their factory numbers. The one magazine rule shared by
        AIC_fnc_supportCycle (which batteries can fire at all) and
        AIC_fnc_fireMission (which magazine to fire), so a battery picked by
        the first is never refused by the second.

    Parameters:
        0: STRING - magazine class name
        1: STRING - (optional) kind: "HE" (default), "SMOKE", "ILLUM"

    Returns:
        NUMBER - score (higher = better), -1 if the magazine must not be used

    Example:
        private _usable = (getArtilleryAmmo [_gun]) select { ([_x] call AIC_fnc_artilleryMagScore) >= 0 };
*/

params [["_mag", "", [""]], ["_kind", "HE", [""]]];

if (_mag isEqualTo "") exitWith { -1 };

if (isNil "AIC_ns") then { call AIC_fnc_preInit; };
private _cache = AIC_ns get "artilleryMagScores";
if (isNil "_cache") then {
    _cache = createHashMap;
    AIC_ns set ["artilleryMagScores", _cache];
};

_kind = toUpperANSI _kind;
if !(_kind in ["SMOKE", "ILLUM"]) then { _kind = "HE"; };
private _key = [_kind, _mag];
private _cached = _cache get _key;
if (!isNil "_cached") exitWith { _cached };

private _lower = toLowerANSI _mag;
private _tokens = _lower splitString "_";
private _does = [_mag] call AIC_fnc_magKind;
private _score = -1;
switch (_kind) do {
    case "SMOKE": {
        if (((_lower find "smoke") >= 0 || { _does isEqualTo "SMOKE" }) && { (["mine", "guided", "laser"] findIf { (_lower find _x) >= 0 }) < 0 }) then {
            _score = [1, 2] select ((_lower find "white") >= 0);
        };
    };
    case "ILLUM": {
        if (((_lower find "flare") >= 0 || { (_lower find "illum") >= 0 } || { _does isEqualTo "ILLUM" })
            && { (["mine", "guided", "laser"] findIf { (_lower find _x) >= 0 }) < 0 }
            && { !("ir" in _tokens || { "cir" in _tokens } || { (_lower find "flareir") >= 0 }) }) then {
            _score = 2;
        };
    };
    default {
        private _excluded = ["smoke", "flare", "illum", "mine", "laser", "guided", "_lg", "atmine", "apers", "demining"]
            findIf { (_lower find _x) >= 0 } >= 0;
        private _ammoCfg = configFile >> "CfgAmmo" >> getText (configFile >> "CfgMagazines" >> _mag >> "ammo");
        if (!_excluded && { !("lg" in _tokens) } && { _does isEqualTo "LETHAL" }
            && { getNumber (_ammoCfg >> "indirectHitRange") < 200 }) then {
            _score = 1;
            if ("he" in _tokens || { (_lower find "_he") >= 0 } || { (_lower find "he_") >= 0 }) then { _score = _score + 100; };
            if ("shells" in _tokens || { "rockets" in _tokens }) then { _score = _score + 50; };
            if ((_lower find "cluster") >= 0) then { _score = _score + 10; };
            _score = _score + ((getNumber (_ammoCfg >> "indirectHit")) min 200) / 10;
        };
    };
};

_cache set [_key, _score];
_score
