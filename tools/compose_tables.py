#!/usr/bin/env python3
# Writes data/x11-locale/, the X locale data input.compose_files
# falls back to when the system has no X locale directory, from libX11's
# sources (tools/sources.txt pins the release; tools/compose_tables.sh
# fetches it and runs this):
#
#   tools/compose_tables.py <libx11-src> [out-dir]
#
# The files are made as libX11's nls/Makefile makes them: each .pre file
# through the C preprocessor (`cpp -undef -traditional`, WCHAR32=1) and
# cpprules.in's CPP_SED_MAGIC; compose.dir and locale.alias then get the
# extra "name: value" lines of nls/Makefile.am. The installed X locale
# directory's path (X11_LOCALEDATADIR, used by include statements) becomes
# %S, which the reader expands to the directory in use.
#
# Files are handled as bytes (locale.alias is not all UTF-8), as libX11's
# build does with LC_CTYPE=C. Output, each file gzip-compressed (mtime 0):
#   compose.dir.gz, locale.alias.gz
#   <n>.gz: each distinct Compose file once
#   index: lines "<locale directory> <n>", the Compose file of each
#     locale directory
# Only the Compose files UTF-8 locales use are kept: those compose.dir names
# for a locale whose codeset is UTF-8, and the files they include. The
# reader sends every other codeset to its locale's UTF-8 variant, and the
# rest of libX11's files are in legacy encodings it cannot read.
import gzip
import hashlib
import os
import re
import subprocess
import sys


def cpp(path):
    with open(path, "rb") as f:
        out = subprocess.run(["cpp", "-undef", "-traditional", "-DWCHAR32=1"], stdin=f, capture_output=True,
                             check=True).stdout.decode("latin-1")
    lines = []
    for line in out.split("\n"):
        if re.match(r"^#  *[0-9][0-9]*  *.*$", line) or re.match(r"^#line  *[0-9][0-9]*  *.*$", line):
            continue
        if re.match(r"^[\t ]*XCOMM$", line) or re.match(r"^[\t ]*XCOMM[^a-zA-Z0-9_]", line):
            line = line.replace("XCOMM", "#", 1)
        if re.match(r"^[\t ]*XHASH", line):
            line = line.replace("XHASH", "#", 1)
        line = line.replace("X11_LOCALEDATADIR", "%S")
        if line.endswith("@@"):
            line = line[:-2] + "\\"
        if line == "":
            continue
        lines.append(line + "\n")
    return "".join(lines)


def name_value_file(path):
    """compose.dir / locale.alias: the "name: value" lines without the
    colon, before the whole preprocessed file (nls/Makefile.am)."""
    l1 = cpp(path)
    l2 = []
    for line in l1.splitlines():
        if re.match(r"^[^#][^\t ]*:", line):
            line = line.replace(":", "", 1)
        if re.match(r"^[^#].*[\t ].*:", line):
            continue
        l2.append(line + "\n")
    return "".join(l2) + l1


def write_gz(path, text):
    with open(path, "wb") as f:
        f.write(gzip.compress(text.encode("latin-1"), compresslevel=9, mtime=0))


def main():
    src = os.path.join(sys.argv[1], "nls")
    out = sys.argv[2] if len(sys.argv) > 2 else os.path.join(os.path.dirname(__file__), "..", "data",
                                                                   "x11-locale")
    os.makedirs(out, exist_ok=True)
    for name in os.listdir(out):
        os.remove(os.path.join(out, name))
    compose_dir = name_value_file(os.path.join(src, "compose.dir.pre"))
    write_gz(os.path.join(out, "compose.dir.gz"), compose_dir)
    wanted = set()
    for line in compose_dir.splitlines():
        m = re.match(r"^([^#\s][^\s:]*)/Compose:?\s+(\S+)", line)
        if m and "." in m.group(2) and re.sub(r"[^a-z0-9]", "", m.group(2).split(".", 1)[1].split("@")[0].lower()) == "utf8":
            wanted.add(m.group(1))
    write_gz(os.path.join(out, "locale.alias.gz"), name_value_file(os.path.join(src, "locale.alias.pre")))
    texts = {}
    pending = sorted(wanted)
    while pending:
        d = pending.pop()
        if d in texts:
            continue
        texts[d] = cpp(os.path.join(src, d, "Compose.pre"))
        for inc in re.findall(r'^include "%S/([^/"]+)/Compose"', texts[d], re.M):
            pending.append(inc)
    stored, index = {}, []
    for d in sorted(texts):
        text = texts[d]
        digest = hashlib.sha256(text.encode("latin-1")).hexdigest()
        if digest not in stored:
            stored[digest] = len(stored) + 1
            write_gz(os.path.join(out, "%d.gz" % stored[digest]), text)
        index.append("%s %d" % (d, stored[digest]))
    with open(os.path.join(out, "index"), "w", encoding="utf-8") as f:
        f.write("\n".join(index) + "\n")
    total = sum(os.path.getsize(os.path.join(out, n)) for n in os.listdir(out))
    print(out, len(index), "locale directories,", len(stored), "distinct Compose files,", total, "bytes")


main()
