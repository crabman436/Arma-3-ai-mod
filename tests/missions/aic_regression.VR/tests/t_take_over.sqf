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

// --- who goes to one more gun: not the man whose post faces a known enemy -----------------------------------
private _fnc_known = {
    params ["_p", "_ago"];
    private _seen = createHashMapFromArray [["pos", _p], ["seenPos", _p], ["known", []], ["type", "INF"], ["power", 4], ["count", 4], ["side", east], ["lastSeen", time - _ago], ["airborne", false], ["group", grpNull]];
    _c set ["knownEnemies", [_seen]];
    _c set ["threats", [createHashMapFromArray [["pos", _p], ["power", 4], ["newestSeen", time - _ago], ["count", 1], ["contacts", [_seen]]]]];
};
private _fnc_off = { params ["_a", "_b"]; abs (((_a - _b + 540) % 360) - 180) };
private _spots = (units _g) apply { [_x, _x getVariable ["AIC_garrisonSpot", []]] };
// (a gun in the middle, on the side away from the man who is sent when nobody is known)
private _more = objNull;
private _near = objNull;
private _nearDir = 0;
isNil {
    _c set ["knownEnemies", []];
    _c set ["threats", []];
    {
        _more = createVehicle ["O_HMG_01_high_F", _pos getPos [3, _x], [], 0, "CAN_COLLIDE"];
        _near = [_c, _obj, _more] call AIC_fnc_manGun;
        private _i = _spots findIf { (_x select 0) isEqualTo _near };
        if (_i >= 0) then {
            _nearDir = _pos getDir _near;
            { _near setVariable _x } forEach [["AIC_gunnerOf", nil], ["AIC_garrisonPos", nil], ["AIC_garrisonSpot", (_spots select _i) select 1]];
            [_near, "orderGetIn", false] call AIC_fnc_do;
            unassignVehicle _near;
            _more setVariable ["AIC_gunner", nil];
            if (((_spots select _i) select 1) isNotEqualTo [] && { ([_x, _nearDir] call _fnc_off) > 70 }) then { break };
        };
        _near = objNull;
        deleteVehicle _more;
    } forEach [0, 90, 180, 270];
};
if (isNull _near) then {
    [_id, "nobody at a post on the far side of a gun in the middle: who goes when an enemy is known is not checked"] call AIC_T_skip;
} else {
    private _went = objNull;
    private _wentDir = 0;
    private _hadPost = true;
    isNil {
        [_pos getPos [400, _nearDir], 10] call _fnc_known;
        _went = [_c, _obj, _more] call AIC_fnc_manGun;
        if (!isNull _went) then { _wentDir = _pos getDir _went };
        _hadPost = (_spots findIf { (_x select 0) isEqualTo _went && { (_x select 1) isNotEqualTo [] } }) >= 0;
    };
    [_id, !isNull _went && { _went isNotEqualTo _near } && { !_hadPost || { ([_wentDir, _nearDir] call _fnc_off) > 60 } }, format ["an enemy is known at %1: the nearest man, whose post faces him, stays, another goes (from %2)", round _nearDir, if (isNull _went) then { "nobody" } else { round _wentDir }]] call AIC_T_check;
    deleteVehicle _more;
};

// --- digging in ---------------------------------------------------------------------------------------------
// (the town is 100 m in radius) an enemy so far away, seen so many s ago; the squad was shot at, and saw somebody -> objects made
private _fnc_dig = {
    params ["_on", "_ago", ["_m", 300], ["_fight", 1e6], ["_saw", 1e6]];
    _rec set ["lastHit", time - _fight];
    _rec set ["lastEngaged", time - (_fight min _saw)];
    _set set ["takeOver", _on];
    [_pos getPos [_m, 90], _ago] call _fnc_known;
    _c set ["fortifyTime", -1e6];
    [_c] call AIC_fnc_fortifyCycle
};
private _made = [[false, 180], [true, 60], [true, 180, 300, 20], [true, 180], [true, 180, 300, 1e6, 20]] apply { _x call _fnc_dig };
[_id, (_made select 0) == 0, format ["off: an enemy seen 3 minutes ago keeps it from digging in (%1 objects)", _made select 0]] call AIC_T_check;
[_id, (_made select 1) == 0, format ["on: so does one seen a minute ago (%1 objects)", _made select 1]] call AIC_T_check;
[_id, (_made select 2) == 0, format ["on: so does a fight 20 s ago (%1 objects)", _made select 2]] call AIC_T_check;
[_id, (_made select 3) > 0, format ["on: one seen 3 minutes ago does not (%1 objects)", _made select 3]] call AIC_T_check;
[_id, (_made select 4) > 0, format ["on: nor does a squad that saw somebody far off 20 s ago and was not shot at (%1 objects)", _made select 4]] call AIC_T_check;
// (twelve things are all there is to put up here, and they stand now: from the beginning, but for the guns taken over)
{ if (!(_x in [_one, _two])) then { deleteVehicle _x } } forEach ((_obj get "fort") get "objects");
_obj deleteAt "fort";
sleep 1;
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
