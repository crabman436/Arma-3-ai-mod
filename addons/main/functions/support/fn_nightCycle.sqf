/*
 * Name: AIC_fnc_nightCycle
 * Description:
 *   At night (AIC_fnc_timeToNight 0; once per commander cycle):
 *     - Blackout (setting "blackout"): vehicles on the ground within
 *       AIC_BLACKOUT_ENEMY m of a known enemy or AIC_BLACKOUT_PLACE m of a
 *       place the enemy holds drive without lights. The commander keeps the
 *       list of the drivers told so (key "darkDrivers": hashValue of the man ->
 *       [man, vehicle, owner]); whoever is not on the new list, for whatever
 *       reason (far away, on foot, released, morning), may use lights again.
 *     - Hand flares (setting "handFlares"): a squad in a fight that is mostly
 *       without night vision sends up a flare over the enemy, every
 *       AIC_FLARE_PAUSE s at most and AIC_FLARES in all (record "flares",
 *       filled up when a new night begins).
 *   By day it only takes back the blackout.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   ARRAY - [vehicles without lights, flares sent up in this cycle]
 *
 * Example:
 *   [_cmd] call AIC_fnc_nightCycle;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer || {count _cmd == 0}) exitWith {[0, 0]};
private _night = ([] call AIC_fnc_timeToNight) == 0;
private _was = _cmd getOrDefault ["nightNow", false];
if (!_night && {!_was}) exitWith {[0, 0]};
_cmd set ["nightNow", _night];

private _now = time;
private _side = _cmd getOrDefault ["side", sideUnknown];
private _blackout = _night && {([_cmd, "blackout"] call AIC_fnc_getSetting) isEqualTo true};
private _useFlares = _night && {([_cmd, "handFlares"] call AIC_fnc_getSetting) isEqualTo true};
private _known = ((_cmd getOrDefault ["knownEnemies", []]) select {
    _x isEqualType createHashMap && {count (_x getOrDefault ["pos", []]) >= 2} && {(_now - (_x getOrDefault ["lastSeen", -1e6])) < AIC_EST_FRESH}
}) apply {_x get "pos"};
private _theirs = (((_cmd getOrDefault ["objectives", []]) + ([_cmd] call AIC_fnc_enemyBases)) select {
    private _o = _x getOrDefault ["owner", sideUnknown];
    _o in [west, east, independent] && {_o isNotEqualTo _side} && {(_side getFriend _o) < AIC_HOSTILE_FRIEND}
}) apply {_x get "pos"};

private _told = _cmd getOrDefault ["darkDrivers", createHashMap];
private _drivers = createHashMap;
private _sent = 0;
{
    private _rec = _x;
    if !(_rec isEqualType createHashMap) then {continue};
    private _g = _rec getOrDefault ["group", grpNull];
    if (isNull _g) then {continue};
    if (!_was) then {_rec deleteAt "flares"};
    private _type = _rec getOrDefault ["type", ""];

    if (_type in ["MOTOR", "MECH", "ARMOR", "ARTY", "SUPPORT"] || {(_rec getOrDefault ["transportOnly", false]) isEqualTo true}) then {
        // (on its way to a client or back, AIC_fnc_hcBalance, AIC_fnc_callHome: told in the next
        // cycle, on the new machine. The one it leaves would keep it for good)
        if (_g getVariable ["AIC_resettle", false] || {!local _g && {(_rec getOrDefault ["serverUntil", -1]) > _now}}) then {continue};
        private _done = [];
        {
            private _v = objectParent _x;
            if (isNull _v || {!(_v isKindOf "LandVehicle")} || {_v isKindOf "StaticWeapon"} || {_v in _done} || {(driver _v) isNotEqualTo _x} || {isPlayer _x}) then {continue};
            _done pushBack _v;
            // (one engine command each: hundreds of known men for every vehicle)
            if (!_blackout || {
                (_known inAreaArray [_v, AIC_BLACKOUT_ENEMY, AIC_BLACKOUT_ENEMY]) isEqualTo [] && {(_theirs inAreaArray [_v, AIC_BLACKOUT_PLACE, AIC_BLACKOUT_PLACE]) isEqualTo []}
            }) then {continue};
            // (told again when he drives another vehicle or has changed machines: AIC_fnc_lightsBack)
            private _entry = [_x, _v, owner _x];
            if ((_told getOrDefault [hashValue _x, []]) isNotEqualTo _entry || {!(_x getVariable ["AIC_dark", false])}) then {
                _x setVariable ["AIC_dark", true];
                [_x, "disableAI", "LIGHTS"] call AIC_fnc_do;
                [_v, "setPilotLight", false] call AIC_fnc_do;
            };
            _drivers set [hashValue _x, _entry];
        } forEach (units _g);
        continue;
    };

    if (!_useFlares || {_type isNotEqualTo "INF"} || {(_now - (_rec getOrDefault ["lastEngaged", -1e6])) > 40}
        || {(_now - (_rec getOrDefault ["flareTime", -1e6])) < AIC_FLARE_PAUSE} || {(_rec getOrDefault ["flares", AIC_FLARES]) <= 0}
        || {(_rec getOrDefault ["task", ""]) in ["AMBUSH", "LOOKOUT", "STAFF", "RECON"]}) then {continue};
    private _l = [_g, false] call AIC_fnc_groupLeader;
    if (isNull _l || {!isNull objectParent _l} || {isPlayer _l}) then {continue};
    private _near = _known select {private _d = _x distance2D _l; _d > 40 && {_d < AIC_FLARE_RANGE}};
    if (_near isEqualTo []) then {continue};
    private _share = [[_g]] call AIC_fnc_nightVisionShare;
    if (_share < 0 || {_share >= 0.5}) then {continue};
    // over the enemy, a little beyond him, so that he stands against the light
    private _best = _near select 0;
    {if ((_x distance2D _l) < (_best distance2D _l)) then {_best = _x}} forEach _near;
    private _p = _l getPos [((_l distance2D _best) + 40) min AIC_FLARE_RANGE, _l getDir _best];
    // (somebody else has lit it)
    if ((nearestObjects [[_p select 0, _p select 1, 100], ["FlareBase"], 200]) isNotEqualTo []) then {continue};
    private _flare = createVehicle ["F_40mm_White", [_p select 0, _p select 1, 140], [], 0, "CAN_COLLIDE"];
    _flare setVelocity [(wind select 0) * 0.5, (wind select 1) * 0.5, -2];
    _rec set ["flareTime", _now];
    _rec set ["flares", (_rec getOrDefault ["flares", AIC_FLARES]) - 1];
    _sent = _sent + 1;
} forEach (values (_cmd getOrDefault ["groupData", createHashMap]));

private _free = [];
{if !(_x in _drivers) then {_free pushBack (_y select 0)}} forEach _told;
[_free] call AIC_fnc_lightsBack;
_cmd set ["darkDrivers", _drivers];

if (_sent > 0) then {["%1: %2 squads send up flares", [_side, _sent]] call AIC_fnc_log};
[count _drivers, _sent]
