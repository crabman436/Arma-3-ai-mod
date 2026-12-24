// men in houses see out (setting "windowPosts", AIC_fnc_bestPost, AIC_fnc_lookOut): the positions six
// squads get in each of four places, with the setting (west) and without it (east), asked with a
// measure of its own: does a man see AIC_VIEW_MIN m or more within 20 degrees of where he is told to
// look? (Who stands in a house without any window counts apart: those are the last to be filled)
// Then one squad of the village goes to its posts, and after an alarm from one side the men look
// that way who can, the others keep their own side
#include "\z\aic\addons\main\script_component.hpp"

private _id = "WINDOWS";
private _on = [west, [["cacheDistance", 0], ["fortifyObjectives", false], ["windowPosts", true]]] call AIC_T_cmd;
private _off = [east, [["cacheDistance", 0], ["fortifyObjectives", false], ["windowPosts", false]]] call AIC_T_cmd;
private _fnc_sees = {
    params ["_spot", "_dir"];
    private _eye = (AGLToASL _spot) vectorAdd [0, 0, 1.55];
    ([-20, -10, 0, 10, 20] findIf {
        ([objNull, "VIEW"] checkVisibility [_eye, _eye vectorAdd [AIC_VIEW_MIN * sin (_dir + _x), AIC_VIEW_MIN * cos (_dir + _x), 0]]) > 0.5
    }) >= 0
};
private _fnc_diff = { params ["_a", "_b"]; abs (((_a - _b + 540) % 360) - 180) };

private _places = [];
{
    _x params ["_near", "_types", "_r"];
    private _loc = (nearestLocations [_near, _types, 3000]) param [0, locationNull];
    if (!isNull _loc) then {
        private _p = locationPosition _loc;
        _places pushBack [text _loc, [_p select 0, _p select 1, 0], _r];
    };
} forEach [[[3600, 13100, 0], ["NameCityCapital"], 150], [[14000, 18700, 0], ["NameCity"], 150], [[12900, 15000, 0], ["NameVillage", "NameCity"], 150]];
if (count _places < 3) exitWith { [_id, "places missing on this map"] call AIC_T_skip };
private _af = ((call AIC_fnc_airfields) select 0) select 1;
_places pushBack ["airfield", [_af select 0, _af select 1, 0], 200];

// a blind room, however high up, never wins over a window
private _mixed = 0;
private _blind = [];
{
    _x params ["", "_c", "_r"];
    {
        private _b = _x;
        private _all = [_b] call AIC_fnc_freePositions;
        private _with = { (([_b, _x, 0] call AIC_fnc_postView) select 0) >= 0 } count _all;
        if (_with == 0 || { _with == count _all }) then { continue };
        _mixed = _mixed + 1;
        if ((([_b, _all, 90] call AIC_fnc_bestPost) select 1) < 0) then { _blind pushBack typeOf _b };
    } forEach (nearestObjects [_c, ["House"], _r]);
} forEach _places;
[_id, _mixed > 0 && { _blind isEqualTo [] }, format ["of %1 houses with windows and blind rooms the first man gets a window in all; not in: %2", _mixed, _blind]] call AIC_T_check;

private _sum = createHashMap;
private _inBlind = 0;
{
    _x params ["_name", "_c", "_r"];
    {
        _x params ["_side", "_kind"];
        {
            _x params ["_sector", "_threatDir"];
            private _g = [_side, _c getPos [20, 45], 8] call AIC_T_squad;
            private _threat = if (_threatDir < 0) then { [] } else { _c getPos [600, _threatDir] };
            // (in one piece: the scheduler's pauses are not its time)
            private _ms = 0;
            isNil {
                private _t = diag_tickTime;
                [_g, _c, _r, _threat, false, _sector] call AIC_fnc_garrisonBuildings;
                _ms = (diag_tickTime - _t) * 1000;
            };
            private _row = _sum getOrDefault [_kind, [0, 0, 0, 0, 0, 0], true];
            private _byHouse = createHashMap;
            private _here = [0, 0];
            {
                private _spot = _x getVariable ["AIC_buildingPos", []];
                if (_spot isEqualTo []) then { continue };
                // where he is told to look (without the setting: at the threat, else away from the centre)
                private _dir = _x getVariable ["AIC_garrisonWatch", -1];
                if (_dir < 0) then {
                    _dir = if (_threat isEqualTo [] || { _x getVariable ["AIC_sentry", false] }) then { _c getDir _spot } else { _spot getDir _threat };
                };
                private _sees = [_spot, _dir] call _fnc_sees;
                _here set [0, (_here select 0) + 1];
                if (_sees) then { _here set [1, (_here select 1) + 1] };
                private _b = _x getVariable ["AIC_building", objNull];
                if (!_sees && { _kind isEqualTo "on" } && { ((_b buildingPos -1) findIf { (([_b, _x, 0] call AIC_fnc_postView) select 0) >= 0 }) < 0 }) then { _inBlind = _inBlind + 1 };
                (_byHouse getOrDefault [hashValue _b, [], true]) pushBack _dir;
                diag_log text format ["AIC_TEST|%1|MAN|%2|%3|%4|%5|%6|%7 m up|looks %8|%9", _id, _name, _kind, _sector, _threatDir, typeOf _b,
                    ((AGLToASL _spot) select 2) - (getTerrainHeightASL _spot), round _dir, ["wall", "sees"] select _sees];
                _b setVariable ["AIC_claims", nil];
            } forEach (units _g);
            _row set [0, (_row select 0) + (_here select 0)];
            _row set [1, (_row select 1) + (_here select 1)];
            _row set [2, (_row select 2) + _ms];
            _row set [3, (_row select 3) + 1];
            // houses with two men or more, and those where two of them look more than 45 degrees apart
            {
                private _dirs = _y;
                if (count _dirs < 2) then { continue };
                _row set [4, (_row select 4) + 1];
                if ((_dirs findIf { private _a = _x; (_dirs findIf { ([_a, _x] call _fnc_diff) > 45 }) >= 0 }) >= 0) then { _row set [5, (_row select 5) + 1] };
            } forEach _byHouse;
            diag_log text format ["AIC_TEST|%1|INFO|%2, %3, sector %4, threat %5: %6 in houses, %7 see out, %8 ms", _id, _name, _kind, _sector, _threatDir, _here select 0, _here select 1, _ms toFixed 1];
            { deleteVehicle _x } forEach (units _g);
            deleteGroup _g;
            sleep 0.2;
        } forEach [[0, -1], [120, -1], [240, -1], [0, 0], [90, 60], [180, 270]];
    } forEach [[west, "on"], [east, "off"]];
} forEach _places;
(_sum get "on") params ["_men", "_see", "_ms", "_n", "_houses", "_apart"];
(_sum get "off") params ["_menO", "_seeO", "_msO", "_nO", "_housesO", "_apartO"];
[_id, _men >= 0.85 * _menO && { _see >= 0.9 * (_men - _inBlind) } && { _see / (_men max 1) > _seeO / (_menO max 1) },
    format ["%1 of %2 men in houses see out where they look, without the setting %3 of %4; %5 of them are in houses without a window", _see, _men, _seeO, _menO, _inBlind]] call AIC_T_check;
