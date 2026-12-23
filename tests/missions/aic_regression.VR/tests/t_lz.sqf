// landing zones of two helicopter rides stay apart (AIC_fnc_orderTransport):
// two squads 40 m apart ordered to the same town get two helicopters (the
// second does not fit on the first), and the second ride's pickup and drop
// LZs lie at least 80 m from the first ride's. A squad on its way to one enemy
// place is not set down, nor assembles, in front of another (AIC_fnc_enemyPlaces)
private _id = "LZ";
private _c = [west, [["useParadrop", false], ["useAirlift", false], ["heliTransportDistance", 1000], ["transportMinDistance", 1000]]] call AIC_T_cmd;
private _gd = _c get "groupData";
private _base = [0, -800] call AIC_T_at;
private _town = [0, 2400] call AIC_T_at;
private _obj = [_c, _town, "LzTown", 150, 1, "MARKER"] call AIC_fnc_addObjective;
private _h1 = ["B_Heli_Transport_01_F", _base getPos [60, 90]] call AIC_T_veh;
private _h2 = ["B_Heli_Transport_01_F", _base getPos [60, 270]] call AIC_T_veh;
private _sq1 = [west, _base getPos [150, 0], 8] call AIC_T_squad;
private _sq2 = [west, (_base getPos [150, 0]) getPos [40, 90], 8] call AIC_T_squad;
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _seats = (_h1 select 0) emptyPositions "cargo";
[_id, _seats >= 8 && { _seats < 16 }, format ["setup: %1 cargo seats, one squad fits, two do not", _seats]] call AIC_T_check;

[_c, _sq1, "DEFEND", _town, _obj get "id", true] call AIC_fnc_issueOrder;
[_c, _sq2, "DEFEND", _town, _obj get "id", true] call AIC_fnc_issueOrder;
private _r1 = _gd get hashValue _sq1;
private _r2 = _gd get hashValue _sq2;
private _t1 = _r1 getOrDefault ["transport", grpNull];
private _t2 = _r2 getOrDefault ["transport", grpNull];
[_id, (_r1 getOrDefault ["task", ""]) == "TRANSPORTED" && { (_r2 getOrDefault ["task", ""]) == "TRANSPORTED" } && { !isNull _t1 } && { !isNull _t2 } && { _t1 isNotEqualTo _t2 },
    format ["both squads ride, on two helicopters (%1, %2)", if (isNull _t1) then { "-" } else { groupId _t1 }, if (isNull _t2) then { "-" } else { groupId _t2 }]] call AIC_T_check;
if (isNull _t1 || { isNull _t2 } || { _t1 isEqualTo _t2 }) exitWith {};
private _p1 = _r1 getOrDefault ["pickupPos", [0, 0, 0]];
private _p2 = _r2 getOrDefault ["pickupPos", [0, 0, 0]];
private _d1 = _r1 getOrDefault ["dropPos", [0, 0, 0]];
private _d2 = _r2 getOrDefault ["dropPos", [0, 0, 0]];
[_id, (_p1 distance2D _p2) >= 80, format ["the pickup LZs are %1 m apart", round (_p1 distance2D _p2)]] call AIC_T_check;
[_id, (_d1 distance2D _d2) >= 80, format ["the drop LZs are %1 m apart", round (_d1 distance2D _d2)]] call AIC_T_check;
[_id, (_p2 distance2D (leader _sq2)) < 300 && { (_d2 distance2D _town) < 900 }, format ["the second ride's LZs are still near its squad (%1 m) and its town (%2 m)", round (_p2 distance2D (leader _sq2)), round (_d2 distance2D _town)]] call AIC_T_check;
// (nobody flies here: the rides are ended)
{ [_c, _x, "IDLE", [], "", true] call AIC_fnc_issueOrder; } forEach [_sq1, _sq2, _t1, _t2];

