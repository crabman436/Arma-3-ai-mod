// garrison vehicles stay in their posts (setting "vehiclePostsFixed"): five cars and three
// Gorgons in Kavala, the commander's garrison steps every 28 s, an attack from the east that
// for a moment seems to come from the south. Every vehicle takes one post the roads reach and
// keeps it; only a threat that stays on another side brings one group at a time round to its
// other post, and later back to the first one. Anti-air vehicles stand near the middle, apart
private _id = "VEHPOSTS";
private _loc = (nearestLocations [[3600, 13100, 0], ["NameCityCapital", "NameCity"], 2500]) param [0, locationNull];
if (isNull _loc) exitWith { [_id, "no city near Kavala's grid on this map"] call AIC_T_skip; };
private _pos = locationPosition _loc;
_pos = [_pos select 0, _pos select 1, 0];
private _c = [independent, [["fortifyObjectives", false]]] call AIC_T_cmd;
private _gd = _c get "groupData";
private _obj = [_c, _pos, text _loc, 600, 5, "LOCATION"] call AIC_fnc_addObjective;
_obj set ["owner", independent];
private _objId = _obj get "id";
private _fnc_diff = { params ["_a", "_b"]; abs (((_a - _b + 540) % 360) - 180) };

// --- the posts: where the roads reach, apart from the road
private _t = diag_tickTime;
private _layout = [_obj] call AIC_fnc_garrisonLayout;
private _ms = (diag_tickTime - _t) * 1000;
private _slots = _layout getOrDefault ["slots", []];
private _kinds = ["APPROACH", "OUTPOST", "STREET", "CORE"] apply { private _k = _x; { (_x select 3) isEqualTo _k } count _slots };
diag_log text format ["AIC_TEST|%1|INFO|%2 posts (approaches, outposts, streets, middle: %3), %4 on a road, layout worked out in %5 ms", _id, count _slots, _kinds, { _x select 6 } count _slots, round _ms];
// (anti-air vehicles take the free one nearest the middle, a street's as well as one of the middle's own: the
// old town of Kavala has no room beside a road there)
private _middle = (_slots select { (_x select 3) in ["STREET", "CORE"] }) apply { round (_x select 5) };
_middle sort true;
private _nearMiddle = { _x < 250 } count _middle;
[_id, count _slots >= 20 && { (_kinds select 0) >= 3 } && { _nearMiddle >= 3 }, format ["%1 posts for vehicles, %2 of them at approaches, %3 within 250 m of the middle (%4 of its own, the nearest %5 m)", count _slots, _kinds select 0, _nearMiddle, _kinds select 3, _middle select [0, 3]]] call AIC_T_check;
private _far = _slots select { private _p = _x select 1; !(_x select 6) && { ((_p nearRoads 65) findIf { !((getRoadInfo _x) select 2) }) < 0 } };
[_id, _far isEqualTo [], format ["no post is more than 65 m from a road (%1)", _far apply { _x select 0 }]] call AIC_T_check;

// --- the garrison, on the roads of the town
private _groups = [];
private _vehs = [];
private _spots = [];
private _tries = [];
{ private _turn = _x; { _tries pushBack [_turn, _x] } forEach [300, 350, 250, 400, 450, 200] } forEach [0, 15, -15, 30];
{
    private _cls = _x;
    private _i = _forEachIndex;
    private _p = [];
    {
        _x params ["_turn", "_m"];
        private _q = [_pos getPos [_m, _i * 45 + 10 + _turn], 120] call AIC_fnc_roadPos;
        if (isOnRoad _q && { (_spots findIf { (_x distance2D _q) < 25 }) < 0 }) exitWith { _p = _q; };
    } forEach _tries;
    if (_p isEqualTo []) then { continue };
    _spots pushBack _p;
    private _road = roadAt _p;
    private _v = [_cls, _p] call AIC_T_veh;
    if (!isNull _road) then { (getRoadInfo _road) params ["", "", "", "", "", "", "_a", "_b"]; (_v select 0) setDir (_a getDir _b); };
    _vehs pushBack (_v select 0);
    _groups pushBack (_v select 1);
    sleep 0.2;
} forEach ["I_MRAP_03_hmg_F", "I_APC_Wheeled_03_cannon_F", "I_MRAP_03_hmg_F", "I_MRAP_03_hmg_F", "I_APC_Wheeled_03_cannon_F", "I_MRAP_03_hmg_F", "I_APC_Wheeled_03_cannon_F", "I_MRAP_03_hmg_F"];
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _recs = _groups apply { _gd getOrDefault [hashValue _x, createHashMap] };
private _n = count _vehs;
[_id, _n == 8 && { (_recs findIf { (_x getOrDefault ["antiAir", true]) isEqualTo true }) < 0 }, format ["setup: %1 vehicles (%2)", _n, _recs apply { _x getOrDefault ["type", ""] }]] call AIC_T_check;

