#!/usr/bin/env python3
"""Writes the guest tests of darling-installer#23 to #28 into OUTDIR. All packages are generated here."""
import base64, gzip, os, plistlib, struct, sys, zlib
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_bundle import bom, cpio

out = sys.argv[1]
F = 0o100644


def info(identifier, location):
    return plistlib.dumps({"CFBundleIdentifier": identifier, "CFBundleShortVersionString": "1",
                           "IFPkgFlagDefaultLocation": location})


def bundle(name, identifier, location, payload, entries=((0, 1, ".", True),)):
    return [(f"{name}.pkg/Contents/Info.plist", info(identifier, location)),
            (f"{name}.pkg/Contents/Archive.pax.gz", payload),
            (f"{name}.pkg/Contents/Archive.bom", bom(list(entries)))]


def gz(data):
    return gzip.compress(data, mtime=0)


def flat(name, identifier, length_delta=0, dictionary=False):
    """A flat package: PackageInfo and Payload in a xar file."""
    pkginfo = (f'<pkg-info format-version="2" identifier="{identifier}" version="1" install-location="/" auth="none">'
               '<payload installKBytes="1" numberOfFiles="1"/></pkg-info>').encode()
    payload = gz(cpio([("file", F, b"payload\n")]))
    toc = '<?xml version="1.0" encoding="UTF-8"?><xar><toc>'
    offset = 0
    for i, (n, d) in enumerate((("PackageInfo", pkginfo), ("Payload", payload)), 1):
        size = len(d) + (length_delta if n == "PackageInfo" else 0)
        toc += (f'<file id="{i}"><name>{n}</name><type>file</type><mode>0644</mode><data>'
                f'<encoding style="application/octet-stream"/><length>{len(d)}</length><offset>{offset}</offset>'
                f'<size>{size}</size></data></file>')
        offset += len(d)
    toc = (toc + "</toc></xar>").encode()
    if dictionary:
        c = zlib.compressobj(9, zlib.DEFLATED, 15, 8, zlib.Z_DEFAULT_STRATEGY, b"<?xml version")
        packed = c.compress(toc) + c.flush()
    else:
        packed = zlib.compress(toc, 9)
    header = b"xar!" + struct.pack(">HHQQI", 28, 1, len(packed), len(toc), 0)
    return [(f"{name}.pkg", header + packed + pkginfo + payload)]


HEAD = r'''#!/bin/sh
# darling-installer#@PR@: @WHAT@
# Exit 0: fixed, 1: the bug, 2: setup failed. Self-contained: the packages are below, base64. Run it only in a
# disposable guest: it installs and removes packages of its own.
name=@NAME@ dir=
result() { echo "MARK $name $1"; [ "$1" = ok ] && exit 0; exit 1; }
setup() { echo "setup: $*"; echo "MARK $name setup"; exit 2; }
receipts=/private/var/db/receipts
cleanup() {
	cd /
	case "$dir" in /private/tmp/guestproof.??????) rm -rf "$dir" ;; esac
}
trap cleanup EXIT
trap 'exit 2' HUP INT TERM
umask 022
dir=$(mktemp -d /private/tmp/guestproof.XXXXXX) || setup mktemp
mkdir "$dir/target" || setup mkdir
put() { # <file> <bytes>, base64 on stdin; cat: the guest's base64 may not reopen a here-document (darling-xnu#397)
	mkdir -p "$(dirname "$dir/$1")"
	cat | base64 --decode > "$dir/$1"
	[ "$(wc -c < "$dir/$1")" -eq "$2" ] || setup "$1 did not decode"
}
bad=0
check() { what=$1; shift; if "$@"; then echo "ok: $what"; else echo "FAIL: $what"; bad=1; fi; }
absent() { [ ! -e "$1" ] && [ ! -L "$1" ]; }
not() { ! "$@"; }
# <seconds> <command...>: exit status 124 when it had to be killed
limit() {
	secs=$1; shift
	"$@" & pid=$!
	n=0
	while kill -0 $pid 2>/dev/null; do
		[ $n -lt "$secs" ] || { kill -9 $pid; wait $pid 2>/dev/null; return 124; }
		sleep 1; n=$((n + 1))
	done
	wait $pid
}
ins() { # <package> [target]
	limit 40 installer -pkg "$dir/$1.pkg" -target "${2:-$dir/target}" > "$dir/$1.log" 2>&1; rc=$?
	echo "--- installer $1: exit status $rc"; cat "$dir/$1.log"
	return $rc
}
'''
CONTROL = r'''
ins control || setup "an ordinary package does not install"
[ -f "$dir/target/control-file" ] || setup "the control file is missing"
'''
END = '''
[ $bad = 0 ] && result ok
result bug
'''


def script(name, pr, what, files, body):
    s = HEAD.replace("@PR@", str(pr)).replace("@WHAT@", what).replace("@NAME@", name)
    files = bundle("control", f"org.darling.guest-test.control.{name}", "/",
                   gz(cpio([("control-file", F, b"control\n")]))) + files
    for path, data in files:
        s += f"put '{path}' {len(data)} <<'EOF'\n" + base64.encodebytes(data).decode() + "EOF\n"
    s += CONTROL + body.strip("\n") + "\n" + END.lstrip("\n")
    with open(f"{out}/{name}.sh", "w") as f:
        f.write(s)


