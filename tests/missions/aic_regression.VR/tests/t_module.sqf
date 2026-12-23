// the Eden modules, the way a mission maker starts the mod (AIC_fnc_moduleCommander,
// AIC_fnc_moduleObjective, AIC_fnc_moduleAttr): every attribute reaches its setting, the defaults in
// Eden are those of the mod, a synchronised objective is the commander's, switching off takes him away
private _id = "MODULE";
private _attrs = "true" configClasses (configFile >> "CfgVehicles" >> "AIC_ModuleCommander" >> "Attributes");
// [attribute, setting, default as text], those with a setting of their own
private _known = [] call AIC_fnc_defaultSettings;
private _rows = [];
{
    private _name = configName _x;
    private _key = if (_name isEqualTo "UseJev") then { "jevEnabled" } else { (toLowerANSI (_name select [0, 1])) + (_name select [1, 99]) };
    if (isText (_x >> "defaultValue") && { _key in _known }) then { _rows pushBack [_name, _key, getText (_x >> "defaultValue")] };
} forEach _attrs;
[_id, count _rows >= 27, format ["%1 attributes of the module have a setting", count _rows]] call AIC_T_check;
private _other = _rows select {
    _x params ["", "_key", "_text"];
    private _v = _known get _key;
    if (_v isEqualType 0) then { abs ((parseNumber _text) - _v) > 0.0001 } else { (str _v) isNotEqualTo _text }
};
[_id, _other isEqualTo [], format ["their defaults in Eden are those of the mod (not: %1)", _other]] call AIC_T_check;

private _logicG = createGroup sideLogic;
private _fnc_logic = {
    params ["_cls", "_at", "_vars"];
    private _l = _logicG createUnit [_cls, _at, [], 0, "CAN_COLLIDE"];
    // (this test calls the module's function itself)
    _l setVariable ["BIS_fnc_initModules_disableAutoActivation", true];
    { _l setVariable _x } forEach _vars;
    _l
};
private _fnc_stop = {
    params ["_c"];
    private _h = _c getOrDefault ["loopHandle", scriptNull];
    if (!scriptDone _h) then { terminate _h };
};
[west, [0, 0] call AIC_T_at, 4] call AIC_T_squad;
// (Eden stores what stands in a text field as text)
private _place = ["AIC_ModuleObjective", [900, 0] call AIC_T_at, [["Name", "Mill"], ["Radius", "250"], ["Priority", "4"], ["Garrison", "2"], ["IsBase", false]]] call _fnc_logic;
// every checkbox the other way round
private _boxes = _rows select { (_x select 2) in ["true", "false"] };
private _general = ["AIC_ModuleCommander", [0, 0] call AIC_T_at,
    [["Side", 0], ["Aggression", "0.8"], ["LoopInterval", "2"], ["JevWeight", 7]] + (_boxes apply { [_x select 0, (_x select 2) isEqualTo "false"] })] call _fnc_logic;
_general synchronizeObjectsAdd [_place];
[_general, [], true] call AIC_fnc_moduleCommander;
private _c = [west] call AIC_fnc_getCommander;
[_c] call _fnc_stop;
[_id, count _c > 0 && { (_c getOrDefault ["side", sideUnknown]) isEqualTo west }, "the module makes a commander of its side"] call AIC_T_check;
if (count _c == 0) exitWith {};
private _wrong = (_boxes select { ([_c, _x select 1] call AIC_fnc_getSetting) isNotEqualTo ((_x select 2) isEqualTo "false") }) apply { _x select 0 };
[_id, count _boxes >= 24 && { _wrong isEqualTo [] }, format ["each of the %1 boxes reaches its setting (not: %2)", count _boxes, _wrong]] call AIC_T_check;
private _numbers = ["aggression", "loopInterval", "jevWeight"] apply { [_c, _x] call AIC_fnc_getSetting };
[_id, abs ((_numbers select 0) - 0.8) < 0.001 && { (_numbers select 1) == 5 } && { (_numbers select 2) == 1 }, format ["numbers typed as text are read, those out of range are cut off (%1)", _numbers]] call AIC_T_check;
private _o = ((_c get "objectives") select { ((_x get "pos") distance2D _place) < 5 }) param [0, createHashMap];
[_id, (["name", "radius", "priority", "garrison"] apply { _o getOrDefault [_x, "?"] }) isEqualTo ["Mill", 250, 4, 2] && { !(_o getOrDefault ["isBase", false]) },
    format ["the synchronised objective is his, with what stands in it (%1)", ["name", "radius", "priority", "garrison"] apply { _o getOrDefault [_x, "?"] }]] call AIC_T_check;
[_id, { ((_x get "pos") distance2D _place) < 5 } count (_c get "objectives") == 1, "and is there once"] call AIC_T_check;

// --- a nameless base without a radius, added while he runs
private _depot = ["AIC_ModuleObjective", [-1500, 0] call AIC_T_at, [["Name", ""], ["Radius", 0], ["Priority", 3], ["IsBase", 1]]] call _fnc_logic;
[_depot, [], true] call AIC_fnc_moduleObjective;
_o = ((_c get "objectives") select { ((_x get "pos") distance2D _depot) < 5 }) param [0, createHashMap];
private _usual = [_c, "objectiveRadius"] call AIC_fnc_getSetting;
[_id, (_o getOrDefault ["isBase", false]) isEqualTo true && { (_o getOrDefault ["name", ""]) isNotEqualTo "" } && { (_o getOrDefault ["radius", 0]) == _usual },
    format ["one added later: a base with a name of its own and the usual radius (%1, %2 m of %3)", _o getOrDefault ["name", ""], _o getOrDefault ["radius", 0], _usual]] call AIC_T_check;

// --- the trigger of the module goes off
[_general, [], false] call AIC_fnc_moduleCommander;
[_id, count ([west] call AIC_fnc_getCommander) == 0, "switched off by its trigger the commander is gone"] call AIC_T_check;
{ deleteVehicle _x } forEach [_general, _place, _depot];
deleteGroup _logicG;
