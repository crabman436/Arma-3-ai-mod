// the enemy's main base is known from the map (setting "knowEnemyBases", AIC_fnc_enemyBases): three squads hold
// Athira, 2 km from the airfield where the other side has its base marker and nobody has been seen. Where the
// base is counts, not who is in it: guns, lookouts and an ambush look that way and a road past it is a danger; a
// base that is not on the map, one its owner has lost and one that is in the own list already do not count twice
#include "\z\aic\addons\main\script_component.hpp"
private _id = "ENEMY_BASE";
private _base = [14566, 16654, 0];
private _town = [14039, 18730, 0];
private _rear = [12502, 14337, 0];
{
    _x params ["_name", "_at", "_r"];
    private _m = createMarker [_name, _at];
    _m setMarkerShape "ELLIPSE";
    _m setMarkerSize [_r, _r];
} forEach [["aic_base_west_airfield", _base, 600], ["aic_base_guer", [9259, 15881, 0], 300]];
independent setFriend [west, 0];
west setFriend [independent, 0];
private _squads = [90, 210, 330] apply { [independent, [_town getPos [60, _x], 40] call AIC_fnc_roadPos, 8] call AIC_T_squad };
sleep 1;
private _c = [independent, [["knowEnemyBases", true], ["lookouts", true], ["ambushes", true], ["layMines", false], ["safeRoads", true], ["manageDynSim", false], ["useTransport", false], ["replanOnContact", false], ["useHeadlessClients", false]]] call AIC_T_cmd;
private _w = [west] call AIC_T_cmd;
private _gd = _c get "groupData";
private _fnc_bases = { [_c] call AIC_fnc_enemyBases };
private _obj = [_c, _town, "Athira", 300, 2, "MARKER"] call AIC_fnc_addObjective;
_obj set ["owner", independent];
private _objId = _obj get "id";
private _n = count (_c get "objectives");

// --- what is known -------------------------------------------------------------------------------
private _bases = call _fnc_bases;
private _b = _bases param [0, createHashMap];
[_id, count _bases == 1 && { ((_b getOrDefault ["pos", [0, 0, 0]]) distance2D _base) < 1 } && { (_b get "radius") == 600 } && { (_b get "owner") isEqualTo west },
    format ["the base on the map is known (%1)", _bases apply { [_x get "id", _x get "pos", _x get "radius"] }]] call AIC_T_check;
private _keys = keys _b;
_keys sort true;
[_id, _keys isEqualTo ["id", "name", "owner", "pos", "radius"], format ["and nothing else about it (%1)", _keys]] call AIC_T_check;
[_id, (_c getOrDefault ["knownEnemies", []]) isEqualTo [] && { count (_c get "objectives") == _n }, "nobody has been seen, and it is not in the list of objectives"] call AIC_T_check;
(_c get "settings") set ["knowEnemyBases", false];
private _off = count (call _fnc_bases);
(_c get "settings") set ["knowEnemyBases", true];
independent setFriend [west, 1];
private _friend = count (call _fnc_bases);
independent setFriend [west, 0];
_w set ["hqOnMap", false];
private _guessed = count (call _fnc_bases);
_w set ["hqOnMap", true];
private _wb = [_w, "BASE_HQ"] call AIC_fnc_getObjective;
_wb set ["owner", independent];
private _lost = count (call _fnc_bases);
_wb set ["owner", west];
[_id, [_off, _friend, _guessed, _lost] isEqualTo [0, 0, 0, 0] && { count (call _fnc_bases) == 1 }, format ["none with the setting off (%1), of a friend (%2), of an HQ nobody put on the map (%3), of a side that has lost it (%4)", _off, _friend, _guessed, _lost]] call AIC_T_check;

