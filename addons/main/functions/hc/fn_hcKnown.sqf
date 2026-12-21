/*
    Function: AIC_fnc_hcKnown

    Description:
        What the headless clients last reported about the groups they run
        (AIC_fnc_hcReport): HashMap group hash -> [rows, nearest enemy] over
        all clients whose report is younger than AIC_HC_STALE s. Rows are in
        nearTargets form with the last-seen time appended. Empty without
        headless clients. Build it once per use (AIC_fnc_gatherIntel builds
        it once per cycle). The merge is cached for one second of game time
        ("hcKnownCache"); callers must not change it.

    Parameters:
        None

    Returns:
        HASHMAP - group hash -> [rows, nearest enemy]

    Example:
        private _known = [] call AIC_fnc_hcKnown;
*/

#include "\z\aic\addons\main\script_component.hpp"

if (isNil "AIC_ns") exitWith { createHashMap };

private _hcs = [] call AIC_fnc_hcOwners;
private _c = AIC_ns get "hcKnownCache";
if (
    !isNil "_c"
    && { _c isEqualType [] }
    && { count _c >= 3 }
    && { (_c select 0) isEqualType 0 }
    && { typeName (_c select 1) isEqualTo "HASHMAP" }
    && { (_c select 2) isEqualTo _hcs }
    && { time >= (_c select 0) }
    && { (time - (_c select 0)) < 1 }
) exitWith { _c select 1 };

private _intel = AIC_ns get "hcIntel";
if (isNil "_intel" || { !(typeName _intel isEqualTo "HASHMAP") }) then {
    _intel = createHashMap;
    AIC_ns set ["hcIntel", _intel];
} else {
    private _deadIntel = (keys _intel) select { !(_x in _hcs) };
    if (_deadIntel isNotEqualTo []) then {
        { _intel deleteAt _x; } forEach _deadIntel;
    };
};
private _stats = AIC_ns get "hcStats";
if (!isNil "_stats" && { typeName _stats isEqualTo "HASHMAP" }) then {
    private _deadStats = (keys _stats) select { !(_x in _hcs) };
    if (_deadStats isNotEqualTo []) then {
        { _stats deleteAt _x; } forEach _deadStats;
    };
};

// oldest first, so a group that moved between clients keeps its newest report
private _fresh = (values _intel) select { (time - (_x select 0)) <= AIC_HC_STALE };
private _order = [];
{ _order pushBack [_x select 0, _forEachIndex]; } forEach _fresh;
_order sort true;
private _all = createHashMap;
{ _all merge [(_fresh select (_x select 1)) select 1, true]; } forEach _order;
AIC_ns set ["hcKnownCache", [time, _all, +_hcs]];
_all
