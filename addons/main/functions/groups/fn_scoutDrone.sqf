/*
 * Name: AIC_fnc_scoutDrone
 * Description:
 *   Is this a small drone that only looks: flown without a man aboard, a
 *   helicopter to the engine (Darter, Pelican) and without a weapon
 *   (AIC_fnc_vehicleWeapons)? Soldiers see one and may shoot at it, that is
 *   the engine's business; a commander does not take it for a contact: no
 *   alarm, no fighters, no garrisons woken for miles around. Called by
 *   AIC_fnc_hostileTargets, the "EnemyDetected" handlers
 *   (AIC_fnc_attachGroupEHs, AIC_fnc_hcAttach) and AIC_fnc_dynSimCycle.
 *   Not by AIC_fnc_cacheCycle: men who are stored as data are not there to
 *   be seen, so they have to come back for a drone as for anybody else.
 *
 * Parameters:
 *   0: OBJECT - vehicle, or a unit (its vehicle counts)
 *
 * Returns:
 *   BOOL
 *
 * Example:
 *   if ([_target] call AIC_fnc_scoutDrone) then { continue };
 */

params [["_thing", objNull, [objNull]]];

private _v = vehicle _thing;
!isNull _v && {unitIsUAV _v} && {_v isKindOf "Helicopter"} && {([_v] call AIC_fnc_vehicleWeapons) isEqualTo []}
