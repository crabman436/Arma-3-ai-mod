// squads that are beaten in the same fight fall back together: two of three
// squads side by side break. Both go to the same spot (AIC_fnc_rallySpot), the
// third one fires at the enemy while they leave (AIC_fnc_coverRetreat), and at
// the spot what is left of them, 3 and 4 men of 8, becomes one squad
// (AIC_fnc_joinRemnants) that goes home in one lift. With the setting off nobody
// covers them and they stay two squads.
private _id = "FALLBACK";
private _basePos = [-3000, 0] call AIC_T_at;
private _m = createMarker ["aic_base_west", _basePos];
_m setMarkerShape "ELLIPSE";
_m setMarkerSize [200, 200];
_m setMarkerText "Depot";
private _c = [west, [["fallBackTogether", true], ["cacheDistance", 0]]] call AIC_T_cmd;
private _set = _c get "settings";
private _gd = _c get "groupData";
private _front = [0, 0] call AIC_T_at;
private _enemy = _front getPos [300, 90];
private _g1 = [west, _front, 8] call AIC_T_squad;
private _g2 = [west, _front getPos [90, 180], 8] call AIC_T_squad;
private _g3 = [west, _front getPos [90, 0], 8] call AIC_T_squad;
// (too far away to help)
private _g4 = [west, _front getPos [700, 0], 8] call AIC_T_squad;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _r1 = _gd get hashValue _g1;
private _r2 = _gd get hashValue _g2;
private _r3 = _gd get hashValue _g3;
AIC_T_fallShots = 0;
{ _x addEventHandler ["FiredMan", { AIC_T_fallShots = AIC_T_fallShots + 1; }]; } forEach (units _g3);

// --- two of them are shot to pieces by the enemy 300 m to the east
private _contact = createHashMapFromArray [["pos", _enemy], ["power", 16], ["count", 12], ["type", "INF"], ["lastSeen", time], ["known", []], ["airborne", false]];
_c set ["knownEnemies", [_contact]];
_c set ["threats", [createHashMapFromArray [["pos", _enemy], ["power", 16], ["count", 12], ["contacts", []]]]];
{ if (_forEachIndex > 2) then { _x setDamage 1; }; } forEach (units _g1);
{ if (_forEachIndex > 3) then { _x setDamage 1; }; } forEach (units _g2);
sleep 2;
{ _x allowDamage false; } forEach (((units _g1) + (units _g2)) select { alive _x });
private _lost = [];
{ private _g = _x; { if (!alive _x) then { _lost pushBack [time, "U", hashValue _g, ""] }; } forEach (units _g); } forEach [_g1, _g2];
_c set ["lossLog", _lost];
_contact set ["lastSeen", time];
[_c] call AIC_fnc_updateGroups;
private _rc1 = _r1 getOrDefault ["recover", createHashMap];
private _rc2 = _r2 getOrDefault ["recover", createHashMap];
[_id, count _rc1 > 0 && { count _rc2 > 0 } && { count (_r3 getOrDefault ["recover", createHashMap]) == 0 },
    format ["two squads break (morale %1 and %2), the third does not (%3)", (_r1 getOrDefault ["morale", -1]) toFixed 2, (_r2 getOrDefault ["morale", -1]) toFixed 2, (_r3 getOrDefault ["morale", -1]) toFixed 2]] call AIC_T_check;
if (count _rc1 == 0 || { count _rc2 == 0 }) exitWith {};
private _spot = _rc1 get "spot";
[_id, (_spot distance2D (_rc2 get "spot")) < 1 && { (_spot distance2D _enemy) > 700 }, format ["both fall back to the same spot, %1 m from the enemy (%2 m between the two)", round (_spot distance2D _enemy), round (_spot distance2D (_rc2 get "spot"))]] call AIC_T_check;
[_id, (_rc1 get "base") isNotEqualTo "" && { (_rc1 get "base") isEqualTo (_rc2 get "base") }, format ["and have the same home (%1)", _rc1 get "base"]] call AIC_T_check;

// --- the neighbour covers them
private _jobs = _g3 getVariable ["AIC_suppress", []];
private _shooters = if (_jobs isEqualTo []) then { [] } else { (_jobs select 0) apply { _x select 0 } };
[_id, count _shooters == 4 && { !((leader _g3) in _shooters) }, format ["%1 men of the squad beside them give covering fire, its leader does not", count _shooters]] call AIC_T_check;
[_id, (_g4 getVariable ["AIC_suppress", []]) isEqualTo [] && { (_g1 getVariable ["AIC_suppress", []]) isEqualTo [] } && { (_g2 getVariable ["AIC_suppress", []]) isEqualTo [] },
    "the squad 700 m away and the broken ones do not"] call AIC_T_check;
// (as the support by fire of an assault on another place, where nobody is known)
_r3 set ["overwatch", true];
private _other = createHashMapFromArray [["pos", _enemy getPos [1000, 90]], ["goTime", -1e6]];
private _tasked = [_c, _other, [_r3], createHashMapFromArray [["radius", 100]]] call AIC_fnc_suppressFor;
_r3 set ["overwatch", false];
[_id, _tasked == 0 && { (_g3 getVariable ["AIC_suppress", []]) isNotEqualTo [] }, "an assault without a target does not end the covering fire"] call AIC_T_check;
private _t = time;
waitUntil { sleep 1; time - _t > 30 };
[_id, AIC_T_fallShots >= 10, format ["%1 shots in 30 s", AIC_T_fallShots]] call AIC_T_check;
private _gone = (leader _g1) distance2D _front;
[_id, _gone > 40 && { ((leader _g1) distance2D _enemy) > 320 }, format ["meanwhile the first squad got %1 m away", round _gone]] call AIC_T_check;
waitUntil { sleep 1; time - _t > 60 };
[_id, (_g3 getVariable ["AIC_suppress", []]) isEqualTo [], "after 40 s the covering fire is over"] call AIC_T_check;

