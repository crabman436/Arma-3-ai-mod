#!/usr/bin/env python3
"""Static SQF & CI lint suite for AI Commander (AIC).

Checks:
  1. Balanced brackets (), [], {} and quotes "" / '' (SQF escaping) across all
     SQF files and addon config/header files.
  2. addons/main/CfgFunctions.hpp matches addons/main/functions/**/fn_*.sqf 1:1.
  3. No `_this select` outside addons/main/functions/hc/fn_cmdTable.sqf.
  4. No unprivated local variable assignments (`_var = ...` without private/params/for).
  5. No `execVM` or `0 = ` prefixes.
  6. Standard function header comment on every addons/main/functions/**/fn_*.sqf.
  7. Every static command passed to `AIC_fnc_do` exists in `fn_cmdTable.sqf`.
  8. Every `tests/missions/*/initServer.sqf` matches `tests/t_*.sqf` on disk 1:1.
  9. `bash -n tests/run-arma-tests.sh` syntax check.
"""

from __future__ import annotations

import pathlib
import re
import subprocess
import sys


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
        if ch == "#":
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


def check_cfg_functions(repo: pathlib.Path) -> list[str]:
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
    tokens = re.finditer(r'\bclass\s+([A-Za-z_][A-Za-z0-9_]*)\b|[{}]', nc)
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

    return errors


def extract_declared_locals(code_only: str, no_comments: str) -> set[str]:
    decl: set[str] = set()

    for m in re.finditer(r"\bprivate\s+(_[A-Za-z0-9_]+)\b", code_only):
        decl.add(m.group(1).lower())

    for m in re.finditer(r"\bprivate\s*\[([^\]]*)\]", no_comments):
        for vm in re.finditer(r'"(_[A-Za-z0-9_]+)"', m.group(1)):
            decl.add(vm.group(1).lower())

    for m in re.finditer(r'\bprivate\s+"(_[A-Za-z0-9_]+)"', no_comments):
        decl.add(m.group(1).lower())

    for m in re.finditer(r'\bfor\s+"(_[A-Za-z0-9_]+)"', no_comments):
        decl.add(m.group(1).lower())

    for m in re.finditer(r"\bparams\s*\[", code_only):
        start = m.end()
        depth = 1
        i = start
        n = len(no_comments)
        while i < n and depth > 0:
            ch = code_only[i]
            if ch == "[":
                depth += 1
            elif ch == "]":
                depth -= 1
            i += 1
        block = no_comments[start : i - 1]
        d = 0
        j = 0
        bn = len(block)
        first_in_sub = False
        while j < bn:
            ch = block[j]
            if ch == '"':
                k = j + 1
                while k < bn:
                    if block[k] == '"':
                        if k + 1 < bn and block[k + 1] == '"':
                            k += 2
                            continue
                        break
                    k += 1
                sval = block[j + 1 : k]
                if (d == 0 or (d == 1 and first_in_sub)) and re.fullmatch(r"_[A-Za-z0-9_]+", sval):
                    decl.add(sval.lower())
                first_in_sub = False
                j = k + 1
                continue
            if ch == "[":
                d += 1
                if d == 1:
                    first_in_sub = True
            elif ch == "]":
                d -= 1
                first_in_sub = False
            elif ch == ",":
                first_in_sub = False
            elif not ch.isspace():
                first_in_sub = False
            j += 1

    return decl


def split_top_level_sqf(s: str) -> list[str]:
    parts: list[str] = []
    depth = 0
    in_str = False
    cur: list[str] = []
    i = 0
    n = len(s)
    while i < n:
        ch = s[i]
        if in_str:
            cur.append(ch)
            if ch == '"':
                if i + 1 < n and s[i + 1] == '"':
                    cur.append('"')
                    i += 2
                    continue
                in_str = False
        else:
            if ch == '"':
                in_str = True
                cur.append(ch)
            elif ch in "([{":
                depth += 1
                cur.append(ch)
            elif ch in ")]}":
                depth -= 1
                cur.append(ch)
            elif ch == "," and depth == 0:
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


def parse_cmd_table(repo: pathlib.Path) -> tuple[set[str], list[str]]:
    path = repo / "addons" / "main" / "functions" / "hc" / "fn_cmdTable.sqf"
    text = path.read_text(encoding="utf-8", errors="replace")
    _, nc, errs = lex_sqf(text, str(path.relative_to(repo)))
    cmds = set(re.findall(r'\[\s*"([^"]+)"\s*,\s*\{', nc))
    if not cmds:
        errs.append("fn_cmdTable.sqf: failed to parse any commands")
    return cmds, errs


def check_sqf_files(repo: pathlib.Path, cmd_table: set[str]) -> list[str]:
    errors: list[str] = []
    fn_root = repo / "addons" / "main" / "functions"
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

        # 4) Unprivated locals
        decl = extract_declared_locals(code_only, nc)
        unpriv: dict[str, int] = {}
        for m in re.finditer(r"(?<![A-Za-z0-9_])(_[A-Za-z0-9_]+)\s*=(?!=)", code_only):
            var = m.group(1)
            low = var.lower()
            if low in MAGIC_LOCALS or low in decl:
                continue
            if low not in unpriv:
                unpriv[low] = code_only.count("\n", 0, m.start()) + 1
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
            depth = 1
            i = end - 1
            while i >= 0 and depth > 0:
                if code_only[i] == "]":
                    depth += 1
                elif code_only[i] == "[":
                    depth -= 1
                i -= 1
            if depth != 0:
                continue
            inner = nc[i + 2 : end]
            elems = split_top_level_sqf(inner)
            if len(elems) < 2:
                continue
            arg1 = elems[1]
            ln = nc.count("\n", 0, m.start()) + 1
            lit = re.fullmatch(r'"([^"]+)"', arg1)
            if lit:
                cmd = lit.group(1)
                if cmd not in cmd_table:
                    errors.append(f"{rel}:{ln}: AIC_fnc_do command `{cmd}` is not in fn_cmdTable.sqf")
            else:
                # e.g. ["enableAI", "disableAI"] select _marching
                for sub in re.finditer(r'"([^"]+)"', arg1):
                    cmd = sub.group(1)
                    if cmd not in cmd_table:
                        errors.append(f"{rel}:{ln}: AIC_fnc_do command `{cmd}` in `{arg1}` is not in fn_cmdTable.sqf")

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
        listed = {m.group(1).replace("\\", "/") for m in re.finditer(r'"(tests[\\/][^"]+\.sqf)"', text)}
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
    errors.extend(check_cfg_functions(REPO))
    errors.extend(check_sqf_files(REPO, cmd_table))
    errors.extend(check_mission_wiring(REPO))
    errors.extend(check_bash_syntax(REPO))

    sqf_count = len(list((REPO / "addons").rglob("*.sqf")) + list((REPO / "tests").rglob("*.sqf")))
    if errors:
        print(f"FAIL: {len(errors)} lint issue(s) across {sqf_count} SQF files:", file=sys.stderr)
        for err in errors:
            print(f"  {err}", file=sys.stderr)
        return 1

    print(
        f"OK: {sqf_count} SQF files, CfgFunctions 1:1, {len(cmd_table)} cmdTable commands, mission wiring, and bash -n passed."
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
