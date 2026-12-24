// trucks set squads down behind the assembly area, not at the edge of the place that is attacked (setting
// "dropBehind", AIC_fnc_dropBehind). Athira falls while its help is on the way: one truck comes from the far
// side, along the edge of the town, the other one straight; first with the setting off, then with it on.
// The same for a ride that is ordered for the attack (AIC_fnc_orderTransport). The assembly area is not moved
// nearer to the place to get into cover (AIC_fnc_assaultFor). One truck drives all the way. What happens when
// there is only sea behind it, another place the enemy holds, or an enemy (a steep slope is left out by the
// code, AIC_fnc_bestPlace with a flat size, but not tested here)
#include "\z\aic\addons\main\script_component.hpp"
private _id = "DROPBEHIND";
private _place = [14039, 18730, 0];
private _c = [west, [["useAir", false], ["useArtillery", false], ["useAirlift", false], ["useTransport", false], ["dynamicSquads", false], ["cacheDistance", 0], ["manageDynSim", false],
    // (the limits below are for the usual spot; "dropsApart" has a test of its own)
    ["dropsApart", false],
    ["jevEnabled", false], ["useMorale", false], ["orderDelay", 0], ["useRecon", false], ["nightAssaults", false], ["manageGarrisons", false],
    ["transportWaves", false], ["useHeadlessClients", false], ["helpTogether", true]]] call AIC_T_cmd;
private _set = _c get "settings";
private _gd = _c get "groupData";
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
private _base = [_c, [14566, 16654, 0], "DbBase", 200, 1, "MARKER"] call AIC_fnc_addObjective;
_base set ["owner", west];
private _obj = [_c, _place, "Athira", 300, 3, "MARKER"] call AIC_fnc_addObjective;
{ _obj set _x } forEach [["owner", west], ["estPower", 5]];
private _oid = _obj get "id";
private _rule = 0.5 * 300 + AIC_ASSAULT_STAGE;

