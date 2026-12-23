// a town just taken (setting "takeOver"): the garrison mans the two machine guns the enemy left behind, not the one in
// which an enemy still sits, and digs in once nobody has seen an enemy near it for two minutes. With the setting off the
// guns stay empty, and an enemy seen three minutes ago keeps the garrison from digging in
#include "\z\aic\addons\main\script_component.hpp"

private _id = "TAKEN";
private _c = [west, [
    ["keepGunsManned", true], ["keepPosts", true], ["useArtillery", false], ["useAir", false], ["useTransport", false], ["useHeadlessClients", false], ["jevEnabled", false],
    ["useMorale", false], ["orderDelay", 0], ["useRecon", false], ["cacheDistance", 0], ["manageDynSim", false], ["replanOnContact", false], ["dynamicSquads", false],
    ["fortifyObjectives", true]
]] call AIC_T_cmd;
private _set = _c get "settings";
private _pos = [-2000, 1500] call AIC_T_at;
_pos = [_pos select 0, _pos select 1, 0];
private _obj = [_c, _pos, "TkTown", 100, 1, "MARKER"] call AIC_fnc_addObjective;
{ _obj set _x } forEach [["owner", west], ["prevOwner", east], ["urban", false], ["fortHeldSince", time - 1000]];
private _oid = _obj get "id";
private _guns = [0, 180, 90] apply {
    private _gun = createVehicle ["O_HMG_01_high_F", _pos getPos [35, _x], [], 0, "CAN_COLLIDE"];
    _gun setVariable ["AIC_fortSide", east, true];
    _gun
};
_guns params ["_one", "_two", "_his"];
// (he can see and do nothing: the test is about whose gun it is)
private _eg = [east, _pos getPos [38, 90], 1] call AIC_T_squad;
private _foe = leader _eg;
_foe allowDamage false;
_foe setCaptive true;
{ _foe disableAI _x } forEach ["TARGET", "AUTOTARGET", "MOVE"];
_foe moveInGunner _his;
private _g = [west, _pos getPos [12, 270], 8] call AIC_T_squad;
// the gunner of the first gun lives: he has given himself up and stands beside it
private _pg = [east, _pos getPos [30, 45], 1] call AIC_T_squad;
private _gaveUp = leader _pg;
_gaveUp allowDamage false;
_gaveUp setCaptive true;
{ _gaveUp disableAI _x } forEach ["TARGET", "AUTOTARGET", "MOVE"];
_gaveUp setVariable ["AIC_gunnerOf", _one];
_one setVariable ["AIC_gunner", _gaveUp];
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _rec = (_c get "groupData") getOrDefault [hashValue _g, createHashMap];
// (its posts first, without a gun: those are what is asked for here)
_set set ["garrisonManStatics", false];
[_c, _g, "DEFEND", _pos, _oid, true] call AIC_fnc_issueOrder;
_rec set ["home", _oid];
private _t0 = time;
waitUntil { sleep 3; [_c] call AIC_fnc_monitorOrders; (_rec getOrDefault ["garrisonDone", false]) || { time - _t0 > 120 } };
_set set ["garrisonManStatics", true];
[_id, (gunner _his) isEqualTo _foe && { isNull gunner _one } && { isNull gunner _two }, format ["setup: two guns of the enemy are empty, he sits in the third, the garrison is in place after %1 s", round (time - _t0)]] call AIC_T_check;

// cycles until both guns are manned, s at most -> s it took, -1 = not
private _fnc_wait = {
    params ["_max"];
    private _t0 = time;
    private _next = 0;
    waitUntil {
        sleep 1;
        if (time >= _next) then { _next = time + 5; [_c] call AIC_fnc_manGuns; [_c] call AIC_fnc_monitorOrders };
        (alive gunner _one && { alive gunner _two }) || { time - _t0 > _max }
    };
    if (alive gunner _one && { alive gunner _two }) then { round (time - _t0) } else { -1 }
};
private _fnc_sent = { { alive (_x getVariable ["AIC_gunnerOf", objNull]) } count units _g };

