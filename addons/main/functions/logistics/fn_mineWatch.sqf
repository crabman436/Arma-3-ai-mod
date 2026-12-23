/*
 * Name: AIC_fnc_mineWatch
 * Description:
 *   Looks after the commander's minefields once a second while there are any
 *   (scheduled, one per commander). While a crewed vehicle of our side or an
 *   ally is within AIC_MINE_OPEN m, the mines are taken up: our drivers know
 *   the way through. They are back when it has gone and nobody else is on
 *   them. Mines that went off are gone for good; a field without any left is
 *   dropped.
 *   A field from the start of the commander (AIC_fnc_layMines, keys "first",
 *   "laid") is laid here, where no player sees it. Until the time "first" that
 *   waits for vehicles of ours that are still to come along (AIC_fnc_oursComing),
 *   and it opens at three times the distance: everybody sets out at once then,
 *   and this script may have to wait for its turn.
 *   When the commander is switched off or removed the mines are taken up:
 *   nobody would open the road for our vehicles any more. A commander that is
 *   switched on again lays them back.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   Nothing (scheduled)
 *
 * Example:
 *   _cmd set ["mineWatch", [_cmd] spawn AIC_fnc_mineWatch];
 */

#include "\z\aic\addons\main\script_component.hpp"

params ["_cmd"];

private _side = _cmd getOrDefault ["side", sideUnknown];
while {(_cmd getOrDefault ["minefields", []]) isNotEqualTo [] && {(_cmd getOrDefault ["enabled", true]) isEqualTo true}} do {
    {
        private _field = _x;
        private _pos = _field get "pos";
        private _first = _field getOrDefault ["first", -1];
        private _near = (_pos nearEntities [["LandVehicle"], AIC_MINE_OPEN * ([1, 3] select (time < _first))]) select {((crew _x) findIf {alive _x}) >= 0 && {!(_x isKindOf "StaticWeapon")}};
        private _ours = (_near findIf {
            private _s = side group effectiveCommander _x;
            _s in [west, east, independent] && {(_side getFriend _s) >= AIC_HOSTILE_FRIEND || {_s isEqualTo _side}}
        }) >= 0;
        if (_field get "open") then {
            private _new = !(_field getOrDefault ["laid", true]);
            if (!_ours && {(_near findIf {(_x distance2D _pos) < 30}) < 0}
                && {!_new || {(time >= _first || {!([_cmd, _pos] call AIC_fnc_oursComing)}) && {[(_field get "mines") apply {_x select 0}] call AIC_fnc_unseen}}}) then {
                {
                    private _mine = createMine ["ATMine", _x select 0, [], 0];
                    _side revealMine _mine;
                    _x set [1, _mine];
                } forEach (_field get "mines");
                _field set ["open", false];
                if (_new) then {
                    _field set ["laid", true];
                    ["%1: %2 mines on the road at %3 from the start", [_side, count (_field get "mines"), mapGridPosition _pos]] call AIC_fnc_log;
                };
            };
        } else {
            _field set ["mines", (_field get "mines") select {!isNull (_x select 1) && {mineActive (_x select 1)}}];
            if (_ours) then {
                {deleteVehicle (_x select 1)} forEach (_field get "mines");
                _field set ["open", true];
            };
        };
    } forEach (_cmd get "minefields");
    // (layMines adds to a field that is still being laid: only drop those left empty)
    // (in one piece, or a field laid just now is lost)
    isNil {_cmd set ["minefields", (_cmd get "minefields") select {(_x get "mines") isNotEqualTo []}]};
    sleep 1;
};
// switched off or removed
{
    if (_x get "open") then {continue};
    // (those that went off already are not laid again)
    _x set ["mines", (_x get "mines") select {!isNull (_x select 1) && {mineActive (_x select 1)}}];
    {deleteVehicle (_x select 1)} forEach (_x get "mines");
    _x set ["open", true];
} forEach (_cmd getOrDefault ["minefields", []]);
