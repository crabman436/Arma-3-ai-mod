/*
    Function: AIC_fnc_removeCommander

    Description:
        Stops and removes the commander of a side (server only): disables
        and terminates its loop, deletes its debug markers, wakes every
        commanded group (dynamic simulation off, so no group stays frozen
        without a general) and releases its groups (they keep their current
        waypoints and AI behaviour). Transport helipads of the records and
        the motor pools of the bases (AIC_fnc_parkSlot: "heliPads" deleted,
        "parkSlots" / "heliSlots" and their "...Claims" keys removed) go too,
        and so do scout drones in the air (AIC_fnc_droneEnd). The depots
        (AIC_fnc_depotCycle) go with the last commander. His prisoners
        (AIC_fnc_surrenderCycle) are handed to another commander, their own
        if they have one; with none left they are free.

    Parameters:
        0: SIDE - side whose commander is removed

    Returns:
        BOOL - true if a commander was removed

    Example:
        [east] call AIC_fnc_removeCommander;
*/

params [["_side", sideUnknown, [sideUnknown]]];

if (!isServer) exitWith { false };
if (isNil "AIC_ns") then { call AIC_fnc_preInit; };
private _commanders = AIC_ns get "commanders";

private _cmd = _commanders getOrDefault [_side, createHashMap];
if (count _cmd == 0) exitWith { false };

_cmd set ["enabled", false];

private _handle = _cmd getOrDefault ["loopHandle", scriptNull];
if (!isNil "_handle" && { _handle isEqualType scriptNull } && { !isNull _handle } && { !scriptDone _handle }) then {
    terminate _handle;
};
_cmd set ["loopHandle", scriptNull];

private _cw = _cmd getOrDefault ["cacheWatch", scriptNull];
if (!isNil "_cw" && { _cw isEqualType scriptNull } && { !isNull _cw } && { !scriptDone _cw }) then {
    terminate _cw;
};
_cmd set ["cacheWatch", scriptNull];

// delete debug markers
{ deleteMarker _x; } forEach (_cmd getOrDefault ["markers", []]);
_cmd set ["markers", []];
_cmd deleteAt "markerMap";
_cmd deleteAt "markerState";

// vehicles under tow are let go, their crews with them
if ("motorPool" in _cmd) then {
    (_cmd getOrDefault ["settings", createHashMap, true]) set ["vehicleRecovery", false];
    [_cmd] call AIC_fnc_towCycle;
};

// the command post is taken down, its staff goes back to its squad
if (count (_cmd getOrDefault ["commandPost", createHashMap]) > 0) then {
    (_cmd getOrDefault ["settings", createHashMap, true]) set ["commandPost", false];
    [_cmd] call AIC_fnc_commandPost;
};

// wake every commanded group: parked groups must not stay frozen without a general.
// Groups flagged "AIC_noDynSim" were never touched by AIC and keep the mission maker's setting.
private _records = (values (_cmd getOrDefault ["groupData", createHashMap])) select { _x isEqualType createHashMap };
private _toWake = (_cmd getOrDefault ["groups", []]) select { _x isEqualType grpNull };
{
    _toWake pushBackUnique (_x getOrDefault ["group", grpNull]);
    _x set ["parked", false];
    [_x, _x getOrDefault ["group", grpNull], true] call AIC_fnc_letGo;
    _x set ["task", "IDLE"];
    _x set ["rideId", -1];

    // remove transport helipads left behind (drop-off LZ and helicopter pickup)
    [_x] call AIC_fnc_deleteHelipads;
} forEach _records;

// helipads of the helicopter parks (AIC_fnc_parkSlot)
{
    if (_x isEqualType createHashMap) then {
        { deleteVehicle _x; } forEach (_x getOrDefault ["heliPads", []]);
        _x set ["heliPads", []];
        // the park layouts and their claims go with the commander (set with
        // nil would keep the keys and break parkSlot's "laid out" test)
        _x deleteAt "heliSlots";
        _x deleteAt "parkSlots";
        _x deleteAt "heliSlotsClaims";
        _x deleteAt "parkSlotsClaims";
        _x deleteAt "parkDir";
        _x deleteAt "parkClaims";
        _x deleteAt "parkBad";
    };
} forEach (_cmd getOrDefault ["objectives", []]);

// drivers told to drive without lights (AIC_fnc_nightCycle)
[(values (_cmd getOrDefault ["darkDrivers", createHashMap])) apply { _x select 0 }] call AIC_fnc_lightsBack;
_cmd set ["darkDrivers", createHashMap];

