#!/usr/bin/env python3
"""Static SQF & CI lint suite for AI Commander (AIC).

Checks:
  1. Balanced brackets (), [], {} and quotes "" / '' (SQF escaping) across all
     SQF files and addon config/header files.
  2. addons/main/CfgFunctions.hpp matches addons/main/functions/**/fn_*.sqf 1:1 (no cross-category duplicates; category `file` path matches folder).
  3. No `_this select` outside addons/main/functions/hc/fn_cmdTable.sqf.
  4. No unprivated local variable assignments (scope-aware `_var = ...` check).
  5. No `execVM` or `0 = ` prefixes.
  6. Standard function header comment on every addons/main/functions/**/fn_*.sqf.
  7. Every static/branch command passed to `AIC_fnc_do` exists in `fn_cmdTable.sqf` (and direct binary commands supply arg 3).
  8. Every `tests/missions/*/initServer.sqf` (comments stripped) matches `tests/t_*.sqf` 1:1.
  9. Every `AIC_fnc_<name>` referenced in `addons/` and `tests/` exists in `CfgFunctions.hpp`.
 10. Every string-literal setting key passed to `AIC_fnc_getSetting` exists in `fn_defaultSettings.sqf`.
 11. Every string-literal function target in `remoteExec` / `remoteExecCall` in `addons/` exists in `CfgRemoteExec >> Functions`, no entry is unused, and `CfgRemoteExec >> Commands` stays empty (AIC sends commands from the server only, which `CfgRemoteExec` does not restrict; an entry would only open them to clients).
 12. Every `#include` in `addons/main/functions/**/*.sqf` uses `\\z\\aic\\addons\\main\\`.
 13. `AIC_fnc_do` `"batch"` literal op arrays contain valid non-`"batch"` commands with arguments for binary ops.
 14. `CfgVehicles.hpp` (`AIC_ModuleCommander`, `AIC_ModuleObjective`) attributes match `fn_moduleCommander.sqf` / `fn_moduleObjective.sqf` 1:1 with matching defaults (and vs `fn_defaultSettings.sqf` for commander settings).
 15. `script_component.hpp` hygiene (no duplicate/unused `AIC_*` macros, no `#define AIC_*` outside it, no macro used in a file that does not include it, no undefined `AIC_*` constant).
 16. `AIC_ns` literal keys are documented in `CONTRACT.md`, and versions match across `.hemtt/project.toml`, `fn_preInit.sqf`, and `extension/aic_jev/Cargo.toml`.
 17. `jev/` clock hygiene (no bare `time` mixed with `diag_tickTime`-stamped keys).
 18. `bash -n tests/run-arma-tests.sh` syntax check.
 19. No nonexistent `getAmmoOnPylon` command typo in SQF code (use `ammoOnPylon`).
 20. Flag literal `findEmptyPosition` radii > 50 m (error in `addons/`, warning in `tests/`).
 21. No `_forEachIndex` used outside any `forEach` block (e.g. inside `apply` / `select` / `findIf` / `count`).
 22. No terminal `exitWith` inside a `then` / `else` block.
 23. No direct write/grow mutation of a detached default container from `getOrDefault [k, [] | createHashMap]`.
 24. HEMTT `L-S04` (`dayTime` casing) and `L-S07` (prefer `parseNumber` over `[0, 1] select` / `[1, 0] select`).
 25. No 2-element `[pos, radius]` blacklist literal in `BIS_fnc_findSafePos`.
 26. Markdown files: the target of every relative link and `#anchor` exists, and every `see "Section"` names a heading of the same file.
 27. The numbered entries under `Parameters:` in a function header are as many as the elements of the function's `params` (headers that describe the parameters in words are skipped).
 28. Code that copies group flags (`AIC_noDynSim`, `AIC_noCache`, `AIC_keep`, `AIC_noHC`, `AIC_hold`) to a group made from another one copies all of them.
 29. Every `tests/missions/*/tests/t_*.sqf` is named in the README.
 44. A function that goes through the groups and gives orders asks `AIC_fnc_mayTake` (a group told to stay, `AIC_hold`), or stands in STAYS_ASKED with the reason why not. So does everybody in PICKS_SOMEBODY. Only READS_HOLD reads `AIC_hold` itself.
 45. `AIC_T_sitCycle` (tests/missions/common/situation.sqf) plans with the same steps as `fn_commanderCycle.sqf`, in the
     same order.
"""

from __future__ import annotations

import functools
import pathlib
import re
import shutil
import subprocess
import sys

sys.dont_write_bytecode = True


REPO = pathlib.Path(__file__).resolve().parent.parent

MAGIC_LOCALS = {
    "_this",
    "_x",
    "_y",
    "_foreachindex",
    "_thiseventhandler",
    "_thisargs",
    "_thisfsm",
    "_thisscript",
    "_exception",
}


@functools.lru_cache(maxsize=None)
def _lex(text: str, rel: str) -> tuple[str, str, list[str]]:
    """Scan SQF text checking balanced comments, strings, and brackets.

    Returns:
        code_only: text with comments and string interiors blanked (newlines kept).
        no_comments: text with comments blanked (strings preserved, newlines kept).
        errors: list of syntax/delimiter error strings.
    """
    errors: list[str] = []
    code_chars: list[str] = []
    nc_chars: list[str] = []
    stack: list[tuple[str, int, int]] = []
    pairs = {"(": ")", "[": "]", "{": "}"}
    closing = {")": "(", "]": "[", "}": "{"}

    i = 0
    n = len(text)
    line = 1
    col = 1

    def advance(ch: str) -> None:
        nonlocal line, col
        if ch == "\n":
            line += 1
            col = 1
        else:
            col += 1

    while i < n:
        ch = text[i]

        # Line comment //
        if ch == "/" and i + 1 < n and text[i + 1] == "/":
            while i < n and text[i] != "\n":
                code_chars.append(" ")
                nc_chars.append(" ")
                advance(text[i])
                i += 1
            continue

        # Block comment /* ... */
        if ch == "/" and i + 1 < n and text[i + 1] == "*":
            start_line, start_col = line, col
            code_chars.extend((" ", " "))
            nc_chars.extend((" ", " "))
            advance("/")
            advance("*")
            i += 2
            closed = False
            while i < n:
                if text[i] == "*" and i + 1 < n and text[i + 1] == "/":
                    code_chars.extend((" ", " "))
                    nc_chars.extend((" ", " "))
                    advance("*")
                    advance("/")
                    i += 2
                    closed = True
                    break
                c = text[i]
                nl = "\n" if c == "\n" else " "
                code_chars.append(nl)
                nc_chars.append(nl)
                advance(c)
                i += 1
            if not closed:
                errors.append(f"{rel}:{start_line}:{start_col}: unclosed block comment /*")
            continue

        # Preprocessor directive lines (#include, #define, #ifndef, #endif, ...)
        # Only treat '#' at the start of a line (preceded solely by spaces/tabs)
        # as a directive; mid-line '#' is SQF array indexing (_arr # 0).
        if ch == "#":
            j = i - 1
            at_bol = True
            while j >= 0 and text[j] != "\n":
                if text[j] not in (" ", "\t"):
                    at_bol = False
                    break
                j -= 1
            if at_bol:
                while i < n and text[i] != "\n":
                    code_chars.append(" ")
                    nc_chars.append(text[i])
                    advance(text[i])
                    i += 1
                continue

        # String literal "..." or '...' (SQF escapes via doubled quote "" or '')
        if ch in ('"', "'"):
            quote = ch
            start_line, start_col = line, col
            code_chars.append(quote)
            nc_chars.append(quote)
            advance(quote)
            i += 1
            closed = False
            while i < n:
                c = text[i]
                if c == quote:
                    if i + 1 < n and text[i + 1] == quote:
                        code_chars.extend((" ", " "))
                        nc_chars.extend((quote, quote))
                        advance(quote)
                        advance(quote)
                        i += 2
                        continue
                    code_chars.append(quote)
                    nc_chars.append(quote)
                    advance(quote)
                    i += 1
                    closed = True
                    break
                code_chars.append("\n" if c == "\n" else " ")
                nc_chars.append(c)
                advance(c)
                i += 1
            if not closed:
                errors.append(f"{rel}:{start_line}:{start_col}: unclosed string literal {quote}")
            continue

        # Brackets
        if ch in pairs:
            stack.append((ch, line, col))
        elif ch in closing:
            if not stack:
                errors.append(f"{rel}:{line}:{col}: unexpected closing '{ch}'")
            else:
                top_ch, top_line, top_col = stack.pop()
                if pairs[top_ch] != ch:
                    errors.append(
                        f"{rel}:{line}:{col}: mismatched '{ch}' (expected '{pairs[top_ch]}' for '{top_ch}' at {top_line}:{top_col})"
                    )

        code_chars.append(ch)
        nc_chars.append(ch)
        advance(ch)
        i += 1

    for top_ch, top_line, top_col in stack:
        errors.append(f"{rel}:{top_line}:{top_col}: unclosed '{top_ch}'")

    return "".join(code_chars), "".join(nc_chars), errors


def lex_sqf(text: str, rel: str) -> tuple[str, str, list[str]]:
    """_lex, once for each file however many checks read it. The list of errors is the caller's own."""
    code_only, no_comments, errors = _lex(text, rel)
    return code_only, no_comments, list(errors)


def extract_sqf_strings(s: str) -> list[tuple[int, int, str]]:
    """Return (start, end, unescaped_value) for all "..." and '...' literals in s."""
    res: list[tuple[int, int, str]] = []
    i = 0
    n = len(s)
    while i < n:
        ch = s[i]
        if ch in ('"', "'"):
            quote = ch
            st = i
            i += 1
            chars: list[str] = []
            while i < n:
                c = s[i]
                if c == quote:
                    if i + 1 < n and s[i + 1] == quote:
                        chars.append(quote)
                        i += 2
                        continue
                    res.append((st, i + 1, "".join(chars)))
                    i += 1
                    break
                chars.append(c)
                i += 1
        else:
            i += 1
    return res


def parse_sqf_string_literal(s: str) -> str | None:
    """If s (stripped) is a single SQF string literal "..." or '...', return its value."""
    s = s.strip()
    if len(s) < 2 or s[0] not in ('"', "'"):
        return None
    quote = s[0]
    i = 1
    n = len(s)
    chars: list[str] = []
    while i < n:
        c = s[i]
        if c == quote:
            if i + 1 < n and s[i + 1] == quote:
                chars.append(quote)
                i += 2
                continue
            return "".join(chars) if i == n - 1 else None
        chars.append(c)
        i += 1
    return None


def find_matching_close(code_only: str, open_pos: int, open_ch: str = "[", close_ch: str = "]") -> int | None:
    """Find matching close_ch index for open_ch at open_pos in code_only."""
    depth = 1
    i = open_pos + 1
    n = len(code_only)
    while i < n and depth > 0:
        ch = code_only[i]
        if ch == open_ch:
            depth += 1
        elif ch == close_ch:
            depth -= 1
            if depth == 0:
                return i
        i += 1
    return None


def find_matching_open(code_only: str, close_pos: int, open_ch: str = "[", close_ch: str = "]") -> int | None:
    """Find matching open_ch index scanning backwards from close_ch at close_pos in code_only."""
    depth = 1
    i = close_pos - 1
    while i >= 0 and depth > 0:
        ch = code_only[i]
        if ch == close_ch:
            depth += 1
        elif ch == open_ch:
            depth -= 1
            if depth == 0:
                return i
        i -= 1
    return None


def parse_leading_sqf_string(s: str) -> str | None:
    """Parse a single SQF string literal starting at index 0, stopping at its closing quote."""
    if not s or s[0] not in ('"', "'"):
        return None
    quote = s[0]
    i = 1
    n = len(s)
    chars: list[str] = []
    while i < n:
        c = s[i]
        if c == quote:
            if i + 1 < n and s[i + 1] == quote:
                chars.append(quote)
                i += 2
                continue
            return "".join(chars)
        chars.append(c)
        i += 1
    return None


def _pair_closes_at_end(text: str) -> bool:
    depth = 0
    str_quote: str | None = None
    i = 0
    while i < len(text):
        ch = text[i]
        if str_quote is not None:
            if ch == str_quote:
                if i + 1 < len(text) and text[i + 1] == str_quote:
                    i += 2
                    continue
                str_quote = None
        elif ch in ('"', "'"):
            str_quote = ch
        elif ch in "([{":
            depth += 1
        elif ch in ")]}":
            depth -= 1
            if depth == 0:
                return i == len(text) - 1
        i += 1
    return False


