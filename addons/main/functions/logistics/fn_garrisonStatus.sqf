/*
    Function: AIC_fnc_garrisonStatus

    Description:
        Computes the garrison state of every objective the commander's side
        owns, the implicit base "BASE_HQ" included only while the side holds
        it (a base the enemy took is no garrison: nobody is sent there as a
        defender).
        Per objective:
          - "desired": the objective's "garrison" override if > 0, otherwise
            priority * "garrisonPerPriority" (villages have priority 1, cities
            2, capitals 3), twice "garrisonPerPriority" for bases ("isBase"
            true). Plus 50 % of the power of the threat clusters within
            1500 m of the objective. And with setting "secondLine", for
            AIC_LOST_LATELY s after a place of ours was lost, at the next one
            on the enemy's way: what the lost garrison had when its fight
            began ("secondLine" below), or no more than the enemy known in
            the lost place once a scout has looked at it since. That is the nearest place of ours
            within AIC_SECOND_LINE_RANGE m of the lost one, or the nearest of
            those where he already shows up in force. Nothing is added when it
            is a base (it has its guard, and its squads are there) or is fought
            over itself (AIC_fnc_helpCycle).
            An army that is too small for all that (setting "garrisonsFitArmy"):
            when the places want more than its share of the power on the ground
            (AIC_KEEP_SHARE_LOW at aggression 0 to AIC_KEEP_SHARE_HIGH at 1),
            only as many get a garrison as that share is enough for, in this
            order: a "garrison" override (always in full), bases, then by
            priority. The last one gets what is left if that is half of what it
            wants or more, the others none; nor does a place whose middle lies
            inside one that has got its garrison (the same squads hold both).
            Without a threat such a place then wants as many of the squads it has
            as fit into that, in whole squads, one at least (key "whole").
            What a threat adds comes on top everywhere. Otherwise every squad
            would guard something and nobody would ever attack.
            While the main attack of a small army lacks men (operation
            "baseGives", AIC_fnc_allocateForces) nothing is kept back for that:
            nor does a base want a guard, unless an enemy who counts is near
            (AIC_BASE_GIVES_THREAT; within AIC_BASE_GIVES_NEAR m: one who fights
            at the place in front of it would keep everybody at home, and the
            battle stands still). A "garrison" override stays.
          - "present": summed power of groups whose record "home" is this
            objective, whose task is DEFEND / PATROL / IDLE and whose leader
            (for a PATROL: its patrol centre, "taskPos") is within
            radius * 1.5 of the objective. Transport-only crews
            (record "transportOnly") have no power here: a truck is no
            defender. Nor has a base's quick-reaction force (record "role"
            "QRF", setting "useQRF"): it is an extra on top of the guard,
            so its power never lets other groups of the base go as surplus,
            and the base asks for a refill while the guard is short whether
            the QRF is home or out.
          - "surplus": present - desired.
          - "groups": the groups counted in "present".
        Extra keys (used by the garrison system):
          - "threat": summed power of threat clusters within 1500 m.
          - "threatDist": distance of the nearest of them (1e6 without one).
          - "incoming": power of groups whose home is this objective but are
            still on their way (DEFEND / PATROL / IDLE outside the radius,
            TRANSPORTED with a ride ending at this objective) or away on a
            ride (TRANSPORT / RTB vehicle groups). Not one that waits because
            every road there leads past the enemy (AIC_fnc_roadHolds), nor one told
            to stay that stands at its post ("AIC_hold", AIC_fnc_holdPost). Not the base's
            quick-reaction force out on a job: it is no part of the guard
            (above); it still counts at the place it reinforces, see below.
            Also the power of groups
            sent to reinforce this objective by AIC_fnc_allocateForces (task
            REINFORCE, or TRANSPORTED with a final REINFORCE, record
            "objective" = this id, home elsewhere). Lets
            AIC_fnc_garrisonCycle avoid sending a second wave while the
            first is still travelling, or answering a threat the planner
            already answers.
          - "released": HashMap hashValue group -> power of the groups
            AIC_fnc_canLeaveGarrison has let go this cycle.
          - "secondLine": the part of "desired" that is there because of a
            loss near by (0 without one), "lostAt": the positions of those
            places. AIC_fnc_garrisonCycle sends squads from the rear for it.
        Each objective remembers the most its garrison had since the enemy
        came near ("guardMost", power): the dead and the broken still count, who
        left on an order (an attack, help, a new home) does not. Until nobody has
        been near for AIC_GUARD_REST s ("fightTime": the last time somebody was).
        The result is stored in the commander under "garrisons".

    Parameters:
        0: HASHMAP - commander

    Returns:
        HASHMAP - objective id -> HashMap
                  {"desired","present","surplus","groups","threat","incoming","released"}

    Example:
        private _status = [_cmd] call AIC_fnc_garrisonStatus;
        private _hq = _status getOrDefault ["BASE_HQ", createHashMap];
        systemChat format ["HQ garrison %1/%2", _hq get "present", _hq get "desired"];
*/

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (count _cmd == 0) exitWith { createHashMap };

