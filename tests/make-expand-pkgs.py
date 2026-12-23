#!/usr/bin/env python3
"""Writes the packages of tests/pkgutil-expand.sh into OUTDIR."""
import gzip, os, struct, sys, zlib


def cpio(entries):
    out = b""
    for i, (name, mode, data) in enumerate(entries + [("TRAILER!!!", 0, b"")]):
        name = name.encode() + b"\0"
        out += b"070707" + b"".join(b"%06o" % v for v in (0, i, mode, 0, 0, 1, 0))
        out += b"%011o%06o%011o" % (0, len(name), len(data)) + name + data
    return gzip.compress(out, mtime=0)


def xar(tree):
    """tree: (name, mode, bytes or a list of entries); the data is stored as it is"""
    heap = b""

    def toc(entries):
        nonlocal heap
        text = ""
        for name, mode, body in entries:
            text += f"<file><name>{name}</name><mode>{mode:04o}</mode>"
            if isinstance(body, list):
                text += "<type>directory</type>" + toc(body)
            else:
                text += (f'<type>file</type><data><encoding style="application/octet-stream"/>'
                         f"<length>{len(body)}</length><offset>{len(heap)}</offset><size>{len(body)}</size></data>")
                heap += body
            text += "</file>"
        return text

    xml = f'<?xml version="1.0" encoding="UTF-8"?><xar><toc>{toc(tree)}</toc></xar>'.encode()
    packed = zlib.compress(xml)
    return b"xar!" + struct.pack(">HHQQI", 28, 1, len(packed), len(xml), 0) + packed + heap


F, D, L = 0o100000, 0o040000, 0o120000
info = ("PackageInfo", 0o644, b"<pkg-info/>\n")
payload = ("Payload", 0o644, gzip.compress(b"payload\n", mtime=0))


def scripts(*extra):
    return ("Scripts", 0o644, cpio([(".", D | 0o755, b""), ("./postinstall", F | 0o755, b"#!/bin/sh\n"),
                                    ("./mode0600.sh", F | 0o600, b"a\n"), ("./mode0777.sh", F | 0o777, b"b\n"), *extra]))


component = [info, payload, scripts()]
packages = {
    "comp": component,
    "product": [("Distribution", 0o644, b"<installer-gui-script/>\n"), ("comp.pkg", 0o700, component),
                ("Resources", 0o755, [("empty.lproj", 0o755, []), ("Scripts", 0o644, b"a resource\n")])],
    "noscripts": [info, payload],
    "link": [info, scripts(("./s", L | 0o755, b"postinstall"))],
    # each of these must be refused, and must not write anything outside the destination
    "name-dotdot": [("..", 0o755, [("escaped", 0o644, b"x")])],
    "name-slash": [("../escaped", 0o644, b"x")],
    "name-absolute": [info, scripts(("/escaped", F | 0o644, b"x"))],
    "scripts-dotdot": [info, scripts(("../../escaped", F | 0o644, b"x"))],
    "through-link": [info, scripts(("./out", L | 0o755, b"../.."), ("./out/escaped", F | 0o644, b"x"))],
    "onto-link": [info, scripts(("./out", L | 0o755, b"../../escaped"), ("./out", F | 0o644, b"x"))],
    "bad-scripts": [info, ("Scripts", 0o644, gzip.compress(b"not a cpio archive" * 9, mtime=0))],
}
out = sys.argv[1]
os.makedirs(out, exist_ok=True)
data = {name + ".pkg": xar(tree) for name, tree in packages.items()}
data["cut.pkg"] = data["comp.pkg"][:-40]
data["notapkg.pkg"] = b"this is not a package\n"
data["zero.pkg"] = b""
for name, content in data.items():
    with open(os.path.join(out, name), "wb") as f:
        f.write(content)