def _find_enclosing_open_bracket(code_only: str, pos: int) -> int | None:
    """Scan backwards from pos to find the nearest unmatched '['."""
    depth = 0
    i = pos - 1
    while i >= 0:
        ch = code_only[i]
        if ch in ")]}":
            depth += 1
        elif ch in "([{":
            if depth == 0:
                return i if ch == "[" else None
            depth -= 1
        i -= 1
    return None


def check_cfg_functions(repo: pathlib.Path) -> tuple[list[str], set[str]]:
    errors: list[str] = []
    cfg_path = repo / "addons" / "main" / "CfgFunctions.hpp"
    text = cfg_path.read_text(encoding="utf-8", errors="replace")
    co, nc, lex_errs = lex_sqf(text, str(cfg_path.relative_to(repo)))
    errors.extend(lex_errs)

    # Parse class hierarchy by brace depth:
    # depth 0: CfgFunctions
    # depth 1: AIC
    # depth 2: <category>
    # depth 3: <function>
    registered: dict[str, set[str]] = {}
    registered_low: dict[str, dict[str, str]] = {}
    fn_owner: dict[str, tuple[str, str]] = {}
    depth = 0
    cur_cat: str | None = None
    cat_open_pos: dict[str, int] = {}
    pending_cat: str | None = None
    tokens = re.finditer(r"\bclass\s+([A-Za-z_][A-Za-z0-9_]*)\b|[;{}]", co)
    for tok in tokens:
        s = tok.group(0)
        if s == "{":
            if depth == 2 and pending_cat is not None:
                cat_open_pos[pending_cat] = tok.start()
                pending_cat = None
            depth += 1
        elif s == ";":
            pending_cat = None
        elif s == "}":
            depth -= 1
            if depth <= 2:
                cur_cat = None
                pending_cat = None
        else:
            name = tok.group(1)
            if depth == 2:
                cur_cat = name
                pending_cat = name
                if cur_cat in registered:
                    errors.append(f"CfgFunctions.hpp: duplicate category '{cur_cat}'")
                registered.setdefault(cur_cat, set())
                registered_low.setdefault(cur_cat, {})
            elif depth == 3 and cur_cat is not None:
                low = name.lower()
                if low in registered_low[cur_cat]:
                    errors.append(
                        f"CfgFunctions.hpp: duplicate function '{cur_cat}/{name}' "
                        f"(conflicts with '{registered_low[cur_cat][low]}')"
                    )
                elif low in fn_owner:
                    prev_cat, prev_name = fn_owner[low]
                    errors.append(
                        f"CfgFunctions.hpp: cross-category duplicate function '{name}' "
                        f"in '{cur_cat}' (conflicts with '{prev_cat}/{prev_name}')"
                    )
                else:
                    fn_owner[low] = (cur_cat, name)
                registered_low[cur_cat][low] = name
                registered[cur_cat].add(name)

    for cat, open_pos in sorted(cat_open_pos.items()):
        close_pos = find_matching_close(co, open_pos, "{", "}")
        if close_pos is None:
            continue
        # Strip nested { ... } sub-blocks (function classes) so only category-level `file = ...;` matches
        top_chars: list[str] = []
        bd = 0
        for idx in range(open_pos + 1, close_pos):
            c_ch = co[idx]
            if c_ch == "{":
                bd += 1
            elif c_ch == "}":
                bd -= 1
            elif bd == 0:
                top_chars.append(nc[idx])
        body = "".join(top_chars)
        fm = re.search(r'\bfile\s*=\s*"([^"]+)"\s*;', body)
        expected = f"\\z\\aic\\addons\\main\\functions\\{cat}"
        if not fm:
            errors.append(f"CfgFunctions.hpp: category '{cat}' missing `file` path")
        else:
            norm = fm.group(1).replace("/", "\\").rstrip("\\")
            if norm != expected:
                errors.append(
                    f"CfgFunctions.hpp: category '{cat}' file path `{fm.group(1)}` does not match `{expected}`"
                )

    fn_root = repo / "addons" / "main" / "functions"
    disk: dict[str, set[str]] = {}
    for d in sorted(fn_root.iterdir()):
        if not d.is_dir():
            errors.append(f"Unexpected non-directory in functions/: {d.relative_to(repo)}")
            continue
        cat = d.name
        fns: set[str] = set()
        for f in sorted(d.iterdir()):
            if not f.is_file() or f.suffix != ".sqf":
                errors.append(f"Unexpected file in functions/{cat}/: {f.relative_to(repo)}")
                continue
            if not f.name.startswith("fn_"):
                errors.append(f"Function file missing fn_ prefix: {f.relative_to(repo)}")
                continue
            fns.add(f.stem[3:])
        disk[cat] = fns

    for cat in sorted(set(registered) | set(disk)):
        r = registered.get(cat, set())
        d = disk.get(cat, set())
        for fn in sorted(r - d):
            errors.append(f"CfgFunctions.hpp registers '{cat}/{fn}' but fn_{fn}.sqf is missing on disk")
        for fn in sorted(d - r):
            errors.append(f"Disk file 'functions/{cat}/fn_{fn}.sqf' is not registered in CfgFunctions.hpp")

    all_registered = {fn for fns in registered.values() for fn in fns}
    return errors, all_registered


def _parse_params_names(block: str) -> list[str]:
    """Extract parameter variable names from the interior of `params [...]`."""
    names: list[str] = []
    bd = 0
    cd = 0
    j = 0
    bn = len(block)
    first_in_sub = False
    while j < bn:
        ch = block[j]
        if ch in ('"', "'"):
            quote = ch
            k = j + 1
            chars: list[str] = []
            while k < bn:
                if block[k] == quote:
                    if k + 1 < bn and block[k + 1] == quote:
                        chars.append(quote)
                        k += 2
                        continue
                    break
                chars.append(block[k])
                k += 1
            sval = "".join(chars)
            if cd == 0 and (bd == 0 or (bd == 1 and first_in_sub)) and re.fullmatch(r"_[A-Za-z0-9_]+", sval):
                names.append(sval.lower())
            first_in_sub = False
            j = k + 1
            continue
        if ch == "{":
            cd += 1
            first_in_sub = False
        elif ch == "}":
            cd -= 1
            first_in_sub = False
        elif ch == "[" and cd == 0:
            bd += 1
            if bd == 1:
                first_in_sub = True
        elif ch == "]" and cd == 0:
            bd -= 1
            first_in_sub = False
        elif ch == "," and cd == 0:
            first_in_sub = False
        elif not ch.isspace():
            first_in_sub = False
        j += 1
    return names


def extract_declared_locals(code_only: str, no_comments: str) -> set[str]:
    """Return file-wide declared local variable names (handles both "..." and '...' strings)."""
    decl: set[str] = set()

    for m in re.finditer(r"\bprivate\s+(_[A-Za-z0-9_]+)\b", code_only):
        decl.add(m.group(1).lower())

    for m in re.finditer(r"\bprivate\s*\[", code_only):
        close_idx = find_matching_close(code_only, m.end() - 1, "[", "]")
        if close_idx is not None:
            for _, _, sval in extract_sqf_strings(no_comments[m.end() : close_idx]):
                if re.fullmatch(r"_[A-Za-z0-9_]+", sval):
                    decl.add(sval.lower())

    for m in re.finditer(r"\bprivate\s+([\"'])", code_only):
        sm = re.match(r"([\"'])(_[A-Za-z0-9_]+)\1", no_comments[m.start(1) :])
        if sm:
            decl.add(sm.group(2).lower())

    for m in re.finditer(r"\bfor\s+([\"'])", code_only):
        sm = re.match(r"([\"'])(_[A-Za-z0-9_]+)\1", no_comments[m.start(1) :])
        if sm:
            decl.add(sm.group(2).lower())

    for m in re.finditer(r"\bparams\s*\[", code_only):
        close_idx = find_matching_close(code_only, m.end() - 1, "[", "]")
        if close_idx is not None:
            decl.update(_parse_params_names(no_comments[m.end() : close_idx]))

    return decl


def find_unprivated_locals(code_only: str, no_comments: str) -> dict[str, int]:
    """Scope-aware check for assignments `_var = ...` without an enclosing declaration.

    Tracks `{ ... }` lexical blocks, treats `spawn { ... }` and event handler
    callbacks (`addEventHandler` / `addMissionEventHandler` / `addMPEventHandler`)
    as isolated scopes, scopes `for "_i" ... do { ... }` loop variables to the
    loop body, and requires declarations to precede assignments in the active
    block chain.
    """
    n = len(code_only)
    # [start, end, parent_idx, is_isolated]
    blocks: list[list[int | bool]] = [[0, n, -1, False]]
    stack = [0]
    brace_to_block: dict[int, int] = {}

    for i, ch in enumerate(code_only):
        if ch == "{":
            before = code_only[:i].rstrip()
            is_isolated = bool(re.search(r"\bspawn$", before[-20:]))
            if not is_isolated and before.endswith(","):
                ob = _find_enclosing_open_bracket(code_only, i)
                if ob is not None and re.search(
                    r"\b(?:addEventHandler|addMissionEventHandler|addMPEventHandler)$",
                    code_only[:ob].rstrip()[-40:],
                ):
                    is_isolated = True
            idx = len(blocks)
            blocks.append([i, n, stack[-1], is_isolated])
            brace_to_block[i] = idx
            stack.append(idx)
        elif ch == "}":
            if len(stack) > 1:
                blocks[stack[-1]][1] = i + 1
                stack.pop()

    c2b = [0] * n
    cur = 0
    for i, ch in enumerate(code_only):
        if ch == "{" and i in brace_to_block:
            cur = brace_to_block[i]
        if n > 0:
            c2b[i] = cur
        if ch == "}" and blocks[cur][2] != -1 and blocks[cur][1] == i + 1:
            cur = int(blocks[cur][2])

    decls: dict[int, list[tuple[int, str]]] = {i: [] for i in range(len(blocks))}

    def add_decl(bidx: int, pos: int, var: str) -> None:
        decls[bidx].append((pos, var.lower()))

    for m in re.finditer(r"\bprivate\s+(_[A-Za-z0-9_]+)\b", code_only):
        add_decl(c2b[m.start()], m.start(), m.group(1))

    for m in re.finditer(r"\bprivate\s*\[", code_only):
        close_idx = find_matching_close(code_only, m.end() - 1, "[", "]")
        if close_idx is not None:
            bidx = c2b[m.start()]
            for _, _, sval in extract_sqf_strings(no_comments[m.end() : close_idx]):
                if re.fullmatch(r"_[A-Za-z0-9_]+", sval):
                    add_decl(bidx, m.start(), sval)

    for m in re.finditer(r"\bprivate\s+([\"'])", code_only):
        sm = re.match(r"([\"'])(_[A-Za-z0-9_]+)\1", no_comments[m.start(1) :])
        if sm:
            add_decl(c2b[m.start()], m.start(), sm.group(2))

    for m in re.finditer(r"\bfor\s+([\"'])", code_only):
        sm = re.match(r"([\"'])(_[A-Za-z0-9_]+)\1", no_comments[m.start(1) :])
        if not sm:
            continue
        var = sm.group(2)
        bidx = c2b[m.start()]
        end_pos = int(blocks[bidx][1])
        # Scan forward within the same block depth for `do {`
        k = m.start(1) + len(sm.group(0))
        bdepth = 0
        found_brace: int | None = None
        while k < end_pos:
            ch = code_only[k]
            if ch == "{":
                bdepth += 1
            elif ch == "}":
                bdepth -= 1
            elif bdepth == 0 and code_only[k : k + 2] == "do":
                prev_ok = k == 0 or not (code_only[k - 1].isalnum() or code_only[k - 1] == "_")
                next_ok = k + 2 >= end_pos or not (code_only[k + 2].isalnum() or code_only[k + 2] == "_")
                if prev_ok and next_ok:
                    after = k + 2
                    while after < end_pos and code_only[after].isspace():
                        after += 1
                    if after < end_pos and code_only[after] == "{":
                        found_brace = after
                    break
            k += 1
        if found_brace is not None and found_brace in brace_to_block:
            target_b = brace_to_block[found_brace]
            add_decl(target_b, found_brace, var)
        else:
            add_decl(bidx, m.start(), var)

    for m in re.finditer(r"\bparams\s*\[", code_only):
        close_idx = find_matching_close(code_only, m.end() - 1, "[", "]")
        if close_idx is not None:
            bidx = c2b[m.start()]
            for name in _parse_params_names(no_comments[m.end() : close_idx]):
                add_decl(bidx, m.start(), name)

    unpriv: dict[str, int] = {}
    for m in re.finditer(r"(?<![A-Za-z0-9_])(_[A-Za-z0-9_]+)\s*=(?!=)", code_only):
        low = m.group(1).lower()
        if low in MAGIC_LOCALS:
            continue
        pos = m.start()
        cur_b = c2b[pos] if n > 0 else 0
        declared = False
        while cur_b != -1:
            for dpos, dvar in decls[cur_b]:
                if dvar == low and dpos <= pos:
                    declared = True
                    break
            if declared or bool(blocks[cur_b][3]):
                break
            cur_b = int(blocks[cur_b][2])
        if not declared and low not in unpriv:
            unpriv[low] = code_only.count("\n", 0, pos) + 1
    return unpriv