private _side = _cmd getOrDefault ["side", sideUnknown];

private _perPriority = ([_cmd, "garrisonPerPriority"] call AIC_fnc_getSetting) max 0;
private _useQRF = ([_cmd, "useQRF"] call AIC_fnc_getSetting) isEqualTo true;
private _operation = _cmd getOrDefault ["operation", createHashMap];
private _baseGives = _operation isEqualType createHashMap && { (_operation getOrDefault ["baseGives", false]) isEqualTo true };

private _objectives = _cmd getOrDefault ["objectives", []];
if !(_objectives isEqualType []) then { _objectives = []; };

private _threats = (_cmd getOrDefault ["threats", []]) select {
    _x isEqualType createHashMap && { count (_x getOrDefault ["pos", []]) >= 2 }
};

private _groupData = _cmd getOrDefault ["groupData", createHashMap];
if !(_groupData isEqualType createHashMap) then { _groupData = createHashMap; };

private _status = createHashMap;
private _objById = createHashMap; // id -> objective record (only the garrisoned ones)
private _gave = false; // a base has given its guard to the main attack
private _wishes = []; // [rank, -priority, turn, id, power wanted without a threat, radius]

// ------------------------------------------------------------ desired
{
    private _obj = _x;
    if (_obj isEqualType createHashMap) then {
        private _id = _obj getOrDefault ["id", ""];
        private _pos = _obj getOrDefault ["pos", []];
        if (
            _id isNotEqualTo ""
            && { _pos isEqualType [] && { count _pos >= 2 } }
            && { (_obj getOrDefault ["owner", sideUnknown]) isEqualTo _side }
            && { !(_id in _status) }
            // given up (AIC_fnc_frontPostures): no garrison for now
            && { (_obj getOrDefault ["givenUntil", -1]) <= time }
        ) then {
            private _priority = _obj getOrDefault ["priority", 1];
            if !(_priority isEqualType 0) then { _priority = 1; };
            private _override = _obj getOrDefault ["garrison", 0];
            if !(_override isEqualType 0) then { _override = 0; };
            private _isBase = (_obj getOrDefault ["isBase", false]) isEqualTo true;

            private _desired = call {
                if (_override > 0) exitWith { _override };
                if (_isBase) exitWith { 2 * _perPriority };
                _priority * _perPriority
            };

            private _threat = 0;
            private _threatDist = 1e6;
            private _close = 0;
            {
                private _d = (_x getOrDefault ["pos", [0, 0, 0]]) distance2D _pos;
                if (_d <= AIC_THREAT_RADIUS) then {
                    _threatDist = _threatDist min _d;
                    private _p = _x getOrDefault ["power", 0];
                    if (_p isEqualType 0) then {
                        _threat = _threat + _p;
                        if (_d <= AIC_BASE_GIVES_NEAR) then { _close = _close + _p };
                    };
                };
            } forEach _threats;
            private _gives = _baseGives && { _isBase } && { _override <= 0 } && { _close < AIC_BASE_GIVES_THREAT * _desired };
            if (_gives) then { _desired = 0; _gave = true };
            private _guard = _desired;
            if (!_gives) then { _desired = _desired + 0.5 * _threat };

            _status set [_id, createHashMapFromArray [
                ["desired", _desired],
                ["present", 0],
                ["surplus", 0],
                ["groups", []],
                ["threat", _threat],
                ["threatDist", _threatDist],
                ["incoming", 0],
                ["secondLine", 0],
                ["lostAt", []],
                ["released", createHashMap]
            ]];
            _objById set [_id, _obj];
            _wishes pushBack [[0, [2, 1] select _isBase] select (_override <= 0), -_priority, count _wishes, _id, _guard, _obj getOrDefault ["radius", 300]];
        };
    };
} forEach _objectives;

