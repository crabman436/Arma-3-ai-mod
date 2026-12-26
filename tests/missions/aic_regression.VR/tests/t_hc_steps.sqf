// steps 11 to 27 with a headless client (runner HC=1):
// 0. INFO only: which AI settings outlive a change of owner, in both directions
// 1. a garrison stays at its posts when it is handed over, also soon after a fight, and is held there
// 2. groups that come back from a client (setGroupOwner 2 stands in for one that drops out):
//    what the server has noted as switched off is switched off. Before that: an order given and a car
//    held while the group is on its way to the client
// 3. a man goes down on the client, can be put into a truck from the server, is treated, fights on
//    with his squad, and can go down again
// 4. a squad on the client gives up: one group of prisoners that stays where it is
// 5. the recovery vehicle still tows
// 6. a truck leaves without the last man of a squad on the client, as it does with one on the server: the squad
//    stays the client's and stays aboard, only that man comes over
// 7. INFO only: how many of those who sit in a vehicle get out when their group changes its owner
// needs: HC=1
#include "\z\aic\addons\main\script_component.hpp"

private _id = "HCSTEPS";
if ((missionNamespace getVariable ["AIC_T_HC", 0]) < 1) exitWith { [_id, "no headless client in this run (HC=0)"] call AIC_T_skip; };
private _n = [] call AIC_T_waitHC;
[_id, _n >= 1, format ["%1 headless client(s) connected", _n]] call AIC_T_check;
if (_n < 1) exitWith {};
private _hc = ([] call AIC_fnc_hcOwners) select 0;

private _c = [west, [
    ["orderDelay", 0], ["woundedCare", true], ["surrender", true], ["squadAmmo", true], ["jevEnabled", false],
    ["useAir", false], ["useTransport", false], ["useArtillery", false], ["fortifyObjectives", false], ["cacheDistance", 0]
]] call AIC_T_cmd;
private _gd = _c get "groupData";
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
private _fnc_info = { diag_log text ("AIC_TEST|HCSTEPS|INFO|" + format _this); };

// runs code where the group is and brings back what it returns ([] = no answer)
AIC_T_askNr = 0;
private _fnc_ask = {
    params ["_args", "_code", "_owner"];
    AIC_T_askNr = AIC_T_askNr + 1;
    private _nr = AIC_T_askNr;
    AIC_T_answer = nil;
    [[_nr, _args, _code], {
        params ["_nr", "_args", "_code"];
        AIC_T_answer = [_nr, _args call _code];
        publicVariableServer "AIC_T_answer";
    }] remoteExec ["call", _owner];
    private _t = time;
    private _has = { !isNil "AIC_T_answer" && { (AIC_T_answer select 0) isEqualTo _nr } };
    waitUntil { sleep 0.3; call _has || { time - _t > 20 } };
    if (call _has) then { AIC_T_answer select 1 } else { [] }
};
// waits until the groups are on the server (true) or on a client (false)
private _fnc_on = {
    params ["_groups", "_server"];
    private _t = time;
    waitUntil { sleep 0.5; (_groups findIf { (local _x) isNotEqualTo _server }) < 0 || { time - _t > 30 } };
    (_groups findIf { (local _x) isNotEqualTo _server }) < 0
};
// the part of a cycle that matters here, in its order
private _fnc_short = {
    [_c] call AIC_fnc_registerGroups;
    [_c] call AIC_fnc_updateGroups;
    [_c] call AIC_fnc_hcBalance;
};
private _fnc_remove = {
    {
        private _v = objectParent _x;
        if (!isNull _x) then { deleteVehicle _x; };
        if (!isNull _v) then { deleteVehicle _v; };
    } forEach _this;
};

