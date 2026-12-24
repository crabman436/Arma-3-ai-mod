/*
 * Name: AIC_fnc_takePost
 * Description:
 *   Sends a man of a garrison to a position in a building and claims it
 *   (AIC_fnc_claimPos). AIC_fnc_postWatch and AIC_fnc_monitorGarrison see
 *   him there.
 *
 * Parameters:
 *   0: OBJECT - the man
 *   1: OBJECT - building
 *   2: ARRAY  - one of its positions
 *   3: STRING - (optional) his stance there, default "UP"
 *   4: NUMBER - (optional) the bearing he watches from there (AIC_fnc_bestPost),
 *               -1 for none of his own, default -1
 *
 * Returns:
 *   Nothing
 *
 * Example:
 *   [_man, _house, _position] call AIC_fnc_takePost;
 */

params [["_man", objNull, [objNull]], ["_building", objNull, [objNull]], ["_pos", [], [[]]], ["_stance", "UP", [""]], ["_watch", -1, [0]]];

[_man, "doMove", _pos] call AIC_fnc_do;
{_man setVariable _x} forEach [
    ["AIC_garrisonPos", _pos], ["AIC_buildingPos", _pos], ["AIC_building", _building], ["AIC_garrisonStance", _stance],
    ["AIC_garrisonWatch", [nil, _watch] select (_watch >= 0)], ["AIC_garrisonSpot", nil], ["AIC_garrisonHalt", nil], ["AIC_garrisonRetry", nil], ["AIC_garrisonStill", nil]
];
[_building, _man, _pos] call AIC_fnc_claimPos;
