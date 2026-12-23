/*
    Function: AIC_fnc_updateDebugMarkers

    Description:
        Redraws the commander's view on the map (server only). Existing
        global markers named "aic_dbg_<side>_<key>" are tracked by stable
        key in the commander's "markerMap" HashMap (also kept as an active
        array in "markers") and diffed against "markerState"
        (markerName -> [_pos2d, _shape, _type, _color, _text, _size, _dir,
        _brush, _alpha]):
          - HQ ("hq"): flag icon "HQ <side> (<stance>)"
          - objectives ("obj_<id>", "objArea_<id>"): area ellipse (border)
            in the owner's colour plus an icon with "<name> [score]"; bases
            get a "BASE" prefix and a cross-hatched area ("Cross" brush). Objectives in the
            commander's "garrisons" (AIC_fnc_garrisonStatus) add "G
            <present>/<desired>" (plus " (+<incoming>)" when > 0), with a
            "!" and a red text colour when the garrison has a net deficit
            (present + incoming < desired).
          - threat clusters ("thr_<i>", "thrArea_<i>", "thrAA_<i>"): red
            ellipse (size from contact spread) plus an icon "THREAT <power>
            (<count>)" with AA1/AA2, ARM:<n>, and ARTY tags; clusters with
            aaLevel >= 1 also draw an AA border ellipse (1100 m / 2200 m).
          - own groups ("grp_<hash>", "line_<hash>"): NATO icon in the
            side's colour with "<groupId> <task> <strength>%" text and a thin
            line (rectangle) from leader to the task position (RECON in
            purple/ColorCIV, RTB in ColorBrown, SUPPLY in ColorGUER). The text
            adds the group's role: "QRF" (record "role"), "SBF" / "RES"
            (assault role, record "assaultRole"; ASSAULT is not marked),
            plus "STG" (staged ATTACK), "OVR" (overwatch), "ABRT" (aborting),
            "AT:<n>" (antiArmor >= 2), and its morale while below 100 %
            ("M<percent>", record "morale") or "BROKEN" (record "brokenUntil"
            still running). Cached groups (record "cache" non-empty) get a
            " C" suffix, other parked groups (dynamic simulation on: record
            "parked" or dynamicSimulationEnabled) get a " Z" suffix, both at
            alpha 0.4.
          - transports ("drop_<hash>", "dropNext_<hash>"): a TRANSPORTED
            group draws a thick khaki line from its leader to the drop
            point (the transport's "lz" helipad, else transport/own "dropPos"
            for paradrops/ground/riders, else its TR UNLOAD waypoint, else
            its airlift destination/jump point, else own taskPos) and a thin
            line from the drop point to the final order's position. A
            TRANSPORT group's text names the group(s) it carries (primary
            plus "riders", or airlift passengers).
        Positions/directions are quantized to 1 m / 1 deg and sizes to 0.1 m
        for diff stability. Markers are created with createMarker (global)
        on the server; only
        properties that changed (or on newly created markers) are updated
        with *Local setters, and the final global setMarkerColor broadcasts
        the marker state only when new or changed. Stale markers not drawn
        in the current cycle are deleted from "markerMap" / "markerState".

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
private _existingSet = createHashMap;
{
    if (_x isEqualType "") then { _existingSet set [_x, true]; };
} forEach _existing;

private _markerMap = _cmd getOrDefault ["markerMap", createHashMap];
if !(_markerMap isEqualType createHashMap) then { _markerMap = createHashMap; };
_cmd set ["markerMap", _markerMap];

private _markerState = _cmd getOrDefault ["markerState", createHashMap];
if !(_markerState isEqualType createHashMap) then { _markerState = createHashMap; };
_cmd set ["markerState", _markerState];

private _seenKeys = createHashMap;
private _activeMarkers = [];
private _activeSet = createHashMap;

private _side = _cmd getOrDefault ["side", sideUnknown];
private _sideColor = [_side] call AIC_fnc_sideColor;
private _prefix = format ["aic_dbg_%1_", toLowerANSI str _side];
private _iconPrefix = switch (_side) do {
    case west: { "b_" };
    case east: { "o_" };
    default { "n_" };
};

// _key: stable key; _shape: "ICON" / "ELLIPSE" / "RECTANGLE"; returns marker name or ""
private _fnc_marker = {
    params ["_key", "_pos", "_shape", ["_type", "mil_dot"], ["_color", "ColorBlack"], ["_text", ""], ["_size", [1, 1]], ["_dir", 0], ["_brush", "Solid"], ["_alpha", 1]];
    if !(_pos isEqualType [] && { count _pos >= 2 } && { (_pos select 0) isEqualType 0 } && { (_pos select 1) isEqualType 0 }) exitWith { "" };

    private _pos2d = [round (_pos select 0), round (_pos select 1)];
    _dir = round _dir;
    _size = [(round ((_size select 0) * 10)) / 10, (round ((_size select 1) * 10)) / 10];
    private _name = _markerMap getOrDefault [_key, _prefix + _key];
    private _m = _name;
    private _isNew = markerShape _m isEqualTo "";
    if (_isNew) then {
        // atomic create + track so a concurrent terminate never leaks a marker
        isNil {
            _m = createMarker [_name, _pos2d];
            if (_m isNotEqualTo "") then {
                _markerMap set [_key, _m];
                if !(_m in _existingSet) then {
                    _existing pushBack _m;
                    _existingSet set [_m, true];
                };
            };
        };
    } else {
        if (_m isNotEqualTo "") then {
            _markerMap set [_key, _m];
            if !(_m in _existingSet) then {
                _existing pushBack _m;
                _existingSet set [_m, true];
            };
        };
    };
    if (_m isEqualTo "") exitWith { "" };

    _seenKeys set [_key, true];
    _activeMarkers pushBack _m;
    _activeSet set [_m, true];

    private _newState = [_pos2d, _shape, _type, _color, _text, _size, _dir, _brush, _alpha];
    private _prev = if (_isNew) then { [] } else { _markerState getOrDefault [_m, []] };
    if (!(_prev isEqualType []) || { count _prev != 9 }) then { _prev = []; };
    if (count _prev > 0 && { _prev isEqualTo _newState }) exitWith { _m };

    private _all = count _prev == 0;
    if (!_isNew && { _all || { (_prev select 0) isNotEqualTo _pos2d } }) then {
        _m setMarkerPosLocal _pos2d;
    };
    private _shapeChanged = _all || { (_prev select 1) isNotEqualTo _shape };
    if (_shapeChanged) then { _m setMarkerShapeLocal _shape; };
    if (_shape == "ICON") then {
        if (_all || { _shapeChanged } || { (_prev select 2) isNotEqualTo _type }) then { _m setMarkerTypeLocal _type; };
        if (_all || { _shapeChanged } || { (_prev select 4) isNotEqualTo _text }) then { _m setMarkerTextLocal _text; };
    } else {
        if (_all || { _shapeChanged } || { (_prev select 4) isNotEqualTo "" }) then { _m setMarkerTextLocal ""; };
        if (_all || { _shapeChanged } || { (_prev select 7) isNotEqualTo _brush }) then { _m setMarkerBrushLocal _brush; };
    };
    if (_all || { (_prev select 5) isNotEqualTo _size }) then { _m setMarkerSizeLocal _size; };
    if (_all || { (_prev select 6) isNotEqualTo _dir }) then { _m setMarkerDirLocal _dir; };
    if (_all || { (_prev select 8) isNotEqualTo _alpha }) then { _m setMarkerAlphaLocal _alpha; };
    _m setMarkerColor _color; // global setter -> broadcasts the complete marker when new or changed
    _markerState set [_m, _newState];
    _m
};

// ---------------------------------------------------------------- HQ
private _hq = _cmd getOrDefault ["hq", []];
private _post = _cmd getOrDefault ["commandPost", createHashMap];
if (count _post > 0 && { (_post getOrDefault ["objects", []]) isNotEqualTo [] }) then {
    ["post", _post get "pos", "ICON", "loc_Transmitter", _sideColor, ["CP", "CP (out of action)"] select ((_cmd getOrDefault ["postDown", false]) isEqualTo true), [1, 1]] call _fnc_marker;
};
["hq", _hq, "ICON", "mil_flag", _sideColor, format ["HQ %1 (%2)", _side, _cmd getOrDefault ["stance", "?"]], [1, 1]] call _fnc_marker;

// line (rectangle) between two positions; returns marker name or ""
private _fnc_line = {
    params ["_key", "_from", "_to", ["_color", "ColorBlack"], ["_width", 4], ["_alpha", 0.6], ["_brush", "Solid"]];
    if !(
        _from isEqualType [] && { count _from >= 2 } && { (_from select 0) isEqualType 0 } && { (_from select 1) isEqualType 0 }
        && { _to isEqualType [] } && { count _to >= 2 } && { (_to select 0) isEqualType 0 } && { (_to select 1) isEqualType 0 }
    ) exitWith { "" };
    private _dist = _from distance2D _to;
    if (_dist <= 20) exitWith { "" };
    private _mid = [((_from select 0) + (_to select 0)) / 2, ((_from select 1) + (_to select 1)) / 2];
    [_key, _mid, "RECTANGLE", "", _color, "", [_width, _dist / 2], _from getDir _to, _brush, _alpha] call _fnc_marker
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

    private _objId = _x getOrDefault ["id", ""];
    private _keyId = if (_objId isEqualType "" && { _objId isNotEqualTo "" }) then { _objId } else { str _forEachIndex };
    private _gar = _garrisons getOrDefault [_objId, createHashMap];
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

    ["objArea_" + _keyId, _pos, "ELLIPSE", "", _color, "", [_radius, _radius], 0, ["Border", "Cross"] select _isBase, 0.8] call _fnc_marker;
    ["obj_" + _keyId, _pos, "ICON", ["mil_objective", "mil_flag"] select _isBase, _textColor, _text, [0.8, 0.8]] call _fnc_marker;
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
    private _aaLvl = _x getOrDefault ["aaLevel", 0];
    if !(_aaLvl isEqualType 0) then { _aaLvl = 0; };
    private _armPow = _x getOrDefault ["armorPower", 0];
    if !(_armPow isEqualType 0) then { _armPow = 0; };
    private _hasArty = (_x getOrDefault ["hasArty", false]) isEqualTo true;
    private _tTags = "";
    if (_aaLvl >= 2) then { _tTags = _tTags + " AA2"; } else { if (_aaLvl >= 1) then { _tTags = _tTags + " AA1"; }; };
    if (_armPow > 0) then { _tTags = _tTags + format [" ARM:%1", round _armPow]; };
    if (_hasArty) then { _tTags = _tTags + " ARTY"; };

    private _thrKey = str _forEachIndex;
    ["thrArea_" + _thrKey, _pos, "ELLIPSE", "", "ColorRed", "", [_spread, _spread], 0, "DiagGrid", 0.6] call _fnc_marker;
    if (_aaLvl >= 1) then {
        private _aaRad = [1100, 2200] select (_aaLvl >= 2);
        private _aaCol = ["ColorOrange", "ColorRed"] select (_aaLvl >= 2);
        ["thrAA_" + _thrKey, _pos, "ELLIPSE", "", _aaCol, "", [_aaRad, _aaRad], 0, "Border", 0.35] call _fnc_marker;
    };
    ["thr_" + _thrKey, _pos, "ICON", "mil_warning", "ColorRed",
        format ["THREAT %1 (%2)%3", round _tPower, _tCount, _tTags], [0.8, 0.8]] call _fnc_marker;
} forEach (_cmd getOrDefault ["threats", []]);

// ---------------------------------------------------------------- own groups
private _groupData = _cmd getOrDefault ["groupData", createHashMap];
if !(_groupData isEqualType createHashMap) then { _groupData = createHashMap; };
private _airlifts = _cmd getOrDefault ["airlifts", createHashMap];
if !(_airlifts isEqualType createHashMap) then { _airlifts = createHashMap; };
private _taskColors = createHashMapFromArray [
    ["ATTACK", "ColorRed"], ["DEFEND", "ColorBlue"], ["PATROL", "ColorGreen"],
    ["RETREAT", "ColorOrange"], ["REINFORCE", "ColorYellow"], ["SUPPORT", "ColorPink"],
    ["IDLE", "ColorGrey"], ["TRANSPORT", "ColorWhite"], ["TRANSPORTED", "ColorKhaki"],
    ["RTB", "ColorBrown"], ["SUPPLY", "ColorGUER"], ["RESUPPLY", "ColorGUER"], ["TOW", "ColorGUER"], ["RECON", "ColorCIV"], ["AMBUSH", "ColorCIV"], ["FEINT", "ColorCIV"], ["COVER", "ColorCIV"]
];
private _typeIcons = createHashMapFromArray [
    ["INF", "inf"], ["MOTOR", "motor_inf"], ["MECH", "mech_inf"], ["ARMOR", "armor"],
    ["HELI", "air"], ["PLANE", "plane"], ["ARTY", "art"], ["STATIC", "installation"], ["NAVAL", "naval"]
];

{
    private _grp = _x;
    if (isNull _grp) then { continue };
    private _ldr = [_grp] call AIC_fnc_groupLeader;
    if (isNull _ldr || { !alive _ldr }) then { continue };
    private _hash = hashValue _grp;
    private _rec = _groupData getOrDefault [_hash, createHashMap];
    if (count _rec == 0) then { continue };

    private _leaderPos = getPosATL _ldr;
    private _type = _rec getOrDefault ["type", "INF"];
    private _task = _rec getOrDefault ["task", "IDLE"];
    private _strength = _rec getOrDefault ["strength", 1];
    if !(_strength isEqualType 0) then { _strength = 1; };
    private _cache = _rec getOrDefault ["cache", []];
    private _cached = _cache isEqualType [] && { _cache isNotEqualTo [] };
    private _parked = _cached || { (_rec getOrDefault ["parked", false]) isEqualTo true } || { dynamicSimulationEnabled _grp };
    private _stateTag = if (_cached) then { " C" } else { ["", " Z"] select _parked };
    private _taskPos = _rec getOrDefault ["taskPos", []];

    private _extra = "";
    private _transport = _rec getOrDefault ["transport", grpNull];
    if !(_transport isEqualType grpNull) then { _transport = grpNull; };
    if (_task == "TRANSPORT") then {
        private _carried = [];
        if (!isNull _transport) then { _carried pushBackUnique _transport; };
        private _riders = _rec getOrDefault ["riders", []];
        if (_riders isEqualType []) then {
            {
                if (_x isEqualType grpNull && { !isNull _x }) then { _carried pushBackUnique _x; };
            } forEach _riders;
        };
        if (_carried isNotEqualTo []) then {
            _extra = format [" (%1)", (_carried apply { groupId _x }) joinString ", "];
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
    if (_task == "ATTACK" && { (_rec getOrDefault ["staged", false]) isEqualTo true }) then { _role = _role + " STG"; };
    if ((_rec getOrDefault ["overwatch", false]) isEqualTo true) then { _role = _role + " OVR"; };
    if ((_rec getOrDefault ["aborting", false]) isEqualTo true) then { _role = _role + " ABRT"; };
    private _atVal = _rec getOrDefault ["antiArmor", 0];
    if (_atVal isEqualType 0 && { _atVal >= 2 }) then { _role = _role + format [" AT:%1", round _atVal]; };
    private _brokenUntil = _rec getOrDefault ["brokenUntil", -1];
    private _morale = _rec getOrDefault ["morale", 1];
    if !(_morale isEqualType 0) then { _morale = 1; };
    private _spirit = call {
        if (_brokenUntil isEqualType 0 && { _brokenUntil > time }) exitWith { " BROKEN" };
        if (_morale < 1) exitWith { format [" M%1", round (_morale * 100)] };
        ""
    };

    ["grp_" + _hash, _leaderPos, "ICON", _iconPrefix + (_typeIcons getOrDefault [_type, "unknown"]), _sideColor,
        format ["%1 %2 %3%4%5%6%7%8", groupId _grp, _task, round (_strength * 100), "%", _role, _spirit, _extra, _stateTag],
        [0.7, 0.7], 0, "Solid", [1, 0.4] select _parked] call _fnc_marker;

    if (_task == "TRANSPORTED") then {
        // drop point: LZ helipad of the transport, else transport/own dropPos (paradrop/ground/riders),
        // else TR UNLOAD waypoint, else airlift destination/jump point, else transport taskPos, else own taskPos
        private _drop = [];
        private _tRec = if (!isNull _transport) then { _groupData getOrDefault [hashValue _transport, createHashMap] } else { createHashMap };
        if (_tRec isEqualType createHashMap && { count _tRec > 0 }) then {
            private _lz = _tRec getOrDefault ["lz", objNull];
            if (_lz isEqualType objNull && { !isNull _lz }) then { _drop = getPosATL _lz; };
            if (_drop isEqualTo []) then {
                private _tdp = _tRec getOrDefault ["dropPos", []];
                if (_tdp isEqualType [] && { count _tdp >= 2 }) then { _drop = _tdp; };
            };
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
        ["drop_" + _hash, _leaderPos, _drop, "ColorKhaki", 8, 0.7] call _fnc_line;

        private _finalPos = _final getOrDefault ["pos", []];
        if (_drop isNotEqualTo []) then {
            ["dropNext_" + _hash, _drop, _finalPos, _taskColors getOrDefault [_final getOrDefault ["task", ""], "ColorBlack"], 3, 0.5, "Grid"] call _fnc_line;
        };
    } else {
        if (_task != "IDLE" && { _taskPos isEqualType [] } && { count _taskPos >= 2 }) then {
            ["line_" + _hash, _leaderPos, _taskPos, _taskColors getOrDefault [_task, "ColorBlack"], 4, [0.6, 0.3] select _parked] call _fnc_line;
        };
    };
} forEach (_cmd getOrDefault ["groups", []]);

isNil {
    {
        if !(_x in _seenKeys) then {
            private _m = _markerMap deleteAt _x;
            if (!isNil "_m" && { _m isEqualType "" } && { _m isNotEqualTo "" }) then {
                _markerState deleteAt _m;
                if (markerShape _m isNotEqualTo "") then { deleteMarker _m; };
            };
        };
    } forEach (keys _markerMap);
    {
        if (!(_x in _activeSet)) then {
            _markerState deleteAt _x;
            if (markerShape _x isNotEqualTo "") then { deleteMarker _x; };
        };
    } forEach _existing;
    _cmd set ["markers", _activeMarkers];
};

count _activeMarkers
