// vehicles set squads down apart from each other, and not where shells have just killed men (setting "dropsApart",
// AIC_fnc_dropApart, AIC_fnc_dropShort). Five trucks from the same side to one assembly area in front of Athira:
// setting off, some get the same drop, on, none is within 60 m of another. Then real shells of an enemy mortar kill
// men at the drop of a truck that is on its way: it stops short, the squad gets off there, and a new ride does not
// go there either. One in view of the town goes behind the next rise. What happens when there is no free spot at all,
// and when the shells are three minutes old
#include "\z\aic\addons\main\script_component.hpp"
private _id = "DROPSAPART";
private _place = [14039, 18730, 0];
private _c = [west, [["useAir", false], ["useArtillery", false], ["useAirlift", false], ["useTransport", false], ["dynamicSquads", false], ["cacheDistance", 0], ["manageDynSim", false],
    ["jevEnabled", false], ["useMorale", false], ["orderDelay", 0], ["useRecon", false], ["nightAssaults", false], ["manageGarrisons", false],
    ["transportWaves", false], ["useHeadlessClients", false], ["dropBehind", true]]] call AIC_T_cmd;
private _set = _c get "settings";
private _gd = _c get "groupData";
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
private _base = [_c, [14566, 16654, 0], "DaBase", 200, 1, "MARKER"] call AIC_fnc_addObjective;
_base set ["owner", west];
private _obj = [_c, _place, "Athira", 300, 3, "MARKER"] call AIC_fnc_addObjective;
{ _obj set _x } forEach [["owner", east], ["estPower", 5]];
private _oid = _obj get "id";
private _stage = _place getPos [600, _place getDir [14330, 17150, 0]];
_stage = [_stage select 0, _stage select 1, 0];

// [vehicle, its group, squad aboard], one behind the other on the road from the base
private _rides = [];
{
    if (count _rides >= 5) exitWith {};
    private _r = getPosATL _x;
    if ((_rides findIf { ((_x select 0) distance2D _r) < 30 }) >= 0 || { (getRoadInfo _x) param [2, false] }) then { continue };
    (["B_Truck_01_transport_F", _r] call AIC_T_veh) params ["_v", "_g"];
    private _sq = [west, _v getPos [12, 90], 6] call AIC_T_squad;
    { _x moveInCargo _v } forEach units _sq;
    _rides pushBack [_v, _g, _sq];
} forEach ([14330, 17150, 0] nearRoads 250);
// (eight men who will stand at a drop)
private _men = units ([west, _stage getPos [900, _place getDir _stage], 8] call AIC_T_squad);
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_id, count _rides == 5, format ["setup: %1 trucks with a squad aboard", count _rides]] call AIC_T_check;

private _fnc_order = {
    params ["_ride"];
    _ride params ["", "_g", "_sq"];
    private _ok = [_c, _g, _sq, _stage, "ATTACK", _place, _oid] call AIC_fnc_orderTransport;
    // (aboard and on the way)
    (_sq call _fnc_rec) set ["transportPhase", "RIDE"];
    _g setCurrentWaypoint [_g, ((_g call _fnc_rec) getOrDefault ["wpLoad", 0]) + 1];
    _ok
};
private _fnc_drops = { _rides apply { ((_x select 1) call _fnc_rec) getOrDefault ["dropPos", [0, 0, 0]] } };
// the smallest distance between two of them
private _fnc_least = {
    private _all = _this;
    private _m = 1e9;
    { private _p = _x; private _i = _forEachIndex; { if (_forEachIndex > _i) then { _m = _m min (_x distance2D _p) } } forEach _all } forEach _all;
    round _m
};

// --- several rides at once ------------------------------------------------------------------------------------
_set set ["dropsApart", false];
private _oks = _rides apply { [_x] call _fnc_order };
private _old = call _fnc_drops;
[_id, !(false in _oks) && { (_old call _fnc_least) < AIC_DROP_APART } && { !("drops" in _c) }, format ["setting off: two of five drops are %1 m from each other: what this is about", _old call _fnc_least]] call AIC_T_check;
_set set ["dropsApart", true];
_oks = _rides apply { [_x] call _fnc_order };
private _new = call _fnc_drops;
[_id, !(false in _oks) && { (_new call _fnc_least) >= AIC_DROP_APART }, format ["setting on: all five are ordered, %1 m between the two nearest drops", _new call _fnc_least]] call AIC_T_check;
[_id, (_new findIf { surfaceIsWater _x || { (_x distance2D _place) < (_stage distance2D _place) } || { (_x distance2D _stage) > AIC_DROP_OFFSET_GROUND_THREAT + 125 + AIC_DROP_SEARCH } }) < 0,
    format ["all behind the assembly area (%1 m from the middle of the town): %2 m, %3 m from the assembly area", round (_stage distance2D _place), _new apply { round (_x distance2D _place) }, _new apply { round (_x distance2D _stage) }]] call AIC_T_check;
