/*
    Function: AIC_fnc_note

    Description:
        Tells the mission maker what is wrong in his mission and what to
        write instead. Every note goes to the RPT as "[AIC] CHECK: ..." and is
        kept in AIC_ns "notes"; the same text comes only once. In the preview
        of the editor it is also on the screen (a hint with all notes that came
        together, and the chat), a moment after the mission has begun.

    Parameters:
        0: STRING - text, with %1, %2 ... for the arguments
        1: ARRAY  - (optional) arguments

    Returns:
        BOOL - true if the note is new

    Example:
        ["The side %1 has no groups.", [east]] call AIC_fnc_note;
*/

params [["_msg", "", [""]], ["_args", [], [[]]]];

if (_msg isEqualTo "") exitWith { false };
if (isNil "AIC_ns") then { call AIC_fnc_preInit; };

private _text = format ([_msg] + _args);
private _notes = AIC_ns getOrDefault ["notes", [], true];
if (_text in _notes) exitWith { false };
_notes pushBack _text;
// (the text is an argument: a % in it is no placeholder)
["CHECK: %1", [_text]] call AIC_fnc_log;

if (hasInterface && { is3DENPreview } && { scriptDone (AIC_ns getOrDefault ["notesShow", scriptNull]) }) then {
    AIC_ns set ["notesShow", [] spawn {
        // (all that come while the mission starts are shown together)
        waitUntil { sleep 0.5; time > 2 && { !isNull (findDisplay 46) } };
        private _notes = AIC_ns getOrDefault ["notes", []];
        private _from = AIC_ns getOrDefault ["notesShown", 0];
        while { _from < count _notes } do {
            private _new = _notes select [_from];
            _from = _from + count _new;
            AIC_ns set ["notesShown", _from];
            private _lines = [text "AI Commander: please check", lineBreak];
            {
                _lines append [lineBreak, text _x, lineBreak];
                systemChat ("[AIC] " + _x);
            } forEach _new;
            hint composeText _lines;
            sleep 8;
        };
    }];
};

true
