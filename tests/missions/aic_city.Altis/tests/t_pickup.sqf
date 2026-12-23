// two transport helicopters on a base with a helipad between them and a truck fetch
// squads some hundred metres away: each has to come to its pickup (the helicopters
// not down on the pad or beside each other) and take its squad aboard there
// (orderTransport, rideGetIn, heliInsert, transportCycle driven here; ends once all
// three are off, 5 min at most)
private _id = "PICKUP";
private _fields = call AIC_fnc_airfields;
if (_fields isEqualTo []) exitWith { [_id, "no airfield on this map"] call AIC_T_skip; };
private _af = +((_fields select 0) select 1);
_af set [2, 0];
private _m = createMarker ["aic_base_west", _af];
_m setMarkerShape "ELLIPSE";
_m setMarkerSize [300, 300];
private _out = [_af, [300, 700, 1200, 4000]] call AIC_T_dryDir;
if (_out < 0) exitWith { [_id, "no dry direction from the airfield"] call AIC_T_skip; };
private _fnc_open = {
    params ["_p", "_r"];
    private _q = [_p, 0, _r, 14, 0, 0.15, 0, [], [_p, _p]] call BIS_fnc_findSafePos;
    [_q select 0, _q select 1, 0]
};
private _park = [_af getPos [250, _out], 100] call _fnc_open;
private _pad = createVehicle ["Land_HelipadEmpty_F", _park, [], 0, "CAN_COLLIDE"];
private _tgt = _af getPos [4000, _out];

// [vehicle, m and direction from the pad, m to the squad]
private _rides = [["B_Heli_Transport_01_F", 120, 90, 700], ["B_Heli_Transport_01_F", 120, -90, 350], ["B_Truck_01_transport_F", 160, 180, 500]] apply {
    _x params ["_cls", "_off", "_side", "_far"];
    private _at = [_park getPos [_off, _out + _side], 40] call _fnc_open;
    private _heli = createVehicle [_cls, _at, [], 0, "NONE"];
    private _hg = createVehicleCrew _heli;
    private _sq = [west, [_at getPos [_far, _out], 60] call _fnc_open, 8] call AIC_T_squad;
    [_heli, _hg, _sq]
};
sleep 3;

private _c = [west, [["useParadrop", false], ["useAirlift", false], ["fortifyObjectives", false], ["cacheDistance", 0], ["manageDynSim", false], ["heliTransportDistance", 2000]]] call AIC_T_cmd;
private _obj = [_c, _tgt, "PickTown", 150, 1, "MARKER"] call AIC_fnc_addObjective;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _gd = _c get "groupData";

// per ride: [vehicle, record of its group, record of the squad, where it took them (m from the pickup: a
// helicopter's first landing, the truck when the first man is in), aboard after (s), was in the air]
private _watch = [];
{
    _x params ["_heli", "_hg", "_sq"];
    private _ok = [_c, _hg, _sq, _tgt, "DEFEND", _tgt, _obj get "id"] call AIC_fnc_orderTransport;
    private _tRec = _gd get hashValue _hg;
    [_id, _ok, format ["ride %1 (%4) ordered: %2 m from its pickup, %3 m from the pad", _forEachIndex + 1,
        round (_heli distance2D (_tRec getOrDefault ["pickupPos", [0, 0, 0]])), round (_heli distance2D _pad), typeOf _heli]] call AIC_T_check;
    _watch pushBack [_heli, _tRec, _gd get hashValue _sq, -1, -1, false];
} forEach _rides;

private _t0 = time;
private _nextCycle = 0;
private _nextLog = 0;
waitUntil {
    sleep 0.5;
    private _log = time >= _nextLog;
    if (_log) then { _nextLog = time + 5; };
    {
        _x params ["_heli", "_tRec", "_cRec", "_first", "_in", "_flew"];
        private _h = (getPosATL _heli) select 2;
        private _d = _heli distance2D (_tRec getOrDefault ["pickupPos", [0, 0, 0]]);
        if (_h > 8) then { _x set [5, true]; };
        if (_first < 0 && {
            if (_heli isKindOf "Air") then { _flew && { isTouchingGround _heli } } else { ((units (_cRec get "group")) findIf { (objectParent _x) isEqualTo _heli }) >= 0 }
        }) then { _x set [3, round _d]; };
        if (_in < 0 && { (_cRec getOrDefault ["transportPhase", ""]) == "RIDE" }) then { _x set [4, round (time - _t0)]; };
        if (_log) then {
            diag_log text format ["AIC_TEST|%1|INFO|t=%2 ride %3 (%4): at %5, %6 m high, %7 m from the pickup, %8 m from the pad, touching %9, damage %10, can move %11, phase %12", _id,
                round (time - _t0), _forEachIndex + 1, _cRec getOrDefault ["task", ""], (getPosATL _heli) apply { round _x }, round _h, round _d, round (_heli distance2D _pad),
                isTouchingGround _heli, (damage _heli) toFixed 2, canMove _heli, _cRec getOrDefault ["transportPhase", ""]];
        };
    } forEach _watch;
    if (time >= _nextCycle) then {
        _nextCycle = time + 15;
        [_c] call AIC_fnc_transportCycle;
    };
    (_watch findIf { (_x select 4) < 0 }) < 0 || { time - _t0 > 300 }
};
{
    _x params ["_heli", "", "", "_first", "_in"];
    private _n = _forEachIndex + 1;
    [_id, _first >= 0 && { _first <= 70 }, format ["ride %1: it took them %2 m from the pickup (-1: never came)", _n, _first]] call AIC_T_check;
    [_id, _in >= 0 && { _in <= 240 }, format ["ride %1: squad aboard after %2 s (-1: not at all)", _n, _in]] call AIC_T_check;
    [_id, alive _heli && { canMove _heli } && { (damage _heli) < 0.1 }, format ["ride %1: %3 undamaged (%2)", _n, (damage _heli) toFixed 2, typeOf _heli]] call AIC_T_check;
} forEach _watch;
deleteVehicle _pad;
