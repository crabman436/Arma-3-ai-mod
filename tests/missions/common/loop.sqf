/*
    The server's side of the server that stays on (tests/server.py, which copies this file into each of
    its missions). Three uses:

        ["early"] call compile preprocessFileLineNumbers "loop.sqf";   as a preInit function of the mission
        ["serve", folder, password] execVM "loop.sqf";                  from initServer.sqf
        ["x"] call ...                                                  never anything else

    An order is a file <folder>\q\<day>_<hour>_<minute>_<second>_<quarter>.sqf of the UTC clock holding
        [id, mission, fresh, [soak, groups, rounds], [[function, file], ...], harness file, [test files],
         [[name, file], ...] of tests/situations]
    A file name is asked for once: the engine remembers a name it did not find. With fresh the order is
    put into uiNamespace and the mission is loaded again; the preInit function then puts the changed
    functions in place before modules and scripts of the mission see them.

    Lines in the log: AICL|UP, AICL|TAKE|id, AICL|APPLIED|count|s, AICL|RUN|id, AICL|ENDED|id. What could
    not be done is an AIC_TEST|LOOP|FAIL line, so that the run is not OK.
*/

params ["_mode", ["_dir", ""], ["_password", ""]];

AIC_L_apply = {
    params ["_order"];
    _order params ["", "", "", "_vars", "_overlay"];
    _vars params ["_soak", "_groups", "_rounds"];
    AIC_T_SOAK = _soak;
    AIC_T_GROUPS = _groups;
    AIC_T_ROUNDS = _rounds;
    AIC_T_HC = 0;
    AIC_T_ONLY = "";
    private _t = diag_tickTime;
    {
        _x params ["_name", "_file"];
        private _source = preprocessFileLineNumbers _file;
        private _done = false;
        if (_source isNotEqualTo "") then {
            private _code = compile _source;
            if (!isNil "_code") then {
                missionNamespace setVariable [_name, _code];
                // (a final function keeps its old code without a word)
                _done = (missionNamespace getVariable [_name, {}]) isEqualTo _code;
            };
        };
        if (!_done) then { diag_log text format ["AIC_TEST|LOOP|FAIL|%1 could not be put in place from %2", _name, _file] };
    } forEach _overlay;
    // (what preInit built with the functions of the PBO: defaults, the command table)
    if (_overlay isNotEqualTo [] && { !isNil "AIC_fnc_preInit" }) then { call AIC_fnc_preInit };
    diag_log text format ["AICL|APPLIED|%1|%2", count _overlay, (diag_tickTime - _t) toFixed 3];
};

if (_mode isEqualTo "early") exitWith {
    private _next = uiNamespace getVariable ["AIC_L_next", []];
    if (_next isNotEqualTo []) then { [_next] call AIC_L_apply };
};

AIC_L_run = {
    params ["_order"];
    _order params ["_id", "", "", "", "", "_harness", "_tests", "_files"];
    // where a situation lies on this server, for situation.sqf (it makes the names at run time)
    AIC_T_files = createHashMapFromArray _files;
    diag_log text format ["AICL|RUN|%1", _id];
    call compile preprocessFileLineNumbers _harness;
    private _h = [_tests] call AIC_T_run;
    waitUntil { uiSleep 0.1; scriptDone _h };
    // (without the harness's DONE line before it the run counts as cut short)
    diag_log text format ["AICL|ENDED|%1", _id];
};

diag_log text format ["AICL|UP|%1|%2", worldName, isFilePatchingEnabled];

private _next = uiNamespace getVariable ["AIC_L_next", []];
if (_next isNotEqualTo []) then {
    uiNamespace setVariable ["AIC_L_next", []];
    [_next] call AIC_L_run;
};

while { true } do {
    uiSleep 0.2;
    systemTimeUTC params ["", "", "_day", "_hour", "_minute", "_second", "_ms"];
    private _file = format ["%1\q\%2_%3_%4_%5_%6.sqf", _dir, _day, _hour, _minute, _second, floor (_ms / 250)];
    // (the same quarter a second time is the same answer: a name is remembered once asked)
    if !(fileExists _file) then { continue };
    private _order = parseSimpleArray loadFile _file;
    if (_order isEqualTo []) then { continue };
    _order params ["_id", "_mission", "_fresh"];
    if (_id <= (uiNamespace getVariable ["AIC_L_last", 0])) then { continue };
    uiNamespace setVariable ["AIC_L_last", _id];
    diag_log text format ["AICL|TAKE|%1", _id];
    if (_fresh) then {
        uiNamespace setVariable ["AIC_L_next", _order];
        _password serverCommand format ["#mission %1", _mission];
        // (the mission ends here; if not, the outside gives up after a while)
        uiSleep 60;
        uiNamespace setVariable ["AIC_L_next", []];
        diag_log text format ["AIC_TEST|LOOP|FAIL|the server did not load %1", _mission];
    } else {
        // (in one frame, as in preInit: in turns with the other scripts the whole mod takes 13 s, not 1)
        isNil { [_order] call AIC_L_apply };
        [_order] call AIC_L_run;
    };
};