// ------------------------------------------------------------ no more than the army can spare
if (([_cmd, "garrisonsFitArmy"] call AIC_fnc_getSetting) isEqualTo true) then {
    private _all = 0;
    { _all = _all + (_x select 4) } forEach _wishes;
    private _army = 0;
    {
        if (
            _y isEqualType createHashMap
            && { (_y getOrDefault ["type", ""]) in ["INF", "MOTOR", "MECH", "ARMOR"] }
            && { !((_y getOrDefault ["transportOnly", false]) isEqualTo true) }
            && { ((units (_y getOrDefault ["group", grpNull])) findIf { alive _x }) >= 0 || { (_y getOrDefault ["cache", []]) isNotEqualTo [] } }
        ) then { _army = _army + (_y getOrDefault ["power", 0]) };
    } forEach _groupData;
    private _left = _army * linearConversion [0, 1, [_cmd, "aggression"] call AIC_fnc_getSetting, AIC_KEEP_SHARE_LOW, AIC_KEEP_SHARE_HIGH, true];
    if (_all <= _left && { !_gave }) exitWith {};
    _wishes sort true;
    private _held = []; // [middle, radius] of the places that have a garrison
    {
        _x params ["_rank", "", "", "_id", "_want", "_radius"];
        private _pos = (_objById get _id) get "pos";
        private _get = call {
            if (_rank == 0) exitWith { _want };
            // (a base has given its guard: the towns keep nothing back either, a base with an enemy near does)
            if (_gave && { _rank > 1 }) exitWith { 0 };
            if ((_held findIf { (_pos distance2D (_x select 0)) < (_x select 1) }) >= 0) exitWith { 0 };
            if (_left >= _want) exitWith { _want };
            [0, _left] select (_left >= 0.5 * _want)
        };
        if (_get > 0) then { _held pushBack [_pos, _radius] };
        _left = (_left - _get) max 0;
        private _entry = _status get _id;
        _entry set ["desired", (_entry get "desired") - _want + _get];
        if (_rank > 0 && { (_entry get "threat") <= 0 }) then { _entry set ["whole", true] };
    } forEach _wishes;
};

// ------------------------------------------------------------ the next place after a loss
// It wants what the lost garrison had, whatever is known of the enemy: he is at least as strong
// as those he has beaten. A place fought over counts as the next one too, so that the squads do
// not run to the one behind it and back
if (([_cmd, "secondLine"] call AIC_fnc_getSetting) isEqualTo true) then {
    private _places = _objectives select {
        _x isEqualType createHashMap && { count (_x getOrDefault ["pos", []]) >= 2 } && {
            (_x getOrDefault ["id", ""]) in _status
            || { (_x getOrDefault ["owner", _side]) isEqualTo sideUnknown && { (_x getOrDefault ["prevOwner", sideUnknown]) isEqualTo _side } }
        }
    };
    {
        if (!(_x isEqualType createHashMap) || { (_x getOrDefault ["owner", _side]) isEqualTo _side }) then { continue };
        private _lostTime = _x getOrDefault ["lostTime", -1e6];
        if ((time - _lostTime) > AIC_LOST_LATELY) then { continue };
        private _guard = _x getOrDefault ["guardMost", 0];
        // (a scout has been there since: what he saw, as for the planner, AIC_fnc_buildTargets)
        if ((_x getOrDefault ["reconContacts", 0]) >= 0 && { (_x getOrDefault ["reconTime", -1e6]) >= _lostTime }) then {
            private _saw = _x getOrDefault ["estPower", 0];
            // (one who left with the first enemies he saw: there are at least these, AIC_fnc_lostTo)
            if !((_x getOrDefault ["reconWatched", false]) isEqualTo true) then { _saw = _saw max (_guard * AIC_LOST_TO_SEEN) };
            _guard = _guard min _saw;
        };
        private _lostPos = _x getOrDefault ["pos", []];
        if (_guard <= 0 || { count _lostPos < 2 }) then { continue };
        private _near = [];
        {
            private _d = (_x get "pos") distance2D _lostPos;
            if (_d > AIC_SECOND_LINE_RANGE) then { continue };
            private _seen = (_status getOrDefault [_x get "id", createHashMap]) getOrDefault ["threat", 0];
            _near pushBack [parseNumber (_seen < AIC_SECOND_LINE_SEEN * _guard), _d, _x get "id"];
        } forEach (_places - [_x]);
        if (_near isEqualTo []) then { continue };
        _near sort true;
        private _next = (_near select 0) select 2;
        if (!(_next in _status) || { ((_objById get _next) getOrDefault ["isBase", false]) isEqualTo true }) then { continue };
        private _entry = _status get _next;
        // (two places lost to the same enemy: the larger garrison, not both)
        private _more = (_guard - (_entry get "secondLine")) max 0;
        _entry set ["secondLine", (_entry get "secondLine") + _more];
        _entry set ["desired", (_entry get "desired") + _more];
        (_entry get "lostAt") pushBack _lostPos;
        if ((_x getOrDefault ["nextPlace", []]) isNotEqualTo [_next, _lostTime]) then {
            _x set ["nextPlace", [_next, _lostTime]];
            ["%1: '%2' is lost, '%3' is the next one on his way: %4 power more is wanted there, %5 in all", [
                _side, _x getOrDefault ["id", ""], _next, round _guard, round (_entry get "desired")
            ]] call AIC_fnc_log;
        };
    } forEach _objectives;
};

