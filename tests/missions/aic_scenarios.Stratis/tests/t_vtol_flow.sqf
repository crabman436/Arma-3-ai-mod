// a V-44 stays where it has landed (F27): three paradrop rides of one plane, one after the other, each with its
// squad aboard at the start. The first cycle after the jump comes 8 s after it, so the plane is told to land before
// the last leg of its ride is flown; without the doStop in AIC_fnc_landAtAirfield the pilot keeps the order to move
// there and takes off again for it some 16 s after the landing. The next ride shows that he still flies afterwards.
// Then a Y-32 with such an order, without a ride
private _id = "VTOLFLOW";
private _cls = "B_T_VTOL_01_infantry_F";
if !(isClass (configFile >> "CfgVehicles" >> _cls)) exitWith { [_id, format ["no %1 (Apex data)", _cls]] call AIC_T_skip; };
private _fields = call AIC_fnc_airfields;
if (_fields isEqualTo []) exitWith { [_id, "no airfield on this map"] call AIC_T_skip; };
(_fields select 0) params ["_field", "_af"];

private _m = createMarker ["aic_base_west", _af];
_m setMarkerShape "ELLIPSE";
_m setMarkerSize [300, 300];
_m setMarkerText "Airbase";
// a target on land 3-4 km away
private _tgt = [];
{
    private _d = _x;
    { private _p = _af getPos [_d, _x]; if (!surfaceIsWater _p) exitWith { _tgt = [_p select 0, _p select 1, 0]; }; } forEach [0, 45, 90, 135, 180, 225, 270, 315];
    if (_tgt isNotEqualTo []) exitWith {};
} forEach [4000, 3500, 3000];
if (_tgt isEqualTo []) exitWith { [_id, "no land target 3-4 km from the airfield"] call AIC_T_skip; };

private _ppos = _af findEmptyPosition [20, 50, _cls];
if (_ppos isEqualTo []) then {
    private _fb = [_af, 40, 400, 18, 0, 0.2, 0, [], [_af, _af]] call BIS_fnc_findSafePos;
    _ppos = if (count _fb >= 2) then { [_fb select 0, _fb select 1, 0] } else { _af };
};
private _plane = createVehicle [_cls, _ppos, [], 0, "NONE"];
private _pg = createVehicleCrew _plane;
sleep 2;
private _c = [west, [["useParadrop", true], ["paradropDistance", 2000], ["fortifyObjectives", false]]] call AIC_T_cmd;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _gd = _c get "groupData";
[_id, ([_c, _ppos] call AIC_fnc_heldAirfield) isNotEqualTo [], "setup: the airfield is held"] call AIC_T_check;