def split_top_level_sqf(s: str, sep: str = ",") -> list[str]:
    """Split s on top-level `sep` outside strings ("..." / '...') and brackets."""
    parts: list[str] = []
    depth = 0
    str_quote: str | None = None
    cur: list[str] = []
    i = 0
    n = len(s)
    while i < n:
        ch = s[i]
        if str_quote is not None:
            cur.append(ch)
            if ch == str_quote:
                if i + 1 < n and s[i + 1] == str_quote:
                    cur.append(str_quote)
                    i += 2
                    continue
                str_quote = None
        else:
            if ch in ('"', "'"):
                str_quote = ch
                cur.append(ch)
            elif ch in "([{":
                depth += 1
                cur.append(ch)
            elif ch in ")]}":
                depth -= 1
                cur.append(ch)
            elif ch == sep and depth == 0:
                parts.append("".join(cur).strip())
                cur = []
                i += 1
                continue
            else:
                cur.append(ch)
        i += 1
    if cur:
        parts.append("".join(cur).strip())
    return parts


def _unwrap_outer_parens(expr: str) -> str:
    s = expr.strip()
    while s.startswith("(") and s.endswith(")"):
        depth = 0
        str_quote: str | None = None
        matched = False
        i = 0
        n = len(s)
        while i < n:
            ch = s[i]
            if str_quote is not None:
                if ch == str_quote:
                    if i + 1 < n and s[i + 1] == str_quote:
                        i += 2
                        continue
                    str_quote = None
            else:
                if ch in ('"', "'"):
                    str_quote = ch
                elif ch in "([{":
                    depth += 1
                elif ch in ")]}":
                    depth -= 1
                    if depth == 0:
                        matched = i == n - 1
                        break
            i += 1
        if matched:
            s = s[1:-1].strip()
        else:
            break
    return s


def _scan_top_level_keywords(expr: str) -> list[tuple[str, int, int]]:
    """Return [(lower_word, start, end)] for identifier keywords at bracket depth 0 outside strings."""
    tokens: list[tuple[str, int, int]] = []
    depth = 0
    str_quote: str | None = None
    i = 0
    n = len(expr)
    while i < n:
        ch = expr[i]
        if str_quote is not None:
            if ch == str_quote:
                if i + 1 < n and expr[i + 1] == str_quote:
                    i += 2
                    continue
                str_quote = None
            i += 1
            continue
        if ch in ('"', "'"):
            str_quote = ch
            i += 1
            continue
        if ch in "([{":
            depth += 1
            i += 1
            continue
        if ch in ")]}":
            depth -= 1
            i += 1
            continue
        if depth == 0 and (ch.isalpha() or ch == "_"):
            j = i + 1
            while j < n and (expr[j].isalnum() or expr[j] == "_"):
                j += 1
            tokens.append((expr[i:j].lower(), i, j))
            i = j
            continue
        i += 1
    return tokens


def extract_do_commands(expr: str) -> list[str]:
    """Extract statically verifiable command strings from arg1 of `[target, arg1] call AIC_fnc_do`.

    Inspects direct string literals, literal arrays before `select`, and
    `then` / `else` / `exitWith` value branches of `if`, while ignoring condition
    and comparison operands (e.g. `_t == "INF"`).
    """
    s = _unwrap_outer_parens(expr)
    if not s:
        return []

    lit = parse_sqf_string_literal(s)
    if lit is not None:
        return [lit]

    # Code block { ... }: inspect any `exitWith <rhs>` and the final non-empty statement
    if s.startswith("{") and s.endswith("}") and _pair_closes_at_end(s):
        stmts = [p for p in split_top_level_sqf(s[1:-1], ";") if p]
        cmds: list[str] = []
        for idx, stmt in enumerate(stmts):
            kws = _scan_top_level_keywords(stmt)
            ew = [k for k in kws if k[0] == "exitwith"]
            if ew:
                cmds.extend(extract_do_commands(stmt[ew[-1][2] :]))
            elif idx == len(stmts) - 1:
                cmds.extend(extract_do_commands(stmt))
        return cmds

    # Literal array [ ... ]
    if s.startswith("[") and s.endswith("]") and _pair_closes_at_end(s):
        cmds = []
        for elem in split_top_level_sqf(s[1:-1], ","):
            cmds.extend(extract_do_commands(elem))
        return cmds

    kws = _scan_top_level_keywords(s)

    # `if <cond> then <then_expr> [else <else_expr>]`
    if kws and kws[0][0] == "if":
        then_tok = next((k for k in kws[1:] if k[0] == "then"), None)
        if then_tok is not None:
            # Find matching `else` at same top-level `if` nesting
            if_depth = 0
            else_tok: tuple[str, int, int] | None = None
            for k in kws:
                if k[1] <= then_tok[1]:
                    continue
                if k[0] == "if":
                    if_depth += 1
                elif k[0] == "else":
                    if if_depth == 0:
                        else_tok = k
                        break
                    if_depth -= 1
            if else_tok is not None:
                then_part = s[then_tok[2] : else_tok[1]]
                else_part = s[else_tok[2] :]
                return extract_do_commands(then_part) + extract_do_commands(else_part)
            return extract_do_commands(s[then_tok[2] :])

    # `<lhs> select <rhs>`: only LHS can be a command list; RHS is index/condition
    select_toks = [k for k in kws if k[0] == "select"]
    if select_toks:
        last_sel = select_toks[-1]
        return extract_do_commands(s[: last_sel[1]])

    return []


def parse_cmd_table(repo: pathlib.Path) -> tuple[set[str], set[str], list[str]]:
    path = repo / "addons" / "main" / "functions" / "hc" / "fn_cmdTable.sqf"
    text = path.read_text(encoding="utf-8", errors="replace")
    co, nc, errs = lex_sqf(text, str(path.relative_to(repo)))
    cmds = {m.group(2) for m in re.finditer(r'\[\s*(["\'])([^"\']+)\1\s*,\s*\{', nc)}
    if not cmds:
        errs.append("fn_cmdTable.sqf: failed to parse any commands")
    unary_cmds: set[str] = set()
    um = re.search(r"\bprivate\s+_unaryCmds\s*=\s*\[", co)
    if um:
        close_idx = find_matching_close(co, um.end() - 1, "[", "]")
        if close_idx is not None:
            for item in split_top_level_sqf(nc[um.end() : close_idx], ","):
                val = parse_sqf_string_literal(item)
                if val is not None:
                    unary_cmds.add(val)
    if not unary_cmds:
        errs.append("fn_cmdTable.sqf: failed to parse _unaryCmds")
    return cmds, unary_cmds, errs


def parse_default_settings(repo: pathlib.Path) -> tuple[dict[str, str], list[str]]:
    path = repo / "addons" / "main" / "functions" / "core" / "fn_defaultSettings.sqf"
    text = path.read_text(encoding="utf-8", errors="replace")
    co, nc, errs = lex_sqf(text, str(path.relative_to(repo)))
    settings: dict[str, str] = {}
    m = re.search(r"\bcreateHashMapFromArray\s*\[", co)
    if m:
        close_idx = find_matching_close(co, m.end() - 1, "[", "]")
        if close_idx is not None:
            for item in split_top_level_sqf(nc[m.end() : close_idx], ","):
                inner = item.strip()
                if inner.startswith("[") and inner.endswith("]"):
                    pair = split_top_level_sqf(inner[1:-1], ",")
                    if len(pair) >= 2:
                        k = parse_sqf_string_literal(pair[0])
                        if k is not None:
                            settings[k] = pair[1].strip()
    if not settings:
        errs.append("fn_defaultSettings.sqf: failed to parse any default setting keys")
    return settings, errs


def _normalize_literal(raw: str) -> tuple[str, object] | None:
    s = raw.strip()
    if len(s) >= 2 and s[0] == s[-1] and s[0] in ('"', "'"):
        s = s[1:-1].strip()
    low = s.lower()
    if low == "true":
        return ("bool", True)
    if low == "false":
        return ("bool", False)
    try:
        return ("num", float(s))
    except ValueError:
        return ("str", s)


def _normalize_cfg_default(raw: str) -> tuple[str, object] | None:
    s = raw.strip()
    if len(s) >= 2 and s[0] == '"' and s[-1] == '"':
        s = s[1:-1].replace('""', '"')
    return _normalize_literal(s)


def _parse_module_cfg_attrs(
    veh_co: str, veh_nc: str, module_class: str
) -> tuple[dict[str, str], list[str]]:
    errors: list[str] = []
    cfg_attrs: dict[str, str] = {}
    class_stack: list[str | None] = []
    pending_class: str | None = None
    attr_block_start: dict[str, int] = {}
    for tok in re.finditer(r"\bclass\s+([A-Za-z_][A-Za-z0-9_]*)\b|[;{}]", veh_co):
        s = tok.group(0)
        if s == "{":
            if (
                len(class_stack) == 3
                and class_stack[0] == "CfgVehicles"
                and class_stack[1] == module_class
                and class_stack[2] == "Attributes"
                and pending_class is not None
                and pending_class != "ModuleDescription"
            ):
                attr_block_start[pending_class] = tok.start()
            class_stack.append(pending_class)
            pending_class = None
        elif s == ";":
            pending_class = None
        elif s == "}":
            if class_stack:
                class_stack.pop()
            pending_class = None
        else:
            pending_class = tok.group(1)

    for attr_name, start_brace in attr_block_start.items():
        end_brace = find_matching_close(veh_co, start_brace, "{", "}")
        if end_brace is None:
            continue
        body_co = veh_co[start_brace + 1 : end_brace]
        dm = re.search(r"\bdefaultValue\s*=\s*([^;]+);", body_co)
        if dm:
            raw_val = veh_nc[start_brace + 1 + dm.start(1) : start_brace + 1 + dm.end(1)]
            cfg_attrs[attr_name] = raw_val.strip()
        else:
            errors.append(f"CfgVehicles.hpp: {module_class} attribute `{attr_name}` missing defaultValue")

    if not cfg_attrs:
        errors.append(f"CfgVehicles.hpp: failed to parse any {module_class} attributes")
    return cfg_attrs, errors


def _parse_module_sqf_attrs(mod_co: str, mod_nc: str) -> dict[str, str]:
    mod_attrs: dict[str, str] = {}
    for m in re.finditer(r"\]\s*call\s+AIC_fnc_moduleAttr\b", mod_co):
        open_idx = find_matching_open(mod_co, m.start(), "[", "]")
        if open_idx is None:
            continue
        elems = split_top_level_sqf(mod_nc[open_idx + 1 : m.start()], ",")
        if len(elems) >= 3 and elems[0].strip() == "_logic":
            attr_name = parse_sqf_string_literal(elems[1])
            if attr_name is not None:
                mod_attrs[attr_name] = elems[2].strip()
    return mod_attrs


