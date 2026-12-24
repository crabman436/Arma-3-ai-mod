/*
    Function: AIC_fnc_jevFailed

    Description:
        Counts a failed Jev request (server only; called by AIC_fnc_jevAsk
        and AIC_fnc_jevCallback for one that was not sent, not answered,
        refused or not understood): "stats" "failed" and "failStreak" (in a
        row, reset by a success). After AIC_JEV_FAIL_STREAK in a row Jev is
        marked unavailable ("available", "reason", "probeTime") for "retry"
        seconds: AIC_JEV_REPROBE, twice as long after every further failure,
        AIC_JEV_RETRY_MAX at most, so a service that is down costs a few
        requests an hour. When the service refuses the key (HTTP 401 or 403)
        that happens at once: it will not be better the next time. What the
        service wrote is then left out of the log and of "lastError", since
        such a text may repeat the key.

    Parameters:
        0: STRING - why it failed

    Returns:
        STRING - the reason as it may be logged

    Example:
        private _why = ["HTTP 503"] call AIC_fnc_jevFailed;
*/

#include "\z\aic\addons\main\script_component.hpp"

params [["_why", "", [""]]];

if (!isServer || { isNil "AIC_ns" }) exitWith { _why };
private _jev = AIC_ns getOrDefault ["jev", createHashMap];
if (!(_jev isEqualType createHashMap) || { count _jev == 0 }) exitWith { _why };

private _stats = _jev getOrDefault ["stats", createHashMap];
if !(_stats isEqualType createHashMap) then { _stats = createHashMap; };
_jev set ["stats", _stats];

private _refused = (_why select [0, 8]) in ["HTTP 401", "HTTP 403"];
if (_refused) then { _why = format ["the service refused the API key (%1)", _why select [0, 8]]; };

_stats set ["failed", (_stats getOrDefault ["failed", 0]) + 1];
private _streak = (_stats getOrDefault ["failStreak", 0]) + 1;
_stats set ["failStreak", _streak];
private _over = _streak - ([AIC_JEV_FAIL_STREAK, 1] select _refused);
if (_over >= 0 && { (_jev getOrDefault ["available", false]) isEqualTo true }) then {
    private _retry = (AIC_JEV_REPROBE * 2 ^ (_over min 10)) min AIC_JEV_RETRY_MAX;
    _jev set ["available", false];
    _jev set ["reason", if (_refused) then { _why } else { format ["%1 failed requests in a row, last: %2", _streak, _why] }];
    _jev set ["probeTime", diag_tickTime];
    _jev set ["retry", _retry];
    ["Jev unavailable: %1, next try in %2 s; the general decides without it", [_jev get "reason", _retry]] call AIC_fnc_log;
};

_why
