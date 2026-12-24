/*
    Function: AIC_fnc_clearRideFields

    Description:
        Resets transport pairing fields and deletes transient ride, airlift,
        paradrop, fast-rope, and LZ-tracking keys from a group record. Callers
        own helipad cleanup (AIC_fnc_deleteHelipads) before resetting a
        transport or VTOL turnaround record.

    Parameters:
        0: HASHMAP - group record

    Returns:
        BOOL - true if fields were cleared, false if the record was empty

    Example:
        [_rec] call AIC_fnc_clearRideFields;
*/

params [["_rec", createHashMap, [createHashMap]]];

if (count _rec == 0) exitWith { false };

_rec set ["transport", grpNull];
_rec set ["transportVeh", objNull];
_rec set ["final", createHashMap];
_rec set ["transportPhase", ""];
_rec set ["riders", []];
{
    _rec deleteAt _x;
} forEach [
    "airlift", "pickupPos", "dropPos", "wpLoad", "wpUnload", "wpGetIn", "getInWait",
    "cargoOutTime", "phaseTime", "rideLimit", "getInFallback", "getInFallbackTime",
    "nearPickupTime", "nearDropTime", "hoverTime", "landOrderTime", "approachTime",
    "pickupLzMoved", "pickupLzMovedTries", "dropLzMoved", "dropLzMovedTries",
    "hotLzMoved", "hotLzMovedTries", "statusTime", "allAboardTime",
    "paraStarted", "paraTime", "paradrop", "paraLanding", "insert", "pickupHot",
    "rider", "kickCount", "kickTime", "lzMoveState", "badLz", "dzRunIn",
    "ropeBusy", "ropeDone", "ropeFailed", "ropeTime", "ropeLeft", "ropeAce",
    "rideId", "aborting", "abortTime", "homeTried", "airSince", "airFlight", "airGone", "airCheck",
    "helpLz", "helpLzTries", "helpDrop", "airVia", "airStart", "airHour", "airOff", "airAttack"
];

true
