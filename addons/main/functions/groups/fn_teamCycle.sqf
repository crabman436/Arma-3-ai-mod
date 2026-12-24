/*
 * Name: AIC_fnc_teamCycle
 * Description:
 *   Puts squads back together (server only, setting "dynamicSquads").
 *   Teams of one squad (same "teamId", AIC_fnc_splitGroup) merge into the
 *   biggest of them once nobody is on a ride or in a fight (60 s without
 *   contact), they have the same task and objective, their leaders are
 *   within AIC_TEAM_MERGE_RADIUS (men who were sent out, as lookouts or to an
 *   ambush, or left behind by a ride, record "rejoin": anywhere in the same
 *   place), and they have been apart for at least
 *   AIC_TEAM_MIN_APART seconds, so a flank can develop. Setting "wholeSquads":
 *   teams in a place of ours that was taken more than AIC_TEAM_TAKEN_APART s
 *   ago need no flank any more. They merge from anywhere in it (2 x its
 *   radius), also when one of them still walks in (ATTACK) and the other
 *   holds it already (DEFEND), so that the next attack finds whole squads. The
 *   one with an order that waits in the queue takes the others in, else one that
 *   holds the place; not two with different orders, nor one of the operation's
 *   reserve with one that is not. Teams that never meet
 *   stop being teams AIC_TEAM_LIFETIME seconds after their last ride, and go
 *   on as ordinary groups (with "rejoin" not before they have arrived). Teams
 *   that are parked or stored (AIC_fnc_cacheGroup) are woken for it. A group
 *   on DEFEND that takes anybody in takes its positions again, so everybody
 *   gets a place.
 *   Remnants: an infantry group shot down to AIC_REMNANT_SIZE men or fewer
 *   (from at least 4, so sniper and AT pairs are left alone) joins the
 *   nearest infantry group with room (AIC_SQUAD_MAX_SIZE) within
 *   AIC_REMNANT_JOIN_RADIUS.
 *   Groups flagged "AIC_exclude" / "AIC_noSplit" / "AIC_hold" and groups with anybody in a
 *   vehicle never take part (a team may have men at static weapons), nor do
 *   parked groups with a remnant, nor groups on their way to a headless client or
 *   back (AIC_fnc_ownerMoves). A group left empty is deleted by its "Empty"
 *   handler.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   NUMBER - number of merges
 *
 * Example:
 *   [_cmd] call AIC_fnc_teamCycle;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer) exitWith {0};
if (count _cmd == 0) exitWith {0};
if !(([_cmd, "dynamicSquads"] call AIC_fnc_getSetting) isEqualTo true) exitWith {0};

private _groupData = _cmd getOrDefault ["groupData", createHashMap];
if !(_groupData isEqualType createHashMap) exitWith {0};
private _side = _cmd getOrDefault ["side", sideUnknown];
private _whole = ([_cmd, "wholeSquads"] call AIC_fnc_getSetting) isEqualTo true;
private _queued = if (_whole) then {[_cmd] call AIC_fnc_queuedGroups} else {createHashMap};
// the order that waits for a team: [task, objective], [] without one
private _fnc_waits = {
    private _q = _queued getOrDefault [hashValue (_this get "group"), []];
    if (count _q >= 5) then {[_q select 2, _q select 4]} else {[]}
};
// the place just taken that a team is in or walks into (setting "wholeSquads"), "" if none
private _fnc_tookPlace = {
    if (!_whole || {!((_this getOrDefault ["task", ""]) in ["ATTACK", "DEFEND", "PATROL", "IDLE"])}) exitWith {""};
    private _o = [_cmd, _this getOrDefault ["objective", ""]] call AIC_fnc_getObjective;
    private _since = time - (_o getOrDefault ["takenTime", -1e6]);
    if ((_o getOrDefault ["owner", sideUnknown]) isEqualTo _side && {_since > AIC_TEAM_TAKEN_APART} && {_since < AIC_TEAM_LIFETIME}) then {_o get "id"} else {""}
};

private _sizes = createHashMap;
private _freeMap = createHashMap;

// free to merge: infantry on foot (or at a static weapon), under command, not fighting
// groups with a place in an assault (support by fire, assault, reserve):
// their lanes lie closer than the merge radius, they stay apart
private _assaultGroups = createHashMap;
{
    if (_y isEqualType createHashMap) then {
        private _roles = _y getOrDefault ["roles", createHashMap];
        if (_roles isEqualType createHashMap) then { { _assaultGroups set [_x, true]; } forEach (keys _roles); };
    };
} forEach (_cmd getOrDefault ["assaults", createHashMap]);
private _fnc_free = {
    params ["_r"];
    private _grp = _r get "group";
    private _gKey = hashValue _grp;
    if (_gKey in _freeMap) exitWith { _freeMap get _gKey };
    private _engaged = _r getOrDefault ["lastEngaged", -1e6];
    private _recover = _r getOrDefault ["recover", createHashMap];
    private _brokenUntil = _r getOrDefault ["brokenUntil", -1];
    // (a group emptied by a merge, perhaps still listing its men while the
    // join travels to a headless client)
    private _res = !((_r getOrDefault ["merged", false]) isEqualTo true)
        // (half of its men would stay behind on the machine it leaves)
        && {!([_r] call AIC_fnc_ownerMoves)}
        && {!((_r getOrDefault ["staged", false]) isEqualTo true)}
        && {!(_gKey in _assaultGroups)}
        && {(_r getOrDefault ["type", ""]) isEqualTo "INF"}
        && {!((_r getOrDefault ["task", ""]) in ["TRANSPORT", "TRANSPORTED", "RETREAT", "RTB", "SUPPLY", "RESUPPLY", "TOW", "SUPPORT", "AMBUSH", "FEINT", "COVER", "SEARCH", "ESCORT", "LOOKOUT", "STAFF", "PURSUE", "CLEAR"])}
        && {!(_recover isEqualType createHashMap && {count _recover > 0})}
        && {!(_brokenUntil isEqualType 0 && {_brokenUntil > time})}
        && {!(_grp getVariable ["AIC_exclude", false])}
        && {!(_grp getVariable ["AIC_noSplit", false])}
        && {!(_grp getVariable ["AIC_hold", false])}
        && {!(_engaged isEqualType 0) || {(time - _engaged) > 60}}
        && {((units _grp) findIf {isPlayer _x || {alive _x && {!isNull objectParent _x} && {!((objectParent _x) isKindOf "StaticWeapon")}}}) < 0};
    _freeMap set [_gKey, _res];
    _res
};

private _fnc_merge = {
    params ["_from", "_to", ["_deferDefend", false, [false]], ["_isRemnant", false, [false]]];
    private _fromGrp = _from get "group";
    private _toGrp = _to get "group";
    _freeMap deleteAt (hashValue _fromGrp);
    _freeMap deleteAt (hashValue _toGrp);
    private _units = (units _fromGrp) select {alive _x};
    if (_units isEqualTo []) exitWith {false};
    // the emptied group is no loss (AIC_fnc_groupEvent "Empty")
    _from set ["merged", true];
    [_fromGrp] call AIC_fnc_clearWaypoints;
    private _marching = _toGrp getVariable ["AIC_marching", false];
    if (!_marching && {_fromGrp getVariable ["AIC_marching", false]}) then {
        [_fromGrp, false] call AIC_fnc_setMarch;
    };
    [_units, "joinSilent", _toGrp] call AIC_fnc_do;
    private _toLdr = [_toGrp, false] call AIC_fnc_groupLeader;
    if (!isNull _toLdr) then {
        [_units, "doFollow", _toLdr] call AIC_fnc_do;
    };
    // the newcomers take the state of the group they join: snapshot and disable
    // AUTOCOMBAT on their owning machine without toggling existing _toGrp units
    if (_marching) then {
        [_units, "batch", [["marchAutoCombat", true]]] call AIC_fnc_do;
    };
    private _toInit = _to getOrDefault ["initialSize", 1];
    if (_isRemnant) then {
        private _toNow = (_sizes getOrDefault [hashValue _toGrp, { alive _x } count (units _toGrp)]) + (count _units);
        _to set ["initialSize", _toInit max _toNow];
    } else {
        _to set ["initialSize", _toInit + (_from getOrDefault ["initialSize", count _units])];
    };
    _from set ["teamId", 0];
    _from deleteAt "rejoin";
    // positions again, so the newcomers get one as well (team merges defer this once per squad)
    if (!_deferDefend && { (_to getOrDefault ["task", ""]) isEqualTo "DEFEND" }) then {
        [_cmd, _toGrp, "DEFEND", _to getOrDefault ["taskPos", []], _to getOrDefault ["objective", ""], true] call AIC_fnc_issueOrder;
    };
    true
};

private _records = [];
{
    if (_x isEqualType createHashMap) then {
        private _g = _x getOrDefault ["group", grpNull];
        if (_g isEqualType grpNull && {!isNull _g}) then {
            private _sz = [_x] call AIC_fnc_squadSize;
            if (_sz > 0) then {
                _sizes set [hashValue _g, _sz];
                _records pushBack _x;
            };
        };
    };
} forEach (values _groupData);

private _merges = 0;
// groups touched by an async joinSilent this cycle (teams or remnants) must not
// be merged again in remnants while HC unit counts are stale
private _used = createHashMap;

// ------------------------------------------------------------ teams
private _back = ([_cmd, "backInTheFight"] call AIC_fnc_getSetting) isEqualTo true;
private _teams = createHashMap;
{
    private _id = _x getOrDefault ["teamId", 0];
    if (_id > 0) then {
        private _list = _teams getOrDefault [_id, []];
        _list pushBack _x;
        _teams set [_id, _list];
    };
} forEach _records;

{
    private _list = _y;
    // the last team standing is an ordinary group again
    if (count _list < 2) then {
        (_list select 0) set ["teamId", 0];
        (_list select 0) deleteAt "rejoin";
        continue;
    };
    // the clock starts when the last ride has ended
    // (or before the men sent out are back: lookouts, an ambush, mines being cleared, a hunt)
    // (or while one of them recovers and may come back: AIC_fnc_backToFight)
    private _away = (_list findIf {(_x getOrDefault ["task", ""]) in ["LOOKOUT", "STAFF", "AMBUSH", "CLEAR", "PURSUE"]}) >= 0;
    private _waits = _back && {(_list findIf {"from" in (_x getOrDefault ["recover", createHashMap])}) >= 0};
    if (_away || {_waits && {({count (_x getOrDefault ["recover", createHashMap]) == 0} count _list) < 2}} || {(_list findIf {(_x getOrDefault ["task", ""]) in ["TRANSPORT", "TRANSPORTED"]}) >= 0}) then {
        {
            _x set ["teamTime", time];
            if (_away) then {_x set ["rejoin", true]};
        } forEach _list;
        continue;
    };

    // the biggest team takes the others in (before it one that is named as the garrison of a place
    // just taken, AIC_fnc_settleIn: its men are to stay)
    private _lead = _list select 0;
    private _leadSize = -1;
    {
        private _sz = (_sizes get (hashValue (_x get "group"))) + ([0, 1000] select ("settles" in _x));
        if (_sz > _leadSize) then { _lead = _x; _leadSize = _sz; };
    } forEach _list;
    // (in a place just taken: one of its garrison; else one whose next order waits, the order would be lost with its
    // group; else one that holds the place, not one that still walks in)
    private _took = "";
    if (_whole) then {
        private _in = _list apply {_x call _fnc_tookPlace};
        private _i = _in findIf {private _p = _x; _p isNotEqualTo "" && {({_x isEqualTo _p} count _in) > 1}};
        if (_i < 0) exitWith {};
        _took = _in select _i;
        private _rank = [];
        {
            if ((_in select _forEachIndex) isEqualTo _took && {[_x] call _fnc_free}) then {
                _rank pushBack [parseNumber ("settles" in _x), parseNumber ((_x call _fnc_waits) isNotEqualTo []), parseNumber ((_x get "task") isNotEqualTo "ATTACK"), _sizes get (hashValue (_x get "group")), _forEachIndex];
            };
        } forEach _list;
        if (_rank isEqualTo []) exitWith {_took = ""};
        _rank sort false;
        _lead = _list select ((_rank select 0) select 4);
    };

    // a pincer keeps its arms until the place is taken: teams attacking an
    // objective that is not ours yet are not folded back into one body
    if ((_lead getOrDefault ["task", ""]) isEqualTo "ATTACK" && {(_lead getOrDefault ["objective", ""]) isNotEqualTo ""}) then {
        private _o = [_cmd, _lead getOrDefault ["objective", ""]] call AIC_fnc_getObjective;
        if (count _o > 0 && {!((_o getOrDefault ["owner", sideUnknown]) isEqualTo _side)}) then {
            {_x set ["teamTime", time]} forEach _list;
            continue;
        };
    };

    private _leadGrp = _lead get "group";
    // (sent out, or left behind by a ride)
    private _rejoin = (_list findIf {_x getOrDefault ["rejoin", false]}) >= 0;
    private _leadKey = hashValue _leadGrp;
    private _joined = 0;
    private _leadLdr = [_leadGrp, false] call AIC_fnc_groupLeader;
    if ([_lead] call _fnc_free && { !isNull _leadLdr }) then {
        private _leadTask = _lead getOrDefault ["task", ""];
        private _leadObj = _lead getOrDefault ["objective", ""];
        private _leadPos = getPosATL _leadLdr;
        private _leadOwner = groupOwner _leadGrp;
        // these go back to their squad wherever it stands in the place
        private _reach = AIC_TEAM_MERGE_RADIUS;
        if (_rejoin && {_leadObj isNotEqualTo ""}) then {
            _reach = _reach max (2 * (([_cmd, _leadObj] call AIC_fnc_getObjective) getOrDefault ["radius", 0]));
        };
        private _tookReach = if (_took isNotEqualTo "") then {_reach max (2 * (([_cmd, _took] call AIC_fnc_getObjective) getOrDefault ["radius", 0]))} else {0};
        {
            private _rec = _x;
            private _rGrp = _rec get "group";
            private _rLdr = if (_rGrp isNotEqualTo _leadGrp) then { [_rGrp, false] call AIC_fnc_groupLeader } else { objNull };
            if (
                _rGrp isNotEqualTo _leadGrp
                && {!isNull _rLdr}
                && {[_rec] call _fnc_free}
                && {(_rec getOrDefault ["objective", ""]) isEqualTo _leadObj}
                && {
                    ((time - (_rec getOrDefault ["teamTime", time])) > AIC_TEAM_MIN_APART
                        && {(_rec getOrDefault ["task", ""]) isEqualTo _leadTask}
                        && {(_rLdr distance2D _leadPos) < _reach})
                    || {_took isNotEqualTo "" && {(_rec call _fnc_tookPlace) isEqualTo _took}
                        && {(_rLdr distance2D _leadPos) < _tookReach}
                        && {(_rec call _fnc_waits) in [[], _lead call _fnc_waits]}
                        && {((_rec getOrDefault ["opReserve", false]) isEqualTo true) isEqualTo ((_lead getOrDefault ["opReserve", false]) isEqualTo true)}}
                }
            ) then {
                // both on the same machine (server or one headless client); a stored squad
                // stays on the server, so its men are called there (AIC_fnc_callHome)
                if ((groupOwner _rGrp) isNotEqualTo _leadOwner) exitWith {
                    if ((_lead getOrDefault ["cache", []]) isNotEqualTo []) then {[_rec, 120] call AIC_fnc_callHome};
                };
                // (parked or stored, AIC_fnc_cacheGroup: awake, with all their men)
                {[_cmd, _x, false] call AIC_fnc_setGroupSim} forEach [_leadGrp, _rGrp];
                if ([_rec, _lead, true] call _fnc_merge) then {
                    // (what one of them was told is the squad's now, and so is the end of the time it holds the
                    // place: the earlier one. A lead that holds nothing does not begin to: the plan would leave it
                    // out, and the order that waits for it would be dropped)
                    if (_took isNotEqualTo "") then {
                        private _told = _rec getOrDefault ["briefed", []];
                        private _own = _lead getOrDefault ["briefed", []];
                        if (_told isNotEqualTo [] && {_own isEqualTo [] || {(_told select 1) < (_own select 1)}}) then {_lead set ["briefed", _told]};
                        private _until = _rec getOrDefault ["consolidateUntil", -1];
                        private _holds = _lead getOrDefault ["consolidateUntil", -1];
                        if (_until > 0 && {_holds > 0} && {_until < _holds}) then {_lead set ["consolidateUntil", _until]};
                    };
                    _used set [hashValue _rGrp, true];
                    _used set [_leadKey, true];
                    _joined = _joined + 1;
                };
            };
        } forEach _list;
    };
    if (_joined > 0) then {
        // re-issue DEFEND once after all merging teams have joined _lead
        if ((_lead getOrDefault ["task", ""]) isEqualTo "DEFEND") then {
            [_cmd, _leadGrp, "DEFEND", _lead getOrDefault ["taskPos", []], _lead getOrDefault ["objective", ""], true] call AIC_fnc_issueOrder;
        };
        _merges = _merges + _joined;
        ["%1: squad %2 is back together (%3 teams joined)", [_side, groupId _leadGrp, _joined]] call AIC_fnc_log;
        if (({(_x getOrDefault ["teamId", 0]) > 0} count _list) < 2) then {
            _lead set ["teamId", 0];
            _lead deleteAt "rejoin";
        };
    };

    // (whoever is still walking home to his squad is waited for)
    if (!_waits && {(time - (_lead getOrDefault ["teamTime", time])) > AIC_TEAM_LIFETIME}
        && {!_rejoin || {(_list findIf {(_x get "group") getVariable ["AIC_marching", false]}) < 0}}) then {
        {
            _x set ["teamId", 0];
            _x deleteAt "rejoin";
        } forEach _list;
    };
} forEach _teams;

// ------------------------------------------------------------ remnants
// precompute free eligibility, size, task/objective, leader pos, and owner once
private _remnantPool = [];
{
    private _grp = _x get "group";
    private _key = hashValue _grp;
    if (!(_key in _used) && { !dynamicSimulationEnabled _grp } && { ((units _grp) findIf { alive _x && { !isNull objectParent _x } }) < 0 } && { [_x] call _fnc_free }) then {
        private _sz = _sizes get _key;
        private _gLdr = [_grp, false] call AIC_fnc_groupLeader;
        if (_sz < AIC_SQUAD_MAX_SIZE && { !isNull _gLdr }) then {
            _remnantPool pushBack [
                _x,
                _grp,
                _key,
                _sz,
                _x getOrDefault ["task", "IDLE"],
                _x getOrDefault ["objective", ""],
                getPosATL _gLdr,
                groupOwner _grp
            ];
        };
    };
} forEach _records;

{
    _x params ["_rec", "_grp", "_key", "_size", "_rTask", "_rObj", "_rPos", "_rOwner"];
    if (
        _size > AIC_REMNANT_SIZE
        || {(_rec getOrDefault ["initialSize", 0]) < 4}
        || {(_rec getOrDefault ["teamId", 0]) > 0}
        || {_key in _used}
    ) then {continue};

    private _best = createHashMap;
    private _bestKey = "";
    private _bestScore = 1e9;
    {
        _x params ["_other", "_oGrp", "_oKey", "_oSize", "_oTask", "_oObj", "_oPos", "_oOwner"];
        private _d = _oPos distance2D _rPos;
        if (
            _oGrp isNotEqualTo _grp
            && {!(_oKey in _used)}
            && {(_oSize + _size) <= AIC_SQUAD_MAX_SIZE}
            && {_oOwner isEqualTo _rOwner}
            && {_d < AIC_REMNANT_JOIN_RADIUS}
            && {
                (_rTask isEqualTo _oTask && {_rObj isEqualTo _oObj})
                || {_rObj isNotEqualTo "" && {_rObj isEqualTo _oObj} && {_rTask in ["DEFEND", "PATROL"]} && {_oTask in ["DEFEND", "PATROL"]}}
                || {_rTask isEqualTo "IDLE" && {_oTask in ["DEFEND", "PATROL", "REINFORCE"]} && {_rObj in ["", _oObj]}}
            }
        ) then {
            private _oInit = (_other getOrDefault ["initialSize", _oSize]) max 1;
            private _isDepleted = _oSize < _oInit;
            private _isDef = _oTask isEqualTo "DEFEND";
            private _oMorale = _other getOrDefault ["morale", 1];
            private _isShaky = _oMorale isEqualType 0 && { _oMorale < AIC_MORALE_SHAKY };
            private _score = _d - ([0, 60] select _isDepleted) - ([0, 40] select _isDef) + ([0, 80] select _isShaky);
            if (_score < _bestScore) then {
                _bestScore = _score;
                _best = _other;
                _bestKey = _oKey;
            };
        };
    } forEach _remnantPool;
    if (count _best == 0) then {continue};

    private _toGrp = _best get "group";
    if ([_rec, _best, false, true] call _fnc_merge) then {
        _used set [_key, true];
        _used set [_bestKey, true];
        _merges = _merges + 1;
        ["%1: remnant of group %2 (%3 units) joins group %4", [_side, groupId _grp, _size, groupId _toGrp]] call AIC_fnc_log;
    };
} forEach _remnantPool;

_merges
