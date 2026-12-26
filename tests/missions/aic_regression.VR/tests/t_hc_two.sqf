// two headless clients (runner HC=2): how the squads are shared out, nobody goes to and fro, what a client gets
// that comes late, and what becomes of squads, orders and posted men when one client drops out (it is really kicked).
// (both are connected from the start; that one is late is only what AIC_fnc_hcBalance is told. What a client that
// really joins late has got of the variables is not shown)
// needs: HC=2
#include "\z\aic\addons\main\script_component.hpp"

private _id = "HCTWO";
if ((missionNamespace getVariable ["AIC_T_HC", 0]) < 2) exitWith { [_id, "needs two headless clients (HC=2)"] call AIC_T_skip; };
private _n = [] call AIC_T_waitHC;
[_id, _n >= 2, format ["%1 headless client(s) connected", _n]] call AIC_T_check;
if (_n < 2) exitWith {};
([] call AIC_fnc_hcOwners) params ["_a", "_b"];

private _c = [west, [["orderDelay", 0], ["cacheDistance", 0], ["manageDynSim", false], ["useTransport", false], ["dynamicSquads", false], ["fortifyObjectives", false], ["useQRF", false]]] call AIC_T_cmd;
private _place = [-2000, -1500] call AIC_T_at;
private _obj = [_c, _place, "HC two", 100, 3, "MARKER"] call AIC_fnc_addObjective;
_obj set ["owner", west];
// eight squads with a long way to go, four that hold the place
private _march = [];
for "_i" from 0 to 7 do { _march pushBack ([west, [-1000 + 80 * _i, -3000] call AIC_T_at, 8] call AIC_T_squad); };
private _hold = [];
for "_i" from 0 to 3 do { _hold pushBack ([west, _place getPos [40, 90 * _i], 6] call AIC_T_squad); };
private _all = _march + _hold;
private _men = count (flatten (_all apply { units _x }));
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _gd = _c get "groupData";
private _far = [-600, 4000] call AIC_T_at;
{ [_c, _x, "REINFORCE", _far, ""] call AIC_fnc_issueOrder; } forEach _march;
{ [_c, _x, "DEFEND", _obj get "pos", _obj get "id", true] call AIC_fnc_issueOrder; } forEach _hold;

private _fnc_count = { params ["_o"]; { groupOwner _x == _o } count _all };
private _fnc_round = {
    [_c] call AIC_fnc_registerGroups;
    [_c] call AIC_fnc_updateGroups;
    private _m = [_c] call AIC_fnc_hcBalance;
    [_c] call AIC_fnc_monitorOrders;
    _m
};
private _fnc_settled = {
    params ["_limit"];
    private _t = time;
    waitUntil { sleep 0.5; (_all findIf { _x getVariable ["AIC_resettle", false] }) < 0 || { time - _t > _limit } };
};

// --- 1. a client that joins late: the first one has everything by then. (hcOwners keeps its answer for one frame:
// in here the second one is not there yet)
private _early = 0;
isNil {
    AIC_ns set ["hcOwnersCache", [diag_frameNo, [_a]]];
    _early = [_c] call AIC_fnc_hcBalance;
};
[40] call _fnc_settled;
[_id, _early == 12 && { [_a] call _fnc_count == 12 }, format ["1. one client: it gets all 12 squads (%1 handed over, %2 there)", _early, [_a] call _fnc_count]] call AIC_T_check;
private _late = 0;
for "_i" from 1 to 3 do { _late = _late + (call _fnc_round); sleep 5; };
// (as it is in this version, not as one would wish it: nobody is taken from the first one)
diag_log text format ["AIC_TEST|%1|INFO|1. the second client is there now: %2 squads handed over in three rounds, first %3, second %4", _id, _late, [_a] call _fnc_count, [_b] call _fnc_count];
// new squads go to the empty one
private _new = [];
for "_i" from 0 to 3 do { _new pushBack ([west, [400 + 80 * _i, -3000] call AIC_T_at, 8] call AIC_T_squad); };
_men = _men + 32;
_all = _all + _new;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
{ [_c, _x, "REINFORCE", _far, ""] call AIC_fnc_issueOrder; } forEach _new;
call _fnc_round;
[40] call _fnc_settled;
[_id, ({ groupOwner _x == _b } count _new) == 4, format ["1. new squads go to the second one (%1 of 4)", { groupOwner _x == _b } count _new]] call AIC_T_check;

// --- 2. a squad called home goes out again once, and nobody goes to and fro
// (one of the new ones: called home it is taken off the march, and only a new order puts it on again)
private _home = _new select 0;
private _where = (_all - [_home]) apply { groupOwner _x };
[_gd get (hashValue _home), 10] call AIC_fnc_callHome;
private _t = time;
waitUntil { sleep 0.25; local _home || { time - _t > 25 } };
[_id, local _home, "2. a squad is called home"] call AIC_T_check;
private _again = 0;
for "_i" from 1 to 10 do { _again = _again + (call _fnc_round); sleep 5; };
[_id, _again == 1 && { !local _home } && { ((_all - [_home]) apply { groupOwner _x }) isEqualTo _where }, format ["2. it goes out again, once, and the others stay where they are (%1 handed over in ten rounds)", _again]] call AIC_T_check;

