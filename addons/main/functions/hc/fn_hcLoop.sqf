/*
    Function: AIC_fnc_hcLoop

    Description:
        Runs on every headless client (spawned by AIC_fnc_hcInit). Every
        AIC_HC_REPORT s, for the commanded groups local here (group variable
        "AIC_hc" [record key, side], set by AIC_fnc_hcBalance):
          - attaches the forwarding handlers (AIC_fnc_hcAttach) once;
          - reports what each active (non-parked) group's leader knows to
            the server, because AI knowledge exists only where the unit is
            local (the server's targets / targetKnowledge /
            findNearestEnemy return nothing useful for a remote unit): per
            group the hostile targets its leader knows within AIC_INTEL_RANGE
            (AIC_fnc_hostileTargets) with the sighting age (seconds since last
            seen, -1 if never), [perceived pos, "", perceived side, 0,
            object, position error, age] (at most AIC_HC_ROWS, nearest first),
            and the leader's findNearestEnemy (parked groups with
            dynamicSimulationEnabled are blind and skip the sensor sweep);
          - reports its own FPS and how many groups / units it runs.
        One remoteExecCall to AIC_fnc_hcReport per round, with its own
        clientOwner (the server sees 0 as the sender of a headless client).

    Parameters:
        None

    Returns:
        Nothing (never ends)

    Example:
        [] spawn AIC_fnc_hcLoop;
*/

#include "\z\aic\addons\main\script_component.hpp"

if (isServer || hasInterface) exitWith {};
["hcLoop: headless client %1 reports every %2 s", [clientOwner, AIC_HC_REPORT]] call AIC_fnc_log;

private _round = 0;
private _lastReport = -AIC_HC_REPORT;
while { true } do {
    private _mine = allGroups select { local _x && { (_x getVariable ["AIC_hc", []]) isNotEqualTo [] } };
    {
        private _g = _x;
        private _needsAttach = !(_g getVariable ["AIC_hcEH", false]);
        if (!_needsAttach) then {
            _needsAttach = ((units _g) findIf {
                alive _x && {
                    !(_x getVariable ["AIC_hcEH", false])
                    || {
                        private _op = objectParent _x;
                        !isNull _op && { !(_op isKindOf "CAManBase") } && { !(_op getVariable ["AIC_hcEH", false]) }
                    }
                    || {
                        private _av = assignedVehicle _x;
                        !isNull _av && { !(_av isKindOf "CAManBase") } && { !(_av getVariable ["AIC_hcEH", false]) }
                    }
                }
            }) >= 0;
        };
        if (_needsAttach) then { [_g] call AIC_fnc_hcAttach; };
    } forEach _mine;

    if ((diag_tickTime - _lastReport) >= AIC_HC_REPORT) then {
        _lastReport = diag_tickTime;
        _round = _round + 1;
        private _report = [];
        private _units = 0;
        {
            private _g = _x;
            _units = _units + ({ alive _x } count units _g);
            // groups with AIC_noDynSim may have Eden DynSim enabled without AIC managing them
            if (dynamicSimulationEnabled _g && { !(_g getVariable ["AIC_noDynSim", false]) }) then { continue };
            private _ldr = leader _g;
            if (!alive _ldr) then { continue };
            private _rows = [_ldr, side _g, AIC_INTEL_RANGE] call AIC_fnc_hostileTargets;
            if (count _rows > AIC_HC_ROWS) then {
                private _byDist = [];
                { _byDist pushBack [(_x select 0) distance2D _ldr, _forEachIndex]; } forEach _rows;
                _byDist sort true;
                _rows = (_byDist select [0, AIC_HC_ROWS]) apply { _rows select (_x select 1) };
            };
            private _hcNow = time;
            // the time last seen becomes an age: the server's clock differs
            {
                private _seen = _x select 6;
                _x set [6, if (_seen > 0) then { (_hcNow - _seen) max 0 } else { -1 }];
            } forEach _rows;
            _report pushBack [_g, _rows, _ldr findNearestEnemy _ldr];
        } forEach _mine;
        if (_round <= 3) then {
            private _n = 0;
            { _n = _n + count (_x select 1); } forEach _report;
            ["hcLoop: round %1, %2 groups, %3 target rows", [_round, count _mine, _n]] call AIC_fnc_log;
        };
        [clientOwner, diag_fps, count _mine, _units, _report] remoteExecCall ["AIC_fnc_hcReport", 2];
    };
    sleep 1;
};
