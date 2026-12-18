#!/usr/bin/env python3
"""Static SQF & CI lint suite for AI Commander (AIC).

Checks:
  1. Balanced brackets (), [], {} and quotes "" / '' (SQF escaping) across all
     SQF files and addon config/header files.
  2. addons/main/CfgFunctions.hpp matches addons/main/functions/**/fn_*.sqf 1:1.
  3. No `_this select` outside addons/main/functions/hc/fn_cmdTable.sqf.
  4. No unprivated local variable assignments (scope-aware `_var = ...` check).
  5. No `execVM` or `0 = ` prefixes.
  6. Standard function header comment on every addons/main/functions/**/fn_*.sqf.
  7. Every static/branch command passed to `AIC_fnc_do` exists in `fn_cmdTable.sqf`.
  8. Every `tests/missions/*/initServer.sqf` (comments stripped) matches `tests/t_*.sqf` 1:1.
  9. Every `AIC_fnc_<name>` referenced in `addons/` and `tests/` exists in `CfgFunctions.hpp`.
 10. Every string-literal setting key passed to `AIC_fnc_getSetting` exists in `fn_defaultSettings.sqf`.
 11. Every string-literal target in `remoteExec` / `remoteExecCall` in `addons/` exists in `CfgRemoteExec`.
 12. Every `#include` in `addons/main/functions/**/*.sqf` uses `\\z\\aic\\addons\\main\\`.
 13. `bash -n tests/run-arma-tests.sh` syntax check.
"""

from __future__ import annotations

import pathlib
import re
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


def lex_sqf(text: str, rel: str) -> tuple[str, str, list[str]]:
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


