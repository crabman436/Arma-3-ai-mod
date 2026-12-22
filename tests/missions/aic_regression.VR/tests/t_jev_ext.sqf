// the aic_jev extension itself (extension/aic_jev/dist, put next to mod.cpp by
// the runner): it loads, answers and refuses bad requests at once. Nothing is
// ever sent: every request here is refused before the network
#include "\z\aic\addons\main\script_component.hpp"

private _id = "JEVEXT";
private _version = AIC_JEV_EXT callExtension "version";
[_id, _version isNotEqualTo "", format ["the extension loads (version '%1')", _version]] call AIC_T_check;
if (_version isEqualTo "") exitWith {};

private _fnc_call = {
    params ["_fn", "_args"];
    private _r = AIC_JEV_EXT callExtension [_fn, _args];
    [_r param [0, ""], (_r param [1, -1]) == 0 && { (_r param [2, -1]) == 0 }]
};
(["status", []] call _fnc_call) params ["_status", "_ok"];
[_id, _ok && { _status in ["ok", "nokey"] }, format ["status answers (%1)", _status]] call AIC_T_check;

{
    _x params ["_what", "_body"];
    (["ask", ["1", "jev", _body]] call _fnc_call) params ["_reply", "_okA"];
    [_id, _okA && { _reply isEqualTo "error:badjson" }, format ["ask refuses %1 (%2)", _what, _reply]] call AIC_T_check;
} forEach [["broken JSON", "{bad}"], ["a JSON array", "[1]"], ["an empty body", ""], ["text after the object", "{} x"]];

// 200 KB is the limit; the check of a body near it must not hold up the game
private _k = "0123456789abcdef";
while { count _k < 1024 } do { _k = _k + _k; };
private _parts = [];
_parts resize [199, _k];
private _near = "{""a"":""" + (_parts joinString "") + """}";
_parts append [_k, _k];
private _over = "{""a"":""" + (_parts joinString "") + """}";
(["ask", ["2", "jev", _over]] call _fnc_call) params ["_big"];
[_id, _big isEqualTo "error:toolarge", format ["ask refuses a body of %1 bytes (%2)", count _over, _big]] call AIC_T_check;

if (_status isEqualTo "nokey") then {
    private _ms = 0;
    private _reply = "";
    isNil {
        private _t = diag_tickTime;
        _reply = (["ask", ["3", "jev", _near]] call _fnc_call) select 0;
        _ms = (diag_tickTime - _t) * 1000;
    };
    [_id, _reply isEqualTo "error:nokey", format ["a sound request without a key is refused (%1)", _reply]] call AIC_T_check;
    [_id, _ms < 20, format ["checking %1 bytes holds up the game for %2 ms", count _near, _ms toFixed 1]] call AIC_T_check;
    // a key given at runtime, taken back in the same frame (nothing can ask in between)
    private _with = "";
    private _without = "";
    isNil {
        ["setKey", ["test"]] call _fnc_call;
        _with = (["status", []] call _fnc_call) select 0;
        ["setKey", [""]] call _fnc_call;
        _without = (["status", []] call _fnc_call) select 0;
    };
    [_id, _with isEqualTo "ok" && { _without isEqualTo "nokey" }, format ["setKey sets the key and takes it back (%1, %2)", _with, _without]] call AIC_T_check;
} else {
    [_id, "an API key is set on this PC: the checks without one are left out"] call AIC_T_skip;
};
