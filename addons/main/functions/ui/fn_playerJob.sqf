/*
    Function: AIC_fnc_playerJob

    Description:
        A player who leads a squad asks the commander of his side what it can
        do ("What can my squad do?" in the support menu, keys 0-8; setting
        "playerJobs"). He gets the most useful job near him (AIC_fnc_findJob)
        as a task of his squad on the map; AIC_fnc_playerJobCycle sees to it
        from there. Asked again while he has one, he gets another place, and
        the first task is cancelled; if there is no other he keeps it. Nobody
        has to do it. A squad the commander gives orders to (setting
        "excludePlayerGroups" off) gets no job. One question
        in AIC_JOB_ASK s for each squad. Called on the server by his machine; only for a unit of
        that machine.
        Commander key "playerJobs": hashValue group -> HashMap "group",
        "task", "kind", "id" (objective), "there" (s at the place), "last"
        (when that was counted), "calm" (since when nobody attacks it),
        "to" (where the task is), "phase" (of an attack, AIC_fnc_attackMeet).
        Group variable "AIC_jobAsked": when it asked last.

    Parameters:
        0: OBJECT - the player's unit

    Returns:
        STRING - "" when he has got a job, else the reason why not

    Example:
        [player] remoteExecCall ["AIC_fnc_playerJob", 2];
*/

#include "\z\aic\addons\main\script_component.hpp"

params [["_unit", objNull, [objNull]]];

if (!isServer || { isNil "AIC_ns" } || { isNull _unit } || { !alive _unit }) exitWith { "no unit" };
if (isMultiplayer && { isRemoteExecuted } && { (owner _unit) != remoteExecutedOwner }) exitWith { "not his own unit" };

private _group = group _unit;
private _cmd = (AIC_ns get "commanders") getOrDefault [side _group, createHashMap];
private _key = hashValue _group;
private _jobs = if (count _cmd > 0) then { _cmd getOrDefault ["playerJobs", createHashMap, true] } else { createHashMap };
private _had = _jobs getOrDefault [_key, createHashMap];
private _text = "";
private _why = call {
    if (count _cmd == 0 || { ([_cmd, "playerJobs"] call AIC_fnc_getSetting) isNotEqualTo true }) exitWith { "nobody has a job for you" };
    if ((leader _group) isNotEqualTo _unit) exitWith { "only the leader of a squad can ask" };
    if (_key in (_cmd getOrDefault ["groupData", createHashMap])) exitWith { "your squad has its orders already" };
    if ((time - (_group getVariable ["AIC_jobAsked", -1e6])) < AIC_JOB_ASK) exitWith { "one moment" };
    _group setVariable ["AIC_jobAsked", time];
    private _job = [_cmd, getPosATL _unit, _had getOrDefault ["id", ""]] call AIC_fnc_findJob;
    if (_job isEqualTo []) exitWith { ["nothing to do near you at the moment, go where you like", "there is no other job, stay with the one you have"] select (count _had > 0) };
    _job params ["_kind", "_obj", "_to", "_what"];
    _text = _what;
    if (count _had > 0) then { [_had get "task", "CANCELED", false] call BIS_fnc_taskSetState; };
    private _n = (AIC_ns getOrDefault ["playerTaskN", 0]) + 1;
    AIC_ns set ["playerTaskN", _n];
    private _task = format ["AIC_job_%1", _n];
    private _name = _obj getOrDefault ["name", _obj get "id"];
    private _i = ["HELP", "ATTACK", "HOLD", "LOOK"] find _kind;
    private _title = format [["Help %1", "Attack %1", "Hold %1", "Look at %1"] select _i, _name];
    [_group, _task, [_what, _title, ""], _to, "ASSIGNED", 1, true, ["defend", "attack", "defend", "scout"] select _i] call BIS_fnc_taskCreate;
    _jobs set [_key, createHashMapFromArray [
        ["group", _group], ["task", _task], ["kind", _kind], ["id", _obj get "id"], ["there", 0], ["last", time], ["seen", time], ["calm", -1],
        ["to", _to], ["phase", if (_kind isEqualTo "ATTACK") then { ([_cmd, _obj get "id"] call AIC_fnc_attackMeet) select 0 } else { "" }]
    ]];
    ["%1: %2 asks what to do: %3 '%4'", [_cmd get "side", groupId _group, _kind, _name]] call AIC_fnc_log;
    ""
};
if (isPlayer _unit) then {
    (format ["[AIC] %1", [_text, _why + "."] select (_why isNotEqualTo "")]) remoteExec ["systemChat", _unit];
};
_why
