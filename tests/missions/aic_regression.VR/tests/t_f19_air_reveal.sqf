// F19: an aircraft sent from beyond the view distance is shown its target
// again on the way in (the engine forgets it out there): only what somebody
// saw, only while the sighting is fresh, only during the sortie
private _id = "F19";
private _spot = [0, 1000] call AIC_T_at;
private _c = [west, [["useAir", true], ["jevEnabled", false]]] call AIC_T_cmd;
private _eg = [east, _spot, 4] call AIC_T_squad;
{ _x disableAI "ALL"; _x allowDamage false; } forEach units _eg;
private _seenMan = leader _eg;
private _heli = createVehicle ["B_Heli_Attack_01_dynamicLoadout_F", _spot getPos [viewDistance + 1500, 180], [], 0, "FLY"];
private _hg = createVehicleCrew _heli;
_heli allowDamage false;
_hg setCombatMode "BLUE";
// (what the crew knows comes from the mod here, not from its own eyes)
{ private _u = _x; { _u disableAI _x; } forEach ["TARGET", "AUTOTARGET", "CHECKVISIBLE"]; } forEach units _hg;
sleep 1;
[_c] call AIC_fnc_registerGroups;
private _rec = (_c get "groupData") getOrDefault [hashValue _hg, createHashMap];
private _contact = createHashMapFromArray [
    ["pos", getPosATL _seenMan], ["group", _eg], ["type", "INF"], ["power", 1], ["lastSeen", time], ["known", [_seenMan]]
];
_c set ["knownEnemies", [_contact]];

private _fnc_place = {
    params ["_veh", "_range"];
    private _p = _spot getPos [_range, 180];
    _veh setVelocity [0, 0, 0];
    _veh setPosATL [_p select 0, _p select 1, 200];
};
private _fnc_known = {
    params ["_grp", "_obj", "_wait"];
    private _t = time;
    waitUntil { sleep 0.1; (_grp knowsAbout _obj) > 1.5 || { time - _t > _wait } };
    (_grp knowsAbout _obj) > 1.5
};
private _farAway = viewDistance + 1500;
private _near = viewDistance * 0.6;

private _sent = [_c, _hg, _spot, "CAS"] call AIC_fnc_tasksAir;
sleep 2;
[_id, _sent && { (_hg knowsAbout _seenMan) < 0.1 }, format ["setup: %1 m away (view distance %2) the crew forgets its target (%3)", round (_heli distance _seenMan), viewDistance, _hg knowsAbout _seenMan]] call AIC_T_check;
[_heli, _near] call _fnc_place;
private _shown = [_hg, _seenMan, 4] call _fnc_known;
private _others = selectMax ((units _eg - [_seenMan]) apply { _hg knowsAbout _x });
[_id, _shown && { _others < 0.1 }, format ["%1 m away it is shown him again (%2), the men nobody saw not (%3)", round (_heli distance _seenMan), _hg knowsAbout _seenMan, _others]] call AIC_T_check;

[_heli, _farAway] call _fnc_place;
sleep 1.5;
_contact set ["lastSeen", time - 130];
[_heli, _near] call _fnc_place;
private _old = [_hg, _seenMan, 3] call _fnc_known;
[_id, !_old, format ["a sighting older than 2 minutes is not shown (%1)", _hg knowsAbout _seenMan]] call AIC_T_check;
_contact set ["lastSeen", time];
private _renewed = [_hg, _seenMan, 4] call _fnc_known;
[_id, _renewed, format ["seen again by others he is (%1)", _hg knowsAbout _seenMan]] call AIC_T_check;

[_heli, _farAway] call _fnc_place;
sleep 1.5;
_rec set ["task", "IDLE"];
_contact set ["lastSeen", time];
[_heli, _near] call _fnc_place;
private _after = [_hg, _seenMan, 3] call _fnc_known;
[_id, !_after, format ["with the sortie over nothing is shown any more (%1)", _hg knowsAbout _seenMan]] call AIC_T_check;
