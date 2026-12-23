// attacks that start together (setting "hHour": AIC_fnc_hHour, AIC_fnc_airHold): the supporting attack
// waits for the main one and goes in shortly before it, a helicopter squad waits aboard and is set down
// when its assault starts, and nobody waits for good
#include "\z\aic\addons\main\script_component.hpp"

private _id = "HHOUR";
private _c = [west, [
    ["hHour", true], ["useArtillery", false], ["useAir", true], ["useTransport", true], ["useAirlift", false], ["useParadrop", false], ["useFastRope", false],
    ["heliTransportDistance", 1500], ["transportMinDistance", 1000], ["transportWaves", false], ["useHeadlessClients", false], ["jevEnabled", false],
    ["useMorale", false], ["orderDelay", 0], ["useRecon", false], ["nightAssaults", false], ["cacheDistance", 0]
]] call AIC_T_cmd;
private _set = _c get "settings";
private _fnc_obj = {
    params ["_name", "_at"];
    private _o = [_c, _at call AIC_T_at, _name, 200, 1, "MARKER"] call AIC_fnc_addObjective;
    _o set ["owner", east];
    _o set ["urban", false];
    _o
};
private _mainObj = ["HhMain", [1500, 0]] call _fnc_obj;
private _sideObj = ["HhSide", [1500, 2500]] call _fnc_obj;
private _mid = _mainObj get "id";
private _sid = _sideObj get "id";
_c set ["operation", createHashMapFromArray [["n", 1], ["main", _mid], ["supports", [_sid]], ["place", ""], ["start", time], ["men", createHashMap], ["lossShare", 0], ["reserveTo", ""], ["reserveWhy", ""]]];

private _ground = [[-1000, -300], [-1000, 300]] apply { [west, _x call AIC_T_at, 8] call AIC_T_squad };
private _side = [west, [-1000, 2500] call AIC_T_at, 8] call AIC_T_squad;
(["B_Heli_Transport_01_F", [-2000, -200] call AIC_T_at] call AIC_T_veh) params ["_heli", "_heliG"];
private _flyer = [west, [-2000, 0] call AIC_T_at, 8] call AIC_T_squad;
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _gd = _c get "groupData";
private _fr = _gd get hashValue _flyer;
private _tr = _gd get hashValue _heliG;
// (the others walk: the helicopter is for the squad next to it)
_set set ["useTransport", false];
{ [_c, _x, "ATTACK", _mainObj get "pos", _mid, true] call AIC_fnc_issueOrder } forEach _ground;
[_c, _side, "ATTACK", _sideObj get "pos", _sid, true] call AIC_fnc_issueOrder;
_set set ["useTransport", true];
[_c, _flyer, "ATTACK", _mainObj get "pos", _mid] call AIC_fnc_issueOrder;
private _assaults = _c getOrDefault ["assaults", createHashMap];
private _main = _assaults getOrDefault [_mid, createHashMap];
private _support = _assaults getOrDefault [_sid, createHashMap];
[_id, (_fr get "task") isEqualTo "TRANSPORTED" && { (_main getOrDefault ["state", ""]) isEqualTo "STAGE" } && { (_support getOrDefault ["state", ""]) isEqualTo "STAGE" },
    format ["setup: two assaults gather, a squad goes to the main one by helicopter (%1, %2, %3)", _fr get "task", _main getOrDefault ["state", "-"], _support getOrDefault ["state", "-"]]] call AIC_T_check;
if ((_fr get "task") isNotEqualTo "TRANSPORTED") exitWith {};

// (a leader set down past the waypoint halfway is back at it a moment later, 860 m from where he was put:
// the last one has to be his current one)
private _fnc_there = {
    params ["_g"];
    private _sp = (_gd get hashValue _g) getOrDefault ["stagePos", []];
    if (count _sp >= 2) then { { _x setPosATL (_sp vectorAdd [random 8, random 8, 0]) } forEach units _g; };
    _g setCurrentWaypoint [_g, (count waypoints _g) - 1];
};
private _fnc_off = { // m from the leaders to their assembly areas
    _ground apply { round ((leader _x) distance2D ((_gd get hashValue _x) getOrDefault ["stagePos", [0, 0, 0]])) }
};
private _t0 = time;
private _next = 0;
private _fnc_step = {
    sleep 1;
    if (time < _next) exitWith {};
    _next = time + 10;
    [_c] call AIC_fnc_updateGroups;
    [_c] call AIC_fnc_transportCycle;
    [_c] call AIC_fnc_assaultCycle;
};
private _fnc_aboard = { { alive _x && { (objectParent _x) isEqualTo _heli } } count units _flyer };