// (a house may have windows on one side only: how many can is not known, so against the way it was)
[_id, _houses > 0 && { _apart / (_houses max 1) >= _apartO / (_housesO max 1) + 0.25 }, format ["in %1 of %2 houses with two men or more they look to different sides, without the setting in %3 of %4", _apart, _houses, _apartO, _housesO]] call AIC_T_check;
// (once per order and squad, 3 ms a frame: 100 ms are over in less than a second)
[_id, _ms / _n < _msO / _nO + 100, format ["%1 ms for the positions of a squad, without the setting %2", (_ms / _n) toFixed 1, (_msO / _nO) toFixed 1]] call AIC_T_check;

// --- one squad really goes there ----------------------------------------------------------------------------
(_places select 2) params ["_name", "_c"];
private _obj = [_on, _c, _name, 150, 3, "LOCATION"] call AIC_fnc_addObjective;
_obj set ["owner", west];
private _g = [west, _c getPos [20, 45], 8] call AIC_T_squad;
sleep 1;
[_on] call AIC_fnc_registerGroups;
[_on] call AIC_fnc_updateGroups;
[_on, _g, "DEFEND", _obj get "pos", _obj get "id", true] call AIC_fnc_issueOrder;
private _rec = (_on get "groupData") get (hashValue _g);
private _t0 = time;
waitUntil {
    sleep 5;
    [_on] call AIC_fnc_monitorOrders;
    (_rec getOrDefault ["garrisonDone", false]) isEqualTo true || { time - _t0 > 280 }
};
sleep 8;
private _men = (units _g) select {
    private _s = _x getVariable ["AIC_buildingPos", []];
    alive _x && { _s isNotEqualTo [] } && { ((getPosATL _x) distance _s) < 3 } && { (_x getVariable ["AIC_garrisonWatch", -1]) >= 0 }
};
private _right = { ([getDir _x, _x getVariable "AIC_garrisonWatch"] call _fnc_diff) < 50 } count _men;
[_id, count _men >= 4 && { _right >= 0.7 * count _men }, format ["%1 of 8 men stand at a window after %2 s, %3 of them face the side they watch", count _men, round (time - _t0), _right]] call AIC_T_check;

// the alarm comes from behind the first of them
private _side = (((_men param [0, objNull]) getVariable ["AIC_garrisonWatch", 0]) + 180) % 360;
private _threat = _c getPos [500, _side];
[units _g, _threat] call AIC_fnc_lookOut;
sleep 8;
private _bad = [];
{
    private _spot = _x getVariable "AIC_buildingPos";
    private _want = _spot getDir _threat;
    private _dir = ([_x getVariable "AIC_building", _spot, _want] call AIC_fnc_postView) select 0;
    if (_dir < 0 || { ([_dir, _want] call _fnc_diff) > AIC_VIEW_SIDE }) then { _dir = _x getVariable "AIC_garrisonWatch" };
    if (([getDir _x, _dir] call _fnc_diff) > 50) then { _bad pushBack [round getDir _x, round _dir] };
} forEach _men;
[_id, _men isNotEqualTo [] && { count _bad <= 0.3 * count _men }, format ["after an alarm from %1 they look that way or keep their side; %2 of %3 do neither (faces, should face): %4", round _side, count _bad, count _men, _bad]] call AIC_T_check;
