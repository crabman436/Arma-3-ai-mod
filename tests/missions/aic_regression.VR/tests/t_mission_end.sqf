// what a mission maker's own scripts can ask and hear: AIC_fnc_holds, event "AIC_placeTaken"
private _id = "MEND";
private _keptNotes = +(AIC_ns getOrDefault ["notes", []]);
AIC_ns set ["notes", []];
AIC_T_taken = [];
private _eh = [missionNamespace, "AIC_placeTaken", { AIC_T_taken pushBack _this; }] call BIS_fnc_addScriptedEventHandler;
private _c = [west, [["autoObjectives", false], ["jevEnabled", false], ["useHeadlessClients", false]]] call AIC_T_cmd;
private _pos = [1500, 0] call AIC_T_at;
private _town = [_c, _pos, "MeTown", 200, 1, "MODULE"] call AIC_fnc_addObjective;
_town set ["owner", east];

[_id, !([west, "MeTown"] call AIC_fnc_holds) && { !([west] call AIC_fnc_holds) } && { [east, "metown"] call AIC_fnc_holds }, "his town: east holds it, also asked in small letters and without a commander of his own"] call AIC_T_check;
[_id, !([west, "MeTwon"] call AIC_fnc_holds) && { ((AIC_ns get "notes") findIf { (_x find "MeTwon") >= 0 && { (_x find "MeTown") >= 0 } }) >= 0 }, "a name no place has: told, with the names there are"] call AIC_T_check;

private _squad = [west, _pos, 8] call AIC_T_squad;
sleep 0.5;
[_c] call AIC_fnc_updateObjectives;
sleep 0.5;
private _row = AIC_T_taken param [0, []];
[_id, count AIC_T_taken == 1 && { (_row param [0, ""]) isEqualTo "MeTown" } && { (_row param [1, sideUnknown]) isEqualTo west } && { (_row param [2, sideUnknown]) isEqualTo east } && { ((_row param [3, [0, 0, 0]]) distance2D _pos) < 1 },
    format ["eight men in it: one event, with name, new and old owner (%1)", AIC_T_taken]] call AIC_T_check;
[_id, [west, "MeTown"] call AIC_fnc_holds && { [west] call AIC_fnc_holds }, "west holds it, and with it every place"] call AIC_T_check;

// fought over and cleared again: it was not taken from anybody
AIC_T_taken = [];
_town set ["prevOwner", west];
_town set ["owner", sideUnknown];
[_id, !([west, "MeTown"] call AIC_fnc_holds), "fought over: held by nobody"] call AIC_T_check;
[_c] call AIC_fnc_updateObjectives;
sleep 0.5;
[_id, (_town get "owner") isEqualTo west && { AIC_T_taken isEqualTo [] }, format ["cleared again: no event (%1)", AIC_T_taken]] call AIC_T_check;

[missionNamespace, "AIC_placeTaken", _eh] call BIS_fnc_removeScriptedEventHandler;
AIC_T_taken = nil;
AIC_ns set ["notes", _keptNotes];
{ deleteVehicle _x; } forEach (units _squad);
[west] call AIC_fnc_removeCommander;
