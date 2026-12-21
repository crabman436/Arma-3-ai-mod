/*
    Function: AIC_fnc_collectObjectives

    Description:
        Builds (or extends) a commander's objective list from these sources,
        in this order:
          1. Eden objective modules stored in AIC_ns "objectiveModules"
             (logic variables "Name", "Radius", "Priority", and the
             logistics attributes "Garrison" (number, default 0 = auto) and
             "IsBase" (checkbox, default false)).
          2. Map markers whose name starts with "aic_obj" (case-insensitive).
             Name = marker text (or marker name if no text). Area markers
             (ELLIPSE / RECTANGLE) use their largest half-size as radius,
             other markers use the "objectiveRadius" setting. Priority 1.5,
             or the number after "_p" in the marker name if present
             (e.g. "aic_obj_bridge_p3" -> priority 3).
          2b. Base markers of this commander's side only: names starting with
             "aic_base_<side>" (case-insensitive, <side> = west, east, guer
             or civ). They become base objectives (source "BASE",
             isBase true, owned by the commander's side), priority 1 or the
             "_p<number>" suffix, radius as for "aic_obj" markers. One base
             per place: the marker the commander's "hq" was taken from
             (the HQ within its radius) becomes "BASE_HQ" itself (name =
             marker text, its radius and priority) instead of a second base
             "BASE_<marker>" at the same spot, and a marker inside an
             existing base of source "BASE" adds nothing (it only raises
             that base's priority).
          3. If setting "autoObjectives": map locations of type
             NameCityCapital (priority 3), NameCity (2), Airport (2.5) and
             NameVillage (1), nearest to the commander HQ, until the commander
             holds "maxAutoObjectives" LOCATION objectives. A location is
             skipped if an existing non-"BASE" objective already covers its
             centre (a base inside a town does not hide the town).
          4. The implicit base objective "BASE_HQ" at the commander's "hq"
             (isBase, priority 1, radius min(objectiveRadius, 300), owner =
             own side), if it does not exist yet.
        Safe to call repeatedly: AIC_fnc_addObjective dedupes by id.
        Every "aic_obj" / own "aic_base_<side>" marker name seen is kept in
        the commander key "collectedMarkers" (HashMap name -> its position), which
        AIC_fnc_updateObjectives uses to spot markers created later.

    Parameters:
        0: HASHMAP - commander

    Returns:
        NUMBER - number of objectives the commander now has

    Example:
        [_cmd] call AIC_fnc_collectObjectives;
*/

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (count _cmd == 0) exitWith { 0 };

if !((_cmd getOrDefault ["objectives", []]) isEqualType []) then { _cmd set ["objectives", []]; };
if !("objectives" in _cmd) then { _cmd set ["objectives", []]; };

private _defRadius = [_cmd, "objectiveRadius"] call AIC_fnc_getSetting;
if (_defRadius <= 0) then { _defRadius = [createHashMap, "objectiveRadius"] call AIC_fnc_getSetting; };

private _existingHq = [_cmd, AIC_BASE_ID] call AIC_fnc_getObjective;
private _hqPos = if (count _existingHq > 0) then {
    _existingHq getOrDefault ["pos", []]
} else {
    _cmd getOrDefault ["hq", []]
};
private _hasHq = _hqPos isEqualType [] && { count _hqPos >= 2 } && { (_hqPos select 0) isEqualType 0 } && { (_hqPos select 1) isEqualType 0 };
private _side = _cmd getOrDefault ["side", sideUnknown];
private _allMarkers = allMapMarkers;

// ---------------------------------------------------------------- 1. modules
if (isNil "AIC_ns") then { call AIC_fnc_preInit; };
private _objectiveModules = AIC_ns getOrDefault ["objectiveModules", []];
if (_objectiveModules isEqualType []) then {
    _objectiveModules = _objectiveModules select { !isNull _x };
    AIC_ns set ["objectiveModules", _objectiveModules];
    {
        private _logic = _x;
        // AIC_fnc_moduleAttr: the same normalisation AIC_fnc_moduleObjective uses
        // (addObjective maps radius <= 0 to the default and priority <= 0 to 1)
        private _name = [_logic, "Name", ""] call AIC_fnc_moduleAttr;
        private _radius = [_logic, "Radius", _defRadius] call AIC_fnc_moduleAttr;
        private _priority = [_logic, "Priority", 2] call AIC_fnc_moduleAttr;
        private _garrison = ([_logic, "Garrison", 0] call AIC_fnc_moduleAttr) max 0;
        private _isBase = [_logic, "IsBase", false] call AIC_fnc_moduleAttr;
        private _modPos = getPosATL _logic;
        private _effRadius = if (_radius <= 0) then { _defRadius } else { _radius };
        if (
            _isBase
            && { _hasHq }
            && { (_modPos distance2D _hqPos) <= ((_effRadius max (_defRadius min 300)) max 1) }
        ) then {
            // an IsBase module standing at the HQ consolidates into BASE_HQ
            // rather than creating a second isBase record beside it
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
                if !(_logic in _logics) then {
                    if (_name isNotEqualTo "" && { !(_logic getVariable ["AIC_autoName", false]) }) then {
                        _hqObj set ["name", _name];
                    };
                    _logics pushBack _logic;
                    _changed = true;
                };
                if (_changed) then { _hqObj set ["logics", _logics]; };
            };
        } else {
            private _rec = [_cmd, _modPos, _name, _radius, _priority, "MODULE", _isBase, _garrison] call AIC_fnc_addObjective;
            if (count _rec > 0) then {
                private _logics = _rec getOrDefault ["logics", []];
                if !(_logics isEqualType []) then { _logics = []; };
                _logics = _logics select { _x isEqualType objNull && { !isNull _x } };
                private _existingLogic = _rec getOrDefault ["logic", objNull];
                if (_existingLogic isEqualType objNull && { !isNull _existingLogic }) then {
                    _logics pushBackUnique _existingLogic;
                };
                _logics pushBackUnique _logic;
                _rec set ["logics", _logics];
                if !(_existingLogic isEqualType objNull && { !isNull _existingLogic }) then {
                    _rec set ["logic", _logics param [0, _logic]];
                };
            };
        };
    } forEach _objectiveModules;
};