// --- 0. what outlives a change of owner (nothing is checked, the lines answer the open question) ----
// (a squad of its own for each direction: on the way back the server must not have set the same before)
private _trips = [[2, _hc, 0, 0], [_hc, 2, 180, 300]] apply {
    _x params ["_from", "_to", "_dir", "_dx"];
    private _g = [west, [2500 + _dx, 2500] call AIC_T_at, 7] call AIC_T_squad;
    (["B_MRAP_01_hmg_F", [2560 + _dx, 2500] call AIC_T_at] call AIC_T_veh) params ["_v", "_vg"];
    { _x setVariable ["AIC_exclude", true]; } forEach [_g, _vg];
    [_from, _to, _dir, _g, _v, _vg]
};
sleep 2;
private _fnc_set = {
    params ["_men", "_car"];
    (_men select 1) disableAI "PATH";
    (_men select 2) disableAI "MOVE";
    (_men select 3) disableAI "AUTOCOMBAT";
    (_men select 4) setUnitPos "DOWN";
    (_men select 5) forceWalk true;
    (_men select 5) setCombatBehaviour "SAFE";
    doStop (_men select 6);
    _car forceSpeed 0;
    [true]
};
private _fnc_get = {
    params ["_men"];
    [
        ["PATH off", !((_men select 1) checkAIFeature "PATH")],
        ["MOVE off", !((_men select 2) checkAIFeature "MOVE")],
        ["AUTOCOMBAT off", !((_men select 3) checkAIFeature "AUTOCOMBAT")],
        ["setUnitPos DOWN", (unitPos (_men select 4)) == "DOWN"],
        ["forceWalk", isForcedWalk (_men select 5)],
        ["setCombatBehaviour SAFE", (combatBehaviour (_men select 5)) == "SAFE"]
    ]
};
{
    _x params ["_from", "_to", "_dir", "_g0", "_car0", "_carG0"];
    private _men0 = units _g0;
    if (_from != 2) then {
        { _x setGroupOwner _from; } forEach [_g0, _carG0];
        [[_g0, _carG0], false] call _fnc_on;
        sleep 3;
    };
    [[_men0, _car0], _fnc_set, _from] call _fnc_ask;
    sleep 2;
    private _was = [[_men0], _fnc_get, _from] call _fnc_ask;
    { _x setGroupOwner _to; } forEach [_g0, _carG0];
    private _there = [[_g0, _carG0], _to == 2] call _fnc_on;
    sleep 3;
    private _is = [[_men0], _fnc_get, _to] call _fnc_ask;
    // the leader and the car are told to drive on: who has forgotten that he should stay?
    private _spots = (_men0 + [_car0]) apply { getPosATL _x };
    [leader _g0, "doMove", (getPosATL leader _g0) getPos [120, _dir]] call AIC_fnc_do;
    [driver _car0, "doMove", (getPosATL _car0) getPos [150, _dir]] call AIC_fnc_do;
    sleep 40;
    private _went = [];
    { _went pushBack (round (_x distance2D (_spots select _forEachIndex))); } forEach (_men0 + [_car0]);
    [
        "owner %1 -> %2 (arrived %3): before %4; after %5; metres gone in 40 s: leader %6, PATH off %7, MOVE off %8, doStop %9, car with forceSpeed 0 %10",
        _from, _to, _there, _was, _is, _went select 0, _went select 1, _went select 2, _went select 6, _went select 7
    ] call _fnc_info;
    (_men0 + units _carG0) call _fnc_remove;
} forEach _trips;