// --- 3. the first client, with most of the squads, drops out
_t = time;
waitUntil { sleep 2; [_c] call AIC_fnc_monitorOrders; (_hold findIf { ((_gd get (hashValue _x)) getOrDefault ["garrisonToken", -1]) < 0 }) < 0 || { time - _t > 60 } };
sleep 20;
// (one that found no way to his post has it noted too, some way off)
private _posted = (flatten (_hold apply { units _x })) select { private _h = _x getVariable ["AIC_garrisonHalt", []]; _h isNotEqualTo [] && { _x distance2D _h < 3 } };
private _spots = _posted apply { _x getVariable "AIC_garrisonHalt" };
private _orders = _all apply { private _r = _gd get (hashValue _x); [_r get "task", _r get "objective", _x getVariable ["AIC_orderToken", 0]] };
private _his = _all select { groupOwner _x == _a };
[_id, count _his == 12, format ["3. setup: it has %1 squads", count _his]] call AIC_T_check;
private _hc = (allPlayers select { owner _x == _a }) param [0, objNull];
private _name = name _hc;
private _uid = getPlayerUID _hc;
private _off = -1;
_t = time;
{
    if (_off < 0) then {
        private _said = "aic-local-only" serverCommand format ["#kick %1", _x];
        private _t1 = time;
        waitUntil { sleep 0.25; !(_a in ([] call AIC_fnc_hcOwners)) || { time - _t1 > 8 } };
        if !(_a in ([] call AIC_fnc_hcOwners)) then { _off = time - _t; };
        diag_log text format ["AIC_TEST|%1|INFO|3. #kick %2: %3, gone %4", _id, _x, _said, _off >= 0];
    };
} forEach [_uid, _name];
if (_off < 0 || { !(_b in ([] call AIC_fnc_hcOwners)) }) exitWith {
    [_id, format ["3. not the one client kicked and the other still there (clients now %1), what follows is not shown", [] call AIC_fnc_hcOwners]] call AIC_T_skip;
    AIC_T_HC = count ([] call AIC_fnc_hcOwners);
};
private _tGone = time;
waitUntil { sleep 0.25; (_his findIf { !local _x }) < 0 || { time - _tGone > 60 } };
[_id, (_his findIf { !local _x }) < 0, format ["3. its %1 squads are on the server %2 s after it left", count _his, round (time - _tGone)]] call AIC_T_check;
[_id, ({ alive _x } count (flatten (_all apply { units _x }))) == _men, format ["3. nobody is lost (%1 of %2 men)", { alive _x } count (flatten (_all apply { units _x })), _men]] call AIC_T_check;
private _moved = 0;
for "_i" from 1 to 4 do { _moved = _moved + (call _fnc_round); sleep 10; };
[40] call _fnc_settled;
[_id, _moved == count _his && { ({ groupOwner _x == _b } count _his) == count _his }, format ["3. the other client has them (%1 of %2, %3 handed over)", { groupOwner _x == _b } count _his, count _his, _moved]] call AIC_T_check;
private _now = _all apply { private _r = _gd getOrDefault [hashValue _x, createHashMap]; [_r getOrDefault ["task", ""], _r getOrDefault ["objective", ""], _x getVariable ["AIC_orderToken", 0]] };
private _other = 0;
private _twice = 0;
{
    private _was = _orders select _forEachIndex;
    if ((_x select [0, 2]) isNotEqualTo (_was select [0, 2])) then { _other = _other + 1; };
    if ((_x select 2) isNotEqualTo (_was select 2)) then { _twice = _twice + 1; };
} forEach _now;
[_id, _other == 0, format ["3. every squad still has its task and place (%1 have not)", _other]] call AIC_T_check;
diag_log text format ["AIC_TEST|%1|INFO|3. squads whose order was given again meanwhile: %2 of %3", _id, _twice, count _all];
private _left = _march apply { (leader _x) distance2D _far };
sleep 25;
private _stand = 0;
{ if ((_left select _forEachIndex) - ((leader _x) distance2D _far) < 15) then { _stand = _stand + 1; }; } forEach _march;
[_id, _stand == 0, format ["3. the squads on the march go on (%1 of 8 have come no nearer in 25 s)", _stand]] call AIC_T_check;
// (asked on the client: "AIC_marching" is only what the server has noted)
AIC_T_hcAuto = nil;
[[_march], {
    params ["_gs"];
    AIC_T_hcAuto = flatten (_gs apply { (units _x) apply { local _x && { !(_x checkAIFeature "AUTOCOMBAT") } } });
    publicVariableServer "AIC_T_hcAuto";
}] remoteExec ["call", _b];
_t = time;
waitUntil { sleep 0.5; !isNil "AIC_T_hcAuto" || { time - _t > 20 } };
private _auto = if (isNil "AIC_T_hcAuto") then { [] } else { AIC_T_hcAuto };
AIC_T_hcAuto = nil;
[_id, count _auto == 64 && { !(false in _auto) }, format ["3. and are on the march there (%1 of %2 men without automatic combat mode)", { _x } count _auto, count _auto]] call AIC_T_check;
private _away = 0;
{ if (_x distance2D (_spots select _forEachIndex) > 5) then { _away = _away + 1; }; } forEach _posted;
if (count _posted < 12) then { [_id, format ["3. only %1 men stood at a post before, not shown", count _posted]] call AIC_T_skip; } else {
    [_id, _away == 0, format ["3. the men at their posts are still there (%1 of %2 are not)", _away, count _posted]] call AIC_T_check;
};
// (does a client that was thrown out come back by itself?)
diag_log text format ["AIC_TEST|%1|INFO|clients at the end: %2 (first %3, second %4)", _id, [] call AIC_fnc_hcOwners, _a, _b];
// (the tests after this one wait for as many clients as there are)
AIC_T_HC = count ([] call AIC_fnc_hcOwners);
