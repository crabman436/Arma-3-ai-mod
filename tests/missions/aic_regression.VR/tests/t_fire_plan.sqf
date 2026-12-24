// the fire plan (setting "firePlan": AIC_fnc_supportCycle, AIC_fnc_firePlan, AIC_fnc_fireLifted): all
// batteries before an assault, no fire on the place once it goes in, a turn per battery, planned
// targets in front of our places, a cap on the rounds; then an assault with real shells
#include "\z\aic\addons\main\script_component.hpp"

private _id = "FIREPLAN";
private _guns = [];
{ _guns pushBack (["B_Mortar_01_F", [_x, -1000] call AIC_T_at] call AIC_T_veh); } forEach [-300, -100, 100, 300];
private _c = [west, [
    ["firePlan", true], ["useArtillery", true], ["useAir", false], ["useTransport", false], ["useSmoke", false], ["useIllumination", false],
    ["useHeadlessClients", false], ["jevEnabled", false], ["useMorale", false], ["orderDelay", 0], ["artyCooldown", 120]
]] call AIC_T_cmd;
private _set = _c get "settings";
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _gd = _c get "groupData";
private _batteries = _guns apply { _x select 1 };
[_id, (_batteries findIf { ((_gd getOrDefault [hashValue _x, createHashMap]) getOrDefault ["type", ""]) isNotEqualTo "ARTY" }) < 0, "setup: four mortars are four batteries"] call AIC_T_check;

// what the guns are told to fire: [gun, target, rounds]; they do not really fire
AIC_T_fired = [];
private _cmds = AIC_ns get "cmds";
private _fireOrig = _cmds get "doArtilleryFire";
_cmds set ["doArtilleryFire", { params ["_gun", "_order"]; AIC_T_fired pushBack [_gun, _order select 0, _order select 2] }];
private _fnc_reset = {
    // (false: the batteries have had their turn just now)
    params [["_turn", true]];
    { (_x select 0) setVariable ["AIC_gunBusy", -1] } forEach _guns;
    if (_turn) then { { (_gd get hashValue _x) deleteAt "lastHE" } forEach _batteries; _c deleteAt "heLog"; };
    AIC_T_fired = [];
};
private _fnc_near = { params ["_p", "_r"]; AIC_T_fired select { ((_x select 1) distance2D _p) <= _r } };
private _fnc_rounds = { private _n = 0; { _n = _n + (_x select 2) } forEach _this; _n };
private _fnc_cluster = {
    params ["_pos", "_power", ["_err", 5]];
    createHashMapFromArray [["pos", _pos], ["power", _power], ["count", 4], ["radius", 20], ["contacts", [
        createHashMapFromArray [["pos", _pos], ["type", "INF"], ["power", _power], ["lastSeen", time], ["err", _err], ["known", []], ["group", grpNull]]
    ]]]
};
private _fnc_obj = {
    params ["_name", "_at", "_owner"];
    private _o = [_c, _at call AIC_T_at, _name, 200, 1, "MARKER"] call AIC_fnc_addObjective;
    _o set ["owner", _owner];
    _o
};
private _townObj = ["FpTown", [0, 1000], east] call _fnc_obj;
private _town = _townObj get "pos";
private _tid = _townObj get "id";
private _a = createHashMapFromArray [["id", _tid], ["pos", _town], ["state", "STAGE"], ["time", time], ["dir", 180], ["contactTime", -1], ["roles", createHashMap]];
_c set ["assaults", createHashMapFromArray [[_tid, _a]]];
_c set ["threats", []];

// --- before the assault ----------------------------------------------------------------------------
_set set ["firePlan", false];
_c set ["prepTarget", [_town, time]];
call _fnc_reset;
[_c] call AIC_fnc_supportCycle;
private _old = count AIC_T_fired;
_c set ["lastArtyTime", -1e6];
_c deleteAt "prepFired";
_set set ["firePlan", true];
call _fnc_reset;
[_c] call AIC_fnc_supportCycle;
private _prep = [_town, 150] call _fnc_near;
private _who = _prep apply { _x select 0 };
[_id, _old == 1 && { count (_who arrayIntersect _who) == 4 } && { count AIC_T_fired == 4 }, format ["before an assault %1 of 4 batteries fire on the place, without the plan %2", count (_who arrayIntersect _who), _old]] call AIC_T_check;
[_id, (_prep call _fnc_rounds) == 4 * AIC_PREP_FIRE_ROUNDS && { "prepShot" in _a } && { count (_c getOrDefault ["prepFired", []]) == 3 }, format ["%1 rounds, and the assault knows", _prep call _fnc_rounds]] call AIC_T_check;