// --- 1. the garrison and its hand-over -----------------------------------------------------------------
private _fnc_garrison = {
    params ["_at", "_name"];
    private _pos = _at call AIC_T_at;
    private _obj = [_c, _pos, _name, 120, 1, "MARKER"] call AIC_fnc_addObjective;
    _obj set ["owner", west];
    private _g = [west, _pos getPos [60, 180], 6] call AIC_T_squad;
    [_c] call AIC_fnc_registerGroups;
    [_c, _g, "DEFEND", _pos, _obj get "id", true] call AIC_fnc_issueOrder;
    _g
};
private _gA = [[0, -600], "HcCalm"] call _fnc_garrison;
private _gB = [[0, -1400], "HcFight"] call _fnc_garrison;
private _rA = _gA call _fnc_rec;
private _rB = _gB call _fnc_rec;
private _fnc_heldMen = { (units _this) select { alive _x && { _x getVariable ["AIC_pathOff", false] } } };
private _t = time;
waitUntil {
    { _x set ["lastEngaged", time - 1000]; } forEach [_rA, _rB];
    [_c] call AIC_fnc_monitorOrders;
    sleep 3;
    ((_gA call _fnc_heldMen) isNotEqualTo [] && { (_gB call _fnc_heldMen) isNotEqualTo [] }
        && { (_rA getOrDefault ["garrisonDone", false]) isEqualTo true } && { (_rB getOrDefault ["garrisonDone", false]) isEqualTo true })
        || { time - _t > 240 }
};
private _fnc_posts = {
    private _l = leader _this;
    ((units _this) select { alive _x && { _x isNotEqualTo _l } && { (_x getVariable ["AIC_garrisonSpot", []]) isNotEqualTo [] } }) apply { [_x, _x getVariable "AIC_garrisonSpot"] }
};
private _pA = _gA call _fnc_posts;
private _pB = _gB call _fnc_posts;
private _fnc_off = { _this apply { _x params ["_m", "_p"]; round ((ASLToAGL getPosASL _m) distance _p) } };
// INFO: where everybody is and why, for whoever has to find out what went wrong
private _fnc_trace = {
    params ["_when"];
    {
        _x params ["_g", "_r", "_posts", "_name"];
        private _l = leader _g;
        [
            "%1 %2: local %3, done %4, leader %5 m from the middle at waypoint %6 (%7), men [m off, sent, retried, km/h, noted as held]: %8",
            _when, _name, local _g, _r getOrDefault ["garrisonDone", false], round (_l distance2D (_r get "taskPos")),
            currentWaypoint _g, waypointType [_g, currentWaypoint _g],
            _posts apply {
                _x params ["_m", "_p"];
                [round ((ASLToAGL getPosASL _m) distance _p), (_m getVariable ["AIC_garrisonPos", []]) isNotEqualTo [],
                    _m getVariable ["AIC_garrisonRetry", false], round speed _m, _m getVariable ["AIC_pathOff", false]]
            }
        ] call _fnc_info;
    } forEach [[_gA, _rA, _pA, "calm"], [_gB, _rB, _pB, "fight"]];
};
private _ready = count _pA >= 3 && { count _pB >= 3 };
[_id, _ready, format ["setup: two garrisons at their posts (%1 and %2 men, after %3 s)", count _pA, count _pB, round (time - _t)]] call AIC_T_check;
if (_ready) then {
    // one calm for long, the other with a fight a minute ago (AIC_fnc_hcBalance waits 30 s, AIC_PATH_CALM is 120)
    _rA set ["lastEngaged", time - 1000];
    _rB set ["lastEngaged", time - 60];
    call _fnc_short;
    sleep 2; // (in the cycle some seconds lie between the two)
    [_c] call AIC_fnc_monitorOrders;
    ["1. in the cycle of the hand-over"] call _fnc_trace;
    private _there = [[_gA, _gB], false] call _fnc_on;
    [_id, _there, "setup: both are on the client"] call AIC_T_check;
    for "_i" from 1 to 9 do {
        sleep 10;
        _rA set ["lastEngaged", time - 1000];
        [format ["1. after %1 s", 10 * _i]] call _fnc_trace;
        call _fnc_short;
        [_c] call AIC_fnc_monitorOrders;
    };
    {
        _x params ["_g", "_posts", "_what"];
        private _off = _posts call _fnc_off;
        [_id, (_off findIf { _x > 4 }) < 0, format ["1. handed over %1: its men are at their posts 90 s later (metres off: %2)", _what, _off]] call AIC_T_check;
        private _marked = _g call _fnc_heldMen;
        private _real = [[_marked], { params ["_m"]; _m apply { [local _x, _x checkAIFeature "PATH", unitPos _x] } }, groupOwner _g] call _fnc_ask;
        [_id, count _marked == count _posts && { count _real == count _marked } && { (_real findIf { (_x select 1) isEqualTo true }) < 0 },
            format ["1. and all %1 are held there again ([local, PATH, stance] of the %2 noted as held: %3)", count _posts, count _marked, _real]] call AIC_T_check;
    } forEach [[_gA, _pA, "while calm"], [_gB, _pB, "a minute after a fight"]];
};

