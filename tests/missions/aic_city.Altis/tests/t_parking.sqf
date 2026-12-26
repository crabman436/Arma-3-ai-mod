// spread parking (AIC_fnc_parkPlaces, AIC_fnc_parkVehicles): the main air base, a town, a village
private _id = "PARKING";
private _c = [west, []] call AIC_T_cmd;
private _gd = _c get "groupData";
private _fnc_near = {
    // smallest distance between two of the positions
    params ["_ps"];
    private _m = 1e9;
    { private _a = _x; private _i = _forEachIndex; { if (_forEachIndex > _i) then { _m = _m min (_a distance2D _x) } } forEach _ps } forEach _ps;
    _m
};

// --- the air base ------------------------------------------------------------------
private _af = +(((call AIC_fnc_airfields) select 0) select 1);
_af = [_af select 0, _af select 1, 0];
private _base = [_c, _af, "Air base", 500, 5, "BASE", true, 0] call AIC_fnc_addObjective;
_base set ["owner", west];
private _baseId = _base get "id";
private _t = diag_tickTime;
private _places = [_base] call AIC_fnc_parkPlaces;
private _ms = round ((diag_tickTime - _t) * 1000);
private _sites = [];
{ _sites pushBackUnique (_x select 3) } forEach _places;
[_id, count _places >= 15 && { count _sites >= 6 }, format ["air base: %1 places on %2 sites, worked out in %3 ms", count _places, count _sites, _ms]] call AIC_T_check;
[_id, (_places findIf { isOnRoad (_x select 0) || { [_x select 0] call AIC_fnc_onRunway } }) < 0, "none on a road or a runway"] call AIC_T_check;

// nobody parks in front of a door or a gate. First the question itself: a car in the middle of the
// way into a hangar and one across the door of a house are in the way, one 60 m off is not
private _fnc_doors = {
    // the outer and inner doors of the houses round a place
    params ["_p", "_r"];
    private _all = [];
    {
        private _b = _x;
        for "_i" from 1 to (getNumber (configOf _b >> "numberOfDoors")) do {
            private _at = _b selectionPosition [format ["Door_%1_trigger", _i], "Memory"];
            if (_at isNotEqualTo [0, 0, 0]) then { _all pushBack (_b modelToWorld _at) };
        };
    } forEach (nearestTerrainObjects [_p, ["HOUSE", "BUILDING"], _r, false, true]);
    _all
};
private _hangars = (nearestTerrainObjects [_af, ["HOUSE", "BUILDING"], 700, true, true]) select { ((toLowerANSI typeOf _x) find "hangar") >= 0 };
private _gates = _hangars apply {
    private _h = _x;
    (boundingBoxReal [_h, "Geometry"]) params ["_lo", "_hi"];
    private _half = (((_hi select 0) - (_lo select 0)) max ((_hi select 1) - (_lo select 1))) / 2;
    { private _q = (getPosWorld _h) getPos [_half + 8, (getDir _h) + _x]; [_q, (getDir _h) + _x] call AIC_fnc_blocksDoor } count [0, 90, 180, 270]
};
if (_hangars isEqualTo []) then { [_id, "no hangar at the air base: the gates are not looked at"] call AIC_T_skip } else {
    [_id, selectMin _gates >= 1 && { selectMax _gates <= 3 }, format ["sides of the %1 hangars (%2) that count as a gate: %3", count _hangars, _hangars apply { typeOf _x }, _gates]] call AIC_T_check;
};
private _doorsAt = [_af, 450] call _fnc_doors;
private _fnc_blocked = {
    // places whose outline (3.4 x 8 m) comes nearer than 1.5 m to a door
    params ["_pl", "_doors"];
    { private _p = _x select 0; private _b = _x select 1; (_doors findIf {
        private _d = _p distance2D _x;
        private _a = (_p getDir _x) - _b;
        abs (_d * sin _a) < 3.2 && { abs (_d * cos _a) < 5.5 }
    }) >= 0 } count _pl
};
[_id, ([_places, _doorsAt] call _fnc_blocked) == 0, format ["air base: %1 of %2 places are in front of a door, %3 doors", [_places, _doorsAt] call _fnc_blocked, count _places, count _doorsAt]] call AIC_T_check;

