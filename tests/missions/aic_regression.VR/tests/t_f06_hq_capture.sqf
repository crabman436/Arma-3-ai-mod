// F06: captured BASE_HQ is excluded from nearestBase, heldAirfield and
// garrisonStatus, relocates commander HQ to an owned base, and restores on recapture
private _id = "F06";
private _hqPos = [0, 0] call AIC_T_at;
private _altPos = [2000, 0] call AIC_T_at;

private _mHq = createMarker ["aic_base_west", _hqPos];
_mHq setMarkerShape "ELLIPSE";
_mHq setMarkerSize [300, 300];
_mHq setMarkerText "Main HQ";

private _mAlt = createMarker ["aic_base_west_alt", _altPos];
_mAlt setMarkerShape "ELLIPSE";
_mAlt setMarkerSize [300, 300];
_mAlt setMarkerText "Alt Base";

private _prevAF = +(AIC_ns getOrDefault ["airfields", []]);
private _prevAFR = AIC_ns getOrDefault ["airfieldsRead", false];
AIC_ns set ["airfields", [[0, _hqPos], [1, _altPos]]];
AIC_ns set ["airfieldsRead", true];

private _wHq = [west, _hqPos, 4] call AIC_T_squad;
private _wAlt = [west, _altPos, 4] call AIC_T_squad;
sleep 0.5;

private _c = [west] call AIC_T_cmd;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateObjectives;

private _hqObj = [_c, "BASE_HQ"] call AIC_fnc_getObjective;
[_id, (_hqObj getOrDefault ["owner", sideUnknown]) isEqualTo west, "setup: BASE_HQ owned by west"] call AIC_T_check;
[_id, ([_c, _hqPos] call AIC_fnc_nearestBase) isEqualTo "BASE_HQ", "setup: nearestBase returns BASE_HQ"] call AIC_T_check;
[_id, (([_c, _hqPos] call AIC_fnc_heldAirfield) param [0, -1]) == 0, "setup: heldAirfield returns airfield 0 at HQ"] call AIC_T_check;
[_id, "BASE_HQ" in ([_c] call AIC_fnc_garrisonStatus), "setup: BASE_HQ is in garrisonStatus"] call AIC_T_check;

// enemy captures BASE_HQ while west still holds Alt Base
{ deleteVehicle _x; } forEach units _wHq;
deleteGroup _wHq;
private _eHq = [east, _hqPos, 6] call AIC_T_squad;
sleep 0.5;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateObjectives;

[_id, (_hqObj getOrDefault ["owner", sideUnknown]) isEqualTo east, format ["captured BASE_HQ owner is %1", _hqObj getOrDefault ["owner", sideUnknown]]] call AIC_T_check;
[_id, ((_c get "hq") distance2D _altPos) < 5, format ["commander HQ relocated to Alt Base (%1 m off)", round ((_c get "hq") distance2D _altPos)]] call AIC_T_check;
[_id, ([_c, _hqPos] call AIC_fnc_nearestBase) isEqualTo "BASE_aic_base_west_alt", format ["nearestBase excludes captured HQ (got %1)", [_c, _hqPos] call AIC_fnc_nearestBase]] call AIC_T_check;
[_id, (([_c, _hqPos] call AIC_fnc_heldAirfield) param [0, -1]) == 1, format ["heldAirfield excludes captured HQ and picks alt airfield (%1)", ([_c, _hqPos] call AIC_fnc_heldAirfield) param [0, -1]]] call AIC_T_check;
private _gsLost = [_c] call AIC_fnc_garrisonStatus;
[_id, !("BASE_HQ" in _gsLost) && { "BASE_aic_base_west_alt" in _gsLost }, "garrisonStatus excludes captured BASE_HQ and keeps Alt Base"] call AIC_T_check;

// west recaptures BASE_HQ
{ deleteVehicle _x; } forEach units _eHq;
deleteGroup _eHq;
private _wRecap = [west, _hqPos, 6] call AIC_T_squad;
sleep 0.5;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateObjectives;

[_id, (_hqObj getOrDefault ["owner", sideUnknown]) isEqualTo west && { ((_c get "hq") distance2D _hqPos) < 5 }, "recaptured BASE_HQ restores HQ position"] call AIC_T_check;
[_id, ([_c, _hqPos] call AIC_fnc_nearestBase) isEqualTo "BASE_HQ" && { (([_c, _hqPos] call AIC_fnc_heldAirfield) param [0, -1]) == 0 },
    "recaptured BASE_HQ is usable base and airfield again"] call AIC_T_check;

// no owned bases left -> explicit safe fallbacks
{ deleteVehicle _x; } forEach (units _wRecap + units _wAlt);
deleteGroup _wRecap;
deleteGroup _wAlt;
[east, _hqPos, 6] call AIC_T_squad;
[east, _altPos, 6] call AIC_T_squad;
sleep 0.5;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateObjectives;

[_id, ([_c, _hqPos] call AIC_fnc_nearestBase) isEqualTo ""
    && { ([_c, _hqPos] call AIC_fnc_heldAirfield) isEqualTo [] }
    && { count ([_c] call AIC_fnc_garrisonStatus) == 0 },
    "no owned base: nearestBase/heldAirfield/garrisonStatus return safe empty fallbacks"] call AIC_T_check;

AIC_ns set ["airfields", _prevAF];
AIC_ns set ["airfieldsRead", _prevAFR];
