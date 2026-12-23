// posts of vehicles with room to shoot (setting "fieldOfFire"): the posts at the approaches and on the outposts of a
// city, two villages and the air base, as they were and with the clearer place near by; what three vehicles of
// each village get with the setting off and on; and one APC that drives to such a post. What a gunner sees is
// counted here on its own: of 13 directions across his front, those free for 80 m or more. The marks: two directions
// more on average than the posts as they were, half as many that see next to nothing, 43 m between two posts
private _id = "FIELDS";
private _c = [independent, [["fortifyObjectives", false]]] call AIC_T_cmd;
private _set = _c get "settings";
private _fnc_free = {
    params ["_p", "_dir", ["_but", objNull]];
    private _eye = [_p select 0, _p select 1, (getTerrainHeightASL _p) + 2.2];
    {
        private _to = _p getPos [80, _dir + _x];
        !terrainIntersectASL [_eye, [_to select 0, _to select 1, (getTerrainHeightASL _to) + 2]]
        && { !(lineIntersects [_eye, [_to select 0, _to select 1, (getTerrainHeightASL _to) + 2], _but]) }
    } count [-42, -35, -28, -21, -14, -7, 0, 7, 14, 21, 28, 35, 42]
};
private _fnc_mean = { params ["_l"]; if (_l isEqualTo []) exitWith { 0 }; private _s = 0; { _s = _s + _x } forEach _l; _s / count _l };

private _af = +(((call AIC_fnc_airfields) select 0) select 1);
private _places = [["Air base", [_af select 0, _af select 1, 0], 500, "BASE"]];
{
    _x params ["_at", "_types", "_r"];
    {
        private _p = locationPosition _x;
        _places pushBack [text _x, [_p select 0, _p select 1, 0], _r, "LOCATION"];
    } forEach ((nearestLocations [_at, _types, 6000]) select [0, [1, 2] select ("NameVillage" in _types)]);
} forEach [[[3600, 13100, 0], ["NameCityCapital", "NameCity"], 600], [[3600, 13100, 0], ["NameVillage"], 200]];
[_id, count _places == 4, format ["setup: %1", _places apply { _x select 0 }]] call AIC_T_check;

