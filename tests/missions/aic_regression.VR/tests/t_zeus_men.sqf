// a man a Zeus controls himself (setting "leaveZeusMen", AIC_fnc_zeusMen): his squad gets no orders until
// he lets go, and nothing appears before his eyes. The test sets the variable the game's module sets; the
// player is a man in "AIC_watchers"
private _id = "ZEUSMEN";
private _kept = missionNamespace getVariable ["AIC_watchers", []];
private _zeus = leader ([civilian, [-3000, 3000] call AIC_T_at, 1] call AIC_T_squad);
missionNamespace setVariable ["AIC_watchers", [_zeus]];
private _c = [west] call AIC_T_cmd;
private _a = [west, [0, 0] call AIC_T_at, 4] call AIC_T_squad;
private _b = [west, [200, 0] call AIC_T_at, 4] call AIC_T_squad;
{ { _x allowDamage false; _x disableAI "PATH"; } forEach (units _x); } forEach [_a, _b];
sleep 0.5;
private _var = "bis_fnc_moduleRemoteControl_owner";
private _fnc_has = {
    AIC_ns deleteAt "zeusMen";
    [_c] call AIC_fnc_registerGroups;
    [_a, _b] apply { _x in (_c get "groups") }
};
private _r = call _fnc_has;
[_id, _r isEqualTo [true, true], format ["setup: he has both squads %1", _r]] call AIC_T_check;

(leader _a) setVariable [_var, _zeus, true];
_r = call _fnc_has;
[_id, _r isEqualTo [false, true] && { (call AIC_fnc_zeusMen) isEqualTo [leader _a] }, format ["the leader is in a Zeus's hands: only the other one is his %1", _r]] call AIC_T_check;
private _spot = (getPosATL (leader _a)) vectorAdd [20, 0, 0];
[_id, !([[_spot]] call AIC_fnc_unseen), "nothing appears 20 m from him"] call AIC_T_check;
(leader _a) setVariable [_var, nil, true];
_r = call _fnc_has;
[_id, _r isEqualTo [true, true] && { [[_spot]] call AIC_fnc_unseen }, format ["he lets go: both again %1", _r]] call AIC_T_check;

private _man = (units _a) select 2;
_man setVariable [_var, _zeus, true];
_r = call _fnc_has;
(_c get "settings") set ["excludePlayerGroups", false];
private _r2 = call _fnc_has;
(_c get "settings") set ["excludePlayerGroups", true];
[_id, _r isEqualTo [false, true] && { _r2 isEqualTo [true, true] }, format ["another man of the squad: as with a player in it (excludePlayerGroups on %1, off %2)", _r, _r2]] call AIC_T_check;

(_c get "settings") set ["leaveZeusMen", false];
_r = call _fnc_has;
(_c get "settings") set ["leaveZeusMen", true];
[_id, _r isEqualTo [true, true], format ["setting off: both %1", _r]] call AIC_T_check;

missionNamespace setVariable ["AIC_watchers", []];
_r = call _fnc_has;
[_id, _r isEqualTo [true, true], format ["the player has gone and left his name behind: both %1", _r]] call AIC_T_check;

missionNamespace setVariable ["AIC_watchers", _kept];
AIC_ns deleteAt "zeusMen";
[west] call AIC_fnc_removeCommander;
{ { deleteVehicle _x; } forEach (units _x); deleteGroup _x; } forEach [_a, _b, group _zeus];