// --- 2. back from the client ------------------------------------------------------------------------------
private _gM = [west, [1500, -2500] call AIC_T_at, 6] call AIC_T_squad;
private _gN = [west, [1800, -2500] call AIC_T_at, 6] call AIC_T_squad;
(["B_MRAP_01_hmg_F", [600, -600] call AIC_T_at] call AIC_T_veh) params ["_car", "_gH"];
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c, _gM, "REINFORCE", [1500, 2500] call AIC_T_at, ""] call AIC_fnc_issueOrder;
call _fnc_short;
// on their way there (they still count as the server's): what is ordered now is lost with the change of owner
private _onWay = local _gN && { local _gH };
[_c, _gN, "REINFORCE", [1800, 2500] call AIC_T_at, ""] call AIC_fnc_issueOrder;
[_car, _gH] call AIC_fnc_holdVehicle;
private _early = _car getVariable ["AIC_vehHeld", false];
private _all = [_gA, _gB, _gM, _gH, _gN];
private _there = [_all, false] call _fnc_on;
call _fnc_short; // (back on the march)
[_car, _gH] call AIC_fnc_holdVehicle;
sleep 5;
[_id, _there && { _gM getVariable ["AIC_marching", false] } && { _car getVariable ["AIC_vehHeld", false] }, "setup: two garrisons, a squad on the march and a held car are on the client"] call AIC_T_check;
private _march = [_gM, _gN] apply { [[units _x], { params ["_m"]; _m apply { [local _x, _x checkAIFeature "AUTOCOMBAT"] } }, groupOwner _x] call _fnc_ask };
[_id, (_march findIf { _x isEqualTo [] || { (_x findIf { _x isNotEqualTo [true, false] }) >= 0 } }) < 0,
    format ["2. on the march on the client, the one handed over marching and the one ordered on its way there (%1): [local, AUTOCOMBAT] %2", _onWay, _march]] call AIC_T_check;
[_id, !_early || { !_onWay }, format ["2. a car on its way to the client (%1) is not noted as held (%2)", _onWay, _early]] call AIC_T_check;
if (_there) then {
    ["2. on the client"] call _fnc_trace;
    (_c get "settings") set ["useHeadlessClients", false]; // (as with no client left)
    { _x setGroupOwner 2; } forEach _all;
    private _home = [_all, true] call _fnc_on;
    [_id, _home, "setup: they are back on the server"] call AIC_T_check;
    for "_i" from 1 to 5 do {
        { _x set ["lastEngaged", time - 1000]; } forEach [_rA, _rB];
        [format ["2. back, round %1", _i]] call _fnc_trace;
        call _fnc_short;
        [_c] call AIC_fnc_monitorOrders;
        sleep 10;
    };
    ["2. at the end"] call _fnc_trace;
    private _held = (_gA call _fnc_heldMen) + (_gB call _fnc_heldMen);
    [_id, count _held == count (_pA + _pB) && { (_held findIf { _x checkAIFeature "PATH" }) < 0 },
        format ["2. %1 of %2 garrison men are noted as held, of these %3 are", count _held, count (_pA + _pB), { !(_x checkAIFeature "PATH") } count _held]] call AIC_T_check;
    private _off = (_pA + _pB) call _fnc_off;
    [_id, (_off findIf { _x > 4 }) < 0, format ["2. the garrisons are at their posts (metres off: %1)", _off]] call AIC_T_check;
    {
        private _auto = (units _x) select { alive _x && { _x checkAIFeature "AUTOCOMBAT" } };
        [_id, !(_x getVariable ["AIC_marching", false]) || { _auto isEqualTo [] },
            format ["2. on the march (%1): automatic combat mode is off (on for %2 of %3 men)", _x getVariable ["AIC_marching", false], count _auto, count units _x]] call AIC_T_check;
        [_x, false] call AIC_fnc_setMarch;
        [_id, ((units _x) findIf { alive _x && { !(_x checkAIFeature "AUTOCOMBAT") } }) < 0, "2. and on again after the march"] call AIC_T_check;
    } forEach [_gM, _gN];
    private _d = driver _car;
    private _p = getPosATL _car;
    private _heldCar = _car getVariable ["AIC_vehHeld", false];
    private _driveOff = _d getVariable ["AIC_driveOff", false];
    private _moveOn = _d checkAIFeature "MOVE";
    _d doMove (_p getPos [150, 0]);
    sleep 20;
    [_id, (!_driveOff || { !_moveOn }) && { !_heldCar || { (_car distance2D _p) < 5 } },
        format ["2. the car noted as held (%1, driver %2) stands: driver's MOVE on %3, %4 m gone when told to drive", _heldCar, _driveOff, _moveOn, round (_car distance2D _p)]] call AIC_T_check;
    (_c get "settings") set ["useHeadlessClients", true];
};
((units _gA) + (units _gB) + (units _gM) + (units _gN) + (units _gH)) call _fnc_remove;