// last "_p<number>" in a lower-case marker name -> priority, else the default
private _fnc_markerPriority = {
    params ["_lower", "_default"];
    private _priority = _default;
    private _from = 0;
    while { true } do {
        private _i = (_lower select [_from]) find "_p";
        if (_i < 0) exitWith {};
        private _pIdx = _from + _i;
        _from = _pIdx + 2;
        if (_pIdx > 0) then {
            private _tail = _lower select [_from];
            if ((_tail select [0, 1]) in ["0", "1", "2", "3", "4", "5", "6", "7", "8", "9"]) then {
                private _num = parseNumber _tail;
                if (_num > 0) then { _priority = _num; };
            };
        };
    };
    _priority
};

// area markers: largest half-size, else the default radius
private _fnc_markerRadius = {
    params ["_marker"];
    private _radius = _defRadius;
    if ((markerShape _marker) in ["ELLIPSE", "RECTANGLE"]) then {
        private _size = markerSize _marker;
        _radius = ((_size select 0) max (_size select 1)) max 25;
    };
    _radius
};

// AIC_fnc_updateObjectives finds late markers by name and place ("collectedMarkers",
// name -> position, recorded below where each marker is collected), not by
// coverage: a distinct marker inside another objective's radius is collected
// too, a marker that merged into an existing objective asks no new collection,
// and one moved or recreated elsewhere is collected again
private _collected = _cmd getOrDefault ["collectedMarkers", createHashMap];
if !(_collected isEqualType createHashMap) then { _collected = createHashMap; };
_cmd set ["collectedMarkers", _collected];

// ---------------------------------------------------------------- 2. markers
{
    private _marker = _x;
    private _lower = toLowerANSI _marker;
    if ((_lower find AIC_MARKER_OBJ_PREFIX) == 0) then {
        private _name = markerText _marker;
        if (_name isEqualTo "") then { _name = _marker; };

        private _radius = [_marker] call _fnc_markerRadius;
        private _priority = [_lower, 1.5] call _fnc_markerPriority;

        [_cmd, getMarkerPos _marker, _name, _radius, _priority, "MARKER"] call AIC_fnc_addObjective;
        _collected set [_marker, getMarkerPos _marker];
    };
} forEach _allMarkers;