// the supporting attack is there first and waits; the helicopter squad gets in and waits too
[_side] call _fnc_there;
waitUntil { call _fnc_step; time - _t0 > 170 || { "airSince" in _tr } };
private _boarded = round (time - _t0);
private _t1 = time;
private _up = 0;
waitUntil { call _fnc_step; _up = _up max ((getPosATL _heli) select 2); time - _t1 > 35 };
[_id, "airSince" in _tr && { !("airGone" in _tr) } && { (call _fnc_aboard) == 8 } && { [_heli] call AIC_fnc_isLanded },
    format ["the squad sits in the helicopter after %1 s and waits at the pickup (%2 aboard, highest %3 m)", _boarded, call _fnc_aboard, round _up]] call AIC_T_check;
[_id, (_support get "state") isEqualTo "STAGE" && { (_support getOrDefault ["stagingReason", ""]) isEqualTo "h-hour" } && { (_main get "state") isEqualTo "STAGE" },
    format ["the supporting attack could go in and waits for the main one (%1, '%2')", _support get "state", _support getOrDefault ["stagingReason", ""]]] call AIC_T_check;

// the main force is there: everybody gets his time
{ [_x] call _fnc_there } forEach _ground;
private _t2 = time;
sleep 1;
private _put = call _fnc_off;
[_id, selectMax _put < 50, format ["setup: the main force is at its assembly area (%1 m from it)", _put]] call AIC_T_check;
private _down = -1;
private _flew = -1;
waitUntil {
    call _fnc_step;
    if (_flew < 0 && { "airGone" in _tr }) then { _flew = _tr get "airGone" };
    if (_down < 0 && { _flew >= 0 } && { (call _fnc_aboard) == 0 }) then { _down = time };
    time - _t2 > 260 || { (_main get "state") isEqualTo "GO" && { _down >= 0 } }
};
diag_log text format ["AIC_TEST|%1|INFO|after %2 s: main attack %3 ('%4', leaders %5 m from the assembly area), supporting one %6 ('%7')", _id, round (time - _t2),
    _main get "state", _main getOrDefault ["stagingReason", ""], call _fnc_off, _support get "state", _support getOrDefault ["stagingReason", ""]];
private _goMain = _main getOrDefault ["goTime", -1];
private _goSide = _support getOrDefault ["goTime", -1];
[_id, _goMain >= 0 && { _goSide >= 0 } && { _goSide < _goMain } && { (_goMain - _goSide) <= 90 },
    format ["both start %1 s and %2 s after the last force was there, the supporting one %3 s before the main one", round (_goSide - _t2), round (_goMain - _t2), round (_goMain - _goSide)]] call AIC_T_check;
[_id, _down >= 0 && { (_goMain - _down) <= 60 } && { (_goMain - _down) >= -15 },
    format ["the squad gets out %1 s before the main attack starts (%2 s from take-off, %3 s estimated)", round (_goMain - _down), round (_down - _flew), round (_tr getOrDefault ["airFlight", -1])]] call AIC_T_check;
[_id, alive _heli && { (_fr get "task") isEqualTo "ATTACK" } && { ({ alive _x } count units _flyer) == 8 }, format ["and attacks (%1, %2 men)", _fr get "task", { alive _x } count units _flyer]] call AIC_T_check;

// --- nobody waits for good ----------------------------------------------------------------------------------
{ _assaults deleteAt _x } forEach [_mid, _sid];
_set set ["useTransport", false];
{ (_gd get hashValue _x) set ["task", "IDLE"]; { _x setPosATL (([-1000, -1500] call AIC_T_at) vectorAdd [random 20, random 20, 0]) } forEach units _x } forEach (_ground + [_flyer, _side]);
sleep 1;
[_c, _ground select 0, "ATTACK", _mainObj get "pos", _mid, true] call AIC_fnc_issueOrder;
[_c, _side, "ATTACK", _sideObj get "pos", _sid, true] call AIC_fnc_issueOrder;
_main = _assaults getOrDefault [_mid, createHashMap];
_support = _assaults getOrDefault [_sid, createHashMap];
[_side] call _fnc_there;
[_c] call AIC_fnc_updateGroups;
[_c] call AIC_fnc_assaultCycle;
private _first = _support getOrDefault ["state", ""];
_support set ["hReady", time - AIC_HHOUR_WAIT + 20];
[_c] call AIC_fnc_assaultCycle;
private _second = _support getOrDefault ["state", ""];
_support set ["hReady", time - AIC_HHOUR_WAIT - 1];
[_c] call AIC_fnc_assaultCycle;
[_id, _first isEqualTo "STAGE" && { _second isEqualTo "STAGE" } && { (_support getOrDefault ["state", ""]) isEqualTo "GO" } && { (_main getOrDefault ["state", ""]) isEqualTo "STAGE" },
    format ["the main attack does not get ready: after %1 s the other one goes in without it (%2, %3, %4)", AIC_HHOUR_WAIT, _first, _second, _support getOrDefault ["state", ""]]] call AIC_T_check;

