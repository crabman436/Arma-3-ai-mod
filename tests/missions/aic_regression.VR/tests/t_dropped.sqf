// dropped weapons: a dead man's rifle lies beside him in an object of its own. It goes with his body
// (AIC_fnc_cleanupCycle, setting "cleanupWeapons"); off, and with AIC_keep, it stays
private _id = "DROPPED";
private _pos = [-600, 900, 0] call AIC_T_at;
private _c = [west, createHashMapFromArray [["autoObjectives", false], ["loopInterval", 600], ["jevEnabled", false], ["useTransport", false],
    ["cleanupDelay", 0], ["cleanupPlayerDistance", 0]]] call AIC_fnc_createCommander;
// (the key is there from the start, with a time long before the mission)
private _t0 = time;
waitUntil { sleep 0.2; ((_c get "lastPlanTime") >= 0 && { !("opening" in _c) }) || { time - _t0 > 60 } };
private _fnc_holders = {
    private _all = (nearestObjects [_pos, ["WeaponHolderSimulated", "GroundWeaponHolder"], 150]) + ((entities "WeaponHolderSimulated") select { (_x distance2D _pos) < 150 });
    _all arrayIntersect _all
};
private _fnc_lying = { count (call _fnc_holders) };
{ deleteVehicle _x } forEach (call _fnc_holders);

// eight men with rifles die; [weapons lying with the bodies, how many of them the engine names, left after the cleanup, ms]
private _fnc_round = {
    params ["_on"];
    (_c get "settings") set ["cleanupWeapons", _on];
    private _g = [west, _pos, 8] call AIC_T_squad;
    private _men = units _g;
    sleep 1;
    { _x setDamage 1 } forEach _men;
    sleep 6;
    private _before = call _fnc_lying;
    private _named = 0;
    { _named = _named + ({ !isNull _x } count (getCorpseWeaponholders _x)) } forEach _men;
    _c set ["deadQueue", +_men];
    { _x setVariable ["AIC_killedAt", time - 1] } forEach _men;
    private _t = diag_tickTime;
    isNil { [_c] call AIC_fnc_cleanupCycle };
    private _ms = 1000 * (diag_tickTime - _t);
    sleep 3;
    private _after = call _fnc_lying;
    [_before, _named, _after, _ms, { !isNull _x } count _men]
};
private _old = [false] call _fnc_round;
// (does the engine take them away by itself, only later? Then the setting is not needed)
sleep 45;
private _later = call _fnc_lying;
{ deleteVehicle _x } forEach (call _fnc_holders);
sleep 1;
private _new = [true] call _fnc_round;
diag_log text format ["AIC_TEST|DROPPED|RESULT|[lying, named by the engine, left, ms, bodies left] setting off %1 (after 45 s more %3 left), on %2", _old, _new, _later];
[_id, (_old select 0) > 0 && { _later > 0 }, format ["setting off: of %1 dropped weapons %2 stay when the bodies are gone, %3 of them after 45 s more", _old select 0, _old select 2, _later]] call AIC_T_check;
[_id, (_new select 0) > 0 && { (_new select 2) == 0 } && { (_new select 4) == 0 }, format ["setting on: %1 dropped weapons go with the bodies, %2 stay", _new select 0, _new select 2]] call AIC_T_check;

// a weapon the mission wants to keep
private _g = [west, _pos, 2] call AIC_T_squad;
private _men = units _g;
{ _x setDamage 1 } forEach _men;
sleep 6;
private _holders = [];
{ _holders append ((getCorpseWeaponholders _x) select { !isNull _x }) } forEach _men;
{ _x setVariable ["AIC_keep", true] } forEach _holders;
_c set ["deadQueue", +_men];
{ _x setVariable ["AIC_killedAt", time - 1] } forEach _men;
[_c] call AIC_fnc_cleanupCycle;
sleep 1;
[_id, _holders isNotEqualTo [] && { (_holders findIf { isNull _x }) < 0 } && { (_men findIf { !isNull _x }) < 0 }, format ["%1 weapons with AIC_keep stay, the bodies go", count _holders]] call AIC_T_check;
{ deleteVehicle _x } forEach _holders;
[west] call AIC_fnc_removeCommander;
