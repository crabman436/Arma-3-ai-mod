/*
 * Name: AIC_fnc_mineWatch
 * Description:
 *   Looks after the commander's minefields once a second while there are any
 *   (scheduled, one per commander). While a crewed vehicle of our side or an
 *   ally is within AIC_MINE_OPEN m, the mines are taken up: our drivers know
 *   the way through. They are back when it has gone and nobody else is on
 *   them. Mines that went off are gone for good; a field without any left is
 *   dropped.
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
        private _near = (_pos nearEntities [["LandVehicle"], AIC_MINE_OPEN]) select {((crew _x) findIf {alive _x}) >= 0 && {!(_x isKindOf "StaticWeapon")}};
        private _ours = (_near findIf {
            private _s = side group effectiveCommander _x;
            _s in [west, east, independent] && {(_side getFriend _s) >= AIC_HOSTILE_FRIEND || {_s isEqualTo _side}}
        }) >= 0;
        if (_field get "open") then {
            if (!_ours && {(_near findIf {(_x distance2D _pos) < 30}) < 0}) then {
                {
                    private _mine = createMine ["ATMine", _x select 0, [], 0];
                    _side revealMine _mine;
                    _x set [1, _mine];
                } forEach (_field get "mines");
                _field set ["open", false];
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