// the first squad on foot decides on which side they assemble: in the west-north-west, as in the battle this comes from
private _first = [west, _place getPos [1700, 292], 8] call AIC_T_squad;
// [vehicle, its group, squad aboard]
private _rides = [[14330, 17150, 0], [12250, 18850, 0], [14330, 17000, 0]] apply {
    private _r = [_x, 300] call AIC_fnc_roadPos;
    (["B_Truck_01_transport_F", _r] call AIC_T_veh) params ["_v", "_g"];
    private _sq = [west, _v getPos [12, 90], 8] call AIC_T_squad;
    { _x moveInCargo _v } forEach units _sq;
    [_v, _g, _sq]
};
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _help = _rides select [0, 2];
{
    _x params ["_v", "_g", "_sq"];
    [_c, _g, _sq, _place, "REINFORCE", _place, _oid] call AIC_fnc_orderTransport;
    // (aboard and on the way)
    (_sq call _fnc_rec) set ["transportPhase", "RIDE"];
} forEach _help;
private _fnc_dist = { round (_this distance2D _place) };
// it falls; [assembly area, drop of the truck from the far side, drop of the one that comes straight]
private _fnc_falls = {
    params ["_on"];
    _set set ["dropBehind", _on];
    { _obj set _x } forEach [["owner", east], ["prevOwner", west], ["lostTime", time], ["failedUntil", -1]];
    (_c getOrDefault ["assaults", createHashMap]) deleteAt _oid;
    {
        ((_x select 1) call _fnc_rec) deleteAt "helpDrop";
        private _r = (_x select 2) call _fnc_rec;
        _r set ["objective", _oid];
        _r set ["final", createHashMapFromArray [["task", "REINFORCE"], ["pos", +_place], ["objective", _oid]]];
    } forEach _help;
    private _a = [_c, _first, _place, _oid] call AIC_fnc_assaultFor;
    [_c] call AIC_fnc_helpCycle;
    [_a getOrDefault ["stage", [0, 0, 0]]] + (_help apply { ((_x select 1) call _fnc_rec) getOrDefault ["dropPos", [0, 0, 0]] })
};
private _old = [false] call _fnc_falls;
private _jobs = _help apply { (((_x select 2) call _fnc_rec) getOrDefault ["final", createHashMap]) getOrDefault ["task", ""] };
[_id, _jobs isEqualTo ["ATTACK", "ATTACK"], format ["setup: both squads aboard have the order to retake it (%1)", _jobs]] call AIC_T_check;
diag_log text format ["AIC_TEST|%1|RESULT|off: assembly area %2 m from the middle, the truck from the far side stops %3 m from it, the other one %4 m", _id, (_old select 0) call _fnc_dist, (_old select 1) call _fnc_dist, (_old select 2) call _fnc_dist];
[_id, ((_old select 1) call _fnc_dist) < ((_old select 0) call _fnc_dist) + 50, format ["setting off: the truck from the far side stops no farther out (%1 m) than the assembly area (%2 m): what this is about", (_old select 1) call _fnc_dist, (_old select 0) call _fnc_dist]] call AIC_T_check;
private _new = [true] call _fnc_falls;
_new params ["_stage", "_far", "_straight"];
[_id, (_stage distance2D _place) >= _rule - 2 && { (_stage distance2D _place) <= _rule + 210 }, format ["setting on: assembly area %1 m from the middle (rule %2)", _stage call _fnc_dist, _rule]] call AIC_T_check;
{
    _x params ["_what", "_p", "_from"];
    private _d = _p distance2D _stage;
    [_id, (_p distance2D _place) > (_stage distance2D _place) && { !surfaceIsWater _p } && { _d > 50 } && { _d < AIC_DROP_OFFSET_GROUND_THREAT + 125 },
        format ["%1 stops %2 m from the middle, behind the assembly area (%3 m), %4 m from that", _what, _p call _fnc_dist, _stage call _fnc_dist, round _d]] call AIC_T_check;
    private _way = ([[_from], _p, "car"] call AIC_T_roadWay) select 0;
    [_id, _way < 1e9, format ["%1 has a way there: %2 m", _what, round _way]] call AIC_T_check;
} forEach [["the truck from the far side", _far, getPosATL ((_rides select 0) select 0)], ["the truck that comes straight", _straight, getPosATL ((_rides select 1) select 0)]];

// --- a ride that is ordered for the attack ---------------------------------------------------------------
(_rides select 2) params ["_v3", "_g3", "_sq3"];
private _ok = [_c, _g3, _sq3, _stage, "ATTACK", _place, _oid] call AIC_fnc_orderTransport;
private _p3 = (_g3 call _fnc_rec) getOrDefault ["dropPos", [0, 0, 0]];
[_id, _ok && { (_p3 distance2D _place) > (_stage distance2D _place) } && { (_p3 distance2D _stage) < AIC_DROP_OFFSET_GROUND_THREAT + 125 },
    format ["a new ride from the far side stops behind it too: %1 m from the middle, %2 m from the assembly area", _p3 call _fnc_dist, round (_p3 distance2D _stage)]] call AIC_T_check;
// (it really drives there, not only on the map: the engine finding a way and the truck arriving are two things)
private _t0 = time;
private _next = 0;
private _from3 = getPosATL _v3;
private _out3 = { !alive _x || { isNull objectParent _x } };
waitUntil {
    sleep 1;
    if (time >= _next) then { _next = time + 10; { [_c] call _x } forEach [AIC_fnc_updateGroups, AIC_fnc_transportCycle] };
    ({ call _out3 } count units _sq3) == count units _sq3 || { time - _t0 > 420 }
};
private _down = getPosATL leader _sq3;
private _off3 = isNull objectParent leader _sq3;
[_id, _off3 && { (_down distance2D _p3) < 150 } && { (_down distance2D _place) > (_stage distance2D _place) },
    format ["it arrives: the squad is out %1 s later (%2), %3 m from the drop, %4 m from the middle; the truck has come %5 m", round (time - _t0), _off3, round (_down distance2D _p3), _down call _fnc_dist, round (_v3 distance2D _from3)]] call AIC_T_check;