// another place he holds lies on the straight way, 700 m short of the target
private _between = [0, 1700] call AIC_T_at;
private _other = [_c, _between, "LzBetween", 150, 1, "MARKER"] call AIC_fnc_addObjective;
{ _x set ["owner", east]; } forEach [_obj, _other];
private _truck = ["B_Truck_01_transport_F", _base getPos [120, 180]] call AIC_T_veh;
private _sq3 = [west, _base getPos [160, 180], 6] call AIC_T_squad;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _ok = [_c, _truck select 1, _sq3, _town, "ATTACK", _town, _obj get "id"] call AIC_fnc_orderTransport;
private _d3 = (_gd get hashValue _sq3) getOrDefault ["dropPos", _between];
[_id, _ok && { (_d3 distance2D _between) >= 150 + 500 } && { (_d3 distance2D _town) < 500 }, format ["a truck sets its squad down %1 m from the other enemy place (650 or more) and %2 m from its target", round (_d3 distance2D _between), round (_d3 distance2D _town)]] call AIC_T_check;
[_c, _sq3, "IDLE", [], "", true] call AIC_fnc_issueOrder;
// (planned four times: the cover it moves to is not the same each time). Straight on and at 45 degrees it is
// within 500 m of that place, at 90 degrees it is not
private _fnc_stages = {
    [1, 2, 3, 4] apply {
        (_c getOrDefault ["assaults", createHashMap]) deleteAt (_obj get "id");
        private _s = ([_c, _sq3, _town, _obj get "id"] call AIC_fnc_assaultFor) getOrDefault ["stage", []];
        if (_s isEqualTo []) then { -1 } else { round (_s distance2D _between) }
    }
};
private _far = call _fnc_stages;
[_id, (selectMin _far) >= 650, format ["the assembly area is 500 m or more from the edge of the other enemy place, not only a bit to one side (%1 m from its middle, 650 or more)", _far]] call AIC_T_check;
// (his main base, known from the map, at the same spot: just as far)
private _foe = [east] call AIC_T_cmd;
private _hq = [_foe, "BASE_HQ"] call AIC_fnc_getObjective;
{ _hq set _x } forEach [["pos", _between], ["radius", 150], ["owner", east]];
_foe set ["hqOnMap", true];
(_c get "settings") set ["knowEnemyBases", true];
_other set ["owner", sideUnknown];
private _known = count ([_c, 500, _obj get "id"] call AIC_fnc_enemyPlaces);
private _farBase = call _fnc_stages;
[_id, _known == 1 && { (selectMin _farBase) >= 650 }, format ["and as far from his main base (%1 known, %2 m)", _known, _farBase]] call AIC_T_check;
_foe set ["hqOnMap", false];
(_c get "settings") set ["knowEnemyBases", false];
// (so large that no direction is free: the one farthest from it. From its middle 972 m at
// 90 degrees, 527 m at 45, and up to 200 m of cover search)
{ _other set _x } forEach [["owner", east], ["radius", 1000]];
private _farNone = call _fnc_stages;
[_id, (selectMin _farNone) >= 750, format ["no direction is free: the one farthest from it (%1 m)", _farNone]] call AIC_T_check;
_other set ["radius", 150];
call _fnc_stages;
private _stage = ((_c get "assaults") getOrDefault [_obj get "id", createHashMap]) getOrDefault ["stage", []];
// and none of nine squads that attack together gathers in front of it, or behind the town: they
// keep apart all the same
private _a = (_c get "assaults") getOrDefault [_obj get "id", createHashMap];
private _nine = [];
for "_i" from 1 to 9 do { _nine pushBack ([west, _base getPos [200, 180 + _i * 10], 1] call AIC_T_squad); };
private _spots = _nine apply {
    private _r = createHashMap;
    [_x, _town, 150, "INF", [], _a, _r] call AIC_fnc_orderAssault;
    _r getOrDefault ["stagePos", []]
};
private _near = selectMin (_spots apply { _x distance2D _between });
private _behind = { (_x select 1) > (_town select 1) + 500 } count _spots;
private _fnc_apart = {
    private _all = _this;
    private _least = 1e6;
    { private _p = _x; private _n = _forEachIndex; { if (_forEachIndex > _n) then { _least = _least min (_x distance2D _p) } } forEach _all } forEach _all;
    _least
};
private _apart = _spots call _fnc_apart;
[_id, _near >= ((_stage distance2D _between) min 650) - 150 && { _behind == 0 } && { _apart >= 60 },
    format ["nine squads gather %1 m or more from the other enemy place, %2 of them behind the town, %3 m or more apart (approaches %4)", round _near, _behind, round _apart, _a getOrDefault ["axes", []]]] call AIC_T_check;
// when all go in from that one side they do not start from the same three spots, nor do nine cars
// watch the town from the same ones
{ _a set _x } forEach [["axes", [0, 0, 0]], ["state", "GO"], ["goTime", time], ["blocks", []], ["urban", false], ["hasInf", true], ["slots", 0]];
private _fnc_go = {
    params ["_type"];
    _nine apply {
        private _r = createHashMap;
        [_x, _town, 150, _type, [], _a, _r] call AIC_fnc_orderAssault;
        if (_type isEqualTo "INF") then {
            private _w = (waypoints _x) select { (waypointType _x) isEqualTo "MOVE" && { (waypointPosition _x) distance2D _town < 1000 } };
            if (_w isEqualTo []) then { [] } else { waypointPosition (_w select (count _w - 1)) }
        } else { _r getOrDefault ["overwatchPos", []] }
    }
};
private _starts = ["INF"] call _fnc_go;
[_id, !([] in _starts) && { (_starts call _fnc_apart) >= 10 }, format ["from one side: nine squads go in from places %1 m or more apart (%2)", round (_starts call _fnc_apart), _starts apply { _x apply { round _x } }]] call AIC_T_check;
{ _a set _x } forEach [["urban", true], ["slots", 0]];
private _watch = ["MOTOR"] call _fnc_go;
[_id, !([] in _watch) && { (_watch call _fnc_apart) >= 15 }, format ["nine cars watch the town from places %1 m or more apart (%2)", round (_watch call _fnc_apart), _watch apply { _x apply { round _x } }]] call AIC_T_check;
{ { deleteVehicle _x } forEach units _x } forEach _nine;
{ [_c, _x, "IDLE", [], "", true] call AIC_fnc_issueOrder; } forEach [_sq3, _truck select 1];
