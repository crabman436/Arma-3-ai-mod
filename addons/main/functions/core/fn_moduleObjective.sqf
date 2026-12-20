/*
    Function: AIC_fnc_moduleObjective

    Description:
        Eden module function of AIC_ModuleObjective (server only).
        Normalises the module attributes on the logic ("Name", "Radius",
        "Priority", "Garrison" (number >= 0, 0 = auto) and "IsBase"
        (bool)), stores the logic in AIC_ns "objectiveModules" so that
        commanders created later pick it up (AIC_fnc_collectObjectives),
        and adds the objective to every existing commander (setting the
        record keys "garrison" and "isBase" from the module).

    Parameters:
        0: OBJECT - module logic
        1: ARRAY  - synchronised units (unused)
        2: BOOL   - activated

    Returns:
        BOOL - true

    Example:
        Called by the module framework.
*/

#include "\z\aic\addons\main\script_component.hpp"

params [["_logic", objNull, [objNull]], ["_units", [], [[]]], ["_activated", true, [true]]];

if (!isServer) exitWith { true };
if (isNull _logic || { !_activated }) exitWith { true };

if (isNil "AIC_ns") then { call AIC_fnc_preInit; };
private _objectiveModules = AIC_ns get "objectiveModules";

// --- normalise attributes (AIC_fnc_moduleAttr: the one rule every reader uses)
private _name = [_logic, "Name", ""] call AIC_fnc_moduleAttr;
private _autoName = false;
if (_name isEqualTo "") then {
    _name = format ["Objective %1", count _objectiveModules + 1];
    _autoName = true;
} else {
    _autoName = _logic getVariable ["AIC_autoName", false];
};

// 0 (or less) = the commander's "objectiveRadius" (AIC_fnc_addObjective)
private _radius = ([_logic, "Radius", 300] call AIC_fnc_moduleAttr) max 0;

private _priority = [_logic, "Priority", 2] call AIC_fnc_moduleAttr;
if (_priority <= 0) then { _priority = 1; };

private _garrison = ([_logic, "Garrison", 0] call AIC_fnc_moduleAttr) max 0;

private _isBase = [_logic, "IsBase", false] call AIC_fnc_moduleAttr;

_logic setVariable ["Name", _name];
if (_autoName) then { _logic setVariable ["AIC_autoName", true]; };
_logic setVariable ["Radius", _radius];
_logic setVariable ["Priority", _priority];
_logic setVariable ["Garrison", _garrison];
_logic setVariable ["IsBase", _isBase];

_objectiveModules pushBackUnique _logic;

// --- add to all running commanders
private _pos = getPosATL _logic;
{
    if (count _y > 0) then {
        private _cmd = _y;
        private _defRadius = [_cmd, "objectiveRadius"] call AIC_fnc_getSetting;
        if (_defRadius <= 0) then { _defRadius = [createHashMap, "objectiveRadius"] call AIC_fnc_getSetting; };
        private _existingHq = [_cmd, AIC_BASE_ID] call AIC_fnc_getObjective;
        private _hqPos = if (count _existingHq > 0) then {
            _existingHq getOrDefault ["pos", []]
        } else {
            _cmd getOrDefault ["hq", []]
        };
        private _hasHq = _hqPos isEqualType [] && { count _hqPos >= 2 } && { (_hqPos select 0) isEqualType 0 } && { (_hqPos select 1) isEqualType 0 };
        private _effRadius = if (_radius <= 0) then { _defRadius } else { _radius };
        if (
            _isBase
            && { _hasHq }
            && { (_pos distance2D _hqPos) <= ((_effRadius max (_defRadius min 300)) max 1) }
        ) then {
            private _hqObj = [_cmd, _hqPos, "HQ", _radius, _priority, "BASE", true, _garrison] call AIC_fnc_addObjective;
            if (count _hqObj > 0) then {
                if (count _existingHq == 0) then { _hqObj set ["owner", _cmd getOrDefault ["side", sideUnknown]]; };
                private _oldRad = _hqObj getOrDefault ["radius", 0];
                if (_effRadius > _oldRad) then { _hqObj set ["radius", _effRadius]; };
                private _rawLogics = _hqObj getOrDefault ["logics", []];
                private _rawIsArr = _rawLogics isEqualType [];
                private _logics = if (_rawIsArr) then { _rawLogics select { _x isEqualType objNull && { !isNull _x } } } else { [] };
                private _changed = !_rawIsArr || { count _logics < count _rawLogics };
                if !(_logic in _logics) then {
                    if (_name isNotEqualTo "" && { !_autoName }) then { _hqObj set ["name", _name]; };
                    _logics pushBack _logic;
                    _changed = true;
                };
                if (_changed) then { _hqObj set ["logics", _logics]; };
            };
        } else {
            private _rec = [_cmd, _pos, _name, _radius, _priority, "MODULE", _isBase, _garrison] call AIC_fnc_addObjective;
            // the merge rule of AIC_fnc_addObjective: another module on the
            // same record keeps its garrison unless this one asks for one, and
            // a base stays a base
            if (count _rec > 0) then {
                if (_garrison > 0) then { _rec set ["garrison", _garrison]; };
                if (_isBase) then { _rec set ["isBase", true]; };
                private _existingLogic = _rec getOrDefault ["logic", objNull];
                if (!(_existingLogic isEqualType objNull) || { isNull _existingLogic }) then { _rec set ["logic", _logic]; };
                private _logics = _rec getOrDefault ["logics", []];
                if !(_logics isEqualType []) then { _logics = []; };
                _logics pushBackUnique _logic;
                _rec set ["logics", _logics];
            };
        };
    };
} forEach (AIC_ns get "commanders");

["Objective module '%1' registered at %2 (r %3, priority %4, garrison %5, base %6)", [_name, _pos apply { round _x }, _radius, _priority, _garrison, _isBase]] call AIC_fnc_log;

true