// --- 3. wounded on the client --------------------------------------------------------------------------------
private _w = [west, [900, 0] call AIC_T_at, 6] call AIC_T_squad;
sleep 1;
call _fnc_short;
_there = [[_w], false] call _fnc_on;
[_id, _there, "setup: a squad on the client"] call AIC_T_check;
if (_there) then {
    private _u = (units _w) select 3;
    private _fnc_hit = {
        params ["_man"];
        // what the engine asks there when he is hit, with the decision made beforehand
        private _r = [[_man], {
            params ["_u"];
            _u setVariable ["AIC_fate", [time, true]];
            private _down = _u getVariable ["AIC_down", -1];
            private _r = [_u, "head", 1.5, objNull, "", -1, objNull, "", true, 0] call AIC_fnc_manHit;
            [local _u, _down, if (isNil "_r") then { "engine" } else { _r }]
        }, owner _man] call _fnc_ask;
        private _t = time;
        waitUntil { sleep 0.5; !(_man in units _w) || { time - _t > 20 } };
        sleep 4;
        _r
    };
    private _r = [_u] call _fnc_hit;
    private _cas = _c getOrDefault ["casualties", grpNull];
    [_id, alive _u && { (group _u) isEqualTo _cas } && { lifeState _u == "INCAPACITATED" } && { captive _u },
        format ["3. hit on the client (%1) he is down and among the wounded (%2, captive %3, his group is that of the wounded %4)", _r, lifeState _u, captive _u, (group _u) isEqualTo _cas]] call AIC_T_check;
    // (he stays the client's: joining the wounded takes their group there. AIC_fnc_woundedCycle reaches him all the same)
    private _truck = createVehicle ["B_Truck_01_covered_F", (getPosATL _u) getPos [12, 90], [], 0, "NONE"];
    sleep 1;
    [_u, "moveInCargo", _truck] call AIC_fnc_do;
    private _t = time;
    waitUntil { sleep 0.5; (objectParent _u) isEqualTo _truck || { time - _t > 15 } };
    private _in = (objectParent _u) isEqualTo _truck;
    sleep 2;
    [_u, "moveOut"] call AIC_fnc_do;
    _t = time;
    waitUntil { sleep 0.5; isNull objectParent _u || { time - _t > 15 } };
    sleep 2;
    [_id, _in && { isNull objectParent _u } && { alive _u } && { lifeState _u == "INCAPACITATED" } && { captive _u },
        format ["3. the server puts him into a truck and out again (owner %1, group owner %2): in %3, out %4, then %5, captive %6", owner _u, groupOwner (group _u), _in, isNull objectParent _u, lifeState _u, captive _u]] call AIC_T_check;
    deleteVehicle _truck;
    private _list = _c getOrDefault ["wounded", []];
    private _i = _list findIf { (_x get "unit") isEqualTo _u };
    [_id, _i >= 0 && { [_c, _list select (_i max 0), 0.2] call AIC_fnc_manUp }, "3. setup: he is treated and sent back to his squad"] call AIC_T_check;
    sleep 15;
    private _state = [[_u], { params ["_u"]; [local _u, lifeState _u, captive _u, animationState _u, _u getVariable ["AIC_down", -1]] }, owner _u] call _fnc_ask;
    // (every machine moves its own picture of him)
    private _seen = animationState _u;
    [_id, toLowerANSI _seen isNotEqualTo "deadstate", format ["3. the server does not see him lie there either (%1)", _seen]] call AIC_T_check;
    private _p = getPosATL _u;
    [_u, "doMove", _p getPos [60, 0]] call AIC_fnc_do;
    _t = time;
    waitUntil { sleep 1; (_u distance2D _p) > 25 || { time - _t > 60 } };
    [_id, _u in units _w && { count _state == 5 } && { (_state select 1) != "INCAPACITATED" } && { !(_state select 2) } && { (_u distance2D _p) > 25 },
        format ["3. he is on his feet with his squad: [local, state, captive, animation, down] there %1, %2 m gone in %3 s", _state, round (_u distance2D _p), round (time - _t)]] call AIC_T_check;
    _r = [_u] call _fnc_hit;
    [_id, alive _u && { !(_u in units _w) }, format ["3. he can go down a second time ([local, down before, answer] %1)", _r]] call AIC_T_check;
    [_u] call _fnc_remove;
};
(units _w) call _fnc_remove;