private _fnc_threat = {
    params ["_dir"];
    _c set ["threats", [createHashMapFromArray [["pos", _pos getPos [1200, _dir]], ["power", 12], ["count", 10], ["radius", 40], ["contacts", []]]]];
};
private _seen = _vehs apply { [] };   // the posts each one has had
private _stuck = 0;
private _fnc_look = {
    {
        private _p = (_x getVariable ["AIC_vehPost", [[]]]) select 0;
        if (_p isNotEqualTo []) then { (_seen select _forEachIndex) pushBackUnique _p; };
    } forEach _vehs;
};
private _fnc_step = {
    [_c] call AIC_fnc_updateGroups;
    [_c] call AIC_fnc_garrisonCycle;
    private _k = [_c] call AIC_fnc_freeVehicles;
    if (_k > 0) then {
        _stuck = _stuck + _k;
        diag_log text format ["AIC_TEST|%1|INFO|%2 stuck: %3", _id, _k, (_vehs select { ((_x getVariable ["AIC_jam", [0, 0, 0]]) select 2) > 0 }) apply { [typeOf _x, (getPosATL _x) apply { round _x }, round (_x distance2D ((_x getVariable ["AIC_vehPost", [_x]]) select 0))] }];
    };
    [_c] call AIC_fnc_monitorOrders;
    call _fnc_look;
};
private _fnc_at = { { alive _x && { (_x getVariable ["AIC_vehPost", []]) isNotEqualTo [] } && { (_x distance2D ((_x getVariable "AIC_vehPost") select 0)) < 25 } } count _vehs };

// --- calm: the cars stand in posts, one patrols
call _fnc_step;
private _pat = { (_x getOrDefault ["task", ""]) isEqualTo "PATROL" } count _recs;
[_id, _pat <= 1 && { ({ (_x getOrDefault ["task", ""]) isEqualTo "DEFEND" } count _recs) == _n - _pat }, format ["before anything happens %1 of 5 cars patrols, the others hold posts (%2)", _pat, _recs apply { _x getOrDefault ["task", ""] }]] call AIC_T_check;
private _t0 = time;
private _next = time + 28;
private _state = 0;
while { time - _t0 < 240 } do {
    sleep 2;
    // the attack from the east, one look at it in the south, then east again
    private _want = switch (true) do { case (time - _t0 < 45): { 0 }; case (time - _t0 > 115 && { time - _t0 < 145 }): { 2 }; default { 1 } };
    if (_want != _state) then { _state = _want; [[0, 90, 180] select _state] call _fnc_threat; };
    if (time >= _next) then { _next = time + 28; call _fnc_step; };
};
call _fnc_look;
private _at = call _fnc_at;
[_id, _at >= _n - 1, format ["%1 of %2 vehicles in their posts after 4 min (m from them: %3)", _at, _n, _vehs apply { round (_x distance2D ((_x getVariable ["AIC_vehPost", [[0, 0, 0]]]) select 0)) }]] call AIC_T_check;
[_id, (_seen findIf { count _x > 2 }) < 0, format ["at most one change of post each (posts had: %1)", _seen apply { count _x }]] call AIC_T_check;
[_id, _stuck == 0, format ["no vehicle got stuck (%1 reports)", _stuck]] call AIC_T_check;

