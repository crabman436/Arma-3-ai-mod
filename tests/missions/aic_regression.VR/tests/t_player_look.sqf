// what a man steered by a player knows, asked on that player's machine and sent back (AIC_fnc_playerEyes,
// AIC_fnc_playerLook, AIC_fnc_playerSeen; runner HC=1): the headless client takes over a soldier, as in
// t_player. Its answer arrives like a call of the server's own (AIC_fnc_fromHC): that the answer of a
// real player is let through, and one for another squad is not, is not seen here
private _id = "PLOOK";
if ((missionNamespace getVariable ["AIC_T_HC", 0]) < 1) exitWith { [_id, "no headless client in this run (HC=0)"] call AIC_T_skip; };
private _n = [] call AIC_T_waitHC;
[_id, _n >= 1, format ["%1 headless client(s) connected", _n]] call AIC_T_check;
if (_n < 1) exitWith {};
private _owner = ([] call AIC_fnc_hcOwners) select 0;
private _hcUnit = (allPlayers select { owner _x == _owner }) param [0, objNull];
private _c = [west, [["autoObjectives", false], ["jevEnabled", false], ["useHeadlessClients", false]]] call AIC_T_cmd;
private _squad = [west, [0, 0] call AIC_T_at, 1] call AIC_T_squad;
private _foes = [east, [0, 150] call AIC_T_at, 3] call AIC_T_squad;
{ _x disableAI "ALL"; _x allowDamage false; } forEach (units _foes);
private _man = leader _squad;
_man allowDamage false;
_squad setCombatMode "BLUE";
_squad setGroupOwner _owner;
private _t = time;
waitUntil { sleep 0.2; owner _man == _owner || { time - _t > 20 } };
[_man] remoteExec ["selectPlayer", _owner];
_t = time;
waitUntil { sleep 0.2; isPlayer _man || { time - _t > 20 } };
[_id, isPlayer _man && { !local _man }, "setup: the client is this soldier now"] call AIC_T_check;

// its answer, sent back by the test
private _fnc_look = {
    AIC_T_look = nil;
    [[_squad, west], {
        AIC_T_look = _this call AIC_fnc_playerLook;
        publicVariable "AIC_T_look";
    }] remoteExec ["call", _owner];
    private _t0 = time;
    waitUntil { sleep 0.2; !isNil "AIC_T_look" || { time - _t0 > 15 } };
    missionNamespace getVariable ["AIC_T_look", ["no answer"]]
};
sleep 20;
private _rows = call _fnc_look;
// (no check: there is nobody who looks at a screen)
["t_player_look: without being told, after 20 s 150 m away, he knows %1 of 3: %2", [count _rows, _rows apply { if (_x isEqualType []) then { _x select 6 } else { _x } }]] call AIC_fnc_log;
[[_squad, units _foes], { params ["_g", "_u"]; { _g reveal [_x, 4]; } forEach _u; }] remoteExec ["call", _owner];
sleep 2;
_rows = call _fnc_look;
[_id, count _rows == 3 && { (_rows findIf { !(_x isEqualType []) || { !((_x param [4, objNull]) in (units _foes)) } }) < 0 }, format ["his machine tells the three that were called out to him (%1)", _rows]] call AIC_T_check;
// the way of the mod: asked in one cycle, used in the next
AIC_ns deleteAt "playerSeen";
_c set ["knownEnemies", []];
private _fnc_known = { ((_c get "knownEnemies") findIf { (_x get "group") isEqualTo _foes }) >= 0 };
[_c] call AIC_fnc_gatherIntel;
private _first = call _fnc_known;
private _key = hashValue _squad;
_t = time;
waitUntil { sleep 0.2; _key in (AIC_ns getOrDefault ["playerSeen", createHashMap]) || { time - _t > 15 } };
[_id, count (((AIC_ns getOrDefault ["playerSeen", createHashMap]) getOrDefault [_key, [0, []]]) select 1) == 3, format ["asked, and answered with all three after %1 s", (time - _t) toFixed 1]] call AIC_T_check;
[_c] call AIC_fnc_gatherIntel;
[_id, !_first && { call _fnc_known }, "the commander knows of them in the next cycle"] call AIC_T_check;

[_hcUnit] remoteExec ["selectPlayer", _owner];
_t = time;
waitUntil { sleep 0.2; !isPlayer _man || { time - _t > 20 } };
[_id, !isPlayer _man && { ([] call AIC_fnc_hcOwners) isNotEqualTo [] }, "the client is a headless client again"] call AIC_T_check;
AIC_T_look = nil;
{ deleteVehicle _x; } forEach ((units _squad) + (units _foes));
[west] call AIC_fnc_removeCommander;
