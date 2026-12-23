// dropped weapons: a dead man's rifle lies beside him in an object of its own. The engine deletes it together with his
// body, with setting "cleanupWeapons" on or off (AIC_fnc_cleanupCycle), and with AIC_keep on the weapon too. With
// AIC_keep on the body both stay
private _id = "DROPPED";
private _pos = [-600, 900, 0] call AIC_T_at;
// (a long delay: only the bodies the test hands over, dead for longer than that, are cleaned up)
private _c = [west, createHashMapFromArray [["autoObjectives", false], ["loopInterval", 600], ["jevEnabled", false], ["useTransport", false],
    ["cleanupDelay", 1000], ["replanOnContact", false], ["cleanupPlayerDistance", 0]]] call AIC_fnc_createCommander;
// (the key is there from the start, with a time long before the mission)
private _t0 = time;
waitUntil { sleep 0.2; ((_c get "lastPlanTime") >= 0 && { !("opening" in _c) }) || { time - _t0 > 60 } };
private _fnc_holders = {
    private _all = (nearestObjects [_pos, ["WeaponHolderSimulated", "GroundWeaponHolder"], 150]) + ((entities "WeaponHolderSimulated") select { (_x distance2D _pos) < 150 });
    _all arrayIntersect _all
};
private _fnc_lying = { count (call _fnc_holders) };
{ deleteVehicle _x } forEach (call _fnc_holders);

// men die; waits until the engine names a weapon for each of them, 12 s at most, and says every second how many bodies are
// there, how many of them still hold a rifle, how many weapons lie there and how many of those the engine names
private _fnc_die = {
    params ["_men", "_what"];
    { _x setDamage 1 } forEach _men;
    private _says = [];
    for "_s" from 1 to 12 do {
        sleep 1;
        private _there = _men select { !isNull _x };
        private _named = 0;
        { _named = _named + ({ !isNull _x } count (getCorpseWeaponholders _x)) } forEach _there;
        _says pushBack [count _there, { primaryWeapon _x isNotEqualTo "" } count _there, call _fnc_lying, _named];
        if (_named >= count _men) exitWith {};
    };
    diag_log text format ["AIC_TEST|%1|INFO|%2, %3 men: [bodies, with a rifle, weapons lying, named by the engine] each second %4", _id, _what, count _men, _says];
};
private _fnc_weaponsOf = {
    private _all = [];
    { _all append ((getCorpseWeaponholders _x) select { !isNull _x }) } forEach _this;
    _all
};
// says in the log when a body or a weapon is deleted, and what code did it
private _fnc_tell = {
    {
        _x addEventHandler ["Deleted", {
            params ["_what"];
            diag_log text format ["AIC_TEST|DROPPED|INFO|deleted at %1 s: %2, AIC_keep %3, by %4", time toFixed 2, typeOf _what, _what getVariable ["AIC_keep", false], diag_stacktrace apply { [_x select 0, _x select 1] }];
        }];
    } forEach _this;
};

// what the engine does without our code: do the weapons stay while the bodies lie there, and when those are deleted?
// (in the first run eight men who had stood there for a second left no weapon, two killed at once left two: both ways)
private _alone = [];
private _wait = 0;
{
    private _g = [west, _pos, 4] call AIC_T_squad;
    private _men = units _g;
    if (_x > 0) then { sleep _x };
    [_men, format ["the engine alone, killed after %1 s", _x]] call _fnc_die;
    private _arms = _men call _fnc_weaponsOf;
    if (_arms isNotEqualTo []) then { _wait = _x };
    (_men + _arms) call _fnc_tell;
    sleep 5;
    private _row = [_x, count _arms, { !isNull _x } count _arms];
    { deleteVehicle _x } forEach _men;
    { sleep _x; _row pushBack ({ !isNull _x } count _arms) } forEach [0.1, 1, 5];
    _alone pushBack _row;
    { deleteVehicle _x } forEach (_arms + (call _fnc_holders));
    sleep 1;
} forEach [1, 0];
diag_log text format ["AIC_TEST|%1|RESULT|the engine alone: [killed after s, weapons, 5 s later, then the bodies are deleted by hand: after 0.1 s, 1 s, 6 s] %2", _id, _alone];

