/*
 * Name: AIC_fnc_briefHolders
 * Description:
 *   Those who have just taken a place hold it for AIC_CONSOLIDATE s. With
 *   setting "briefWhileHolding" they hear in that time what comes next, so
 *   that they set out when it is over and not only then begin to wait for
 *   their order. Last step of AIC_fnc_operationCycle. For each place of ours
 *   taken less than AIC_CONSOLIDATE_WORN s ago, among the ground squads that
 *   hold it or are on their way in:
 *   1. The garrison is chosen, as many as the place wants (AIC_fnc_garrisonStatus,
 *      "desired"): those told to hold ("AIC_hold"), then those already in the
 *      place, the worn ones first, infantry before vehicles, the nearest
 *      first. They hear nothing. One of them that is still walking in gets the
 *      record key "stays" (objective id): AIC_fnc_availableGroups gives it to
 *      nobody before it is there. Not one farther out than AIC_CONSOLIDATE_RANGE
 *      (setting "keepPressure"): it need not walk in, it is told like the others.
 *   2. The others are told of the operation: record "briefed" = [number of the
 *      operation, time, objective id of the place]. AIC_fnc_queueOrder counts
 *      the delay of an attack of that operation from then on.
 *   3. With setting "passTheTown" one of the others that is still outside the
 *      place, and is not worn, need not walk in first if those in there are
 *      the garrison it wants: record key
 *      "passes" (objective id), AIC_fnc_availableGroups gives it to anybody, also
 *      when it has walked in before its new order is due (AIC_fnc_monitorOrders).
 *      Not one team of a squad while another one is in the place or walks in
 *      (setting "wholeSquads"): they become one squad first (AIC_fnc_teamCycle).
 *   Where the garrison is named already (setting "settleIn", AIC_fnc_settleIn: record
 *   "settles") it is that one, and all others are told and need not walk in.
 *   While the enemy attacks the place nobody is told, what was told before does
 *   not count, and they hold on, AIC_BRIEF_ON s at a time, until
 *   AIC_CONSOLIDATE_WORN s after the capture at most. He does when there was an
 *   alarm less than AIC_BRIEF_CALM s ago, when he is stronger than its defenders
 *   ("posture" "HOLD") or when enough of his were seen on the ground within
 *   AIC_OBJ_THREAT_RANGE m of its edge in the last AIC_BRIEF_CALM s: AIC_BRIEF_SHARE
 *   of the power that would stay as the garrison, AIC_BRIEF_ENEMY at least. The men
 *   it was taken from are no attack: those inside it do not count (they do once
 *   he attacks: he has come in), nor who is in a place he holds.
 *   The reserve is not among them: it has its own word ("readyFor").
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   NUMBER - squads told in this call
 *
 * Example:
 *   [_cmd] call AIC_fnc_briefHolders;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer || {count _cmd == 0}) exitWith {0};

private _side = _cmd getOrDefault ["side", sideUnknown];
private _now = time;
private _on = ([_cmd, "briefWhileHolding"] call AIC_fnc_getSetting) isEqualTo true;
private _op = _cmd getOrDefault ["operation", createHashMap];
private _n = if (_on && {count _op > 0}) then {_op get "n"} else {-1};

// (as in AIC_fnc_monitorOrders)
private _range = [1e9, AIC_CONSOLIDATE_RANGE] select (([_cmd, "keepPressure"] call AIC_fnc_getSetting) isEqualTo true);

private _places = createHashMap; // objective id -> [objective, squads]
private _ours = createHashMap;
{
    if !(_x isEqualType createHashMap && {(_x getOrDefault ["owner", sideUnknown]) isEqualTo _side} && {count (_x getOrDefault ["pos", []]) >= 2}) then {continue};
    _ours set [_x getOrDefault ["id", ""], true];
    if (_on && {(_now - (_x getOrDefault ["takenTime", -1e6])) < AIC_CONSOLIDATE_WORN} && {(_x getOrDefault ["givenUntil", -1]) <= _now}) then {
        _places set [_x getOrDefault ["id", ""], [_x, []]];
    };
} forEach (_cmd getOrDefault ["objectives", []]);

{
    private _rec = _y;
    if !(_rec isEqualType createHashMap) then {continue};
    _rec deleteAt "stays";
    _rec deleteAt "passes";
    // (another operation by now, or the place is lost)
    private _briefed = _rec getOrDefault ["briefed", []];
    if (_briefed isNotEqualTo [] && {(_briefed select 0) isNotEqualTo _n || {!((_briefed select 2) in _ours)}}) then {_rec deleteAt "briefed"};
    if (count _places == 0) then {continue};
    private _task = _rec getOrDefault ["task", ""];
    private _walks = _task isEqualTo "ATTACK";
    if (!_walks && {!(_task in ["DEFEND", "PATROL", "IDLE", "SEARCH", "PURSUE"])}) then {continue};
    private _id = _rec getOrDefault ["objective", ""];
    if (!_walks && {!(_id in _places)}) then {_id = _rec getOrDefault ["home", ""]};
    if !(_id in _places) then {continue};
    if ((_rec getOrDefault ["type", ""]) in ["HELI", "PLANE", "NAVAL", "STATIC", "ARTY"]
        || {(_rec getOrDefault ["transportOnly", false]) isEqualTo true} || {(_rec getOrDefault ["antiAir", false]) isEqualTo true}
        || {(_rec getOrDefault ["opReserve", false]) isEqualTo true} || {(_rec getOrDefault ["role", ""]) isEqualTo "QRF"}
        || {count (_rec getOrDefault ["recover", createHashMap]) > 0}) then {continue};
    private _group = _rec getOrDefault ["group", grpNull];
    private _man = ((units _group) select {alive _x}) param [0, objNull];
    if (isNull _man) then {continue};
    (_places get _id) params ["_obj", "_squads"];
    private _worn = ((_rec getOrDefault ["strength", 1]) min (_rec getOrDefault ["morale", 1])) < AIC_CONSOLIDATE_WORN_AT;
    private _far = _man distance2D (_obj get "pos");
    _squads pushBack [
        [parseNumber _walks, -1] select ((_group getVariable ["AIC_hold", false]) isEqualTo true || {(_rec getOrDefault ["settles", -1]) > _now}),
        parseNumber !_worn, parseNumber ((_rec getOrDefault ["type", ""]) isNotEqualTo "INF"),
        _far, _x, parseNumber (_walks && {_far >= _range})
    ];
} forEach (_cmd getOrDefault ["groupData", createHashMap]);
if (count _places == 0) exitWith {0};

private _groupData = _cmd get "groupData";
private _garrisons = _cmd getOrDefault ["garrisons", createHashMap];
private _manage = ([_cmd, "manageGarrisons"] call AIC_fnc_getSetting) isEqualTo true;
private _pass = ([_cmd, "passTheTown"] call AIC_fnc_getSetting) isEqualTo true;
private _whole = ([_cmd, "wholeSquads"] call AIC_fnc_getSetting) isEqualTo true;
private _his = [_cmd, 0] call AIC_fnc_enemyPlaces;
// his men on the ground seen lately, out of his own places: [position, power]
private _seen = [];
{
    if (!(_x isEqualType createHashMap) || {(_now - (_x getOrDefault ["lastSeen", -1e6])) >= AIC_BRIEF_CALM} || {(_x getOrDefault ["airborne", false]) isEqualTo true}) then {continue};
    private _at = _x getOrDefault ["pos", []];
    if (count _at < 2 || {(_his findIf {(_at distance2D (_x select 0)) < (_x select 1)}) >= 0}) then {continue};
    _seen pushBack [_at, _x getOrDefault ["power", 0]];
} forEach (_cmd getOrDefault ["knownEnemies", []]);
private _told = 0;
{
    private _id = _x;
    _y params ["_obj", "_squads"];
    if (_squads isEqualTo []) then {continue};
    private _pos = _obj get "pos";
    private _since = _obj get "takenTime";
    private _alarm = _obj getOrDefault ["alarmTime", -1e6];
    private _radius = _obj getOrDefault ["radius", 300];
    private _entry = _garrisons getOrDefault [_id, createHashMap];
    private _wants = _entry getOrDefault ["desired", 0];
    private _close = _squads select {(_x select 5) == 0};
    private _here = 0;
    {_here = _here + ((_groupData get (_x select 4)) getOrDefault ["power", 0])} forEach _close;
    // (he has attacked it since this capture: he may be inside by now)
    private _in = (_obj getOrDefault ["briefWaits", -1]) isEqualTo _since;
    // (with the garrison named, "settleIn", one man left behind in a house calls nobody back)
    private _attacked = (_alarm > _since && {(_now - _alarm) < AIC_BRIEF_CALM} && {!("settle" in _obj) || {
        private _power = 0;
        {if (((_x select 0) distance2D _pos) < _radius + AIC_OBJ_THREAT_RANGE) then {_power = _power + (_x select 1)}} forEach _seen;
        _power >= AIC_BRIEF_ENEMY
    }}) || {(_obj getOrDefault ["posture", ""]) isEqualTo "HOLD"} || {
        private _power = 0;
        {
            private _d = (_x select 0) distance2D _pos;
            if ((_in || {_d > _radius}) && {_d < _radius + AIC_OBJ_THREAT_RANGE}) then {_power = _power + (_x select 1)};
        } forEach _seen;
        _power >= (AIC_BRIEF_ENEMY max (AIC_BRIEF_SHARE * (if (_wants > 0) then {_wants min _here} else {_here})))
    };
    if (_attacked) then {
        private _until = (_now + AIC_BRIEF_ON) min (_since + AIC_CONSOLIDATE_WORN);
        {
            private _rec = _groupData get (_x select 4);
            _rec deleteAt "briefed";
            if ((_x select 5) > 0) then {continue};
            if ((_rec get "task") isEqualTo "ATTACK") then {_rec set ["stays", _id]} else {
                private _holds = _rec getOrDefault ["consolidateUntil", -1];
                if (_holds > _now) then {_rec set ["consolidateUntil", _holds max _until]};
            };
        } forEach _squads;
        if (!_in) then {
            _obj set ["briefWaits", _since];
            ["%1: '%2' is attacked, the %3 squads that took it stay and hear of no other task", [_side, _id, count _close]] call AIC_fnc_log;
        };
        continue;
    };
    _obj deleteAt "briefWaits";
    // (what it wants is known from the cycle after the capture on)
    if (_manage && {count _entry == 0}) then {continue};
    if ((_obj getOrDefault ["settleFree", false]) isEqualTo true) then {_wants = 0};
    private _new = 0;
    private _stay = 0;
    _squads sort true;
    // (guarded by those inside: a vehicle on overwatch or the assault's reserve defends the place from up to 1 km away)
    private _inside = 0;
    {
        private _rec = _groupData get (_x select 4);
        if ((_rec get "task") isNotEqualTo "ATTACK" && {(_x select 3) <= _radius}) then {_inside = _inside + (_rec getOrDefault ["power", 0])};
    } forEach _squads;
    private _guarded = _pass && {_manage} && {_inside >= _wants};
    // (teams of one squad: [team id, ...], setting "wholeSquads")
    private _teams = if (_whole) then {(_squads apply {(_groupData get (_x select 4)) getOrDefault ["teamId", 0]}) select {_x > 0}} else {[]};
    {
        private _rec = _groupData get (_x select 4);
        private _walks = (_rec get "task") isEqualTo "ATTACK";
        if ((_x select 5) == 0 && {_wants > 0 || {(_x select 0) < 0}}) then {
            _wants = _wants - (_rec getOrDefault ["power", 0]);
            _stay = _stay + 1;
            _rec deleteAt "briefed";
            if (_walks) then {_rec set ["stays", _id]};
            continue;
        };
        private _team = _rec getOrDefault ["teamId", 0];
        if (_walks && {_guarded} && {(_x select 1) > 0} && {(_x select 3) > _radius} && {({_x == _team} count _teams) < 2}) then {_rec set ["passes", _id]};
        private _holds = if (_walks) then {(_now - _since) < AIC_CONSOLIDATE} else {((_rec getOrDefault ["consolidateUntil", -1]) max (_rec getOrDefault ["rests", -1])) > _now};
        if (_n < 0 || {!_holds} || {"briefed" in _rec}) then {continue};
        _rec set ["briefed", [_n, _now, _id]];
        _new = _new + 1;
    } forEach _squads;
    if (_new > 0) then {
        _told = _told + _new;
        ["%1: %2 squads that hold '%3' or walk in hear of operation %4 now, %5 stay as its garrison", [_side, _new, _id, _n, _stay]] call AIC_fnc_log;
    };
} forEach _places;

_told
