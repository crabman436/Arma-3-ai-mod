/*
 * Name: AIC_fnc_orderAssault
 * Description:
 *   Orders one ground group as part of an assault (AIC_fnc_assaultFor). Every
 *   group gets a place of its own, so the assault comes in on a broad front
 *   and not as a crowd on one line: AIC_ASSAULT_AXIS_LANES lanes side by side
 *   on an approach, then a second approach to one side, a third to the other
 *   (assault "axes", 70 degrees off; a side that cannot be used: on the first
 *   one too, behind the others at the assembly area and between their lanes
 *   when they go in), then further rows behind (records "assaultLane",
 *   "assaultAxis", "assaultRow").
 *   State "STAGE": move to its place near the assembly area and hold, vehicles
 *   120 m behind the infantry (with setting "arriveTogether" up to
 *   AIC_TOGETHER_BACK m further back, where the ground hides them from the
 *   place) (record "staged", "stagePos"). On a long march
 *   a waypoint to the side keeps groups from one base off one line.
 *   State "GO":
 *     INF          : to its line of departure, then seek and destroy at a
 *                    walk (speed LIMITED), in line, AWARE as long as nobody
 *                    is there and in COMBAT with an enemy near
 *                    (AIC_fnc_attackPace; setting "steadyAssaults" off:
 *                    COMBAT all the way); in a large town
 *                    on the nearest block nobody has cleared yet
 *                    (AIC_fnc_assaultBlock). A flanking team
 *                    uses its flanking point as line of departure.
 *     Vehicles     : built-up objective with infantry in the assault: to an
 *                    overwatch position outside the town, off the assault's
 *                    axis (AIC_ASSAULT_SBF_OFFSET degrees), on high ground
 *                    with a terrain line of sight to it when there is any
 *                    within 150 m, and hold there, firing in support; round
 *                    the place, not on the roads through it
 *                    (record "overwatch"). Open ground, or
 *                    no infantry: to the line of departure, then seek and
 *                    destroy at a walk, so they do not race ahead.
 *   Roles (realism F, assault "roles" from AIC_fnc_assaultCycle; written to
 *   the group record as "assaultRole", "" without one):
 *     "SBF"        : the overwatch position above, vehicles and infantry
 *                    alike, built-up objective or not, while the assault
 *                    has infantry going in (assault "hasInf")
 *     "ASSAULT"    : in, as above (vehicles with a role ASSAULT go in too)
 *     "SUPPORT"    : armour that goes in behind a squad: it stands where it is
 *                    until AIC_fnc_closeSupport has given it one (record
 *                    "overwatch", "overwatchPos" moves along)
 *     "RESERVE"    : held at its place near the assembly area (as in
 *                    "STAGE": MOVE, then HOLD, AWARE; record "staged")
 *   A group without a role is ordered as before.
 *   Armour in twos (AIC_fnc_armourPair): the second vehicle group has the
 *   lane beside the first one, waits behind it at the assembly area, takes up
 *   overwatch AIC_PAIR_GAP m beside it, and near the objective they move in
 *   turns (AIC_fnc_followWatch with a place instead of a squad).
 *
 * Parameters:
 *   0: GROUP   - group
 *   1: ARRAY   - objective position
 *   2: NUMBER  - objective radius
 *   3: STRING  - group type: "INF", "MOTOR", "MECH" or "ARMOR"
 *   4: ARRAY   - flanking point, [] for none
 *   5: HASHMAP - the assault
 *   6: HASHMAP - the group record
 *
 * Returns:
 *   BOOL - true if the order was applied
 *
 * Example:
 *   [_group, _pos, 300, "INF", [], _assault, _record] call AIC_fnc_orderAssault;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_group", grpNull, [grpNull]],
    ["_pos", [], [[]]],
    ["_radius", 300, [0]],
    ["_type", "INF", [""]],
    ["_via", [], [[]]],
    ["_assault", createHashMap, [createHashMap]],
    ["_record", createHashMap, [createHashMap]]
];

if (isNull _group || {count _pos < 2} || {count _assault == 0}) exitWith {false};
private _leader = [_group, false] call AIC_fnc_groupLeader;
if (isNull _leader) exitWith {false};

private _target = [_pos select 0, _pos select 1, 0];
// its part in a phased assault (AIC_fnc_assaultCycle), "" = none
private _roles = _assault getOrDefault ["roles", createHashMap];
private _role = if (_roles isEqualType createHashMap) then {_roles getOrDefault [hashValue _group, ""]} else {""};
_record set ["assaultRole", _role];
private _isInf = _type isEqualTo "INF";
private _formation = ["WEDGE", "STAG COLUMN"] select _isInf;

// a place of its own: lanes side by side on an approach, then the next
// approach, then a second row behind the first
if ((_record getOrDefault ["assaultId", ""]) isNotEqualTo (_assault get "key")) then {
    private _n = _assault get "slots";
    _assault set ["slots", _n + 1];
    _record set ["assaultId", _assault get "key"];
    _record set ["assaultLane", (_n % AIC_ASSAULT_AXIS_LANES) - floor (AIC_ASSAULT_AXIS_LANES / 2)];
    _record set ["assaultAxis", (floor (_n / AIC_ASSAULT_AXIS_LANES)) % 3];
    _record set ["assaultRow", floor (_n / (3 * AIC_ASSAULT_AXIS_LANES))];
};
// armour in twos: the second one goes beside the first
(if (_type in ["MECH", "ARMOR"]) then {[_assault, _group, _record] call AIC_fnc_armourPair} else {[]}) params [["_pair", createHashMap], ["_other", grpNull], ["_oRec", createHashMap], ["_second", false]];
if (_second && {(_oRec getOrDefault ["assaultId", ""]) isEqualTo (_assault get "key")}) then {
    _record set ["assaultLane", (_oRec get "assaultLane") + 0.5];
    {_record set [_x, _oRec get _x]} forEach ["assaultAxis", "assaultRow"];
};
if (count _pair > 0) then {_pair set ["range", _radius + AIC_PAIR_RANGE]};
private _lane = _record get "assaultLane";
private _row = _record get "assaultRow";

// its approach, if that does not end in the water
private _stage = _assault get "stage";
private _stageDist = if (_stage isEqualTo []) then {0} else {_target distance2D _stage};
private _axes = _assault getOrDefault ["axes", [0, 70, -70]];
private _axis = _record get "assaultAxis";
private _dir = (_assault get "dir") + (_axes select _axis);
// (those on the same approach: in rows at the assembly area, between the lanes when they go in)
private _between = 0;
private _shared = false;
if ((_axes select _axis) == 0) then {
    private _here = [0, 1, 2] select {(_axes select _x) == 0};
    _row = _row * (count _here) + (_here find _axis);
    _between = (_here find _axis) / (count _here);
    _shared = count _here > 1;
};
if (_stage isNotEqualTo [] && {surfaceIsWater (_target getPos [_stageDist, _dir])}) then {_dir = _assault get "dir"};
// (no safe road to that side: from the one where it could assemble, AIC_fnc_safeRoads)
(_record getOrDefault ["roadSide", []]) params [["_sideKey", ""], ["_sideDir", 0]];
if (_sideKey isEqualTo (_assault get "key")) then {
    // (they come from there whatever their approach was: as those who share one)
    _dir = _sideDir;
    _row = (_record get "assaultRow") * 3 + _axis;
    _between = _axis / 3;
    _shared = true;
};

[_group] call AIC_fnc_clearWaypoints;
[_group, "allowFleeing", 0] call AIC_fnc_do;
[_group, "setBehaviourStrong", "AWARE"] call AIC_fnc_do;
[_group, "setCombatMode", "YELLOW"] call AIC_fnc_do;
[_group, "setSpeedMode", "NORMAL"] call AIC_fnc_do;

// a dry spot: the point itself, else the same distance from the target swung
// around in 15 degree steps, else the fallback (never the town itself for a
// place outside it)
private _fnc_dry = {
    params ["_p", ["_fallback", _target]];
    private _d = _target distance2D _p;
    private _b = _target getDir _p;
    private _found = _fallback;
    {
        private _q = _target getPos [_d, _b + _x];
        if (!surfaceIsWater _q) exitWith {_found = [_q select 0, _q select 1, 0]};
    } forEach [0, 15, -15, 30, -30, 45, -45, 60, -60];
    _found
};
// a clear spot for a vehicle near a position
private _fnc_clear = {
    params ["_p"];
    private _e = _p findEmptyPosition [0, 30, typeOf (vehicle _leader)];
    if (_e isEqualTo []) then {_e = _p};
    [_e select 0, _e select 1, 0]
};
// the two of a pair take turns on the way to a place
private _fnc_turns = {
    params ["_p"];
    if (isNull _other) exitWith {};
    _group setVariable ["AIC_follow", [grpNull, _target, _record, false, _p, _pair]];
    if !(_group getVariable ["AIC_followWatch", false]) then {
        _group setVariable ["AIC_followWatch", true];
        [_group] spawn AIC_fnc_followWatch;
    };
};
private _fnc_wp = {
    params ["_p", "_wpType", "_beh", "_speed", "_form", "_done"];
    private _wp = _group addWaypoint [_p, 0];
    _wp setWaypointType _wpType;
    _wp setWaypointBehaviour _beh;
    _wp setWaypointCombatMode (["YELLOW", "RED"] select (_beh isEqualTo "COMBAT"));
    _wp setWaypointSpeed _speed;
    _wp setWaypointFormation _form;
    _wp setWaypointCompletionRadius _done;
    _wp
};

// --- gather (and the reserve waits at the assembly area) ----------------------
if ((_assault get "state") isEqualTo "STAGE" || {_role isEqualTo "RESERVE"}) exitWith {
    // (no assembly area: the reserve holds outside, beyond the overwatch line)
    private _holdDist = [_stageDist, _radius + AIC_ASSAULT_OVERWATCH + 150] select (_stage isEqualTo []);
    private _p = (_target getPos [_holdDist + _row * 150, _dir]) getPos [_lane * AIC_ASSAULT_FRONT, _dir + 90];
    if !(_isInf) then {
        _p = _p getPos [120, _dir];
        private _from = _p;
        _p = [[_p select 0, _p select 1, 0], 100] call AIC_fnc_roadPos;
        // (setting "arriveTogether") they wait where the ground hides them from the middle and
        // the near edge of the place, else as far back as that is looked for
        private _cmd = [side _group] call AIC_fnc_getCommander;
        if (([_cmd, "arriveTogether"] call AIC_fnc_getSetting) isEqualTo true) then {
            private _fnc_seen = {
                params ["_q"];
                private _eye = AGLToASL [_q select 0, _q select 1, 2.5];
                ([0, _radius] findIf {
                    private _e = _target getPos [_x, _dir];
                    !(terrainIntersectASL [_eye, AGLToASL [_e select 0, _e select 1, 2]])
                }) >= 0
            };
            private _places = [_cmd, AIC_PLACE_KEEP_OFF, _assault get "id"] call AIC_fnc_enemyPlaces;
            for "_back" from 100 to AIC_TOGETHER_BACK step 100 do {
                if !([_p] call _fnc_seen) then {break};
                private _q = _from getPos [_back, _dir];
                if (surfaceIsWater _q) then {break};
                _q = [[_q select 0, _q select 1, 0], 100] call AIC_fnc_roadPos;
                // (not in front of another place he holds)
                if ((_places findIf {(_q distance2D (_x select 0)) < (_x select 1)}) >= 0) then {break};
                _p = _q;
            };
        };
        // (both on the same piece of road)
        private _oSpot = _oRec getOrDefault ["stagePos", []];
        if (_second && {(_oRec getOrDefault ["staged", false]) isEqualTo true} && {count _oSpot >= 2} && {(_p distance2D _oSpot) < 30}) then {
            _p = [_oSpot getPos [AIC_PAIR_GAP, _dir]] call _fnc_clear;
        };
    };
    // (a lane in the water: somewhere dry near it, else the assembly area itself)
    _p = [_p, [_stage, _target] select (_stage isEqualTo [])] call _fnc_dry;
    // groups from one base do not march up one line: each goes its own way (but not through
    // the target, for those who come from behind it: assault "keepOut", AIC_fnc_assaultFor)
    private _from = getPosATL _leader;
    private _way = _from distance2D _p;
    private _first = [];
    if (_way > 800) then {
        private _mid = (_from getPos [_way * 0.5, _from getDir _p]) getPos [(_lane * 200) + (random 100) - 50, (_from getDir _p) + 90];
        if (!surfaceIsWater _mid && {(_mid distance2D _target) >= (_assault getOrDefault ["keepOut", 0])}) then {
            _first = [[_mid select 0, _mid select 1, 0], "MOVE", "AWARE", "NORMAL", _formation, 60] call _fnc_wp;
        };
    };
    private _wp = [_p, "MOVE", "AWARE", "NORMAL", _formation, 40] call _fnc_wp;
    [_p, "HOLD", "AWARE", "NORMAL", ["WEDGE", "LINE"] select _isInf, 40] call _fnc_wp;
    [_group, "setCurrentWaypoint", ([_first, _wp] select (_first isEqualTo []))] call AIC_fnc_do;
    _record set ["staged", true];
    _record set ["stagePos", _p];
    true
};

_record set ["staged", false];

// --- armour behind a squad: AIC_fnc_followWatch leads it from here -------------
if (_role isEqualTo "SUPPORT") exitWith {
    private _p = getPosATL _leader;
    _p = [_p select 0, _p select 1, 0];
    private _wp = [_p, "MOVE", "AWARE", "LIMITED", "COLUMN", 40] call _fnc_wp;
    [_group, "setCurrentWaypoint", _wp] call AIC_fnc_do;
    _record set ["overwatch", true];
    _record set ["overwatchPos", _p];
    true
};

private _lanePos = {
    params ["_dist", "_spread", ["_fallback", _target]];
    [_target getPos [_dist, _dir + ((_lane + _between) * _spread)], _fallback] call _fnc_dry
};

// --- vehicles watch over a built-up objective from outside --------------------
// (support by fire: wherever the objective is, infantry included)
if ((_role isEqualTo "SBF" || {_role isEqualTo "" && {!_isInf} && {_assault get "urban"}}) && {_assault get "hasInf"}) exitWith {
    // off the assault's axis (AIC_ASSAULT_SBF_OFFSET, alternating sides by
    // lane): a support-by-fire position on the infantry's own line of advance
    // is masked by the infantry the moment it steps off; from the flank it
    // fires past them onto the near edge and into the place
    private _sbfBearing = _dir + ([-1, 1, 1, -1] select (((_lane + 1) max 0) min 3)) * (AIC_ASSAULT_SBF_OFFSET + _between * 25 + ([0, 0, 25, 25] select (((_lane + 1) max 0) min 3)));
    private _sbfFallback = if (_stage isEqualTo []) then {
        private _fb = _target getPos [_radius + AIC_ASSAULT_OVERWATCH, _assault get "dir"];
        if (surfaceIsWater _fb) then { _target } else { [_fb select 0, _fb select 1, 0] }
    } else {
        _stage
    };
    // never into the town: a wet overwatch spot falls back to the assembly area
    private _p = [_target getPos [_radius + AIC_ASSAULT_OVERWATCH, _sbfBearing], _sbfFallback] call _fnc_dry;
    // high ground near it that can actually see the town (terrain line of sight,
    // 2 m up; vehicles also require flat, clear ground via isFlatEmpty)
    // (those on the same approach look close by first, or they all find the same
    // hill; further off only when nothing close sees the town)
    private _spot = [];
    {
        _spot = [_p, _x, "hills - forest - trees - houses - 10*sea", [7, 0] select _isInf, _target] call AIC_fnc_bestPlace;
        if (_spot isNotEqualTo []) then {break};
    } forEach ([[150], [20, 60, 150]] select _shared);
    if (_spot isNotEqualTo []) then {_p = _spot};
    // in twos: beside the other one, if it has its place outside already
    private _oPlace = _oRec getOrDefault ["overwatchPos", []];
    if (!isNull _other && {(_oRec getOrDefault ["overwatch", false]) isEqualTo true} && {(_oRec getOrDefault ["assaultRole", ""]) isNotEqualTo "SUPPORT"}
        && {count _oPlace >= 2} && {(_oPlace distance2D _target) > (_radius + 50)}) then {
        private _beside = [90, -90] apply {_oPlace getPos [AIC_PAIR_GAP, (_oPlace getDir _target) + _x]};
        _beside = _beside select {!surfaceIsWater _x};
        _spot = [];
        {
            _spot = [_x, 35, "hills - forest - trees - houses - 10*sea", 7, _target] call AIC_fnc_bestPlace;
            if (_spot isNotEqualTo []) then {break};
        } forEach _beside;
        if (_spot isEqualTo [] && {_beside isNotEqualTo []}) then {_spot = [_beside select 0] call _fnc_clear};
        if (_spot isNotEqualTo []) then {_p = _spot};
    };
    // round the place: the shortest way on roads leads straight through it
    private _first = [];
    private _b = _target getDir _leader;
    private _d = _target distance2D _leader;
    private _turn = (((_target getDir _p) - _b + 540) % 360) - 180;
    if (_d > _radius) then {
        private _n = ceil ((abs _turn) / AIC_ASSAULT_ROUND);
        for "_i" from 1 to (_n - 1) do {
            private _q = _target getPos [(_d + ((_target distance2D _p) - _d) * _i / _n) max (_radius + 150), _b + _turn * _i / _n];
            _q = [_q select 0, _q select 1, 0];
            if (!_isInf) then {
                private _road = [_q, 100] call AIC_fnc_roadPos;
                if ((_road distance2D _target) > (_radius + 100)) then {_q = _road};
            };
            if (surfaceIsWater _q) then {continue};
            private _w = [_q, "MOVE", "AWARE", "NORMAL", _formation, 50] call _fnc_wp;
            if (_first isEqualTo []) then {_first = _w};
        };
    };
    private _wp = [_p, "MOVE", "AWARE", "NORMAL", "WEDGE", 40] call _fnc_wp;
    [_p, "HOLD", "AWARE", "LIMITED", "WEDGE", 40] call _fnc_wp;
    [_group, "setCurrentWaypoint", ([_first, _wp] select (_first isEqualTo []))] call AIC_fnc_do;
    _record set ["overwatch", true];
    _record set ["overwatchPos", _p];
    [_p] call _fnc_turns;
    true
};

// --- in at a walk, on a broad front --------------------------------------------
private _start = if (count _via >= 2) then {
    [_via] call _fnc_dry
} else {
    private _rawStart = [_radius + 150 + ([50, 0] select _isInf), 20] call _lanePos;
    if (_isInf && {(_record getOrDefault ["assaultAxis", 0]) > 0}) then {
        private _around = [120, 15] select _shared;
        private _lod = [_rawStart, _around, "forest + trees + hills - 2*houses - 10*sea", 0, [], _target] call AIC_fnc_bestPlace;
        if (_lod isEqualTo []) then {
            _lod = [_rawStart, _around, "forest + trees + hills - 2*houses - 10*sea"] call AIC_fnc_bestPlace;
        };
        if (_lod isNotEqualTo []) then {_lod} else {_rawStart}
    } else {
        _rawStart
    }
};
private _first = [];
if (count _via >= 2 || {(_leader distance2D _target) > (_radius + 200)}) then {
    _first = [_start, "MOVE", "AWARE", "NORMAL", "WEDGE", ([40, 25] select _isInf)] call _fnc_wp;
};
// a large town: the nearest block not cleared yet, then the next one
// (AIC_fnc_sweepBlocks)
// (setting "steadyAssaults": infantry walks in AWARE, AIC_fnc_attackPace)
private _inBeh = ["COMBAT", "AWARE"] select (_isInf && {([[side _group] call AIC_fnc_getCommander, "steadyAssaults"] call AIC_fnc_getSetting) isEqualTo true});
private _block = if (_isInf) then {[_assault, _group, _record] call AIC_fnc_assaultBlock} else {[]};
if (_block isNotEqualTo []) exitWith {
    private _wpB = [_block, "SAD", _inBeh, "LIMITED", "LINE", 30] call _fnc_wp;
    [_group, "setCurrentWaypoint", ([_first, _wpB] select (_first isEqualTo []))] call AIC_fnc_do;
    true
};
// clear the near half of the place on its lane, then sweep through to the
// centre: a group is done once it stands in the middle, not at the edge
// (soft-skinned MOTOR groups hold outside built-up cores to avoid ambush)
private _nearFrac = if (_type == "MOTOR" && {_assault getOrDefault ["urban", false]}) then {0.65} else {0.45};
private _deepFrac = if (_type == "MOTOR" && {_assault getOrDefault ["urban", false]}) then {0.55} else {0.1};
private _wpS = [[_radius * _nearFrac, 40] call _lanePos, "SAD", _inBeh, "LIMITED", ["WEDGE", "LINE"] select _isInf, (_radius * 0.2) max 30] call _fnc_wp;
private _deep = [_radius * _deepFrac, 40] call _lanePos;
[_deep, "SAD", _inBeh, "LIMITED", ["WEDGE", "LINE"] select _isInf, (_radius * 0.15) max 25] call _fnc_wp;
[_group, "setCurrentWaypoint", ([_first, _wpS] select (_first isEqualTo []))] call AIC_fnc_do;
[_deep] call _fnc_turns;

true