// --- it goes in --------------------------------------------------------------------------------------
_a set ["state", "GO"];
_a set ["goTime", time + 0.01];
sleep 0.1;
_c set ["threats", [[_town getPos [60, 90], 12] call _fnc_cluster]];
call _fnc_reset;
[_c] call AIC_fnc_supportCycle;
private _on = count ([_town, 200] call _fnc_near);
private _behind = AIC_T_fired select { ((_x select 1) select 1) > ((_town select 1) + 200) };
[_id, _on == 0 && { count _behind == 1 }, format ["once it goes in %1 missions on the place, %2 behind it (%3 m from its centre)", _on, count _behind, if (_behind isEqualTo []) then { -1 } else { round (((_behind select 0) select 1) distance2D _town) }]] call AIC_T_check;
call _fnc_reset;
[_c] call AIC_fnc_supportCycle;
[_id, AIC_T_fired isEqualTo [], format ["and that once (%1)", count AIC_T_fired]] call AIC_T_check;
_c set ["prepTarget", [_town, time]];
call _fnc_reset;
[_c] call AIC_fnc_supportCycle;
_on = count ([_town, 200] call _fnc_near);
[_id, _on >= 1, format ["a stalled assault asks for fire again: %1 missions on the place", _on]] call AIC_T_check;
// an assault without preparation: until its first squad is near
_c deleteAt "prepTarget";
_a deleteAt "prepShot";
call _fnc_reset;
[_c] call AIC_fnc_supportCycle;
private _before = count ([_town, 200] call _fnc_near);
_a set ["contactTime", time];
call _fnc_reset;
[_c] call AIC_fnc_supportCycle;
[_id, _before == 1 && { AIC_T_fired isEqualTo [] }, format ["without preparation the guns fire until the first squad is near (%1, then %2)", _before, count AIC_T_fired]] call AIC_T_check;
_c set ["assaults", createHashMap];

// --- a turn per battery --------------------------------------------------------------------------------
private _weak = [-1200, 800] call AIC_T_at;
private _strong = [1200, 800] call AIC_T_at;
_c set ["threats", [[_weak, 4] call _fnc_cluster, [_strong, 12] call _fnc_cluster]];
call _fnc_reset;
[_c] call AIC_fnc_supportCycle;
private _first = +AIC_T_fired;
[_id, count _first == 2 && { count ([_weak, 50] call _fnc_near) == 1 } && { count ([_strong, 50] call _fnc_near) == 1 }, format ["two enemies, two batteries in one cycle (%1)", count _first]] call AIC_T_check;
[false] call _fnc_reset;
[_c] call AIC_fnc_supportCycle;
private _again = AIC_T_fired select { (_x select 0) in (_first apply { _x select 0 }) };
[_id, count ([_strong, 50] call _fnc_near) == 1 && { count AIC_T_fired == 1 } && { _again isEqualTo [] }, format ["at once after that another battery fires at the strong one, none at the weak one, none out of turn (%1 missions, %2 out of turn)", count AIC_T_fired, count _again]] call AIC_T_check;

// --- the cap -----------------------------------------------------------------------------------------------
call _fnc_reset;
_c set ["heLog", [[time, [3000, 3000, 0], AIC_FIRE_ROUNDS_MIN - 5]]];
[_c] call AIC_fnc_supportCycle;
private _n = AIC_T_fired call _fnc_rounds;
[_id, _n > 0 && { _n <= 5 }, format ["5 rounds left for this minute: %1 fired", _n]] call AIC_T_check;
_c set ["threats", []];

