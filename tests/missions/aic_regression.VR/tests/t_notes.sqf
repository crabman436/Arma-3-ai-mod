// what a mission maker is told when something in his mission is wrong (AIC_fnc_checkSettings,
// AIC_fnc_checkMission, AIC_fnc_setSetting): the right name is in the note, the right value counts
private _id = "NOTES";
private _keptNotes = +(AIC_ns getOrDefault ["notes", []]);
AIC_ns set ["notes", []];
private _fnc_told = {   // is there a note with all these words? (and forget them)
    params ["_words"];
    private _notes = AIC_ns getOrDefault ["notes", []];
    private _hit = (_notes findIf { private _n = _x; (_words findIf { (_n find _x) < 0 }) < 0 }) >= 0;
    if (!_hit) then { diag_log text format ["AIC_TEST|NOTES|INFO|wanted %1, told %2", _words, _notes]; };
    AIC_ns set ["notes", []];
    _hit
};

[west] call AIC_fnc_removeCommander;

// --- settings
private _ok = [createHashMapFromArray [["Aggression", 0.8]], "WEST"] call AIC_fnc_checkSettings;
[_id, (_ok getOrDefault ["aggression", -1]) == 0.8 && { !("Aggression" in _ok) } && { [["WEST", "Aggression", "aggression"]] call _fnc_told }, "other capitals: taken for the right name, and told"] call AIC_T_check;
_ok = [createHashMapFromArray [["useArtilery", false]], "WEST"] call AIC_fnc_checkSettings;
[_id, "useArtilery" in _ok && { !("useArtillery" in _ok) } && { [["useArtilery", "Did you mean ""useArtillery"""]] call _fnc_told }, "a wrong name: kept, the right one is named"] call AIC_T_check;
_ok = [createHashMapFromArray [["zzz", 1]]] call AIC_fnc_checkSettings;
[_id, "zzz" in _ok && { [["zzz", "it does nothing."]] call _fnc_told }, "a name like no other: no guess"] call AIC_T_check;
_ok = [createHashMapFromArray [["aggression", "0.8"], ["useAir", 0]]] call AIC_fnc_checkSettings;
[_id, count _ok == 0 && { count (AIC_ns get "notes") == 2 } && { [["useAir", "true or false"]] call _fnc_told }, "wrong types: left out, two notes"] call AIC_T_check;
_ok = [[["aggression", 7], ["loopInterval", 1], ["maxAutoObjectives", 3.4]]] call AIC_fnc_checkSettings;
[_id, (_ok get "aggression") == 1 && { (_ok get "loopInterval") == 5 } && { (_ok get "maxAutoObjectives") == 3 } && { count (AIC_ns get "notes") == 3 } && { [["aggression", "from 0 to 1"]] call _fnc_told },
    format ["pairs instead of a HashMap, numbers out of range: %1", _ok]] call AIC_T_check;
_ok = [[["aggression", 0.3], ["feints", false], ["casSkill", -1]]] call AIC_fnc_checkSettings;
[_id, count _ok == 3 && { (AIC_ns get "notes") isEqualTo [] }, "nothing wrong: nothing said"] call AIC_T_check;
private _defaults = [] call AIC_fnc_defaultSettings;
_ok = [_defaults] call AIC_fnc_checkSettings;
private _other = (keys _defaults) select { !(_x in _ok) || { (_ok get _x) isNotEqualTo (_defaults get _x) } };
[_id, count _ok == count _defaults && { _other isEqualTo [] } && { (AIC_ns get "notes") isEqualTo [] }, format ["the %1 defaults themselves pass (%2, %3)", count _defaults, _other, AIC_ns get "notes"]] call AIC_T_check;
AIC_ns set ["notes", []];