// --- 4. surrender on the client ---------------------------------------------------------------------------------
private _sAt = [600, 1500] call AIC_T_at;
private _s = [west, _sAt, 5] call AIC_T_squad;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _men = units _s;
[_s] call AIC_fnc_squadAmmo; // (what they carry now is their full load)
{ private _u = _x; { _u removeMagazine _x; } forEach (magazines _u); _u setAmmo [primaryWeapon _u, 0]; } forEach _men;
private _rS = _s call _fnc_rec;
_rS set ["brokenUntil", time + 900];
[_c] call AIC_fnc_hcBalance;
_there = [[_s], false] call _fnc_on;
[_id, _there, "setup: a broken squad without ammunition is on the client"] call AIC_T_check;
if (_there) then {
    private _gave = 0;
    _t = time;
    waitUntil {
        _c set ["knownEnemies", [0, 120, 240] apply { createHashMapFromArray [["pos", _sAt getPos [150, _x]], ["power", 10], ["lastSeen", time], ["type", "INF"], ["side", east]] }];
        [_c] call AIC_fnc_registerGroups;
        [_c] call AIC_fnc_hcBalance;
        if ("giveUpSince" in _rS) then { _rS set ["giveUpSince", time - AIC_SURRENDER_TIME - 1]; };
        _gave = [_c] call AIC_fnc_surrenderCycle;
        if (_gave == 0) then { sleep 5; };
        _gave > 0 || { time - _t > 90 }
    };
    _c set ["knownEnemies", []];
    sleep 10;
    private _groups = [];
    { _groups pushBackUnique (group _x); } forEach _men;
    [_id, _gave == 1 && { count _groups == 1 } && { (_groups select 0) getVariable ["AIC_exclude", false] } && { (_men findIf { !alive _x || { !captive _x } || { (weapons _x) isNotEqualTo [] } }) < 0 },
        format ["4. it gives up: %1 group(s) of prisoners, %2 captive, %3 without weapons, owners %4", count _groups, { captive _x } count _men, { (weapons _x) isEqualTo [] } count _men, _men apply { owner _x }]] call AIC_T_check;
    private _spots = _men apply { getPosATL _x };
    sleep 30;
    private _went = [];
    { _went pushBack (round (_x distance2D (_spots select _forEachIndex))); } forEach _men;
    private _moveOn = [];
    { _moveOn append ([[_x], { params ["_u"]; [_u checkAIFeature "MOVE"] }, owner _x] call _fnc_ask); } forEach _men;
    [_id, (_men findIf { !("ssur" in toLowerANSI (animationState _x)) }) < 0 && { (_went findIf { _x > 2 }) < 0 },
        format ["4. they stay there with their hands up (metres gone %1, MOVE on %2, %3)", _went, _moveOn, _men apply { animationState _x }]] call AIC_T_check;
    [_c] call AIC_fnc_registerGroups;
    [_id, ((_c get "groups") arrayIntersect _groups) isEqualTo [], "4. and nobody commands them"] call AIC_T_check;
};
_men call _fnc_remove;

