/*
 * Name: AIC_fnc_crewOut
 * Description:
 *   Lets the crew of a standing vehicle out for a while (server; setting
 *   "baseLife"): to rest beside it, or to work on a damaged one. The gunner
 *   stays aboard and keeps watch; to rest, nobody leaves a vehicle without
 *   one. The men keep their places: the vehicle notes who sits where (object
 *   variable "AIC_restCrew": [man, "driver" / "commander" / "turret", turret
 *   path, a seat to fire from] each), a man's variable "AIC_rest" is the vehicle. Such a man counts as aboard
 *   for AIC_fnc_classifyGroup, AIC_fnc_groupPower and AIC_fnc_updateGroups,
 *   and AIC_fnc_driverOf finds the driver. Back in: AIC_fnc_crewBack.
 *
 * Parameters:
 *   0: GROUP  - the crew's group
 *   1: OBJECT - vehicle
 *   2: BOOL   - (optional) to work, also from a vehicle without a gunner, default false
 *
 * Returns:
 *   ARRAY - the men who get out ([] when it is not possible now)
 *
 * Example:
 *   private _men = [_group, _veh] call AIC_fnc_crewOut;
 */

params [["_group", grpNull, [grpNull]], ["_veh", objNull, [objNull]], ["_work", false, [false]]];

if (!isServer || {isNull _group} || {!alive _veh} || {(abs (speed _veh)) > 1} || {!isTouchingGround _veh} || {(locked _veh) > 1}
    || {(_veh getVariable ["AIC_restCrew", []]) isNotEqualTo []}) exitWith {[]};
// (the commander of a tank or a wheeled APC sits in a seat that fullCrew calls one to fire from, like a passenger's)
private _chief = commander _veh;
private _seats = (fullCrew [_veh, "", false]) select {
    _x params ["_man", "_role", "", "", ["_ffv", false]];
    alive _man && {(toLowerANSI _role) isNotEqualTo "cargo"} && {!_ffv || {_man isEqualTo _chief}}
};
if (((crew _veh) findIf {isPlayer _x}) >= 0 || {(_seats findIf {(group (_x select 0)) isNotEqualTo _group}) >= 0}) exitWith {[]};
private _gunner = gunner _veh;
if (!_work && {isNull _gunner || {!alive _gunner}}) exitWith {[]};

private _crew = [];
{
    _x params ["_man", "_role", "", "_path", ["_ffv", false]];
    if (_man isEqualTo _gunner || {captive _man} || {(_man getVariable ["AIC_down", -1]) >= 0}) then {continue};
    _crew pushBack [_man, toLowerANSI _role, _path, _ffv];
    _man setVariable ["AIC_rest", _veh];
    if (_man getVariable ["AIC_driveOff", false]) then {
        _man setVariable ["AIC_driveOff", nil];
        [_man, "enableAI", "MOVE"] call AIC_fnc_do;
    };
} forEach _seats;
if (_crew isEqualTo []) exitWith {[]};
_veh setVariable ["AIC_restCrew", _crew];
_veh setVariable ["AIC_restCall", nil];
private _men = _crew apply {_x select 0};
[_men, "batch", [
    ["doStop"], ["setCombatBehaviour", "SAFE"], ["forceWalk", true], ["setUnitPos", "AUTO"], ["doWatch", objNull],
    ["allowGetIn", false], ["orderGetIn", false], ["doGetOut"]
]] call AIC_fnc_do;
_men
