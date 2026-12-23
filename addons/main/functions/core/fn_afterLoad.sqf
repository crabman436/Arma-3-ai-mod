/*
    Function: AIC_fnc_afterLoad

    Description:
        A saved game was loaded (server; mission event handler "Loaded", set
        by AIC_fnc_createCommander). The engine is reported to lose the groups
        and objects that stand in a HashMap when a game is saved and loaded:
        they are null afterwards, those in arrays and in the variables of a
        group are not. The records of the squads are such HashMaps. Where that
        has happened, and only there, the commander starts afresh. In two
        steps:
          1. In the handler itself, before any script goes on: each squad gets
             its record back by its own variable "AIC_key"
             (AIC_fnc_registerGroups). A cycle that was saved half way would
             otherwise sweep the records, and with them the men stored in them
             (AIC_fnc_cacheGroup). What was found is kept in AIC_ns
             "loadedLost".
          2. A second later: the commander is removed and made again with the
             same settings, at the same main base. The stored men come back.
             Places keep their owner, what is known of them, the stock of a
             base and what has been dug in; "hq", "wish" and the wounded are
             kept too. Plans, attacks and rides under way are made anew.
        A commander whose records are whole is left alone.

    Parameters:
        0: BOOL - (optional) true: the second step, default false

    Returns:
        ARRAY - sides whose commander starts afresh

    Example:
        [] call AIC_fnc_afterLoad;
        [true] call AIC_fnc_afterLoad; // a second later
*/

#include "\z\aic\addons\main\script_component.hpp"

params [["_start", false, [false]]];

if (!isServer || { isNil "AIC_ns" }) exitWith { [] };
private _commanders = AIC_ns getOrDefault ["commanders", createHashMap];

// --- 1. which squads have lost their record?
if (!_start) exitWith {
    private _found = createHashMap;
    {
        private _side = _x;
        private _cmd = _commanders get _side;
        private _old = _cmd getOrDefault ["groupData", createHashMap];
        private _data = createHashMap;
        private _lost = 0;
        private _moved = 0;
        {
            private _key = _x getVariable ["AIC_key", ""];
            private _rec = _old getOrDefault [_key, createHashMap];
            if (count _rec == 0 || { (_rec getOrDefault ["removed", false]) isEqualTo true }) then { continue };
            private _group = _rec getOrDefault ["group", grpNull];
            if (isNil "_group" || { isNull _group }) then {
                _lost = _lost + 1;
                _rec set ["group", _x];
            };
            if ((hashValue _x) isNotEqualTo _key) then { _moved = _moved + 1; };
            _data set [hashValue _x, _rec];
        } forEach (groups _side);
        if (_lost + _moved == 0) then {
            ["%1: game loaded, all %2 squads are known", [_side, count _data]] call AIC_fnc_log;
            continue
        };
        ["%1: game loaded, %2 of %3 squads were lost to the commander (%4 with another key): he starts afresh", [_side, _lost, count _data, _moved]] call AIC_fnc_log;
        // (his loop makes no new cycle; one it is in finds the squads in their records)
        _cmd set ["enabled", false];
        _cmd set ["groupData", _data];
        _found set [_side, _data];
    } forEach (keys _commanders);
    AIC_ns set ["loadedLost", _found];
    keys _found
};

// --- 2. he starts afresh
private _found = AIC_ns getOrDefault ["loadedLost", createHashMap];
AIC_ns deleteAt "loadedLost";
private _again = [];
{
    private _side = _x;
    private _data = _y;
    private _cmd = _commanders getOrDefault [_side, createHashMap];
    if (count _cmd == 0) then { continue };
    private _settings = +(_cmd getOrDefault ["settings", createHashMap]);
    private _hq = +(_cmd getOrDefault ["hq", []]);
    private _wish = _cmd getOrDefault ["wish", ""];
    private _places = _cmd getOrDefault ["objectives", []];
    // ("hq" is elsewhere while the enemy holds the main base: AIC_fnc_updateObjectives)
    private _main = +(([_cmd, AIC_BASE_ID] call AIC_fnc_getObjective) getOrDefault ["pos", _hq]);

    // (the wounded are handed on: he would kill those nobody is near)
    _cmd set ["wounded", []];
    _cmd set ["groupData", _data];
    _cmd set ["groups", ((values _data) apply { _x getOrDefault ["group", grpNull] }) select { !isNull _x }];
    [_side] call AIC_fnc_removeCommander;
    AIC_ns deleteAt "thinking";

    private _new = [_side, _settings, _main] call AIC_fnc_createCommander;
    {
        if !(_x isEqualType createHashMap && { "pos" in _x }) then { continue };
        private _was = _x;
        private _id = _was getOrDefault ["id", ""];
        private _obj = [_new, _id] call AIC_fnc_getObjective;
        if (count _obj == 0) then {
            _obj = [_new, _was get "pos", _was getOrDefault ["name", ""], _was getOrDefault ["radius", 0], _was getOrDefault ["priority", 1], _id select [0, _id find "_"],
                (_was getOrDefault ["isBase", false]) isEqualTo true, _was getOrDefault ["garrison", 0]] call AIC_fnc_addObjective;
        };
        if (count _obj == 0) then { continue };
        // (numbers, yes and no, sides: nothing that could point at a squad)
        {
            if (_y isEqualTypeAny [0, true, west]) then { _obj set [_x, _y]; };
        } forEach _was;
        _obj set ["name", _was getOrDefault ["name", _obj get "name"]];
        {
            if (_x in _was) then { _obj set [_x, +(_was get _x)]; };
        } forEach ["stock", "fortShare"];
        // what has been dug in: the plan, and of it what still stands
        private _fort = +(_was getOrDefault ["fort", createHashMap]);
        if ((_fort getOrDefault ["side", sideUnknown]) isEqualTo _side) then {
            private _stands = [];
            {
                _x params ["", ["_cls", ""], ["_p", []]];
                if !(_p isEqualType [] && { count _p >= 2 }) then { continue };
                {
                    if (alive _x && { (_x getVariable ["AIC_fortSide", sideUnknown]) isEqualTo _side }) then { _stands pushBackUnique _x; };
                } forEach (nearestObjects [[_p select 0, _p select 1, 0], ["StaticWeapon", _cls], 3, true]);
            } forEach (_fort getOrDefault ["items", []]);
            _fort set ["objects", _stands];
            _obj set ["fort", _fort];
        };
    } forEach _places;
    _new set ["hq", _hq];
    if (_wish isNotEqualTo "") then { _new set ["wish", _wish]; };
    _new set ["wounded", (allUnits select { (side group _x) isEqualTo _side && { (_x getVariable ["AIC_down", -1]) >= 0 } }) apply {
        createHashMapFromArray [["unit", _x], ["group", group _x], ["since", time], ["state", "BLEED"]]
    }];
    _again pushBack _side;
} forEach _found;
_again
