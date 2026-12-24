/*
    Function: AIC_fnc_backToFight

    Description:
        Need a broken squad that has gathered at its rally spot go home at all
        (setting "backInTheFight", called by AIC_fnc_recoverCycle for a squad
        in phase WAIT)? Not when
          - the place it fell back from (recover "from", AIC_fnc_updateGroups)
            is ours now and nobody attacks it (AIC_fnc_placeAttacked), and its
            other half is there (same "teamId", AIC_fnc_splitGroup) or it is
            fit itself: it goes there, and AIC_fnc_teamCycle makes one squad of
            the two halves ("rejoin", "backTo");
          - it is fit again: AIC_FIT_SHARE of its men and AIC_FIT_MEN at least,
            mostly because others have joined it (AIC_fnc_joinRemnants), and
            its morale is above the break line. In a place of ours it stays as
            garrison. Elsewhere it stays where it is with recover "fit", and
            the planner may use it (AIC_fnc_availableGroups), but not for the
            assault it broke in as long as that goes on
            (AIC_fnc_allocateForces; record "brokeIn" once the recovery is
            over); a shaken one gets no attack anyway.
        Never before its "brokenUntil" is over. From then on a fit squad waits
        AIC_FIT_WAIT s for one or the other, then it goes home as before; one that is not fit
        goes home at once while its place is attacked. Not for a crew without its
        vehicle, nor for a squad that was relieved (no "from").

    Parameters:
        0: HASHMAP - commander
        1: HASHMAP - group record of the waiting squad

    Returns:
        NUMBER - 0: it goes home, 1: it stays here for now, 2: it has gone back,
                 the recovery is over

    Example:
        if (([_cmd, _rec] call AIC_fnc_backToFight) > 0) then { continue };
*/

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_rec", createHashMap, [createHashMap]]];

private _rc = _rec getOrDefault ["recover", createHashMap];
if (!isServer || { !("from" in _rc) } || { "crewLost" in _rec } || { !(([_cmd, "backInTheFight"] call AIC_fnc_getSetting) isEqualTo true) }) exitWith { 0 };
private _group = _rec getOrDefault ["group", grpNull];
private _side = _cmd getOrDefault ["side", sideUnknown];
private _men = [_rec] call AIC_fnc_squadSize;
private _full = round (_rec getOrDefault ["initialSize", _men]);
private _fit = _men >= AIC_FIT_MEN && { _men >= AIC_FIT_SHARE * _full };

// --- the place it fell back from, ours now
private _team = _rec getOrDefault ["teamId", 0];
private _halves = if (_team > 0) then {
    (values (_cmd getOrDefault ["groupData", createHashMap])) select {
        _x isEqualType createHashMap
        && { (_x getOrDefault ["teamId", 0]) == _team }
        && { (_x getOrDefault ["group", grpNull]) isNotEqualTo _group }
        && { count (_x getOrDefault ["recover", createHashMap]) == 0 }
        && { (_x getOrDefault ["brokenUntil", -1]) <= time }
        && { (_x getOrDefault ["task", ""]) in ["DEFEND", "PATROL", "IDLE", "ATTACK"] }
        && { !isNull ([_x getOrDefault ["group", grpNull], false] call AIC_fnc_groupLeader) }
    }
} else { [] };
private _goal = createHashMap;
private _half = grpNull;
private _foughtOver = "";
private _whyNot = []; // [place of ours it does not go to, reason]
{
    private _id = _x select 0;
    private _obj = [_cmd, _id] call AIC_fnc_getObjective;
    if (count _obj == 0 || { (_obj getOrDefault ["owner", sideUnknown]) isNotEqualTo _side } || { (_obj getOrDefault ["givenUntil", -1]) > time }) then { continue };
    private _reach = 2 * (_obj getOrDefault ["radius", 300]);
    private _i = _halves findIf {
        (_x getOrDefault ["objective", ""]) isEqualTo _id
        && { (([_x get "group", false] call AIC_fnc_groupLeader) distance2D (_obj get "pos")) < _reach }
    };
    if (_i < 0 && { !_fit }) then { _whyNot = [_id, "few"]; continue };
    if ([_cmd, _id] call AIC_fnc_placeAttacked) then { _foughtOver = _id; _whyNot = [_id, "attacked"]; continue };
    _goal = _obj;
    if (_i >= 0) exitWith { _half = (_halves select _i) get "group" };
} forEach (_rc get "from");