private _stayed = 0;
for "_ride" from 1 to 3 do {
    private _sq = [west, _plane getPos [30, 90], 8] call AIC_T_squad;
    { _x moveInCargo _plane } forEach units _sq;
    sleep 1;
    [_c] call AIC_fnc_registerGroups;
    [_c] call AIC_fnc_updateGroups;
    private _ok = [_c, _pg, _sq, _tgt, "ATTACK", _tgt, ""] call AIC_fnc_orderTransport;
    private _cRec = _gd getOrDefault [hashValue _sq, createHashMap];
    private _tRec = _gd getOrDefault [hashValue _pg, createHashMap];
    private _dz = _cRec getOrDefault ["dropPos", []];
    [_id, _ok && { (_cRec getOrDefault ["paradrop", false]) isEqualTo true } && { count _dz >= 2 }, format ["ride %1: a paradrop is ordered", _ride]] call AIC_T_check;
    if (!_ok || { count _dz < 2 }) exitWith {};
    private _t0 = time;
    private _nextCycle = 0;
    private _tJump = -1;
    private _tTold = -1;
    private _from = 0;
    private _open = "";
    private _tDown = -1;
    private _top = 0;
    waitUntil {
        sleep 0.5;
        if (_tJump < 0 && { (_cRec getOrDefault ["paraStarted", false]) isEqualTo true }) then { _tJump = time; _nextCycle = time + 8; };
        if (time >= _nextCycle) then {
            _nextCycle = time + 20;
            // (the pilot's order just before he is told to land)
            private _was = currentCommand driver _plane;
            [_c] call AIC_fnc_transportCycle;
            [_c] call AIC_fnc_rearmCycle;
            if (_tTold < 0 && { _tJump >= 0 } && { (_tRec getOrDefault ["task", ""]) == "RTB" }) then {
                _tTold = time;
                _from = _plane distance2D _af;
                _open = _was;
            };
        };
        private _up = (getPosATL _plane) select 2;
        if (_tDown < 0 && { _tTold >= 0 } && { isTouchingGround _plane } && { (abs speed _plane) < 3 }) then {
            _tDown = time;
            diag_log text format ["AIC_TEST|%1|INFO|ride %2: down %3 s after the jump, command '%4'", _id, _ride, round (time - _tJump), currentCommand driver _plane];
        };
        if (_tDown >= 0) then { _top = _top max _up; };
        !alive _plane || { _top > 20 } || { _tDown >= 0 && { time - _tDown > 60 } } || { time - _t0 > 600 }
    };
    // (else the fault cannot show: the leg was flown already)
    [_id, _tTold >= 0 && { _open isEqualTo "MOVE" }, format ["ride %1: told to land %2 s after the jump, %3 m from the airfield, with the order '%4' still open", _ride, round (_tTold - _tJump), round _from, _open]] call AIC_T_check;
    private _held = alive _plane && { _tDown >= 0 } && { _top < 5 };
    [_id, _held, format ["ride %1: landed (%2) and stayed there for a minute (%3 m up at most)", _ride, _tDown >= 0, _top toFixed 1]] call AIC_T_check;
    if (_held) then { _stayed = _stayed + 1 };
    { deleteVehicle _x } forEach units _sq;
    if (!_held) exitWith {};
    // served: ready for the next ride
    _t0 = time;
    waitUntil { sleep 5; [_c] call AIC_fnc_rearmCycle; (_tRec getOrDefault ["task", ""]) == "IDLE" || { time - _t0 > 240 } };
    [_id, (_tRec getOrDefault ["task", ""]) == "IDLE", format ["ride %1: turned around and ready (%2, %3 s)", _ride, _tRec getOrDefault ["task", ""], round (time - _t0)]] call AIC_T_check;
};
[_id, _stayed == 3, format ["down and stayed down: %1 of 3 landings", _stayed]] call AIC_T_check;
deleteVehicleCrew _plane;
deleteVehicle _plane;
sleep 2;

// --- a Y-32, told to land with a waypoint behind it that is not reached yet
private _from = _af getPos [3500, 180];
private _y32 = createVehicle ["O_T_VTOL_02_infantry_dynamicLoadout_F", _from, [], 0, "FLY"];
private _yg = createVehicleCrew _y32;
_y32 setDir 0;
_y32 setPosASL [_from select 0, _from select 1, 250 + ((getTerrainHeightASL _from) max 0)];
_y32 setVelocityModelSpace [0, 90, 0];
_yg setBehaviour "CARELESS";
_yg setCombatMode "BLUE";
private _wp = _yg addWaypoint [_af getPos [4500, 0], 0];
_yg setCurrentWaypoint _wp;
sleep 3;
private _open = currentCommand driver _y32;
[_yg] call AIC_fnc_clearWaypoints;
_yg setBehaviour "CARELESS";
_yg setCombatMode "BLUE";
_y32 flyInHeight 100;
private _rec = createHashMapFromArray [["task", "RTB"], ["taskPos", +_af], ["taskTime", time], ["airfield", _field], ["turnaround", -1]];
[_y32, _field, _rec, "LAND"] call AIC_fnc_landAtAirfield;
private _t0 = time;
waitUntil { sleep 0.5; !alive _y32 || { isTouchingGround _y32 && { (abs speed _y32) < 3 } } || { time - _t0 > 360 } };
private _down = alive _y32 && { isTouchingGround _y32 };
private _took = round (time - _t0);
private _top = 0;
_t0 = time;
while { _down && { alive _y32 } && { _top < 20 } && { time - _t0 < 60 } } do { sleep 0.5; _top = _top max ((getPosATL _y32) select 2) };
[_id, _open isEqualTo "MOVE" && { _down } && { alive _y32 } && { _top < 5 }, format ["a Y-32 told to land with the order '%1' still open: landed (%2, %3 s) and stayed there for a minute (%4 m up at most)", _open, _down, _took, _top toFixed 1]] call AIC_T_check;
[_rec] call AIC_fnc_deleteHelipads;
deleteVehicleCrew _y32;
deleteVehicle _y32;
[west] call AIC_fnc_removeCommander;
deleteMarker "aic_base_west";