// ---------------------------------------------------------------- 2b. base markers (own side only)
private _basePrefix = AIC_MARKER_BASE_PREFIX + toLowerANSI str _side; // west / east / guer / civ
if (_side in [west, east, independent, civilian]) then {
    private _hqEntries = [];
    private _hqKeys = [];
    private _otherBaseMarkers = [];
    {
        private _marker = _x;
        private _lower = toLowerANSI _marker;
        if ((_lower find _basePrefix) == 0) then {
            private _name = markerText _marker;
            // id "BASE_<name>": a marker labelled "HQ" must not take the id
            // of the implicit base at the commander's "hq"
            if (_name isEqualTo "" || { format ["BASE_%1", _name] == AIC_BASE_ID }) then { _name = _marker; };
            private _radius = [_marker] call _fnc_markerRadius;
            private _priority = [_lower, 1] call _fnc_markerPriority;
            private _mPos = getMarkerPos _marker;
            _collected set [_marker, _mPos];
            private _entry = [_mPos, _name, _radius, _priority];
            if (_hasHq && { (_mPos distance2D _hqPos) <= (_radius max 1) }) then {
                _hqKeys pushBack [_mPos distance2D _hqPos, -_radius, count _hqEntries];
                _hqEntries pushBack _entry;
            } else {
                _otherBaseMarkers pushBack _entry;
            };
        };
    } forEach _allMarkers;

    // process the HQ-covering base marker first (nearest to HQ, largest radius
    // on tie) so a smaller adjacent base marker never blocks BASE_HQ
    _hqKeys sort true;
    private _orderedBaseMarkers = (_hqKeys apply { _hqEntries select (_x select 2) }) + _otherBaseMarkers;
    {
        _x params ["_mPos", "_name", "_radius", "_priority"];
        // one base per place: two base records at one spot would each
        // want a garrison and lay out two motor pools on one centre
        private _sameBase = (_cmd getOrDefault ["objectives", []]) select {
            (_x getOrDefault ["isBase", false]) isEqualTo true
            && { ((_x getOrDefault ["pos", [0, 0, 0]]) distance2D _mPos) <= (((_x getOrDefault ["radius", 0]) max _radius) max 1) }
        };
        if (_sameBase isNotEqualTo []) then {
            private _b = _sameBase select 0;
            if (_priority > (_b getOrDefault ["priority", 0])) then { _b set ["priority", _priority]; };
        } else {
            if (_hasHq && { (_mPos distance2D _hqPos) <= (_radius max 1) }) then {
                // the HQ stands on this marker: it is BASE_HQ
                private _hqObj = [_cmd, _hqPos, "HQ", _radius, _priority, "BASE", true, 0] call AIC_fnc_addObjective;
                if (count _hqObj > 0) then {
                    if (count _existingHq == 0) then { _hqObj set ["owner", _side]; };
                    _hqObj set ["name", _name];
                };
            } else {
                [_cmd, _mPos, _name, _radius, _priority, "BASE", true, 0] call AIC_fnc_addObjective;
            };
        };
    } forEach _orderedBaseMarkers;
};
_cmd set ["lastMarkers", _allMarkers];

// ---------------------------------------------------------------- 3. locations
if (([_cmd, "autoObjectives"] call AIC_fnc_getSetting) isEqualTo true) then {
    private _max = [_cmd, "maxAutoObjectives"] call AIC_fnc_getSetting;

    private _objectives = _cmd get "objectives";
    private _have = { (_x getOrDefault ["source", ""]) isEqualTo "LOCATION" } count _objectives;
    if (_have >= _max) exitWith {};

    private _hq = _cmd getOrDefault ["hq", []];
    if (!(_hq isEqualType []) || { count _hq < 2 }) then { _hq = [worldSize / 2, worldSize / 2, 0]; };

    private _priorities = createHashMapFromArray [
        ["NameCityCapital", 3],
        ["NameCity", 2],
        ["Airport", 2.5],
        ["NameVillage", 1]
    ];
    private _radiusMul = createHashMapFromArray [
        ["NameCityCapital", 1.5],
        ["NameCity", 1.25],
        ["Airport", 1.5],
        ["NameVillage", 1]
    ];

    private _locations = nearestLocations [_hq, keys _priorities, worldSize * 1.5];

    {
        if (_have >= _max) exitWith {};
        private _loc = _x;
        private _type = type _loc;
        private _pos = locationPosition _loc;
        _pos = [_pos select 0, _pos select 1, 0];

        // skip if already covered by a non-base objective (e.g. a module placed in the town)
        private _covered = ((_cmd get "objectives") findIf {
            !((_x getOrDefault ["isBase", false]) isEqualTo true)
            && { (_x getOrDefault ["source", ""]) isNotEqualTo "BASE" }
            && { ((_x getOrDefault ["pos", [0, 0, 0]]) distance2D _pos) < ((_x getOrDefault ["radius", 0]) max 50) }
        }) > -1;

        if (!_covered) then {
            private _name = text _loc;
            private _size = size _loc;
            private _locRadius = (_size select 0) max (_size select 1);
            private _radius = ((_locRadius max _defRadius) min (_defRadius * 2)) * (_radiusMul getOrDefault [_type, 1]);
            _radius = _radius min (_defRadius * 2.5);

            private _rec = [_cmd, _pos, _name, _radius, _priorities getOrDefault [_type, 1], "LOCATION"] call AIC_fnc_addObjective;
            if (count _rec > 0) then { _have = _have + 1; };
        };
    } forEach _locations;
};

// ---------------------------------------------------------------- 4. BASE_HQ
if (
    _hasHq
    && { count ([_cmd, AIC_BASE_ID] call AIC_fnc_getObjective) == 0 }
) then {
    // id = "<source>_<name>" = "BASE_HQ"; source BASE -> isBase true, owner = own side
    private _hqObj = [_cmd, _hqPos, "HQ", _defRadius min 300, 1, "BASE", true, 0] call AIC_fnc_addObjective;
    if (count _hqObj > 0) then { _hqObj set ["owner", _side]; };
};

private _count = count (_cmd getOrDefault ["objectives", []]);

["collectObjectives: %1 has %2 objectives", [_cmd getOrDefault ["side", sideUnknown], _count]] call AIC_fnc_log;

_count