// scout drones in the air: gone, and back on the men who sent them up
{ [_cmd, _x, "OVER"] call AIC_fnc_droneEnd; } forEach (values (_cmd getOrDefault ["drones", createHashMap]));

// pads of airlifts still under way (AIC_fnc_airliftCycle, lift key "pad")
{
    if (_y isEqualType createHashMap) then {
        private _pad = _y getOrDefault ["pad", objNull];
        if (_pad isEqualType objNull && { !isNull _pad }) then { deleteVehicle _pad; };
    };
} forEach (_cmd getOrDefault ["airlifts", createHashMap]);
_cmd set ["airlifts", createHashMap];

// marches end: automatic combat mode and road following back to default
{
    if (_x isEqualType grpNull && { !isNull _x }) then {
        if (!isNil { _x getVariable "AIC_hc" }) then {
            _x setVariable ["AIC_hc", nil, true];
        };
        _x setVariable ["AIC_suppress", nil];
        _x setVariable ["AIC_wounds", nil, true];
        [_x, false] call AIC_fnc_setMarch;
        // cached men come back (AIC_fnc_uncacheGroup)
        [_cmd, _x] call AIC_fnc_uncacheGroup;
        // garrison men held at their spots get their pathfinding back
        [_x, true] call AIC_fnc_garrisonPath;
    };
} forEach _toWake;

private _woken = 0;
{
    if (_x isEqualType grpNull && { !isNull _x } && { !(_x getVariable ["AIC_noDynSim", false]) } && { dynamicSimulationEnabled _x }) then {
        _x enableDynamicSimulation false;
        _woken = _woken + 1;
    };
} forEach _toWake;

// the wounded: back to a squad near by, or nobody looks after them any more
{
    private _u = _x getOrDefault ["unit", objNull];
    if (alive _u && { !((_x getOrDefault ["state", ""]) in ["UP", "GONE"]) } && { !([_cmd, _x, 0.25] call AIC_fnc_manUp) }) then { _u setDamage 1; };
} forEach (_cmd getOrDefault ["wounded", []]);
_cmd set ["wounded", []];

// his prisoners: another commander looks after them (their own first), or they are free
private _prisoners = _cmd getOrDefault ["prisoners", []];
_cmd set ["prisoners", []];
private _others = (values _commanders) select {(_x getOrDefault ["side", _side]) isNotEqualTo _side};
{
    private _entry = _x;
    private _pow = _entry getOrDefault ["group", grpNull];
    if (isNull _pow) then {continue};
    private _own = _others findIf {(_x get "side") isEqualTo (_entry getOrDefault ["side", sideUnknown])};
    if (_others isNotEqualTo []) then {
        private _heir = _others select (_own max 0);
        isNil {_heir set ["prisoners", (_heir getOrDefault ["prisoners", []]) + [_entry]]; true};
    } else {
        // (whom a player has tied up with ACE's cable ties stays his prisoner, without a rifle)
        private _tied = (units _pow) select {alive _x && {_x getVariable ["ace_captives_isHandcuffed", false]}};
        private _free = (units _pow) select {alive _x && {!(_x in _tied)}};
        {
            _x setVariable ["AIC_prisoner", nil];
            if (!isNull objectParent _x) then {[_x, "moveOut"] call AIC_fnc_do};
            [_x, "surrender", false] call AIC_fnc_do;
        } forEach _free;
        if (_tied isEqualTo []) then {
            _pow setVariable ["AIC_exclude", false, true];
            _pow setVariable ["AIC_prisoners", nil];
        } else {
            if (_free isNotEqualTo []) then {[_free, "joinSilent", createGroup [side _pow, true]] call AIC_fnc_do};
        };
    };
} forEach _prisoners;

// release groups
private _released = count (_cmd getOrDefault ["groups", []]);
_cmd set ["groups", []];
_cmd set ["groupData", createHashMap];
_cmd set ["cachedRecs", createHashMap];
_cmd set ["plan", []];

_commanders deleteAt _side;

// a depot belongs to its place, whoever holds it: gone when nobody commands any more
if (count _commanders == 0) then {
    {
        { { deleteVehicle _x; } forEach _y; } forEach (_x get "stacks");
    } forEach (AIC_ns getOrDefault ["depots", []]);
    AIC_ns deleteAt "depots";
};

["Commander for %1 removed, %2 groups released (%3 woken)", [_side, _released, _woken]] call AIC_fnc_log;

true
