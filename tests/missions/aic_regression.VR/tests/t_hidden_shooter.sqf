// AIC_fnc_sentryWatch: an enemy the sentries have seen, and who is out of their sight since the last alarm, is no news.
// When he shoots at them from there he is, although nobody sees him. (t_sentry_news has the rest, in 9 minutes)
#include "\z\aic\addons\main\script_component.hpp"
private _id = "HIDDENSHOT";
private _c = [west, [
    ["useHeadlessClients", false], ["useMorale", false], ["useQRF", false], ["huntIntruders", false], ["earlyAlarm", false], ["manageDynSim", false], ["manageGarrisons", false], ["orderDelay", 0]
]] call AIC_T_cmd;
private _pos = [0, 0] call AIC_T_at;
private _obj = [_c, _pos, "ShotTown", 120, 1, "MARKER"] call AIC_fnc_addObjective;
_obj set ["owner", west];
private _g = [west, _pos, 2] call AIC_T_squad;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _rec = (_c get "groupData") getOrDefault [hashValue _g, createHashMap];
_rec set ["objective", _obj get "id"];
private _men = units _g;
private _foe = leader ([east, _pos getPos [90, 0], 1] call AIC_T_squad);
{
    _x allowDamage false;
    _x disableAI "PATH";
    _x disableAI "WEAPONAIM";
    _x setDir 0;
    _x doWatch (_pos getPos [300, 0]);
    _x setVariable ["AIC_sentry", true];
} forEach _men;
_foe allowDamage false;
_foe disableAI "ALL";
private _fnc_know = { params ["_i"]; selectMax (_men apply { (_x targetKnowledge _foe) select _i }) };
private _fnc_watch = { _obj set ["alarmTime", time - AIC_ALARM_REPEAT - 5]; [_c, _g, _rec] call AIC_fnc_sentryWatch };

private _t = time;
{ _x reveal [_foe, 4] } forEach _men;
waitUntil { sleep 0.5; ([2] call _fnc_know) > _t || { time - _t > 30 } };
private _seen = [2] call _fnc_know;
[_id, _seen > 0 && { call _fnc_watch }, format ["setup: they see him after %1 s and that is an alarm", (_seen - _t) toFixed 1]] call AIC_T_check;

// behind their backs, with four containers round him
private _at = _pos getPos [150, 180];
private _walls = [0, 90, 180, 270] apply {
    private _w = createVehicle ["Land_Cargo20_grey_F", _at getPos [4, _x], [], 0, "CAN_COLLIDE"];
    _w setDir _x;
    _w enableSimulation false;
    _w
};
_foe setPosATL _at;
// (what they have just seen counts for a moment longer)
_t = time;
waitUntil { sleep 0.5; time - ([2] call _fnc_know) > 1.5 || { time - _t > 20 } };
// (the alarm was about him, a moment ago)
_obj set ["alarmHeard", [_foe]];
_obj set ["sentryTime", time];
private _since = time + 3;
sleep 4;
private _listed = (_men findIf { _foe in (_x targets [false, AIC_SENTRY_RANGE, [east]]) }) >= 0;
[_id, _listed && { ([2] call _fnc_know) < _since } && { ([3] call _fnc_know) < _since } && { !(call _fnc_watch) },
    format ["he is behind walls, they remember him (%1, seen %2 s ago): no news", _listed, (time - ([2] call _fnc_know)) toFixed 1]] call AIC_T_check;

// his bullets fly past their heads
for "_i" from 1 to 6 do {
    {
        private _from = (eyePos _x) vectorAdd [0.6, -25, 0.2];
        private _b = createVehicle ["B_65x39_Caseless", ASLToAGL _from, [], 0, "CAN_COLLIDE"];
        _b setPosASL _from;
        _b setVelocity [0, 750, 0];
        _b setShotParents [_foe, _foe];
    } forEach _men;
    sleep 0.3;
};
sleep 1;
private _sight = [2] call _fnc_know;
private _shot = [3] call _fnc_know;
diag_log text format ["AIC_TEST|%1|TRACE|now %2, since %3, seen %4, endangered %5, knowledge %6", _id, time, _since, _sight, _shot, _men apply { _x targetKnowledge _foe }];
[_id, _shot > _since && { _sight < _since } && { call _fnc_watch }, format ["he shoots at them from there (%1 s ago, last seen %2 s ago): that is an alarm", (time - _shot) toFixed 1, (time - _sight) toFixed 1]] call AIC_T_check;
{ deleteVehicle _x } forEach _walls + [_foe];