// --- the guns: off, then on ---------------------------------------------------------------------------------
_set set ["takeOver", false];
private _s = [AIC_GUN_QUIET + 20] call _fnc_wait;
[_id, _s < 0 && { (call _fnc_sent) == 0 }, format ["off: his guns stay empty (%1 men sent)", call _fnc_sent]] call AIC_T_check;
_set set ["takeOver", true];
_s = [120] call _fnc_wait;
[_id, _s >= 0 && { ([_one, _two] findIf { (side group gunner _x) isNotEqualTo west }) < 0 }, format ["on: the garrison mans both (%1 s)", _s]] call AIC_T_check;
[_id, ([_one, _two] findIf { (_x getVariable ["AIC_fortSide", east]) isNotEqualTo west }) < 0, "and they count as its own"] call AIC_T_check;
[_id, (gunner _his) isEqualTo _foe && { (_his getVariable ["AIC_fortSide", west]) isEqualTo east } && { (call _fnc_sent) == 2 }, format ["nobody goes to the gun in which he still sits (%1 men at guns)", call _fnc_sent]] call AIC_T_check;

// --- digging in ---------------------------------------------------------------------------------------------
// (the town is 100 m in radius) an enemy so far away, seen so many s ago -> objects made
private _fnc_dig = {
    params ["_on", "_ago", ["_m", 300], ["_fight", 1e6]];
    _rec set ["lastEngaged", time - _fight];
    _set set ["takeOver", _on];
    private _p = _pos getPos [_m, 90];
    private _seen = createHashMapFromArray [["pos", _p], ["seenPos", _p], ["known", []], ["type", "INF"], ["power", 4], ["count", 4], ["side", east], ["lastSeen", time - _ago], ["airborne", false], ["group", grpNull]];
    _c set ["knownEnemies", [_seen]];
    _c set ["threats", [createHashMapFromArray [["pos", _p], ["power", 4], ["newestSeen", time - _ago], ["count", 1], ["contacts", [_seen]]]]];
    _c set ["fortifyTime", -1e6];
    [_c] call AIC_fnc_fortifyCycle
};
private _made = [[false, 180], [true, 60], [true, 180, 300, 20], [true, 180]] apply { _x call _fnc_dig };
[_id, (_made select 0) == 0, format ["off: an enemy seen 3 minutes ago keeps it from digging in (%1 objects)", _made select 0]] call AIC_T_check;
[_id, (_made select 1) == 0, format ["on: so does one seen a minute ago (%1 objects)", _made select 1]] call AIC_T_check;
[_id, (_made select 2) == 0, format ["on: so does a fight 20 s ago (%1 objects)", _made select 2]] call AIC_T_check;
[_id, (_made select 3) > 0, format ["on: one seen 3 minutes ago does not (%1 objects)", _made select 3]] call AIC_T_check;
private _far = [true, 10, 600] call _fnc_dig;
[_id, _far > 0, format ["on: nor does one seen just now 600 m away (%1 objects)", _far]] call AIC_T_check;
// (the whole plan: the guns it has taken over are not cleared away)
for "_i" from 1 to 20 do {
    if ((_obj getOrDefault ["fort", createHashMap]) getOrDefault ["done", false]) exitWith {};
    [true, 180] call _fnc_dig;
};
sleep 1;
[_id, alive _one && { alive _two } && { (_obj getOrDefault ["fort", createHashMap]) getOrDefault ["done", false] }, format ["dug in (%1 objects), and the guns it took over still stand", count ((_obj getOrDefault ["fort", createHashMap]) getOrDefault ["objects", []])]] call AIC_T_check;

{ deleteVehicle _x } forEach ((_obj getOrDefault ["fort", createHashMap]) getOrDefault ["objects", []]);
deleteVehicle _foe;
deleteVehicle _gaveUp;
{ deleteVehicle _x } forEach _guns;
