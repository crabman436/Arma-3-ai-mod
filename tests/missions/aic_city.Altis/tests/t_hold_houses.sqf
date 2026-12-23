// men in the houses of their own town hold on (setting "holdHouses", AIC_fnc_inHouses,
// AIC_fnc_holdOut): with three of eight dead a squad in the open runs, one in its houses
// does not. With six dead it breaks too, but takes the next block; with no block left it
// stays; it leaves when the way out is free. Off: it runs like the others. In a lost
// town the last men give up by day after a long quiet and slip away in the dark
private _id = "HOUSES";
private _loc = (nearestLocations [[3600, 13100, 0], ["NameCityCapital", "NameCity"], 2500]) param [0, locationNull];
if (isNull _loc) exitWith { [_id, "no city near Kavala's grid on this map"] call AIC_T_skip; };
private _pos = locationPosition _loc;
_pos = [_pos select 0, _pos select 1, 0];
private _date = date;
setDate [2035, 6, 21, 12, 0];
private _c = [west, [["holdHouses", true], ["surrender", true], ["cacheDistance", 0], ["replanOnContact", false]]] call AIC_T_cmd;
private _set = _c get "settings";
private _gd = _c get "groupData";
private _obj = [_c, _pos, text _loc, 600, 3, "LOCATION"] call AIC_fnc_addObjective;
_obj set ["owner", west];
private _objId = _obj get "id";
private _layout = [_obj] call AIC_fnc_garrisonLayout;
private _builtR = _layout get "builtR";
// blocks outside the middle with houses enough for a squad
private _outer = (_layout get "blocks") select { (_x select 2) > 0.45 * _builtR && { (_x select 2) < 0.9 * _builtR } };
private _fnc_spots = {
    private _all = [];
    { _all append (_x buildingPos -1); } forEach (nearestObjects [_this, ["House"], 80]);
    _all select [0, 8]
};
_outer = _outer select { count ((_x select 1) call _fnc_spots) == 8 };
[_id, count _outer >= 5, format ["%1 blocks outside the middle have houses for a squad", count _outer]] call AIC_T_check;
if (count _outer < 5) exitWith { setDate _date; };

// a squad of eight on that block, every man at a place in a house (or in the street)
private _fnc_squad = {
    params ["_block", ["_inside", true]];
    private _post = _block select 1;
    private _g = [west, _post, 8] call AIC_T_squad;
    { _x setSkill 0.5; _x disableAI "MOVE"; } forEach (units _g);
    _g setCombatMode "BLUE";
    sleep 1;
    [_c] call AIC_fnc_registerGroups;
    [_c] call AIC_fnc_updateGroups;
    private _r = _gd get hashValue _g;
    _r set ["takeBlock", _block select 0];
    [_c, _g, "DEFEND", _pos, _objId, true] call AIC_fnc_issueOrder;
    if (_inside) then {
        private _spots = _post call _fnc_spots;
        { private _p = _spots select _forEachIndex; _x setPosATL _p; _x setVariable ["AIC_buildingPos", _p]; } forEach (units _g);
    };
    sleep 1;
    [_g, _r]
};
// so many of its men are left, the others fell just now
private _fnc_losses = {
    params ["_g", "_left"];
    { if (_forEachIndex >= _left) then { _x setDamage 1; }; } forEach ((units _g) select { alive _x });
    private _log = (_c getOrDefault ["lossLog", []]) select { (_x select 2) isNotEqualTo hashValue _g };
    for "_i" from 1 to (8 - _left) do { _log pushBack [time, "U", hashValue _g, ""]; };
    _c set ["lossLog", _log];
};
private _fnc_contact = {
    params ["_at", ["_type", "INF"]];
    createHashMapFromArray [["pos", [_at select 0, _at select 1, 0]], ["power", 16], ["count", 12], ["type", _type], ["side", east], ["lastSeen", time], ["known", []], ["airborne", _type isEqualTo "HELI"], ["group", grpNull]]
};
private _fnc_look = {
    params ["_contacts", "_r", "_hitAgo"];
    { _x set ["lastSeen", time]; } forEach _contacts;
    _c set ["knownEnemies", _contacts];
    _c set ["threats", _contacts apply { createHashMapFromArray [["pos", _x get "pos"], ["power", 16], ["count", 12], ["contacts", []]] }];
    _c set ["threatRev", (_c getOrDefault ["threatRev", 0]) + 1];
    { _x set ["lastHit", time - _hitAgo]; } forEach _r;
    [_c] call AIC_fnc_updateGroups;
};
private _fnc_left = { (_this getOrDefault ["task", ""]) isEqualTo "RETREAT" && { count (_this getOrDefault ["recover", createHashMap]) > 0 } && { !("holdOut" in _this) } };
private _fnc_stays = { (_this getOrDefault ["task", ""]) isEqualTo "DEFEND" && { "holdOut" in _this } };