// --- the threat goes round to the side with the fewest of them, and stays there
private _fnc_bearing = { _pos getDir ((_x getVariable ["AIC_vehPost", [_pos]]) select 0) };
private _dir = 0;
private _few = 1e6;
{
    private _d = _x;
    private _on = { ([call _fnc_bearing, _d] call _fnc_diff) <= 75 } count _vehs;
    private _room = { (_x select 3) isNotEqualTo "CORE" && { ([_x select 4, _d] call _fnc_diff) <= 60 } } count _slots;
    if (_on < _few && { _room >= 4 }) then { _few = _on; _dir = _d; };
} forEach [0, 45, 90, 135, 180, 225, 270, 315];
private _before = _vehs apply { (_x getVariable ["AIC_vehPost", [[]]]) select 0 };
private _fnc_moved = { private _m = []; { if (((_x getVariable ["AIC_vehPost", [[]]]) select 0) isNotEqualTo (_before select _forEachIndex)) then { _m pushBack _forEachIndex; }; } forEach _vehs; _m };
{ _x set ["postChanged", -1e6]; } forEach _recs;
[_dir] call _fnc_threat;
_obj deleteAt "threatSide";
[_c] call AIC_fnc_garrisonCycle;
[_id, (call _fnc_moved) isEqualTo [], format ["the threat turns to %1 deg (%2 of %3 vehicles cover it): nobody moves at the first report", _dir, _few, _n]] call AIC_T_check;
// (as if it had been there for 100 s)
_obj set ["threatSide", [_dir, time - 100, time]];
[_c] call AIC_fnc_garrisonCycle;
private _m = call _fnc_moved;
private _v = if (_m isEqualTo []) then { objNull } else { _vehs select (_m select 0) };
private _b = if (isNull _v) then { -1 } else { _pos getDir ((_v getVariable "AIC_vehPost") select 0) };
[_id, _few >= 0.5 * _n || { count _m == 1 && { ([_b, _dir] call _fnc_diff) <= 75 } }, format ["it stays there: one group goes round (%1 moved, new post at %2 deg)", count _m, round _b]] call AIC_T_check;
if (!isNull _v) then {
    // back again: to the post it had
    private _i = _m select 0;
    private _was = _before select _i;
    private _back = _pos getDir _was;
    private _posts = [_c, _groups select _i, _obj, _pos getPos [1200, _back], true] call AIC_fnc_garrisonVehicles;
    [_id, ((_posts param [0, []]) param [1, []]) isEqualTo _was, format ["on the way back it takes the post it had first (%1)", (_posts param [0, []]) param [1, []]]] call AIC_T_check;
    [_c, _groups select _i, "DEFEND", _pos, _objId, true] call AIC_fnc_issueOrder;
    [_id, ((_v getVariable ["AIC_vehPost", [[]]]) select 0) isEqualTo _was, "and another order to defend the place leaves it there"] call AIC_T_check;
};

// --- anti-air near the middle, each with a post of its own
private _aa = [];
{
    private _q = [_pos getPos [260, _x], 120] call AIC_fnc_roadPos;
    if ((_vehs findIf { (_x distance2D _q) < 15 }) >= 0) then { _q = [_pos getPos [330, _x + 15], 120] call AIC_fnc_roadPos; };
    _aa pushBack (["I_LT_01_AA_F", _q] call AIC_T_veh);
} forEach [30, 200];
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
{ [_c, _x select 1, "DEFEND", _pos, _objId, true] call AIC_fnc_issueOrder; } forEach _aa;
private _ap = _aa apply { ((_x select 0) getVariable ["AIC_vehPost", [[0, 0, 0]]]) select 0 };
[_id, (_ap findIf { (_x distance2D _pos) > 300 }) < 0 && { ((_ap select 0) distance2D (_ap select 1)) >= 40 },
    format ["two anti-air vehicles get posts near the middle, apart (%1 m from it, %2 m between them)", _ap apply { round (_x distance2D _pos) }, round ((_ap select 0) distance2D (_ap select 1))]] call AIC_T_check;