private _all = [[], []];
private _blind = [0, 0];
private _villages = [];
private _moved = [0, 0]; // clearer places at the approaches, on the outposts
{
    _x params ["_name", "_p", "_r", "_kind"];
    private _obj = [_c, _p, _name, _r, 5, _kind] call AIC_fnc_addObjective;
    _obj set ["owner", independent];
    if (_r == 200) then { _villages pushBack _obj };
    private _t = diag_tickTime;
    private _layout = [_obj] call AIC_fnc_garrisonLayout;
    private _ms = 1000 * (diag_tickTime - _t);
    _t = diag_tickTime;
    [_layout, _p] call AIC_fnc_clearPosts;
    private _msClear = 1000 * (diag_tickTime - _t);
    private _posts = (_layout getOrDefault ["slots", []]) select { (_x select 3) in ["APPROACH", "OUTPOST"] };
    private _lines = [];
    private _bad = [];
    private _was = [];
    private _now = [];
    {
        _x params ["_slot", "_at", "_dir", "", "", "", "", "_field", "_clear"];
        private _a = [_at, _dir] call _fnc_free;
        private _b = if (_clear isEqualTo []) then { _a } else { [_clear select 0, _dir] call _fnc_free };
        _was pushBack _a;
        _now pushBack _b;
        if (_a < 4) then { _blind set [0, (_blind select 0) + 1] };
        if (_b < 4) then { _blind set [1, (_blind select 1) + 1] };
        _lines pushBack format ["%1 %2/%3 -> %4/%5", _slot, _field, _a, if (_clear isEqualTo []) then { "same" } else { format ["%1 m off %2", round ((_clear select 0) distance2D _at), _clear select 1] }, _b];
        if (_clear isNotEqualTo []) then {
            private _q = _clear select 0;
            private _k = parseNumber ((_x select 3) isEqualTo "OUTPOST");
            _moved set [_k, (_moved select _k) + 1];
            if (isOnRoad _q || { surfaceIsWater _q } || { (_q distance2D _at) > 0.6 * (_layout get "ringR") + 60 } || { ((_q nearRoads 70) findIf { !((getRoadInfo _x) select 2) }) < 0 && { _layout get "large" } }) then { _bad pushBack _slot };
            if ((_posts findIf { (_x select 0) isNotEqualTo _slot && { ((if ((_x select 8) isEqualTo []) then { _x select 1 } else { (_x select 8) select 0 }) distance2D _q) < 43 } }) >= 0) then { _bad pushBack format ["%1 beside another", _slot] };
        };
    } forEach _posts;
    (_all select 0) append _was;
    (_all select 1) append _now;
    diag_log text format ["AIC_TEST|FIELDS|RESULT|%1: %2 posts outside, free directions of 13: %3 before, %4 now; layout %5 ms, clearer places %7 ms; %6", _name, count _posts, ([_was] call _fnc_mean) toFixed 1, ([_now] call _fnc_mean) toFixed 1, round _ms, _lines, round _msClear];
    [_id, _posts isNotEqualTo [] && { _bad isEqualTo [] }, format ["%1: the clearer places are dry, off the road and near the post (not: %2)", _name, _bad]] call AIC_T_check;
    sleep 0.1;
} forEach _places;
_all params ["_was", "_now"];
[_id, count _was >= 20 && { ([_now] call _fnc_mean) >= ([_was] call _fnc_mean) + 2 }, format ["%1 posts: %2 of 13 directions free before, %3 now", count _was, ([_was] call _fnc_mean) toFixed 1, ([_now] call _fnc_mean) toFixed 1]] call AIC_T_check;
[_id, (_moved select 0) > 0, format ["clearer places found: %1 at the approaches, %2 on the outposts", _moved select 0, _moved select 1]] call AIC_T_check;
// (not each of them has a better place near by)
[_id, (_blind select 1) <= 0.5 * (_blind select 0), format ["posts that see next to nothing: %1 before, %2 now", _blind select 0, _blind select 1]] call AIC_T_check;

