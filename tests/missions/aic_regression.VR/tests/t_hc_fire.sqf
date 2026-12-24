// steadyMarch with a squad on a headless client (runner HC=1): the client's event handlers are the only
// ones that hear the shots, its squad the only one that knows the enemy
// 1. fire from 350 m: the squad marches on
// 2. a shot from 35 m, from a man nobody takes for an enemy (captive: no sighting helps): the march ends at once
// 3. a shot from close by just after a hit from far away is not swallowed
// needs: HC=1
#include "\z\aic\addons\main\script_component.hpp"

private _id = "HCFIRE";
if ((missionNamespace getVariable ["AIC_T_HC", 0]) < 1) exitWith { [_id, "no headless client in this run (HC=0)"] call AIC_T_skip; };
private _n = [] call AIC_T_waitHC;
[_id, _n >= 1, format ["%1 headless client(s) connected", _n]] call AIC_T_check;
if (_n < 1) exitWith {};

independent setFriend [west, 0];
west setFriend [independent, 0];
private _c = [west, [["orderDelay", 0], ["cacheDistance", 0], ["fortifyObjectives", false], ["useQRF", false], ["useTransport", false], ["woundedCare", false]]] call AIC_T_cmd;
private _from = [-1000, -2600] call AIC_T_at;
private _to = _from vectorAdd [0, 1400, 0];
private _obj = [_c, _to, "HC fire", 100, 3, "MARKER"] call AIC_fnc_addObjective;
_obj set ["owner", west];
private _g = [west, _from, 8] call AIC_T_squad;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c, _g, "DEFEND", _obj get "pos", _obj get "id", true] call AIC_fnc_issueOrder;
[_c] call AIC_fnc_hcBalance;
private _t = time;
waitUntil { sleep 0.5; (!local _g && { _g getVariable ["AIC_marching", false] }) || { time - _t > 40 } };
private _ready = !local _g && { _g getVariable ["AIC_marching", false] };
[_id, _ready, "the squad is on the client and on the march"] call AIC_T_check;
if (!_ready) exitWith {};
{ [_x, "allowDamage", false] call AIC_fnc_do; } forEach (units _g);
private _rec = (_c get "groupData") get (hashValue _g);
sleep 3;

// --- 1. from far away
private _e = createGroup [independent, true];
{ _e createUnit [_x, (getPosATL leader _g) vectorAdd [350, 120 + 6 * _forEachIndex, 0], [], 0, "NONE"]; } forEach ["I_Soldier_AR_F", "I_Soldier_AR_F", "I_Soldier_M_F"];
{ _x disableAI "PATH"; _x setDir 270; _x allowDamage false; _x addMagazines [(primaryWeaponMagazine _x) select 0, 6]; } forEach (units _e);
_e setCombatMode "RED";
private _t0 = time;
private _shotAt = -1;
private _ended = -1;
private _next = 0;
while { time - _t0 < 90 && { _shotAt < 0 || { time - _shotAt < 20 } } } do {
    sleep 0.5;
    if (_shotAt < 0 && { (_rec getOrDefault ["lastPassed", -1]) max (_rec getOrDefault ["lastHit", -1]) > _t0 }) then { _shotAt = time; };
    if (_ended < 0 && { !(_g getVariable ["AIC_marching", false]) }) then { _ended = time; };
    if (time >= _next) then {
        _next = time + 5;
        { _x reveal [leader _g, 4]; } forEach (units _e);
        [_c] call AIC_fnc_monitorOrders;
    };
};
[_id, _shotAt >= 0, format ["1. they are shot at from 350 m, first after %1 s", round (_shotAt - _t0)]] call AIC_T_check;
[_id, _shotAt >= 0 && { _ended < 0 }, format ["1. and march on (march ended after %1 s)", round (_ended - _t0)]] call AIC_T_check;
{ deleteVehicle _x; } forEach (units _e);