def check_cfg_functions(repo: pathlib.Path) -> tuple[list[str], set[str]]:
    errors: list[str] = []
    cfg_path = repo / "addons" / "main" / "CfgFunctions.hpp"
    text = cfg_path.read_text(encoding="utf-8", errors="replace")
    _, nc, lex_errs = lex_sqf(text, str(cfg_path.relative_to(repo)))
    errors.extend(lex_errs)

    # Parse class hierarchy by brace depth:
    # depth 0: CfgFunctions
    # depth 1: AIC
    # depth 2: <category>
    # depth 3: <function>
    registered: dict[str, set[str]] = {}
    depth = 0
    cur_cat: str | None = None
    tokens = re.finditer(r"\bclass\s+([A-Za-z_][A-Za-z0-9_]*)\b|[{}]", nc)
    for tok in tokens:
        s = tok.group(0)
        if s == "{":
            depth += 1
        elif s == "}":
            depth -= 1
            if depth <= 2:
                cur_cat = None
        else:
            name = tok.group(1)
            if depth == 2:
                cur_cat = name
                if cur_cat in registered:
                    errors.append(f"CfgFunctions.hpp: duplicate category '{cur_cat}'")
                registered.setdefault(cur_cat, set())
            elif depth == 3 and cur_cat is not None:
                if name in registered[cur_cat]:
                    errors.append(f"CfgFunctions.hpp: duplicate function '{cur_cat}/{name}'")
                registered[cur_cat].add(name)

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

    Tracks `{ ... }` lexical blocks, treats `spawn { ... }` as an isolated scope,
    scopes `for "_i" ... do { ... }` loop variables to the loop body, and requires
    declarations to precede assignments in the active block chain.
    """
    n = len(code_only)
    # [start, end, parent_idx, is_spawn]
    blocks: list[list[int | bool]] = [[0, n, -1, False]]
    stack = [0]
    brace_to_block: dict[int, int] = {}

    for i, ch in enumerate(code_only):
        if ch == "{":
            before = code_only[:i].rstrip()
            is_spawn = bool(re.search(r"\bspawn$", before))
            idx = len(blocks)
            blocks.append([i, n, stack[-1], is_spawn])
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
    if s.startswith("{") and s.endswith("}"):
        # Verify brace at 0 closes at len(s) - 1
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
    if s.startswith("[") and s.endswith("]"):
        # Verify '[' at 0 closes at len(s) - 1 via depth check
        depth = 0
        str_quote: str | None = None
        closes_at_end = False
        i = 0
        while i < len(s):
            ch = s[i]
            if str_quote is not None:
                if ch == str_quote:
                    if i + 1 < len(s) and s[i + 1] == str_quote:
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
                    closes_at_end = i == len(s) - 1
                    break
            i += 1
        if closes_at_end:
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


def parse_cmd_table(repo: pathlib.Path) -> tuple[set[str], list[str]]:
    path = repo / "addons" / "main" / "functions" / "hc" / "fn_cmdTable.sqf"
    text = path.read_text(encoding="utf-8", errors="replace")
    _, nc, errs = lex_sqf(text, str(path.relative_to(repo)))
    cmds = {m.group(2) for m in re.finditer(r'\[\s*(["\'])([^"\']+)\1\s*,\s*\{', nc)}
    if not cmds:
        errs.append("fn_cmdTable.sqf: failed to parse any commands")
    return cmds, errs


def parse_default_settings(repo: pathlib.Path) -> tuple[set[str], list[str]]:
    path = repo / "addons" / "main" / "functions" / "core" / "fn_defaultSettings.sqf"
    text = path.read_text(encoding="utf-8", errors="replace")
    co, nc, errs = lex_sqf(text, str(path.relative_to(repo)))
    keys: set[str] = set()
    m = re.search(r"\bcreateHashMapFromArray\s*\[", co)
    if m:
        close_idx = find_matching_close(co, m.end() - 1, "[", "]")
        if close_idx is not None:
            for item in split_top_level_sqf(nc[m.end() : close_idx], ","):
                inner = item.strip()
                if inner.startswith("[") and inner.endswith("]"):
                    pair = split_top_level_sqf(inner[1:-1], ",")
                    if pair:
                        k = parse_sqf_string_literal(pair[0])
                        if k is not None:
                            keys.add(k)
    if not keys:
        errs.append("fn_defaultSettings.sqf: failed to parse any default setting keys")
    return keys, errs


def parse_cfg_remote_exec(repo: pathlib.Path) -> tuple[set[str], list[str]]:
    path = repo / "addons" / "main" / "config.cpp"
    text = path.read_text(encoding="utf-8", errors="replace")
    _, nc, errs = lex_sqf(text, str(path.relative_to(repo)))
    targets: set[str] = set()
    class_stack: list[str | None] = []
    pending_class: str | None = None
    for tok in re.finditer(r"\bclass\s+([A-Za-z_][A-Za-z0-9_]*)\b|[;{}]", nc):
        s = tok.group(0)
        if s == "{":
            if len(class_stack) == 2 and class_stack[0] == "CfgRemoteExec" and class_stack[1] in ("Functions", "Commands"):
                if pending_class is not None:
                    targets.add(pending_class)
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
    if not targets:
        errs.append("addons/main/config.cpp: failed to parse any CfgRemoteExec entries")
    return targets, errs


def check_sqf_files(
    repo: pathlib.Path,
    cmd_table: set[str],
    registered_fns: set[str],
    settings_keys: set[str],
    remote_exec_targets: set[str],
) -> list[str]:
    errors: list[str] = []
    fn_root = repo / "addons" / "main" / "functions"
    addons_root = repo / "addons"
    cmd_table_rel = "addons/main/functions/hc/fn_cmdTable.sqf"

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
            ln = code_only.count("\n", 0, m.start()) + 1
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

        # 6) AIC_fnc_do commands vs cmdTable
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

        # 9) Every string-literal command/function in remoteExec/remoteExecCall in addons/ exists in CfgRemoteExec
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
                if target is not None and target not in remote_exec_targets:
                    ln = nc.count("\n", 0, m.start()) + 1
                    errors.append(
                        f"{rel}:{ln}: remoteExec target `{target}` is not whitelisted in CfgRemoteExec (addons/main/config.cpp)"
                    )
            for m in re.finditer(r"\b(?:remoteExec|remoteExecCall)\s+([\"'])", code_only):
                target = parse_sqf_string_literal(nc[m.start(1) :].split(";", 1)[0].split("}", 1)[0])
                if target is not None and target not in remote_exec_targets:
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

    return errors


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


def check_bash_syntax(repo: pathlib.Path) -> list[str]:
    runner = repo / "tests" / "run-arma-tests.sh"
    res = subprocess.run(["bash", "-n", str(runner)], capture_output=True, text=True)
    if res.returncode != 0:
        msg = (res.stderr or res.stdout).strip()
        return [f"tests/run-arma-tests.sh: bash -n failed: {msg}"]
    return []


def main() -> int:
    errors: list[str] = []
    cmd_table, ct_errs = parse_cmd_table(REPO)
    errors.extend(ct_errs)
    cfg_errs, registered_fns = check_cfg_functions(REPO)
    errors.extend(cfg_errs)
    settings_keys, set_errs = parse_default_settings(REPO)
    errors.extend(set_errs)
    remote_exec_targets, re_errs = parse_cfg_remote_exec(REPO)
    errors.extend(re_errs)

    errors.extend(check_sqf_files(REPO, cmd_table, registered_fns, settings_keys, remote_exec_targets))
    errors.extend(check_mission_wiring(REPO))
    errors.extend(check_bash_syntax(REPO))

    sqf_count = len(list((REPO / "addons").rglob("*.sqf")) + list((REPO / "tests").rglob("*.sqf")))
    if errors:
        print(f"FAIL: {len(errors)} lint issue(s) across {sqf_count} SQF files:", file=sys.stderr)
        for err in errors:
            print(f"  {err}", file=sys.stderr)
        return 1

    print(
        f"OK: {sqf_count} SQF files, CfgFunctions 1:1 ({len(registered_fns)} functions), "
        f"{len(cmd_table)} cmdTable commands, {len(settings_keys)} settings, "
        f"{len(remote_exec_targets)} CfgRemoteExec entries, mission wiring, and bash -n passed."
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
