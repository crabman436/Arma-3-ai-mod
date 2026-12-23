// prisoners a player has tied up with ACE's cable ties are his: the general neither takes them off
// the map nor lets their own side free them (AIC_fnc_surrenderCycle). Played without ACE: only the
// variable is set by hand that ACE sets on such a man
private _id = "TIED";
private _c = [east, [["surrender", true], ["autoObjectives", false], ["jevEnabled", false], ["useHeadlessClients", false]]] call AIC_T_cmd;
private _base = [_c, [2500, 600] call AIC_T_at, "TiBase", 200, 1, "MARKER"] call AIC_fnc_addObjective;
{ _base set _x; } forEach [["owner", east], ["isBase", true]];
private _fnc_prisoners = {
    params ["_at", "_n"];
    private _g = [west, _at call AIC_T_at, _n] call AIC_T_squad;
    _g setVariable ["AIC_exclude", true, true];
    { [_x, true] call AIC_fnc_manSurrender; } forEach (units _g);
    _c set ["prisoners", (_c getOrDefault ["prisoners", []]) + [createHashMapFromArray [
        ["group", _g], ["side", west], ["captor", east], ["pos", getPosATL leader _g], ["since", time], ["state", "WAIT"]]]];
    _g
};
// at the base, where prisoners are gone for good: one of three is tied
private _g = [[2500, 600], 3] call _fnc_prisoners;
private _his = (units _g) select 1;
_his setVariable ["ace_captives_isHandcuffed", true, true];
[_c] call AIC_fnc_surrenderCycle;
sleep 1;
[_id, alive _his && { (units _g) isEqualTo [_his] } && { (_c get "prisonersTaken") == 2 }, format ["one of three is tied: he stays, the others are led away (%1 left)", count (units _g)]] call AIC_T_check;
[_id, ((_c get "prisoners") apply { _x get "state" }) isEqualTo ["WAIT"], "and he is still on the list"] call AIC_T_check;
_his setVariable ["ace_captives_isHandcuffed", nil, true];
[_c] call AIC_fnc_surrenderCycle;
sleep 1;
[_id, !alive _his && { (_c get "prisoners") isEqualTo [] } && { (_c get "prisonersTaken") == 3 }, "cut loose he is led away like the others"] call AIC_T_check;
// his own side is near: he is not made a soldier again with his hands tied
private _far = [[-2500, 600], 2] call _fnc_prisoners;
{ _x setVariable ["ace_captives_isHandcuffed", true, true]; } forEach (units _far);
private _friends = [west, [-2510, 610] call AIC_T_at, 2] call AIC_T_squad;
sleep 0.5;
[_c] call AIC_fnc_surrenderCycle;
[_id, ((units _far) findIf { !captive _x || { (weapons _x) isNotEqualTo [] } }) < 0 && { count (units _far) == 2 }, "tied men are not freed by friends who come by"] call AIC_T_check;
private _men = units _far;
{ _x setVariable ["ace_captives_isHandcuffed", nil, true]; } forEach _men;
[_c] call AIC_fnc_surrenderCycle;
sleep 1;
[_id, (_men findIf { captive _x || { (group _x) isNotEqualTo _friends } }) < 0, "cut loose they are freed by them"] call AIC_T_check;
{ { deleteVehicle _x; } forEach (units _x); deleteGroup _x; } forEach [_g, _far, _friends];
[east] call AIC_fnc_removeCommander;