private _ways = _new apply { round (([[getPosATL ((_rides select 0) select 0)], _x, "car"] call AIC_T_roadWay) select 0) };
[_id, (_ways findIf { _x >= 1e9 }) < 0, format ["there is a way to each of them (%1 m)", _ways]] call AIC_T_check;
// a spot 850 m from the middle that the town sees, with a road within 300 m that it does not see (the terrain only)
private _fnc_sees = {
    params ["_p"];
    private _top = AGLToASL [_p select 0, _p select 1, 2.5];
    private _edge = _place getPos [240, _place getDir _p];
    !terrainIntersectASL [_top, AGLToASL [_place select 0, _place select 1, 8]] || { !terrainIntersectASL [_top, AGLToASL [_edge select 0, _edge select 1, 2]] }
};
private _open = [];
private _hidden = 0;
for "_b" from 0 to 345 step 15 do {
    private _p = _place getPos [850, _b];
    if (_open isEqualTo [] && { !surfaceIsWater _p } && { [_p] call _fnc_sees }) then {
        // (no footpath, no bridge, not beside a drop of the rides under way)
        _hidden = { private _r = _x; private _i = getRoadInfo _r; (_r distance2D _place) >= 850 && { !(_i param [2, false]) && { !(_i param [8, false]) } }
            && { ((values (_c get "groupData")) findIf { (_x getOrDefault ["task", ""]) isEqualTo "TRANSPORT" && { ((_x getOrDefault ["dropPos", [0, 0]]) distance2D _r) < AIC_DROP_APART } }) < 0 } && { !([getPosATL _x] call _fnc_sees) } } count (_p nearRoads 280);
        if (_hidden > 0) then { _open = [_p select 0, _p select 1, 0] };
    };
};
if (_open isEqualTo []) then { [_id, "no spot in the town's view with a hidden road near it"] call AIC_T_skip } else {
    _c set ["drops", []];
    private _q = [_c, (_rides select 0) select 1, _open, _place, 850, _oid] call AIC_fnc_dropApart;
    [_id, !([_q] call _fnc_sees) && { (_q distance2D _place) >= 849 } && { (_q distance2D _open) <= AIC_DROP_SEARCH + 40 },
        format ["a drop the town looks at: the truck stops out of its view (seen: %1), %2 m from there, %3 m from the middle; %4 pieces of road were hidden", [_q] call _fnc_sees, round (_q distance2D _open), round (_q distance2D _place), _hidden]] call AIC_T_check;
};
// a vehicle that stands at one of them, of nobody's
_c set ["drops", []];
private _parked = createVehicle ["C_Van_01_transport_F", _new select 0, [], 0, "NONE"];
sleep 1;
[_rides select 0] call _fnc_order;
private _beside = (call _fnc_drops) select 0;
[_id, (_beside distance2D _parked) >= AIC_DROP_APART, format ["a vehicle stands at the drop of the first: its new one is %1 m from that", round (_beside distance2D _parked)]] call AIC_T_check;
deleteVehicle _parked;

// --- shells at the drop of one that is on its way ---------------------------------------------------------------
(_rides select 0) params ["_v", "_g", "_sq"];
private _drop = +((_g call _fnc_rec) get "dropPos");
{ _x setPosATL (_drop getPos [2 + _forEachIndex, 45 * _forEachIndex]) } forEach _men;
private _mortar = createVehicle ["O_Mortar_01_F", _place getPos [900, _stage getDir _place], [], 0, "NONE"];
private _gunner = (createGroup [east, true]) createUnit ["O_Soldier_F", getPosATL _mortar, [], 5, "NONE"];
_gunner moveInGunner _mortar;
sleep 1;
// (a real fire mission, at a field on the other side of the town: with it the gun's man is known as the one who
// shells, also when he has left the gun before they land, as he does in a battle)
private _ec = [east, [["useAir", false], ["dynamicSquads", false], ["manageDynSim", false], ["jevEnabled", false], ["useHeadlessClients", false], ["gunsMove", false]]] call AIC_T_cmd;
[_ec] call AIC_fnc_registerGroups;
[_ec] call AIC_fnc_updateGroups;
private _fired = [_ec, group _gunner, _mortar getPos [700, _stage getDir _place], 1, "HE", true] call AIC_fnc_fireMission;
sleep 1;
moveOut _gunner;
_gunner disableAI "ALL";
sleep 1;
[_id, _fired && { isNull objectParent _gunner }, format ["setup: the mortar has a fire mission (%1), its man has left it (%2)", _fired, isNull objectParent _gunner]] call AIC_T_check;
{
    private _shell = createVehicle ["Sh_82mm_AMOS", (_drop getPos [3, _x]) vectorAdd [0, 0, 60], [], 0, "CAN_COLLIDE"];
    _shell setShotParents [_mortar, _gunner];
    _shell setVelocity [0, 0, -80];
    sleep 0.5;
} forEach [0, 120, 240];
sleep 4;
private _left = { alive _x } count _men;
private _shelled = (_c getOrDefault ["shelled", []]) apply { _x select 0 };
[_id, _left < 8 && { _shelled isNotEqualTo [] } && { (_shelled findIf { (_x distance2D _drop) > 40 }) < 0 }, format ["shells of a mortar at that drop, %1 of 8 men left: the commander knows the place (%2 m from the drop)", _left, _shelled apply { round (_x distance2D _drop) }]] call AIC_T_check;
private _from = getPosATL _v;
[_c] call AIC_fnc_transportCycle;
private _stop = +((_g call _fnc_rec) get "dropPos");
private _fnc_off = { private _p = _this; private _m = 1e9; { _m = _m min (_x distance2D _p) } forEach _shelled; round _m };
[_id, (_stop call _fnc_off) >= AIC_SHELL_OFF && { (_stop distance2D _from) < (_drop distance2D _from) } && { "roadWalk" in (_sq call _fnc_rec) } && { ((_sq call _fnc_rec) get "dropPos") isEqualTo _stop },
    format ["the truck on its way stops short: %1 m from the shells, %2 m from where it is (the old drop %3 m)", _stop call _fnc_off, round (_stop distance2D _from), round (_drop distance2D _from)]] call AIC_T_check;