// a supporting attack that comes in a column counts as there when the column will be in time (AIC_fnc_columnWatch)
{ _assaults deleteAt _x } forEach [_mid, _sid];
{ (_gd get hashValue _x) set ["task", "IDLE"]; { _x setPosATL (([-1000, -1500] call AIC_T_at) vectorAdd [random 20, random 20, 0]) } forEach units _x } forEach [_ground select 0, _side];
sleep 1;
[_c, _ground select 0, "ATTACK", _mainObj get "pos", _mid, true] call AIC_fnc_issueOrder;
[_c, _side, "ATTACK", _sideObj get "pos", _sid, true] call AIC_fnc_issueOrder;
_main = _assaults getOrDefault [_mid, createHashMap];
_support = _assaults getOrDefault [_sid, createHashMap];
_support set ["columnsDue", createHashMapFromArray [[1, time + 60]]];
[_ground select 0] call _fnc_there;
[_c] call AIC_fnc_updateGroups;
[_c] call AIC_fnc_assaultCycle;
_first = _main getOrDefault ["state", ""];
private _why = _main getOrDefault ["stagingReason", ""];
// (it was due a moment ago: its men are getting out)
_support set ["columnsDue", createHashMapFromArray [[1, time - 0.5 * AIC_HHOUR_DISMOUNT]]];
[_c] call AIC_fnc_assaultCycle;
_second = _main getOrDefault ["state", ""];
_support set ["columnsDue", createHashMapFromArray [[1, time + AIC_HHOUR_WAIT_MAIN + 100]]];
[_c] call AIC_fnc_assaultCycle;
[_id, _first isEqualTo "STAGE" && { _why isEqualTo "h-hour" } && { _second isEqualTo "STAGE" } && { (_main getOrDefault ["state", ""]) isEqualTo "GO" },
    format ["the main attack waits for a column that will be there in a minute and for one that has just got there, not for one that comes too late (%1, '%2', %3, %4)", _first, _why, _second, _main getOrDefault ["state", ""]]] call AIC_T_check;

// under fire nobody looks at the clock
{ _assaults deleteAt _x } forEach [_mid, _sid];
{ (_gd get hashValue _x) set ["task", "IDLE"]; { _x setPosATL (([-1000, -1500] call AIC_T_at) vectorAdd [random 20, random 20, 0]) } forEach units _x } forEach [_ground select 0, _side];
sleep 1;
[_c, _ground select 0, "ATTACK", _mainObj get "pos", _mid, true] call AIC_fnc_issueOrder;
[_c, _side, "ATTACK", _sideObj get "pos", _sid, true] call AIC_fnc_issueOrder;
_support = _assaults getOrDefault [_sid, createHashMap];
[_side] call _fnc_there;
[_c] call AIC_fnc_updateGroups;
[_c] call AIC_fnc_assaultCycle;
_first = _support getOrDefault ["state", ""];
(_gd get hashValue _side) set ["lastHit", time];
[_c] call AIC_fnc_assaultCycle;
[_id, _first isEqualTo "STAGE" && { (_support getOrDefault ["state", ""]) isEqualTo "GO" }, format ["a force that is shot at goes in at once (%1, %2)", _first, _support getOrDefault ["state", ""]]] call AIC_T_check;

// without the setting
{ _assaults deleteAt _x } forEach [_mid, _sid];
_set set ["hHour", false];
{ (_gd get hashValue _x) set ["task", "IDLE"]; (_gd get hashValue _x) set ["lastHit", -1e6]; { _x setPosATL (([-1000, -1500] call AIC_T_at) vectorAdd [random 20, random 20, 0]) } forEach units _x } forEach [_ground select 0, _side];
sleep 1;
[_c, _ground select 0, "ATTACK", _mainObj get "pos", _mid, true] call AIC_fnc_issueOrder;
[_c, _side, "ATTACK", _sideObj get "pos", _sid, true] call AIC_fnc_issueOrder;
_support = _assaults getOrDefault [_sid, createHashMap];
[_side] call _fnc_there;
[_c] call AIC_fnc_updateGroups;
[_c] call AIC_fnc_assaultCycle;
[_id, (_support getOrDefault ["state", ""]) isEqualTo "GO", format ["with the setting off it goes in when it is there (%1)", _support getOrDefault ["state", ""]]] call AIC_T_check;
