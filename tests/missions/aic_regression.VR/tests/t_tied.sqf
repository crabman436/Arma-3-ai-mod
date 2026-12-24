// prisoners a player has tied up with ACE's cable ties are his: the general neither takes them off
// the map nor lets their own side free them (AIC_fnc_surrenderCycle, AIC_fnc_removeCommander). Played without
// ACE: _fnc_loose does by hand what ACE does when it cuts a man loose, "captive" goes with the ties
private _id = "TIED";
private _c = [east, [["surrender", true], ["autoObjectives", false], ["jevEnabled", false], ["useHeadlessClients", false]]] call AIC_T_cmd;
private _base = [_c, [2500, 600] call AIC_T_at, "TiBase", 200, 1, "MARKER"] call AIC_fnc_addObjective;
{ _base set _x; } forEach [["owner", east], ["isBase", true]];
private _fnc_tie = { { _x setVariable ["ace_captives_isHandcuffed", true, true] } forEach _this };
private _fnc_loose = { { _x setVariable ["ace_captives_isHandcuffed", false, true]; _x setCaptive false } forEach _this };
private _fnc_caught = { (_this findIf { !alive _x || { !captive _x } || { (weapons _x) isNotEqualTo [] } }) < 0 };
private _fnc_prisoners = {
    params ["_at", "_n"];
    private _g = [west, _at call AIC_T_at, _n] call AIC_T_squad;
    _g setVariable ["AIC_exclude", true, true];
    _g setVariable ["AIC_prisoners", true];
    { [_x, true] call AIC_fnc_manSurrender; } forEach (units _g);
    _c set ["prisoners", (_c getOrDefault ["prisoners", []]) + [createHashMapFromArray [
        ["group", _g], ["side", west], ["captor", east], ["pos", getPosATL leader _g], ["since", time], ["state", "WAIT"]]]];
    _g
};
// at the base, where prisoners are gone for good: one of three is tied
private _g = [[2500, 600], 3] call _fnc_prisoners;
private _his = (units _g) select 1;
[_his] call _fnc_tie;
[_c] call AIC_fnc_surrenderCycle;
sleep 1;
[_id, alive _his && { (units _g) isEqualTo [_his] } && { (_c get "prisonersTaken") == 2 }, format ["one of three is tied: he stays, the others are led away (%1 left)", count (units _g)]] call AIC_T_check;
[_id, ((_c get "prisoners") apply { _x get "state" }) isEqualTo ["WAIT"], "and he is still on the list"] call AIC_T_check;
[_his] call _fnc_loose;
[_c] call AIC_fnc_surrenderCycle;
sleep 1;
[_id, !alive _his && { (_c get "prisoners") isEqualTo [] } && { (_c get "prisonersTaken") == 3 }, "cut loose he is led away like the others"] call AIC_T_check;
// his own side is near: he is not made a soldier again with his hands tied
private _far = [[-2500, 600], 2] call _fnc_prisoners;
(units _far) call _fnc_tie;
private _friends = [west, [-2510, 610] call AIC_T_at, 2] call AIC_T_squad;
sleep 0.5;
[_c] call AIC_fnc_surrenderCycle;
[_id, ((units _far) findIf { !captive _x || { (weapons _x) isNotEqualTo [] } }) < 0 && { count (units _far) == 2 }, "tied men are not freed by friends who come by"] call AIC_T_check;
private _men = units _far;
_men call _fnc_loose;
[_c] call AIC_fnc_surrenderCycle;
sleep 1;
[_id, (_men findIf { captive _x || { (group _x) isNotEqualTo _friends } }) < 0, "cut loose they are freed by them"] call AIC_T_check;
// cut loose with nobody near: a prisoner like the others, not his own friend
private _alone = [[-2500, -1200], 2] call _fnc_prisoners;
private _both = units _alone;
_both call _fnc_tie;
[_c] call AIC_fnc_surrenderCycle;
_both call _fnc_loose;
[_c] call AIC_fnc_surrenderCycle;
sleep 1;
[_id, _both call _fnc_caught && { ((_c get "prisoners") findIf { (_x get "group") isEqualTo _alone }) >= 0 }, "cut loose with nobody near: captive again, without a weapon, on the list"] call AIC_T_check;
// two squads side by side, the later one is cut loose: no friends who free the first
private _beside = [[-2500, -400], 2] call _fnc_prisoners;
private _beside2 = [[-2490, -400], 2] call _fnc_prisoners;
(units _beside2) call _fnc_tie;
[_c] call AIC_fnc_surrenderCycle;
(units _beside2) call _fnc_loose;
[_c] call AIC_fnc_surrenderCycle;
sleep 1;
private _four = units _beside + units _beside2;
[_id, count _four == 4 && { _four call _fnc_caught }, "a squad of prisoners cut loose beside another one frees nobody"] call AIC_T_check;
{ deleteVehicle _x } forEach _four;
{ deleteGroup _x } forEach [_beside, _beside2];
// one of two is tied, and a squad nobody commands comes by: the other one is free in a group of his own
private _own = [west, [["autoObjectives", false], ["jevEnabled", false], ["useHeadlessClients", false]]] call AIC_T_cmd;
[_both select 0] call _fnc_tie;
private _players = [west, [-2510, -1190] call AIC_T_at, 2] call AIC_T_squad;
_players setVariable ["AIC_exclude", true, true];
sleep 0.5;
[_c] call AIC_fnc_surrenderCycle;
sleep 1;
private _new = group (_both select 1);
[_id, !captive (_both select 1) && { !(_new in [_alone, _players]) } && { !(_new getVariable ["AIC_exclude", false]) } && { [_both select 0] call _fnc_caught } && { (group (_both select 0)) isEqualTo _alone },
    "one of two is tied: the other one is freed into a group of his own"] call AIC_T_check;
[_c] call AIC_fnc_surrenderCycle;
sleep 1;
[_id, !captive (_both select 1), "and stays free"] call AIC_T_check;
// the last commander goes: who is tied gets no rifle
private _last = [[-2500, -2000], 2] call _fnc_prisoners;
private _two = units _last;
[_two select 0] call _fnc_tie;
[west] call AIC_fnc_removeCommander;
[east] call AIC_fnc_removeCommander;
sleep 1;
[_id, [_two select 0] call _fnc_caught && { !captive (_two select 1) } && { (weapons (_two select 1)) isNotEqualTo [] } && { (group (_two select 1)) isNotEqualTo _last }, "nobody commands any more: the tied one stays a prisoner, the other one is free"] call AIC_T_check;
{ deleteVehicle _x } forEach (_men + _both + _two + units _friends + units _players);
{ deleteGroup _x; } forEach [_g, _far, _friends, _alone, _players, _last, _new];
