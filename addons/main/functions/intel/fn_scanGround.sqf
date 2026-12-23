/*
    Function: AIC_fnc_scanGround

    Description:
        One look over the ground by a group that is out to watch (lookouts,
        scouts at their overwatch point). The engine's men never lift their
        field glasses: lying in the grass they notice a squad that walks
        towards them at less than 200 m. Here the man with the glasses (or a
        vehicle's crew with its sights) looks at every enemy squad within
        reach, at one of its men, chosen anew every time; where there are more
        than AIC_SCAN_LOOKS squads, at that many of them, others every time.
        Whether he makes it out is a matter of chance: more likely when
        it is near, upright and on the move, less likely behind leaves,
        crouching or lying still, impossible behind a hill or a house. By
        night a group without night vision sees AIC_SCAN_DARK m, fog shortens
        it at any time. What he makes out his group knows from then on
        ("reveal"). Enemies the group knows already are left out. Called
        again and again by whoever watches; server only.

    Parameters:
        0: GROUP  - the group that watches
        1: SIDE   - its side (hostile: friendship below AIC_HOSTILE_FRIEND)
        2: ARRAY  - (optional) the way they look (a position): only what is
                    within 100 degrees of it to either side; [] = all round
        3: NUMBER - (optional) s since the last look, default 4: a longer
                    look finds more

    Returns:
        ARRAY - who was made out in this look (objects)

    Example:
        private _new = [_team, west, _enemyPos, 4] call AIC_fnc_scanGround;
*/

#include "\z\aic\addons\main\script_component.hpp"

params [["_group", grpNull, [grpNull]], ["_side", sideUnknown, [sideUnknown]], ["_towards", [], [[]]], ["_for", 4, [0]]];

private _men = (units _group) select { alive _x && { (_x getVariable ["AIC_down", -1]) < 0 } && { !captive _x } };
if (_men isEqualTo []) exitWith { [] };
// the man with the glasses, else whoever leads; in a vehicle its sights
private _i = _men findIf { !isNull objectParent _x && { !((objectParent _x) isKindOf "StaticWeapon") } && { _x isNotEqualTo (driver objectParent _x) } };
if (_i < 0) then { _i = _men findIf { (binocular _x) isNotEqualTo "" }; };
private _man = _men select (_i max 0);
private _range = [AIC_SCAN_EYES, AIC_SCAN_GLASSES] select (_i >= 0);
if (([] call AIC_fnc_timeToNight) isEqualTo 0) then {
    _range = _range min ([AIC_SCAN_DARK, AIC_SCAN_NVG] select ((hmd _man) isNotEqualTo "" || { !isNull objectParent _man }));
};
_range = (_range * (1 - fog) ^ 2) min viewDistance;
if (_range < 50) exitWith { [] };

private _eye = eyePos _man;
private _from = getPosATL _man;
private _look = if (_towards isEqualTo []) then { -1 } else { _from getDir _towards };
// nobody hostile in reach: nothing to sort out. (Every squad at its posts looks out, most of them
// far from any enemy, and what stands around them are hundreds of their own)
private _foes = [];
{
    if ((_side getFriend _x) < AIC_HOSTILE_FRIEND) then { { _foes append units _x } forEach (groups _x) };
} forEach [west, east, independent];
if ((_foes inAreaArray [_from, _range + 50, _range + 50]) isEqualTo []) exitWith { [] };
// the enemy squads there: hash -> who of them is in reach (false: not an enemy, so that
// friend or foe is asked once for a group and not for each of its men)
private _squads = createHashMap;
{
    if (!alive _x) then { continue };
    private _g = group effectiveCommander _x;
    if (isNull _g) then { continue };
    private _h = hashValue _g;
    if !(_h in _squads) then {
        private _s = side _g;
        _squads set [_h, [false, []] select (_s in [west, east, independent] && { (_side getFriend _s) < AIC_HOSTILE_FRIEND })];
    };
    private _list = _squads get _h;
    if (_list isEqualType []) then { _list pushBack _x };
} forEach (_from nearEntities [["CAManBase", "LandVehicle", "Ship"], _range]);

private _found = [];
private _left = (keys _squads) select { (_squads get _x) isEqualType [] };
private _looks = 0;
while { _looks < AIC_SCAN_LOOKS && { _left isNotEqualTo [] } } do {
    // one look for each squad, in no fixed order: those behind a hill must not take all the looks
    private _new = (_squads get (_left deleteAt floor random count _left)) select {
        !captive effectiveCommander _x
        && { _look < 0 || { abs (((_from getDir _x) - _look + 540) % 360 - 180) <= 100 } }
        && { (_group knowsAbout _x) <= 1.4 }
    };
    if (_new isEqualTo []) then { continue };
    _looks = _looks + 1;
    private _t = selectRandom _new;
    private _isMan = _t isKindOf "CAManBase";
    private _clear = [vehicle _man, "VIEW", _t] checkVisibility [_eye, if (_isMan) then { eyePos _t } else { aimPos _t }];
    if (_clear < 0.1) then { continue };
    private _moves = (vectorMagnitude velocity _t) > 0.7;
    private _shows = if (_isMan) then {
        (switch (stance _t) do { case "CROUCH": { 0.6 }; case "PRONE": { 0.15 }; default { 1 } }) * ([0.4, 1] select _moves)
    } else { [0.8, 2] select _moves };
    // (a walking man half way out is made out in about 15 s)
    private _p = (_clear * _shows * (1 - (_man distance _t) / _range) * 0.5) min 0.9;
    if ((random 1) < 1 - (1 - _p) ^ (_for / 4)) then { _found pushBack _t; };
};
{ [_group, "reveal", [_x, 2]] call AIC_fnc_do; } forEach _found;
_found