def check_module_attributes(repo: pathlib.Path, default_settings: dict[str, str]) -> list[str]:
    errors: list[str] = []
    veh_path = repo / "addons" / "main" / "CfgVehicles.hpp"
    mod_path = repo / "addons" / "main" / "functions" / "core" / "fn_moduleCommander.sqf"
    obj_path = repo / "addons" / "main" / "functions" / "core" / "fn_moduleObjective.sqf"
    veh_text = veh_path.read_text(encoding="utf-8", errors="replace")
    veh_co, veh_nc, lex_errs = lex_sqf(veh_text, str(veh_path.relative_to(repo)))
    errors.extend(lex_errs)

    cfg_attrs, cfg_errs = _parse_module_cfg_attrs(veh_co, veh_nc, "AIC_ModuleCommander")
    errors.extend(cfg_errs)
    if cfg_attrs:
        mod_text = mod_path.read_text(encoding="utf-8", errors="replace")
        mod_co, mod_nc, mod_lex_errs = lex_sqf(mod_text, str(mod_path.relative_to(repo)))
        errors.extend(mod_lex_errs)

        mod_attrs = _parse_module_sqf_attrs(mod_co, mod_nc)
        for missing in sorted(set(cfg_attrs) - set(mod_attrs)):
            errors.append(
                f"CfgVehicles.hpp: AIC_ModuleCommander attribute `{missing}` is not read by fn_moduleCommander.sqf"
            )
        for extra in sorted(set(mod_attrs) - set(cfg_attrs)):
            errors.append(
                f"fn_moduleCommander.sqf: reads attribute `{extra}` missing from CfgVehicles.hpp AIC_ModuleCommander"
            )

        # Default parity: CfgVehicles.hpp vs fn_moduleCommander.sqf fallback vs fn_defaultSettings.sqf
        sm = re.search(r"\bprivate\s+_settings\s*=\s*createHashMapFromArray\s*\[", mod_co)
        if sm:
            close_idx = find_matching_close(mod_co, sm.end() - 1, "[", "]")
            if close_idx is not None:
                for item in split_top_level_sqf(mod_nc[sm.end() : close_idx], ","):
                    inner = item.strip()
                    if not (inner.startswith("[") and inner.endswith("]")):
                        continue
                    pair = split_top_level_sqf(inner[1:-1], ",")
                    if len(pair) < 2:
                        continue
                    setting_key = parse_sqf_string_literal(pair[0])
                    if setting_key is None:
                        continue
                    am = re.search(r"\]\s*call\s+AIC_fnc_moduleAttr\b", pair[1])
                    if not am:
                        continue
                    a_open = find_matching_open(pair[1], am.start(), "[", "]")
                    if a_open is None:
                        continue
                    ae = split_top_level_sqf(pair[1][a_open + 1 : am.start()], ",")
                    if len(ae) < 3:
                        continue
                    attr_name = parse_sqf_string_literal(ae[1])
                    if attr_name is None or attr_name not in cfg_attrs:
                        continue
                    cfg_norm = _normalize_cfg_default(cfg_attrs[attr_name])
                    mod_norm = _normalize_literal(ae[2])
                    if cfg_norm != mod_norm:
                        errors.append(
                            f"fn_moduleCommander.sqf: default for `{attr_name}` ({ae[2].strip()}) "
                            f"does not match CfgVehicles.hpp ({cfg_attrs[attr_name]})"
                        )
                    if setting_key not in default_settings:
                        errors.append(
                            f"fn_moduleCommander.sqf: setting `{setting_key}` (attr `{attr_name}`) missing from fn_defaultSettings.sqf"
                        )
                    else:
                        def_norm = _normalize_literal(default_settings[setting_key])
                        if cfg_norm != def_norm:
                            errors.append(
                                f"CfgVehicles.hpp: default for `{attr_name}` ({cfg_attrs[attr_name]}) "
                                f"does not match fn_defaultSettings.sqf `{setting_key}` ({default_settings[setting_key]})"
                            )

    obj_cfg_attrs, obj_cfg_errs = _parse_module_cfg_attrs(veh_co, veh_nc, "AIC_ModuleObjective")
    errors.extend(obj_cfg_errs)
    if obj_cfg_attrs:
        obj_text = obj_path.read_text(encoding="utf-8", errors="replace")
        obj_co, obj_nc, obj_lex_errs = lex_sqf(obj_text, str(obj_path.relative_to(repo)))
        errors.extend(obj_lex_errs)

        obj_mod_attrs = _parse_module_sqf_attrs(obj_co, obj_nc)
        for missing in sorted(set(obj_cfg_attrs) - set(obj_mod_attrs)):
            errors.append(
                f"CfgVehicles.hpp: AIC_ModuleObjective attribute `{missing}` is not read by fn_moduleObjective.sqf"
            )
        for extra in sorted(set(obj_mod_attrs) - set(obj_cfg_attrs)):
            errors.append(
                f"fn_moduleObjective.sqf: reads attribute `{extra}` missing from CfgVehicles.hpp AIC_ModuleObjective"
            )
        for attr_name in sorted(set(obj_cfg_attrs) & set(obj_mod_attrs)):
            cfg_norm = _normalize_cfg_default(obj_cfg_attrs[attr_name])
            mod_norm = _normalize_literal(obj_mod_attrs[attr_name])
            if cfg_norm != mod_norm:
                errors.append(
                    f"fn_moduleObjective.sqf: default for `{attr_name}` ({obj_mod_attrs[attr_name]}) "
                    f"does not match CfgVehicles.hpp ({obj_cfg_attrs[attr_name]})"
                )
    return errors



def check_script_component_hygiene(repo: pathlib.Path) -> list[str]:
    errors: list[str] = []
    sc_path = repo / "addons" / "main" / "script_component.hpp"
    sc_text = sc_path.read_text(encoding="utf-8", errors="replace")
    _, sc_nc, sc_errs = lex_sqf(sc_text, str(sc_path.relative_to(repo)))
    errors.extend(sc_errs)

    defined: dict[str, int] = {}
    for m in re.finditer(r"^[ \t]*#define[ \t]+(AIC_[A-Za-z0-9_]+)\b", sc_nc, re.MULTILINE):
        name = m.group(1)
        ln = sc_nc.count("\n", 0, m.start()) + 1
        if name in defined:
            errors.append(
                f"addons/main/script_component.hpp:{ln}: duplicate #define `{name}` (first at line {defined[name]})"
            )
        else:
            defined[name] = ln

    used: set[str] = set()
    scan_files = sorted(
        p
        for root in (repo / "addons", repo / "tests")
        for p in root.rglob("*")
        if p.is_file() and p.suffix.lower() in (".sqf", ".hpp", ".cpp") and p.resolve() != sc_path.resolve()
    )
    for path in scan_files:
        rel = path.relative_to(repo).as_posix()
        text = path.read_text(encoding="utf-8", errors="replace")
        co, nc, _ = lex_sqf(text, rel)
        for m in re.finditer(r"^[ \t]*#define[ \t]+(AIC_[A-Za-z0-9_]+)\b", nc, re.MULTILINE):
            ln = nc.count("\n", 0, m.start()) + 1
            errors.append(f"{rel}:{ln}: #define `{m.group(1)}` must live in addons/main/script_component.hpp")
        includes_sc = re.search(r'^[ \t]*#include[ \t]+"[^"]*script_component\.hpp"', nc, re.MULTILINE)
        for m in re.finditer(r"\b(AIC_[A-Za-z0-9_]+)\b", co):
            used.add(m.group(1))
            if path.suffix.lower() == ".sqf" and m.group(1) in defined and not includes_sc:
                ln = co.count("\n", 0, m.start()) + 1
                errors.append(f"{rel}:{ln}: macro `{m.group(1)}` used without #include of script_component.hpp")
            # a constant nobody defines is an undefined variable in the game
            if rel.startswith("addons/") and path.suffix.lower() == ".sqf" and re.fullmatch(r"AIC_[A-Z0-9_]+", m.group(1)) and m.group(1) not in defined:
                ln = co.count("\n", 0, m.start()) + 1
                errors.append(f"{rel}:{ln}: constant `{m.group(1)}` is not defined in script_component.hpp")
        for m in re.finditer(r"^[ \t]*#(?:if|ifdef|ifndef|elif)\b(.*)$", nc, re.MULTILINE):
            for um in re.finditer(r"\b(AIC_[A-Za-z0-9_]+)\b", m.group(1)):
                used.add(um.group(1))

    for name, ln in sorted(defined.items(), key=lambda kv: kv[1]):
        if name not in used:
            errors.append(f"addons/main/script_component.hpp:{ln}: unused macro `{name}`")
    return errors


def check_aic_ns_and_versions(repo: pathlib.Path) -> list[str]:
    errors: list[str] = []
    contract_path = repo / "CONTRACT.md"
    if not contract_path.exists():
        errors.append("CONTRACT.md: missing")
    else:
        ctext = contract_path.read_text(encoding="utf-8", errors="replace")
        start = ctext.find("Keys of `AIC_ns`:")
        end = ctext.find("## Shared constants", start if start >= 0 else 0)
        if start < 0 or end < 0:
            errors.append("CONTRACT.md: could not locate `Keys of AIC_ns:` table section")
        else:
            ns_section = ctext[start:end]
            doc_keys: set[str] = set()
            for line in ns_section.splitlines():
                stripped = line.strip()
                if stripped.startswith("|"):
                    cells = stripped.split("|")
                    if len(cells) >= 3:
                        first_col = cells[1].strip()
                        if first_col in ("Key", "") or set(first_col) <= {"-", ":", " "}:
                            continue
                        doc_keys.update(re.findall(r'`"([A-Za-z_][A-Za-z0-9_]*)"`', first_col))
            used_keys: dict[str, str] = {}
            for root in (repo / "addons", repo / "tests"):
                for path in sorted(root.rglob("*.sqf")):
                    rel = path.relative_to(repo).as_posix()
                    _, nc, _ = lex_sqf(path.read_text(encoding="utf-8", errors="replace"), rel)
                    for m in re.finditer(
                        r'\bAIC_ns\s+(?:get|getOrDefault|set|deleteAt)\s*\[\s*(["\'])([^"\']+)\1', nc
                    ):
                        used_keys.setdefault(m.group(2), f"{rel}:{nc.count(chr(10), 0, m.start()) + 1}")
                    for m in re.finditer(r'\bAIC_ns\s+(?:get|deleteAt)\s+(["\'])([^"\']+)\1', nc):
                        used_keys.setdefault(m.group(2), f"{rel}:{nc.count(chr(10), 0, m.start()) + 1}")
                    for m in re.finditer(r'(["\'])([^"\']+)\1\s+in\s+AIC_ns\b', nc):
                        used_keys.setdefault(m.group(2), f"{rel}:{nc.count(chr(10), 0, m.start()) + 1}")
            for key, where in sorted(used_keys.items()):
                if key not in doc_keys:
                    errors.append(f"{where}: AIC_ns key `{key}` is not documented in CONTRACT.md `Keys of AIC_ns:` table")

    # Version parity across .hemtt/project.toml, fn_preInit.sqf, and extension/aic_jev/Cargo.toml
    versions: dict[str, str] = {}
    proj_path = repo / ".hemtt" / "project.toml"
    if proj_path.exists():
        pt = proj_path.read_text(encoding="utf-8", errors="replace")
        vm = re.search(r"\[version\](.*?)(?:\n\[|\Z)", pt, re.DOTALL)
        if vm:
            blk = vm.group(1)
            maj = re.search(r"(?m)^\s*major\s*=\s*(\d+)\s*$", blk)
            mnr = re.search(r"(?m)^\s*minor\s*=\s*(\d+)\s*$", blk)
            pat = re.search(r"(?m)^\s*patch\s*=\s*(\d+)\s*$", blk)
            if maj and mnr and pat:
                versions[".hemtt/project.toml"] = f"{maj.group(1)}.{mnr.group(1)}.{pat.group(1)}"
    if ".hemtt/project.toml" not in versions:
        errors.append(".hemtt/project.toml: failed to parse [version] major.minor.patch")

    preinit_path = repo / "addons" / "main" / "functions" / "core" / "fn_preInit.sqf"
    if preinit_path.exists():
        pit = preinit_path.read_text(encoding="utf-8", errors="replace")
        pm = re.search(r'AIC_ns\s+set\s+\[\s*"version"\s*,\s*"([^"]+)"\s*\]', pit)
        if pm:
            versions["addons/main/functions/core/fn_preInit.sqf"] = pm.group(1)
    if "addons/main/functions/core/fn_preInit.sqf" not in versions:
        errors.append("addons/main/functions/core/fn_preInit.sqf: failed to parse AIC_ns version")

    cargo_path = repo / "extension" / "aic_jev" / "Cargo.toml"
    if cargo_path.exists():
        ct = cargo_path.read_text(encoding="utf-8", errors="replace")
        cm = re.search(r"\[package\](.*?)(?:\n\[|\Z)", ct, re.DOTALL)
        if cm:
            vm = re.search(r'(?m)^\s*version\s*=\s*"([^"]+)"\s*$', cm.group(1))
            if vm:
                versions["extension/aic_jev/Cargo.toml"] = vm.group(1)
    if "extension/aic_jev/Cargo.toml" not in versions:
        errors.append("extension/aic_jev/Cargo.toml: failed to parse [package] version")

    if len(set(versions.values())) > 1:
        summary = ", ".join(f"{k}={v}" for k, v in sorted(versions.items()))
        errors.append(f"Version mismatch across project files: {summary}")
    return errors