// --- in front of a place we hold ----------------------------------------------------------------------------
private _heldObj = ["FpHeld", [1500, -200], west] call _fnc_obj;
private _held = _heldObj get "pos";
private _report = _held getPos [900, 90];
_heldObj set ["alarmTime", time];
_heldObj set ["alarmPos", _report];
call _fnc_reset;
[_c] call AIC_fnc_supportCycle;
private _at = if (AIC_T_fired isEqualTo []) then { [0, 0, 0] } else { (AIC_T_fired select 0) select 1 };
[_id, count AIC_T_fired == 1 && { abs ((_at distance2D _held) - 500) < 60 } && { abs ((_held getDir _at) - 90) < 5 } && { (AIC_T_fired call _fnc_rounds) == AIC_DEF_FIRE_ROUNDS },
    format ["a sentry raises the alarm: %1 battery fires %2 rounds on the way in, %3 m from the centre", count AIC_T_fired, AIC_T_fired call _fnc_rounds, round (_at distance2D _held)]] call AIC_T_check;
call _fnc_reset;
[_c] call AIC_fnc_supportCycle;
private _twice = count AIC_T_fired;
_heldObj deleteAt "defFire";
private _own = [west, _held getPos [500, 95], 3] call AIC_T_squad;
sleep 0.5;
call _fnc_reset;
[_c] call AIC_fnc_supportCycle;
[_id, _twice == 0 && { AIC_T_fired isEqualTo [] }, format ["not twice for the same alarm (%1), and not with our own men there (%2)", _twice, count AIC_T_fired]] call AIC_T_check;
{ deleteVehicle _x } forEach units _own;
sleep 0.5;
_heldObj set ["alarmTime", -1e6];
// enemies the guns can aim at near our place come before stronger ones elsewhere (one battery left)
private _close = _held getPos [600, 0];
private _busy = _batteries select [0, 3];
_c set ["threats", [[_strong, 9] call _fnc_cluster, [_close, 2] call _fnc_cluster]];
call _fnc_reset;
{ (_gd get hashValue _x) set ["lastHE", time] } forEach _busy;
[_c] call AIC_fnc_supportCycle;
[_id, count AIC_T_fired == 1 && { count ([_close, 50] call _fnc_near) == 1 }, format ["a squad in front of our place is fired at before a stronger one elsewhere (%1)", AIC_T_fired apply { round ((_x select 1) distance2D _close) }]] call AIC_T_check;
// known only roughly: the planned target
_c set ["threats", [[_held getPos [800, 180], 6, 600] call _fnc_cluster]];
_heldObj deleteAt "defFire";
call _fnc_reset;
[_c] call AIC_fnc_supportCycle;
_at = if (AIC_T_fired isEqualTo []) then { [0, 0, 0] } else { (AIC_T_fired select 0) select 1 };
[_id, count AIC_T_fired == 1 && { abs ((_at distance2D _held) - 500) < 60 } && { abs ((_held getDir _at) - 180) < 5 }, format ["enemies known only roughly: the planned target on that side (%1 m)", round (_at distance2D _held)]] call AIC_T_check;
_c set ["threats", []];
_cmds set ["doArtilleryFire", _fireOrig];

