/*
    Function: AIC_fnc_staticClasses

    Description:
        The static weapons a commander's side can set up, by role, from the
        loaded config (server). The faction is the one most of the
        commander's group leaders belong to, so a modded army gets its own
        guns. Every public (scope 2) "StaticWeapon" of that faction is
        sorted by what its own magazines fire (names tell nothing in other
        mods):
          "AA"  - missiles made for aircraft (CfgAmmo airLock 2, or the gun's
                  own "threat" is highest against air); behind them the
                  anti-aircraft cannons (exploding bullets)
          "AT"  - other missiles and rockets, and shells of a gun whose
                  "threat" is highest against armour (recoilless guns)
          "GMG" - other shells, up to the size of a grenade
          "HMG" - bullets. High tripods first (they fire over sandbags), low
                  ones last
        Left out: mortars and other artillery (artilleryScanner 1), field
        howitzers, drones, and what hurts nobody (AIC_fnc_isCombatMag):
        searchlights, radars, designators.
        A role the faction has nothing for falls back to the vanilla gun of
        the side (B_ / O_ / I_ HMG_01_high, GMG_01_high, static_AT,
        static_AA), if that class exists. Cached per faction in AIC_ns
        "staticClasses".

    Parameters:
        0: HASHMAP - commander

    Returns:
        HASHMAP - role -> array of class names (a role may be empty)

    Example:
        private _hmg = selectRandom (([_cmd] call AIC_fnc_staticClasses) get "HMG");
*/

params [["_cmd", createHashMap, [createHashMap]]];

private _side = _cmd getOrDefault ["side", sideUnknown];
private _empty = createHashMapFromArray [["HMG", []], ["GMG", []], ["AT", []], ["AA", []]];
if (isNil "AIC_ns") exitWith { _empty };

// the faction most leaders belong to
private _count = createHashMap;
{
    private _f = faction (leader _x);
    if (_f isNotEqualTo "") then { _count set [_f, (_count getOrDefault [_f, 0]) + 1]; };
} forEach ((_cmd getOrDefault ["groups", []]) select { !isNull _x && { alive leader _x } });
private _faction = "";
private _best = 0;
{ if (_y > _best) then { _best = _y; _faction = _x; }; } forEach _count;

private _cache = AIC_ns getOrDefault ["staticClasses", createHashMap];
AIC_ns set ["staticClasses", _cache];
private _key = format ["%1|%2", _side, _faction];
if (_key in _cache) exitWith { _cache get _key };

private _roles = createHashMapFromArray [["HMG", []], ["GMG", []], ["AT", []], ["AA", []]];
if (_faction isNotEqualTo "") then {
    private _ammoRoot = configFile >> "CfgAmmo";
    private _cannons = [];
    private _cfgs = "getNumber (_x >> 'scope') == 2 && { getText (_x >> 'faction') == _faction } && { (configName _x) isKindOf 'StaticWeapon' }"
        configClasses (configFile >> "CfgVehicles");
    {
        private _cls = configName _x;
        if (getNumber (_x >> "artilleryScanner") == 1 || { getNumber (_x >> "isUav") == 1 }) then { continue };
        // the ammunition of its magazines that hurts somebody
        private _mags = [];
        { _mags append getArray (_x >> "magazines"); } forEach ("true" configClasses (_x >> "Turrets"));
        private _ammo = (_mags select { [_x] call AIC_fnc_isCombatMag }) apply { _ammoRoot >> getText (configFile >> "CfgMagazines" >> _x >> "ammo") };
        if (_ammo isEqualTo []) then { continue };
        private _sims = _ammo apply { toLowerANSI getText (_x >> "simulation") };
        // [soft, armour, air]: what the gun is for
        (getArray (_x >> "threat")) params [["_soft", 0, [0]], ["_armour", 0, [0]], ["_air", 0, [0]]];
        private _forAir = _air >= 0.7 && { _air > _soft } && { _air > _armour };
        private _role = call {
            if ((_ammo findIf { getNumber (_x >> "airLock") >= 2 }) >= 0) exitWith { "AA" };
            if ("shotmissile" in _sims || { "shotrocket" in _sims }) exitWith { ["AT", "AA"] select _forAir };
            private _shells = _ammo select { (toLowerANSI getText (_x >> "simulation")) isNotEqualTo "shotbullet" };
            if (_shells isNotEqualTo []) exitWith {
                if (_armour >= 0.9 && { _armour > _soft }) exitWith { "AT" };
                // a field gun is no post behind sandbags
                ["GMG", ""] select ((_shells findIf { getNumber (_x >> "hit") >= 150 || { getNumber (_x >> "indirectHitRange") >= 12 } }) >= 0)
            };
            if (_forAir || { (_ammo findIf { getNumber (_x >> "indirectHit") >= 10 }) >= 0 }) exitWith { "CANNON" };
            "HMG"
        };
        switch (_role) do {
            case "": {};
            case "CANNON": { _cannons pushBack _cls; };
            default { (_roles get _role) pushBack _cls; };
        };
    } forEach _cfgs;
    // high tripods first: they fire over a sandbag wall, one on a low tripod does not
    {
        private _l = _roles get _x;
        private _high = _l select { "high" in (toLowerANSI _x) };
        private _low = (_l - _high) select { "low" in (toLowerANSI _x) || { "mini" in (toLowerANSI _x) } };
        _roles set [_x, _high + (_l - _high - _low) + _low];
    } forEach ["HMG", "GMG"];
    (_roles get "AA") append _cannons;
};

// vanilla fallback of the side
private _p = ["B", "O", "I", "C"] param [[west, east, independent, civilian] find _side, ""];
if (_p isNotEqualTo "C" && { _p isNotEqualTo "" }) then {
    {
        _x params ["_role", "_cls"];
        if ((_roles get _role) isEqualTo [] && { isClass (configFile >> "CfgVehicles" >> _cls) }) then {
            (_roles get _role) pushBack _cls;
        };
    } forEach [
        ["HMG", _p + "_HMG_01_high_F"], ["GMG", _p + "_GMG_01_high_F"],
        ["AT", _p + "_static_AT_F"], ["AA", _p + "_static_AA_F"]
    ];
};

_cache set [_key, _roles];
["staticClasses: %1 (%2) HMG %3, GMG %4, AT %5, AA %6", [_side, _faction,
    count (_roles get "HMG"), count (_roles get "GMG"), count (_roles get "AT"), count (_roles get "AA")]] call AIC_fnc_log;
_roles
