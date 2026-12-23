/*
    Function: AIC_fnc_afterLoad

    Description:
        A saved game was loaded (server; mission event handler "Loaded", set
        by AIC_fnc_createCommander). The engine is reported to lose the groups
        and objects that stand in a HashMap when a game is saved and loaded:
        they are null afterwards, those in arrays and in the variables of a
        group are not. The records of the squads are such HashMaps. Where that
        has happened, and only there, the commander starts afresh:
          - each squad gets its record back by its own variable "AIC_key"
            (AIC_fnc_registerGroups), so that the men stored in it
            (AIC_fnc_cacheGroup) come back;
          - the commander is removed and made again with the same settings and
            headquarters. Places keep their owner, what is known of them and
            the stock of a base; "wish" is kept too.
        Plans, attacks and rides under way are made anew. A commander whose
        records are whole is left alone.

    Parameters:
        None

    Returns:
        ARRAY - sides whose commander started afresh

    Example:
        [] call AIC_fnc_afterLoad;
*/

#include "\z\aic\addons\main\script_component.hpp"

if (!isServer || { isNil "AIC_ns" }) exitWith { [] };
private _again = [];
private _commanders = AIC_ns getOrDefault ["commanders", createHashMap];
{
    private _side = _x;
    private _cmd = _commanders get _side;
    private _old = _cmd getOrDefault ["groupData", createHashMap];

    // --- which squads have lost their record?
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

    // --- what he keeps
    private _settings = +(_cmd getOrDefault ["settings", createHashMap]);
    private _hq = +(_cmd getOrDefault ["hq", []]);
    private _wish = _cmd getOrDefault ["wish", ""];
    private _places = _cmd getOrDefault ["objectives", []];

    // --- he goes: the stored men come back, the wounded get up
    _cmd set ["groupData", _data];
    _cmd set ["groups", (values _data) apply { _x get "group" }];
    _cmd set ["wounded", (allUnits select { (side group _x) isEqualTo _side && { (_x getVariable ["AIC_down", -1]) >= 0 } }) apply {
        createHashMapFromArray [["unit", _x], ["group", group _x]]
    }];
    [_side] call AIC_fnc_removeCommander;
    AIC_ns deleteAt "thinking";

    // --- and comes again
    private _new = [_side, _settings, _hq] call AIC_fnc_createCommander;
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
        if (count (_was getOrDefault ["stock", createHashMap]) > 0) then { _obj set ["stock", +(_was get "stock")]; };
    } forEach _places;
    if (_wish isNotEqualTo "") then { _new set ["wish", _wish]; };
    _again pushBack _side;
} forEach (keys _commanders);
_again
