/*
    Function: AIC_fnc_playerJobCycle

    Description:
        The jobs players' squads have asked for (AIC_fnc_playerJob, commander
        key "playerJobs"): each task ends when its job is over.
          "HELP"   - done when nobody has attacked the place for AIC_JOB_CALM
                     s, if they came to it, else cancelled; failed when the
                     enemy has taken it
          "ATTACK" - done when the place is ours; cancelled when the attack
                     goes elsewhere. The task moves to the assembly area as
                     soon as there is one, and to the place when the attack
                     sets out (AIC_fnc_attackMeet)
          "HOLD"   - done after AIC_JOB_HOLD s there (objective "jobHeld");
                     failed when it is lost
          "LOOK"   - done after AIC_JOB_LOOK s within AIC_JOB_LOOK_NEAR m
                     (objective "jobLooked"); cancelled when the place is ours
        "HELP" and "HOLD" are cancelled when the commander gives the place up
        ("givenUntil").
        Cancelled too when no player has been in the squad for AIC_JOB_AWAY s
        (one who is dead comes back; longer when respawnDelay is), when the commander
        gives it orders himself now, when the setting is off or he goes. Server only, once per commander cycle.

    Parameters:
        0: HASHMAP - commander
        1: BOOL    - (optional) true: all of them end, the commander goes
        2: BOOL    - (optional) true: also squads without a player (tests)

    Returns:
        NUMBER - jobs that go on

    Example:
        [_cmd] call AIC_fnc_playerJobCycle;
*/

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_end", false, [true]], ["_always", false, [true]]];

if (!isServer || { count _cmd == 0 }) exitWith { 0 };
private _jobs = _cmd getOrDefault ["playerJobs", createHashMap];
if (count _jobs == 0) exitWith { 0 };
private _side = _cmd getOrDefault ["side", sideUnknown];
if (([_cmd, "playerJobs"] call AIC_fnc_getSetting) isNotEqualTo true) then { _end = true; };
private _away = AIC_JOB_AWAY;
private _respawn = getMissionConfigValue ["respawnDelay", 0];
if (_respawn isEqualType 0) then { _away = _away max ((_respawn + 30) min AIC_PLAYER_WAIT_MAX); };

{
    private _job = _jobs get _x;
    private _group = _job get "group";
    private _task = _job get "task";
    private _id = _job get "id";
    private _kind = _job get "kind";
    private _obj = [_cmd, _id] call AIC_fnc_getObjective;
    private _players = (units _group) select { isPlayer _x };
    private _leader = leader _group;
    private _state = "";
    private _say = "";
    if (_players isNotEqualTo [] || { _always && { !isNull _leader } }) then { _job set ["seen", time]; };
    if (_end || { isNull _group } || { count _obj == 0 } || { _x in (_cmd getOrDefault ["groupData", createHashMap]) } || { (time - (_job get "seen")) > _away }) then { _state = "CANCELED"; } else {
        private _pos = _obj get "pos";
        private _owner = _obj getOrDefault ["owner", sideUnknown];
        private _ours = _owner isEqualTo _side;
        private _lost = !_ours && { _owner isNotEqualTo sideUnknown };
        private _name = _obj getOrDefault ["name", _id];
        private _reach = if (_kind isEqualTo "LOOK") then { AIC_JOB_LOOK_NEAR } else { (_obj getOrDefault ["radius", 300]) + ([0, AIC_OBJ_THREAT_RANGE] select (_kind isEqualTo "HELP")) };
        if (alive _leader && { (_leader distance2D _pos) < _reach }) then { _job set ["there", (_job get "there") + time - (_job get "last")]; };
        _job set ["last", time];
        private _there = _job get "there";
        // (nobody is sent into a place his own men leave)
        if (_kind in ["HELP", "HOLD"] && { !_lost } && { (_obj getOrDefault ["givenUntil", -1]) > time }) exitWith {
            _state = "CANCELED";
            _say = format ["Our men leave %1. Do not stay there.", _name];
        };
        switch (_kind) do {
            case "HELP": {
                if (_lost) exitWith { _state = "FAILED"; _say = format ["%1 is lost.", _name]; };
                if ([_cmd, _id] call AIC_fnc_placeAttacked) exitWith { _job set ["calm", -1]; };
                if ((_job get "calm") < 0) exitWith { _job set ["calm", time]; };
                if ((time - (_job get "calm")) < AIC_JOB_CALM) exitWith {};
                _state = ["CANCELED", "SUCCEEDED"] select (_there > 0);
                _say = format ["%1 is safe again.", _name];
            };
            case "ATTACK": {
                if (_ours) exitWith { _state = "SUCCEEDED"; _say = format ["%1 is ours.", _name]; };
                private _assault = (_cmd getOrDefault ["assaults", createHashMap]) getOrDefault [_id, createHashMap];
                if (count _assault == 0 && { ((_cmd getOrDefault ["operation", createHashMap]) getOrDefault ["main", ""]) isNotEqualTo _id }) exitWith {
                    _state = "CANCELED";
                    _say = format ["The attack on %1 is off.", _name];
                };
                ([_cmd, _id] call AIC_fnc_attackMeet) params ["_phase", "_to"];
                if (_phase isEqualTo "WAIT" || { _phase isEqualTo (_job get "phase") && { (_to distance2D (_job get "to")) < 50 } }) exitWith {};
                _job set ["phase", _phase];
                _job set ["to", _to];
                [_task, _to] call BIS_fnc_taskSetDestination;
                _say = if (_phase isEqualTo "GO") then { format ["The attack on %1 sets out now.", _name] } else { format ["The attack on %1 gathers at grid %2.", _name, mapGridPosition _to] };
            };
            case "HOLD": {
                if (_lost) exitWith { _state = "FAILED"; _say = format ["%1 is lost.", _name]; };
                if (_there >= AIC_JOB_HOLD) then { _state = "SUCCEEDED"; _obj set ["jobHeld", time]; _say = format ["Thank you, you can leave %1.", _name]; };
            };
            case "LOOK": {
                if (_ours) exitWith { _state = "CANCELED"; _say = format ["%1 is ours already.", _name]; };
                if (_there >= AIC_JOB_LOOK) then { _state = "SUCCEEDED"; _obj set ["jobLooked", time]; _say = format ["Thank you, that is enough about %1.", _name]; };
            };
        };
    };
    if (_say isNotEqualTo "" && { _players isNotEqualTo [] }) then { ("[AIC] " + _say) remoteExec ["systemChat", _players]; };
    if (_state isNotEqualTo "") then {
        [_task, _state, true] call BIS_fnc_taskSetState;
        _jobs deleteAt _x;
    };
} forEach (keys _jobs);
count _jobs