// ------------------------------------------------------------ present / incoming
private _queued = [_cmd] call AIC_fnc_queuedGroups;
private _guards = createHashMap; // objective id -> HashMap hashValue group -> [group, power] of "present"
{
    private _rec = _y;
    if (_rec isEqualType createHashMap) then {
        private _grp = _rec getOrDefault ["group", grpNull];
        private _home = _rec getOrDefault ["home", ""];
        private _qe = _queued getOrDefault [_x, []];
        private _qTask = if (_qe isEqualType [] && { count _qe >= 5 }) then { _qe param [2, ""] } else { "" };
        private _qObj = if (_qe isEqualType [] && { count _qe >= 5 }) then { _qe param [4, ""] } else { "" };
        private _leavingHome = _qTask in ["ATTACK", "RECON"]
            || { _qTask in ["REINFORCE", "DEFEND"] && { _qObj isNotEqualTo _home } };
        if (
            !_leavingHome
            && { !isNull _grp }
            && { _home isEqualType "" }
            && { _home in _status }
            && { ({ alive _x } count (units _grp)) > 0 }
        ) then {
            private _entry = _status get _home;
            private _obj = _objById get _home;
            private _task = _rec getOrDefault ["task", "IDLE"];
            private _power = _rec getOrDefault ["power", 0];
            if (
                !(_power isEqualType 0)
                || { (_rec getOrDefault ["transportOnly", false]) isEqualTo true }
                // the QRF is an extra on top of its base's guard, home or out
                || { _useQRF && { (_rec getOrDefault ["role", ""]) isEqualTo "QRF" } }
                // so is the reserve of an operation (AIC_fnc_operationCycle)
                || { (_rec getOrDefault ["opReserve", false]) isEqualTo true }
            ) then { _power = 0; };
            private _radius = _obj getOrDefault ["radius", 300];
            if !(_radius isEqualType 0) then { _radius = 300; };
            // a patrol counts where it patrols, not where it is on its round
            private _taskPos = _rec getOrDefault ["taskPos", []];
            private _where = if (
                _task isEqualTo "PATROL"
                && { _taskPos isEqualType [] }
                && { count _taskPos >= 2 }
                && { (_taskPos select 0) isEqualType 0 }
                && { (_taskPos select 1) isEqualType 0 }
            ) then {
                _taskPos
            } else {
                private _ldr = leader _grp;
                if (isNull _ldr || { !alive _ldr }) then {
                    private _alive = (units _grp) select { alive _x };
                    if (_alive isNotEqualTo []) then { _ldr = _alive select 0; };
                };
                getPosATL _ldr
            };
            private _near = (_where distance2D (_obj get "pos")) <= (_radius * 1.5);
            // (nobody can say when it gets there: others may be sent)
            if (!_near && { ((_rec getOrDefault ["roadHold", []]) param [0, -1]) isEqualTo (_grp getVariable ["AIC_orderToken", 0]) }) then { _power = 0; };
            // (told to stay, and it stands at its post: it is not on its way anywhere)
            if (!_near && { !([_grp] call AIC_fnc_mayTake) } && {
                private _post = _grp getVariable ["AIC_holdPos", []];
                count _post >= 2 && { (_where distance2D _post) <= AIC_OUTPOST_RANGE }
            }) then { _power = 0; };

            // (after an intruder in the place itself, AIC_fnc_huntCycle: still there)
            if (_task in ["DEFEND", "PATROL", "IDLE", "SEARCH"] || { _task isEqualTo "PURSUE" && { (_rec getOrDefault ["hunt", ""]) isEqualTo _home } }) then {
                if (_near) then {
                    _entry set ["present", (_entry get "present") + _power];
                    (_entry get "groups") pushBack _grp;
                    if (_power > 0) then { (_guards getOrDefault [_home, createHashMap, true]) set [_x, [_grp, _power]]; };
                } else {
                    _entry set ["incoming", (_entry get "incoming") + _power];
                };
            } else {
                // a transport on a ride (or driving back) still belongs to its
                // home: counting it keeps the home from asking for a refill
                // every time one of its vehicles gives somebody a lift or goes
                // with a convoy; so does one that fetches supplies, tows or is towed
                if (_task in ["TRANSPORT", "RTB", "ESCORT", "RESUPPLY", "TOW"]) then {
                    _entry set ["incoming", (_entry get "incoming") + _power];
                } else {
                    // cargo only counts for the home its ride ends at
                    // (a garrison transfer), not for the town it just left
                    if (_task isEqualTo "TRANSPORTED") then {
                        private _final = _rec getOrDefault ["final", createHashMap];
                        if (_final isEqualType createHashMap && { (_final getOrDefault ["objective", ""]) isEqualTo _home }) then {
                            _entry set ["incoming", (_entry get "incoming") + _power];
                        };
                    };
                };
            };
        };
    };
} forEach _groupData;