private _all = (call _fnc_drops) apply { _x call _fnc_off };
[_id, (_all findIf { _x < AIC_SHELL_OFF }) < 0, format ["none of the five still goes there (%1 m)", _all]] call AIC_T_check;
[_rides select 1] call _fnc_order;
private _again = (call _fnc_drops) select 1;
[_id, (_again call _fnc_off) >= AIC_SHELL_OFF, format ["a new ride does not go there either: %1 m from the shells", _again call _fnc_off]] call AIC_T_check;
// (shells near where a truck stands are no reason to drive past those at its drop)
private _real = _c get "shelled";
private _rec2 = ((_rides select 2) select 1) call _fnc_rec;
private _here2 = getPosATL ((_rides select 2) select 0);
private _drop2 = _rec2 getOrDefault ["dropPos", _drop];
_c set ["shelled", [[_drop2, time], [_here2 getPos [170, _drop2 getDir _here2], time]]];
_rec2 deleteAt "shellLook";
private _moved = [_c, _rec2, (_rides select 2) select 0] call AIC_fnc_dropShort;
private _stop2 = _rec2 getOrDefault ["dropPos", _drop];
[_id, _moved && { (_stop2 distance2D _here2) < (_drop2 distance2D _here2) } && { (_stop2 distance2D _drop2) >= AIC_SHELL_OFF },
    format ["shells behind another truck as well as at its drop: it stops short of the drop too (%1), %2 m from where it stands (the drop %3 m)", _moved, round (_stop2 distance2D _here2), round (_drop2 distance2D _here2)]] call AIC_T_check;
_c set ["shelled", _real];
// (it really drives there and lets them off)
private _t0 = time;
private _next = 0;
waitUntil {
    sleep 1;
    if (time >= _next) then { _next = time + 10; { [_c] call _x } forEach [AIC_fnc_updateGroups, AIC_fnc_transportCycle] };
    ((units _sq) findIf { alive _x && { !isNull objectParent _x } }) < 0 || { time - _t0 > 420 }
};
private _down = getPosATL leader _sq;
[_id, isNull objectParent leader _sq && { (_down distance2D _stop) < 150 } && { (_down call _fnc_off) > AIC_SHELL_OFF - 50 },
    format ["the squad is out %1 s later, %2 m from the new drop, %3 m from the shells", round (time - _t0), round (_down distance2D _stop), _down call _fnc_off]] call AIC_T_check;

// --- nothing free, and later ------------------------------------------------------------------------------------
private _full = [];
for "_e" from -700 to 700 step 50 do { for "_n" from -700 to 700 step 50 do { _full pushBack [_drop vectorAdd [_e, _n, 0], time, grpNull] } };
_c set ["drops", _full];
private _any = [_c, _g, _drop, _place, _stage distance2D _place, _oid] call AIC_fnc_dropApart;
[_id, count _any == 3 && { !surfaceIsWater _any } && { (_any distance2D _drop) <= AIC_DROP_SEARCH + 50 }, format ["no free spot anywhere: it still gets one, %1 m from the usual one", round (_any distance2D _drop)]] call AIC_T_check;
_c set ["drops", []];
{ ((_x select 1) call _fnc_rec) deleteAt "dropPos"; deleteVehicle (_x select 0) } forEach _rides;
private _old3 = (_c get "shelled") apply { [_x select 0, time - AIC_SHELLED_TIME - 1] };
_c set ["shelled", []];
sleep 1;
private _fnc_late = { _c set ["drops", []]; [_c, _g, _drop, _place, _stage distance2D _place, _oid] call AIC_fnc_dropApart };
private _none = call _fnc_late;
_c set ["shelled", _old3];
private _late = call _fnc_late;
[_id, _old3 isNotEqualTo [] && { (_late distance2D _none) < 1 }, format ["three minutes after the shells: the same drop as without any (%1 m apart; %2 m from the first one)", round (_late distance2D _none), round (_late distance2D _drop)]] call AIC_T_check;

{ { deleteVehicle _x } forEach (units (_x select 1) + units (_x select 2)) } forEach _rides;
{ deleteVehicle _x } forEach (_men + [_gunner, _mortar]);
[east] call AIC_fnc_removeCommander;
[west] call AIC_fnc_removeCommander;
