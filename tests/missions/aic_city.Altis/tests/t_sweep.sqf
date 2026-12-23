// a town taken block by block (AIC_fnc_sweepBlocks): six squads assault
// Kavala; each goes for a block of its own at the edge, a block without
// enemies counts as cleared once a squad has stood on it, the squad then goes
// on to the next one, and enemies back in a cleared block reopen it. A small
// place has no blocks and is swept as before
private _id = "SWEEP";
private _loc = (nearestLocations [[3600, 13100, 0], ["NameCityCapital", "NameCity"], 2500]) param [0, locationNull];
if (isNull _loc) exitWith { [_id, "no city near Kavala's grid on this map"] call AIC_T_skip; };
private _pos = locationPosition _loc;
_pos = [_pos select 0, _pos select 1, 0];
private _c = [west] call AIC_T_cmd;
private _gd = _c get "groupData";
private _obj = [_c, _pos, text _loc, 600, 3, "LOCATION"] call AIC_fnc_addObjective;
_obj set ["owner", east];
private _objId = _obj get "id";
private _blocks = ([_obj] call AIC_fnc_garrisonLayout) get "blocks";
private _posts = createHashMap;
{ _posts set [_x select 0, _x select 1]; } forEach _blocks;

// six squads in an arc east of the town, outside it
private _squads = [];
for "_i" from 0 to 5 do {
    private _p = [_pos getPos [780, 60 + _i * 14], 80] call AIC_fnc_roadPos;
    _squads pushBack ([west, _p, 6] call AIC_T_squad);
};
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
{ [_c, _x, "ATTACK", _pos, _objId, true] call AIC_fnc_issueOrder; } forEach _squads;
private _a = (_c getOrDefault ["assaults", createHashMap]) getOrDefault [_objId, createHashMap];
[_id, count (_a getOrDefault ["blocks", []]) == count _blocks, format ["the assault knows the town's %1 blocks", count _blocks]] call AIC_T_check;

// in: no roles (the roles are t_assault's)
_a set ["state", "GO"];
_a set ["goTime", time];
{ [_c, _x, "ATTACK", _pos, _objId, true] call AIC_fnc_issueOrder; } forEach _squads;
private _recs = _squads apply { _gd get hashValue _x };
private _first = _recs apply { _x getOrDefault ["assaultBlock", ""] };
[_id, !("" in _first) && { count (_first arrayIntersect _first) >= 5 }, format ["six squads go for %1 different blocks", count (_first arrayIntersect _first)]] call AIC_T_check;
private _out = _first apply { round ((_posts getOrDefault [_x, _pos]) distance2D _pos) };
[_id, (selectMin _out) > 200, format ["at the edge first (%1 m from the centre)", _out]] call AIC_T_check;
private _wpOk = 0;
{ private _w = waypoints _x; if ((waypointPosition (_w select -1)) distance2D (_posts get (_first select _forEachIndex)) < 10) then { _wpOk = _wpOk + 1; }; } forEach _squads;
[_id, _wpOk == 6, format ["%1/6 squads end on their block", _wpOk]] call AIC_T_check;

// the first squad stands on its block: cleared, then the next one
private _g = _squads select 0;
private _r = _recs select 0;
private _b = _first select 0;
{ _x setPosATL ((_posts get _b) getPos [3 + random 4, random 360]); } forEach units _g;
sleep 1;
_c set ["knownEnemies", []];
[_c, _a, _recs] call AIC_fnc_sweepBlocks;
[_id, !(_b in (_a get "cleared")), "a block is not cleared the moment the squad arrives"] call AIC_T_check;
sleep 31;
private _sent = [_c, _a, _recs] call AIC_fnc_sweepBlocks;
private _b2 = _r get "assaultBlock";
[_id, _b in (_a get "cleared") && { _sent >= 1 } && { _b2 isNotEqualTo _b } && { _b2 isNotEqualTo "" }, format ["after half a minute it is, and the squad goes on to the next (%1 m away)", round ((_posts getOrDefault [_b2, _pos]) distance2D (_posts get _b))]] call AIC_T_check;
private _w = waypoints _g;
[_id, ((waypointPosition (_w select -1)) distance2D (_posts getOrDefault [_b2, _pos])) < 10 && { (waypointType (_w select -1)) isEqualTo "SAD" }, "inside the town its new order is the next block, not the middle"] call AIC_T_check;

// enemies back in the block: open again
_c set ["knownEnemies", [createHashMapFromArray [["pos", +(_posts get _b)], ["lastSeen", time], ["type", "INF"], ["power", 4], ["group", grpNull]]]];
[_c, _a, _recs] call AIC_fnc_sweepBlocks;
[_id, !(_b in (_a get "cleared")), "enemies back in a cleared block open it again"] call AIC_T_check;

// a small place: as before
private _vPos = [16780, 12600, 0];
private _vil = (nearestLocations [_vPos, ["NameVillage"], 3000]) param [0, locationNull];
if (isNull _vil) then { [_id, "no village near Pyrgos on this map"] call AIC_T_skip; } else {
    private _o2 = [_c, locationPosition _vil, "small place", 120, 1, "MARKER"] call AIC_fnc_addObjective;
    _o2 set ["owner", east];
    [_c, _squads select 5, "ATTACK", _o2 get "pos", _o2 get "id", true] call AIC_fnc_issueOrder;
    private _a2 = (_c get "assaults") getOrDefault [_o2 get "id", createHashMap];
    [_id, count _a2 > 0 && { (_a2 get "blocks") isEqualTo [] }, "a small place has no blocks"] call AIC_T_check;
};
