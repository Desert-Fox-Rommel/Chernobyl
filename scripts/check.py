#!/usr/bin/env python3
"""The quick check that runs on every pull request. Needs no models or textures.

    pip install gdtoolkit==4.8.0
    python scripts/check.py

It reads every GDScript and Python file for syntax errors, looks for links in
the documents that lead nowhere, and finds large files that missed Git LFS.
The game's own tests are in scripts/game-selftests.sh.
"""
import re
import shutil
import subprocess
import sys
from pathlib import Path
from urllib.parse import unquote

ROOT = Path(__file__).resolve().parents[1]
LINK = re.compile(r"!?\[[^\]]*\]\(([^)\s]+)\)")
FENCE = re.compile(r"^```.*?^```", re.M | re.S)


def git(*args: str) -> str:
    return subprocess.run(["git", *args], cwd=ROOT, capture_output=True, check=True).stdout.decode()


def gdscript(files: list[str]) -> list[str]:
    parser = shutil.which("gdparse")
    if parser is None:
        return ["gdparse is missing: pip install gdtoolkit==4.8.0"]
    bad = []
    names = [f for f in files if f.endswith(".gd")]
    for i in range(0, len(names), 40):
        run = subprocess.run([parser, *names[i:i + 40]], cwd=ROOT, capture_output=True, text=True)
        if run.returncode:
            bad.append((run.stdout + run.stderr).strip())
    return bad


def python(files: list[str]) -> list[str]:
    bad = []
    for f in files:
        if f.endswith(".py"):
            try:
                compile((ROOT / f).read_text(encoding="utf-8"), f, "exec")
            except SyntaxError as e:
                bad.append(f"{f}:{e.lineno}: {e.msg}")
    return bad


def links(files: list[str]) -> list[str]:
    bad = []
    for f in files:
        if not f.endswith(".md"):
            continue
        # code blocks are blanked line for line, so the line numbers stay right
        text = FENCE.sub(lambda m: "\n" * m[0].count("\n"), (ROOT / f).read_text(encoding="utf-8"))
        for n, line in enumerate(text.split("\n"), 1):
            for target in LINK.findall(line):
                path = unquote(target.split("#")[0])
                if not path or re.match(r"[a-z]+:", path):
                    continue
                if not ((ROOT / f).parent / path).exists():
                    bad.append(f"{f}:{n}: no such file: {target}")
    return bad


def lfs(files: list[str]) -> list[str]:
    """Files that .gitattributes gives to LFS but that were committed whole."""
    wanted = subprocess.run(["git", "check-attr", "--stdin", "-z", "filter"], cwd=ROOT, check=True,
        input="\0".join(files).encode(), capture_output=True).stdout.decode().split("\0")
    in_lfs = {wanted[i] for i in range(0, len(wanted) - 2, 3) if wanted[i + 2] == "lfs"}
    bad = []
    for entry in git("ls-tree", "-r", "-l", "-z", "HEAD").split("\0"):
        if entry:
            about, name = entry.split("\t", 1)
            size = about.split()[3]
            if name in in_lfs and size != "-" and int(size) > 1024:
                bad.append(f"{name}: {int(size) // 1024} KB in git itself. Run: git lfs install --local && "
                    f"git add --renormalize \"{name}\"")
    return bad


def main() -> int:
    files = [f for f in git("ls-files", "-z").split("\0") if f and (ROOT / f).exists()]
    failed = False
    for name, test in (("GDScript", gdscript), ("Python", python), ("links", links), ("Git LFS", lfs)):
        bad = test(files)
        print(f"{name}: {'FAIL' if bad else 'ok'}")
        for line in bad:
            print("  " + line.replace("\n", "\n  "))
        failed = failed or bool(bad)
    return int(failed)


if __name__ == "__main__":
    sys.exit(main())