private _start = (selectBestPlaces [_af, 450, "meadow - houses - 10*sea", 40, 12]) apply { _x select 0 };
private _cls = ["B_MRAP_01_F", "B_MRAP_01_F", "B_MRAP_01_hmg_F", "B_Truck_01_transport_F", "B_Truck_01_covered_F", "B_Truck_01_transport_F", "B_MBT_01_cannon_F", "B_MBT_01_cannon_F", "B_APC_Wheeled_01_cannon_F"];
private _groups = [];
private _vehs = [];
{
    private _p = (_start select (_forEachIndex % count _start)) findEmptyPosition [0, 45, _x];
    if (_p isEqualTo []) then { _p = (_start select 0) getPos [15 * _forEachIndex, 40 * _forEachIndex] };
    ([_x, _p] call AIC_T_veh) params ["_v", "_g"];
    _v setVehiclePosition [_p, [], 0, "NONE"];
    _groups pushBack _g; _vehs pushBack _v;
} forEach _cls;
sleep 3;
[_c] call AIC_fnc_registerGroups;
// (with "spreadParking" off no place is given out; the orders below ask with it on)
(_c get "settings") set ["spreadParking", false];
private _none = [_c, _groups select 0, _base] call AIC_fnc_parkVehicles;
[_id, _none isEqualTo [], format ["with ""spreadParking"" off a vehicle gets no parking place (%1)", _none]] call AIC_T_check;
(_c get "settings") set ["spreadParking", true];
{ (_gd get hashValue _x) set ["home", _baseId]; [_c, _x, "DEFEND", _af, _baseId, true] call AIC_fnc_issueOrder; } forEach _groups;
private _spots = _vehs apply { (_x getVariable ["AIC_vehPost", [[]]]) select 0 };
[_id, ({ (_x param [0, []]) isNotEqualTo [] } count _spots) == count _vehs && { ({ ((_gd get hashValue _x) getOrDefault ["inPark", false]) } count _groups) == count _groups }, format ["%1 of %2 vehicles have a parking place", { (_x param [0, []]) isNotEqualTo [] } count _spots, count _vehs]] call AIC_T_check;
private _siteOf = _spots apply { private _s = _x; private _i = _places findIf { ((_x select 0) distance2D _s) < 1 }; if (_i < 0) then { -1 } else { (_places select _i) select 3 } };
private _usedSites = [];
{ _usedSites pushBackUnique _x } forEach _siteOf;
[_id, count _usedSites >= 5, format ["the %1 vehicles use %2 different sites (one park before)", count _vehs, count _usedSites]] call AIC_T_check;
private _mixed = { private _s = _x; private _k = []; { if (_x == _s) then { _k pushBackUnique (switch (true) do { case (_forEachIndex < 3): { 0 }; case (_forEachIndex < 6): { 1 }; default { 2 } }) } } forEach _siteOf; count _k > 1 } count _usedSites;
[_id, _mixed == 0, format ["no site is shared by light vehicles, trucks and armour (%1)", _siteOf]] call AIC_T_check;
private _t0 = time;
private _airDone = -1;

