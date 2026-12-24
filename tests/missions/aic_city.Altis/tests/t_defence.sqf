// the fight for a town block by block (AIC_fnc_townDefence): twelve squads and
// four car pairs hold Kavala; a strong force breaks into one outer block. The
// squad there gives the block up and takes one behind it, covered by smoke;
// the block counts as lost and nobody is sent there; groups not in contact
// counter-attack it with superior strength while the planner leaves them
// alone; with the enemy gone the block is held again
private _id = "DEFENCE";
private _loc = (nearestLocations [[3600, 13100, 0], ["NameCityCapital", "NameCity"], 2500]) param [0, locationNull];
if (isNull _loc) exitWith { [_id, "no city near Kavala's grid on this map"] call AIC_T_skip; };
private _pos = locationPosition _loc;
_pos = [_pos select 0, _pos select 1, 0];
private _c = [west] call AIC_T_cmd;
private _gd = _c get "groupData";
private _obj = [_c, _pos, text _loc, 600, 3, "LOCATION"] call AIC_fnc_addObjective;
_obj set ["owner", west];
private _objId = _obj get "id";
private _layout = [_obj] call AIC_fnc_garrisonLayout;
private _blocks = _layout get "blocks";
private _builtR = _layout get "builtR";

// --- the garrison: every squad on its block already
private _squads = [];
{ _squads pushBack ([west, _x select 1, 8] call AIC_T_squad); } forEach (_blocks select [0, 12]);
private _vGroups = [];
{
    if ((_x select 4) isEqualTo [] || { count _vGroups >= 5 }) then { continue };
    private _v = ["B_MRAP_01_hmg_F", (_x select 4) select 0] call AIC_T_veh;
    _vGroups pushBack (_v select 1);
} forEach (_blocks select [12]);
{ { _x allowDamage false; } forEach units _x; } forEach (_squads + _vGroups);
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
{ [_c, _x, "DEFEND", _pos, _objId, true] call AIC_fnc_issueOrder; } forEach (_squads + _vGroups);
private _reserves = { ((_gd get hashValue _x) getOrDefault ["townReserve", false]) isEqualTo true } count _vGroups;
[_id, _reserves == 1, format ["%1 of %2 vehicle groups is the reserve", _reserves, count _vGroups]] call AIC_T_check;

// --- the enemy: 24 men around the outermost squad's block, known to it
private _hit = grpNull;
private _far = -1;
{
    private _r = _gd get hashValue _x;
    private _d = (_r getOrDefault ["defendPost", _pos]) distance2D _pos;
    if (_d > _far) then { _far = _d; _hit = _x; };
} forEach _squads;
private _hr = _gd get hashValue _hit;
private _block = _hr get "defendBlock";
private _post = +(_hr get "defendPost");
[_id, _far > 0.3 * _builtR, format ["the outermost squad holds block %1, %2 m out", _block, round _far]] call AIC_T_check;
private _dir = _pos getDir _post;
private _enemy = [];
for "_i" from 0 to 2 do {
    private _g = [east, _post getPos [50, _dir + (_i - 1) * 60], 8] call AIC_T_squad;
    { _x disableAI "MOVE"; _x allowDamage false; _x disableAI "AUTOTARGET"; } forEach units _g;
    _g setCombatMode "BLUE";
    _enemy pushBack _g;
};
{ _x setCombatMode "BLUE"; } forEach _squads;
sleep 1;
private _fnc_know = {
    { { (leader _hit) reveal [_x, 4]; } forEach units _x; } forEach _enemy;
    sleep 1;
    [_c] call AIC_fnc_updateGroups;
    [_c] call AIC_fnc_gatherIntel;
};
call _fnc_know;
private _known = 0;
{ if (((_x getOrDefault ["pos", [0, 0, 0]]) distance2D _post) < 150) then { _known = _known + (_x getOrDefault ["power", 0]); }; } forEach (_c get "knownEnemies");
[_id, _known > 15, format ["the enemies in the block are known (power %1)", _known toFixed 1]] call AIC_T_check;

// not hit: it holds
[_c] call AIC_fnc_townDefence;
[_id, (_hr get "defendBlock") isEqualTo _block, "a squad that is not under fire keeps its block"] call AIC_T_check;

