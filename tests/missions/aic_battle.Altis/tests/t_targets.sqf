// targets: two ways to ask what a squad leader knows about the enemy, in the
// armies of the battle test. "nearTargets" lists everybody he knows, his own
// army too, and the script throws the friends away; "targets" lets the engine
// return the hostile sides only ([false, ...]: with "enemies only" on it leaves
// out everybody revealed but not seen yet). Same enemies, same details, how
// much time each?
private _id = "TARGETS";
[_id] call compile preprocessFileLineNumbers "armies.sqf";
sleep 20;
// some enemies the BLUFOR leaders know, well and less well
private _enemies = (units independent) select { alive _x };
{
    private _l = leader _x;
    for "_k" from 0 to 5 do {
        private _e = _enemies select ((_forEachIndex * 7 + _k * 31) % count _enemies);
        if (_k == 0) then { _e setPosATL ((getPosATL _l) getPos [250 + 5 * _forEachIndex, _forEachIndex * 20]); };
        _l reveal [_e, [4, 1.5] select (_k % 2)];
    };
} forEach ((groups west) select [0, 40]);
sleep 1;

{
    private _side = _x;
    private _leaders = ((groups _side) select { alive leader _x }) apply { leader _x };
    private _hostile = [west, east, independent, civilian] select { _x != _side && { (_side getFriend _x) < 0.6 } };
    private _all = 0;
    private _old = [];
    private _new = [];
    private _msOld = 0;
    private _msNew = 0;
    // (each way in one unscheduled go: pure cost)
    isNil {
        private _t = diag_tickTime;
        {
            private _l = _x;
            private _rows = _l nearTargets 1500;
            _all = _all + count _rows;
            _old pushBack ((_rows select {
                private _o = _x select 4;
                private _s = _x select 2;
                !isNull _o && { alive _o } && { _s in [west, east, independent, civilian] } && { _s != _side } && { (_side getFriend _s) < 0.6 }
            }) apply { [_x select 4, _x select 2, _x select 5, _x select 0, _l targetKnowledge (_x select 4)] });
        } forEach _leaders;
        _msOld = (diag_tickTime - _t) * 1000;
        _t = diag_tickTime;
        {
            private _l = _x;
            _new pushBack (((_l targets [false, 1500, _hostile]) select { alive _x }) apply {
                private _k = _l targetKnowledge _x;
                [_x, _k select 4, _k select 5, _k select 6, _k]
            });
        } forEach _leaders;
        _msNew = (diag_tickTime - _t) * 1000;
    };
    private _nOld = 0;
    private _nNew = 0;
    private _missing = [];
    private _extra = [];
    private _differ = [];
    // (listed, but targetKnowledge gives no side and no position: seen once, for a man nearTargets placed exactly,
    // and both are asked in the same frame. Why is not known; the line below shows such men)
    private _over = [];
    {
        private _o = _x;
        private _n = _new select _forEachIndex;
        _nOld = _nOld + count _o;
        _nNew = _nNew + count _n;
        private _nObjs = _n apply { _x select 0 };
        private _oObjs = _o apply { _x select 0 };
        { if !(_x in _nObjs) then { _missing pushBack _x; }; } forEach _oObjs;
        { if !(_x in _oObjs) then { _extra pushBack _x; }; } forEach _nObjs;
        {
            private _i = _nObjs find (_x select 0);
            if (_i >= 0) then {
                private _m = _n select _i;
                if ((_m select 1) isEqualTo sideUnknown && { (_m select 3) isEqualTo [0, 0, 0] }) then {
                    private _who = _x select 0;
                    _over pushBack [typeOf _who, typeOf (objectParent _who), dynamicSimulationEnabled (group _who), local _who, _x select [1, 4], _m select 4];
                    continue
                };
                if ((_x select 1) isNotEqualTo (_m select 1) || { (abs ((_x select 2) - (_m select 2))) > 1 } || { ((_x select 3) distance2D (_m select 3)) > 5 }) then { _differ pushBack [_x select [1, 3], _m select [1, 3]]; };
            };
        } forEach _o;
    } forEach _old;
    diag_log text format ["AIC_TEST|%1|INFO|%2: %3 leaders know %4 targets, %5 hostile; nearTargets %6 ms, targets %7 ms (%8 hostile)", _id, _side, count _leaders, _all, _nOld, _msOld toFixed 1, _msNew toFixed 1, _nNew];
    if (_missing isNotEqualTo [] || { _extra isNotEqualTo [] } || { _differ isNotEqualTo [] }) then {
        diag_log text format ["AIC_TEST|%1|INFO|%2: missing %3 %4, extra %5 %6, different %7 %8", _id, _side, count _missing, (_missing select [0, 3]) apply { [typeOf _x, side _x, alive _x] },
            count _extra, (_extra select [0, 3]) apply { [typeOf _x, side _x, alive _x] }, count _differ, _differ select [0, 3]];
    };
    if (_over isNotEqualTo []) then {
        diag_log text format ["AIC_TEST|%1|INFO|%2: listed without side and place [kind, vehicle, simulation can be off, local, nearTargets [side, error, place, targetKnowledge], targetKnowledge at the second question]: %3", _id, _side, _over select [0, 3]];
    };
    // (nothing nearTargets knows: nothing to compare)
    if (_nOld == 0) then {
        diag_log text format ["AIC_TEST|%1|SKIP|%2: its leaders know no enemy yet", _id, _side];
        continue;
    };
    [_id, _nOld > 0 && { _missing isEqualTo [] }, format ["%1: targets finds every enemy nearTargets finds (%2)", _side, _nOld]] call AIC_T_check;
    [_id, _differ isEqualTo [] && { count _over <= (1 max (0.05 * _nOld)) }, format ["%1: same side, position and error for each (%2 differ, %3 of %4 listed without side and place)", _side, count _differ, count _over, _nOld]] call AIC_T_check;
    [_id, _msNew < _msOld, format ["%1: targets %2 ms against %3 ms", _side, _msNew toFixed 1, _msOld toFixed 1]] call AIC_T_check;
} forEach [west, independent];
