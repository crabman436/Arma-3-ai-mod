// a new order that comes in while one of the scripts that lead single men sleeps: AIC_fnc_lifeWatch (men off duty sit
// down) and AIC_fnc_searchHouses (a team goes from room to room) ask again before they give the next command. Without
// that a man sits down or walks on into the house after his squad was ordered away, and stays behind until the next
// order. Each case once without a new order, to show that the command would have come just then
private _id = "ASKSAGAIN";
private _c = [west, [["steadyAssaults", false], ["cacheDistance", 0], ["manageGarrisons", false], ["manageDynSim", false], ["useTransport", false]]] call AIC_T_cmd;
private _gd = _c get "groupData";
private _pos = [0, 0] call AIC_T_at;
private _obj = [_c, _pos, "RestTown", 200, 1, "MARKER"] call AIC_fnc_addObjective;
_obj set ["owner", west];
private _oid = _obj get "id";
private _house = createVehicle ["Land_i_House_Big_01_V1_F", _pos getPos [60, 0], [], 0, "CAN_COLLIDE"];
_house allowDamage false;
private _rooms = count (_house buildingPos -1);

private _fnc_squad = {
    private _g = [west, _pos getPos [40, 0], 6] call AIC_T_squad;
    sleep 1;
    [_c] call AIC_fnc_registerGroups;
    [_c] call AIC_fnc_updateGroups;
    [_c, _g, "DEFEND", _pos, _oid, true] call AIC_fnc_issueOrder;
    sleep 1;
    _g
};
private _fnc_away = { [_c, _this, "PATROL", _pos getPos [600, 180], "", true] call AIC_fnc_issueOrder };
private _fnc_done = { { deleteVehicle _x } forEach units _this; };

// --- off duty: no house near enough and nowhere to sit, so they sit down where they are when its first 2 s are over
private _fnc_rest = {
    params ["_order"];
    private _g = call _fnc_squad;
    { _x setPosATL (_pos getPos [300 + 3 * _forEachIndex, 90]) } forEach units _g;
    private _men = (units _g) select [4, 2];
    [_c, _g, _men, [], _oid] spawn AIC_fnc_lifeWatch;
    sleep 1;
    if (_order) then { _g call _fnc_away };
    sleep 3;
    private _r = _men apply { currentCommand _x };
    private _on = (_men findIf { (_x getVariable ["AIC_lifePost", []]) isNotEqualTo [] }) >= 0;
    _g call _fnc_done;
    [_r, _on]
};
([false] call _fnc_rest) params ["_sit"];
[_id, ({ _x isEqualTo "STOP" } count _sit) == 2, format ["two men off duty stop and sit down (%1)", _sit]] call AIC_T_check;
([true] call _fnc_rest) params ["_go", "_still"];
[_id, ({ _x isEqualTo "STOP" } count _go) == 0 && { !_still }, format ["ordered away a second before, they go along (%1, still off duty: %2)", _go, _still]] call AIC_T_check;

// --- a team in a house: at its place in the first room, it is sent to the next one with the next look
private _fnc_search = {
    params ["_order"];
    private _g = call _fnc_squad;
    (_gd get hashValue _g) set ["task", "SEARCH"];
    [_c, _g, [_house], _oid] spawn AIC_fnc_searchHouses;
    // (it looks every 1.5 s)
    sleep 2.1;
    private _men = (units _g) select { (_x getVariable ["AIC_searchTo", []]) isNotEqualTo [] };
    { _x setPosATL ((_x getVariable "AIC_searchTo") select 0) } forEach _men;
    if (_order) then { _g call _fnc_away };
    sleep 3;
    private _r = _men apply { [currentCommand _x, round ((expectedDestination _x select 0) distance2D _house)] };
    if (!_order) then { _g call _fnc_away; sleep 2 };
    _g call _fnc_done;
    _r
};
private _in = [false] call _fnc_search;
[_id, _rooms > 3 && { ({ (_x select 0) isEqualTo "MOVE" && { (_x select 1) < 15 } } count _in) >= 1 }, format ["a team goes on to the next room (%1; the house has %2 places)", _in, _rooms]] call AIC_T_check;
private _out = [true] call _fnc_search;
[_id, count _out > 0 && { ({ (_x select 0) in ["MOVE", "STOP"] && { (_x select 1) < 15 } } count _out) == 0 }, format ["ordered away half a second before, it does not (%1)", _out]] call AIC_T_check;
deleteVehicle _house;
