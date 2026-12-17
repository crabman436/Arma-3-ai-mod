/*
    Function: AIC_fnc_updateDebugMarkers

    Description:
        Redraws the commander's view on the map (server only). Existing
        global markers named "aic_dbg_<side>_<n>" in the commander's
        "markers" array are reused in place (updated with *Local setters
        and one final global setMarkerColor), new indices are created
        atomically, and only excess markers are deleted when the count
        shrinks:
          - HQ: flag icon "HQ (<stance>)"
          - objectives: area ellipse (border) in the owner's colour plus an
            icon with "<name> [score]"; bases get a "BASE" prefix and a
            dashed border. Objectives in the commander's "garrisons"
            (AIC_fnc_garrisonStatus) add "G <present>/<desired>" (plus
            " (+<incoming>)" when > 0), with a "!" and a red text colour
            when the garrison has a net deficit (present + incoming < desired).
          - threat clusters: red ellipse (size from contact spread) plus
            an icon "THREAT <power> (<count>)"
          - own groups: NATO icon in the side's colour with "<task>" text and
            a thin line (rectangle) from leader to the task position (RECON
            in purple). The text adds the group's role: "QRF" (record
            "role"), "SBF" / "RES" (assault role, record "assaultRole";
            ASSAULT is not marked), and its morale while below 100 %
            ("M<percent>", record "morale") or "BROKEN" (record
            "brokenUntil" still running).
            Cached groups (record "cache" non-empty) get a " C" suffix,
            other parked groups (dynamic simulation on: record "parked" or
            dynamicSimulationEnabled) get a " Z" suffix, both at alpha 0.4.
          - transports: a TRANSPORTED group draws a thick khaki line from
            its leader to the drop point (the transport's "lz" helipad,
            else its "dropPos" for paradrops/ground, else its TR UNLOAD
            waypoint, else its airlift destination/jump point, else own
            taskPos) and a thin line from the drop point to the final
            order's position. A TRANSPORT group's text names the group(s)
            it carries (including airlift passengers).
        Markers are created with createMarker (global) on the server; their
        properties are set with the *Local setters and one final global
        setter broadcasts the full marker state once (local-global pattern,
        minimises network traffic).

    Parameters:
        0: HASHMAP - commander

    Returns:
        NUMBER - number of active markers

    Example:
        [_cmd] call AIC_fnc_updateDebugMarkers;
*/

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer) exitWith { 0 };
if (count _cmd == 0) exitWith { 0 };

private _existing = _cmd getOrDefault ["markers", []];
if !(_existing isEqualType []) then { _existing = []; };
_cmd set ["markers", _existing];
private _idx = 0;

private _side = _cmd getOrDefault ["side", sideUnknown];
private _sideColor = [_side] call AIC_fnc_sideColor;
private _prefix = format ["aic_dbg_%1_", toLowerANSI str _side];
private _iconPrefix = switch (_side) do {
    case west: { "b_" };
    case east: { "o_" };
    default { "n_" };
};

// _shape: "ICON" / "ELLIPSE" / "RECTANGLE"; returns marker name or ""
private _fnc_marker = {
    params ["_pos", "_shape", ["_type", "mil_dot"], ["_color", "ColorBlack"], ["_text", ""], ["_size", [1, 1]], ["_dir", 0], ["_brush", "Solid"], ["_alpha", 1]];
    if !(_pos isEqualType [] && { count _pos >= 2 } && { (_pos select 0) isEqualType 0 } && { (_pos select 1) isEqualType 0 }) exitWith { "" };

    private _pos2d = [_pos select 0, _pos select 1];
    private _name = _prefix + str _idx;
    private _m = _name;
    if (markerShape _m isEqualTo "") then {
        // atomic create + track so a concurrent terminate never leaks a marker
        isNil {
            _m = createMarker [_name, _pos2d];
            if (_m isNotEqualTo "") then {
                if (_idx < count _existing) then {
                    _existing set [_idx, _m];
                } else {
                    _existing pushBack _m;
                };
            };
        };
    } else {
        _m setMarkerPosLocal _pos2d;
    };
    if (_m isEqualTo "") exitWith { "" };
    _idx = _idx + 1;

    _m setMarkerShapeLocal _shape;
    if (_shape == "ICON") then {
        _m setMarkerTypeLocal _type;
        _m setMarkerTextLocal _text;
    } else {
        _m setMarkerTextLocal "";
        _m setMarkerBrushLocal _brush;
    };
    _m setMarkerSizeLocal _size;
    _m setMarkerDirLocal _dir;
    _m setMarkerAlphaLocal _alpha;
    _m setMarkerColor _color; // global setter -> broadcasts the complete marker
    _m
};

