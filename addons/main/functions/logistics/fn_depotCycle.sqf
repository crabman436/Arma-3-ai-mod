/*
 * Name: AIC_fnc_depotCycle
 * Description:
 *   The stores of the bases can be seen (server; setting "supplyDepots",
 *   needs "limitedSupplies"; once per commander cycle, after
 *   AIC_fnc_convoyCycle and AIC_fnc_supplyCycle). Beside each supply spot of
 *   a base the side holds (AIC_fnc_depotSpots) stand stacks of ammunition,
 *   fuel or spare parts: all of them when the store is full, one less for
 *   each fifth that is gone.
 *     1. A stack that was blown up, or thrown or carried more than
 *        AIC_DEPOT_AWAY m from its place since the last look: its share of
 *        what was there is lost, all with the last one. One that was only
 *        pushed counts as before; it goes back to its place as stacks come
 *        and go (2.), once no vehicle is within AIC_DEPOT_CLEAR m of it.
 *     2. Stacks come and go with the store (AIC_fnc_baseStock), the one
 *        farthest from the truck first. AIC_DEPOT_PER_CYCLE changes a call,
 *        none where somebody stands or a player could see it
 *        (AIC_fnc_unseen); after AIC_DEPOT_WAIT s it is enough that no
 *        player is within AIC_DEPOT_SIGHT m. What is left of a destroyed
 *        stack goes the same way.
 *   The stacks belong to the place (AIC_fnc_depotAt): whoever takes the base
 *   gets what is in store, and what he sees of it. Nobody can take anything
 *   out of them by hand. With the setting off they are taken away again.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   NUMBER - stacks put up or taken away
 *
 * Example:
 *   [_cmd] call AIC_fnc_depotCycle;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer || {count _cmd == 0}) exitWith {0};
private _on = ([_cmd, "supplyDepots"] call AIC_fnc_getSetting) isEqualTo true && {([_cmd, "limitedSupplies"] call AIC_fnc_getSetting) isEqualTo true};
if (!_on && {(AIC_ns getOrDefault ["depots", []]) isEqualTo []}) exitWith {0};

private _side = _cmd getOrDefault ["side", sideUnknown];
private _bases = (_cmd getOrDefault ["objectives", []]) select {
    _x isEqualType createHashMap && {(_x getOrDefault ["isBase", false]) isEqualTo true}
    && {(_x getOrDefault ["owner", sideUnknown]) isEqualTo _side}
    // (in a base just taken the places are known from the side that had it)
    && {"spots" in (_x getOrDefault ["depot", createHashMap]) || {_on && {"parkPlaces" in _x}}}
};
private _players = ((allPlayers - entities "HeadlessClient_F") + (missionNamespace getVariable ["AIC_watchers", []])) select {alive _x};
private _made = 0;
private _laid = false;
{
    if (_made >= AIC_DEPOT_PER_CYCLE) exitWith {};
    private _base = _x;
    // (asks for the store, so that there is one)
    if (_on) then {[_cmd, _base, "fuel", 0] call AIC_fnc_baseStock};
    private _depot = [_base] call AIC_fnc_depotAt;
    // (one layout a cycle)
    if (!("spots" in _depot)) then {
        if (_laid) then {continue};
        _laid = true;
    };
    private _spots = [_base] call AIC_fnc_depotSpots;
    {
        private _what = _x;
        private _slots = _spots getOrDefault [_what, []];
        if (_slots isEqualTo []) then {continue};
        // in one piece: both commanders may think that they hold this base
        isNil {
            private _has = (_depot get "stock") getOrDefault [_what, 0];
            private _stacks = (_depot get "stacks") getOrDefault [_what, _slots apply {objNull}, true];
            private _shown = (_depot get "shown") getOrDefault [_what, 0];
            // (an explosion near by throws a box of a ton and a half 20 m. A truck that backs too far only pushes
            // one: destroying that would set off the others)
            // each: 0 none, 1 in its place, 2 pushed, 3 destroyed or too far away
            private _state = _stacks apply {[3, 1] select (alive _x)};
            {
                if (isNull _x) then {_state set [_forEachIndex, 0]; continue};
                if (!alive _x) then {continue};
                private _d = _x distance2D ((_slots select _forEachIndex) select 0);
                if (_d > 2) then {_state set [_forEachIndex, [2, 3] select (_d > AIC_DEPOT_AWAY)]};
            } forEach _stacks;
            private _up = {_x in [1, 2]} count _state;
            // --- 1. blown up
            if (_up < _shown) then {
                private _lost = _has * (_shown - _up) / _shown;
                [_cmd, _base, _what, _lost] call AIC_fnc_baseStock;
                ["%1: %2 of %3 stacks of %4 at '%5' destroyed or gone, %6 fillings lost, %7 left", [
                    _side, _shown - _up, _shown, _what, _base getOrDefault ["name", ""], _lost toFixed 1, (_has - _lost) toFixed 1
                ]] call AIC_fnc_log;
                _has = _has - _lost;
            };
            // --- 2. as many as the store is worth (a change of a fifth of a stack more or less moves nothing)
            private _want = 0;
            private _share = _has / ((_depot getOrDefault ["cap", AIC_STOCK_LOADS]) max 0.1);
            if (_on && {_share > 0.01}) then {
                private _n = (count _slots) * (_share min 1);
                _want = ((_up max (ceil (_n - 0.2))) min (ceil (_n + 0.2))) min (count _slots);
            };
            private _due = _depot get "due";
            if (_want == _up && {!(2 in _state)} && {!(3 in _state)}) exitWith {
                _due deleteAt _what;
                (_depot get "shown") set [_what, _up];
            };
            private _long = (time - (_due getOrDefault [_what, time, true])) > AIC_DEPOT_WAIT;
            private _fnc_unseen = {
                params ["_p"];
                [[_p]] call AIC_fnc_unseen || {_long && {(_players findIf {(_x distance2D _p) < AIC_DEPOT_SIGHT}) < 0}}
            };
            // what is left of the lost ones, and the pushed ones (a new one comes in their place: nothing drives
            // round a stack in a parking place), then the last ones that are too many
            {
                private _i = _forEachIndex;
                private _o = _stacks select _i;
                private _pushed = (_state select _i) == 2;
                if (!(_pushed || {(_state select _i) == 3}) || {_made >= AIC_DEPOT_PER_CYCLE} || {!([getPosATL _o] call _fnc_unseen)}
                    || {_pushed && {(_o nearEntities [["LandVehicle", "Air"], AIC_DEPOT_CLEAR]) isNotEqualTo []}}) then {continue};
                deleteVehicle _o;
                _stacks set [_i, objNull];
                _state set [_i, 0];
                if (_pushed) then {_up = _up - 1};
                _made = _made + 1;
            } forEach _slots;
            for "_i" from ((count _slots) - 1) to 0 step -1 do {
                if (_up <= _want || {_made >= AIC_DEPOT_PER_CYCLE}) exitWith {};
                private _o = _stacks select _i;
                if (!((_state select _i) in [1, 2]) || {!([getPosATL _o] call _fnc_unseen)}) then {continue};
                deleteVehicle _o;
                _stacks set [_i, objNull];
                _up = _up - 1;
                _made = _made + 1;
            };
            // new ones, the free place nearest to the truck first
            private _classes = switch (_what) do {
                case "ammo": {AIC_DEPOT_AMMO};
                case "fuel": {AIC_DEPOT_FUEL};
                default {AIC_DEPOT_REPAIR};
            };
            {
                if (_up >= _want || {_made >= AIC_DEPOT_PER_CYCLE}) exitWith {};
                _x params ["_p", "_dir"];
                if (!isNull (_stacks select _forEachIndex) || {(_p nearEntities [["CAManBase", "LandVehicle", "Air"], 4]) isNotEqualTo []}
                    // (nor where one that was pushed stands now, or something has been put up since: a gun, sandbags)
                    || {!([[1, 1], _p, _dir, [], "SOLID"] call AIC_fnc_hullRoom)}
                    || {((flatten (values (_depot get "stacks"))) findIf {!isNull _x && {(_x distance2D _p) < 2.5}}) >= 0} || {!([_p] call _fnc_unseen)}) then {continue};
                private _o = createVehicle [_classes select (_forEachIndex % count _classes), _p, [], 0, "CAN_COLLIDE"];
                if (isNull _o) exitWith {};
                // (in line, as men put them down)
                _o setDir (_dir + ((_forEachIndex * 5) % 9) - 4);
                _o setPosATL _p;
                _o setVectorUp (surfaceNormal _p);
                // what is in store is counted: nothing to be had here by hand
                clearItemCargoGlobal _o;
                clearMagazineCargoGlobal _o;
                clearWeaponCargoGlobal _o;
                clearBackpackCargoGlobal _o;
                {_x params ["_has", "_set"]; if (_has > 0) then {[_o, _set, 0] call AIC_fnc_do}} forEach [
                    [getAmmoCargo _o, "setAmmoCargo"], [getFuelCargo _o, "setFuelCargo"], [getRepairCargo _o, "setRepairCargo"]
                ];
                _o setVariable ["AIC_depot", _what, true];
                _stacks set [_forEachIndex, _o];
                _up = _up + 1;
                _made = _made + 1;
            } forEach _slots;
            (_depot get "shown") set [_what, _up];
        };
    } forEach ["ammo", "fuel", "repair"];
} forEach _bases;

_made
