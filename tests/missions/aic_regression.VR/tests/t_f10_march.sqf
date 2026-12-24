// F10: a group released while marching gets automatic combat and free driving back; the march leaves the pace of a
// column alone
#include "\z\aic\addons\main\script_component.hpp"
private _id = "F10";
private _c = [east] call AIC_T_cmd;
private _g = [east, [-600, -300] call AIC_T_at, 4] call AIC_T_squad;
private _vc = ["O_MRAP_02_F", [-600, -500] call AIC_T_at] call AIC_T_veh;
private _vg = _vc select 1;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_id, (hashValue _g) in (_c get "groupData"), "setup: squad registered"] call AIC_T_check;
[_g, true] call AIC_fnc_setMarch;
[_vg, true] call AIC_fnc_setMarch;
[_id, !((leader _g) checkAIFeature "AUTOCOMBAT"), "setup: marching squad has AUTOCOMBAT off"] call AIC_T_check;

_g setVariable ["AIC_exclude", true];
_vg setVariable ["AIC_exclude", true];
[_c] call AIC_fnc_registerGroups;
[_id, !((hashValue _g) in (_c get "groupData")), "excluded squad released"] call AIC_T_check;
[_id, !(_g getVariable ["AIC_marching", false]), "released squad no longer marching"] call AIC_T_check;
[_id, ({ !(_x checkAIFeature "AUTOCOMBAT") } count units _g) == 0, "released squad has AUTOCOMBAT back"] call AIC_T_check;
[_id, !(_vg getVariable ["AIC_marching", false]) && { (leader _vg) checkAIFeature "AUTOCOMBAT" }, "released vehicle crew off the march"] call AIC_T_check;

[_id, (_vg getVariable ["AIC_marchVehicles", []]) isEqualTo [], "its car is no longer held to the march"] call AIC_T_check;

// --- the pace of a column or of the squad it follows (there is no getter for limitSpeed: what is sent is noted) ---
(["O_MRAP_02_F", [-600, -520] call AIC_T_at] call AIC_T_veh) params ["", "_vg2"];
(units _vg2) joinSilent _vg;
sleep 1;
private _lead = vehicle leader _vg;
private _cmds = AIC_ns get "cmds";
private _was = _cmds get "limitSpeed";
AIC_T_limits = [];
_cmds set ["limitSpeed", { AIC_T_limits pushBack _this }];
private _fnc_march = {
    AIC_T_limits = [];
    { [_vg, _x] call AIC_fnc_setMarch } forEach [true, false];
    (AIC_T_limits select { (_x select 0) isEqualTo _lead }) apply { _x select 1 }
};
private _alone = call _fnc_march;
_lead setVariable ["AIC_columnSpeed", 30];
private _column = call _fnc_march;
_lead setVariable ["AIC_columnSpeed", nil];
_lead setVariable ["AIC_followSpeed", 12];
private _follow = call _fnc_march;
_lead setVariable ["AIC_followSpeed", nil];
_cmds set ["limitSpeed", _was];
AIC_T_limits = nil;
[_id, count _alone == 2 && { (_alone select 0) == AIC_CONVOY_SPEED } && { (_alone select 1) > AIC_CONVOY_SPEED }, format ["two cars by themselves: a limit on the march, none after it (%1)", _alone]] call AIC_T_check;
[_id, _column isNotEqualTo [] && { (_column findIf { _x != 30 }) < 0 } && { _follow isNotEqualTo [] } && { (_follow findIf { _x != 12 }) < 0 },
    format ["in a column (30 km/h) or behind a squad (12) the march neither raises nor lifts that (%1, %2)", _column, _follow]] call AIC_T_check;