// --- what vehicles really get: three in each village, handed out with the setting off and on
private _got = [[], []];
private _apc = [];
{
    private _obj = _x;
    private _p = _obj get "pos";
    private _groups = [];
    {
        private _q = [_p getPos [60, _forEachIndex * 120], 120] call AIC_fnc_roadPos;
        private _v = [_x, _q] call AIC_T_veh;
        // (along the street, not across it between the walls)
        private _road = roadAt _q;
        if (!isNull _road) then { (getRoadInfo _road) params ["", "", "", "", "", "", "_a", "_b"]; (_v select 0) setDir (_a getDir _b) };
        _groups pushBack _v;
        sleep 0.2;
    } forEach ["I_APC_Wheeled_03_cannon_F", "I_MRAP_03_hmg_F", "I_MRAP_03_hmg_F"];
    sleep 1;
    [_c] call AIC_fnc_registerGroups;
    [_c] call AIC_fnc_updateGroups;
    // (the post of a squad that does not defend this place is free again: without this all three get the same one)
    private _recs = _groups apply { (_c get "groupData") getOrDefault [hashValue (_x select 1), createHashMap] };
    private _were = _recs apply { [_x getOrDefault ["task", "IDLE"], _x getOrDefault ["objective", ""]] };
    { _x set ["task", "DEFEND"]; _x set ["objective", _obj get "id"] } forEach _recs;
    [_id, (_groups findIf { !canMove (_x select 0) }) < 0 && { (_recs findIf { !((_x getOrDefault ["type", ""]) in ["MOTOR", "MECH", "ARMOR"]) }) < 0 },
        format ["setup: three vehicles in %1 that can move (%2)", _obj get "name", _recs apply { _x getOrDefault ["type", ""] }]] call AIC_T_check;
    // (the clearer places are looked for when the setting is on, not before)
    private _lay = [_obj] call AIC_fnc_garrisonLayout;
    _lay deleteAt "cleared";
    private _asked = [];
    {
        private _on = _x;
        _set set ["fieldOfFire", _on];
        _obj set ["vehPosts", createHashMap];
        {
            { (_got select (parseNumber _on)) pushBack ([_x select 1, _x select 2] call _fnc_free) } forEach ([_c, _x select 1, _obj] call AIC_fnc_garrisonVehicles);
        } forEach _groups;
        _asked pushBack ("cleared" in _lay);
    } forEach [false, true];
    [_id, _asked isEqualTo [false, true], format ["%1: clearer places looked for with the setting off, on: %2", _obj get "name", _asked]] call AIC_T_check;
    { _x set ["task", (_were select _forEachIndex) select 0]; _x set ["objective", (_were select _forEachIndex) select 1] } forEach _recs;
    // a threat on the side of an approach where nobody can shoot far: the first one still stands on that side (if there
    // is an outpost there to stand at)
    private _slots = ([_obj] call AIC_fnc_garrisonLayout) get "slots";
    private _i = _slots findIf {
        private _b = _x select 4;
        (_x select 3) isEqualTo "APPROACH" && { (_slots findIf { (_x select 3) isEqualTo "OUTPOST" && { (_x select 7) >= 7 } && { (abs ((((_x select 4) - _b + 540) % 360) - 180)) <= 45 } }) >= 0 }
    };
    if (_i < 0) then { diag_log text format ["AIC_TEST|%1|INFO|%2: no approach with an outpost beside it", _id, _obj get "name"] };
    if (_i >= 0) then {
        private _slot = _slots select _i;
        private _kept = [_slot select 7, _slot select 8];
        _slot set [7, 1];
        _slot set [8, []];
        _obj set ["vehPosts", createHashMap];
        private _dir = _slot select 4;
        private _post = ([_c, (_groups select 0) select 1, _obj, _p getPos [900, _dir]] call AIC_fnc_garrisonVehicles) param [0, [objNull, _p, 0]];
        private _b = _p getDir (_post select 1);
        private _off = abs (((_b - _dir + 540) % 360) - 180);
        [_id, _off <= 80, format ["%1: threat from %2 deg, its approach is shut in: the post is %3 deg off that side", _obj get "name", round _dir, round _off]] call AIC_T_check;
        _slot set [7, _kept select 0];
        _slot set [8, _kept select 1];
    };
    if (_apc isEqualTo []) then { _apc = [_groups select 0, _obj] };
    _obj set ["vehPosts", createHashMap];
} forEach _villages;
_got params ["_off", "_on"];
[_id, count _on == 6 && { ([_on] call _fnc_mean) >= ([_off] call _fnc_mean) }, format ["free directions of the 6 vehicles in the villages: off %1, on %2", _off, _on]] call AIC_T_check;

// --- one drives there
if (_apc isNotEqualTo []) then {
    (_apc select 0) params ["_v", "_g"];
    private _obj = _apc select 1;
    [_c, _g, "DEFEND", _obj get "pos", _obj get "id", true] call AIC_fnc_issueOrder;
    private _post = _v getVariable ["AIC_vehPost", [[0, 0, 0], 0]];
    private _until = time + 200;
    waitUntil { sleep 1; [_c] call AIC_fnc_monitorOrders; time > _until || { (_v distance2D (_post select 0)) < 15 && { speed _v < 1 } } };
    sleep 3;
    [_id, (_v distance2D (_post select 0)) < 25 && { canMove _v }, format ["the APC reaches its post (%1 m from it), %2 of 13 directions free where it stands", round (_v distance2D (_post select 0)), [getPosATL _v, _post select 1, _v] call _fnc_free]] call AIC_T_check;
};
