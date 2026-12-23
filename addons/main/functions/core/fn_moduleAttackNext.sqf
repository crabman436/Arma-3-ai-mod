/*
    Function: AIC_fnc_moduleAttackNext

    Description:
        Zeus places the module "Attack here next" on a place: every commander
        who does not hold it and is an enemy of who does is asked to attack it
        next (AIC_fnc_attackNext). Zeus gets the answer in the chat. Not in
        the editor's list: there the place's Priority says how much it is
        worth. The module goes when it has done its work. Server only.

    Parameters:
        0: OBJECT - module logic
        1: ARRAY  - synchronised units (unused)
        2: BOOL   - activated

    Returns:
        BOOL - true

    Example:
        Called by the module framework.
*/

#include "\z\aic\addons\main\script_component.hpp"

params [["_logic", objNull, [objNull]], ["_units", [], [[]]], ["_activated", true, [true]]];

if (!isServer || { isNull _logic } || { !_activated }) exitWith { true };
if (isNil "AIC_ns") then { call AIC_fnc_preInit; };
private _pos = getPosATL _logic;
private _lines = [];
{
    private _side = _x;
    private _best = createHashMap;
    private _bestD = 1e12;
    {
        private _d = (_x getOrDefault ["pos", [-1e6, -1e6]]) distance2D _pos;
        if (_d < _bestD && { _d <= ((_x getOrDefault ["radius", 0]) max 300) }) then { _best = _x; _bestD = _d; };
    } forEach (_y getOrDefault ["objectives", []]);
    if (count _best == 0) then { continue };
    private _owner = _best getOrDefault ["owner", sideUnknown];
    if (_owner isEqualTo _side || { _owner isNotEqualTo sideUnknown && { (_side getFriend _owner) >= AIC_HOSTILE_FRIEND } }) then { continue };
    private _why = [_y, _best get "id"] call AIC_fnc_attackNext;
    _lines pushBack (if (_why isEqualTo "") then {
        format ["[AIC] The commander of %1 attacks %2 next, as soon as he can.", _side, _best getOrDefault ["name", ""]]
    } else {
        format ["[AIC] The commander of %1 does not: %2.", _side, _why]
    });
} forEach (AIC_ns getOrDefault ["commanders", createHashMap]);
if (_lines isEqualTo []) then { _lines = ["[AIC] No commander can attack here: there is no place of his enemy within 300 m."]; };
private _zeus = (allCurators apply { getAssignedCuratorUnit _x }) select { isPlayer _x };
if (_zeus isNotEqualTo []) then { { _x remoteExec ["systemChat", _zeus]; } forEach _lines; };
deleteVehicle _logic;
true
