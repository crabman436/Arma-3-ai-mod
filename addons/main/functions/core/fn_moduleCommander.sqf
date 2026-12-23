/*
    Function: AIC_fnc_moduleCommander

    Description:
        Eden module function of AIC_ModuleCommander (server only).
        Reads the module attributes (including the ReplanOnContact checkbox
        and the logistics checkboxes
        ManageDynSim, ManageGarrisons, UseTransport, UseParadrop,
        UseHeadlessClients, ManageCleanup, SplitPassengers, DynamicSquads,
        StagedAssaults, SpreadGroups, UseVehicleParks, UseSupplyTrucks,
        GarrisonManStatics and FortifyObjectives, the Jev attributes UseJev and
        JevWeight, and the realism checkboxes UseMorale, UseRecon and UseQRF),
        adds the Preset (AIC_fnc_presetSettings, for fields left at their
        default) and the Further settings (AIC_fnc_readSettings, they win) and
        creates the commander via
        AIC_fnc_createCommander. Objective modules
        synchronised to this module are registered and added to the
        commander. When the module is deactivated (synced trigger
        deactivates) the commander of that side is removed.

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
if (isNull _logic) exitWith { true };

if (isNil "AIC_ns") then { call AIC_fnc_preInit; };
private _objectiveModules = AIC_ns get "objectiveModules";

private _sideIndex = round ([_logic, "Side", 1] call AIC_fnc_moduleAttr);
private _side = [west, east, independent] select ((_sideIndex max 0) min 2);

// --- deactivation removes the commander
if (!_activated) exitWith {
    if (count ([_side] call AIC_fnc_getCommander) > 0) then {
        [_side] call AIC_fnc_removeCommander;
    };
    true
};

// --- settings
private _settings = createHashMapFromArray [
    ["aggression", [_logic, "Aggression", 0.5] call AIC_fnc_moduleAttr],
    ["loopInterval", [_logic, "LoopInterval", 30] call AIC_fnc_moduleAttr],
    ["replanOnContact", [_logic, "ReplanOnContact", true] call AIC_fnc_moduleAttr],
    ["useArtillery", [_logic, "UseArtillery", true] call AIC_fnc_moduleAttr],
    ["useAir", [_logic, "UseAir", true] call AIC_fnc_moduleAttr],
    ["autoObjectives", [_logic, "AutoObjectives", true] call AIC_fnc_moduleAttr],
    ["debugMarkers", [_logic, "DebugMarkers", false] call AIC_fnc_moduleAttr],
    ["reportToPlayers", [_logic, "ReportToPlayers", true] call AIC_fnc_moduleAttr],
    ["manageDynSim", [_logic, "ManageDynSim", true] call AIC_fnc_moduleAttr],
    ["manageGarrisons", [_logic, "ManageGarrisons", true] call AIC_fnc_moduleAttr],
    ["useTransport", [_logic, "UseTransport", true] call AIC_fnc_moduleAttr],
    ["useParadrop", [_logic, "UseParadrop", true] call AIC_fnc_moduleAttr],
    ["useHeadlessClients", [_logic, "UseHeadlessClients", true] call AIC_fnc_moduleAttr],
    ["splitPassengers", [_logic, "SplitPassengers", true] call AIC_fnc_moduleAttr],
    ["dynamicSquads", [_logic, "DynamicSquads", true] call AIC_fnc_moduleAttr],
    ["stagedAssaults", [_logic, "StagedAssaults", true] call AIC_fnc_moduleAttr],
    ["spreadGroups", [_logic, "SpreadGroups", true] call AIC_fnc_moduleAttr],
    ["useVehicleParks", [_logic, "UseVehicleParks", true] call AIC_fnc_moduleAttr],
    ["useSupplyTrucks", [_logic, "UseSupplyTrucks", true] call AIC_fnc_moduleAttr],
    ["garrisonManStatics", [_logic, "GarrisonManStatics", true] call AIC_fnc_moduleAttr],
    ["fortifyObjectives", [_logic, "FortifyObjectives", true] call AIC_fnc_moduleAttr],
    ["manageCleanup", [_logic, "ManageCleanup", true] call AIC_fnc_moduleAttr],
    ["jevEnabled", [_logic, "UseJev", true] call AIC_fnc_moduleAttr],
    ["jevWeight", [_logic, "JevWeight", 0.6] call AIC_fnc_moduleAttr],
    ["useMorale", [_logic, "UseMorale", true] call AIC_fnc_moduleAttr],
    ["useRecon", [_logic, "UseRecon", true] call AIC_fnc_moduleAttr],
    ["useQRF", [_logic, "UseQRF", true] call AIC_fnc_moduleAttr]
];

// a preset fills in the fields that were left as they are; what is written under
// "Further settings" wins over both (it comes last)
private _defaults = [] call AIC_fnc_defaultSettings;
{
    if (!(_x in _settings) || { (_settings get _x) isEqualTo (_defaults get _x) }) then { _settings set [_x, _y]; };
} forEach ([[_logic, "Preset", 0] call AIC_fnc_moduleAttr] call AIC_fnc_presetSettings);
private _pairs = [];
{ _pairs pushBack [_x, _y]; } forEach _settings;
_pairs append ([[_logic, "FurtherSettings", ""] call AIC_fnc_moduleAttr, str _side] call AIC_fnc_readSettings);

// --- synced objective modules: make sure they are known before objectives are collected
private _objModules = (synchronizedObjects _logic) select { typeOf _x == "AIC_ModuleObjective" };
{
    if (_x getVariable ["Name", ""] isEqualTo "" || { !(_x in _objectiveModules) }) then {
        // not initialised yet (or attributes not normalised): run its module function now
        [_x, [], true] call AIC_fnc_moduleObjective;
    };
} forEach _objModules;

private _cmd = [_side, _pairs] call AIC_fnc_createCommander;
if (count _cmd == 0) exitWith { true };

// collectObjectives already reads AIC_ns "objectiveModules" (including HQ
// consolidation for IsBase modules and "logic" references); this guarantees
// synced objectives even if the commander already existed.
private _defRadius = [_cmd, "objectiveRadius"] call AIC_fnc_getSetting;
if (_defRadius <= 0) then { _defRadius = [createHashMap, "objectiveRadius"] call AIC_fnc_getSetting; };
private _existingHq = [_cmd, AIC_BASE_ID] call AIC_fnc_getObjective;
private _hqPos = if (count _existingHq > 0) then {
    _existingHq getOrDefault ["pos", []]
} else {
    _cmd getOrDefault ["hq", []]
};
private _hasHq = _hqPos isEqualType [] && { count _hqPos >= 2 } && { (_hqPos select 0) isEqualType 0 } && { (_hqPos select 1) isEqualType 0 };
{
    private _mod = _x;
    private _objectives = _cmd getOrDefault ["objectives", []];
    private _foundIdx = _objectives findIf {
        if !(_x isEqualType createHashMap) then { false } else {
            private _l = _x getOrDefault ["logic", objNull];
            private _ls = _x getOrDefault ["logics", []];
            (_l isEqualType objNull && { _l isEqualTo _mod }) || { _ls isEqualType [] && { _mod in _ls } }
        }
    };
    if (_foundIdx >= 0) then {
        private _foundObj = _objectives select _foundIdx;
        private _rawLogics = _foundObj getOrDefault ["logics", []];
        private _rawIsArr = _rawLogics isEqualType [];
        private _logics = if (_rawIsArr) then { _rawLogics select { _x isEqualType objNull && { !isNull _x } } } else { [] };
        if (!_rawIsArr || { count _logics < count _rawLogics }) then {
            private _foundLogic = _foundObj getOrDefault ["logic", objNull];
            if (_logics isEqualTo [] && { _foundLogic isEqualType objNull } && { _foundLogic isEqualTo _mod }) then {
                _logics = [_mod];
            };
            _foundObj set ["logics", _logics];
        };
        continue;
    };
    private _name = [_mod, "Name", "Objective"] call AIC_fnc_moduleAttr;
    private _radius = ([_mod, "Radius", _defRadius] call AIC_fnc_moduleAttr) max 0;
    private _priority = [_mod, "Priority", 2] call AIC_fnc_moduleAttr;
    private _garrison = ([_mod, "Garrison", 0] call AIC_fnc_moduleAttr) max 0;
    private _isBase = [_mod, "IsBase", false] call AIC_fnc_moduleAttr;
    private _modPos = getPosATL _mod;
    private _effRadius = if (_radius <= 0) then { _defRadius } else { _radius };
    if (
        _isBase
        && { _hasHq }
        && { (_modPos distance2D _hqPos) <= ((_effRadius max (_defRadius min 300)) max 1) }
    ) then {
        private _hqObj = [_cmd, _hqPos, "HQ", _radius, _priority, "BASE", true, _garrison] call AIC_fnc_addObjective;
        if (count _hqObj > 0) then {
            if (count _existingHq == 0) then {
                _hqObj set ["owner", _side];
                _existingHq = _hqObj;
            };
            private _oldRad = _hqObj getOrDefault ["radius", 0];
            if (_effRadius > _oldRad) then { _hqObj set ["radius", _effRadius]; };
            private _rawLogics = _hqObj getOrDefault ["logics", []];
            private _rawIsArr = _rawLogics isEqualType [];
            private _logics = if (_rawIsArr) then { _rawLogics select { _x isEqualType objNull && { !isNull _x } } } else { [] };
            private _changed = !_rawIsArr || { count _logics < count _rawLogics };
            if !(_mod in _logics) then {
                if (_name isNotEqualTo "" && { !(_mod getVariable ["AIC_autoName", false]) }) then {
                    _hqObj set ["name", _name];
                };
                _logics pushBack _mod;
                _changed = true;
            };
            if (_changed) then { _hqObj set ["logics", _logics]; };
        };
    } else {
        private _rec = [
            _cmd,
            _modPos,
            _name,
            _radius,
            _priority,
            "MODULE",
            _isBase,
            _garrison
        ] call AIC_fnc_addObjective;
        if (count _rec > 0) then {
            if (_garrison > 0) then { _rec set ["garrison", _garrison]; };
            if (_isBase) then { _rec set ["isBase", true]; };
            private _existingLogic = _rec getOrDefault ["logic", objNull];
            if (!(_existingLogic isEqualType objNull) || { isNull _existingLogic }) then { _rec set ["logic", _mod]; };
            private _logics = _rec getOrDefault ["logics", []];
            if !(_logics isEqualType []) then { _logics = []; };
            _logics pushBackUnique _mod;
            _rec set ["logics", _logics];
        };
    };
} forEach _objModules;

_logic setVariable ["AIC_side", _side];

true
