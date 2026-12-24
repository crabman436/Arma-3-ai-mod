/*
 * Name: AIC_fnc_zeusMen
 * Description:
 *   The living men a Zeus controls himself at the moment (remote control, of
 *   the game or of Zeus Enhanced: both name the player in the public unit
 *   variable "bis_fnc_moduleRemoteControl_owner"). isPlayer is false for
 *   them. A name left behind by a player who has gone does not count. Read
 *   again after AIC_ZEUS_READ s (AIC_ns "zeusMen").
 *
 * Parameters:
 *   none
 *
 * Returns:
 *   ARRAY - units
 *
 * Example:
 *   private _led = (leader _group) in (call AIC_fnc_zeusMen);
 */

#include "\z\aic\addons\main\script_component.hpp"

(AIC_ns getOrDefault ["zeusMen", [-1e6, []]]) params ["_at", "_men"];
if ((time - _at) < AIC_ZEUS_READ) exitWith {_men select {alive _x}};

// (a mission maker's camera man counts as a player here too)
private _players = allPlayers + (missionNamespace getVariable ["AIC_watchers", []]);
_men = if (_players isEqualTo []) then {[]} else {
    allUnits select {
        private _by = _x getVariable ["bis_fnc_moduleRemoteControl_owner", objNull];
        !isNull _by && {_by in _players}
    }
};
AIC_ns set ["zeusMen", [time, _men]];
_men
