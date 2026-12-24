// boats (type "NAVAL"): whatever the order, at a place on land they get water near it and
// nothing else (AIC_fnc_waterPos), and they do go there
private _id = "BOATS";
// a town with dry ground all round it and open, deep sea on one side
private _town = [];
private _sea = -1;
{
    private _p = locationPosition _x;
    _p = [_p select 0, _p select 1, 0];
    if (([0, 45, 90, 135, 180, 225, 270, 315] findIf { surfaceIsWater (_p getPos [50, _x]) }) < 0) then {
        for "_dir" from 0 to 345 step 15 do {
            if (([700, 800, 900, 1000, 1100, 1200] findIf { (getTerrainHeightASL (_p getPos [_x, _dir])) > -5 }) < 0) exitWith { _sea = _dir };
        };
    };
    if (_sea >= 0) exitWith { _town = _p };
} forEach (nearestLocations [[worldSize / 2, worldSize / 2, 0], ["NameVillage", "NameCity", "NameCityCapital", "NameLocal"], worldSize]);
if (_town isEqualTo []) exitWith { [_id, "no place by the open sea on this map"] call AIC_T_skip; };

private _c = [west] call AIC_T_cmd;
private _obj = [_c, _town, "Harbour", 200, 2, "LOCATION"] call AIC_fnc_addObjective;
_obj set ["owner", west];
private _objId = _obj get "id";
(["B_Boat_Armed_01_minigun_F", _town getPos [1100, _sea]] call AIC_T_veh) params ["_boat", "_g"];
sleep 3;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _rec = (_c get "groupData") getOrDefault [hashValue _g, createHashMap];
[_id, (_rec getOrDefault ["type", ""]) isEqualTo "NAVAL", format ["setup: the boat is registered as %1", _rec getOrDefault ["type", "nothing"]]] call AIC_T_check;

private _near = [_town, _boat, 1000] call AIC_fnc_waterPos;
[_id, _near isNotEqualTo [] && { surfaceIsWater _near } && { (_near distance2D _town) <= 1000 }, format ["water %1 m from the middle of the place, on the boat's side", if (_near isEqualTo []) then { -1 } else { round (_near distance2D _town) }]] call AIC_T_check;
[_id, ([_town, _boat, 50] call AIC_fnc_waterPos) isEqualTo [], "none within 50 m: it says so"] call AIC_T_check;

// (DEFEND last: the boat sails on that one)
{
    private _ok = [_c, _g, _x, _town, _objId, true] call AIC_fnc_issueOrder;
    private _wps = (waypoints _g) apply { waypointPosition _x };
    private _dry = { !surfaceIsWater _x } count _wps;
    // (the first waypoint may lie where the boat was made, 1100 m out)
    private _off = { (_x distance2D _town) > 1200 } count _wps;
    private _to = if (_wps isEqualTo []) then { 1e9 } else { (_wps select -1) distance2D _town };
    [_id, _ok isEqualTo true && { _dry == 0 } && { _off == 0 } && { _to <= 1000 }, format ["%1 at a place on land: %2 waypoints, %3 of them on land, %4 far away, the last %5 m from the place", _x, count _wps, _dry, _off, round _to]] call AIC_T_check;
} forEach ["ATTACK", "REINFORCE", "PATROL", "RETREAT", "DEFEND"];

private _goal = waypointPosition ((waypoints _g) select -1);
private _from = _boat distance2D _goal;
private _t = time;
private _ashore = false;
waitUntil {
    sleep 5;
    [_c] call AIC_fnc_updateGroups;
    [_c] call AIC_fnc_monitorOrders;
    if (!surfaceIsWater (getPosATL _boat)) then { _ashore = true };
    (_boat distance2D _goal) < 120 || { time - _t > 180 }
};
[_id, (_boat distance2D _goal) < 120, format ["it sails there: %1 m from its post after %2 s (%3 m before; %4 km/h, the ground there at %5 m)", round (_boat distance2D _goal), round (time - _t), round _from, round speed _boat, (getTerrainHeightASL _goal) toFixed 1]] call AIC_T_check;
[_id, !_ashore && { alive _boat } && { ((units _g) findIf { !alive _x }) < 0 } && { (_rec getOrDefault ["task", ""]) isEqualTo "DEFEND" }, format ["afloat, everybody aboard alive, still on DEFEND (%1)", _rec getOrDefault ["task", ""]]] call AIC_T_check;
