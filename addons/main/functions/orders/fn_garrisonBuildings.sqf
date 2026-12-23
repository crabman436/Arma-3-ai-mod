/*
 * Name: AIC_fnc_garrisonBuildings
 * Description:
 *   Hands out the defensive positions of an infantry group around a centre.
 *   Unscheduled and one-shot: units get their target (doMove / orderGetIn)
 *   and the unit variable "AIC_garrisonPos"; AIC_fnc_monitorGarrison settles
 *   them on later commander cycles once they arrive. Every unit on foot
 *   except players takes part, the leader last. In order:
 *   Who gets which place goes by what he is (AIC_fnc_manRole, setting
 *   "rolePosts"; off: as they come): riflemen man the static weapons, a
 *   marksman or a rifleman stands sentry, the machine gunner, the men with
 *   launchers and the marksman get the first place in a house, a rifleman or
 *   the medic the next one. The leader stays last.
 *     1. Static weapons. Empty, armed, unlocked static weapons in the radius
 *        (no mortars) are manned, by at most half of the group. The gunner
 *        keeps the unit variable "AIC_gunnerOf" (AIC_fnc_classifyGroup still
 *        counts him as infantry) and the gun "AIC_gunner".
 *     2. Sentries. A group of 4 or more posts one, of 7 or more two, at the
 *        edge of the place (0.6 to 1.15 radius out): the highest free
 *        position of the edge buildings within 80 m of the post (one metre
 *        of height worth AIC_BUILDING_HEIGHT_W m of distance: a tower or a
 *        roof before the cottage next to the post), or a terrain post on
 *        high ground with trees (AIC_fnc_bestPlace) when there is no building. The
 *        bearings are the group's sector (its own slice of the place), the
 *        threat's side first when one is known. Sentries get the unit
 *        variable "AIC_sentry"; AIC_fnc_sentryWatch raises the alarm when
 *        one recognises an enemy. At night (AIC_fnc_timeToNight 0: sunOrMoon
 *        below AIC_NIGHT_SUN, or outside sunrise..sunset) the count doubles, up to half the group (a 4-man group posts
 *        two), spread wider around the facing; the count is set when the
 *        positions are handed out.
 *     3. Buildings. Spread over the group's sector: buildings are ranked by
 *        their distance to the sector's anchor less their height (the
 *        highest free position, AIC_BUILDING_HEIGHT_W m per metre) and size
 *        (1.5 m per free position, up to 8), so towers, office blocks and
 *        roofs come before the cottages next to the anchor. Each takes
 *        AIC_GARRISON_PER_BUILDING units, a big one (more than 4 positions)
 *        one more per 4 positions up to AIC_GARRISON_PER_BUILDING_MAX, and
 *        a building within 20 m of one already used is skipped while others
 *        remain, so one squad covers a street, not a single house. Within a
 *        building high positions, positions near the threat and those with a
 *        view to the side the squad watches go first, and each man gets a
 *        side of his own to look out of (AIC_fnc_bestPost, setting
 *        "windowPosts"; a building nobody can look out of comes last, and the
 *        blind rooms of one with windows stay empty); one
 *        the AI cannot get to is left out as soon as somebody has failed
 *        there (AIC_fnc_postReach). A position is claimed through the building variable
 *        "AIC_claims" and the unit variable "AIC_buildingPos", so two groups
 *        in one town never take the same spot.
 *     4. Perimeter. Whoever is left (open ground, a full town) spreads on a
 *        ring around the centre, an arc towards the threat or the sector,
 *        next to a tree, rock or wall when one is close.
 *
 * Parameters:
 *   0: GROUP  - infantry group (must be local, the server commands it)
 *   1: ARRAY  - centre position
 *   2: NUMBER - (optional) search radius, default 150 (clamped to 30..200)
 *   3: ARRAY  - (optional) position of the nearest threat, default [] (none)
 *   4: BOOL   - (optional) man static weapons, default true
 *   5: NUMBER - (optional) the group's sector: bearing from the centre, -1
 *               for none (whole place), default -1
 *   6: BOOL   - (optional) sentries only, default false: a change of the
 *               watch at dusk. Only the extra sentries the night asks for
 *               are posted (the count for the whole group on foot, minus the
 *               sentries already posted), on the far side of the facing (the
 *               day sentries hold the near side), taken from the men on the
 *               perimeter first, then from the buildings. Nobody else moves:
 *               no static weapons, buildings or perimeter.
 *
 * Returns:
 *   NUMBER - number of units given a position (sentries only: sentries posted)
 *
 * Example:
 *   private _sent = [_group, _rec get "taskPos", 150, _threatPos, true, 90] call AIC_fnc_garrisonBuildings;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_group", grpNull, [grpNull]],
    ["_center", [], [[]]],
    ["_radius", 150, [0]],
    ["_threatPos", [], [[]]],
    ["_manStatics", true, [true]],
    ["_sector", -1, [0]],
    ["_sentriesOnly", false, [false]]
];

if (isNull _group || {count _center < 2}) exitWith {0};
private _leader = leader _group;
if (isNull _leader) exitWith {0};
_radius = (_radius min 200) max 30;
private _c = [_center select 0, _center select 1, 0];
private _hasThreat = count _threatPos >= 2;
private _threatDir = if (_hasThreat) then {_c getDir _threatPos} else {_c getDir _leader};
private _hasSector = _sector >= 0;
private _cmd = [side _group] call AIC_fnc_getCommander;
private _views = count _cmd > 0 && {([_cmd, "windowPosts"] call AIC_fnc_getSetting) isEqualTo true};
private _facing = if (_hasSector) then {_sector} else {_threatDir};

// the leader comes last: he takes what is left
private _free = (units _group) select {
    alive _x && {_x != _leader} && {isNull objectParent _x} && {!isPlayer _x}
    // (not one who is on his way to a gun already, AIC_fnc_manGun)
    && {private _gun = _x getVariable ["AIC_gunnerOf", objNull]; !alive _gun || {(_gun getVariable ["AIC_gunner", objNull]) isNotEqualTo _x} || {!((gunner _gun) in [objNull, _x])}}
};
if (alive _leader && {isNull objectParent _leader} && {!isPlayer _leader}) then {_free pushBack _leader};
if (_free isEqualTo []) exitWith {0};
private _total = count _free;
// the next man for a place: the first of the role that suits it best (not
// for the night's extra sentries: those from outside go first)
private _roles = createHashMap;
if (!_sentriesOnly && {count _cmd > 0} && {([_cmd, "rolePosts"] call AIC_fnc_getSetting) isEqualTo true}) then {
    {_roles set [hashValue _x, [[_x] call AIC_fnc_manRole, "LEADER"] select (_x isEqualTo _leader)]} forEach _free;
};
private _fnc_next = {
    params ["_wantedRoles"];
    private _at = 0;
    if (count _roles > 0) then {
        private _best = 1e6;
        {
            private _rank = _wantedRoles find (_roles getOrDefault [hashValue _x, "RIFLE"]);
            if (_rank < 0) then {_rank = 100};
            if (_rank < _best) then {_best = _rank; _at = _forEachIndex};
        } forEach _free;
    };
    _free deleteAt _at
};
private _forGuns = ["RIFLE", "MARKSMAN", "MG", "LAUNCHER", "MEDIC"];
private _forWatch = ["MARKSMAN", "RIFLE", "MG", "LAUNCHER", "MEDIC"];
private _forFront = ["MG", "LAUNCHER", "MARKSMAN", "RIFLE", "MEDIC"];
private _forInside = ["RIFLE", "MEDIC", "MARKSMAN", "LAUNCHER", "MG"];
{_x setVariable ["AIC_garrisonMoves", nil]} forEach _free;

// release any ex-gunner whose static weapon is gone
private _relGunners = [];
{
    private _gun = _x getVariable ["AIC_gunnerOf", objNull];
    if (!isNull _gun && {!alive _gun || {!((gunner _gun) in [objNull, _x])}}) then {
        if ((_gun getVariable ["AIC_gunner", objNull]) isEqualTo _x) then {_gun setVariable ["AIC_gunner", nil]};
        _x setVariable ["AIC_gunnerOf", nil];
        _relGunners pushBack _x;
    };
} forEach _free;
if (_relGunners isNotEqualTo []) then {
    [_relGunners, "batch", [["unassignVehicle"], ["orderGetIn", false]]] call AIC_fnc_do;
};

// a change of the watch (dusk): only the extra sentries the night asks for
// are posted, taken from the men on the perimeter first (they are outside
// anyway), then from the buildings; the sentries and gunners already posted
// and everybody else stay where they are
private _posted = 0;
private _isNight = ([] call AIC_fnc_timeToNight) == 0;
private _wanted = 0;
if (_sentriesOnly) then {
    _wanted = switch (true) do {
        case (_total >= 7): {2};
        case (_total >= AIC_SENTRY_MIN_GROUP): {1};
        default {0};
    };
    if (_wanted > 0 && {_isNight}) then {
        _wanted = (2 * _wanted) min (floor (_total / 2));
    };
    _posted = {alive _x && {_x getVariable ["AIC_sentry", false]}} count (units _group);
    _wanted = (_wanted - _posted) max 0;
    if (_wanted <= 0) exitWith {};
    _free = _free select {
        !(_x getVariable ["AIC_sentry", false])
        && {isNull (_x getVariable ["AIC_gunnerOf", objNull])}
    };
    if (_free isEqualTo []) exitWith { _wanted = 0; };
    _free = (_free select {(_x getVariable ["AIC_garrisonStance", ""]) isNotEqualTo "UP"}) + (_free select {(_x getVariable ["AIC_garrisonStance", ""]) isEqualTo "UP"});
    _facing = _facing + 180;
};
if (_sentriesOnly && {_wanted <= 0}) exitWith {0};

// (men held at their spots, AIC_fnc_garrisonPath, may be sent to new posts;
// posted vehicles stay held)
[_group, true, [], true] call AIC_fnc_garrisonPath;

// every enterable building of the place, with its free positions cached per call
private _buildings = (nearestObjects [_c, ["House", "Building"], _radius * 1.2, true]) select {alive _x};
private _bpCache = createHashMap;
private _fnc_freePositions = {
    params ["_b"];
    private _key = hashValue _b;
    if (_key in _bpCache) exitWith {+(_bpCache get _key)};
    private _bps = [_b] call AIC_fnc_freePositions;
    _bpCache set [_key, _bps];
    +_bps
};
private _fnc_claim = {
    params ["_unit", "_b", "_bp", "_stance", ["_watch", -1]];
    [_unit, _b, _bp, _stance, _watch] call AIC_fnc_takePost;
    private _key = hashValue _b;
    if (_key in _bpCache) then {
        private _cached = _bpCache get _key;
        private _idx = _cached find _bp;
        if (_idx >= 0) then {_cached deleteAt _idx};
    };
};

// --- 1. static weapons ---------------------------------------------------------
private _guns = 0;
if (_manStatics && {!_sentriesOnly}) then {
    private _maxGuns = floor (_total / 2);
    // static weapons are entities: the spatial query, nearest first (the
    // group mans the guns of its own ground before those farther out)
    // (sorted as [distance, index]: never an object as a sort key)
    private _found = _c nearEntities [["StaticWeapon"], _radius];
    private _statics = _found apply {[_x distance2D _c, 0]};
    {_x set [1, _forEachIndex]} forEach _statics;
    _statics sort true;
    {
        if (_guns >= _maxGuns) exitWith {};
        private _static = _found select (_x select 1);
        private _owner = _static getVariable ["AIC_gunner", objNull];
        if (
            alive _static
            && {isNull (gunner _static)}
            && {(locked _static) != 2}
            && {getNumber (configOf _static >> "artilleryScanner") != 1}
            && {((magazinesAllTurrets _static) findIf {(_x select 2) > 0}) >= 0}
            && {!alive _owner || {(_owner getVariable ["AIC_gunnerOf", objNull]) isNotEqualTo _static}}
            && {!([_cmd, _static] call AIC_fnc_deadlyGun)}
        ) then {
            private _unit = [_forGuns] call _fnc_next;
            [_unit, "batch", [["assignAsGunner", _static], ["allowGetIn", true], ["orderGetIn", true]]] call AIC_fnc_do;
            _unit setVariable ["AIC_gunnerOf", _static];
            _unit setVariable ["AIC_garrisonPos", getPosATL _static];
            _static setVariable ["AIC_gunner", _unit];
            _guns = _guns + 1;
        };
    } forEach _statics;
};

// --- 2. sentries at the edge ---------------------------------------------------
private _sentries = 0;
if (!_sentriesOnly) then {
    private _men = count _free;
    _wanted = switch (true) do {
        case (_men >= 7): {2};
        case (_men >= AIC_SENTRY_MIN_GROUP): {1};
        default {0};
    };
    // the dark: twice the eyes on the edge, never more than half the group
    // (night as AIC_fnc_timeToNight sees it: dark, or outside sunrise..sunset)
    if (_wanted > 0 && {_isNight}) then {
        _wanted = (2 * _wanted) min (floor (_men / 2));
    };
};
if (_wanted > 0) then {
    private _bearings = switch (_wanted) do {
        case 1: {[_facing]};
        case 2: {[_facing - 35, _facing + 35]};
        default {
            // spread over 210 degrees around the facing
            private _list = [];
            for "_i" from 0 to (_wanted - 1) do {_list pushBack (_facing - 105 + 210 * _i / (_wanted - 1))};
            _list
        };
    };
    if (_hasThreat && {_hasSector} && {!_sentriesOnly}) then {_bearings set [0, _threatDir]};
    private _edge = _buildings select {
        private _d = _x distance2D _c;
        _d >= (_radius * 0.6) && {_d <= (_radius * 1.15)}
    };
    {
        if (_free isEqualTo []) exitWith {};
        private _bearing = _x;
        private _post = _c getPos [_radius * 0.85, _bearing];
        private _unit = [_forWatch] call _fnc_next;
        _unit setVariable ["AIC_sentry", true];

        // the highest free position of the edge buildings within 80 m of the
        // post (a tower, a roof: one metre up is worth AIC_BUILDING_HEIGHT_W m
        // of distance), so the sentry looks out over the place
        private _best = objNull;
        private _high = [];
        private _bestScore = 1e9;
        {
            private _d = _x distance2D _post;
            if (_d < 80) then {
                private _bps = [_x] call _fnc_freePositions;
                if (_bps isNotEqualTo []) then {
                    private _top = _bps select 0;
                    {if ((_x select 2) > (_top select 2)) then {_top = _x}} forEach _bps;
                    private _score = _d - AIC_BUILDING_HEIGHT_W * (_top select 2);
                    if (_score < _bestScore) then {_bestScore = _score; _best = _x; _high = _top};
                };
            };
        } forEach _edge;
        if (!isNull _best) then {
            private _watch = -1;
            if (_views) then {
                ([_best, [_best] call _fnc_freePositions, _bearing] call AIC_fnc_bestPost) params ["_pos", "_dir"];
                _high = _pos;
                _watch = _dir;
            };
            [_unit, _best, _high, "UP", _watch] call _fnc_claim;
        } else {
            // no building out there: a terrain post on high ground with trees
            private _p = [_post, 60, "hills + trees - 10*sea"] call AIC_fnc_bestPlace;
            if (_p isEqualTo []) then {
                // the post itself, or the nearest dry point on its bearing towards the centre
                _p = [];
                {
                    private _q = _c getPos [_radius * _x, _bearing];
                    if (!surfaceIsWater _q) exitWith {_p = [_q select 0, _q select 1, 0]};
                } forEach [0.85, 0.7, 0.6, 0.45];
                if (_p isEqualTo []) then {_p = +_c};
            };
            // a man leaving a building for the post gives his place there up
            _unit setVariable ["AIC_buildingPos", nil];
            _unit setVariable ["AIC_garrisonWatch", nil];
            _unit setVariable ["AIC_garrisonSpot", nil];
            [_unit, "doMove", _p] call AIC_fnc_do;
            _unit setVariable ["AIC_garrisonPos", _p];
            _unit setVariable ["AIC_garrisonStance", "MIDDLE"];
        };
        _sentries = _sentries + 1;
    } forEach _bearings;
};

if (_sentriesOnly) exitWith {
    if (_sentries > 0) then {
        ["garrison: group %1 posts %2 more sentr%3 for the night", [groupId _group, _sentries, ["y", "ies"] select (_sentries > 1)]] call AIC_fnc_log;
    };
    _sentries
};

// --- 3. buildings, spread over the sector --------------------------------------
private _inside = 0;
if (_free isNotEqualTo [] && {_buildings isNotEqualTo []}) then {
    // the anchor: the sector's middle, else the threatened edge, else the centre
    private _anchor = switch (true) do {
        case (_hasSector): {_c getPos [_radius * 0.35, _sector]};
        case (_hasThreat): {_c getPos [_radius * 0.35, _threatDir]};
        default {_c};
    };
    // pre-sort candidates by cheap boundingBox proxy before querying buildingPos -1,
    // and stop scanning once enough enterable buildings and free positions are collected
    private _needMen = count _free;
    private _proxy = [];
    {
        private _bb = boundingBoxReal _x;
        private _dim = (_bb select 1) vectorDiff (_bb select 0);
        private _h = (_dim select 2) max 0;
        private _area = ((_dim select 0) max 0) * ((_dim select 1) max 0);
        _proxy pushBack [(_x distance2D _anchor) - AIC_BUILDING_HEIGHT_W * _h - 1.5 * ((_area / 25) min 8), _forEachIndex];
    } forEach _buildings;
    _proxy sort true;

    private _minBuildings = _needMen + 16;
    private _minPositions = (_needMen * 3) + 12;
    private _collectedPos = 0;
    private _order = [];
    private _freeOf = createHashMap;
    {
        private _idx = _x select 1;
        private _b = _buildings select _idx;
        private _bps = [_b] call _fnc_freePositions;
        if (_bps isEqualTo []) then { continue };
        private _top = 0;
        {_top = _top max (_x select 2)} forEach _bps;
        _freeOf set [_idx, _bps];
        _order pushBack [(_b distance2D _anchor) - AIC_BUILDING_HEIGHT_W * _top - 1.5 * ((count _bps) min 8), _idx];
        _collectedPos = _collectedPos + (count _bps);
        if ((count _order) >= _minBuildings && {_collectedPos >= _minPositions}) exitWith {};
    } forEach _proxy;
    _order sort true;

    private _used = [];
    // first only buildings well apart from each other, then the rest, last those
    // nobody can look out of (setting "windowPosts")
    {
        private _pass = _x;
        {
            if (_free isEqualTo []) exitWith {};
            private _idx = _x select 1;
            private _b = _buildings select _idx;
            if (_b in _used) then {continue};
            if (_pass == 0 && {(_used findIf {(_x distance2D _b) < 20}) >= 0}) then {continue};
            private _bps = _freeOf getOrDefault [_idx, []];
            if (_bps isEqualTo []) then {continue};

            // a big building takes more men: one more per 4 positions over 4
            private _cap = (AIC_GARRISON_PER_BUILDING + floor (((count _bps) - 4) / 4)) max AIC_GARRISON_PER_BUILDING;
            _cap = _cap min AIC_GARRISON_PER_BUILDING_MAX;
            if (_views) then {
                // each man out of another side, if he can
                private _left = +_bps;
                private _dirs = [];
                for "_i" from 1 to _cap do {
                    if (_free isEqualTo [] || {_left isEqualTo []}) exitWith {};
                    ([_b, _left, _facing, _threatPos, _dirs] call AIC_fnc_bestPost) params ["_pos", "_dir"];
                    if (_dir < 0 && {_pass < 2}) exitWith {};
                    [[[_forInside, _forFront] select (_i == 1 && {_dir >= 0})] call _fnc_next, _b, _pos, "UP", _dir] call _fnc_claim;
                    _left deleteAt (_left find _pos);
                    if (_dir >= 0) then {_dirs pushBack _dir};
                    _inside = _inside + 1;
                    _used pushBackUnique _b;
                };
                continue;
            };

            // high up first; 10 m closer to the threat is worth one metre of height;
            // prefer positions with an unobstructed 12 m outward firing lane
            private _rank = [];
            {
                private _pAsl = (AGLToASL _x) vectorAdd [0, 0, 1.5];
                private _faceDir = if (_hasThreat) then {_x getDir _threatPos} else {_facing};
                private _outAsl = _pAsl vectorAdd [12 * (sin _faceDir), 12 * (cos _faceDir), 0];
                private _clearBonus = if (!lineIntersects [_pAsl, _outAsl, _b, objNull]) then {-4} else {0};
                _rank pushBack [(if (_hasThreat) then {(_x distance2D _threatPos) / 10} else {0}) - (_x select 2) + _clearBonus + random 1, _forEachIndex];
            } forEach _bps;
            _rank sort true;
            for "_i" from 0 to (((count _rank) min _cap) - 1) do {
                if (_free isEqualTo []) exitWith {};
                [[[_forInside, _forFront] select (_i == 0)] call _fnc_next, _b, _bps select ((_rank select _i) select 1), "UP"] call _fnc_claim;
                _inside = _inside + 1;
            };
            _used pushBack _b;
        } forEach _order;
        if (_free isEqualTo []) exitWith {};
    } forEach ([[0, 1], [0, 1, 2]] select _views);
};

// --- 4. perimeter --------------------------------------------------------------
private _ring = count _free;
if (_ring > 0) then {
    private _arc = [360, 200] select (_hasThreat || _hasSector);
    private _ringR = ((15 + 3 * _ring) min 45) + random 10;
    // groups on the same ground do not share one ring
    private _start = _facing - _arc / 2 + random 20;
    {
        private _dir = _start + _arc * (_forEachIndex + 0.5) / _ring;
        private _p = _c getPos [_ringR, _dir];
        private _cover = nearestTerrainObjects [_p, ["TREE", "SMALL TREE", "BUSH", "ROCK", "ROCKS", "WALL", "FENCE"], 8, true];
        // just behind the cover, seen from the outside
        if (_cover isNotEqualTo []) then {_p = (getPosATL (_cover select 0)) getPos [1.5, _dir + 180]};
        if (surfaceIsWater _p) then {_p = _c};
        _p = [_p select 0, _p select 1, 0];
        [_x, "doMove", _p] call AIC_fnc_do;
        _x setVariable ["AIC_garrisonPos", _p];
        _x setVariable ["AIC_garrisonSpot", nil];
        _x setVariable ["AIC_garrisonWatch", nil];
        _x setVariable ["AIC_garrisonStance", "MIDDLE"];
    } forEach _free;
};

["garrison: group %1 takes position%2: %3 in buildings, %4 sentries, %5 on static weapons, %6 on the perimeter", [
    groupId _group, if (_hasSector) then {format [" (sector %1)", round _sector]} else {""}, _inside, _sentries, _guns, _ring
]] call AIC_fnc_log;

_total
