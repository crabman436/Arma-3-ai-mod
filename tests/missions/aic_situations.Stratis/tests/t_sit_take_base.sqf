// situation "play_won" (tests/situations): the small battle after the first fight, one side clearly stronger (F38,
// OPEN): the stronger side should go for the other one's place. EXPECTED RED until F38 is repaired, and reported as
// SKIP so that nobody takes it for a new fault. When F38 is repaired: set _armed to true (then red is a FAIL)
call compile preprocessFileLineNumbers "situation.sqf";
private _id = "SITWON";
private _armed = false;
private _sit = ["play_won"] call AIC_T_sitBuild;
if (count _sit == 0) exitWith { [_id, false, "setup: the situation play_won is built"] call AIC_T_check };
private _men = (_sit get "cmds") apply { private _s = _x get "side"; { alive _x && { side group _x isEqualTo _s } } count allUnits };
private _i = parseNumber ((_men select 1) > (_men select 0));
private _winner = (_sit get "cmds") select _i;
private _loser = ((_sit get "cmds") select (1 - _i)) get "side";
[_id, (_men select _i) >= 1.5 * (_men select (1 - _i)), format ["setup: %1 is clearly stronger (%2 men against %3)", _winner get "side", _men select _i, _men select (1 - _i)]] call AIC_T_check;
// (three cycles: the first one scores the places and renews the operation)
private _rows = [_sit, 3] call AIC_T_sitPlan;
diag_log text format ["AIC_TEST|%1|RESULT|%2", _id, [_rows] call AIC_T_sitText];
// the other side's places that are worth the name (not the hamlets)
private _theirs = (_winner get "objectives") select { (_x get "owner") isEqualTo _loser && { (_x get "priority") >= 2 } };
[_id, _theirs isNotEqualTo [], format ["setup: the winner knows of a place the other side holds (%1)", _theirs apply { _x get "name" }]] call AIC_T_check;
private _names = _theirs apply { _x get "name" };
private _side = str (_winner get "side");
private _go = _rows select { (_x select 0) isEqualTo _side && { (_x select 3) in ["ATTACK", "RECON"] } && { (_x select 4) in _names } };
private _text = format ["%1 goes for %2 (%3)", _side, _names, _go apply { format ["%1 %2 %3", _x select 1, _x select 3, _x select 4] }];
if (_go isNotEqualTo []) exitWith { [_id, true, _text + ([", F38 seems repaired: set _armed", ""] select _armed)] call AIC_T_check };
if (_armed) exitWith { [_id, false, _text] call AIC_T_check };
[_id, "expected red, F38 is open: " + _text] call AIC_T_skip;
