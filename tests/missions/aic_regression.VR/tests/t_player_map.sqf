// the places on the map of a side's players (AIC_fnc_playerMapCycle): who is told what, and when.
// No player on the test server: made-up connections, nothing is drawn
private _id = "PMAP";
private _c = [west, [["autoObjectives", false], ["jevEnabled", false], ["useHeadlessClients", false], ["debugMarkers", false], ["playerMap", true]]] call AIC_T_cmd;
private _town = [_c, [1500, 0] call AIC_T_at, "PmTown", 200, 1, "LOCATION"] call AIC_fnc_addObjective;
private _post = [_c, [-1500, 0] call AIC_T_at, "PmPost", 150, 1, "MODULE"] call AIC_fnc_addObjective;
_town set ["owner", east];
_post set ["owner", sideUnknown];
private _n = count (_c get "objectives");
private _fnc_ask = { params ["_owner", "_side"]; [_c, false, [[_owner, _side]]] call AIC_fnc_playerMapCycle };
private _fnc_row = { params ["_told", "_obj"]; private _p = _obj get "pos"; private _rows = ((_told param [0, []]) param [1, []]) select { ((_x select 0) distance2D _p) < 2 }; _rows param [0, []] };

private _t = [901, west] call _fnc_ask;
private _rowT = [_t, _town] call _fnc_row;
private _rowP = [_t, _post] call _fnc_row;
[_id, count _t == 1 && { count ((_t select 0) select 1) == _n } && { (_rowT param [2, west]) isEqualTo east } && { (_rowT param [3, "-"]) isEqualTo "" } && { (_rowP param [2, west]) isEqualTo sideUnknown } && { (_rowP param [3, ""]) isEqualTo "PmPost" },
    format ["a player of his side: all %1 places, the town without its name (%2, %3)", _n, _rowT, _rowP]] call AIC_T_check;
[_id, ([901, west] call _fnc_ask) isEqualTo [], "nothing new: nothing is sent"] call AIC_T_check;
_town set ["owner", west];
_t = [901, west] call _fnc_ask;
[_id, (([_t, _town] call _fnc_row) param [2, east]) isEqualTo west, "the town is taken: told"] call AIC_T_check;
[_id, count ([902, west] call _fnc_ask) == 1, "who joins later: told"] call AIC_T_check;
[_id, ([901, east] call _fnc_ask) isEqualTo [[901, []]] && { ([903, east] call _fnc_ask) isEqualTo [] }, "who goes to a side without a commander loses it, who was always there hears nothing"] call AIC_T_check;
[_c, "debugMarkers", true] call AIC_fnc_setSetting;
[_id, ([902, west] call _fnc_ask) isEqualTo [[902, []]], "with the debug markers: none of ours beside them"] call AIC_T_check;
{ (AIC_ns get "playerMaps") deleteAt _x; } forEach [901, 902, 903];
[west] call AIC_fnc_removeCommander;
