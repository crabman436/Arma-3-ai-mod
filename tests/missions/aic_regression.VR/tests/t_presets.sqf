// what the AI Commander module hands over: its fields, the preset, "Further settings"
// (AIC_fnc_moduleCommander, AIC_fnc_presetSettings, AIC_fnc_readSettings), and a commander
// who only defends (setting "defendOnly")
private _id = "PRESETS";
private _keptNotes = +(AIC_ns getOrDefault ["notes", []]);
AIC_ns set ["notes", []];
private _logics = createGroup [sideLogic, true];
// a module with these fields, all others as in the editor; what its commander has then
private _fnc_module = {
    params ["_fields"];
    private _l = _logics createUnit ["Logic", [0, 0] call AIC_T_at, [], 0, "NONE"];
    { _l setVariable _x; } forEach ([["Side", 0], ["AutoObjectives", false], ["LoopInterval", 600]] + _fields);
    [_l, [], true] call AIC_fnc_moduleCommander;
    private _c = [west] call AIC_fnc_getCommander;
    terminate (_c getOrDefault ["loopHandle", scriptNull]);
    private _s = +(_c getOrDefault ["settings", createHashMap]);
    [west] call AIC_fnc_removeCommander;
    deleteVehicle _l;
    _s
};

private _s = [[]] call _fnc_module;
private _d = [] call AIC_fnc_defaultSettings;
private _other = (keys _d) select { !(_x in ["autoObjectives", "loopInterval"]) && { (_s getOrDefault [_x, "?"]) isNotEqualTo (_d get _x) } };
[_id, count _s >= count _d && { _other isEqualTo [] } && { !(_s get "autoObjectives") }, format ["a module of an old mission, without the new fields: every setting as before (other: %1)", _other]] call AIC_T_check;

_s = [[["Preset", 1], ["Aggression", 0.7]]] call _fnc_module;
[_id, !(_s get "manageGarrisons") && { !(_s get "fortifyObjectives") } && { (_s get "aggression") == 0.7 }, "small battle: no garrisons, nothing built, the field that was changed counts"] call AIC_T_check;
_s = [[["Preset", 2]]] call _fnc_module;
[_id, (_s get "loopInterval") == 600 && { (_s get "replanMinInterval") == 20 }, "large battle: a think interval that was changed stays"] call AIC_T_check;
_s = [[["Preset", 3]]] call _fnc_module;
[_id, (_s get "defendOnly") isEqualTo true && { (_s get "manageGarrisons") isEqualTo true }, "defence only: arrives, garrisons stay"] call AIC_T_check;
[_id, (AIC_ns get "notes") isEqualTo [], "nothing wrong so far: nothing said"] call AIC_T_check;

_s = [[["Preset", 1], ["Aggression", 0.7], ["FurtherSettings", "manageGarrisons = true, Feints=off; aggression = .2" + toString [13, 10] + "'transportMinDistance' = 800"]]] call _fnc_module;
[_id, (_s get "manageGarrisons") isEqualTo true && { (_s get "aggression") == 0.2 } && { (_s get "transportMinDistance") == 800 }, "further settings win over the preset and the field"] call AIC_T_check;
[_id, (_s get "feints") isEqualTo false && { !("Feints" in _s) }, "other capitals, off instead of false"] call AIC_T_check;
AIC_ns set ["notes", []];
_s = [[["FurtherSettings", "feints; useArtilery = false"]]] call _fnc_module;
private _notes = AIC_ns get "notes";
[_id, (_s get "feints") isEqualTo true && { (_notes findIf { (_x find """feints""") >= 0 && { (_x find "name = value") >= 0 } }) >= 0 } && { (_notes findIf { (_x find "useArtillery") >= 0 }) >= 0 },
    format ["what cannot be read and a wrong name are told: %1", _notes]] call AIC_T_check;
AIC_ns set ["notes", []];
_s = [[["FurtherSettings", "aggression = 0,8, feints = false"]]] call _fnc_module;
_notes = AIC_ns get "notes";
[_id, (_s get "aggression") == 0.5 && { (_s get "feints") isEqualTo false } && { count _notes == 1 } && { ((_notes select 0) find "aggression = 0.8") >= 0 },
    format ["a decimal comma: not taken for 0, the right way is named (%1)", _notes]] call AIC_T_check;
AIC_ns set ["notes", _keptNotes];

// --- defence only
private _c = [west, [["defendOnly", true], ["jevEnabled", false], ["autoObjectives", false], ["useHeadlessClients", false]]] call AIC_T_cmd;
private _fnc_obj = {
    params ["_name", "_at"];
    private _o = [_c, _at call AIC_T_at, _name, 200, 1, "MARKER"] call AIC_fnc_addObjective;
    _o set ["owner", east];
    _o
};
private _theirs = ["PrTheirs", [2000, 0]] call _fnc_obj;
private _lost = ["PrLost", [-2000, 0]] call _fnc_obj;
_theirs set ["posture", "ATTACK"]; // (he would be strong enough for it)
_lost set ["lostTime", time];
_c set ["ownPower", 1000];
_c set ["knownEnemies", []];
private _stance = [_c] call AIC_fnc_determineStance;
[_id, _stance isEqualTo "DEFENSIVE", format ["far stronger, but told to defend: %1", _stance]] call AIC_T_check;
private _fnc_attacked = {
    private _t = ([_c, [_theirs, _lost], [], [], createHashMap, _c get "hq", "", true, "DEFENSIVE", 1000, 8] call AIC_fnc_buildTargets) select 0;
    (_t select { (_x get "task") isEqualTo "ATTACK" }) apply { _x get "name" }
};
private _names = call _fnc_attacked;
[_id, _names isEqualTo ["PrLost"], format ["only the place that was his is attacked: %1", _names]] call AIC_T_check;
[_c, "defendOnly", false] call AIC_fnc_setSetting;
_stance = [_c] call AIC_fnc_determineStance;
_names = call _fnc_attacked;
[_id, _stance isEqualTo "OFFENSIVE" && { _names isEqualTo ["PrTheirs"] }, format ["switched off while he runs: %1, and on the defensive he attacks where he is strong, as before: %2", _stance, _names]] call AIC_T_check;
[west] call AIC_fnc_removeCommander;
deleteGroup _logics;
