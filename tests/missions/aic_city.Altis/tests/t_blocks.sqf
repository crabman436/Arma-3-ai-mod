// a big garrison of a town: 24 squads and 14 vehicles hold Kavala, a third of
// them "the HQ" whose circle lies inside the town. Every squad gets a block of
// its own as long as there are free ones (AIC_fnc_garrisonBlock), town and HQ
// share the blocks, every vehicle has a post of its own in the streets, and
// the squads go straight to their positions
private _id = "BLOCKS";
private _loc = (nearestLocations [[3600, 13100, 0], ["NameCityCapital", "NameCity"], 2500]) param [0, locationNull];
if (isNull _loc) exitWith { [_id, "no city near Kavala's grid on this map"] call AIC_T_skip; };
private _pos = locationPosition _loc;
_pos = [_pos select 0, _pos select 1, 0];

private _c = [west] call AIC_T_cmd;
private _gd = _c get "groupData";
private _town = [_c, _pos, text _loc, 600, 3, "LOCATION"] call AIC_fnc_addObjective;
private _hqPos = _pos getPos [150, 60];
private _hq = [_c, [_hqPos select 0, _hqPos select 1, 0], "HQ", 300, 3, "BASE"] call AIC_fnc_addObjective;
{ _x set ["owner", west]; } forEach [_town, _hq];
_hq set ["isBase", true];

// --- the blocks
private _t = diag_tickTime;
private _layout = [_town] call AIC_fnc_garrisonLayout;
private _ms = (diag_tickTime - _t) * 1000;
private _blocks = _layout get "blocks";
[_id, count _blocks >= 15 && { (_layout get "town") isEqualTo true }, format ["%1 blocks in %2 houses (%3 m built up), worked out in %4 ms", count _blocks, _layout get "houses", round (_layout get "builtR"), round _ms]] call AIC_T_check;
private _hqBlocks = ([_hq] call AIC_fnc_garrisonLayout) get "blocks";
private _ids = _blocks apply { _x select 0 };
private _shared = { (_x select 0) in _ids } count _hqBlocks;
[_id, count _hqBlocks >= 4 && { _shared == count _hqBlocks }, format ["the HQ's %1 blocks are blocks of the town (%2 shared)", count _hqBlocks, _shared]] call AIC_T_check;
// the first ones of the fill order lie apart: any part garrison is spread
private _first = (_blocks select [0, 6]) apply { _x select 1 };
private _gap = 1e6;
{ private _i = _forEachIndex; private _p = _x; { if (_forEachIndex > _i) then { _gap = _gap min (_p distance2D _x); }; } forEach _first; } forEach _first;
[_id, _gap > 200, format ["the first six blocks are %1 m or more apart", round _gap]] call AIC_T_check;
private _streets = { (_x select 4) isNotEqualTo [] } count _blocks;
[_id, _streets >= 0.5 * count _blocks, format ["%1 of %2 blocks have a street post", _streets, count _blocks]] call AIC_T_check;

// --- the garrison, in the open ground and streets east of the centre
private _squads = [];
for "_i" from 0 to 23 do {
    private _p = [_pos getPos [80 + 30 * (_i % 8), _i * 15], 100] call AIC_fnc_roadPos;
    _squads pushBack ([west, _p, 8] call AIC_T_squad);
};
private _cars = [];
private _vGroups = [];
private _spots = [];
for "_i" from 0 to 13 do {
    private _p = [];
    {
        private _q = [_pos getPos [_x, _i * 26], 120] call AIC_fnc_roadPos;
        if (isOnRoad _q && { (_spots findIf { (_x distance2D _q) < 20 }) < 0 }) exitWith { _p = _q; };
    } forEach [350, 400, 300, 450, 250, 500, 200];
    if (_p isEqualTo []) then { continue };
    _spots pushBack _p;
    private _v = [["B_MRAP_01_hmg_F", "B_APC_Wheeled_01_cannon_F"] select (_i % 3 == 0), _p] call AIC_T_veh;
    _cars pushBack (_v select 0);
    _vGroups pushBack (_v select 1);
    sleep 0.2;
};
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
_t = diag_tickTime;
{
    private _obj = [_town, _hq] select (_forEachIndex % 3 == 2);
    [_c, _x, "DEFEND", _obj get "pos", _obj get "id", true] call AIC_fnc_issueOrder;
} forEach (_squads + _vGroups);
_ms = (diag_tickTime - _t) * 1000;
private _recs = _squads apply { _gd get hashValue _x };

// --- a block each
private _claimed = _recs apply { _x getOrDefault ["defendBlock", ""] };
private _own = count (_claimed arrayIntersect _claimed);
[_id, !("" in _claimed) && { _own >= (24 min count _blocks) - 2 }, format ["24 squads on %1 different blocks (orders took %2 ms)", _own, round _ms]] call AIC_T_check;
private _posts = _recs apply { _x getOrDefault ["defendPost", []] };
_gap = 1e6;
{ private _i = _forEachIndex; private _p = _x; { if (_forEachIndex > _i) then { _gap = _gap min (_p distance2D _x); }; } forEach _posts; } forEach _posts;
[_id, _gap > 50, format ["the two nearest squad posts are %1 m apart", round _gap]] call AIC_T_check;