// hit: it falls back
private _smoke = { "SmokeShell" in magazines _x } count units _hit;
_hr set ["lastHit", time];
_hr set ["lastEngaged", time];
// (with "defenceInDepth" off it stays where it is)
(_c get "settings") set ["defenceInDepth", false];
private _n = [_c] call AIC_fnc_townDefence;
[_id, _n == 0 && { (_hr get "defendBlock") isEqualTo _block }, format ["with ""defenceInDepth"" off nobody falls back (%1 orders)", _n]] call AIC_T_check;
(_c get "settings") set ["defenceInDepth", true];
_n = [_c] call AIC_fnc_townDefence;
private _new = _hr get "defendBlock";
private _newPost = _hr get "defendPost";
[_id, _n > 0 && { _new isNotEqualTo _block } && { (_newPost distance2D _pos) <= _far + 30 }, format ["outmatched it takes block %1, %2 m from the centre instead of %3 m", _new, round (_newPost distance2D _pos), round _far]] call AIC_T_check;
private _enemyC = getPosATL leader (_enemy select 1);
[_id, (_newPost distance2D _enemyC) > (_post distance2D _enemyC) + 50, format ["the new post lies %1 m from the enemy, the old one %2 m", round (_newPost distance2D _enemyC), round (_post distance2D _enemyC)]] call AIC_T_check;
[_id, _block in (_c get "lostBlocks"), "the block counts as lost"] call AIC_T_check;
sleep 3;
private _smokeNow = { "SmokeShell" in magazines _x } count units _hit;
[_id, _smokeNow < _smoke || { count (_post nearObjects ["SmokeShell", 250]) > 0 }, format ["smoke covers it (%1 men with a smoke grenade, %2 before)", _smokeNow, _smoke]] call AIC_T_check;
// a new squad is not sent there
private _late = [west, _post getPos [150, _dir + 180], 8] call AIC_T_squad;
sleep 0.5;
[_c] call AIC_fnc_registerGroups;
[_c, _late, "DEFEND", _pos, _objId, true] call AIC_fnc_issueOrder;
[_id, ((_gd get hashValue _late) get "defendBlock") isNotEqualTo _block, "a newcomer gets another block"] call AIC_T_check;

// --- the counter-attack
sleep 21;
call _fnc_know;
_n = [_c] call AIC_fnc_townDefence;
private _jobs = (_squads + _vGroups + [_late]) select { ((_gd get hashValue _x) getOrDefault ["townJob", []]) isNotEqualTo [] };
private _power = 0;
{ _power = _power + ((_gd get hashValue _x) get "power"); } forEach _jobs;
[_id, count _jobs >= 2 && { count _jobs <= 6 } && { _power >= 1.5 * _known }, format ["%1 groups (power %2) counter-attack %3", count _jobs, _power toFixed 1, _known toFixed 1]] call AIC_T_check;
[_id, !(_hit in _jobs) && { (_jobs findIf { ((_gd get hashValue _x) get "task") isNotEqualTo "ATTACK" }) < 0 }, "not the squad that just fell back; all of them on ATTACK"] call AIC_T_check;
// the planner leaves them alone
private _plan = [_c] call AIC_fnc_allocateForces;
[_id, (_plan findIf { (_x get "group") in _jobs }) < 0, "the planner leaves them alone"] call AIC_T_check;

// --- the enemy is beaten: the block is held again
{ { deleteVehicle _x; } forEach units _x; } forEach _enemy;
_c set ["knownEnemies", []];
private _t0 = time;
waitUntil {
    sleep 5;
    [_c] call AIC_fnc_townDefence;
    [_c] call AIC_fnc_monitorOrders;
    !(_block in (_c get "lostBlocks")) || { time - _t0 > 300 }
};

private _on = (_squads + [_late]) select { private _r = _gd get hashValue _x; (_r getOrDefault ["defendBlock", ""]) isEqualTo _block && { (_r get "task") isEqualTo "DEFEND" } };
[_id, !(_block in (_c get "lostBlocks")) && { _on isNotEqualTo [] }, format ["%1 s after the enemy is gone %2 squad(s) hold the block again", round (time - _t0), count _on]] call AIC_T_check;
_t0 = time;
waitUntil { sleep 5; [_c] call AIC_fnc_townDefence; [_c] call AIC_fnc_monitorOrders; (_jobs findIf { ((_gd get hashValue _x) getOrDefault ["townJob", []]) isNotEqualTo [] }) < 0 || { time - _t0 > 120 } };
[_id, (_jobs findIf { private _r = _gd get hashValue _x; (_r getOrDefault ["townJob", []]) isNotEqualTo [] || { (_r get "task") isNotEqualTo "DEFEND" } }) < 0, "the other counter-attackers are back in the garrison"] call AIC_T_check;