// --- 5. the recovery vehicle -----------------------------------------------------------------------------------------
private _hq = [_c, AIC_BASE_ID] call AIC_fnc_getObjective;
private _hqPos = _hq get "pos";
private _far = _hqPos getPos [900, _hqPos getDir ([0, 0] call AIC_T_at)];
(["B_APC_Tracked_01_CRV_F", _hqPos vectorAdd [60, 60, 0]] call AIC_T_veh) params ["_tower", "_gT"];
(["B_MBT_01_cannon_F", _far] call AIC_T_veh) params ["_tank", "_gTank"];
sleep 2;
{ _c set [_x, []]; } forEach ["knownEnemies", "threats"];
_c set ["threatGridTime", -1];
_c set ["threatRev", (_c getOrDefault ["threatRev", 0]) + 1];
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c] call AIC_fnc_towCycle; // (the tank is known as ours)
{ private _h = toLowerANSI _x; if ("track" in _h) then { _tank setHitPointDamage [_x, 1]; }; } forEach ((getAllHitPointsDamage _tank) param [0, []]);
_tank setHitPointDamage ["HitEngine", 0.95];
{ deleteVehicle _x; } forEach (units _gTank);
sleep 1;
{ if ((_y select 0) isEqualTo _tank) then { _y set [1, time - 200]; }; } forEach (_c getOrDefault ["motorPool", createHashMap]);
[_id, !canMove _tank && { alive _tank } && { (_tank distance2D _hqPos) > 1.2 * (_hq getOrDefault ["radius", 300]) }, "setup: a tank without a crew is disabled out in the field"] call AIC_T_check;
_t = time;
private _job = createHashMap;
private _away = false;
waitUntil {
    call _fnc_short;
    sleep 5;
    if (!local _gT) then { _away = true; };
    [_c] call AIC_fnc_towCycle;
    _job = (_gT call _fnc_rec) getOrDefault ["tow", createHashMap];
    count _job > 0 || { time - _t > 90 }
};
[_id, (_job getOrDefault ["veh", objNull]) isEqualTo _tank, format ["5. the recovery vehicle goes for it after %1 s (it was handed to the client: %2)", round (time - _t), _away]] call AIC_T_check;
{ if (!isNull _x) then { { deleteVehicle _x; } forEach (crew _x); deleteVehicle _x; }; } forEach [_tower, _tank];

// --- 6. one man of eight is not aboard -------------------------------------------------------------------------------
private _posF = [-2500, -1900] call AIC_T_at;
(["B_Truck_01_transport_F", _posF] call AIC_T_veh) params ["_vF", "_tgF"];
_tgF setVariable ["AIC_noHC", true]; // (its driver stays on the server, as a transport's does)
private _f = [west, _posF getPos [15, 90], 8] call AIC_T_squad;
sleep 1;
call _fnc_short;
_there = [[_f], false] call _fnc_on;
private _rF = _f call _fnc_rec;
private _destF = [-2500, 1900] call AIC_T_at;
private _ok = _there && { [_c, _tgF, _f, _destF, "DEFEND", _destF, ""] call AIC_fnc_orderTransport };
[_id, _ok, "setup: a truck is to fetch a squad on the client"] call AIC_T_check;
if (_ok) then {
    private _men = units _f;
    private _late = _men select 7;
    [_late, "disableAI", "MOVE"] call AIC_fnc_do;
    { [_x, "assignAsCargo", _vF] call AIC_fnc_do; [_x, "moveInCargo", _vF] call AIC_fnc_do; } forEach (_men - [_late]);
    _t = time;
    waitUntil { sleep 0.2; ({ (objectParent _x) isEqualTo _vF } count _men) == 7 || { time - _t > 20 } };
    private _in = { (objectParent _x) isEqualTo _vF } count _men;
    { _rF set _x; } forEach [["getInFallback", true], ["getInFallbackTime", time - 90]];
    [_c] call AIC_fnc_transportCycle;
    _t = time;
    waitUntil { sleep 0.5; group _late isNotEqualTo _f && { count ((group _late) call _fnc_rec) > 0 } || { time - _t > 25 } };
    private _took = round (time - _t);
    private _gL = group _late;
    private _rL = _gL call _fnc_rec;
    [_id, _gL isNotEqualTo _f && { local _late } && { (_rL getOrDefault ["task", ""]) isEqualTo "DEFEND" } && { (_rL getOrDefault ["teamId", 0]) > 0 } && { (_rL get "teamId") isEqualTo (_rF getOrDefault ["teamId", -1]) },
        format ["6. he is a team of his own on the server after %1 s (local %2, task %3, team %4 of %5)", _took, local _late, _rL getOrDefault ["task", ""], _rL getOrDefault ["teamId", 0], _rF getOrDefault ["teamId", -1]]] call AIC_T_check;
    call _fnc_short;
    [_c] call AIC_fnc_transportCycle;
    private _was = getPosATL _vF;
    sleep 20;
    private _still = { (objectParent _x) isEqualTo _vF } count units _f;
    [_id, _in == 7 && { !local _f } && { count units _f == 7 } && { _still == 7 } && { (_rF getOrDefault ["task", ""]) isEqualTo "TRANSPORTED" },
        format ["6. the ride goes on without him: %1 were aboard, the squad is on the client %2, %3 in it, %4 of them aboard 20 s later, task %5", _in, !local _f, count units _f, _still, _rF getOrDefault ["task", ""]]] call AIC_T_check;
    [_id, (_vF distance2D _was) > 20, format ["6. and the truck is off (%1 m in 20 s)", round (_vF distance2D _was)]] call AIC_T_check;
};