// eight men with rifles die; [weapons lying with the bodies, how many of them the engine names, left after the cleanup, ms]
private _fnc_round = {
    params ["_on"];
    (_c get "settings") set ["cleanupWeapons", _on];
    private _g = [west, _pos, 8] call AIC_T_squad;
    private _men = units _g;
    if (_wait > 0) then { sleep _wait };
    [_men, format ["cleanupWeapons %1", _on]] call _fnc_die;
    private _before = call _fnc_lying;
    private _bodies = { !isNull _x } count _men;
    private _named = 0;
    { _named = _named + ({ !isNull _x } count (getCorpseWeaponholders _x)) } forEach _men;
    _c set ["deadQueue", +_men];
    { _x setVariable ["AIC_killedAt", time - 2000] } forEach _men;
    private _t = diag_tickTime;
    isNil { [_c] call AIC_fnc_cleanupCycle };
    private _ms = 1000 * (diag_tickTime - _t);
    sleep 3;
    private _after = call _fnc_lying;
    [_before, _named, _after, _ms, { !isNull _x } count _men, _bodies]
};
private _old = [false] call _fnc_round;
{ deleteVehicle _x } forEach (call _fnc_holders);
sleep 1;
private _new = [true] call _fnc_round;
diag_log text format ["AIC_TEST|DROPPED|RESULT|[lying, named by the engine, left, ms, bodies left, bodies before] setting off %1, on %2", _old, _new];
[_id, (_old select 0) > 0 && { (_old select 2) == 0 } && { (_old select 4) == 0 }, format ["setting off: %1 dropped weapons go with the bodies, %2 stay (the engine)", _old select 0, _old select 2]] call AIC_T_check;
[_id, (_new select 0) > 0 && { (_new select 2) == 0 } && { (_new select 4) == 0 }, format ["setting on: %1 dropped weapons go with the bodies, %2 stay", _new select 0, _new select 2]] call AIC_T_check;

// AIC_keep on the weapon: the engine does not ask for it (measured, not checked)
private _g = [west, _pos, 2] call AIC_T_squad;
private _men = units _g;
[_men, "AIC_keep"] call _fnc_die;
private _holders = _men call _fnc_weaponsOf;
(_men + _holders) call _fnc_tell;
{ _x setVariable ["AIC_keep", true] } forEach _holders;
_c set ["deadQueue", +_men];
{ _x setVariable ["AIC_killedAt", time - 2000] } forEach _men;
[_c] call AIC_fnc_cleanupCycle;
sleep 1;
diag_log text format ["AIC_TEST|%1|RESULT|AIC_keep on %2 weapons, not on the bodies: %3 of them gone, %4 bodies left", _id, count _holders, { isNull _x } count _holders, { !isNull _x } count _men];
{ deleteVehicle _x } forEach _holders;

// a weapon the mission wants to keep: AIC_keep on the body. The third body has none and goes in the same pass
_g = [west, _pos, 3] call AIC_T_squad;
_men = units _g;
[_men, "AIC_keep on two of three bodies"] call _fnc_die;
private _marked = _men select [0, 2];
private _other = _men select 2;
_holders = _marked call _fnc_weaponsOf;
{ _x setVariable ["AIC_keep", true] } forEach _marked;
_c set ["deadQueue", +_men];
{ _x setVariable ["AIC_killedAt", time - 2000] } forEach _men;
[_c] call AIC_fnc_cleanupCycle;
sleep 1;
[_id, count _holders == 2 && { (_holders findIf { isNull _x }) < 0 } && { (_marked findIf { isNull _x }) < 0 } && { isNull _other }, format ["with AIC_keep on the body both stay (%1 of 2 bodies, %2 of %3 weapons), the body without it is gone (%4)",
    { !isNull _x } count _marked, { !isNull _x } count _holders, count _holders, isNull _other]] call AIC_T_check;
{ deleteVehicle _x } forEach (_marked + _holders);
[west] call AIC_fnc_removeCommander;
