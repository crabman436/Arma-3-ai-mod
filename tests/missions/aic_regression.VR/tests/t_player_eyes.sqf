// what a squad led by a player sees counts for his commander (AIC_fnc_playerEyes, AIC_fnc_playerLook,
// AIC_fnc_playerSeen). No player on the test server: an AI squad nobody commands stands in for him
private _id = "PEYES";
private _c = [west, [["autoObjectives", false], ["jevEnabled", false], ["useHeadlessClients", false]]] call AIC_T_cmd;
private _squad = [west, [0, 0] call AIC_T_at, 4] call AIC_T_squad;
_squad setVariable ["AIC_exclude", true];
private _foes = [east, [0, 150] call AIC_T_at, 3] call AIC_T_squad;
{ _x disableAI "ALL"; _x allowDamage false; } forEach (units _foes);
_squad setCombatMode "BLUE"; // (they look, they do not fire)
{ _x disableAI "PATH"; _x allowDamage false; } forEach (units _squad);
sleep 0.5;
private _leader = leader _squad;
{ _squad reveal [_x, 4]; } forEach (units _foes);
sleep 1;
[_c] call AIC_fnc_registerGroups;
private _fnc_known = { params ["_groups"]; _c set ["knownEnemies", []]; [_c, _groups] call AIC_fnc_gatherIntel; ((_c get "knownEnemies") findIf { (_x get "group") isEqualTo _foes }) >= 0 };

private _rows = [_squad, west] call AIC_fnc_playerLook;
[_id, count _rows == 3 && { (_rows findIf { !((_x select 4) in (units _foes)) }) < 0 }, format ["setup: its leader knows the three (%1)", _rows apply { [_x select 4, _x select 6] }]] call AIC_T_check;
[_id, !([[]] call _fnc_known), "nobody of the commander's has seen them, and no player is there: he does not know of them"] call AIC_T_check;
[_id, [[_squad]] call _fnc_known, "the squad counts as led by a player: he knows of them"] call AIC_T_check;
[_c, "playerSightings", false] call AIC_fnc_setSetting;
[_id, !([[_squad]] call _fnc_known), "switched off: he does not"] call AIC_T_check;
[_c, "playerSightings", true] call AIC_fnc_setSetting;

// what comes from another machine
private _key = hashValue _squad;
private _far = leader ([east, [0, 3800] call AIC_T_at, 1] call AIC_T_squad);
private _sent = [[[1, 2, 0], "", east, 0, _leader, 5, 10], [[1, 2, 0], "", east, 0, _leader, 5, -1], ["no row"], [["a", "b"], "", east, 0, _leader, 5, 10], [[1, 2, 0], "", east, 0, _far, 5, 10]];
private _took = [_squad, _sent] call AIC_fnc_playerSeen;
private _kept = (AIC_ns get "playerSeen") getOrDefault [_key, [-1, []]];
[_id, _took && { count (_kept select 1) == 2 } && { abs ((((_kept select 1) select 0) select 6) - ((time - 10) max 0)) < 2 } && { (((_kept select 1) select 1) select 6) == -1 },
    format ["the age becomes the server's time, what is no row or an enemy 3.8 km away is left out (%1)", _kept]] call AIC_T_check;
_leader setVariable ["AIC_down", time];
[_id, !([[_squad]] call _fnc_known), "its leader lies unconscious: he tells nothing"] call AIC_T_check;
_leader setVariable ["AIC_down", nil];
_kept set [0, time - 1300];
[_c, [_squad]] call AIC_fnc_playerEyes;
[_id, !(_key in (AIC_ns get "playerSeen")), "an old answer is forgotten"] call AIC_T_check;
{ deleteVehicle _x; } forEach ((units _squad) + (units _foes) + [_far]);
[west] call AIC_fnc_removeCommander;