// --- a post for every vehicle
private _have = _cars select { (_x getVariable ["AIC_vehPost", []]) isNotEqualTo [] };
[_id, count _have >= (count _cars) - 1, format ["%1 of %2 vehicles have a post", count _have, count _cars]] call AIC_T_check;
private _vp = _have apply { (_x getVariable "AIC_vehPost") select 0 };
_gap = 1e6;
{ private _i = _forEachIndex; private _p = _x; { if (_forEachIndex > _i) then { _gap = _gap min (_p distance2D _x); }; } forEach _vp; } forEach _vp;
[_id, _gap > 14, format ["the two nearest vehicle posts are %1 m apart", round _gap]] call AIC_T_check;

// --- into position
// (each squad walks the first 30 m and the last 150 of its way: more than the 110 m looked at below)
private _t0 = time;
private _far = [];
private _walk = [];
{
    private _p = _posts select _forEachIndex;
    if (count _p >= 2 && { ((leader _x) distance2D _p) > 180 }) then {
        _far pushBack _x;
        _walk pushBack ([_x, _p] spawn { params ["_g", "_p"]; _g setVariable ["AIC_T_went", [_g, _p, 150, 30, 90] call AIC_T_shortcut] });
    };
} forEach _squads;
waitUntil { sleep 5; [_c] call AIC_fnc_monitorOrders; (_walk findIf { !scriptDone _x }) < 0 };
private _went = { _x getVariable ["AIC_T_went", false] } count _far;
[_id, _went >= (count _far) - 2, format ["%1 of the %2 squads with a long way set out by themselves", _went, count _far]] call AIC_T_check;
private _fnc_done = { { (_x getOrDefault ["garrisonDone", false]) isEqualTo true } count _recs };
private _fnc_atPost = { { alive _x && { (_x distance2D ((_x getVariable ["AIC_vehPost", [[0, 0, 0]]]) select 0)) < 25 } } count _have };
private _half = -1;
private _lastN = 0;
private _lastAt = time;
waitUntil {
    sleep 5;
    [_c] call AIC_fnc_monitorOrders;
    private _n = call _fnc_done;
    if (_half < 0 && { _n >= 12 }) then { _half = time - _t0; };
    if (_n != _lastN) then { _lastN = _n; _lastAt = time };
    // (one squad or the other never gets there: enough of them, and no new one for a minute, will do, once the vehicles
    // that are looked at below had their time too)
    (_n >= 24 || { _n >= 20 && { time - _lastAt > 60 } }) && { (call _fnc_atPost) >= 0.7 * count _have } || { time - _t0 > 360 }
};
[_id, (call _fnc_done) >= 20, format ["%1 of 24 squads in their positions after %2 s, half of them after %3 s", call _fnc_done, round (time - _t0), round _half]] call AIC_T_check;
private _men = [];
{ _men append ((units _x) select { alive _x }); } forEach _squads;
private _in = { private _bp = _x getVariable ["AIC_buildingPos", []]; _bp isNotEqualTo [] && { ((ASLToAGL getPosASL _x) distance _bp) < 4 } } count _men;
[_id, _in >= 0.4 * count _men, format ["%1 of %2 men stand at their positions in buildings", _in, count _men]] call AIC_T_check;
private _near = 0;
{
    private _p = _posts select _forEachIndex;
    _near = _near + ({ alive _x && { (_x distance2D _p) < 110 } } count units _x);
} forEach _squads;
[_id, _near >= 0.85 * count _men, format ["%1 of %2 men within 110 m of their squad's post", _near, count _men]] call AIC_T_check;
private _atPost = call _fnc_atPost;
[_id, _atPost >= 0.7 * count _have, format ["%1 of %2 vehicles at their posts", _atPost, count _have]] call AIC_T_check;

// --- a threat in the south: a squad told to take that side gets a block there
private _far = (_recs select { abs (((_x getOrDefault ["defendSector", 180]) - 180 + 540) % 360 - 180) > 120 }) param [0, createHashMap];
if (count _far == 0) then { [_id, "no squad stands in the north"] call AIC_T_skip; } else {
    private _g = _squads select (_recs find _far);
    private _obj = [_c, _far get "objective"] call AIC_fnc_getObjective;
    _far set ["defendSector", 180];
    [_c, _g, "DEFEND", _obj get "pos", _obj get "id", true] call AIC_fnc_issueOrder;
    private _dir = (_obj get "pos") getDir (_far get "defendPost");
    [_id, abs ((_dir - 180 + 540) % 360 - 180) < 60, format ["sent to the south side: new post at bearing %1", round _dir]] call AIC_T_check;
};
