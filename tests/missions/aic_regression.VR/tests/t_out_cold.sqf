// men who lie unconscious without our own wounded care having put them there (ACE medical, revive
// scripts): they lead nobody, count for nothing and are given no job until they wake up
private _id = "COLD";
private _c = [west, [["autoObjectives", false], ["jevEnabled", false], ["useHeadlessClients", false], ["woundedCare", false]]] call AIC_T_cmd;
private _g = [west, [-1500, 300] call AIC_T_at, 5] call AIC_T_squad;
sleep 0.5;
{ _x disableAI "ALL"; } forEach (units _g);
[_c] call AIC_fnc_registerGroups;
private _led = leader _g;
private _power = [_g] call AIC_fnc_groupPower;
private _seen = [east, getPosATL _led, 200] call AIC_fnc_enemyWithin;
[_id, ([_g] call AIC_fnc_groupLeader) isEqualTo _led && { abs (_power - 5) < 0.2 } && { _seen }, format ["awake: the leader leads, five men count (%1)", _power]] call AIC_T_check;

// (ten seconds at most: the checks tell when somebody does not fall or get up)
private _until = time + 10;
_led setUnconscious true;
waitUntil { sleep 0.1; (lifeState _led) isEqualTo "INCAPACITATED" || { time > _until } };
private _new = [_g] call AIC_fnc_groupLeader;
_power = [_g] call AIC_fnc_groupPower;
[_id, _new isNotEqualTo _led && { alive _new } && { abs (_power - 4) < 0.2 }, format ["the leader is out cold: another one leads, four men count (%1)", _power]] call AIC_T_check;
[_id, !(_led in ([_g, true] call AIC_fnc_spareMen)), "he is nobody to spare"] call AIC_T_check;
[_g, true] call AIC_fnc_groupLeader;
[_id, (leader _g) isEqualTo _new, "with an order the other one really gets the squad"] call AIC_T_check;

{ _x setUnconscious true; } forEach (units _g);
_until = time + 10;
waitUntil { sleep 0.1; ((units _g) findIf { (lifeState _x) isNotEqualTo "INCAPACITATED" }) < 0 || { time > _until } };
private _picture = (([createHashMap, true] call AIC_fnc_unitPicture) getOrDefault [west, [[], [], []]]) select 0;
private _count = { (_x distance2D _led) < 60 } count _picture;
[_id, ([_g] call AIC_fnc_groupLeader) isEqualTo (leader _g) && { ([_g] call AIC_fnc_groupPower) == 0 } && { _count == 0 } && { !([east, getPosATL _led, 200] call AIC_fnc_enemyWithin) },
    format ["all of them: they still have a leader, no power, and hold no place (%1 counted)", _count]] call AIC_T_check;

{ _x setUnconscious false; } forEach (units _g);
_until = time + 10;
waitUntil { sleep 0.1; ((units _g) findIf { (lifeState _x) isEqualTo "INCAPACITATED" }) < 0 || { time > _until } };
[_id, abs (([_g] call AIC_fnc_groupPower) - 5) < 0.2, "awake again: they count again"] call AIC_T_check;
{ deleteVehicle _x; } forEach (units _g);
deleteGroup _g;
[west] call AIC_fnc_removeCommander;
