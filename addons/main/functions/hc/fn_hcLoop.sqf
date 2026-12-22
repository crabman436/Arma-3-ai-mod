/*
    Function: AIC_fnc_hcLoop

    Description:
        Runs on every headless client (spawned by AIC_fnc_hcInit). Every
        AIC_HC_REPORT s, for the commanded groups local here (group variable
        "AIC_hc" [record key, side], set by AIC_fnc_hcBalance):
          - attaches the forwarding handlers (AIC_fnc_hcAttach) once;
          - reports what each active (non-parked) group's leader knows to
            the server, because AI knowledge exists only where the unit is
            local (the server's nearTargets / targetKnowledge /
            findNearestEnemy return nothing useful for a remote unit): per
            group the hostile rows of "leader nearTargets AIC_INTEL_RANGE"
            in nearTargets form plus the sighting age (seconds since last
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

private _validSides = [west, east, independent, civilian];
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
            private _side = side _g;
            private _rows = (_ldr nearTargets AIC_INTEL_RANGE) select {
                private _tObj = _x select 4;
                private _ts = _x select 2;
                !isNull _tObj
                && { alive _tObj }
                && { _ts in _validSides }
                && { _ts != _side }
                && { (_side getFriend _ts) < AIC_HOSTILE_FRIEND }
            };
            if (count _rows > AIC_HC_ROWS) then {
                private _byDist = [];
                { _byDist pushBack [(_x select 0) distance2D _ldr, _forEachIndex]; } forEach _rows;
                _byDist sort true;
                _rows = (_byDist select [0, AIC_HC_ROWS]) apply { _rows select (_x select 1) };
            };
            private _hcNow = time;
            private _outRows = [];
            {
                private _tObj = _x select 4;
                private _tk = _ldr targetKnowledge _tObj;
                // [knownByGroup, knownByUnit, lastSeen, lastThreat, side, errorMargin, position, ignoreTarget (2.18+)]
                // Defensive against stale/mid-frame transitions where ignoreTarget is set after nearTargets.
                private _tkIsArr = _tk isEqualType [];
                if (_tkIsArr && { count _tk > 7 } && { (_tk param [7, false, [false]]) isEqualTo true }) then { continue };
                private _seen = if (_tkIsArr && { count _tk >= 3 } && { (_tk select 2) isEqualType 0 }) then { _tk select 2 } else { -1 };
                private _age = if (_seen > 0) then { (_hcNow - _seen) max 0 } else { -1 };
                _outRows pushBack [_x select 0, "", _x select 2, 0, _tObj, _x select 5, _age];
            } forEach _rows;
            _rows = _outRows;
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