// why it does not go to a place that is ours now, once per squad (log only; a
// fit one is asked when its time after the break is over, it stays till then)
if (count _goal == 0 && { _whyNot isNotEqualTo [] } && { !("whyNot" in _rc) } && { !_fit || { (_rec getOrDefault ["brokenUntil", -1]) <= time } }) then {
    _whyNot params ["_id", "_reason"];
    _rc set ["whyNot", _reason];
    private _text = "it is attacked";
    if (_reason isEqualTo "few") then {
        // what has become of the other half
        private _others = if (_team > 0) then {
            (values (_cmd getOrDefault ["groupData", createHashMap])) select {
                _x isEqualType createHashMap && { (_x getOrDefault ["teamId", 0]) == _team } && { (_x getOrDefault ["group", grpNull]) isNotEqualTo _group }
                && { ([_x] call AIC_fnc_squadSize) > 0 }
            }
        } else { [] };
        private _where = _others apply {
            format ["%1 with %2 men %3", groupId (_x getOrDefault ["group", grpNull]), [_x] call AIC_fnc_squadSize, switch (true) do {
                case (count (_x getOrDefault ["recover", createHashMap]) > 0): { "falls back too" };
                case ((_x getOrDefault ["brokenUntil", -1]) > time): { "is broken" };
                case ((_x getOrDefault ["objective", ""]) isNotEqualTo _id): { format ["is on %1 '%2'", _x getOrDefault ["task", ""], _x getOrDefault ["objective", ""]] };
                default { "is not there yet" };
            }]
        };
        _text = format ["too few men, and nobody of its other half is there (%1)%2",
            if (_team <= 0) then { "it has none" } else { if (_where isEqualTo []) then { "nobody is left of it" } else { _where joinString ", " } },
            ["", ", and it is attacked"] select ([_cmd, _id] call AIC_fnc_placeAttacked)
        ];
    };
    ["recover: %1 group %2 (%3 of %4 men) does not go to '%5', which is ours now: %6", [_side, groupId _group, _men, _full, _id, _text]] call AIC_fnc_log;
};
// (too few men and nowhere to go: they need new ones, and may still go there while they wait for a ride)
if (count _goal == 0 && { !_fit }) exitWith {
    { _rc deleteAt _x } forEach ["fit", "fitSince", "fitLate"]; // (it was fit, and has lost men here)
    0
};
// (so long nobody counts on it: AIC_fnc_availableGroups)
if ((_rec getOrDefault ["brokenUntil", -1]) > time) exitWith { 1 };
if !("fitSince" in _rc) then { _rc set ["fitSince", time] };

if (count _goal > 0) exitWith {
    private _id = _goal get "id";
    if !([_cmd, _group, "DEFEND", _goal get "pos", _id, true] call AIC_fnc_issueOrder) exitWith { 1 };
    _rec set ["brokeIn", +(_rc get "from")]; // (men who joined it may have broken in another assault)
    _rec deleteAt "recover";
    _rec set ["home", _id];
    _rec set ["homeTime", time];
    if (!isNull _half) then {
        _rec set ["rejoin", true];
        _rec set ["backTo", [_id, time]]; // (AIC_fnc_allocateRetreats lets it go there, few as they are)
    };
    ["recover: %1 group %2 (%3 of %4 men) goes to '%5', which is ours now%6", [
        _side, groupId _group, _men, _full, _id,
        if (isNull _half) then { "" } else { format [": its other half %1 is there", groupId _half] }
    ]] call AIC_fnc_log;
    2
};

private _shaken = (([_cmd, "useMorale"] call AIC_fnc_getSetting) isEqualTo true) && { (_rec getOrDefault ["morale", 1]) < AIC_MORALE_BREAK };
if (_fit && { !_shaken }) then {
    private _place = _rc getOrDefault ["place", ""];
    if (_place isNotEqualTo "" && { (([_cmd, _place] call AIC_fnc_getObjective) getOrDefault ["owner", sideUnknown]) isEqualTo _side }) exitWith {
        // in a place of ours: its garrison now
        _rec set ["brokeIn", +(_rc get "from")];
        _rec deleteAt "recover";
        _rec set ["home", _place];
        _rec set ["homeTime", time];
        ["recover: %1 group %2 is fit again (%3 of %4 men), stays at '%5'", [_side, groupId _group, _men, _full, _place]] call AIC_fnc_log;
    };
    if ("fit" in _rc) exitWith {};
    _rc set ["fit", true];
    ["recover: %1 group %2 is fit again at %3 (%4 of %5 men), free for new orders", [
        _side, groupId _group, mapGridPosition (_rc get "spot"), _men, _full
    ]] call AIC_fnc_log;
};
if !("recover" in _rec) exitWith { 2 };
if (_shaken) then { _rc deleteAt "fit" };
// (not one whose order is on its way: AIC_fnc_queueOrder)
private _late = (time - (_rc get "fitSince")) > AIC_FIT_WAIT && { !((hashValue _group) in ([_cmd] call AIC_fnc_queuedGroups)) };
if (_late && { !("fitLate" in _rc) }) then {
    _rc set ["fitLate", true];
    ["recover: %1 group %2 (%3 of %4 men) has waited %5 s for something to do%6, goes home", [
        _side, groupId _group, _men, _full, round (time - (_rc get "fitSince")),
        if (_foughtOver isEqualTo "") then { "" } else { format [", '%1' is still fought over", _foughtOver] }
    ]] call AIC_fnc_log;
};
parseNumber !_late