// --- three of eight dead: in the houses and in the street
([_outer select 0] call _fnc_squad) params ["_g1", "_r1"];
([_outer select 1, false] call _fnc_squad) params ["_g2", "_r2"];
private _out = { params ["", "_post"]; _post getPos [100, _pos getDir _post] };
private _near = [(_outer select 0) call _out] call _fnc_contact;
private _near2 = [(_outer select 1) call _out] call _fnc_contact;
[_g1, 5] call _fnc_losses;
[_g2, 5] call _fnc_losses;
sleep 1;
[[_near, _near2], [_r1, _r2], 0] call _fnc_look;
[_id, (_r1 get "task") isEqualTo "DEFEND" && { !("holdOut" in _r1) } && { (_r1 get "morale") >= 0.35 }, format ["in its houses a squad with 3 of 8 dead holds (morale %1)", (_r1 get "morale") toFixed 2]] call AIC_T_check;
[_id, _r2 call _fnc_left, format ["in the street it breaks and falls back (morale %1)", (_r2 get "morale") toFixed 2]] call AIC_T_check;

// --- six of eight dead: the next block
private _block = _r1 get "defendBlock";
// (the new block lies 60 m farther from the enemy than the leader stands, AIC_fnc_takeNextBlock, not than the old block)
private _old = getPosATL leader _g1;
[_g1, 2] call _fnc_losses;
sleep 1;
[[_near], [_r1], 0] call _fnc_look;
private _new = _r1 get "defendBlock";
[_id, _r1 call _fnc_stays && { _new isNotEqualTo _block } && { ((_r1 get "defendPost") distance2D (_near get "pos")) > (_old distance2D (_near get "pos")) + 50 },
    format ["with 6 of 8 dead (morale %1) it takes the next block, %2 m from the enemy instead of %3 m", (_r1 get "morale") toFixed 2, round ((_r1 get "defendPost") distance2D (_near get "pos")), round (_old distance2D (_near get "pos"))]] call AIC_T_check;
private _plan = [_c] call AIC_fnc_allocateForces;
[_id, (_plan findIf { (_x get "group") isEqualTo _g1 }) < 0 && { !(_g1 in ([_c] call AIC_fnc_availableGroups)) }, "the planner leaves it alone"] call AIC_T_check;

// --- no block left: it stays where it is
private _lost = _c getOrDefault ["lostBlocks", createHashMap, true];
{ _lost set [_x select 0, [time, _x select 1, _objId]]; } forEach (_layout get "blocks");
_r1 set ["fallbackTime", -1e6];
private _lp = getPosATL leader _g1;
private _far = _pos getDir _lp;
_near set ["pos", _lp getPos [100, _far]];
[[_near], [_r1], 0] call _fnc_look;
[_id, _r1 call _fnc_stays && { (_r1 get "defendBlock") isEqualTo _new } && { ((_r1 get "fleeing") select 0) == 0 }, "with no block left it stays, and nobody runs"] call AIC_T_check;
// the enemy still near, though it is quiet; then farther off, with a helicopter about
[[_near], [_r1], 60] call _fnc_look;
[_id, _r1 call _fnc_stays, "it does not walk out with an enemy 100 m away"] call AIC_T_check;
_near set ["pos", _lp getPos [450, _far]];
private _heli = [_lp getPos [1500, _far + 90], "HELI"] call _fnc_contact;
[[_near, _heli], [_r1], 60] call _fnc_look;
[_id, _r1 call _fnc_stays, "nor with an enemy helicopter about"] call AIC_T_check;
[[_near], [_r1], 60] call _fnc_look;
[_id, _r1 call _fnc_left, "the way out is free: it leaves"] call AIC_T_check;
{ _lost deleteAt _x; } forEach (keys _lost);

// --- the enemy is gone and the town is ours: an ordinary squad of the garrison again
([_outer select 2] call _fnc_squad) params ["_g3", "_r3"];
_near set ["pos", (_outer select 2) call _out];
[_g3, 2] call _fnc_losses;
sleep 1;
[[_near], [_r3], 0] call _fnc_look;
private _was = _r3 call _fnc_stays;
[[], [_r3], 300] call _fnc_look;
[_id, _was && { (_r3 get "task") isEqualTo "DEFEND" } && { !("holdOut" in _r3) }, "with nobody attacking any more it is an ordinary squad again"] call AIC_T_check;

