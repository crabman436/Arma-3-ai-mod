// the small battle when the scout of the main attack goes out (F36): the squads stay for the main attack, none is
// sent to another place of the operation meanwhile. Twice: "play_start", planned once (the cycle in which the
// scout goes out), and "play_scout", recorded a moment later with the scout on his way
call compile preprocessFileLineNumbers "situation.sqf";
private _id = "SITSCOUT";
private _fnc_check = {
    params ["_name"];
    private _sit = [_name] call AIC_T_sitBuild;
    if (count _sit == 0) exitWith { [_id, false, format ["setup: the situation %1 is built", _name]] call AIC_T_check };
    private _rows = [_sit] call AIC_T_sitPlan;
    diag_log text format ["AIC_TEST|%1|RESULT|%2|%3", _id, _name, [_rows] call AIC_T_sitText];
    private _watched = 0;
    {
        private _c = _x;
        private _op = _c getOrDefault ["operation", createHashMap];
        if (count _op == 0 || { (_op get "supports") isEqualTo [] }) then { continue };
        private _main = [_c, _op get "main"] call AIC_fnc_getObjective;
        // (a side whose scout is out for its main attack)
        if ((_main getOrDefault ["reconGroup", ""]) isEqualTo "") then { continue };
        _watched = _watched + 1;
        private _names = (_op get "supports") apply { ([_c, _x] call AIC_fnc_getObjective) get "name" };
        private _side = str (_c get "side");
        private _away = _rows select { (_x select 0) isEqualTo _side && { (_x select 2) isEqualTo "INF" } && { (_x select 3) in ["ATTACK", "RECON"] } && { (_x select 4) in _names } };
        [_id, _away isEqualTo [], format ["%1, %2: the scout is out for %3, no squad is sent to %4 (%5)", _name, _side, _main get "name", _names, _away apply { format ["%1 %2 %3", _x select 1, _x select 3, _x select 4] }]] call AIC_T_check;
    } forEach (_sit get "cmds");
    [_id, _watched > 0, format ["setup: %1: a side has a scout out for its main attack and other places to attack (%2 sides)", _name, _watched]] call AIC_T_check;
};
["play_start"] call _fnc_check;
call AIC_T_cleanup;
["play_scout"] call _fnc_check;