// --- trucks in a town and in a village, while those at the air base drive too ----------------
private _both = [];
{
    _x params ["_name", "_near", "_kinds", "_radius", "_n"];
    private _p = locationPosition ((nearestLocations [_near, _kinds, 4000]) select 0);
    _p = [_p select 0, _p select 1, 0];
    private _obj = [_c, _p, _name, _radius, 5, "TOWN", false, 0] call AIC_fnc_addObjective;
    _obj set ["owner", west];
    private _pl = [_obj] call AIC_fnc_parkPlaces;
    private _byHouse = { (nearestTerrainObjects [_x select 0, ["HOUSE", "BUILDING"], 25, false, true]) isNotEqualTo [] } count _pl;
    [_id, count _pl >= _n, format ["%1: %2 places, %3 of them within 25 m of a building", _name, count _pl, _byHouse]] call AIC_T_check;
    [_id, count _pl < 2 || { ([_pl apply { _x select 0 }] call _fnc_near) >= 8 }, format ["%1: the two nearest places are %2 m apart", _name, round ([_pl apply { _x select 0 }] call _fnc_near)]] call AIC_T_check;
    private _doors = [_p, _radius] call _fnc_doors;
    [_id, count _doors > 5 && { ([_pl, _doors] call _fnc_blocked) == 0 }, format ["%1: %2 of %3 places are in front of a door, %4 doors", _name, [_pl, _doors] call _fnc_blocked, count _pl, count _doors]] call AIC_T_check;
    private _trucks = [];
    for "_i" from 1 to 3 do {
        private _r = [_p getPos [_radius + 60, 120 * _i], 200] call AIC_fnc_roadPos;
        ([["B_Truck_01_transport_F", "B_MRAP_01_F"] select (_i == 3), _r] call AIC_T_veh) params ["_v", "_g"];
        _trucks pushBack [_v, _g];
    };
    sleep 2;
    [_c] call AIC_fnc_registerGroups;
    { private _r = _gd get hashValue (_x select 1); _r set ["transportOnly", true]; [_c, _x select 1, "DEFEND", _p, _obj get "id", true] call AIC_fnc_issueOrder; } forEach _trucks;
    _both pushBack [_name, _trucks];
} forEach [
    ["Kavala", [3600, 13100, 0], ["NameCityCapital", "NameCity"], 500, 15],
    ["Village", [16584, 16104, 0], ["NameVillage"], 200, 3]
];
// (one truck now and then does not get there; the air base's vehicles are waited for in the same loop)
private _t1 = time;
private _fnc_in = { params ["_trucks"]; { ((_gd get hashValue (_x select 1)) getOrDefault ["garrisonDone", false]) isEqualTo true } count _trucks };
private _fnc_at = { params ["_trucks"]; { private _v = _x select 0; alive _v && { (_v distance2D ((_v getVariable ["AIC_vehPost", [[0, 0, 0]]]) select 0)) < 20 } } count _trucks };
private _doneAt = [-1, -1];
waitUntil {
    sleep 5;
    [_c] call AIC_fnc_monitorOrders;
    private _n = _both apply { [_x select 1] call _fnc_in };
    { if (_x == 3 && { (_doneAt select _forEachIndex) < 0 }) then { _doneAt set [_forEachIndex, time - _t1] } } forEach _n;
    // (the check wants two of three at each: no longer than until both have them, parked and standing)
    private _still = selectMin (_both apply { { private _v = _x select 0; alive _v && { (abs speed _v) < 1 } && { (_v distance2D ((_v getVariable ["AIC_vehPost", [[0, 0, 0]]]) select 0)) < 20 } } count (_x select 1) });
    if (_airDone < 0 && { ({ ((_gd get hashValue _x) getOrDefault ["garrisonDone", false]) isEqualTo true } count _groups) == count _groups || { time - _t0 > 330 } }) then { _airDone = time - _t0 };
    _airDone >= 0 && { (selectMin _n >= 2 && { _still >= 2 }) || { time - _t1 > 330 } }
};
// --- the air base, when its vehicles are in --------------------------------------
sleep 5;
[_c] call AIC_fnc_monitorOrders;
sleep 3;
private _at = { alive _x && { (_x distance2D ((_x getVariable "AIC_vehPost") select 0)) < 20 } } count _vehs;
[_id, _at >= (count _vehs) - 1, format ["%1 of %2 stand at their places after %3 s", _at, count _vehs, round _airDone]] call AIC_T_check;
[_id, (_vehs findIf { isOnRoad (getPosATL _x) || { [getPosATL _x, 15] call AIC_fnc_onRunway } }) < 0, "no vehicle stands on a road or a runway"] call AIC_T_check;
private _straight = { private _d = (_x getVariable "AIC_vehPost") select 1; (abs (((getDir _x) - _d + 540) % 360 - 180)) < 12 } count _vehs;
[_id, _straight >= (count _vehs) - 2, format ["%1 of %2 are parked straight", _straight, count _vehs]] call AIC_T_check;
[_id, (_vehs findIf { !alive _x || { damage _x > 0.1 } || { ((vectorUp _x) select 2) < 0.9 } }) < 0, "none is damaged or tipped over"] call AIC_T_check;
private _off = { !isEngineOn _x } count _vehs;
[_id, _off >= (count _vehs) - 1, format ["%1 of %2 engines are off", _off, count _vehs]] call AIC_T_check;
[_id, ([_vehs apply { getPosATL _x }] call _fnc_near) > 4, format ["the two nearest vehicles stand %1 m apart", ([_vehs apply { getPosATL _x }] call _fnc_near) toFixed 1]] call AIC_T_check;

// away and back: the same place
private _g1 = _groups select 0;
// (it may have been given another place meanwhile)
private _was = +(((_vehs select 0) getVariable ["AIC_vehPost", [_spots select 0]]) select 0);
[_c, _g1, "ATTACK", _af getPos [900, 200], "", true] call AIC_fnc_issueOrder;
private _new = ["B_MRAP_01_F", _af getPos [430, 300]] call AIC_T_veh;
sleep 1;
[_c] call AIC_fnc_registerGroups;
(_gd get hashValue (_new select 1)) set ["home", _baseId];
[_c, _new select 1, "DEFEND", _af, _baseId, true] call AIC_fnc_issueOrder;
[_id, (((_new select 0) getVariable ["AIC_vehPost", [[0, 0, 0]]]) select 0) distance2D _was > 1, "its place is kept while it is away"] call AIC_T_check;
[_c, _g1, "DEFEND", _af, _baseId, true] call AIC_fnc_issueOrder;
[_id, (((_vehs select 0) getVariable ["AIC_vehPost", [[0, 0, 0]]]) select 0) distance2D _was < 1, "back again it has the same place"] call AIC_T_check;
{ { deleteVehicleCrew _x; deleteVehicle _x } forEach [_x] } forEach (_vehs + [_new select 0]);

{
    _x params ["_name", "_trucks"];
    private _after = _doneAt select _forEachIndex;
    if (_after < 0) then { _after = time - _t1 };
    private _in = [_trucks] call _fnc_at;
    [_id, _in >= 2, format ["%1: %2 of 3 vehicles parked after %3 s, the two nearest %4 m apart (%5)", _name, _in, round _after, round ([_trucks apply { getPosATL (_x select 0) }] call _fnc_near), (_trucks apply {
        private _v = _x select 0;
        (_v getVariable ["AIC_vehPost", [[0, 0, 0], 0]]) params ["_at"];
        format ["%1 m off, %2 at %3 to %4", round (_v distance2D _at), typeOf _v, mapGridPosition _v, mapGridPosition _at]
    }) joinString "; "]] call AIC_T_check;
    { deleteVehicleCrew (_x select 0); deleteVehicle (_x select 0) } forEach _trucks;
} forEach _both;