def check_jev_clock_hygiene(rel: str, code_only: str, nc: str) -> list[str]:
    """Forbid bare `time` (direct or via local var) combined with diag_tickTime-stamped keys in jev/ files."""
    errors: list[str] = []
    tick_keys_re = re.compile(
        r'["\'](?:probeTime|failLogTime|_time|_asked|adviceTime|lastEnemyPow|askTimes|lastAdviceAsked)["\']'
    )
    pending_time_re = re.compile(r'["\']time["\']')
    pending_ctx_re = re.compile(r"\b(?:_pending|pending|_req)\b")
    bare_time_re = re.compile(r"(?<![A-Za-z0-9_])time(?![A-Za-z0-9_])")
    diag_tick_re = re.compile(r"\bdiag_tickTime\b")
    assign_re = re.compile(r"^\s*(private\s+)?(_[A-Za-z0-9_]+)\s*=(?!=)\s*(.*)$", re.DOTALL)
    cmp_bool_re = re.compile(r"(?:==|!=|<=|>=|<|>|&&|\|\||\bisEqualTo\b|\bisNotEqualTo\b|\bisEqualType\b)")
    arith_term_re = re.compile(
        r"^[+-]?(?:[0-9]+(?:\.[0-9]+)?(?:e[+-]?[0-9]+)?|[A-Za-z_][A-Za-z0-9_]*)$", re.IGNORECASE
    )
    ident_re = re.compile(r"(?<![A-Za-z0-9_])(_[A-Za-z0-9_]+)(?![A-Za-z0-9_])")
    pending_vars: set[str] = set()

    def _has_tick_key(s_nc: str) -> str | None:
        m = tick_keys_re.search(s_nc)
        if m:
            return m.group(0)
        if pending_time_re.search(s_nc):
            if pending_ctx_re.search(s_nc):
                return '"time" (pending)'
            if pending_vars and any(im.group(1).lower() in pending_vars for im in ident_re.finditer(s_nc)):
                return '"time" (pending)'
        return None

    def _unwrap_paren_span(s: str, start: int, end: int) -> tuple[int, int]:
        while start < end and s[start].isspace():
            start += 1
        while end > start and s[end - 1].isspace():
            end -= 1
        while end - start >= 2 and s[start] == "(" and s[end - 1] == ")":
            depth = 0
            wraps = True
            for idx in range(start, end):
                ch = s[idx]
                if ch == "(":
                    depth += 1
                elif ch == ")":
                    depth -= 1
                    if depth == 0 and idx < end - 1:
                        wraps = False
                        break
            if wraps and depth == 0:
                start += 1
                end -= 1
                while start < end and s[start].isspace():
                    start += 1
                while end > start and s[end - 1].isspace():
                    end -= 1
            else:
                break
        return start, end

    def _split_top_level_add_sub_spans(s: str, start: int, end: int) -> list[tuple[int, int]] | None:
        spans: list[tuple[int, int]] = []
        depth = 0
        seg_start = start
        for idx in range(start, end):
            ch = s[idx]
            if ch in "([{":
                depth += 1
            elif ch in ")]}":
                depth -= 1
                if depth < 0:
                    return None
            elif depth == 0 and ch in "+-":
                prev = s[start:idx].rstrip()
                if not prev:
                    continue
                if re.search(r"(?<![A-Za-z0-9_])(?:\d+(?:\.\d*)?|\.\d+)e$", prev, re.IGNORECASE):
                    continue
                if prev[-1] in "+-*/%":
                    continue
                spans.append((seg_start, idx))
                seg_start = idx + 1
        if depth != 0:
            return None
        spans.append((seg_start, end))
        return spans

    time_vars: set[str] = set()
    tick_vars: set[str] = set()
    tick_array_pred_re = re.compile(
        r"(?<![A-Za-z0-9_])(_[A-Za-z0-9_]+)\s+(?:select|findIf|count|apply)\s*$", re.IGNORECASE
    )
    # Stack of (private_shadows, conditionally_cleared_bits, pending_shadows, pending_cond_cleared) per `{ ... }` block
    scope_frames: list[
        tuple[
            dict[str, tuple[bool, bool]],
            dict[str, tuple[bool, bool]],
            dict[str, bool],
            set[str],
        ]
    ] = [({}, {}, {}, set())]

    def _set_var_state(
        var_low: str, is_private: bool, is_time: bool, is_tick: bool, is_pending: bool = False
    ) -> None:
        shadowed, cond_cleared, p_shadowed, p_cond_cleared = scope_frames[-1]
        was_time = var_low in time_vars
        was_tick = var_low in tick_vars
        was_pend = var_low in pending_vars
        if is_private:
            if var_low not in shadowed:
                shadowed[var_low] = (was_time, was_tick)
            if var_low not in p_shadowed:
                p_shadowed[var_low] = was_pend
        elif len(scope_frames) > 1:
            if var_low not in shadowed:
                cleared_t = was_time and not is_time
                cleared_k = was_tick and not is_tick
                if cleared_t or cleared_k:
                    prev_t, prev_k = cond_cleared.get(var_low, (False, False))
                    cond_cleared[var_low] = (prev_t or cleared_t, prev_k or cleared_k)
            if var_low not in p_shadowed and was_pend and not is_pending:
                p_cond_cleared.add(var_low)
        if is_time:
            time_vars.add(var_low)
        else:
            time_vars.discard(var_low)
        if is_tick:
            tick_vars.add(var_low)
        else:
            tick_vars.discard(var_low)
        if is_pending:
            pending_vars.add(var_low)
        else:
            pending_vars.discard(var_low)

    # Check per statement separated by top-level ';', '{', '}'
    stmt_start = 0
    for i, ch in enumerate(code_only):
        if ch not in (";", "{", "}") and i != len(code_only) - 1:
            continue
        end = i + 1 if i == len(code_only) - 1 and ch not in (";", "{", "}") else i
        stmt_co = code_only[stmt_start:end]
        stmt_nc = nc[stmt_start:end]
        am = assign_re.match(stmt_co)

        time_match = bare_time_re.search(stmt_co)
        tainted_time_match = None
        if not time_match and time_vars:
            for im in ident_re.finditer(stmt_co):
                if im.group(1).lower() in time_vars:
                    if am and im.start() == am.start(2):
                        continue
                    tainted_time_match = im
                    break

        src_match = time_match or tainted_time_match
        if src_match is not None:
            bad_key = _has_tick_key(stmt_nc)
            bad_tick_var = None
            if not bad_key and tick_vars:
                for im in ident_re.finditer(stmt_co):
                    if im.group(1).lower() in tick_vars:
                        if am and im.start() == am.start(2):
                            continue
                        if im.start() == src_match.start():
                            continue
                        bad_tick_var = im.group(1)
                        break
            if bad_key or bad_tick_var:
                ln = code_only.count("\n", 0, stmt_start + src_match.start()) + 1
                what = "bare `time`" if time_match else f"`time`-derived `{src_match.group(1)}`"
                target = (
                    f"diag_tickTime-stamped key {bad_key}"
                    if bad_key
                    else f"diag_tickTime-derived `{bad_tick_var}`"
                )
                errors.append(f"{rel}:{ln}: {what} used with {target} (use `diag_tickTime`)")

        if am is not None:
            is_priv = bool(am.group(1))
            var_low = am.group(2).lower()
            rhs_s, rhs_e = _unwrap_paren_span(stmt_co, am.start(3), am.end(3))
            rhs_co = stmt_co[rhs_s:rhs_e]
            rhs_nc = stmt_nc[rhs_s:rhs_e]

            rhs_is_pending = bool(
                re.search(r"\b(?:_pending|pending)\s+(?:get|getOrDefault)\b", rhs_co, re.IGNORECASE)
            )
            rhs_is_time = False
            rhs_is_tick = False
            if not cmp_bool_re.search(rhs_co):
                spans = _split_top_level_add_sub_spans(stmt_co, rhs_s, rhs_e)
                if spans and len(spans) == 1:
                    if bare_time_re.fullmatch(rhs_co) or rhs_co.lower() in time_vars:
                        rhs_is_time = True
                    elif diag_tick_re.fullmatch(rhs_co) or rhs_co.lower() in tick_vars:
                        rhs_is_tick = True
                    elif _has_tick_key(rhs_nc) and re.search(r"\b(?:get|getOrDefault)\b", rhs_co):
                        rhs_is_tick = True
                elif spans and len(spans) > 1:
                    time_hits = 0
                    tick_hits = 0
                    all_simple = True
                    for ts, te in spans:
                        us, ue = _unwrap_paren_span(stmt_co, ts, te)
                        t_co = stmt_co[us:ue]
                        t_nc = stmt_nc[us:ue]
                        if not t_co:
                            all_simple = False
                            break
                        if bare_time_re.fullmatch(t_co) or t_co.lower() in time_vars:
                            time_hits += 1
                        elif (
                            diag_tick_re.fullmatch(t_co)
                            or t_co.lower() in tick_vars
                            or (_has_tick_key(t_nc) and re.search(r"\b(?:get|getOrDefault)\b", t_co))
                        ):
                            tick_hits += 1
                        elif not arith_term_re.fullmatch(t_co):
                            all_simple = False
                            break
                    if all_simple:
                        if time_hits == 1 and tick_hits == 0:
                            rhs_is_time = True
                        elif tick_hits == 1 and time_hits == 0:
                            rhs_is_tick = True
            _set_var_state(var_low, is_priv, rhs_is_time, rhs_is_tick, rhs_is_pending)

        if ch == "{":
            scope_frames.append(({}, {}, {}, set()))
            pm = tick_array_pred_re.search(stmt_co)
            if pm and pm.group(1).lower() in tick_vars:
                _set_var_state("_x", True, False, True, False)
        elif ch == "}" and len(scope_frames) > 1:
            shadowed, cond_cleared, p_shadowed, p_cond_cleared = scope_frames.pop()
            for var_low, (rest_t, rest_k) in cond_cleared.items():
                if rest_t:
                    time_vars.add(var_low)
                if rest_k:
                    tick_vars.add(var_low)
            for var_low, (was_time, was_tick) in shadowed.items():
                if was_time:
                    time_vars.add(var_low)
                else:
                    time_vars.discard(var_low)
                if was_tick:
                    tick_vars.add(var_low)
                else:
                    tick_vars.discard(var_low)
            for var_low in p_cond_cleared:
                pending_vars.add(var_low)
            for var_low, was_pend in p_shadowed.items():
                if was_pend:
                    pending_vars.add(var_low)
                else:
                    pending_vars.discard(var_low)

        stmt_start = i + 1
    return errors


def parse_cfg_remote_exec(repo: pathlib.Path) -> tuple[set[str], list[str]]:
    path = repo / "addons" / "main" / "config.cpp"
    text = path.read_text(encoding="utf-8", errors="replace")
    co, _, errs = lex_sqf(text, str(path.relative_to(repo)))
    re_funcs_low: dict[str, str] = {}
    class_stack: list[str | None] = []
    pending_class: str | None = None
    for tok in re.finditer(r"\bclass\s+([A-Za-z_][A-Za-z0-9_]*)\b|[;{}]", co):
        s = tok.group(0)
        if s == "{":
            if len(class_stack) == 2 and class_stack[0] == "CfgRemoteExec" and pending_class is not None:
                low = pending_class.lower()
                if class_stack[1] == "Functions":
                    if low in re_funcs_low:
                        errs.append(
                            f"addons/main/config.cpp: duplicate CfgRemoteExec >> Functions entry "
                            f"`{pending_class}` (conflicts with `{re_funcs_low[low]}`)"
                        )
                    else:
                        re_funcs_low[low] = pending_class
                elif class_stack[1] == "Commands":
                    errs.append(
                        f"addons/main/config.cpp: CfgRemoteExec >> Commands opens `{pending_class}` to every client (AIC sends commands from the server only; no entry needed)"
                    )
            class_stack.append(pending_class)
            pending_class = None
        elif s == ";":
            pending_class = None
        elif s == "}":
            if class_stack:
                class_stack.pop()
            pending_class = None
        else:
            pending_class = tok.group(1)
    for fn in sorted(re_funcs_low.values()):
        if "_fnc_" not in fn.lower():
            errs.append(f"addons/main/config.cpp: CfgRemoteExec >> Functions entry `{fn}` does not look like a function (`_fnc_`)")
    targets = set(re_funcs_low.values())
    if not targets:
        errs.append("addons/main/config.cpp: failed to parse any CfgRemoteExec entries")
    return targets, errs


def _collect_brace_spans(code_only: str) -> list[tuple[int, int]]:
    """Return all matched (open_idx, close_idx) brace spans in code_only."""
    stack: list[int] = []
    spans: list[tuple[int, int]] = []
    for i, ch in enumerate(code_only):
        if ch == "{":
            stack.append(i)
        elif ch == "}":
            if stack:
                spans.append((stack.pop(), i))
    return spans


