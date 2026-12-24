// an army too small to guard every place it holds (setting "garrisonsFitArmy", AIC_fnc_garrisonStatus): three squads with
// a base and two places, one of them inside the base. Every place wanted its full garrison, all three squads guarded
// something and nobody ever attacked. Now the base has its guard, and squads are free for the empty town
#include "\z\aic\addons\main\script_component.hpp"

private _id = "SMALLARMY";
private _basePos = [-3000, 0] call AIC_T_at;
private _farPos = [-3000, 1500] call AIC_T_at;
private _c = [west, [
    ["manageGarrisons", true], ["garrisonPerPriority", 8], ["useAir", false], ["useTransport", false], ["useQRF", false], ["useMorale", false],
    ["useRecon", false], ["jevEnabled", false], ["aggression", 0.5], ["orderDelay", 0], ["useHeadlessClients", false], ["operations", false]
]] call AIC_T_cmd;
private _set = _c get "settings";
private _base = [_c, "BASE_HQ"] call AIC_fnc_getObjective;
if (count _base == 0) exitWith { [_id, false, "setup: the commander has a main base"] call AIC_T_check };
{ _base set _x } forEach [["owner", west], ["pos", _basePos], ["radius", 300]];
_c set ["hq", _basePos];
private _inside = [_c, _basePos vectorAdd [60, 0, 0], "SmallInside", 300, 2, "MARKER"] call AIC_fnc_addObjective;
private _far = [_c, _farPos, "SmallFar", 200, 2, "MARKER"] call AIC_fnc_addObjective;
{ _x set ["owner", west] } forEach [_inside, _far];
private _town = [_c, [-1500, 0] call AIC_T_at, "SmallTown", 200, 1, "MARKER"] call AIC_fnc_addObjective;
_town set ["owner", sideUnknown];
private _ids = [_base, _inside, _far] apply { _x get "id" };

private _homes = [[_basePos, 0], [_basePos vectorAdd [0, 60, 0], 0], [_farPos, 2]];
private _squads = _homes apply { [west, _x select 0, 8] call AIC_T_squad };
sleep 0.5;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _gd = _c get "groupData";
private _recs = _squads apply { _gd getOrDefault [hashValue _x, createHashMap] };
if ((_recs findIf { count _x == 0 }) >= 0) exitWith { [_id, false, "setup: three squads under command"] call AIC_T_check };
private _fnc_home = {
    {
        private _r = _x;
        (_homes select _forEachIndex) params ["_p", "_i"];
        { _r set _x } forEach [["task", "DEFEND"], ["objective", _ids select _i], ["home", _ids select _i], ["taskPos", _p], ["taskTime", time - 1000]];
    } forEach _recs;
    _c set ["assaults", createHashMap];
    _c set ["orderQueue", []];
    _c set ["stance", "OFFENSIVE"];
};
private _all = 0;
{ _all = _all + (_x get "power") } forEach _recs;

// [what the three places want, squads the plan sends to attack]
private _fnc_plan = {
    params ["_on"];
    _set set ["garrisonsFitArmy", _on];
    call _fnc_home;
    [_c] call AIC_fnc_scoreObjectives;
    private _plan = [_c] call AIC_fnc_allocateForces;
    private _g = _c get "garrisons";
    [_ids apply { (_g getOrDefault [_x, createHashMap]) getOrDefault ["desired", -1] }, { (_x get "task") isEqualTo "ATTACK" } count _plan]
};
([false] call _fnc_plan) params ["_old", "_oldGo"];
[_id, _old isEqualTo [16, 16, 16] && { _oldGo == 0 }, format ["setting off: the places want %1, more than the %2 there are, and %3 squads attack", _old, _all toFixed 0, _oldGo]] call AIC_T_check;
([true] call _fnc_plan) params ["_new", "_newGo"];
private _share = _all * linearConversion [0, 1, 0.5, AIC_KEEP_SHARE_LOW, AIC_KEEP_SHARE_HIGH, true];
[_id, (_new select 0) > 0 && { (_new select 0) <= _share + 0.01 } && { (_new select 1) == 0 } && { (_new select 2) == 0 }, format ["with it the base has its guard and the other two none: they want %1 of %2", _new, _all toFixed 0]] call AIC_T_check;
[_id, _newGo > 0, format ["and squads go for the empty town: %1", _newGo]] call AIC_T_check;

// what the mission maker asks for himself stands, and so does what a threat adds
_far set ["garrison", 8];
([true] call _fnc_plan) params ["_named"];
[_id, (_named select 2) == 8, format ["a garrison set by the mission maker is kept: %1", _named]] call AIC_T_check;
_far set ["garrison", 0];
_c set ["threats", [createHashMapFromArray [["pos", _farPos vectorAdd [500, 0, 0]], ["power", 12], ["armorPower", 0], ["groups", 1], ["newestSeen", time]]]];
([true] call _fnc_plan) params ["_pressed"];
[_id, abs ((_pressed select 2) - 6) < 0.01, format ["an enemy near the far place: it wants half his power (%1)", _pressed]] call AIC_T_check;
_c set ["threats", []];

// an army that is large enough guards everything as before
_set set ["garrisonPerPriority", 1];
([true] call _fnc_plan) params ["_large"];
[_id, _large isEqualTo [2, 2, 2], format ["an army large enough guards every place: %1", _large]] call AIC_T_check;
