/*
 * Name: AIC_fnc_unseen
 * Description:
 *   Can something appear at these places without a player noticing? Not
 *   within AIC_READY_NEAR m of one, nor where he has a free line of sight to
 *   it within AIC_READY_SEEN m, whichever way he looks. (Whoever looks
 *   through a drone's camera or as Zeus is counted where his body is, and at
 *   the man he controls: AIC_fnc_zeusMen.)
 *
 * Parameters:
 *   0: ARRAY  - positions (ATL)
 *   1: NUMBER - (optional) m above the ground that must not be seen, default 2
 *   2: ARRAY  - (optional) who must not see it, default all living players
 *               and the men in the mission variable "AIC_watchers" (a mission
 *               maker's camera man)
 *
 * Returns:
 *   BOOL
 *
 * Example:
 *   if ([[_pos], 5] call AIC_fnc_unseen) then {...};
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_spots", [], [[]]], ["_height", 2, [0]], "_watchers"];

if (isNil "_watchers") then {
    _watchers = ((allPlayers - entities "HeadlessClient_F") + (missionNamespace getVariable ["AIC_watchers", []]) + (call AIC_fnc_zeusMen)) select {alive _x};
};
(_watchers findIf {
    private _man = _x;
    private _eye = eyePos _man;
    (_spots findIf {
        private _d = _man distance2D _x;
        _d < AIC_READY_NEAR || {_d < AIC_READY_SEEN && {
            ([vehicle _man, "VIEW"] checkVisibility [_eye, ATLToASL [_x select 0, _x select 1, (_x param [2, 0]) + _height]]) > 0
        }}
    }) >= 0
}) < 0
