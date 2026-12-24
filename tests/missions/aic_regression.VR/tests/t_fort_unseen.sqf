// a place digs in while a player looks on (AIC_fnc_fortifyCycle, AIC_fnc_unseen): nothing appears before his eyes. After
// AIC_FORT_UNSEEN s it is enough that he is AIC_FORT_SIGHT m away, and once he is gone the rest is built
#include "\z\aic\addons\main\script_component.hpp"

private _id = "FORTUNSEEN";
private _c = [west, [
    ["fortifyObjectives", true], ["garrisonManStatics", false], ["readyFromStart", false],
    ["useTransport", false], ["useAir", false], ["useHeadlessClients", false], ["jevEnabled", false], ["cacheDistance", 0]
]] call AIC_T_cmd;
private _places = [["FuSeen", [-1500, 0]], ["FuAlone", [2500, 0]]] apply {
    _x params ["_name", "_at"];
    private _o = [_c, _at call AIC_T_at, _name, 200, 1, "MARKER", false, 0] call AIC_fnc_addObjective;
    { _o set _x } forEach [["owner", west], ["fortHeldSince", time - 1000]];
    _o
};
// (no headquarters of its own to dig in)
_c set ["objectives", [] + _places];
_places params ["_seen", "_alone"];
{ [west, _x get "pos", 2] call AIC_T_squad } forEach _places;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _fnc_run = { params ["_n"]; for "_i" from 1 to _n do { _c set ["fortifyTime", -1e6]; [_c] call AIC_fnc_fortifyCycle } };
private _fnc_fort = { _this getOrDefault ["fort", createHashMap] };
private _fnc_objects = { ((_this call _fnc_fort) getOrDefault ["objects", []]) select { alive _x } };

// where the first piece will be, a man looks on 10 m from there (VR is flat and empty: he sees the whole place)
private _plan = ([_c, _seen] call AIC_fnc_fortifyPlan) get "items";
if (_plan isEqualTo []) exitWith { [_id, false, "setup: a plan for the place"] call AIC_T_check };
private _by = ((_plan select 0) select 2) getPos [10, 0];
private _man = (createGroup [civilian, true]) createUnit ["C_man_1", _by, [], 0, "NONE"];
_man disableAI "MOVE";
_man setPosATL [_by select 0, _by select 1, 0];
AIC_watchers = [_man];
sleep 1;
// (more passes than AIC_FORT_TRIES: waiting for him is no try)
[AIC_FORT_TRIES + 4] call _fnc_run;
private _n0 = count (_seen call _fnc_objects);
private _other = count (_alone call _fnc_objects);
[_id, _n0 == 0 && { !((_seen call _fnc_fort) getOrDefault ["done", true]) }, format ["nothing appears while he looks on (%1 objects of %2 planned)", _n0, count _plan]] call AIC_T_check;
[_id, (_alone call _fnc_fort) getOrDefault ["done", false] && { _other >= 8 }, format ["the place he cannot see is dug in (%1 objects, he is %2 m from it)", _other, round (_man distance2D (_alone get "pos"))]] call AIC_T_check;

// (he stays: again more passes than AIC_FORT_TRIES, and what is near him is still in the plan)
(_seen call _fnc_fort) set ["since", time - AIC_FORT_UNSEEN - 1];
[AIC_FORT_TRIES + 6] call _fnc_run;
private _built = _seen call _fnc_objects;
private _near = { (_x distance2D _man) < AIC_FORT_SIGHT } count _built;
[_id, count _built >= 4 && { _near == 0 } && { count _built < count _plan } && { count ((_seen call _fnc_fort) get "items") == count _plan }, format ["after a while all but what is near him: %1 of %2 objects, %3 within %4 m of him", count _built, count _plan, _near, AIC_FORT_SIGHT]] call AIC_T_check;

AIC_watchers = nil;
deleteVehicle _man;
sleep 1;
[4] call _fnc_run;
_built = _seen call _fnc_objects;
[_id, (_seen call _fnc_fort) getOrDefault ["done", false] && { count _built == count _plan }, format ["he is gone: the rest is built (%1 of %2)", count _built, count _plan]] call AIC_T_check;
