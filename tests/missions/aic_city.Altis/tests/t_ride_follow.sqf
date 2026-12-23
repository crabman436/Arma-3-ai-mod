// the APC that carried a squad to a place thought empty (AIC_fnc_transportReturn): it goes in
// behind the squad, never far ahead of it; when its squad was never aboard and is far away it
// goes home instead of driving in alone
private _id = "RIDEFOLLOW";
private _loc = (nearestLocations [[16780, 12600, 0], ["NameCityCapital", "NameCity", "NameVillage"], 1500]) param [0, locationNull];
if (isNull _loc) exitWith { [_id, "no town near Pyrgos' grid on this map"] call AIC_T_skip; };
private _pos = locationPosition _loc;
_pos = [_pos select 0, _pos select 1, 0];
private _r = 200;
private _c = [west, [["tanksWithInfantry", true], ["useTransport", false], ["useArtillery", false], ["useAir", false], ["dynamicSquads", false]]] call AIC_T_cmd;
private _gd = _c get "groupData";
private _obj = [_c, _pos, text _loc, _r, 3, "LOCATION"] call AIC_fnc_addObjective;
_obj set ["owner", sideUnknown];
_obj set ["walkIn", true];
private _objId = _obj get "id";
private _from = [_pos, [300, 450, 560, 680, 800, 1200, 1700], 30, 14] call AIC_T_dryDir;
if (_from < 0) exitWith { [_id, "no dry way into the town"] call AIC_T_skip; };
private _home = [_c, _pos getPos [1700, _from], "Home", 200, 1, "MARKER"] call AIC_fnc_addObjective;
_home set ["owner", west];

// [APC, its group, squad]: one squad beside its APC, one 900 m behind it
private _rides = [[-12, 0], [12, 900]] apply {
    _x params ["_off", "_back"];
    (["B_APC_Wheeled_01_cannon_F", [_pos getPos [660, _from + _off], 40] call AIC_fnc_roadPos] call AIC_T_veh) params ["_v", "_g"];
    private _sq = [west, [_pos getPos [580 + _back, _from + _off], 40] call AIC_fnc_roadPos, 8] call AIC_T_squad;
    [_v, _g, _sq]
};
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
{
    _x params ["_v", "_g", "_sq"];
    [_c, _sq, "ATTACK", _pos, _objId, true] call AIC_fnc_issueOrder;
    private _rec = _g call _fnc_rec;
    _rec set ["home", _home get "id"];
    { _rec set _x } forEach [["task", "TRANSPORT"], ["transport", _sq], ["transportVeh", _v], ["riders", []]];
} forEach _rides;
[_id, count (_c getOrDefault ["assaults", createHashMap]) == 0, "setup: nobody holds the place, no assault"] call AIC_T_check;
[_c, _gd, _rides apply { (_x select 1) call _fnc_rec }, west] call AIC_fnc_transportReturn;
(_rides select 0) params ["_apc", "_apcG", "_squad"];
(_rides select 1) params ["_apc2", "_apcG2"];
[_id, ((_apcG call _fnc_rec) getOrDefault ["task", ""]) == "ATTACK" && { (_apcG getVariable ["AIC_follow", []]) isNotEqualTo [] }, "the APC follows the squad it carried"] call AIC_T_check;
[_id, ((_apcG2 call _fnc_rec) getOrDefault ["task", ""]) != "ATTACK", format ["the one whose squad is far away does not go in alone (%1)", (_apcG2 call _fnc_rec) getOrDefault ["task", ""]]] call AIC_T_check;

private _t = time;
private _cycle = time;
private _looks = 0;
private _ahead = 0;
private _worst = -1e3;
private _in = -1;
waitUntil {
    sleep 3;
    if (time - _cycle > 20) then {
        _cycle = time;
        [_c] call AIC_fnc_updateGroups;
        [_c] call AIC_fnc_freeVehicles;
        [_c] call AIC_fnc_monitorOrders;
    };
    private _men = (units _squad) select { alive _x && { (_x distance2D (leader _squad)) < 75 } };
    if (_men isNotEqualTo []) then {
        private _d = 0;
        { _d = _d + (_x distance2D _pos) } forEach _men;
        private _lead = (_d / count _men) - (_apc distance2D _pos);
        // (it stood level with them at the start)
        if (time - _t > 30) then {
            _looks = _looks + 1;
            _worst = _worst max _lead;
            if (_lead > 25) then { _ahead = _ahead + 1 };
        };
    };
    if (_in < 0 && { (_apc distance2D _pos) < _r }) then { _in = time - _t };
    (_in >= 0 && { time - _t > _in + 60 }) || { time - _t > 600 }
};
[_id, _in >= 0, format ["it gets to the place (%1 s, now %2 m from the middle, squad %3 m)", round _in, round (_apc distance2D _pos), round ((leader _squad) distance2D _pos)]] call AIC_T_check;
[_id, _looks > 20 && { _ahead <= _looks * 0.1 }, format ["and never far ahead of the men (%1 of %2 looks, %3 m at most)", _ahead, _looks, round _worst]] call AIC_T_check;
[_id, ({ alive _x } count units _squad) == 8, format ["nobody is run over (%1 of 8 left)", { alive _x } count units _squad]] call AIC_T_check;

// the squad is gone: the APC is let go
{ deleteVehicle _x } forEach units _squad;
sleep 20;
[_id, (_apcG getVariable ["AIC_follow", []]) isEqualTo [] && { !(_apc getVariable ["AIC_followHeld", false]) } && { !((_apcG call _fnc_rec) getOrDefault ["overwatch", false]) }, "without its squad it is let go"] call AIC_T_check;
