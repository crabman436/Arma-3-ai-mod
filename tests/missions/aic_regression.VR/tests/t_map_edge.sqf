// a place at the edge of the map: nothing is looked for outside of it (AIC_fnc_offMap)
private _id = "MAPEDGE";
[_id, ([[-1, 500, 0]] call AIC_fnc_offMap) && { [[500, worldSize + 1]] call AIC_fnc_offMap } && { !([[0, 0, 0]] call AIC_fnc_offMap) } && { !([[worldSize / 2, worldSize / 2, 0]] call AIC_fnc_offMap) }, "inside and outside"] call AIC_T_check;

// (the VR map is flat and empty: every spot is as good as the next)
private _out = 0;
private _none = 0;
for "_i" from 1 to 10 do {
    private _p = [[20, 500 * _i, 0], 200, "1 + meadow"] call AIC_fnc_bestPlace;
    if (_p isEqualTo []) then { _none = _none + 1; } else {
        if ([_p] call AIC_fnc_offMap) then { _out = _out + 1; };
    };
};
[_id, _out == 0 && { _none == 0 }, format ["ten searches at the edge: %1 found a spot outside, %2 found none", _out, _none]] call AIC_T_check;

private _c = [west] call AIC_T_cmd;
private _g = [west, [60, 3000, 0], 4] call AIC_T_squad;
sleep 0.5;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _off = 0;
private _n = 0;
for "_i" from 1 to 5 do {
    [_c, _g, "PATROL", [40, 3000, 0], "", true] call AIC_fnc_issueOrder;
    { _n = _n + 1; if ([waypointPosition _x] call AIC_fnc_offMap) then { _off = _off + 1; }; } forEach ((waypoints _g) select { (_x select 1) > 0 });
};
[_id, _n > 0 && { _off == 0 }, format ["patrols at the edge: %1 of %2 points outside", _off, _n]] call AIC_T_check;

// beaten, with the enemy inland: the spot a kilometre behind it would lie outside, and so would those
// half to the side
{ _x setPosATL [300 + 3 * _forEachIndex, 3000, 0]; } forEach (units _g);
private _spot = ([_c, _g, [1300, 3000, 0]] call AIC_fnc_rallySpot) param [0, []];
[_id, count _spot >= 2 && { !([_spot] call AIC_fnc_offMap) } && { (_spot distance2D (leader _g)) > 500 }, format ["beaten at the edge it gathers on the map: %1", _spot]] call AIC_T_check;

// (the squad is nearer than an assembly area, so that one is looked for towards the headquarters: put
// outside here, so that the first three of the five directions are)
private _obj = [_c, [150, 5000, 0], "EdgeTown", 150, 2, "MARKER"] call AIC_fnc_addObjective;
_obj set ["owner", east];
{ _x setPosATL [150 + 3 * _forEachIndex, 5500, 0]; } forEach (units _g);
private _hq = _c get "hq";
_c set ["hq", [-500, 5000, 0]];
private _a = [_c, _g, _obj get "pos", _obj get "id"] call AIC_fnc_assaultFor;
private _stage = _a getOrDefault ["stage", []];
_c set ["hq", _hq];
[_id, _stage isNotEqualTo [] && { !([_stage] call AIC_fnc_offMap) }, format ["the assembly area for a place at the edge: %1", _stage]] call AIC_T_check;

{ deleteVehicle _x; } forEach (units _g);
[west] call AIC_fnc_removeCommander;
