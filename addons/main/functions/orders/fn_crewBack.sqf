/*
 * Name: AIC_fnc_crewBack
 * Description:
 *   Calls the men of a group who rest or work beside a vehicle
 *   (AIC_fnc_crewOut) back into their seats. Where no player can see it
 *   (AIC_fnc_unseen) they are aboard at once; otherwise they run and get
 *   in, and the vehicle does not leave without them (forceSpeed 0, object variable
 *   "AIC_restHeld"). AIC_fnc_crewWatch calls this until everybody is in.
 *   Called by every new order too (AIC_fnc_issueOrder,
 *   AIC_fnc_clearWaypoints): what plans with a vehicle's driver finds him
 *   aboard.
 *
 * Parameters:
 *   0: GROUP - the crew's group
 *   1: BOOL  - (optional) put them in whoever may see it, default false
 *
 * Returns:
 *   NUMBER - men who are still outside
 *
 * Example:
 *   [_group] call AIC_fnc_crewBack;
 */

params [["_group", grpNull, [grpNull]], ["_atOnce", false, [false]]];

if (!isServer || {isNull _group}) exitWith {0};
private _vehs = [];
{
    private _v = _x getVariable ["AIC_rest", objNull];
    if (!isNull _v) then {_vehs pushBackUnique _v};
} forEach (units _group);
private _left = 0;
{
    private _v = _x;
    private _first = isNil {_v getVariable "AIC_restCall"};
    if (_first) then {_v setVariable ["AIC_restCall", time]};
    private _todo = [];
    {
        _x params ["_man"];
        if (isNull _man || {(_man getVariable ["AIC_rest", objNull]) isNotEqualTo _v}) then {continue};
        if (_first && {alive _man}) then {
            [_man, "batch", [["setCombatBehaviour", "AWARE"], ["forceWalk", false], ["allowGetIn", true]]] call AIC_fnc_do;
        };
        // aboard again, or no longer one of its crew
        if (!alive _man || {!alive _v} || {(group _man) isNotEqualTo _group} || {!isNull objectParent _man} || {captive _man}
            || {(_man getVariable ["AIC_down", -1]) >= 0}) then {
            // (at the very start he may still be on his way out)
            if (_first && {(objectParent _man) isEqualTo _v}) then {[_man, "orderGetIn", true] call AIC_fnc_do};
            _man setVariable ["AIC_rest", nil];
            continue;
        };
        _todo pushBack _x;
    } forEach (_v getVariable ["AIC_restCrew", []]);

    if (_todo isNotEqualTo [] && {_atOnce || {[(_todo apply {getPosATL (_x select 0)}) + [getPosATL _v]] call AIC_fnc_unseen}}) then {
        {
            _x params ["_man", "_role", "_path"];
            private _in = switch (_role) do {
                case "driver": {["moveInDriver", _v]};
                case "gunner": {["moveInGunner", _v]};
                case "commander": {["moveInCommander", _v]};
                default {["moveInTurret", [_v, _path]]};
            };
            [_man, "batch", [["orderGetIn", true], _in]] call AIC_fnc_do;
            _man setVariable ["AIC_rest", nil];
        } forEach _todo;
        _todo = [];
    };
    if (_todo isEqualTo []) then {
        _v setVariable ["AIC_restCrew", nil];
        _v setVariable ["AIC_restCall", nil];
        if (_v getVariable ["AIC_restHeld", false]) then {
            _v setVariable ["AIC_restHeld", nil];
            // (not one that stands for another reason, as in AIC_fnc_mineHold)
            if (alive _v && {isNil {_v getVariable "AIC_mineHeld"}} && {(["AIC_vehHeld", "AIC_followHeld", "AIC_columnHeld"] findIf {_v getVariable [_x, false]}) < 0}) then {
                [_v, "forceSpeed", -1] call AIC_fnc_do;
            };
        };
        continue;
    };
    if (_first) then {
        {
            _x params ["_man", "_role", "_path"];
            private _seat = switch (_role) do {
                case "driver": {["assignAsDriver", _v]};
                case "gunner": {["assignAsGunner", _v]};
                case "commander": {["assignAsCommander", _v]};
                default {["assignAsTurret", [_v, _path]]};
            };
            [_man, "batch", [_seat, ["orderGetIn", true]]] call AIC_fnc_do;
        } forEach _todo;
    };
    // (each time: the order that called them lifts the hold of the parking place)
    _v setVariable ["AIC_restHeld", true];
    [_v, "forceSpeed", 0] call AIC_fnc_do;
    _left = _left + count _todo;
} forEach _vehs;
_left