T = "org.darling.guest-test."

# 23: the second member is short, so its ISIZE is far below the size of the whole stream
data = cpio([("first", F, b"1" * 20000), ("second", F, b"2" * 20000)])
script("gzip-members", 23, "a gzip payload is read to its end, not to the size in its last four bytes",
       bundle("members", T + "members", "/", gz(data[:30000]) + gz(data[30000:])), r'''
check "the package installs" ins members
check "the first file is whole" [ "$(cat "$dir/target/first" 2>/dev/null | wc -c)" -eq 20000 ]
check "the second file is whole" [ "$(cat "$dir/target/second" 2>/dev/null | wc -c)" -eq 20000 ]
''')

# 24: the archive ends without its trailer
data = cpio([("file", F, b"payload\n")])
cut = data[:data.rindex(b"070707")]
script("cpio-cut", 24, "a payload that ends early is an error, not an installed package",
       bundle("cut", T + "cut", "/", gz(cut)), r'''
check "the cut package is refused" not ins cut
check "it is an ordinary error, exit status 1" [ $rc -eq 1 ]
check "there is no receipt" absent "$receipts/org.darling.guest-test.cut.plist"
''')

# 25
script("xar-damaged", 25, "a damaged flat package is reported; it does not hang or abort the installer",
       flat("flatgood", T + "flat") + flat("mismatch", T + "mismatch", 7) + flat("dictionary", T + "dict", 0, True), r'''
ins flatgood || setup "an ordinary flat package does not install"
[ -f "$dir/target/file" ] || setup "the file of the flat package is missing"
ins mismatch; check "size and length differ: exit status 1" [ $rc -eq 1 ]
check "size and length differ: the reason" grep -q "Damaged XAR file" "$dir/mismatch.log"
ins dictionary; check "table of contents wants a dictionary: exit status 1" [ $rc -eq 1 ]
check "table of contents wants a dictionary: the reason" grep -q "Damaged XAR file" "$dir/dictionary.log"
''')

# 26
one = gz(cpio([("file", F, b"payload\n")]))
script("receipt-names", 26, "package names and install locations stay inside their directories",
       bundle("escape", "../../guest-test-escape", "/id", one, [(0, 1, ".", True), (1, 2, "file", False)])
       + bundle("location", T + "location", "/../outside", one)
       + bundle("climb", T + "climb", "/bom", one,
                [(0, 1, ".", True), (1, 2, "file", False), (1, 3, "../sentinel", False)]), r'''
mkdir "$dir/target/id" "$dir/target/bom" "$dir/outside"
echo sentinel > "$dir/target/sentinel"
absent /private/var/guest-test-escape.plist || setup "an old receipt is in the way"
check "an identifier with ../ is refused" not ins escape
check "no receipt outside the receipts directory" absent /private/var/guest-test-escape.plist
rm -f /private/var/guest-test-escape.plist /private/var/guest-test-escape.bom
check "an install location with .. is refused" not ins location
check "nothing is written outside the target" absent "$dir/outside/file"
ins climb || setup "the package with the climbing BOM name does not install"
uninstaller org.darling.guest-test.climb; echo "uninstaller: exit status $?"
check "its own file is removed" absent "$dir/target/bom/file"
check "a BOM name with ../ removes nothing outside" [ -f "$dir/target/sentinel" ]
''')

# 27
script("parent-dirs", 27, "parent directories missing from a payload get mode 0755, not the mode of the file",
       bundle("parents", T + "parents", "/", gz(cpio([("a/b/file", F, b"payload\n")]))), r'''
check "the package installs" ins parents
check "the file is there" [ -f "$dir/target/a/b/file" ]
m=$(stat -f %Lp "$dir/target/a" 2>&1); echo "mode of a: $m"
check "the parent directory has mode 755" [ "$m" = 755 ]
chmod -R u+rwx "$dir/target" 2>/dev/null
''')

# 28: a prefix that loses its last bytes names the directory next to it
script("receipt-utf8", 28, "receipt strings with other than ASCII characters are read whole",
       bundle("utf8", T + "utf8", "/", gz(cpio([("ufile", F, b"payload\n")])), [(0, 1, ".", True), (1, 2, "ufile", False)]), r'''
e=$(printf '\303\251')
mkdir -p "$dir/$e$e/data" "$dir/$e$e/dat" || setup "no directory with an accented name"
echo sentinel > "$dir/$e$e/dat/ufile"
ins utf8 "$dir/$e$e/data" || setup "the package does not install"
[ -f "$dir/$e$e/data/ufile" ] || setup "its file is missing"
pkgutil --pkg-info org.darling.guest-test.utf8 > "$dir/info"; cat "$dir/info"
check "pkgutil prints the whole location" grep -qF "$e$e/data/" "$dir/info"
uninstaller org.darling.guest-test.utf8; echo "uninstaller: exit status $?"
check "its file is removed" absent "$dir/$e$e/data/ufile"
check "the file of the same name in the next directory stays" [ -f "$dir/$e$e/dat/ufile" ]
''')
