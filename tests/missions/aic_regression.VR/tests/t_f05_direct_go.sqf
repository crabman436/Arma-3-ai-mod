// F05: direct-GO assaults initialize goTime and advance their overwatch push timer
#include "\z\aic\addons\main\script_component.hpp"

private _id = "F05";
private _objPos = [0, 0] call AIC_T_at;
private _inf = [west, [0, -1000] call AIC_T_at, 6] call AIC_T_squad;
private _apc = (["B_APC_Wheeled_01_cannon_F", [50, -1000] call AIC_T_at] call AIC_T_veh) select 1;
sleep 0.5;

private _c = [west, [
    ["stagedAssaults", true], ["useArtillery", false], ["useAir", false],
    ["jevEnabled", false], ["suppressiveFire", false]
]] call AIC_T_cmd;
private _obj = [_c, _objPos, "DirectGoObj", 150, 1, "MARKER"] call AIC_fnc_addObjective;
_obj set ["owner", east];
private _oid = _obj get "id";
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;

// block all 5 candidate assembly-area bearings so assaultFor goes straight to GO
private _stageDist = (150 * 0.5) + AIC_ASSAULT_STAGE;
_c set ["threats", [0, 45, -45, 90, -90] apply {
    createHashMapFromArray [["pos", _objPos getPos [_stageDist, 180 + _x]], ["power", 2], ["count", 1], ["contacts", []]]
}];

private _a = [_c, _inf, _objPos, _oid] call AIC_fnc_assaultFor;
[_id, (_a getOrDefault ["state", ""]) isEqualTo "GO" && { (_a getOrDefault ["stage", [1]]) isEqualTo [] },
    format ["direct-GO assault created in state %1", _a getOrDefault ["state", "-"]]] call AIC_T_check;
[_id, "goTime" in _a && { (_a get "goTime") isEqualType 0 } && { (_a get "goTime") > 0 },
    format ["goTime initialized at creation (%1)", _a getOrDefault ["goTime", -1]]] call AIC_T_check;

[_c, _inf, "ATTACK", _objPos, _oid, true] call AIC_fnc_issueOrder;
[_c, _apc, "ATTACK", _objPos, _oid, true] call AIC_fnc_issueOrder;
[_c] call AIC_fnc_assaultCycle;

private _gd = _c get "groupData";
private _roles = _a getOrDefault ["roles", createHashMap];
private _go0 = _a getOrDefault ["goTime", -1];
[_id, (_roles getOrDefault [hashValue _apc, ""]) isEqualTo "SBF" && { ((_gd get (hashValue _apc)) getOrDefault ["overwatch", false]) isEqualTo true },
    format ["APC assigned SBF overwatch (role %1)", _roles getOrDefault [hashValue _apc, "-"]]] call AIC_T_check;

sleep 0.5;
[_c] call AIC_fnc_assaultCycle;
[_id, (_a getOrDefault ["goTime", -1]) isEqualTo _go0, "goTime stays stable across cycles"] call AIC_T_check;

// age goTime past approach + 2 * push (without contactTime) while infantry stays alive
_a set ["goTime", time - (AIC_ASSAULT_APPROACH + 2 * AIC_ASSAULT_PUSH + 10)];
_a deleteAt "contactTime";
[_c] call AIC_fnc_assaultCycle;

[_id, (_a getOrDefault ["hasInf", true]) isEqualTo false
    && { (_roles getOrDefault [hashValue _apc, ""]) isEqualTo "ASSAULT" }
    && { !(((_gd get (hashValue _apc)) getOrDefault ["overwatch", true]) isEqualTo true) },
    format ["overwatch pushes after 2 * AIC_ASSAULT_PUSH (role %1, overwatch %2)",
        _roles getOrDefault [hashValue _apc, "-"], (_gd get (hashValue _apc)) getOrDefault ["overwatch", true]]] call AIC_T_check;
