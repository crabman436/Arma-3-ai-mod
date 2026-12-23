#!/usr/bin/env python3
"""The licence notices of the code of others that is built into dist/.

dist/THIRD_PARTY_NOTICES.txt goes wherever the binaries go: the licences of
the packages in them (MIT, Apache-2.0, ISC and others) ask for that.

    python notices.py            check (CI does this, nothing is downloaded):
                                 every package of Cargo.lock that ends up in the
                                 binaries is in the file with its version, and so
                                 is the version of Rust the binaries were built with
    python notices.py --write    write the file again, after new binaries for a
                                 changed Cargo.lock were put into dist/. Takes the packages from
                                 crates.io (checked against the checksums in
                                 Cargo.lock) and the texts out of them.
"""

from __future__ import annotations

import hashlib
import io
import json
import pathlib
import re
import sys
import tarfile
import tomllib
import urllib.request

HERE = pathlib.Path(__file__).resolve().parent
NOTICES = HERE / "dist" / "THIRD_PARTY_NOTICES.txt"
BINARIES = ("aic_jev_x64.dll", "aic_jev_x64.so")

# In Cargo.lock, but not in the binaries. A new package is taken for one that is
# in them until it is entered here. To see which are: `cargo tree -e normal
# --target x86_64-pc-windows-msvc`, the same with x86_64-unknown-linux-gnu.
BUILD_ONLY = {  # run while building: compile ring's C code, write Rust code
    "arma-rs-proc", "cc", "find-msvc-tools", "proc-macro2", "quote", "seq-macro", "shlex", "syn",
    "unicode-ident", "windows-implement", "windows-interface",
}
NOT_USED = {  # for other systems, or for a test mode of the package `state` (loom)
    "aho-corasick", "generator", "lazy_static", "link_args", "loom", "matchers", "nu-ansi-term", "pin-project-lite",
    "regex-automata", "regex-syntax", "rustversion", "scoped-tls", "serde", "serde_derive", "sharded-slab", "smallvec",
    "thread_local", "tracing", "tracing-attributes", "tracing-core", "tracing-log", "tracing-subscriber", "valuable",
    "wasi", "winapi-i686-pc-windows-gnu", "winapi-x86_64-pc-windows-gnu", "windows-sys", "windows-targets",
    "windows_aarch64_gnullvm", "windows_aarch64_msvc", "windows_i686_gnu", "windows_i686_gnullvm", "windows_i686_msvc",
    "windows_x86_64_gnu", "windows_x86_64_gnullvm", "windows_x86_64_msvc",
}
NOT_USED_VERSIONS = {("windows", "0.48.0")}  # only for loom

# What the Rust standard library itself is made of on Windows (msvc) and Linux
# (gnu), see library/std/Cargo.toml of the Rust version.
STD_PACKAGES = (
    "addr2line", "adler2", "cfg-if", "gimli", "hashbrown", "libc", "memchr", "miniz_oxide", "object", "rustc-demangle",
)
RUST_RAW = "https://raw.githubusercontent.com/rust-lang/rust"

MIT = """\
Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE."""


def locked(text: str) -> dict[tuple[str, str], str]:
    """Packages from a registry: (name, version) -> checksum."""
    return {(p["name"], p["version"]): p["checksum"] for p in tomllib.loads(text)["package"] if "checksum" in p}


def shipped() -> dict[tuple[str, str], str]:
    lock = locked((HERE / "Cargo.lock").read_text(encoding="utf-8"))
    return {p: c for p, c in lock.items() if p[0] not in BUILD_ONLY | NOT_USED and p not in NOT_USED_VERSIONS}


def in_binaries() -> tuple[set[tuple[str, str]], set[str]]:
    """What the binaries say themselves: packages (paths in error messages) and commits of Rust."""
    packages, rust = set(), set()
    for name in BINARIES:
        data = (HERE / "dist" / name).read_bytes()
        for path in re.findall(rb"registry[\\/]src[\\/][^\\/]+[\\/]([A-Za-z0-9_-]+)-(\d+\.\d+\.\d+[A-Za-z0-9.+-]*)[\\/]", data):
            packages.add((path[0].decode(), path[1].decode()))
        rust |= {c.decode() for c in re.findall(rb"/rustc/([0-9a-f]{40})[\\/]", data)}
    return packages, rust


def check() -> int:
    text = NOTICES.read_text(encoding="utf-8") if NOTICES.is_file() else ""
    listed = set(re.findall(r"^- (\S+) (\S+), licence ", text.partition("Rust standard library")[0], re.M))
    wanted = set(shipped())
    found, rust = in_binaries()
    faults = [f"{n} {v} is missing" for n, v in sorted((wanted | found) - listed)]
    faults += [f"{n} {v} is listed, but not (or no longer) used" for n, v in sorted(listed - wanted - found)]
    faults += [f"the binaries were built with Rust commit {c}, which is not named" for c in sorted(rust) if c not in text]
    if faults:
        print(f"FAIL: {NOTICES.relative_to(HERE).as_posix()} is not up to date:", *faults, sep="\n  ", file=sys.stderr)
        print("Run `python extension/aic_jev/notices.py --write` and commit the file.", file=sys.stderr)
        return 1
    print(f"OK: {NOTICES.relative_to(HERE).as_posix()} names the {len(listed)} packages in the binaries and their version of Rust")
    return 0


def get(url: str) -> bytes:
    request = urllib.request.Request(url, headers={"User-Agent": "licence-notices"})
    with urllib.request.urlopen(request, timeout=60) as answer:
        return answer.read()