// ---------------------------------------------------------------- HQ
private _hq = _cmd getOrDefault ["hq", []];
[_hq, "ICON", "mil_flag", _sideColor, format ["HQ %1 (%2)", _side, _cmd getOrDefault ["stance", "?"]], [1, 1]] call _fnc_marker;

// line (rectangle) between two positions; returns marker name or ""
private _fnc_line = {
    params ["_from", "_to", ["_color", "ColorBlack"], ["_width", 4], ["_alpha", 0.6], ["_brush", "Solid"]];
    if !(
        _from isEqualType [] && { count _from >= 2 } && { (_from select 0) isEqualType 0 } && { (_from select 1) isEqualType 0 }
        && { _to isEqualType [] } && { count _to >= 2 } && { (_to select 0) isEqualType 0 } && { (_to select 1) isEqualType 0 }
    ) exitWith { "" };
    private _dist = _from distance2D _to;
    if (_dist <= 20) exitWith { "" };
    private _mid = [((_from select 0) + (_to select 0)) / 2, ((_from select 1) + (_to select 1)) / 2];
    [_mid, "RECTANGLE", "", _color, "", [_width, _dist / 2], _from getDir _to, _brush, _alpha] call _fnc_marker
};

// ---------------------------------------------------------------- objectives
private _garrisons = _cmd getOrDefault ["garrisons", createHashMap];
if !(_garrisons isEqualType createHashMap) then { _garrisons = createHashMap; };
{
    if !(_x isEqualType createHashMap) then { continue };
    private _pos = _x getOrDefault ["pos", []];
    private _radius = _x getOrDefault ["radius", 300];
    if !(_radius isEqualType 0) then { _radius = 300; };
    _radius = _radius max 10;
    private _owner = _x getOrDefault ["owner", sideUnknown];
    private _color = [_owner] call AIC_fnc_sideColor;
    private _score = _x getOrDefault ["score", 0];
    if !(_score isEqualType 0) then { _score = 0; };

    private _isBase = (_x getOrDefault ["isBase", false]) isEqualTo true;
    private _text = format ["%1%2 [%3]", ["", "BASE "] select _isBase, _x getOrDefault ["name", "?"], _score toFixed 1];
    private _textColor = _color;

    private _gar = _garrisons getOrDefault [_x getOrDefault ["id", ""], createHashMap];
    if (_gar isEqualType createHashMap && { count _gar > 0 }) then {
        private _present = _gar getOrDefault ["present", 0];
        private _desired = _gar getOrDefault ["desired", 0];
        private _incoming = _gar getOrDefault ["incoming", 0];
        if !(_present isEqualType 0) then { _present = 0; };
        if !(_desired isEqualType 0) then { _desired = 0; };
        if !(_incoming isEqualType 0) then { _incoming = 0; };
        private _surplus = _gar getOrDefault ["surplus", _present - _desired];
        if !(_surplus isEqualType 0) then { _surplus = _present - _desired; };
        private _deficit = (_surplus + _incoming) < 0;
        private _incText = ["", format [" (+%1)", round _incoming]] select ((round _incoming) > 0);
        _text = _text + format [" G %1/%2%3%4", round _present, round _desired, _incText, ["", "!"] select _deficit];
        if (_deficit) then { _textColor = "ColorRed"; };
    };

    [_pos, "ELLIPSE", "", _color, "", [_radius, _radius], 0, ["Border", "Cross"] select _isBase, 0.8] call _fnc_marker;
    [_pos, "ICON", ["mil_objective", "mil_flag"] select _isBase, _textColor, _text, [0.8, 0.8]] call _fnc_marker;
} forEach (_cmd getOrDefault ["objectives", []]);

