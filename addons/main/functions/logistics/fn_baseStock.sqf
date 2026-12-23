/*
 * Name: AIC_fnc_baseStock
 * Description:
 *   What a base has in store (server; setting "limitedSupplies"): objective
 *   key "stock", a HashMap with
 *     "fuel", "ammo", "repair" - in fillings of a supply truck's cargo,
 *     "men"                    - replacements (AIC_fnc_refillGroup).
 *   A base starts with AIC_STOCK_START times what it can hold
 *   (AIC_STOCK_LOADS fillings of each, AIC_STOCK_MEN men; the main base
 *   AIC_STOCK_MAIN times as much). Convoys bring more
 *   (AIC_fnc_convoyCycle). With the setting off everything asked for is
 *   granted and nothing is counted.
 *   With "supplyDepots" on, fuel, ammunition and spare parts belong to the
 *   place, whichever side holds it: who takes the base gets what is left
 *   (AIC_fnc_depotAt, key "stock"). The men stay each side's own.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: HASHMAP - objective record of the base
 *   2: STRING  - "fuel", "ammo", "repair" or "men"
 *   3: NUMBER  - wanted (positive: taken out; negative: brought in; 0: only
 *                asked)
 *
 * Returns:
 *   NUMBER - what was taken out (or brought in, negative); asked with 0:
 *            what is there. Not a base: 0, without a store of its own
 *
 * Example:
 *   private _got = [_cmd, _base, "fuel", 1] call AIC_fnc_baseStock;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_base", createHashMap, [createHashMap]], ["_what", "", [""]], ["_n", 0, [0]]];

if !(([_cmd, "limitedSupplies"] call AIC_fnc_getSetting) isEqualTo true) exitWith {if (_n == 0) then {1e6} else {_n}};
if (count _base == 0 || {!((_base getOrDefault ["isBase", false]) isEqualTo true)}) exitWith {0};

private _main = (_base getOrDefault ["id", ""]) isEqualTo (_cmd getOrDefault ["mainBase", AIC_BASE_ID]);
private _size = [1, AIC_STOCK_MAIN] select _main;
private _cap = _size * ([AIC_STOCK_LOADS, AIC_STOCK_MEN] select (_what isEqualTo "men"));
private _stock = _base getOrDefault ["stock", createHashMap];
if (count _stock == 0) then {
    {_stock set [_x, _size * AIC_STOCK_START * ([AIC_STOCK_LOADS, AIC_STOCK_MEN] select (_x isEqualTo "men"))]} forEach ["fuel", "ammo", "repair", "men"];
    _base set ["stock", _stock];
};
private _stores = [_stock];
if (_what isNotEqualTo "men" && {([_cmd, "supplyDepots"] call AIC_fnc_getSetting) isEqualTo true}) then {
    private _depot = [_base] call AIC_fnc_depotAt;
    private _here = _depot get "stock";
    // nobody has had a store here yet: this one is it
    if (count _here == 0) then {
        {_here set [_x, _stock getOrDefault [_x, 0]]} forEach ["fuel", "ammo", "repair"];
    };
    // (what is full for the one who holds it: the main base of one side is an ordinary one for the other)
    _depot set ["cap", _cap];
    // (the side's own is kept up as well: that is what counts once the setting is off)
    _stores = [_here, _stock];
};
private _has = (_stores select 0) getOrDefault [_what, 0];
if (_n == 0) exitWith {_has};
private _moved = if (_n > 0) then {_n min _has} else {_n max ((_has - _cap) min 0)};
{_x set [_what, _has - _moved]} forEach _stores;
_moved
