/*
    Function: AIC_fnc_checkMission

    Description:
        Looks for what makes a commander do nothing or something else than the
        mission maker meant, and says what to do about it (AIC_fnc_note).
        Called by AIC_fnc_commanderLoop: once before the first cycle for the
        map (markers that look like ours but are none, no place to fight for,
        a headquarters where nobody stands), and once AIC_CHECK_GROUPS s later for
        the troops, which a script may create after the start (no groups and
        why, too few for the garrisons, a High Command module that gives them
        all to a player as well).

    Parameters:
        0: HASHMAP - commander
        1: BOOL    - (optional) true: the troops, false (default): the map

    Returns:
        NUMBER - how many new notes

    Example:
        [_cmd] call AIC_fnc_checkMission;
*/

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_troops", false, [true]]];

if (!isServer || { count _cmd == 0 }) exitWith { 0 };

private _side = _cmd getOrDefault ["side", sideUnknown];
private _word = toLowerANSI str _side;   // west, east, guer, civ
private _new = 0;
private _fnc_note = { if (_this call AIC_fnc_note) then { _new = _new + 1; }; };

if (_troops) exitWith {
    private _all = (groups _side) select { ((units _x) findIf { alive _x }) >= 0 };
    private _mine = (_cmd getOrDefault ["groups", []]) select { !isNull _x };
    if (_mine isEqualTo []) then {
        if (_all isEqualTo []) exitWith {
            ["%1 has a commander but no groups. Place troops of this side, or choose another Side in his module.", [_side]] call _fnc_note;
        };
        private _players = { ((units _x) findIf { isPlayer _x }) >= 0 } count _all;
        private _out = { _x getVariable ["AIC_exclude", false] } count _all;
        private _led = { [_x] call AIC_fnc_highCommand } count _all;
        ["%1 has %2 groups, but its commander has none of them: %3 with a player, %4 led by a player with High Command, %5 with AIC_exclude, the others belong to the computer of a player (Zeus).",
            [_side, count _all, _players, _led, _out]] call _fnc_note;
    } else {
        if (([_cmd, "leaveHighCommand"] call AIC_fnc_getSetting) isEqualTo true
            && { ((_mine select { !isNull (hcLeader _x) }) findIf { private _scope = (hcLeader _x) getVariable ["BIS_HC_scope", objNull]; !isNull _scope && { (_scope getVariable ["addAllGroups", false]) isEqualTo true } }) >= 0 }) then {
            ["The module ""High Command - Commander"" gives a player all groups of %1, and the commander leads them too. Synchronize a module ""High Command - Subordinate"" with it and with the groups the player is to lead: the commander leaves those alone.",
                [_side]] call _fnc_note;
        };
        private _data = _cmd getOrDefault ["groupData", createHashMap];
        private _ground = { ((_data getOrDefault [hashValue _x, createHashMap]) getOrDefault ["type", ""]) in ["INF", "MOTOR", "MECH", "ARMOR"] } count _mine;
        if (_ground < AIC_CHECK_FEW && { ([_cmd, "manageGarrisons"] call AIC_fnc_getSetting) isEqualTo true }) then {
            ["%1 has only %2 groups on the ground. With ""Manage garrisons"" on, guarding his places takes most of them and few attack. Switch it off in his module, or give him %3 groups or more.",
                [_side, _ground, AIC_CHECK_FEW]] call _fnc_note;
        };
    };
    _new
};

// --- markers that begin like ours and are none
private _sides = createHashMapFromArray [
    ["west", ["blufor", "blue", "nato"]], ["east", ["opfor", "red", "csat"]], ["guer", ["ind", "resist", "green", "aaf"]]
];
{
    private _name = toLowerANSI _x;
    if ((_name find "aic_") != 0 || { (_name find "aic_dbg_") == 0 } || { (_name find AIC_MARKER_OBJ_PREFIX) == 0 }) then { continue };
    if ((["west", "east", "guer", "civ"] findIf { (_name find (AIC_MARKER_BASE_PREFIX + _x)) == 0 }) >= 0) then { continue };
    if ((_name find "aic_base") != 0) then {
        ["The marker ""%1"" does nothing. An objective begins with aic_obj, a headquarters is called aic_base_west, aic_base_east or aic_base_guer.", [_x]] call _fnc_note;
        continue
    };
    private _meant = "";
    // (the word right after it: aic_base_blufor, aic_base_red_2)
    private _word1 = ((_name select [8]) splitString "_ -.") param [0, ""];
    { if ((_y findIf { (_word1 find _x) == 0 }) >= 0) then { _meant = _x; }; } forEach _sides;
    if (_meant isEqualTo "") then {
        ["The marker ""%1"" does nothing. Call it aic_base_west, aic_base_east or aic_base_guer (Independent).", [_x]] call _fnc_note;
    } else {
        ["The marker ""%1"" does nothing. Call it aic_base_%2.", [_x, _meant]] call _fnc_note;
    };
} forEach allMapMarkers;

// --- a headquarters where nobody stands
private _hq = _cmd getOrDefault ["hq", []];
private _leaders = ((_cmd getOrDefault ["groups", []]) select { !isNull _x }) apply { leader _x };
if (!((_cmd getOrDefault ["hqOnMap", false]) isEqualTo true) && { count _hq >= 2 } && { _leaders isNotEqualTo [] }
    && { (_leaders findIf { (_x distance2D _hq) < AIC_CHECK_HQ }) < 0 }) then {
    ["%1 has no marker aic_base_%2. Its headquarters is the middle of all groups, grid %3, where none of them stands. Put a marker of that name where most of its troops are.",
        [_side, _word, mapGridPosition _hq]] call _fnc_note;
};

// --- nothing to fight for
if (((_cmd getOrDefault ["objectives", []]) findIf { !((_x getOrDefault ["isBase", false]) isEqualTo true) }) < 0) then {
    ["%1 knows no place to fight for, only its bases. Switch on ""Auto objectives"", or place an AI Commander Objective module or a marker whose name begins with aic_obj.", [_side]] call _fnc_note;
};

_new
