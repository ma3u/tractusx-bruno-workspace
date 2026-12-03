#!/usr/bin/env python3
"""Copy the glossary table of GLOSSARY.md into the Overview of every collection in this workspace.

The table goes between <!-- glossary:begin --> and <!-- glossary:end --> at the end of the Overview: in
opencollection.yml (docs.content), collection.bru (docs { }) and OVERVIEW.md. Run it again after editing
GLOSSARY.md; it replaces the old copy. Usage: tools/sync-glossary.py [collection folder ...]
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
BEGIN, END = "<!-- glossary:begin -->", "<!-- glossary:end -->"


def section():
    text = (ROOT / "GLOSSARY.md").read_text()
    table = text[text.index(BEGIN) + len(BEGIN):text.index(END)].strip("\n")
    return [BEGIN, "## Words and acronyms (all collections)", "", *table.split("\n"), "", END]


def merge(lines, sec):
    """lines: the Overview, without indentation. Replace the old section or append the new one."""
    if BEGIN in lines and END in lines:
        a, b = lines.index(BEGIN), lines.index(END)
        return lines[:a] + sec + lines[b + 1:]
    while lines and not lines[-1].strip():
        lines.pop()
    return lines + [""] + sec


def block(path, start_re, is_end):
    """Rewrite the indented block that follows the line matching start_re."""
    src = path.read_text().split("\n")
    start = next(i for i, l in enumerate(src) if re.match(start_re, l)) + 1
    end = start
    while end < len(src) and not is_end(src[end]):
        end += 1
    body = src[start:end]
    indent = min(len(l) - len(l.lstrip()) for l in body if l.strip())
    plain = [l[indent:] for l in body]
    new = [(" " * indent + l) if l.strip() else "" for l in merge(plain, section_lines)]
    path.write_text("\n".join(src[:start] + new + src[end:]))


def yml(path):
    lines = path.read_text().split("\n")
    i = next(i for i, l in enumerate(lines) if l.startswith("docs:"))
    content = next(j for j in range(i, len(lines)) if re.match(r"^\s+content: \|", lines[j]))
    ind = len(lines[content]) - len(lines[content].lstrip())
    block(path, re.escape(lines[content]) + "$",
          lambda l: bool(l.strip()) and len(l) - len(l.lstrip()) <= ind)


def bru(path):
    block(path, r"^docs \{$", lambda l: l == "}")


def md(path):
    path.write_text("\n".join(merge(path.read_text().rstrip("\n").split("\n"), section_lines)) + "\n")


section_lines = section()
folders = [pathlib.Path(a) for a in sys.argv[1:]] or sorted(
    p for p in (ROOT / "collections").iterdir() if p.is_dir())
for f in folders:
    done = []
    if (f / "opencollection.yml").exists():
        yml(f / "opencollection.yml"); done.append("opencollection.yml")
    if (f / "collection.bru").exists():
        bru(f / "collection.bru"); done.append("collection.bru")
    if (f / "OVERVIEW.md").exists():
        md(f / "OVERVIEW.md"); done.append("OVERVIEW.md")
    print(f"{f.name}: {', '.join(done) or 'no overview found'}")