// --- an assault with real shells ------------------------------------------------------------------------------
call _fnc_reset;
{ _c deleteAt _x } forEach ["prepTarget", "prepFired"];
_c set ["lastArtyTime", -1e6];
private _squads = [-40, 40] apply { [west, [_x, -200] call AIC_T_at, 8] call AIC_T_squad };
AIC_T_shells = [];
{
    (_x select 0) addEventHandler ["Fired", {
        params ["_gun", "", "", "", "", "_magazine", "_shell"];
        // (not the smoke for the assault)
        if (_magazine isNotEqualTo "8Rnd_82mm_Mo_shells") exitWith {};
        AIC_T_shells pushBack [_gun, time, [0, 0, 0], -1, _shell];
        _shell addEventHandler ["Explode", {
            params ["_shell", "_pos"];
            private _i = AIC_T_shells findIf { (_x select 4) isEqualTo _shell };
            if (_i >= 0) then { (AIC_T_shells select _i) set [2, ASLToATL _pos]; (AIC_T_shells select _i) set [3, time]; };
        }];
    }];
} forEach _guns;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
{ [_c, _x, "ATTACK", _town, _tid, true] call AIC_fnc_issueOrder } forEach _squads;
_a = (_c getOrDefault ["assaults", createHashMap]) getOrDefault [_tid, createHashMap];
private _stage = _a getOrDefault ["stage", []];
[_id, (_a getOrDefault ["state", ""]) isEqualTo "STAGE" && { count _stage >= 2 }, format ["two squads are to assemble %1 m from the place", if (count _stage < 2) then { -1 } else { round (_stage distance2D _town) }]] call AIC_T_check;
{
    private _sp = (_gd get hashValue _x) getOrDefault ["stagePos", _stage];
    { _x setPosATL (_sp vectorAdd [random 8, random 8, 0]) } forEach units _x;
} forEach _squads;
// no fire for a force that still waits for its rest, nor for one that is too weak: it would warn
// the defenders long before anybody comes
private _fnc_cycle = {
    sleep 1;
    [_c] call AIC_fnc_updateGroups;
    [_c] call AIC_fnc_assaultCycle;
    [_a getOrDefault ["state", ""], "prepTime" in _a]
};
private _second = units (_squads select 1);
private _back = _second apply { getPosATL _x };
{ _x setPosATL (_stage vectorAdd [random 8, -420 - random 8, 0]) } forEach _second;
private _waits = call _fnc_cycle;
[_id, "restUntil" in _a && { _waits isEqualTo ["STAGE", false] }, format ["half of the force waits for the other half, 420 m away: no fire yet [state, fire called] %1, waits for its rest: %2", _waits, "restUntil" in _a]] call AIC_T_check;
{ _x setPosATL (_back select _forEachIndex) } forEach _second;
_townObj set ["attackNeed", 1000];
private _weak = call _fnc_cycle;
[_id, _weak isEqualTo ["STAGE", false] && { (_a getOrDefault ["weakSince", -1]) >= 0 }, format ["all there, but too weak for the place: no fire yet %1", _weak]] call AIC_T_check;
_townObj set ["attackNeed", 0];
// the guns are being carried to another position just then (AIC_fnc_moveGuns: nobody sits at them):
// the assault calls for its fire and waits, it does not go in without
{
    _x params ["_gun", "_g"];
    _g setVariable ["AIC_gunsMoving", true];
    _g setVariable ["AIC_gunsCarried", [_gun]];
    { unassignVehicle _x; moveOut _x } forEach units _g;
} forEach _guns;
sleep 1;
private _none = (_batteries findIf { ([_x, false, "HE"] call AIC_fnc_artyGuns) isNotEqualTo [] }) < 0;
private _carried = call _fnc_cycle;
[_id, _none && { _carried isEqualTo ["STAGE", true] }, format ["all there while the guns are being carried (nobody at them: %1): it calls for the fire and waits %2", _none, _carried]] call AIC_T_check;
{
    _x params ["_gun", "_g"];
    private _man = (units _g) select 0;
    _man assignAsGunner _gun;
    _man moveInGunner _gun;
    _g setVariable ["AIC_gunsMoving", nil];
    _g setVariable ["AIC_gunsCarried", nil];
} forEach _guns;
// an enemy with guns hears them: they change position after it. With the setting as it comes the crews stay at the
// guns until the last shell is down, and the assault waits for that
private _e = [east, [["useArtillery", true], ["gunsMove", true], ["jevEnabled", false], ["useAir", false], ["useTransport", false], ["useHeadlessClients", false]]] call AIC_T_cmd;
(_e get "groupData") set ["AIC_T_guns", createHashMapFromArray [["type", "ARTY"], ["group", grpNull]]];
{ _set set [_x, true] } forEach ["gunsMove", "useSmoke"];
// the assault from here until it has gone in: [when it went in, first crew off its gun, last shell down, shells down
// after it went in, shells on the place, mortars they came from]
private _fnc_goesIn = {
    AIC_T_left = [];
    AIC_T_shells = [];
    _guns spawn {
        waitUntil { sleep 0.5; isNil "AIC_T_left" || { (_this findIf { isNull (gunner (_x select 0)) }) >= 0 } };
        if (!isNil "AIC_T_left") then { AIC_T_left pushBack time };
    };
    private _t0 = time;
    private _goAt = -1;
    waitUntil {
        sleep 5;
        [_c] call AIC_fnc_updateGroups;
        [_c] call AIC_fnc_assaultCycle;
        [_c] call AIC_fnc_supportCycle;
        if (_goAt < 0 && { (_a getOrDefault ["state", ""]) isEqualTo "GO" }) then { _goAt = _a getOrDefault ["goTime", time] };
        time - _t0 > 200 || { _goAt >= 0 && { time - _goAt > 45 } }
    };
    private _fell = AIC_T_shells select { (_x select 3) >= 0 && { ((_x select 2) distance2D _town) < 300 } };
    private _gunsUsed = _fell apply { _x select 0 };
    _gunsUsed = _gunsUsed arrayIntersect _gunsUsed;
    private _last = 0;
    { _last = _last max (_x select 3) } forEach _fell;
    waitUntil { sleep 1; AIC_T_left isNotEqualTo [] || { time - _t0 > 300 } };
    private _firstOut = if (AIC_T_left isEqualTo []) then { -1 } else { selectMin AIC_T_left };
    AIC_T_left = nil;
    [_goAt, _firstOut, _last, { (_x select 3) > _goAt + 1 } count _fell, count _fell, count _gunsUsed]
};
(call _fnc_goesIn) params ["_goAt", "_firstOut", "_last", "_late", "_n", "_used"];
[_id, _used == 4 && { _n >= 20 }, format ["%1 shells of %2 mortars fell on the place (%3 fired)", _n, _used, count AIC_T_shells]] call AIC_T_check;
[_id, _goAt >= 0 && { _late == 0 }, format ["the assault went in %1 s after the call, %2 s after the last shell, %3 fell later", round (_goAt - (_a getOrDefault ["prepTime", _goAt])), round (_goAt - _last), _late]] call AIC_T_check;
[_id, _last > 0 && { _firstOut >= _last }, format ["the first crew leaves its gun %1 s after the last shell came down (gunsLeaveAtOnce %2)", if (_firstOut < 0) then { "?" } else { round (_firstOut - _last) }, [_c, "gunsLeaveAtOnce"] call AIC_fnc_getSetting]] call AIC_T_check;