// --- 7. who gets out when his group changes its owner (nothing is checked) ---------------------------------------------
// (each set: what, vehicle, men who sit in it, group that changes, are they told to stay there when it has arrived?)
private _sets = [
    [0, "a squad in somebody else's truck", false, false], [60, "the same, seats given again", false, true],
    [120, "the riders of an APC of their own", true, false], [180, "the same, seats given again", true, true]
] apply {
    _x params ["_dx", "_what", "_own", "_again"];
    private _pos = [3000 + _dx, 3200] call AIC_T_at;
    ([["B_Truck_01_transport_F", "B_APC_Wheeled_01_cannon_F"] select _own, _pos] call AIC_T_veh) params ["_v", "_vg"];
    private _sq = [west, _pos getPos [12, 90], 6] call AIC_T_squad;
    { _x setVariable ["AIC_exclude", true]; } forEach [_vg, _sq];
    private _riders = units _sq;
    { _x assignAsCargo _v; _x moveInCargo _v; } forEach _riders;
    if (_own) then { _riders joinSilent _vg; };
    [_what, _v, _riders, [_sq, _vg] select _own, _again]
};
sleep 4;
{
    _x params ["_from", "_to"];
    { (_x select 3) setGroupOwner _to; } forEach _sets;
    private _all = [_sets apply { _x select 3 }, _to == 2] call _fnc_on;
    private _on = _sets apply { private _v = _x select 1; { (objectParent _x) isEqualTo _v } count (_x select 2) };
    {
        _x params ["", "_v", "_riders", "", "_again"];
        if (_again) then {
            private _in = _riders select { (objectParent _x) isEqualTo _v };
            { [_x, "assignAsCargo", _v] call AIC_fnc_do; } forEach _in;
            [_in, "orderGetIn", true] call AIC_fnc_do;
        };
    } forEach _sets;
    sleep 15;
    {
        _x params ["_what", "_v", "_riders", "", ""];
        ["7. owner %1 -> %2 (arrived %3), %4: %5 of %6 aboard when it arrived, %7 after 15 s", _from, _to, _all, _what,
            _on select _forEachIndex, count _riders, { (objectParent _x) isEqualTo _v } count _riders] call _fnc_info;
        { if (isNull objectParent _x) then { [_x, "moveInCargo", _v] call AIC_fnc_do; }; } forEach _riders;
    } forEach _sets;
    sleep 4;
} forEach [[2, _hc], [_hc, 2]];

AIC_T_answer = nil;
AIC_T_askNr = nil;