def check_sqf_files(
    repo: pathlib.Path,
    cmd_table: set[str],
    unary_cmds: set[str],
    registered_fns: set[str],
    settings_keys: set[str],
    remote_exec_targets: set[str],
) -> tuple[list[str], list[str]]:
    errors: list[str] = []
    warnings: list[str] = []
    fn_root = repo / "addons" / "main" / "functions"
    jev_root = fn_root / "jev"
    addons_root = repo / "addons"
    cmd_table_rel = "addons/main/functions/hc/fn_cmdTable.sqf"
    used_remote_exec_targets: set[str] = set()

    sqf_files = sorted(list((repo / "addons").rglob("*.sqf")) + list((repo / "tests").rglob("*.sqf")))
    for path in sqf_files:
        rel = path.relative_to(repo).as_posix()
        text = path.read_text(encoding="utf-8", errors="replace")
        code_only, nc, lex_errs = lex_sqf(text, rel)
        errors.extend(lex_errs)

        # 1) _this select outside fn_cmdTable.sqf
        if rel != cmd_table_rel:
            for m in re.finditer(r"\b_this\s+select\b", code_only):
                ln = code_only.count("\n", 0, m.start()) + 1
                errors.append(f"{rel}:{ln}: forbidden `_this select` outside fn_cmdTable.sqf (use `params`)")

        # 2) execVM
        for m in re.finditer(r"\bexecVM\b", code_only):
            ln = code_only.count("\n", 0, m.start()) + 1
            errors.append(f"{rel}:{ln}: forbidden `execVM` (use CfgFunctions)")

        # 3) 0 = prefix
        for m in re.finditer(r"(?:^|[;{\n]|\b(?:then|else|do)\b)[ \t]*0[ \t]*=(?!=)", code_only):
            ln = code_only.count("\n", 0, m.end()) + 1
            errors.append(f"{rel}:{ln}: forbidden `0 = ` assignment prefix")

        # 4) Unprivated locals (scope-aware)
        unpriv = find_unprivated_locals(code_only, nc)
        for low, ln in sorted(unpriv.items(), key=lambda kv: kv[1]):
            errors.append(f"{rel}:{ln}: unprivated local assignment `{low}`")

        # 5) Function headers on addons/main/functions/**/fn_*.sqf
        if path.is_relative_to(fn_root) and path.name.startswith("fn_"):
            stripped = text.lstrip()
            if not stripped.startswith("/*"):
                errors.append(f"{rel}:1: missing standard /* ... */ function header")
            else:
                hdr_end = stripped.find("*/")
                hdr = stripped[: hdr_end + 2] if hdr_end >= 0 else stripped
                fn_name = f"AIC_fnc_{path.stem[3:]}"
                if fn_name not in hdr:
                    errors.append(f"{rel}:1: function header does not name {fn_name}")
                for kw in ("Description", "Parameters", "Returns", "Example"):
                    if kw.lower() not in hdr.lower():
                        errors.append(f"{rel}:1: function header missing `{kw}` section")
            errors.extend(check_header_parameters(rel, text, code_only))
            errors.extend(check_group_flags(rel, nc))
            errors.extend(check_stays(rel, nc))
            errors.extend(check_player_distance(rel, nc))

        # 6) AIC_fnc_do commands and literal "batch" op arrays vs cmdTable
        for m in re.finditer(r"\]\s*call\s+AIC_fnc_do\b", code_only):
            end = m.start()
            open_idx = find_matching_open(code_only, end, "[", "]")
            if open_idx is None:
                continue
            inner = nc[open_idx + 1 : end]
            elems = split_top_level_sqf(inner)
            if len(elems) < 2:
                continue
            arg1 = elems[1]
            ln = nc.count("\n", 0, m.start()) + 1
            for cmd in extract_do_commands(arg1):
                if cmd not in cmd_table:
                    errors.append(f"{rel}:{ln}: AIC_fnc_do command `{cmd}` is not in fn_cmdTable.sqf")
                elif len(elems) == 2 and cmd not in unary_cmds:
                    errors.append(f"{rel}:{ln}: AIC_fnc_do binary command `{cmd}` is missing its argument")
            if parse_sqf_string_literal(arg1) == "batch" and len(elems) >= 3:
                ops_expr = _unwrap_outer_parens(elems[2])
                if ops_expr.startswith("[") and ops_expr.endswith("]") and _pair_closes_at_end(ops_expr):
                    for op in split_top_level_sqf(ops_expr[1:-1], ","):
                        op_s = _unwrap_outer_parens(op)
                        if not (op_s.startswith("[") and op_s.endswith("]") and _pair_closes_at_end(op_s)):
                            continue
                        parts = split_top_level_sqf(op_s[1:-1], ",")
                        if not parts:
                            continue
                        bcmd = parse_sqf_string_literal(parts[0])
                        if bcmd is None:
                            continue
                        if bcmd == "batch":
                            errors.append(f"{rel}:{ln}: nested `batch` command inside AIC_fnc_do batch ops")
                        elif bcmd not in cmd_table:
                            errors.append(f"{rel}:{ln}: AIC_fnc_do batch command `{bcmd}` is not in fn_cmdTable.sqf")
                        elif len(parts) < 2 and bcmd not in unary_cmds:
                            errors.append(f"{rel}:{ln}: AIC_fnc_do batch binary command `{bcmd}` is missing its argument")

        # 7) Every AIC_fnc_<name> identifier referenced exists in CfgFunctions.hpp
        for m in re.finditer(r"\bAIC_fnc_([A-Za-z0-9_]+)\b", code_only):
            fn = m.group(1)
            if fn not in registered_fns:
                ln = code_only.count("\n", 0, m.start()) + 1
                errors.append(f"{rel}:{ln}: unknown function `AIC_fnc_{fn}` (not in CfgFunctions.hpp)")
        for m in re.finditer(r"\bisNil\s*([\"'])AIC_fnc_([A-Za-z0-9_]+)\1", nc):
            fn = m.group(2)
            if fn not in registered_fns:
                ln = nc.count("\n", 0, m.start()) + 1
                errors.append(f"{rel}:{ln}: unknown function `AIC_fnc_{fn}` in isNil (not in CfgFunctions.hpp)")

        # 8) Every string-literal setting key passed to AIC_fnc_getSetting exists in fn_defaultSettings.sqf
        for m in re.finditer(r"\]\s*call\s+AIC_fnc_getSetting\b", code_only):
            end = m.start()
            open_idx = find_matching_open(code_only, end, "[", "]")
            if open_idx is None:
                continue
            inner = nc[open_idx + 1 : end]
            elems = split_top_level_sqf(inner)
            if len(elems) < 2:
                continue
            key = parse_sqf_string_literal(elems[1])
            if key is not None and key not in settings_keys:
                ln = nc.count("\n", 0, m.start()) + 1
                errors.append(f"{rel}:{ln}: unknown setting key `{key}` in AIC_fnc_getSetting (not in fn_defaultSettings.sqf)")

        # 9) Every string-literal function in remoteExec/remoteExecCall in addons/ exists in CfgRemoteExec (commands: server only, no entry)
        if path.is_relative_to(addons_root):
            for m in re.finditer(r"\b(?:remoteExec|remoteExecCall)\s*\[", code_only):
                close_idx = find_matching_close(code_only, m.end() - 1, "[", "]")
                if close_idx is None:
                    continue
                inner = nc[m.end() : close_idx]
                elems = split_top_level_sqf(inner)
                if not elems:
                    continue
                target = parse_sqf_string_literal(elems[0])
                if target is not None:
                    used_remote_exec_targets.add(target)
                    if "_fnc_" in target and target not in remote_exec_targets:
                        ln = nc.count("\n", 0, m.start()) + 1
                        errors.append(
                            f"{rel}:{ln}: remoteExec target `{target}` is not whitelisted in CfgRemoteExec (addons/main/config.cpp)"
                        )
            for m in re.finditer(r"\b(?:remoteExec|remoteExecCall)\s+([\"'])", code_only):
                target = parse_leading_sqf_string(nc[m.start(1) :])
                if target is not None:
                    used_remote_exec_targets.add(target)
                    if "_fnc_" in target and target not in remote_exec_targets:
                        ln = nc.count("\n", 0, m.start()) + 1
                        errors.append(
                            f"{rel}:{ln}: remoteExec target `{target}` is not whitelisted in CfgRemoteExec (addons/main/config.cpp)"
                        )

        # 10) Every #include in addons/main/functions/**/*.sqf uses \z\aic\addons\main\
        if path.is_relative_to(fn_root):
            for m in re.finditer(r"^[ \t]*#include\b(.*)$", nc, re.MULTILINE):
                if "\\z\\aic\\addons\\main\\" not in m.group(1):
                    ln = nc.count("\n", 0, m.start()) + 1
                    errors.append(
                        f"{rel}:{ln}: #include must use PBO prefix `\\z\\aic\\addons\\main\\` (got `{m.group(0).strip()}`)"
                    )

        # 11) jev/ clock hygiene (and t_jev.sqf)
        if path.is_relative_to(jev_root) or path.name == "t_jev.sqf":
            errors.extend(check_jev_clock_hygiene(rel, code_only, nc))

        # 12) Nonexistent getAmmoOnPylon typo (Arma 3 command is ammoOnPylon; comments and string literals excluded)
        for m in re.finditer(r"\bgetAmmoOnPylon\b", code_only, re.IGNORECASE):
            ln = code_only.count("\n", 0, m.start()) + 1
            errors.append(f"{rel}:{ln}: nonexistent command `getAmmoOnPylon` (use `ammoOnPylon`)")

        # 13) Literal findEmptyPosition maxDistance > 50 m (BI Wiki stall warning)
        for m in re.finditer(r"\bfindEmptyPosition\s*\[", code_only, re.IGNORECASE):
            close_idx = find_matching_close(code_only, m.end() - 1, "[", "]")
            if close_idx is None:
                continue
            elems = split_top_level_sqf(code_only[m.end() : close_idx], ",")
            if len(elems) < 2:
                continue
            max_dist_expr = _unwrap_outer_parens(elems[1])
            if re.fullmatch(r"[+-]?(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][+-]?\d+)?", max_dist_expr):
                max_dist = float(max_dist_expr)
                if max_dist > 50.0:
                    ln = code_only.count("\n", 0, m.start()) + 1
                    msg = f"{rel}:{ln}: `findEmptyPosition` literal radius {max_dist_expr} m > 50 m (BI Wiki stall risk; prefer `isFlatEmpty`)"
                    if path.is_relative_to(addons_root):
                        errors.append(msg)
                    else:
                        warnings.append(msg)

        brace_spans = _collect_brace_spans(code_only)

        # 21) _forEachIndex used outside any forEach block
        for m in re.finditer(r"\b_forEachIndex\b", code_only, re.IGNORECASE):
            pos = m.start()
            ln = code_only.count("\n", 0, pos) + 1
            enc = [(s, e) for (s, e) in brace_spans if s < pos < e]
            enc.sort(key=lambda sp: sp[1] - sp[0])
            ok = False
            for s, e in enc:
                after = code_only[e + 1 :].lstrip()
                before = code_only[:s].rstrip()
                if re.match(r"^(?:forEach|forEachReversed)\b", after, re.IGNORECASE):
                    ok = True
                    break
                if re.match(r"^count\b", after, re.IGNORECASE):
                    errors.append(
                        f"{rel}:{ln}: `_forEachIndex` used inside `count` block (only defined in `forEach`)"
                    )
                    ok = True
                    break
                bm = re.search(r"\b(apply|select|findIf)$", before, re.IGNORECASE)
                if bm:
                    errors.append(
                        f"{rel}:{ln}: `_forEachIndex` used inside `{bm.group(1)}` block (only defined in `forEach`)"
                    )
                    ok = True
                    break
                is_eh = False
                if before.endswith(","):
                    ob = _find_enclosing_open_bracket(code_only, s)
                    if ob is not None and re.search(
                        r"\b(?:addEventHandler|addMissionEventHandler|addMPEventHandler)$",
                        code_only[:ob].rstrip()[-40:],
                        re.IGNORECASE,
                    ):
                        is_eh = True
                if before.endswith("=") or re.search(r"\bspawn$", before, re.IGNORECASE) or is_eh:
                    break
            if not ok:
                errors.append(f"{rel}:{ln}: `_forEachIndex` used outside any `forEach` block")

        # 22) Terminal exitWith inside a then/else block
        for m in re.finditer(r"\bexitWith\s*\{", code_only, re.IGNORECASE):
            ew_close = find_matching_close(code_only, m.end() - 1, "{", "}")
            if ew_close is None:
                continue
            pos = m.start()
            enc = [(s, e) for (s, e) in brace_spans if s < pos < e]
            if not enc:
                continue
            s0, e0 = min(enc, key=lambda sp: sp[1] - sp[0])
            if re.search(r"\b(?:then|else)$", code_only[:s0].rstrip(), re.IGNORECASE):
                if code_only[ew_close + 1 : e0].strip() in ("", ";"):
                    ln = code_only.count("\n", 0, pos) + 1
                    errors.append(
                        f"{rel}:{ln}: terminal `exitWith` inside `then`/`else` block does not exit outer scope (use `then` or restructure)"
                    )

        # 23) Direct write/grow mutation of a detached default container from getOrDefault
        for m in re.finditer(r"\bgetOrDefault\s*\[", code_only, re.IGNORECASE):
            cl = find_matching_close(code_only, m.end() - 1, "[", "]")
            if cl is None:
                continue
            elems = split_top_level_sqf(code_only[m.end() : cl], ",")
            if len(elems) < 2:
                continue
            if len(elems) >= 3 and _unwrap_outer_parens(elems[2]).strip().lower() == "true":
                continue
            if re.sub(r"\s+", "", _unwrap_outer_parens(elems[1])).lower() not in ("[]", "createhashmap"):
                continue
            # Locate start of the receiver expression immediately preceding getOrDefault
            k = m.start() - 1
            while k >= 0 and code_only[k].isspace():
                k -= 1
            recv_start = m.start()
            if k >= 0 and code_only[k] in ")]":
                close_ch = code_only[k]
                open_ch = "(" if close_ch == ")" else "["
                depth = 0
                for idx in range(k, -1, -1):
                    if code_only[idx] == close_ch:
                        depth += 1
                    elif code_only[idx] == open_ch:
                        depth -= 1
                        if depth == 0:
                            recv_start = idx
                            break
            else:
                while k >= 0 and (code_only[k].isalnum() or code_only[k] == "_"):
                    k -= 1
                recv_start = k + 1
            j = cl + 1
            while j < len(code_only):
                while j < len(code_only) and code_only[j].isspace():
                    j += 1
                if j >= len(code_only) or code_only[j] != ")":
                    break
                depth = 0
                open_p = None
                for idx in range(j, -1, -1):
                    if code_only[idx] == ")":
                        depth += 1
                    elif code_only[idx] == "(":
                        depth -= 1
                        if depth == 0:
                            open_p = idx
                            break
                if open_p is None or open_p >= recv_start or code_only[open_p + 1 : recv_start].strip() != "":
                    break
                recv_start = open_p
                j += 1
            if re.match(r"\b(?:set|pushBack|pushBackUnique|append|resize|merge|insert)\b", code_only[j:], re.IGNORECASE):
                ln = code_only.count("\n", 0, m.start()) + 1
                errors.append(
                    f"{rel}:{ln}: mutating detached default container from `getOrDefault` without writeback"
                )

        # 24) HEMTT L-S04 (dayTime casing) and L-S07 (prefer parseNumber)
        for m in re.finditer(r"\bdaytime\b", code_only, re.IGNORECASE):
            if m.group(0) != "dayTime":
                ln = code_only.count("\n", 0, m.start()) + 1
                errors.append(f"{rel}:{ln}: non-canonical casing `{m.group(0)}` (use `dayTime`, HEMTT L-S04)")
        for m in re.finditer(r"\[\s*(?:0\s*,\s*1|1\s*,\s*0)\s*\]\s*select\b", code_only, re.IGNORECASE):
            ln = code_only.count("\n", 0, m.start()) + 1
            errors.append(f"{rel}:{ln}: prefer `parseNumber` over `{m.group(0)}` (HEMTT L-S07)")

        # 25) BIS_fnc_findSafePos 2-element [pos, radius] blacklist literal
        for m in re.finditer(r"\]\s*call\s+BIS_fnc_findSafePos\b", code_only, re.IGNORECASE):
            open_idx = find_matching_open(code_only, m.start(), "[", "]")
            if open_idx is None:
                continue
            elems = split_top_level_sqf(nc[open_idx + 1 : m.start()], ",")
            if len(elems) < 8:
                continue
            bl = _unwrap_outer_parens(elems[7])
            if bl.startswith("[") and bl.endswith("]") and _pair_closes_at_end(bl):
                for entry in split_top_level_sqf(bl[1:-1], ","):
                    es = _unwrap_outer_parens(entry)
                    if es.startswith("[") and es.endswith("]") and _pair_closes_at_end(es):
                        parts = split_top_level_sqf(es[1:-1], ",")
                        if len(parts) == 2 and re.fullmatch(
                            r"[+-]?(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][+-]?\d+)?",
                            _unwrap_outer_parens(parts[1]),
                        ):
                            ln = nc.count("\n", 0, m.start()) + 1
                            errors.append(
                                f"{rel}:{ln}: BIS_fnc_findSafePos blacklist entry uses 2-element [pos, radius] form "
                                "(use 5-element inArea array [pos, a, b, angle, isRect] or [topLeft, bottomRight])"
                            )

    for unused in sorted(remote_exec_targets - used_remote_exec_targets):
        errors.append(f"addons/main/config.cpp: CfgRemoteExec entry `{unused}` is never called in addons/")

    # Config / header delimiter checks
    extra_files = [
        repo / "addons" / "main" / "config.cpp",
        repo / "addons" / "main" / "script_component.hpp",
    ] + sorted((repo / "tests" / "missions").rglob("description.ext"))
    for path in extra_files:
        if path.exists():
            rel = path.relative_to(repo).as_posix()
            _, _, lex_errs = lex_sqf(path.read_text(encoding="utf-8", errors="replace"), rel)
            errors.extend(lex_errs)

    return errors, warnings