// ---------------------------------------------------------------- threats
{
    if !(_x isEqualType createHashMap) then { continue };
    private _pos = _x getOrDefault ["pos", []];
    if !(_pos isEqualType [] && { count _pos >= 2 } && { (_pos select 0) isEqualType 0 } && { (_pos select 1) isEqualType 0 }) then { continue };

    private _spread = 100;
    {
        if (_x isEqualType createHashMap) then {
            private _cPos = _x getOrDefault ["pos", []];
            if (_cPos isEqualType [] && { count _cPos >= 2 }) then { _spread = _spread max ((_cPos distance2D _pos) + 75); };
        };
    } forEach (_x getOrDefault ["contacts", []]);

    private _tPower = _x getOrDefault ["power", 0];
    if !(_tPower isEqualType 0) then { _tPower = 0; };
    private _tCount = _x getOrDefault ["count", 0];
    if !(_tCount isEqualType 0) then { _tCount = 0; };

    [_pos, "ELLIPSE", "", "ColorRed", "", [_spread, _spread], 0, "DiagGrid", 0.6] call _fnc_marker;
    [_pos, "ICON", "mil_warning", "ColorRed",
        format ["THREAT %1 (%2)", round _tPower, _tCount], [0.8, 0.8]] call _fnc_marker;
} forEach (_cmd getOrDefault ["threats", []]);

// ---------------------------------------------------------------- own groups
private _groupData = _cmd getOrDefault ["groupData", createHashMap];
private _airlifts = _cmd getOrDefault ["airlifts", createHashMap];
if !(_airlifts isEqualType createHashMap) then { _airlifts = createHashMap; };
private _taskColors = createHashMapFromArray [
    ["ATTACK", "ColorRed"], ["DEFEND", "ColorBlue"], ["PATROL", "ColorGreen"],
    ["RETREAT", "ColorOrange"], ["REINFORCE", "ColorYellow"], ["SUPPORT", "ColorPink"],
    ["IDLE", "ColorGrey"], ["TRANSPORT", "ColorWhite"], ["TRANSPORTED", "ColorKhaki"],
    ["RTB", "ColorBrown"], ["SUPPLY", "ColorGUER"], ["RECON", "ColorCIV"]
];
private _typeIcons = createHashMapFromArray [
    ["INF", "inf"], ["MOTOR", "motor_inf"], ["MECH", "mech_inf"], ["ARMOR", "armor"],
    ["HELI", "air"], ["PLANE", "plane"], ["ARTY", "art"], ["STATIC", "installation"], ["NAVAL", "naval"]
];