// --- two lost blocks, one empty, one held: the squad that takes the empty one stays with it ----
private _lostMap = _c get "lostBlocks";
{ _lostMap deleteAt _x; } forEach (keys _lostMap);
// (more than 150 m apart: an enemy in one of them must not count for the other)
private _yb = _blocks select 0;
private _xb = [];
private _near = 1e9;
{ private _d = (_x select 1) distance2D (_yb select 1); if (_d > 170 && { _d < _near }) then { _near = _d; _xb = _x; }; } forEach _blocks;
{ _lostMap set [_x select 0, [time - 1000, _x select 1, _objId]]; } forEach [_xb, _yb];
// (they are looked at in this order: the empty one has to be the first)
if ((keys _lostMap select 0) isNotEqualTo (_xb select 0)) then { private _swap = _xb; _xb = _yb; _yb = _swap; };
private _sq = _squads select [0, 2];
private _shared = "";
{ if !((_x select 0) in [_xb select 0, _yb select 0]) exitWith { _shared = _x select 0; }; } forEach _blocks;
{
    private _r = _gd get hashValue _x;
    _r set ["defendBlock", _shared]; _r set ["defendBand", "core"]; _r set ["task", "DEFEND"]; _r set ["objective", _objId];
    _r set ["lastEngaged", -1e6]; _r set ["fallbackTime", -1e6]; _r set ["lastHit", -1e6];
    _r deleteAt "townJob";
} forEach _sq;
(_c get "blockClaims") set [_shared, +_sq];
// (only these two are free, and the first is the nearest to both blocks: without the memory of
// who got a block it would be sent on to the other one as well)
(_gd get hashValue (_sq select 1)) set ["defendBand", "outer"];
{ if !(_x in _sq) then { (_gd get hashValue _x) set ["lastEngaged", time]; }; } forEach (_squads + _vGroups + [_late]);
{
    private _spot = (_yb select 1) getPos [[215, 515] select _forEachIndex, (_yb select 1) getDir (_xb select 1)];
    { _x setPosATL [(_spot select 0) + random 3, (_spot select 1) + random 3, 0]; } forEach units _x;
} forEach _sq;
sleep 1;
_c set ["knownEnemies", [createHashMapFromArray [["pos", +(_yb select 1)], ["power", 2], ["lastSeen", time], ["type", "INF"]]]];
private _empty = 0;
{ if (((_x get "pos") distance2D (_xb select 1)) < 150) then { _empty = _empty + 1; }; } forEach (_c get "knownEnemies");
[_id, _empty == 0 && { ((leader (_sq select 0)) distance2D (_yb select 1)) > 200 } && { ((leader (_sq select 0)) distance2D (_xb select 1)) < 500 }, format ["setup: blocks %1 m apart, the enemy only in one, the free squad %2 m from the empty one", round _near, round ((leader (_sq select 0)) distance2D (_xb select 1))]] call AIC_T_check;
[_c] call AIC_fnc_townDefence;
private _took = (_squads + [_late]) select { ((_gd get hashValue _x) getOrDefault ["defendBlock", ""]) isEqualTo (_xb select 0) };
private _twice = _took select { ((_gd get hashValue _x) getOrDefault ["townJob", []]) isNotEqualTo [] || { ((_gd get hashValue _x) get "task") isNotEqualTo "DEFEND" } };
private _others = (_squads + _vGroups + [_late]) select { (((_gd get hashValue _x) getOrDefault ["townJob", [""]]) select 0) isEqualTo (_yb select 0) };
[_id, !((_xb select 0) in _lostMap) && { _took isNotEqualTo [] } && { _twice isEqualTo [] } && { count _others == 1 }, format ["%1 squad(s) take the empty block, %2 of them get a second order, %3 counter-attack the other", count _took, count _twice, count _others]] call AIC_T_check;

// --- one man seen of an enemy squad in the street: a whole squad holds, one at half strength is outmatched and falls back ----
{ _lostMap deleteAt _x } forEach (keys _lostMap);
private _all = _squads + _vGroups + [_late];
private _lone = (_squads - _sq) select 0;
private _lr = _gd get hashValue _lone;
private _at = [];
{
    private _p = _x select 1;
    if ((_x select 2) > 0.5 * _builtR && { (_all findIf { _x isNotEqualTo _lone && { ((leader _x) distance2D _p) < 150 } }) < 0 }) exitWith { _at = _x };
} forEach _blocks;
if (_at isEqualTo []) then {
    [_id, "no outer block without other squads near it"] call AIC_T_skip;
} else {
    { _x setPosATL [((_at select 1) select 0) + random 3, ((_at select 1) select 1) + random 3, 0] } forEach units _lone;
    sleep 1;
    _c set ["knownEnemies", [createHashMapFromArray [["pos", (_at select 1) getPos [90, _pos getDir (_at select 1)]], ["power", 1.2], ["lastSeen", time], ["type", "INF"]]]];
    private _stays = [];
    {
        _x params ["_strength", "_power"];
        {
            _lr set _x;
        } forEach [["defendBlock", _at select 0], ["defendPost", +(_at select 1)], ["task", "DEFEND"], ["objective", _objId], ["lastHit", time], ["lastEngaged", time], ["fallbackTime", -1e6], ["strength", _strength], ["power", _power]];
        { _lr deleteAt _x } forEach ["townJob", "holdOut"];
        [_c] call AIC_fnc_townDefence;
        _stays pushBack ((_lr get "defendBlock") isEqualTo (_at select 0));
    } forEach [[1, 10], [0.5, 5]];
    [_id, _stays isEqualTo [true, false], format ["one man of an enemy squad is seen 90 m away: a whole squad keeps its block (%1), one at half strength gives it up (%2)", _stays select 0, !(_stays select 1)]] call AIC_T_check;
};