def check_mission_wiring(repo: pathlib.Path) -> list[str]:
    errors: list[str] = []
    missions_dir = repo / "tests" / "missions"
    for init_path in sorted(missions_dir.glob("*/initServer.sqf")):
        mission_dir = init_path.parent
        rel = init_path.relative_to(repo).as_posix()
        text = init_path.read_text(encoding="utf-8", errors="replace")
        _, nc, lex_errs = lex_sqf(text, rel)
        errors.extend(lex_errs)
        listed = {
            m.group(2).replace("\\", "/")
            for m in re.finditer(r"""(['"])(tests[\\/][^'"]+\.sqf)\1""", nc)
        }
        on_disk = {f"tests/{p.name}" for p in sorted((mission_dir / "tests").glob("*.sqf"))}
        for item in sorted(listed - on_disk):
            errors.append(f"{rel}: lists missing test file `{item}`")
        for item in sorted(on_disk - listed):
            errors.append(f"{rel}: missing disk test file `{item}`")
    return errors


def find_bash() -> str | None:
    """Path of a bash that reads the runner, or None.

    On Windows that is Git's own: outside Git Bash it is not on the PATH, and
    a bash.exe found there instead starts WSL, which does not know C:\\ paths.
    """
    if sys.platform != "win32":
        return shutil.which("bash")
    git = shutil.which("git")
    for folder in pathlib.Path(git).resolve().parents if git else ():
        for rel in ("bin/bash.exe", "usr/bin/bash.exe"):
            if (folder / rel).is_file():
                return str(folder / rel)
    return None


def check_bash_syntax(repo: pathlib.Path) -> tuple[list[str], list[str]]:
    """Returns (errors, warnings)."""
    runner = repo / "tests" / "run-arma-tests.sh"
    bash = find_bash()
    if bash is None:
        msg = "tests/run-arma-tests.sh: not checked, no bash found"
        return ([], [msg]) if sys.platform == "win32" else ([msg], [])
    res = subprocess.run([bash, "-n", str(runner)], capture_output=True, text=True)
    if res.returncode != 0:
        msg = (res.stderr or res.stdout).strip()
        return [f"tests/run-arma-tests.sh: bash -n failed: {msg}"], []
    return [], []


GROUP_FLAGS = {"AIC_noDynSim", "AIC_noCache", "AIC_keep", "AIC_noHC", "AIC_hold"}


def check_header_parameters(rel: str, text: str, code_only: str) -> list[str]:
    header = re.match(r"\s*/\*(.*?)\*/", text, re.S)
    params = re.search(r"(?m)^params\s*\[", code_only)
    if header is None or params is None:
        return []
    section = re.search(r"(?ms)^[ \t*]*Parameters?:(.*?)^[ \t*]*Returns?:", header.group(1))
    documented = re.findall(r"(?m)^[ \t*]*\d+\s*:", section.group(1)) if section else []
    close = find_matching_close(code_only, params.end() - 1)
    if not documented or close is None:
        return []
    taken = split_top_level_sqf(code_only[params.end() : close])
    if len(documented) == len(taken):
        return []
    ln = code_only.count("\n", 0, params.start()) + 1
    return [f"{rel}:{ln}: `params` takes {len(taken)} parameter(s), the header describes {len(documented)}"]


def check_group_flags(rel: str, nc: str) -> list[str]:
    errors: list[str] = []
    for m in re.finditer(r'\bforEach\s*\[((?:\s*"AIC_\w+"\s*,?)+)\]', nc):
        flags = set(re.findall(r"AIC_\w+", m.group(1)))
        missing = sorted(GROUP_FLAGS - flags)
        if flags & GROUP_FLAGS and missing:
            ln = nc.count("\n", 0, m.start()) + 1
            errors.append(f"{rel}:{ln}: copies group flags, but not {', '.join(missing)}")
    return errors


# functions that go through the groups and give orders without asking AIC_fnc_mayTake, and why that is right
CARRIES_ON = "goes on with an order the group has, or ends it"
STAYS_ASKED = {
    "commanderCycle": "hands on what AIC_fnc_allocateForces has planned",
    "supportCycle": "picks aircraft: `AIC_hold` is for squads, vehicles and guns, an aircraft with it flies",
    "queueOrder": CARRIES_ON,
    "drainOrders": CARRIES_ON,
    "monitorOrders": CARRIES_ON,
    "transportCycle": CARRIES_ON,
    "airliftCycle": CARRIES_ON,
    "heliInsert": CARRIES_ON,
    "escortWatch": CARRIES_ON,
    "ambushWatch": CARRIES_ON,
    "huntWatch": CARRIES_ON,
    "lookoutWatch": CARRIES_ON,
    "pursueWatch": CARRIES_ON,
    "searchHouses": CARRIES_ON,
    "clearMines": CARRIES_ON,
    "crewWatch": "the crew beside its own vehicle",
    "lifeWatch": "men off duty, picked by AIC_fnc_garrisonLife",
    "freeVehicles": "a vehicle that is under way already",
    "resettle": "men back to the positions they had",
    "treatMan": "a man helps one near by, picked by AIC_fnc_woundedCycle or AIC_fnc_woundedSearch",
    "groupEvent": "the wounded leave their squad where they lie",
    "tradeBlocks": "only squads with a block of a town, one told to stay has none",
    "takeNextBlock": "only squads with a block of a town, one told to stay has none",
    "removeCommander": "prisoners set free leave those a player has tied up",
    "splitForRide": "a group that has got its order, on the way to its ride",
    "assaultCycle": "the squads of an attack, one told to stay is in none",
    "updateGroups": "a group that breaks falls back, AIC_fnc_holdPost brings it back",
    "recoverCycle": "a group that broke is taken home, AIC_fnc_holdPost brings it back",
    # (these three come with the third landing, like AIC_fnc_settleIn: NOT_YET)
    "backToFight": "a group that broke is fit again, AIC_fnc_holdPost brings it back",
    "meetCycle": CARRIES_ON,
    "meetDrive": CARRIES_ON,
    "convoyCycle": "trucks picked by AIC_fnc_errandTruck",
    "squadAmmoCycle": "trucks picked by AIC_fnc_errandTruck",
}
# functions that pick somebody for others, or give orders in a way GIVES_ORDERS does not know
PICKS_SOMEBODY = {
    "errandTruck", "findTransport", "escortFor", "supplyTruckNear", "frontTrucks", "canLeaveGarrison", "garrisonQrf", "garrisonStandTo",
    "manGun", "launcherPosts", "baseLife", "garrisonLife", "woundedSearch", "pursuitCycle", "fireMission",
}
# functions for which being told to stay means something else than "not for another job"
READS_HOLD = {"mayTake", "holdPost", "garrisonCycle", "allocateForces", "briefHolders", "inHouses", "surrenderCycle", "settleIn"}
# names above whose file may be missing: it is on another branch still
NOT_YET = {"backToFight", "meetCycle", "meetDrive", "settleIn"}
PICKS_GROUPS = re.compile(r'"groupData"|"groups"|\bAIC_fnc_availableGroups\b')
GIVES_ORDERS = re.compile(r'\bAIC_fnc_(?:issueOrder|queueOrder|orderTransport|errandStart|splitGroup)\b|"(?:joinSilent|doMove)"')