{
    private _grp = _x;
    if (isNull _grp || { isNull leader _grp } || { !alive leader _grp }) then { continue };
    private _rec = _groupData getOrDefault [hashValue _grp, createHashMap];
    if (count _rec == 0) then { continue };

    private _leaderPos = getPosATL leader _grp;
    private _type = _rec getOrDefault ["type", "INF"];
    private _task = _rec getOrDefault ["task", "IDLE"];
    private _strength = _rec getOrDefault ["strength", 1];
    if !(_strength isEqualType 0) then { _strength = 1; };
    private _cached = (_rec getOrDefault ["cache", []]) isNotEqualTo [];
    private _parked = _cached || { (_rec getOrDefault ["parked", false]) isEqualTo true } || { dynamicSimulationEnabled _grp };
    private _stateTag = if (_cached) then { " C" } else { ["", " Z"] select _parked };
    private _taskPos = _rec getOrDefault ["taskPos", []];

    private _extra = "";
    private _transport = _rec getOrDefault ["transport", grpNull];
    if !(_transport isEqualType grpNull) then { _transport = grpNull; };
    if (_task == "TRANSPORT") then {
        if (!isNull _transport) then {
            _extra = format [" (%1)", groupId _transport];
        } else {
            private _liftId = _rec getOrDefault ["airlift", ""];
            if (_liftId isEqualType "" && { _liftId isNotEqualTo "" }) then {
                private _lift = _airlifts getOrDefault [_liftId, createHashMap];
                if (_lift isEqualType createHashMap) then {
                    private _pass = (_lift getOrDefault ["passengers", []]) select { _x isEqualType grpNull && { !isNull _x } };
                    if (_pass isNotEqualTo []) then {
                        _extra = format [" (%1)", (_pass apply { groupId _x }) joinString ", "];
                    };
                };
            };
        };
    };
    private _final = _rec getOrDefault ["final", createHashMap];
    if !(_final isEqualType createHashMap) then { _final = createHashMap; };
    if (_task == "TRANSPORTED" && { count _final > 0 }) then {
        _extra = format [" > %1", _final getOrDefault ["task", "?"]];
    };

    // role and morale (realism B / F)
    private _role = switch (true) do {
        case ((_rec getOrDefault ["role", ""]) isEqualTo "QRF"): { " QRF" };
        case ((_rec getOrDefault ["assaultRole", ""]) isEqualTo "SBF"): { " SBF" };
        case ((_rec getOrDefault ["assaultRole", ""]) isEqualTo "RESERVE"): { " RES" };
        default { "" };
    };
    private _brokenUntil = _rec getOrDefault ["brokenUntil", -1];
    private _morale = _rec getOrDefault ["morale", 1];
    if !(_morale isEqualType 0) then { _morale = 1; };
    private _spirit = call {
        if (_brokenUntil isEqualType 0 && { _brokenUntil > time }) exitWith { " BROKEN" };
        if (_morale < 1) exitWith { format [" M%1", round (_morale * 100)] };
        ""
    };

    [_leaderPos, "ICON", _iconPrefix + (_typeIcons getOrDefault [_type, "unknown"]), _sideColor,
        format ["%1 %2 %3%4%5%6%7%8", groupId _grp, _task, round (_strength * 100), "%", _role, _spirit, _extra, _stateTag],
        [0.7, 0.7], 0, "Solid", [1, 0.4] select _parked] call _fnc_marker;

    if (_task == "TRANSPORTED") then {
        // drop point: LZ helipad of the transport, else own/transport dropPos (paradrop/ground),
        // else TR UNLOAD waypoint, else airlift destination/jump point, else transport taskPos, else own taskPos
        private _drop = [];
        private _tRec = if (!isNull _transport) then { _groupData getOrDefault [hashValue _transport, createHashMap] } else { createHashMap };
        if (_tRec isEqualType createHashMap && { count _tRec > 0 }) then {
            private _lz = _tRec getOrDefault ["lz", objNull];
            if (_lz isEqualType objNull && { !isNull _lz }) then { _drop = getPosATL _lz; };
        };
        if (_drop isEqualTo []) then {
            private _dp = _rec getOrDefault ["dropPos", []];
            if (_dp isEqualType [] && { count _dp >= 2 }) then { _drop = _dp; };
        };
        if (_drop isEqualTo [] && { !isNull _transport }) then {
            private _wps = waypoints _transport;
            for "_i" from (count _wps - 1) to 0 step -1 do {
                if ((waypointType (_wps select _i)) == "TR UNLOAD") exitWith {
                    _drop = waypointPosition (_wps select _i);
                };
            };
        };
        if (_drop isEqualTo []) then {
            private _liftId = _rec getOrDefault ["airlift", ""];
            if (_liftId isEqualType "" && { _liftId isNotEqualTo "" }) then {
                private _lift = _airlifts getOrDefault [_liftId, createHashMap];
                if (_lift isEqualType createHashMap && { count _lift > 0 }) then {
                    private _jp = _lift getOrDefault ["jumpPos", []];
                    if (_jp isEqualType [] && { count _jp >= 2 }) then {
                        _drop = _jp;
                    } else {
                        private _to = _lift getOrDefault ["to", []];
                        if (_to isEqualType [] && { count _to >= 2 } && { (_to select 1) isEqualType [] } && { count (_to select 1) >= 2 }) then {
                            _drop = _to select 1;
                        };
                    };
                };
            };
        };
        if (_drop isEqualTo [] && { _tRec isEqualType createHashMap } && { count _tRec > 0 }) then {
            private _tp = _tRec getOrDefault ["taskPos", []];
            if (_tp isEqualType [] && { count _tp >= 2 }) then { _drop = _tp; };
        };
        if (_drop isEqualTo [] && { _taskPos isEqualType [] } && { count _taskPos >= 2 }) then { _drop = _taskPos; };
        [_leaderPos, _drop, "ColorKhaki", 8, 0.7] call _fnc_line;

        private _finalPos = _final getOrDefault ["pos", []];
        if (_drop isNotEqualTo []) then {
            [_drop, _finalPos, _taskColors getOrDefault [_final getOrDefault ["task", ""], "ColorBlack"], 3, 0.5, "Grid"] call _fnc_line;
        };
    } else {
        if (_task != "IDLE" && { _taskPos isEqualType [] } && { count _taskPos >= 2 }) then {
            [_leaderPos, _taskPos, _taskColors getOrDefault [_task, "ColorBlack"], 4, [0.6, 0.3] select _parked] call _fnc_line;
        };
    };
} forEach (_cmd getOrDefault ["groups", []]);

if (count _existing > _idx) then {
    isNil {
        for "_i" from ((count _existing) - 1) to _idx step -1 do {
            deleteMarker (_existing select _i);
            _existing deleteAt _i;
        };
    };
};

_idx
