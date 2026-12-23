// the commander's view on the map (setting "debugMarkers", AIC_fnc_updateDebugMarkers): what stands there is
// what he has in his records, what is over goes, and nothing stays behind
private _id = "DBGMARK";
private _c = [west, [["autoObjectives", false], ["jevEnabled", false], ["useHeadlessClients", false], ["debugMarkers", true]]] call AIC_T_cmd;
private _town = [_c, [1500, 0] call AIC_T_at, "DmTown", 200, 1, "MODULE"] call AIC_fnc_addObjective;
_town set ["owner", east];
private _squad = [west, [0, 0] call AIC_T_at, 4] call AIC_T_squad;
sleep 0.5;
[_c] call AIC_fnc_registerGroups;
private _key = hashValue _squad;
private _oid = _town get "id";
private _rec = (_c get "groupData") getOrDefault [_key, createHashMap];
{ _rec set _x; } forEach [["task", "DEFEND"], ["taskPos", _town get "pos"], ["strength", 0.5], ["morale", 0.6]];
_c set ["garrisons", createHashMapFromArray [[_oid, createHashMapFromArray [["present", 2], ["desired", 6], ["incoming", 1]]]]];
_c set ["threats", [createHashMapFromArray [["pos", [1500, 900] call AIC_T_at], ["power", 12.4], ["count", 3], ["aaLevel", 2], ["armorPower", 5], ["hasArty", true], ["contacts", []]]]];

private _fnc_all = { allMapMarkers select { ((toLowerANSI _x) find "aic_dbg_west_") == 0 } };
private _fnc_name = { (_c getOrDefault ["markerMap", createHashMap]) getOrDefault [_this, ""] };

private _n = [_c] call AIC_fnc_updateDebugMarkers;
private _icon = ("obj_" + _oid) call _fnc_name;
private _text = markerText _icon;
[_id, _text isEqualTo "DmTown [0.0] G 2/6 (+1)!" && { (markerColor _icon) == "ColorRed" }, format ["the town: name, score, too small a garrison in red (%1)", _text]] call AIC_T_check;
private _area = ("objArea_" + _oid) call _fnc_name;
[_id, (markerShape _area) isEqualTo "ELLIPSE" && { (markerColor _area) == "ColorEAST" } && { abs (((markerSize _area) select 0) - 200) < 1 }, "its area, as large as it is, in the colour of who holds it"] call AIC_T_check;
_text = markerText ("thr_0" call _fnc_name);
[_id, _text isEqualTo "THREAT 12 (3) AA2 ARM:5 ARTY" && { abs (((markerSize ("thrAA_0" call _fnc_name)) select 0) - 2200) < 1 }, format ["the enemy, with the reach of his air defence (%1)", _text]] call AIC_T_check;
_text = markerText (("grp_" + _key) call _fnc_name);
private _long = 2 * ((markerSize (("line_" + _key) call _fnc_name)) select 1);
[_id, (_text find "DEFEND 50% M60") > 0 && { abs (_long - ((leader _squad) distance2D (_town get "pos"))) < 5 }, format ["the squad, and a line to where it is sent (%1, %2 m)", _text, round _long]] call AIC_T_check;
[_id, _n == count (call _fnc_all) && { ([_c] call AIC_fnc_updateDebugMarkers) == _n } && { _n == count (call _fnc_all) }, format ["%1 markers, and no more when they are drawn again", _n]] call AIC_T_check;

_town set ["owner", west];
_c set ["threats", []];
_rec set ["task", "IDLE"];
private _m = [_c] call AIC_fnc_updateDebugMarkers;
// (three for the enemy and the line)
[_id, (markerColor _area) == "ColorWEST" && { ((call _fnc_all) findIf { ((toLowerANSI _x) find "_thr") >= 0 || { ((toLowerANSI _x) find "_line_") >= 0 } }) < 0 } && { _m == count (call _fnc_all) } && { _m == _n - 4 },
    format ["the town is ours, the enemy gone, the squad without an order: seen on the map (%1 markers)", _m]] call AIC_T_check;
{ deleteVehicle _x; } forEach (units _squad);
sleep 0.5;
[_c] call AIC_fnc_updateDebugMarkers;
[_id, ((call _fnc_all) findIf { ((toLowerANSI _x) find "_grp_") >= 0 }) < 0, "the squad is gone, its marker too"] call AIC_T_check;

[_c] call AIC_fnc_commanderCycle;
private _on = count (call _fnc_all);
(_c get "settings") set ["debugMarkers", false];
[_c] call AIC_fnc_commanderCycle;
[_id, _on > 0 && { (call _fnc_all) isEqualTo [] }, format ["switched off during the game: all %1 go", _on]] call AIC_T_check;
[_c] call AIC_fnc_updateDebugMarkers;
_on = count (call _fnc_all);
[west] call AIC_fnc_removeCommander;
[_id, _on > 0 && { (call _fnc_all) isEqualTo [] }, format ["the commander goes: all %1 go", _on]] call AIC_T_check;