# (one question anywhere in the file is enough: a function that picks in two places, like AIC_fnc_resupplyCycle,
# AIC_fnc_supplyCycle, AIC_fnc_towCycle or AIC_fnc_garrisonStandTo, passes when one of them does not ask)
def check_stays(rel: str, nc: str) -> list[str]:
    name = re.search(r"functions/\w+/fn_(\w+)\.sqf$", rel)
    if name is None:
        return []
    function = name.group(1)
    reads = re.search(r'\bgetVariable\s*\[?\s*"AIC_hold"', nc)
    if reads and function not in READS_HOLD:
        ln = nc.count("\n", 0, reads.start()) + 1
        return [f"{rel}:{ln}: ask AIC_fnc_mayTake instead of reading `AIC_hold` (or see READS_HOLD in tests/lint-sqf.py)"]
    order = GIVES_ORDERS.search(nc)
    asks = reads or re.search(r"\bAIC_fnc_mayTake\b", nc) or '"AIC_hold"' in nc
    if function in PICKS_SOMEBODY and not asks:
        return [f"{rel}: picks somebody for a job and does not ask AIC_fnc_mayTake any more: a group told to stay (`AIC_hold`) must not be sent away"]
    needs = order is not None and PICKS_GROUPS.search(nc) is not None and not asks
    if needs and function not in STAYS_ASKED:
        ln = nc.count("\n", 0, order.start()) + 1
        return [f"{rel}:{ln}: gives orders to groups it picks, and never asks AIC_fnc_mayTake: a group told to stay (`AIC_hold`) must not be sent away (or see STAYS_ASKED in tests/lint-sqf.py)"]
    if function in STAYS_ASKED and not needs:
        return [f"{rel}: stands in STAYS_ASKED (tests/lint-sqf.py) and need not any more"]
    return []


def check_stays_lists(repo: pathlib.Path) -> list[str]:
    here = "tests/lint-sqf.py"
    files = {path.stem[3:] for path in repo.glob("addons/main/functions/*/fn_*.sqf")}
    names = set(STAYS_ASKED) | PICKS_SOMEBODY | READS_HOLD
    errors = [f"{here}: check 44 names {name}, no such function" for name in sorted(names - files - NOT_YET)]
    # does the check still see what it is there for? [function, code, what it says]
    go = "[_cmd, _x, _task] call AIC_fnc_issueOrder"
    groups = '_cmd get "groupData"'
    for function, code, says in (
        ("someCycle", f"{groups}; {go}", "gives orders to groups it picks"),
        ("someCycle", f"{groups}; if ([_x] call AIC_fnc_mayTake) then {{{go}}}", ""),
        ("someCycle", go, ""),
        ("someCycle", '_x getVariable ["AIC_hold", false]', "instead of reading"),
        ("holdPost", '_x getVariable ["AIC_hold", false]', ""),
        ("errandTruck", groups, "picks somebody"),
        ("drainOrders", f"{groups}; {go}", ""),
        ("drainOrders", groups, "need not any more"),
    ):
        found = check_stays(f"addons/main/functions/any/fn_{function}.sqf", code)
        if len(found) != (says != "") or not all(says in line for line in found):
            errors.append(f"{here}: check 44 on `{code}` in {function}: {found}, expected '{says}'")
    return errors


def check_player_distance(rel: str, nc: str) -> list[str]:
    # allPlayers holds the headless clients as well: a logic that stands where the mission maker put it
    return [
        f"{rel}:{ln}: a headless client counts as a player near by: (allPlayers - entities \"HeadlessClient_F\")"
        for ln, line in enumerate(nc.split("\n"), 1)
        if re.search(r"\ballPlayers\s+findIf\b.*\bdistance", line)
    ]


def check_tests_in_readme(repo: pathlib.Path) -> list[str]:
    readme = (repo / "README.md").read_text(encoding="utf-8")
    return [
        f"{path.relative_to(repo).as_posix()}: not named in README.md (Regression tests and static checks)"
        for path in sorted(repo.glob("tests/missions/*/tests/t_*.sqf"))
        if not re.search(rf"\b{path.stem}\b", readme)
    ]


def check_settings_in_readme(repo: pathlib.Path, default_settings: dict[str, str]) -> list[str]:
    """The README's table and the code name the same defaults. The tests switch on what they test, so none of them
    sees a setting whose default was changed by accident."""
    told: dict[str, str] = {}
    for name, value in re.findall(r"^\|\s*`(\w+)`\s*\|\s*([^|]*?)\s*\|", (repo / "README.md").read_text(encoding="utf-8"), re.M):
        if name in default_settings:
            told.setdefault(name, value)
    out = []
    for name, value in default_settings.items():
        if name not in told:
            out.append(f"README.md: the setting `{name}` is missing in the table of settings")
        elif re.sub(r"[`\"' ]", "", told[name]) != re.sub(r"[`\"' ]", "", value):
            out.append(f"README.md: the default of `{name}` is {told[name]} there, but {value} in fn_defaultSettings.sqf")
    return out


def check_tests_have_a_time(repo: pathlib.Path) -> list[str]:
    """A test without a time counts as a long one: quick and merge would leave it out without a word."""
    rows = (repo / "tests" / "minutes.tsv").read_text(encoding="utf-8").splitlines()
    timed = {row.split("\t")[0] for row in rows if re.match(r"t_\w+\t\d", row)}
    return [
        f"{path.relative_to(repo).as_posix()}: no time in tests/minutes.tsv, so quick and merge leave it out "
        "(python tests/loop.py --only <test> --measure, or a line with a good guess)"
        for path in sorted(repo.glob("tests/missions/*/tests/t_*.sqf"))
        if path.stem not in timed
    ]


def check_open_tests(repo: pathlib.Path) -> list[str]:
    """A test that quick and merge leave out ("// open: F44") names an entry of the tracker that is still open."""
    tracker = (repo / "docs" / "REVIEW_TRACKER.md").read_text(encoding="utf-8")
    status = dict(re.findall(r"^### (F\d+) ·.*?^\| Status \| (\w+) \|", tracker, re.M | re.S))
    out = []
    for path in sorted(repo.glob("tests/missions/*/tests/t_*.sqf")):
        known = re.search(r"(?m)^//[ \t]*open:[ \t]*(\S*)", path.read_text(encoding="utf-8"))
        if known and status.get(known[1]) not in ("OPEN", "IN_PROGRESS", "NEEDS_REPRO"):
            out.append(
                f"{path.relative_to(repo).as_posix()}: `// open: {known[1]}`, but docs/REVIEW_TRACKER.md has "
                f"{'no such entry' if known[1] not in status else 'it as ' + status[known[1]]}: take the line out, so that quick and merge run the test"
            )
    return out


def check_situation_cycle(repo: pathlib.Path) -> list[str]:
    """The saved battle situations plan with the steps of AIC_fnc_commanderCycle, in the same order."""
    here = "tests/missions/common/situation.sqf"
    copy = repo / here
    if not copy.is_file():
        return []
    # (looks for enemies, asks outside, hands groups away: a situation has what was recorded)
    left_out = {"gatherIntel", "jevAdvisor", "hcBalance"}

    def steps(path: pathlib.Path, start: str, call: str) -> list[str]:
        text = lex_sqf(path.read_text("utf-8-sig"), str(path))[0]
        text = text[text.index(start):]
        found = re.findall(call, text)
        return [f for f in found[:found.index("allocateForces") + 1] if f not in left_out]

    try:
        mod = steps(repo / "addons/main/functions/core/fn_commanderCycle.sqf", "AIC_fnc_registerGroups", r"\[_cmd[^\]]*\] call AIC_fnc_(\w+)")
        ours = steps(copy, "AIC_T_sitCycle = {", r"\[_c\b[^\]]*\] call AIC_fnc_(\w+)")
    except (ValueError, OSError) as problem:
        return [f"{here}: check 45 cannot find the planning steps ({problem})"]
    mod = ["registerGroups"] + mod if mod[:1] != ["registerGroups"] else mod
    if mod == ours:
        return []
    return [f"{here}: check 45: AIC_T_sitCycle plans with other steps than fn_commanderCycle.sqf: there {mod}, here {ours}"]


def check_markdown_links(repo: pathlib.Path) -> list[str]:
    errors: list[str] = []

    def without_code(text: str) -> str:
        # keeps the line numbers
        blank = lambda m: re.sub(r"[^\n]", " ", m.group(0))
        return re.sub(r"`[^`\n]*`", blank, re.sub(r"(?ms)^[ \t]*```.*?^[ \t]*```", blank, text))

    def headings(path: pathlib.Path) -> list[str]:
        text = re.sub(r"(?ms)^[ \t]*```.*?^[ \t]*```", "", path.read_text(encoding="utf-8"))
        return [h.replace("`", "").strip().lower() for h in re.findall(r"(?m)^#+[ \t]+(.*)$", text)]

    def anchors(path: pathlib.Path) -> set[str]:
        # as GitHub makes them
        plain = [re.sub(r"\[([^\]]*)\]\([^)]*\)", r"\1", h).replace("*", "") for h in headings(path)]
        own = re.findall(r'<a (?:id|name)="([^"]+)"', path.read_text(encoding="utf-8"))
        return {re.sub(r"[^\w\- ]", "", h).replace(" ", "-") for h in plain} | set(own)

    files = [*repo.glob("*.md"), *repo.glob("docs/**/*.md"), *repo.glob("extension/*/*.md")]
    for path in sorted(files):
        rel = path.relative_to(repo).as_posix()
        text = without_code(path.read_text(encoding="utf-8"))
        for m in re.finditer(r"\]\(([^)\s]+)\)", text):
            target = m.group(1)
            if re.match(r"[a-z]+:", target):
                continue
            ln = text.count("\n", 0, m.start()) + 1
            file, _, anchor = target.partition("#")
            dest = path.parent / file if file else path
            if not dest.exists():
                errors.append(f"{rel}:{ln}: link to `{target}`, which does not exist")
            elif anchor and dest.suffix == ".md" and anchor not in anchors(dest):
                errors.append(f"{rel}:{ln}: link to `{target}`, no such heading there")
        names = headings(path)
        for m in re.finditer(r'\b[Ss]ee\s+(?:the\s+section\s+)?"([^"]+)"', text):
            name = " ".join(m.group(1).split()).lower()
            if not any(h.startswith(name) for h in names):
                ln = text.count("\n", 0, m.start()) + 1
                errors.append(f"{rel}:{ln}: see \"{m.group(1)}\": no such heading in this file")
    return errors


def main() -> int:
    errors: list[str] = []
    cmd_table, unary_cmds, ct_errs = parse_cmd_table(REPO)
    errors.extend(ct_errs)
    cfg_errs, registered_fns = check_cfg_functions(REPO)
    errors.extend(cfg_errs)
    default_settings, set_errs = parse_default_settings(REPO)
    settings_keys = set(default_settings)
    errors.extend(set_errs)
    remote_exec_targets, re_errs = parse_cfg_remote_exec(REPO)
    errors.extend(re_errs)

    sqf_errs, warnings = check_sqf_files(
        REPO, cmd_table, unary_cmds, registered_fns, settings_keys, remote_exec_targets
    )
    errors.extend(sqf_errs)
    errors.extend(check_module_attributes(REPO, default_settings))
    errors.extend(check_script_component_hygiene(REPO))
    errors.extend(check_aic_ns_and_versions(REPO))
    errors.extend(check_mission_wiring(REPO))
    errors.extend(check_markdown_links(REPO))
    errors.extend(check_tests_in_readme(REPO))
    errors.extend(check_tests_have_a_time(REPO))
    errors.extend(check_settings_in_readme(REPO, default_settings))
    errors.extend(check_open_tests(REPO))
    errors.extend(check_stays_lists(REPO))
    errors.extend(check_situation_cycle(REPO))
    bash_errs, bash_warns = check_bash_syntax(REPO)
    errors.extend(bash_errs)
    warnings.extend(bash_warns)

    if warnings:
        print(f"WARN: {len(warnings)} advisory warning(s):", file=sys.stderr)
        for warn in warnings:
            print(f"  {warn}", file=sys.stderr)

    sqf_count = len(list((REPO / "addons").rglob("*.sqf")) + list((REPO / "tests").rglob("*.sqf")))
    if errors:
        print(f"FAIL: {len(errors)} lint issue(s) across {sqf_count} SQF files:", file=sys.stderr)
        for err in errors:
            print(f"  {err}", file=sys.stderr)
        return 1

    print(
        f"OK: {sqf_count} SQF files, CfgFunctions 1:1 ({len(registered_fns)} functions), "
        f"{len(cmd_table)} cmdTable commands ({len(unary_cmds)} unary), {len(settings_keys)} settings, "
        f"{len(remote_exec_targets)} CfgRemoteExec entries, module/macro/CONTRACT/version/clock/scope/style/blacklist/link checks, "
        f"mission wiring{'' if bash_warns else ', and bash -n'} passed."
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
