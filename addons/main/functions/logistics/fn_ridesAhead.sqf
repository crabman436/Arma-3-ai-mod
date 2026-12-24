/*
 * Name: AIC_fnc_ridesAhead
 * Description:
 *   The trucks think ahead (server; setting "ridesForAttack"; every commander
 *   cycle, before anybody else asks for a vehicle):
 *   1. On the road. A squad that marches to its attack on foot (AIC_fnc_setMarch)
 *      with more than AIC_AHEAD_LEFT m to go is picked up when a vehicle is free
 *      and nobody waits for one, the longest way first, two per cycle. Only when
 *      it is there sooner than on foot, with the way of the vehicle to it and the
 *      time to get in (AIC_fnc_rideFaster). Not in a fight. The same for squads from
 *      the rear on their way to the next place after a loss (AIC_fnc_garrisonStatus,
 *      "secondLine"), who walked because every truck was out. With setting "walkFirst"
 *      they do not stand until it is there (AIC_fnc_sendAfter); the trucks that drive after
 *      a squad are followed up first of all (AIC_fnc_meetCycle). Before them all the squads
 *      that help a place of ours under attack (AIC_fnc_helpWanted), the one that can
 *      be there first; nobody else is picked up in a cycle in which one of them is.
 *   2. To the squads. As soon as it is known that squads will soon be sent on (the
 *      next aim of the operation is known, or they took a place and still hold it:
 *      AIC_fnc_ridesWanted), a free truck drives to each of them that has none near by
 *      (AIC_AHEAD_NEAR m) and waits on a road, the longest way first: errand
 *      "AHEAD" (AIC_fnc_errandStart). AIC_fnc_findTransport takes it from there.
 *      It drives home when nobody needs it any more, when enemies come near, or
 *      AIC_AHEAD_WAIT s after it got there, and is not sent again for that operation
 *      (record "aheadFor").
 *   3. When a place of ours is attacked (from its alarm on), AIC_AHEAD_TRUCKS trucks drive in the
 *      same way to the squads next to it that could be sent there, instead of 2.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   NUMBER - vehicles sent
 *
 * Example:
 *   [_cmd] call AIC_fnc_ridesAhead;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer || {count _cmd == 0}) exitWith {0};
private _side = _cmd getOrDefault ["side", sideUnknown];
// trucks that drive after a squad already
[_cmd] call AIC_fnc_meetCycle;
private _records = (values (_cmd getOrDefault ["groupData", createHashMap])) select {_x isEqualType createHashMap && {!isNull (_x getOrDefault ["group", grpNull])}};
private _on = ([_cmd, "ridesForAttack"] call AIC_fnc_getSetting) isEqualTo true && {([_cmd, "useTransport"] call AIC_fnc_getSetting) isEqualTo true};
private _soon = _on && {[_cmd, true] call AIC_fnc_ridesWanted};
private _for = (_cmd getOrDefault ["ridesNeed", [-1]]) select 0;
([_cmd] call AIC_fnc_helpWanted) params ["_helpers", "_places"];
private _sent = 0;
private _min = [_cmd, "transportMinDistance"] call AIC_fnc_getSetting;

// ---------------------------------------------------------------- trucks that wait with a squad
private _posted = []; // where they are, or drive to
[_cmd] call AIC_fnc_errandPause;
{
    private _errand = _x getOrDefault ["errand", createHashMap];
    if ((_errand getOrDefault ["kind", ""]) isNotEqualTo "AHEAD") then {continue};
    ([_cmd, _x] call AIC_fnc_errandState) params ["_state", "_detail"];
    if (_state isEqualTo "LOST") then {
        _x deleteAt "errand";
        if ((_x getOrDefault ["task", ""]) isEqualTo "SUPPLY") then {[_x, true] call AIC_fnc_setIdle};
        continue;
    };
    // (enemies: AIC_fnc_errandState asks for them only on the way)
    private _why = switch (true) do {
        case (_state isEqualTo "BACK"): {_detail};
        case (!_soon && {_places isEqualTo []}): {"nobody needs it"};
        case (_state isNotEqualTo "THERE"): {""};
        case (_detail > AIC_AHEAD_WAIT): {"no order came"};
        case (([_cmd, getPosATL ([_x get "group", false] call AIC_fnc_groupLeader), AIC_CONVOY_DANGER] call AIC_fnc_nearestThreat) isNotEqualTo []): {"enemies near by"};
        default {""};
    };
    if (_why isNotEqualTo "") then {
        ["%1: %2 went to the squads for nothing, it drives home (%3)", [_side, groupId (_x get "group"), _why]] call AIC_fnc_log;
        [_cmd, _x, _x getOrDefault ["frontHome", ""]] call AIC_fnc_errandEnd;
        continue;
    };
    _posted pushBack (_errand get "pos");
} forEach _records;
if (!_on) exitWith {0};

// ---------------------------------------------------------------- squads on the march
private _fnc_onFoot = {
    params ["_r"];
    private _l = [_r get "group", false] call AIC_fnc_groupLeader;
    !isNull _l && {isNull objectParent _l} && {(_r getOrDefault ["type", ""]) isEqualTo "INF"} && {(_r getOrDefault ["cache", []]) isEqualTo []}
};
// (nobody is picked up in view of a place the enemy holds: setting "hiddenPickup")
private _fnc_inView = {[_cmd, getPosATL ([_this get "group", false] call AIC_fnc_groupLeader)] call AIC_fnc_placeSees};
private _fnc_pickUp = {
    params ["_rec", "_left"];
    private _g = _rec get "group";
    private _l = [_g, false] call AIC_fnc_groupLeader;
    private _pos = _rec get "taskPos";
    private _dest = _rec getOrDefault [["taskPos", "stagePos"] select ((_rec getOrDefault ["staged", false]) isEqualTo true), _pos];
    // (the one that came for it was lost here)
    if ([_cmd, "MEET", getPosATL _l] call AIC_fnc_errandPause) exitWith {};
    private _by = [_cmd, _g, _pos, _rec getOrDefault ["objective", ""]] call AIC_fnc_meetTruck;
    if (isNull _by) then {_by = [_cmd, _g, _pos, {alive _x} count (units _g)] call AIC_fnc_findTransport};
    if (isNull _by) exitWith {};
    private _v = [[_by, false] call AIC_fnc_groupLeader] call AIC_fnc_vehicleOf;
    if !([_v, _l, _left] call AIC_fnc_rideFaster) exitWith {};
    // (it marches on until the truck is near)
    if ([_cmd, _by, _g, _rec get "task", _pos, _rec getOrDefault ["objective", ""], _dest, true] call AIC_fnc_sendAfter) exitWith {if ("rideMeet" in _rec) then {_sent = _sent + 1}};
    private _way = _v distance2D _l;
    // (a ride that is refused is not tried again every cycle: each time the squad gets its order anew)
    _rec set ["aheadTried", time];
    if ([_cmd, _g, _rec get "task", +_pos, _rec getOrDefault ["objective", ""], true] call AIC_fnc_issueOrder && {(_rec getOrDefault ["task", ""]) isEqualTo "TRANSPORTED"}) then {
        _sent = _sent + 1;
        ["%1: %2 is picked up on the march, %3 m to go, the vehicle comes from %4 m away", [_side, groupId _g, round _left, round _way]] call AIC_fnc_log;
    };
};
// help for a place under attack first
{
    // (the search costs time, and when these find none the others hardly will)
    if (_sent >= 2 || {_forEachIndex > 3}) then {break};
    [(_cmd get "groupData") get (_x select 1), _x select 0] call _fnc_pickUp;
} forEach (_helpers select {!(((_cmd get "groupData") get (_x select 1)) call _fnc_inView)});
private _waiting = (_records findIf {(time - ((_x getOrDefault ["rideWait", []]) param [1, -1e6])) < (3 * AIC_WAVE_RETRY + 30)
    && {!((_x get "rideWait") param [4, false])}}) >= 0; // (not one that only sets out later)
// (no vehicle that is free now suits the help: the others may have it)
if (_sent == 0 && {!_waiting} && {!("gather" in (_cmd getOrDefault ["operation", createHashMap]))}) then {
    private _march = [];
    private _garrisons = _cmd getOrDefault ["garrisons", createHashMap];
    // (a broken one is no help for that place: AIC_fnc_recoverCycle)
    private _fnc_toLine = {
        params ["_r"];
        (_r getOrDefault ["task", ""]) isEqualTo "DEFEND" && {(_r getOrDefault ["brokenUntil", -1]) <= time} && {!("recover" in _r)}
            && {((_garrisons getOrDefault [_r getOrDefault ["objective", ""], createHashMap]) getOrDefault ["secondLine", 0]) > 0}
    };
    // (it had to get out of the enemy's view first, wherever it goes: setting "hiddenPickup")
    private _fnc_later = {
        params ["_r"];
        "hiddenFirst" in _r && {(_r getOrDefault ["task", ""]) in ["ATTACK", "REINFORCE", "DEFEND"]} && {(_r getOrDefault ["brokenUntil", -1]) <= time}
    };
    {
        if (!((_x getOrDefault ["task", ""]) isEqualTo "ATTACK" && {(_x get "group") getVariable ["AIC_marching", false]} || {[_x] call _fnc_toLine} || {[_x] call _fnc_later}) || {!([_x] call _fnc_onFoot)}
            || {(time - (_x getOrDefault ["lastEngaged", -1e6])) < 60} || {(time - (_x getOrDefault ["rideAbortTime", -1e6])) < AIC_RIDE_ABORT_COOLDOWN}
            || {"roadWalk" in _x} || {"rideMeet" in _x} || {(_x getOrDefault ["overwatch", false]) isEqualTo true} || {(time - (_x getOrDefault ["aheadTried", -1e6])) < AIC_RIDE_ABORT_COOLDOWN}) then {continue};
        private _to = _x getOrDefault [["taskPos", "stagePos"] select ((_x getOrDefault ["staged", false]) isEqualTo true), []];
        if (!(_to isEqualType []) || {count _to < 2}) then {continue};
        private _left = ([_x get "group", false] call AIC_fnc_groupLeader) distance2D _to;
        // (those who recover go home: after everybody else)
        if (_left > ([AIC_AHEAD_LEFT, _min] select ([_x] call _fnc_later)) && {!(_x call _fnc_inView)}) then {_march pushBack [parseNumber !("recover" in _x), _left, _forEachIndex]};
    } forEach _records;
    _march sort false;
    {
        if (_sent >= 2 || {_forEachIndex > 3}) then {break};
        [_records select (_x select 2), _x select 1] call _fnc_pickUp;
    } forEach _march;
};

// ---------------------------------------------------------------- to the squads that go next
private _op = _cmd getOrDefault ["operation", createHashMap];
private _forHelp = _places isNotEqualTo [];
private _squads = []; // [m, index, where, the place they go to]
if (_forHelp) then {
    // an own place is attacked: the squads next to it are sent there soon
    private _at = _places apply {[([_cmd, _x] call AIC_fnc_getObjective) get "pos", _x]};
    {
        if (!((_x getOrDefault ["task", ""]) in ["IDLE", "DEFEND", "PATROL"]) || {(_x getOrDefault ["brokenUntil", -1]) > time} || {!([_x] call _fnc_onFoot)}) then {continue};
        private _p = getPosATL ([_x get "group", false] call AIC_fnc_groupLeader);
        private _near = _at apply {[_p distance2D (_x select 0), _x select 1]};
        _near sort true;
        (_near select 0) params ["_m", "_to"];
        // (not those who are attacked themselves)
        if (_m > _min && {_m < AIC_AHEAD_HELP}) then {_squads pushBack [_m, _forEachIndex, [_p select 0, _p select 1, 0], _to]};
    } forEach _records;
    _squads sort true;
    _squads = _squads select [0, AIC_AHEAD_TRUCKS];
} else {
    if (!_soon || {count _op == 0} || {(time - ((_cmd getOrDefault ["ridesNeed", [0, -1e6]]) select 1)) >= AIC_RIDES_HOLD}) exitWith {};
    private _aim = _op getOrDefault ["next", ""];
    if (_aim isEqualTo "") then {_aim = _op getOrDefault ["main", ""]};
    private _aimPos = ([_cmd, _aim] call AIC_fnc_getObjective) getOrDefault ["pos", []];
    if (count _aimPos < 2) exitWith {};
    {
        if (!((_x getOrDefault ["task", ""]) in ["IDLE", "DEFEND", "PATROL"]) || {!((_x getOrDefault ["opReserve", false]) isEqualTo true) && {((_x getOrDefault ["consolidateUntil", -1]) max (_x getOrDefault ["rests", -1])) <= time}}
            || {!([_x] call _fnc_onFoot)}) then {continue};
        private _p = getPosATL ([_x get "group", false] call AIC_fnc_groupLeader);
        private _m = _p distance2D _aimPos;
        if (_m > (_min max AIC_AHEAD_LEFT)) then {_squads pushBack [_m, _forEachIndex, [_p select 0, _p select 1, 0], _aim]};
    } forEach _records;
    _squads sort false;
};
if (_squads isEqualTo []) exitWith {_sent};

// trucks that can go, and those that stand near a squad already
private _trucks = [];
{
    if (!((_x getOrDefault ["transportOnly", false]) isEqualTo true) || {!((_x getOrDefault ["task", ""]) in ["IDLE", "DEFEND", "RTB"])} 
        || {[(_x getOrDefault ["aheadFor", -1]) isEqualTo _for, (time - (_x getOrDefault ["aheadHelp", -1e6])) < AIC_AHEAD_AGAIN] select _forHelp}
        || {"recover" in _x} || {(_x getOrDefault ["role", ""]) isEqualTo "QRF"} || {!([_x get "group"] call AIC_fnc_mayTake)}) then {continue};
    private _g = _x get "group";
    private _v = [[_g, false] call AIC_fnc_groupLeader] call AIC_fnc_vehicleOf;
    if (isNull _v || {!(_v isKindOf "LandVehicle")} || {!alive _v} || {!canMove _v} || {(fuel _v) < AIC_RIDE_MIN_FUEL} || {!alive (driver _v)}
        || {([_v] call AIC_fnc_supplyRoles) isNotEqualTo []} || {(_v emptyPositions "cargo") < AIC_AHEAD_SEATS}
        || {((units _g) findIf {((crew objectParent _x) findIf {(group _x) isNotEqualTo _g}) >= 0}) >= 0}) then {continue};
    _trucks pushBack [_x, _v];
} forEach _records;
{
    _x params ["", "", "_p", "_aim"];
    // (one truck for each)
    private _k = _posted findIf {(_x distance2D _p) < AIC_AHEAD_NEAR};
    if (_k >= 0) then {_posted deleteAt _k; continue};
    _k = _trucks findIf {((_x select 1) distance2D _p) < AIC_AHEAD_NEAR};
    if (_k >= 0) then {_trucks deleteAt _k; continue};
    if (_trucks isEqualTo []) then {break};
    if (([_cmd, _p, AIC_CONVOY_DANGER] call AIC_fnc_nearestThreat) isNotEqualTo [] || {[_cmd, _p] call AIC_fnc_placeSees} || {[_cmd, "AHEAD", _p] call AIC_fnc_errandPause}) then {continue};
    private _order = [];
    {if !([_cmd, _x select 0, _p] call AIC_fnc_roadClosed) then {_order pushBack [(_x select 1) distance2D _p, _forEachIndex]}} forEach _trucks;
    if (_order isEqualTo []) then {continue};
    _order sort true;
    (_order select 0) params ["_way", "_n"];
    if (_way > AIC_AHEAD_FAR) then {continue};
    (_trucks deleteAt _n) params ["_rec", "_v"];
    if ([_cmd, _rec, "AHEAD", _p, AIC_AHEAD_REACH] call AIC_fnc_errandStart) then {
        _rec set (if (_forHelp) then {["aheadHelp", time]} else {["aheadFor", _for]});
        _sent = _sent + 1;
        ["%1: %2 (%3) drives to the squads that go to '%4' next, at %5, %6 m away", [_side, groupId (_rec get "group"), typeOf _v, _aim, mapGridPosition _p, round _way]] call AIC_fnc_log;
    };
} forEach _squads;
_sent
