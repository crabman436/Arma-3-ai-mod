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
        4: ARRAY  - (optional) which men of the group look (a lookout on a roof,
                    AIC_fnc_bestEyes): all of them, one pair of glasses in the
                    group is enough. Each enemy squad still gets one look,
                    that of the man who sees it best. [] = one man, the one
                    with the glasses, also when none of these is fit any more

    Returns:
        ARRAY - who was made out in this look (objects)

    Example:
        private _new = [_team, west, _enemyPos, 4] call AIC_fnc_scanGround;
*/

#include "\z\aic\addons\main\script_component.hpp"

params [["_group", grpNull, [grpNull]], ["_side", sideUnknown, [sideUnknown]], ["_towards", [], [[]]], ["_for", 4, [0]], ["_who", [], [[]]]];

private _men = (units _group) select { alive _x && { (_x getVariable ["AIC_down", -1]) < 0 } && { !captive _x } };
if (_men isEqualTo []) exitWith { [] };
// the man with the glasses, else whoever leads; in a vehicle its sights
private _i = _men findIf { !isNull objectParent _x && { !((objectParent _x) isKindOf "StaticWeapon") } && { _x isNotEqualTo (driver objectParent _x) } };
if (_i < 0) then { _i = _men findIf { (binocular _x) isNotEqualTo "" }; };
private _eyes = _men arrayIntersect _who;
if (_eyes isEqualTo []) then { _eyes = [_men select (_i max 0)] };
private _range = [AIC_SCAN_EYES, AIC_SCAN_GLASSES] select (_i >= 0);
if (([] call AIC_fnc_timeToNight) isEqualTo 0) then {
    _range = _range min ([AIC_SCAN_DARK, AIC_SCAN_NVG] select ((_eyes findIf { (hmd _x) isNotEqualTo "" || { !isNull objectParent _x } }) >= 0));
};
_range = (_range * (1 - fog) ^ 2) min viewDistance;
if (_range < 50) exitWith { [] };

private _from = getPosATL (_eyes select 0);
private _look = if (_towards isEqualTo []) then { -1 } else { _from getDir _towards };
// whoever is hostile, wherever he is: gathered once for all the groups that look out within the same half second
// (every squad at its posts looks out, and that list is the same for all of them)
private _lists = AIC_ns getOrDefault ["scanFoes", createHashMap, true];
(_lists getOrDefault [_side, [-1, []]]) params ["_when", "_foes"];
if (_when < 0 || { abs (time - _when) > 0.5 }) then {
    _foes = [];
    {
        if ((_side getFriend _x) < AIC_HOSTILE_FRIEND) then { { _foes append units _x } forEach (groups _x) };
    } forEach [west, east, independent];
    _lists set [_side, [time, _foes]];
};
// the enemy squads in reach: hash -> who of them is there, on foot, or the vehicle he is in. Only the enemy's
// men are gone through: around a squad in a town stand hundreds of its own
private _squads = createHashMap;
private _seen = createHashMap; // vehicles looked at
{
    if (!alive _x) then { continue };
    private _t = vehicle _x;
    if (_t isNotEqualTo _x) then {
        if ((hashValue _t) in _seen) then { continue };
        _seen set [hashValue _t, true];
        if (!alive _t || { !(_t isKindOf "LandVehicle" || { _t isKindOf "Ship" }) }) then { continue };
    };
    if ((_t distance2D _from) > _range) then { continue };
    private _g = group effectiveCommander _t;
    if (isNull _g || { (_side getFriend (side _g)) >= AIC_HOSTILE_FRIEND } || { !((side _g) in [west, east, independent]) }) then { continue };
    (_squads getOrDefault [hashValue _g, [], true]) pushBack _t;
} forEach (_foes inAreaArray [_from, _range + 50, _range + 50]);
if (count _squads == 0) exitWith { [] };

private _found = [];
private _left = keys _squads;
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
    private _aim = if (_isMan) then { eyePos _t } else { aimPos _t };
    // (of those who look the one who sees it best)
    private _clear = 0;
    private _d = _range;
    {
        private _c = [vehicle _x, "VIEW", _t] checkVisibility [eyePos _x, _aim];
        if (_c > _clear) then { _clear = _c; _d = _x distance _t };
        if (_clear > 0.8) exitWith {};
    } forEach _eyes;
    if (_clear < 0.1) then { continue };
    private _moves = (vectorMagnitude velocity _t) > 0.7;
    private _shows = if (_isMan) then {
        (switch (stance _t) do { case "CROUCH": { 0.6 }; case "PRONE": { 0.15 }; default { 1 } }) * ([0.4, 1] select _moves)
    } else { [0.8, 2] select _moves };
    // (a walking man half way out is made out in about 15 s)
    private _p = (_clear * _shows * (1 - (_d min _range) / _range) * 0.5) min 0.9;
    if ((random 1) < 1 - (1 - _p) ^ (_for / 4)) then { _found pushBack _t; };
};
{ [_group, "reveal", [_x, 2]] call AIC_fnc_do; } forEach _found;
_found