// --- a commander takes what is right; a second one for his side
private _wake = dynamicSimulationDistance "Group";
private _c = [west, [["aggression", 0.9], ["jevEnabled", "no"], ["autoObjectives", false], ["loopInterval", 600], ["dynSimDistance", _wake + 130]]] call AIC_fnc_createCommander;
private _woken = dynamicSimulationDistance "Group";
"Group" setDynamicSimulationDistance _wake; // (it counts for the whole mission: as it was for the tests after this one)
[_id, abs (_woken - _wake - 130) < 1, format ["dynSimDistance: parked groups wake up at %1 m, %2 before", _woken, _wake]] call AIC_T_check;
terminate (_c getOrDefault ["loopHandle", scriptNull]);
[_id, ([_c, "aggression"] call AIC_fnc_getSetting) == 0.9 && { ([_c, "jevEnabled"] call AIC_fnc_getSetting) isEqualTo true } && { [["WEST", "jevEnabled"]] call _fnc_told }, "createCommander: 0.9 counts, ""no"" does not"] call AIC_T_check;
_c set ["testMark", 7];
private _again = [west, [["aggression", 0.1]]] call AIC_fnc_createCommander;
// (asked for again, a commander whose loop has ended thinks again: his loop would add notes of its own)
terminate (_c getOrDefault ["loopHandle", scriptNull]);
[_id, (_again getOrDefault ["testMark", 0]) == 7 && { ([_c, "aggression"] call AIC_fnc_getSetting) == 0.9 } && { [["WEST", "already"]] call _fnc_told }, "a second commander for a side: told"] call AIC_T_check;
[west] call AIC_fnc_createCommander;
terminate (_c getOrDefault ["loopHandle", scriptNull]);
[_id, (AIC_ns get "notes") isEqualTo [], "asked for again without settings: nothing said"] call AIC_T_check;

// --- a setting of a running commander
private _r = [west, "feints", false] call AIC_fnc_setSetting;
[_id, _r && { !([_c, "feints"] call AIC_fnc_getSetting) } && { (AIC_ns get "notes") isEqualTo [] }, "setSetting: by side and name"] call AIC_T_check;
_r = [_c, [["feint", true], ["useAir", false]]] call AIC_fnc_setSetting;
[_id, !_r && { !([_c, "useAir"] call AIC_fnc_getSetting) } && { [["feint", "Did you mean ""feints"""]] call _fnc_told }, "setSetting: the right one counts, the wrong one is told"] call AIC_T_check;
[_id, !([civilian, "feints", true] call AIC_fnc_setSetting) && { [["CIV", "no commander"]] call _fnc_told }, "setSetting: a side without a commander"] call AIC_T_check;

// --- the map
private _marks = [["aic_base_blufor", ["aic_base_blufor", "Call it aic_base_west."]], ["aic_town_1", ["aic_town_1", "aic_obj"]]];
{ createMarker [_x select 0, [100, 100, 0]]; } forEach _marks;
// (only his bases, whatever markers and modules there are)
_c set ["objectives", (_c get "objectives") select { (_x getOrDefault ["isBase", false]) isEqualTo true }];
[_c] call AIC_fnc_checkMission;
private _notes = +(AIC_ns get "notes");
{ AIC_ns set ["notes", +_notes]; [_id, [_x select 1] call _fnc_told, format ["marker %1: told what to write", _x select 0]] call AIC_T_check; } forEach _marks;
AIC_ns set ["notes", +_notes];
[_id, [["WEST", "no place to fight for"]] call _fnc_told, "no objective but the headquarters: told"] call AIC_T_check;
{ deleteMarker (_x select 0); } forEach _marks;
private _n = count (_c get "objectives");
private _o = [_c, getMarkerPos "aic_not_there", "Nowhere", 200, 2, "MARKER"] call AIC_fnc_addObjective;
[_id, count _o == 0 && { count (_c get "objectives") == _n } && { [["Nowhere", "corner"]] call _fnc_told }, "an objective at a marker that is not there: left out and told"] call AIC_T_check;

// --- the troops
private _left = { ((units _x) findIf { alive _x }) >= 0 } count (groups west);
[_id, _left == 0, format ["setup: no troops of his side from an earlier test (%1)", _left]] call AIC_T_check;
[_c, true] call AIC_fnc_checkMission;
[_id, [["WEST", "no groups"]] call _fnc_told, "no troops: told"] call AIC_T_check;
private _g = [west, [0, 0] call AIC_T_at, 4] call AIC_T_squad;
_g setVariable ["AIC_exclude", true];
sleep 0.5;
[_c] call AIC_fnc_registerGroups;
[_c, true] call AIC_fnc_checkMission;
[_id, [["WEST has 1 groups", "1 with AIC_exclude"]] call _fnc_told, "all of them left out: told why"] call AIC_T_check;
_g setVariable ["AIC_exclude", nil];
[_c] call AIC_fnc_registerGroups;
[_c, true] call AIC_fnc_checkMission;
[_id, [["WEST has only 1 groups", "Manage garrisons"]] call _fnc_told, "too few for garrisons: told"] call AIC_T_check;
[_c, "manageGarrisons", false] call AIC_fnc_setSetting;
[_c, true] call AIC_fnc_checkMission;
[_id, (AIC_ns get "notes") isEqualTo [], "garrisons off: nothing said"] call AIC_T_check;

{ deleteVehicle _x; } forEach (units _g);
[west] call AIC_fnc_removeCommander;
AIC_ns set ["notes", _keptNotes];