// --- 2. and 3. from close by
// (what the client hears: its own "FiredNear" on each man, told to the server with the distance)
AIC_T_heard = [];
publicVariable "AIC_T_heard";
[[_g], {
    params ["_grp"];
    {
        _x addEventHandler ["FiredNear", {
            params ["_u", "_firer", "_m"];
            if (time - (missionNamespace getVariable ["AIC_T_toldAt", -10]) < 0.2) exitWith {};
            AIC_T_toldAt = time;
            [[round _m, _firer isKindOf "CAManBase", side group _firer, _u checkAIFeature "AUTOCOMBAT", round (time - ((group _u) getVariable ["AIC_hcHitAt", -1e6])), (group _u) getVariable ["AIC_hc", []]], { AIC_T_heard pushBack _this }] remoteExec ["call", 2];
        }];
    } forEach (units _grp);
    // (without this row in the log an empty list says nothing)
    [["listening", { local _x } count (units _grp), "of", count (units _grp)], { AIC_T_heard pushBack _this }] remoteExec ["call", 2];
}] remoteExec ["call", groupOwner _g];
// (in the first run of this test four shots of a man with all his AI off ended no march, and nobody had looked whether he
// fired: how many go off that way, for the log)
private _fnc_count = { _this setVariable ["AIC_T_fired", 0]; _this addEventHandler ["Fired", { params ["_u"]; _u setVariable ["AIC_T_fired", (_u getVariable "AIC_T_fired") + 1] }] };
private _og = createGroup [independent, true];
private _oldMan = _og createUnit ["I_Soldier_F", (leader _g) getPos [35, (getDir leader _g) + 180], [], 0, "CAN_COLLIDE"];
_oldMan disableAI "ALL"; _oldMan setCaptive true; _oldMan allowDamage false;
_oldMan selectWeapon (primaryWeapon _oldMan);
_oldMan call _fnc_count;
sleep 1;
for "_i" from 1 to 4 do { _oldMan forceWeaponFire [primaryWeapon _oldMan, "Single"]; sleep 0.4 };
diag_log text format ["AIC_TEST|%1|INFO|a man with all his AI off: %2 of 4 shots go off; the client heard [m, a man, side, automatic combat mode, s since a hit, key and side] %3", _id, _oldMan getVariable "AIC_T_fired", AIC_T_heard];
deleteVehicle _oldMan;
// (the server's own handlers off, their effect is local: in the run of 23 December 17:13 the march of part 3 ended in the
// moment of the shot, before the client had told anything. Now it can end only through the client)
{ _x removeAllEventHandlers "FiredNear"; } forEach (units _g);
private _fnc_close = {
    params ["_what", "_before"];
    [_g, true] call AIC_fnc_setMarch;
    _g setVariable ["AIC_closeAt", nil];
    _g setVariable ["AIC_lossAt", nil];
    sleep 1;
    private _l = leader _g;
    private _eg = createGroup [independent, true];
    private _man = _eg createUnit ["I_Soldier_F", _l getPos [35, (getDir _l) + 180], [], 0, "CAN_COLLIDE"];
    _man setCaptive true;
    _man allowDamage false;
    { _man disableAI _x; } forEach ["PATH", "TARGET", "AUTOTARGET"];
    _man setDir (_l getDir _man);
    _man selectWeapon (primaryWeapon _man);
    _man call _fnc_count;
    AIC_T_heard = [];
    sleep 1;
    private _on = _g getVariable ["AIC_marching", false];
    call _before;
    private _t = time;
    private _next = 0;
    waitUntil {
        if (time >= _next) then { _next = time + 0.5; _man forceWeaponFire [currentMuzzle _man, "Single"]; };
        sleep 0.1;
        !(_g getVariable ["AIC_marching", false]) || { time - _t > 8 }
    };
    private _late = time - _t;
    diag_log text format ["AIC_TEST|%1|INFO|%2: %3 shots, the client heard %4; close by at %5 s on the server", _id, _what, _man getVariable "AIC_T_fired", AIC_T_heard, (_g getVariable ["AIC_closeAt", -1]) - _t];
    [_id, _on && { !(_g getVariable ["AIC_marching", false]) } && { _late < 6 } && { !local _g }, format ["%1: the march ends (on the march before: %2, %3 s after the first shot, %4 m off)",
        _what, _on, _late toFixed 1, round (_man distance leader _g)]] call AIC_T_check;
    // (what the client itself noted, s ago: near fire, any fire)
    AIC_T_hcNoted = nil;
    sleep 1;
    [[_g], {
        params ["_grp"];
        AIC_T_hcNoted = ["AIC_hcCloseAt", "AIC_hcHitAt"] apply { time - (_grp getVariable [_x, -1e6]) };
        publicVariableServer "AIC_T_hcNoted";
    }] remoteExec ["call", groupOwner _g];
    _t = time;
    waitUntil { sleep 0.1; !isNil "AIC_T_hcNoted" || { time - _t > 10 } };
    private _noted = if (isNil "AIC_T_hcNoted") then { [1e6, 1e6] } else { AIC_T_hcNoted };
    AIC_T_hcNoted = nil;
    diag_log text format ["AIC_TEST|%1|INFO|%2: 1 s later the client has heard %3", _id, _what, AIC_T_heard];
    [_id, (_noted select 0) < _late + 4, format ["%1: the client has noted the near shot itself (%2 s ago, any fire %3 s ago)", _what, (_noted select 0) toFixed 1, (_noted select 1) toFixed 1]] call AIC_T_check;
    deleteVehicle _man;
};
// (the client's throttle for all kinds of contact is AIC_EH_THROTTLE s)
sleep (AIC_EH_THROTTLE + 2);
["2. a shot from 35 m", {}] call _fnc_close;
sleep (AIC_EH_THROTTLE + 2);
["3. the same just after a hit from far away", {
    // (what the client's "Hit" handler notes)
    [[_g], { params ["_grp"]; _grp setVariable ["AIC_hcHitAt", time]; }] remoteExec ["call", groupOwner _g];
    sleep 1;
}] call _fnc_close;