def clean(data: bytes) -> str:
    lines = data.decode("utf-8").replace("\r\n", "\n").expandtabs().split("\n")
    return "\n".join(line.rstrip() for line in lines).strip("\n")


def package(name: str, version: str, checksum: str) -> tuple[str, str]:
    """Line for the list, and the texts."""
    data = get(f"https://static.crates.io/crates/{name}/{name}-{version}.crate")
    if hashlib.sha256(data).hexdigest() != checksum:
        raise SystemExit(f"{name} {version}: the checksum is not the one in the lock file")
    files, top = {}, f"{name}-{version}/"
    with tarfile.open(fileobj=io.BytesIO(data)) as archive:
        for member in archive:
            inside = member.name.removeprefix(top)
            if member.isfile() and (inside == "Cargo.toml" or re.search(r"(?i)(^|/)(licen[cs]e|copying|copyright|notice|unlicense)[^/]*$", inside)):
                files[inside] = archive.extractfile(member).read()
    about = tomllib.loads(files.pop("Cargo.toml").decode("utf-8"))["package"]
    # Where a package can be had under MIT, that text is enough (a folder with
    # an MIT text and others offers a choice); otherwise all of them.
    folders = {p.rpartition("/")[0] for p in files if re.search(r"(?i)mit", p.rpartition("/")[2])}
    texts = [
        f"[{path}]\n\n{clean(data)}" for path, data in sorted(files.items())
        if path.rpartition("/")[0] not in folders or re.search(r"(?i)mit|third|notice|copyright", path.rpartition("/")[2])
    ]
    if not texts:
        if about.get("license") != "MIT":
            raise SystemExit(f"{name} {version}: no licence text in the package ({about.get('license')}), add one by hand")
        authors = ", ".join(re.sub(r"\s*<[^>]*>", "", a) for a in about.get("authors", []))
        texts = [
            "(The package names the MIT licence, but brings no text of it. This is the usual text.)\n\n"
            f"Authors: {authors}\n\n{MIT}"
        ]
    licence = about["license"].replace("/", " OR ")
    return f"- {name} {version}, licence {licence}, {about.get('repository', '-')}", "\n\n".join(texts)


def write() -> int:
    rust = sorted(in_binaries()[1])
    if len(rust) != 1:
        raise SystemExit(f"the binaries were not built with one version of Rust: {rust}")
    version = clean(get(f"{RUST_RAW}/{rust[0]}/src/version"))
    backtrace = json.loads(get(f"https://api.github.com/repos/rust-lang/rust/contents/library/backtrace?ref={rust[0]}"))["sha"]
    std_lock = {n: (v, c) for (n, v), c in locked(get(f"{RUST_RAW}/{rust[0]}/library/Cargo.lock").decode()).items() if n in STD_PACKAGES}

    ours = {p: package(*p, c) for p, c in sorted(shipped().items())}
    std = {(n, std_lock[n][0]): package(n, *std_lock[n]) for n in STD_PACKAGES}
    std_texts = [
        ("Rust standard library", clean(get(f"{RUST_RAW}/{rust[0]}/LICENSE-MIT"))),
        ("Rust standard library: backtrace", clean(get(f"https://raw.githubusercontent.com/rust-lang/backtrace-rs/{backtrace}/LICENSE-MIT"))),
        ("Rust standard library: stdarch", clean(get(f"{RUST_RAW}/{rust[0]}/library/stdarch/LICENSE-MIT"))),
        ("Rust standard library: compiler-builtins and libm", clean(get(f"{RUST_RAW}/{rust[0]}/library/compiler-builtins/LICENSE.txt"))),
        ("Rust standard library: Unicode tables", clean(get(f"{RUST_RAW}/{rust[0]}/LICENSES/Unicode-3.0.txt"))),
    ]

    # the same text only once
    texts: dict[str, list[str]] = {}
    for (name, number), (_, text) in {**ours, **std}.items():
        texts.setdefault(text, []).append(f"{name} {number}")
    for name, text in std_texts:
        texts.setdefault(text, []).append(name)

    rule = "=" * 78
    out = [
        "THIRD-PARTY NOTICES",
        "",
        "aic_jev_x64.dll and aic_jev_x64.so (the Jev extension of AI Commander) contain",
        "the work of others, listed here with the licence each package states and the",
        "address of its source. Their licence texts follow. Keep this file with the",
        "binaries when you pass them on.",
        "",
        "It says nothing about the licence of AI Commander itself.",
        "",
        "Written by extension/aic_jev/notices.py from the packages. Do not edit.",
        "Where a package can be had under one of several licences and MIT is among",
        "them, the MIT text is given.",
        "",
        "Packages (https://crates.io), as in Cargo.lock:",
        "",
        *(line for line, _ in ours.values()),
        "",
        f"Rust standard library {version} (commit {rust[0]}),",
        "licence MIT OR Apache-2.0, parts under other licences (see the texts),",
        "https://github.com/rust-lang/rust. It contains:",
        "",
        *(line for line, _ in std.values()),
        "",
        "Used only for building, not in the binaries:",
        ", ".join(sorted(BUILD_ONLY)) + ".",
    ]
    for text, names in texts.items():
        out += ["", rule, *names, rule, "", text]
    NOTICES.write_text("\n".join(out) + "\n", encoding="utf-8", newline="\n")
    print(f"written: {NOTICES.relative_to(HERE).as_posix()}, {len(ours)} packages, Rust {version} with {len(std)}, {len(texts)} texts")
    return check()


if __name__ == "__main__":
    raise SystemExit(write() if sys.argv[1:] == ["--write"] else check())