// ------------------------------------------------------------ reinforcements
// The planner answers a threatened owned objective with REINFORCE orders
// that keep the groups' homes: count them as incoming there, so the garrison
// system does not send donors to the same threat on top. Only "incoming"
// changes: present / surplus (and canLeaveGarrison) are unaffected.
private _countedReinf = createHashMap;
{
    private _rec = _y;
    if (_rec isEqualType createHashMap) then {
        private _task = _rec getOrDefault ["task", ""];
        if (_task isEqualTo "TRANSPORTED") then {
            private _final = _rec getOrDefault ["final", createHashMap];
            _task = if (_final isEqualType createHashMap) then { _final getOrDefault ["task", ""] } else { "" };
        };
        private _objId = _rec getOrDefault ["objective", ""];
        private _grp = _rec getOrDefault ["group", grpNull];
        if (
            _task isEqualTo "REINFORCE"
            && { _objId isEqualType "" }
            && { _objId in _status }
            && { _objId isNotEqualTo (_rec getOrDefault ["home", ""]) }
            && { !isNull _grp }
            && { ({ alive _x } count (units _grp)) > 0 }
        ) then {
            private _entry = _status get _objId;
            private _power = _rec getOrDefault ["power", 0];
            if (_power isEqualType 0) then { _entry set ["incoming", (_entry get "incoming") + _power]; };
            _countedReinf set [_x, true];
        };
    };
} forEach _groupData;
{
    if (!(_x in _countedReinf) && { _y isEqualType [] } && { count _y >= 5 } && { (_y param [2, ""]) isEqualTo "REINFORCE" }) then {
        private _qObj = _y param [4, ""];
        private _rec = _groupData getOrDefault [_x, createHashMap];
        if (_qObj isEqualType "" && { _qObj in _status } && { _rec isEqualType createHashMap } && { _qObj isNotEqualTo (_rec getOrDefault ["home", ""]) }) then {
            private _grp = _rec getOrDefault ["group", grpNull];
            if (_grp isEqualType grpNull && { !isNull _grp } && { ({ alive _x } count (units _grp)) > 0 }) then {
                private _entry = _status get _qObj;
                private _power = _rec getOrDefault ["power", 0];
                if (_power isEqualType 0) then { _entry set ["incoming", (_entry get "incoming") + _power]; };
            };
        };
    };
} forEach _queued;