// --- setting off: it runs like every other
_set set ["holdHouses", false];
([_outer select 3] call _fnc_squad) params ["_g4", "_r4"];
_near set ["pos", (_outer select 3) call _out];
[_g4, 5] call _fnc_losses;
sleep 1;
[[_near], [_r4], 0] call _fnc_look;
[_id, _r4 call _fnc_left, format ["setting off: with 3 of 8 dead it leaves its houses (morale %1)", (_r4 get "morale") toFixed 2]] call AIC_T_check;
_set set ["holdHouses", true];

// --- the last ones in a lost town
([_outer select 4] call _fnc_squad) params ["_g5", "_r5"];
([_outer select 0] call _fnc_squad) params ["_g6", "_r6"];
private _near6 = [(_outer select 0) call _out] call _fnc_contact;
// (one of the last two of the first squad mans a gun)
private _gunAt = (_outer select 4) select 1;
private _open = _gunAt findEmptyPosition [5, 60, "B_HMG_01_high_F"];
private _gun = createVehicle ["B_HMG_01_high_F", if (_open isEqualTo []) then { _gunAt getPos [12, 0] } else { _open }, [], 0, "NONE"];
private _gunner = (units _g5) select 1;
_gunner setVariable ["AIC_buildingPos", nil];
_gunner setVariable ["AIC_gunnerOf", _gun];
_gun setVariable ["AIC_gunner", _gunner];
_gunner moveInGunner _gun;
_near set ["pos", (_outer select 4) call _out];
[_g5, 2] call _fnc_losses;
[_g6, 2] call _fnc_losses;
sleep 1;
{ _x set ["fallbackTime", time]; } forEach [_r5, _r6];
[[_near, _near6], [_r5, _r6], 0] call _fnc_look;
_obj set ["prevOwner", west];
_obj set ["owner", east];
[[_near, _near6], [_r5, _r6], 300] call _fnc_look;
[_id, _r5 call _fnc_stays && { _r6 call _fnc_stays } && { !((_r5 get "holdOut") get "giveUp") }, "the town is lost: they stay in their houses"] call AIC_T_check;
[_c] call AIC_fnc_surrenderCycle;
(_r5 get "holdOut") set ["quietSince", time - 700];
_r5 set ["lastHit", time - 700];
[[_near, _near6], [], 0] call _fnc_look;
[_c] call AIC_fnc_surrenderCycle;
private _men5 = (units _g5) select { alive _x };
private _onGun = (objectParent _gunner) isEqualTo _gun;
_r5 set ["giveUpSince", time - 60];
[_c] call AIC_fnc_surrenderCycle;
[_id, (_c getOrDefault ["surrendered", 0]) == 2 && { ({ _x getVariable ["AIC_prisoner", false] } count _men5) == 2 } && { _r6 call _fnc_stays }, format ["ten minutes without a shot: by day the two men give up (%1), the squad that fought does not", _c getOrDefault ["surrendered", 0]]] call AIC_T_check;
[_id, _onGun && { isNull objectParent _gunner }, format ["the one on a gun leaves it for that (on it before: %1)", _onGun]] call AIC_T_check;
setDate [2035, 6, 21, 1, 0];
sleep 2;
(_r6 get "holdOut") set ["quietSince", time - 700];
_r6 set ["lastHit", time - 700];
[[_near6], [], 0] call _fnc_look;
[_id, ([] call AIC_fnc_timeToNight) == 0 && { _r6 call _fnc_left }, "in the dark they slip away instead"] call AIC_T_check;
setDate _date;

// --- two men left in a cellar do not hold a place against five
private _spot = [14600, 16760, 0];
private _small = [_c, _spot, "House", 100, 1, "LOCATION"] call AIC_fnc_addObjective;
_small set ["owner", west];
[west, _spot, 2] call AIC_T_squad;
[east, _spot getPos [60, 0], 5] call AIC_T_squad;
{ { _x disableAI "ALL"; } forEach (units _x); } forEach (allGroups select { ((leader _x) distance2D _spot) < 100 });
sleep 1;
[_c] call AIC_fnc_updateObjectives;
[_id, (_small get "owner") isEqualTo east, format ["two men left do not keep a place from five (owner %1)", _small get "owner"]] call AIC_T_check;