// --- roads and drops ------------------------------------------------------------------------------
private _fnc_at = { { (_x select 0) distance2D _base < 1 } count ([_c, 500, _this] call AIC_fnc_enemyPlaces) };
[_id, ("" call _fnc_at) == 1 && { ({ (_x select 0) distance2D _base < 1 } count ([_c, _rear, _town] call AIC_fnc_roadDangers)) == 1 }, "a place to keep out of, and a danger on the road from Neochori"] call AIC_T_check;
// (roads keep farther away from a base than from other places: setting "safeWaiting")
private _keeps = [true, false] apply {
    (_c get "settings") set ["safeWaiting", _x];
    private _k = ([_c, _rear, _town] call AIC_fnc_roadDangers) select { (_x select 0) distance2D _base < 1 };
    if (_k isEqualTo []) then { 0 } else { round ((_k select 0) select 1) }
};
(_c get "settings") set ["safeWaiting", true];
[_id, _keeps isEqualTo [600 + AIC_ROAD_OFF + AIC_ROAD_BASE, 600 + AIC_ROAD_OFF], format ["a road stays %1 m away from its middle, %2 m without safeWaiting", _keeps select 0, _keeps select 1]] call AIC_T_check;
// an objective of the own list at the same spot
private _same = [_c, _base getPos [200, 0], "Airfield", 400, 2, "MARKER"] call AIC_fnc_addObjective;
private _sid = _same get "id";
private _seen = [sideUnknown, west, independent] apply {
    _same set ["owner", _x];
    [count (call _fnc_bases), count ([_c, 500] call AIC_fnc_enemyPlaces), count ([_c, 500, _sid] call AIC_fnc_enemyPlaces)]
};
[_id, _seen isEqualTo [[1, 1, 0], [0, 1, 0], [0, 0, 0]], format ["an objective at the same spot: once while nobody knows its owner, once when it is the enemy's, not at all when it is ours; never when it is the target (%1)", _seen]] call AIC_T_check;
_same set ["owner", independent]; // (out of the way for the rest)
_c set ["objectives", (_c get "objectives") select { (_x get "id") isNotEqualTo _sid }];

// --- guns, lookouts and an ambush look that way ------------------------------------------------------
private _fnc_off = { abs (((_this - (_town getDir _base)) + 540) % 360 - 180) };
private _dir = ([_c, _obj] call AIC_fnc_fortifyPlan) getOrDefault ["threatDir", -1];
[_id, (_dir call _fnc_off) < 2, format ["Athira digs in towards it (%1, it lies at %2)", round _dir, round (_town getDir _base)]] call AIC_T_check;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
{ [_c, _x, "DEFEND", _town, _objId, true] call AIC_fnc_issueOrder; (_gd get hashValue _x) set ["home", _objId]; } forEach _squads;
sleep 1;
(_c get "settings") set ["knowEnemyBases", false];
private _none = [[_c] call AIC_fnc_lookoutCycle, [_c] call AIC_fnc_ambushCycle];
[_id, _none isEqualTo [0, 0], format ["without it nobody goes out, there is no enemy to look for (%1)", _none]] call AIC_T_check;
(_c get "settings") set ["knowEnemyBases", true];
[_c] call AIC_fnc_lookoutCycle;
private _g = (_c getOrDefault ["lookouts", createHashMap]) getOrDefault [_objId, grpNull];
private _spot = (_gd getOrDefault [hashValue _g, createHashMap]) getOrDefault ["taskPos", _town];
// (55 degrees at most, and the best ground within 200 m of there: another 15)
[_id, !isNull _g && { ((_town getDir _spot) call _fnc_off) < 75 }, format ["lookouts go out on that side at once (%1 m, bearing %2)", round (_spot distance2D _town), round (_town getDir _spot)]] call AIC_T_check;
[_c] call AIC_fnc_ambushCycle;
sleep 1; // (the watch has its own script: its entry is there a moment later)
private _entry = (_c getOrDefault ["ambushes", createHashMap]) getOrDefault [_objId, createHashMap];
private _road = _entry getOrDefault ["road", _town];
[_id, count _entry > 0 && { ((_town getDir _road) call _fnc_off) < 90 }, format ["and an ambush at a road from there (%1 m, bearing %2)", round (_road distance2D _town), round (_town getDir _road)]] call AIC_T_check;