// --- at the spot: the first one waits for the second
_c set ["knownEnemies", []];
_c set ["threats", []];
{ _x setPosATL (_spot getPos [4, random 360]); } forEach ((units _g1) select { alive _x });
[_c] call AIC_fnc_monitorOrders;
[_c] call AIC_fnc_recoverCycle;
_rc1 set ["time", time - 150];
_r1 set ["lastEngaged", -1e6];
[_c] call AIC_fnc_recoverCycle;
[_id, (_rc1 get "phase") == "WAIT" && { (_rc2 get "phase") == "RALLY" }, format ["the first squad is there (%1) and does not go home before the second one has come (%2)", _rc1 get "phase", _rc2 get "phase"]] call AIC_T_check;

// --- switched off they stay two squads
{ _x setPosATL (_spot getPos [8, random 360]); } forEach ((units _g2) select { alive _x });
[_c] call AIC_fnc_monitorOrders;
_set set ["fallBackTogether", false];
_rc1 set ["time", time];
[_c] call AIC_fnc_recoverCycle;
[_c] call AIC_fnc_recoverCycle;
private _n1 = { alive _x } count (units _g1);
private _n2 = { alive _x } count (units _g2);
[_id, _n1 == 3 && { _n2 == 4 } && { (_rc2 get "phase") == "WAIT" }, format ["setting off: two squads of %1 and %2 men wait there", _n1, _n2]] call AIC_T_check;
_set set ["fallBackTogether", true];

// --- not under fire, and not a group the mission wants kept as it is
_r2 set ["lastEngaged", time];
private _early = [_c, _r1] call AIC_fnc_joinRemnants;
_r2 set ["lastEngaged", -1e6];
_g2 setVariable ["AIC_noSplit", true];
private _kept = [_c, _r1] call AIC_fnc_joinRemnants;
_g2 setVariable ["AIC_noSplit", nil];
[_id, !_early && { !_kept } && { ({ alive _x } count (units _g1)) == 3 }, format ["they do not join a squad in contact (%1), nor one with AIC_noSplit (%2)", _early, _kept]] call AIC_T_check;

// --- what is left becomes one squad
_c set ["lossLog", []];
[_c] call AIC_fnc_recoverCycle;
sleep 1;
_n1 = { alive _x } count (units _g1);
_n2 = { alive _x } count (units _g2);
[_id, _n1 == 0 && { _n2 == 7 }, format ["the 3 join the 4: %1 and %2 men", _n1, _n2]] call AIC_T_check;
[_id, (_r2 getOrDefault ["initialSize", 0]) == 8 && { (_r2 getOrDefault ["task", ""]) == "DEFEND" } && { count (_r2 getOrDefault ["recover", createHashMap]) > 0 },
    format ["one squad with a strength of %1, still on its way home (%2)", _r2 getOrDefault ["initialSize", 0], (_r2 getOrDefault ["recover", createHashMap]) getOrDefault ["phase", ""]]] call AIC_T_check;
[_id, ((_c getOrDefault ["lossLog", []]) findIf { (_x select 1) isEqualTo "G" }) < 0, "the emptied squad is not counted as a loss"] call AIC_T_check;

// --- a third one of 1 man waits until the men of that squad are counted right again
private _g6 = [west, _spot getPos [10, 90], 1] call AIC_T_squad;
sleep 1;
[_c] call AIC_fnc_registerGroups;
private _r6 = _gd get hashValue _g6;
_r6 set ["initialSize", 8];
_r6 set ["task", "DEFEND"];
_r6 set ["recover", createHashMapFromArray [["phase", "WAIT"], ["spot", +_spot], ["base", _rc1 get "base"], ["place", ""], ["time", time]]];
_r2 set ["joinedAt", time];
private _soon = [_c, _r6] call AIC_fnc_joinRemnants;
_r2 set ["joinedAt", time - 60];
private _later = [_c, _r6] call AIC_fnc_joinRemnants;
sleep 1;
[_id, !_soon && { _later } && { ({ alive _x } count (units _g2)) == 8 }, format ["a third squad joins them, but not at once (%1, later %2)", _soon, _later]] call AIC_T_check;

// --- a squad that is still more than half strong stays its own
private _g5 = [west, _spot getPos [15, 0], 5] call AIC_T_squad;
sleep 1;
[_c] call AIC_fnc_registerGroups;
private _r5 = _gd get hashValue _g5;
_r5 set ["initialSize", 8];
_r5 set ["task", "DEFEND"];
_r5 set ["recover", createHashMapFromArray [["phase", "WAIT"], ["spot", +_spot], ["base", _rc1 get "base"], ["place", ""], ["time", time]]];
private _joined = [_c, _r5] call AIC_fnc_joinRemnants;
[_id, !_joined && { count (units _g5) == 5 }, "a squad with 5 of 8 men stays a squad of its own"] call AIC_T_check;
AIC_T_fallShots = nil;
