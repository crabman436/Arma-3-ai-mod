// what a mission maker's own scripts can ask and hear: AIC_fnc_holds, event "AIC_placeTaken"
private _id = "MEND";
private _keptNotes = +(AIC_ns getOrDefault ["notes", []]);
AIC_ns set ["notes", []];
// (who held a place last outlives a commander: not what an earlier test left at the same spot)
AIC_ns deleteAt "placeHolders";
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

// two commanders and a third side without one, who has sat in a town since the start
private _d = [independent, [["autoObjectives", false], ["jevEnabled", false], ["useHeadlessClients", false]]] call AIC_T_cmd;
private _pos2 = [-1500, 0] call AIC_T_at;
private _towns = [_c, _d] apply { [_x, _pos2, "MeOther", 200, 1, "MODULE"] call AIC_fnc_addObjective };
private _foes = [east, _pos2, 8] call AIC_T_squad;
private _eyes = [[west, _pos2 getPos [230, 0], 1] call AIC_T_squad, [independent, _pos2 getPos [230, 180], 1] call AIC_T_squad];
sleep 0.5;
{ [_x] call AIC_fnc_registerGroups; [_x] call AIC_fnc_updateObjectives; } forEach [_c, _d];
sleep 0.5;
[_id, (_towns findIf { (_x get "owner") isNotEqualTo east }) < 0 && { AIC_T_taken isEqualTo [] }, format ["both only learn who has it: no event (%1, %2)", _towns apply { _x get "owner" }, AIC_T_taken]] call AIC_T_check;
{ _x set ["owner", west]; } forEach _towns;
((_towns select 0) get "holder") set [1, west];
{ [_x] call AIC_fnc_updateObjectives; } forEach [_c, _d];
sleep 0.5;
[_id, count AIC_T_taken == 1 && { ((AIC_T_taken select 0) select [0, 3]) isEqualTo ["MeOther", east, west] }, format ["it falls to the side without a commander: one event from two who see it (%1)", AIC_T_taken]] call AIC_T_check;
{ deleteVehicle _x; } forEach ((units _foes) + (units (_eyes select 0)) + (units (_eyes select 1)));
[independent] call AIC_fnc_removeCommander;

[missionNamespace, "AIC_placeTaken", _eh] call BIS_fnc_removeScriptedEventHandler;
AIC_T_taken = nil;
AIC_ns set ["notes", _keptNotes];
{ deleteVehicle _x; } forEach (units _squad);
[west] call AIC_fnc_removeCommander;