// the same with gunsLeaveAtOnce: all batteries are on the move while their shells are still in the air, and the assault
// waits for those all the same
private _t0 = time;
waitUntil { sleep 1; time - _t0 > 240 || { (_guns findIf { isNull (gunner (_x select 0)) || { (_x select 1) getVariable ["AIC_gunsMoving", false] } }) < 0 } };
[_id, time - _t0 <= 240, format ["setup: all four stand ready again after %1 s", round (time - _t0)]] call AIC_T_check;
_set set ["gunsLeaveAtOnce", true];
{ _c deleteAt _x } forEach ["prepTarget", "prepFired"];
_c set ["smokeRequests", []];
_c set ["lastArtyTime", -1e6];
call _fnc_reset;
(_c get "assaults") deleteAt _tid;
private _fnc_back = {
    {
        private _sp = (_gd get hashValue _x) getOrDefault ["stagePos", _stage];
        { _x setPosATL (_sp vectorAdd [random 8, random 8, 0]) } forEach units _x;
    } forEach _squads;
};
// (back before the order too: a squad that is inside the place by now attacks at once, without gathering)
call _fnc_back;
sleep 1;
{ [_c, _x, "ATTACK", _town, _tid, true] call AIC_fnc_issueOrder } forEach _squads;
_a = (_c get "assaults") getOrDefault [_tid, createHashMap];
call _fnc_back;
[_id, (_a getOrDefault ["state", ""]) isEqualTo "STAGE", "setup: a second assault gathers"] call AIC_T_check;
(call _fnc_goesIn) params ["_goAt2", "_firstOut2", "_last2", "_late2", "_n2"];
[_id, _n2 >= 20 && { _firstOut2 > 0 } && { _firstOut2 < _last2 }, format ["setting on: the first crew is off its gun %1 s before the last of %2 shells is down", round (_last2 - _firstOut2), _n2]] call AIC_T_check;
[_id, _goAt2 >= 0 && { _late2 == 0 }, format ["and the assault still goes in after the last one (%1 s after it, %2 fell later)", round (_goAt2 - _last2), _late2]] call AIC_T_check;
_set set ["gunsLeaveAtOnce", false];
AIC_T_fired = nil;
AIC_T_shells = nil;