// ------------------------------------------------------------ just taken, its garrison is named
// (AIC_fnc_settleIn: that is what it wants for now, everybody else there is surplus)
{
    if (!((_objById get _x) getOrDefault ["settleFree", false]) || { (_y get "secondLine") > 0 }) then { continue };
    private _named = 0;
    {
        private _rec = _groupData getOrDefault [hashValue _x, createHashMap];
        if ((_rec getOrDefault ["settles", -1]) > time) then { _named = _named + (_rec getOrDefault ["power", 0]) };
    } forEach (_y get "groups");
    _y set ["desired", (_y get "desired") min _named];
} forEach _status;

// ------------------------------------------------------------ in whole squads
// (a small army: two squads of 12 for a guard of 14, and neither could ever go)
{
    if (!("whole" in _y) || { (_y get "secondLine") > 0 }) then { continue };
    private _powers = (values (_guards getOrDefault [_x, createHashMap])) apply { _x select 1 };
    _powers sort false;
    private _stay = 0;
    {
        if ((_stay + _x) <= (_y get "desired")) then { _stay = _stay + _x };
    } forEach _powers;
    // (a hair less, or the sum of the others is not enough for the last one)
    if (_stay > 0) then { _y set ["desired", _stay - 0.01] };
} forEach _status;

// ------------------------------------------------------------ surplus
{
    _y set ["surplus", (_y get "present") - (_y get "desired")];
} forEach _status;

// ------------------------------------------------------------ what each garrison had when its fight began
// (for the day it is lost): the squads that were there when it was strongest, without those that
// have left on an order since
{
    private _id = _x;
    private _obj = _objById get _id;
    private _here = _guards getOrDefault [_id, createHashMap];
    private _was = _obj getOrDefault ["guardWas", createHashMap];
    if ((_y get "threat") > 0) then { _obj set ["fightTime", time]; };
    private _most = 0;
    {
        (_was get _x) params ["_grp", "_power"];
        // (broken, and on its way back to a base that is its home now, AIC_fnc_recoverCycle: counts like a dead one)
        if (!(_x in _here) && { count ((_groupData getOrDefault [_x, createHashMap]) getOrDefault ["recover", createHashMap]) > 0 }) then {
            _was set [_x, [grpNull, _power]];
            _most = _most + _power;
            continue;
        };
        private _left = !(_x in _here) && { !isNull _grp } && { ((units _grp) findIf { alive _x }) >= 0 } && {
            private _rec = _groupData getOrDefault [_x, createHashMap];
            (_rec getOrDefault ["home", ""]) isNotEqualTo _id
            || { (_rec getOrDefault ["task", ""]) in ["ATTACK", "REINFORCE", "RECON", "SUPPORT", "FEINT", "PURSUE", "TRANSPORTED"] && { (_rec getOrDefault ["objective", ""]) isNotEqualTo _id } }
            || { ((_queued getOrDefault [_x, []]) param [2, ""]) in ["ATTACK", "RECON"] }
        };
        if (_left) then { _was deleteAt _x } else { _most = _most + _power };
    } forEach (keys _was);
    if ((_y get "present") >= _most || { (time - (_obj getOrDefault ["fightTime", -1e6])) > AIC_GUARD_REST }) then {
        _was = _here;
        _most = _y get "present";
    };
    _obj set ["guardWas", _was];
    _obj set ["guardMost", _most];
} forEach _status;

_cmd set ["garrisons", _status];

if (!isNil "AIC_ns" && { AIC_ns getOrDefault ["debug", false] isEqualTo true }) then {
    ["garrisonStatus: %1 %2", [
        _side,
        (keys _status) apply {
            private _e = _status get _x;
            format ["%1 %2/%3", _x, round (_e get "present"), round (_e get "desired")]
        }
    ]] call AIC_fnc_log;
};

_status