// --- the assembly area from all sides ----------------------------------------------------------------------
private _fnc_round = {
    params ["_on"];
    _set set ["dropBehind", _on];
    private _out = [];
    for "_b" from 0 to 330 step 30 do {
        { _x setPosATL ((_place getPos [1700, _b]) vectorAdd [_forEachIndex, 0, 0]) } forEach units _first;
        (_c get "assaults") deleteAt _oid;
        private _s = ([_c, _first, _place, _oid] call AIC_fnc_assaultFor) getOrDefault ["stage", []];
        if (_s isNotEqualTo []) then { _out pushBack (_s call _fnc_dist) };
    };
    _out
};
private _roundOff = [false] call _fnc_round;
private _roundOn = [true] call _fnc_round;
[_id, (_roundOff findIf { _x < _rule - 2 }) >= 0, format ["setting off, a squad from each of 12 sides: some assemble nearer than %1 m (%2)", _rule, _roundOff]] call AIC_T_check;
[_id, count _roundOn >= 6 && { (_roundOn findIf { _x < _rule - 2 }) < 0 }, format ["setting on: none does (%1)", _roundOn]] call AIC_T_check;

// --- what is behind it ---------------------------------------------------------------------------------------
private _from = _stage getPos [2000, (_stage getDir _place) - 20];
private _fnc_drop = { [_c, _stage, _place, _from, AIC_DROP_OFFSET_GROUND, _oid] call AIC_fnc_dropBehind };
private _out = _place getDir _stage;
private _here = [_stage select 0, _stage select 1, 0];
// another place he holds, straight behind it: no nearer to that one than the assembly area, or that itself
private _other = [_c, _stage getPos [600, _out], "DbOther", 150, 1, "MARKER"] call AIC_fnc_addObjective;
_other set ["owner", east];
private _p = call _fnc_drop;
[_id, (_p distance2D _here) < 1 || { (_p distance2D (_other get "pos")) >= 599 && { (_p distance2D _place) > (_stage distance2D _place) } },
    format ["another place he holds 600 m behind it: the squad gets off %1 m from that, %2 m from the assembly area", round (_p distance2D (_other get "pos")), round (_p distance2D _here)]] call AIC_T_check;
// the same place on one side only: on the other side
_other set ["pos", _stage getPos [650, _out + 75]];
_p = call _fnc_drop;
private _side = (((_stage getDir _p) - _out + 540) % 360) - 180;
[_id, (_p distance2D _here) > 50 && { (_p distance2D _place) > (_stage distance2D _place) } && { (_p distance2D (_other get "pos")) >= (_here distance2D (_other get "pos")) },
    format ["one on the right of it: it stops %1 degrees off straight behind, %2 m from that place (the assembly area %3 m)", round _side, round (_p distance2D (_other get "pos")), round (_here distance2D (_other get "pos"))]] call AIC_T_check;
_other set ["owner", west];
// an enemy known behind it
private _known = +(_c getOrDefault ["threats", []]);
_c set ["threats", [createHashMapFromArray [["pos", _stage getPos [300, _out]], ["power", 5], ["count", 5], ["time", time]]]];
_p = call _fnc_drop;
private _threat = _stage getPos [300, _out];
[_id, (_p distance2D _here) < 1 || { (_p distance2D _threat) >= AIC_STAGE_CLEAR }, format ["an enemy known 300 m behind it: it stops %1 m from him, %2 m from the assembly area", round (_p distance2D _threat), round (_p distance2D _here)]] call AIC_T_check;
_c set ["threats", _known];
// only the sea
private _sea = [1500, 1500, 0];
_p = [_c, _sea, [2250, 1500, 0], [5000, 1500, 0], AIC_DROP_OFFSET_GROUND, ""] call AIC_fnc_dropBehind;
[_id, surfaceIsWater _sea && { _p isEqualTo _sea }, format ["only water behind it: the assembly area itself (%1)", _p]] call AIC_T_check;

{ { deleteVehicle _x } forEach ((crew (_x select 0)) + units (_x select 2)); deleteVehicle (_x select 0) } forEach _rides;
{ deleteVehicle _x } forEach units _first;
[west] call AIC_fnc_removeCommander;
