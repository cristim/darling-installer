#!/bin/sh
# darling-installer#26: package names and install locations stay inside their directories
# Exit 0: fixed, 1: the bug, 2: setup failed. Self-contained: the packages are below, base64. Run it only in a
# disposable guest: it installs and removes packages of its own.
name=receipt-names dir=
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
put 'control.pkg/Contents/Info.plist' 398 <<'EOF'
PD94bWwgdmVyc2lvbj0iMS4wIiBlbmNvZGluZz0iVVRGLTgiPz4KPCFET0NUWVBFIHBsaXN0IFBV
QkxJQyAiLS8vQXBwbGUvL0RURCBQTElTVCAxLjAvL0VOIiAiaHR0cDovL3d3dy5hcHBsZS5jb20v
RFREcy9Qcm9wZXJ0eUxpc3QtMS4wLmR0ZCI+CjxwbGlzdCB2ZXJzaW9uPSIxLjAiPgo8ZGljdD4K
CTxrZXk+Q0ZCdW5kbGVJZGVudGlmaWVyPC9rZXk+Cgk8c3RyaW5nPm9yZy5kYXJsaW5nLmd1ZXN0
LXRlc3QuY29udHJvbC5yZWNlaXB0LW5hbWVzPC9zdHJpbmc+Cgk8a2V5PkNGQnVuZGxlU2hvcnRW
ZXJzaW9uU3RyaW5nPC9rZXk+Cgk8c3RyaW5nPjE8L3N0cmluZz4KCTxrZXk+SUZQa2dGbGFnRGVm
YXVsdExvY2F0aW9uPC9rZXk+Cgk8c3RyaW5nPi88L3N0cmluZz4KPC9kaWN0Pgo8L3BsaXN0Pgo=
EOF
put 'control.pkg/Contents/Archive.pax.gz' 79 <<'EOF'
H4sIAAAAAAAC/zMwNwBBJGBoYGBmYmKADgwNsAFDUyQFyfl5JUX5ObppmTmpDFAOlwGGBTgADguM
kTghQY6ePq5BioqKDAA1nnS5uAAAAA==
EOF
put 'control.pkg/Contents/Archive.bom' 185 <<'EOF'
Qk9NU3RvcmUAAAABAAAABgAAAHcAAAA0AAAAqwAAAA4CAAAAAe0AAAAAAAAAAAAAAAAAAAAAAQAA
AAAAAAAAAAAAAAEAAAABAAAAAC4AAAEAAQAAAAAAAAAAAAAAAgAAAAN0cmVlAAAAAQAAAAQAABAA
AAAAAQAAAAAGAAAAIAAAAAAAAAAgAAAAIAAAAEAAAAAIAAAASAAAAAYAAABOAAAAFAAAAGIAAAAV
AAAAAQAAAAUFUGF0aHM=
EOF
put 'escape.pkg/Contents/Info.plist' 379 <<'EOF'
PD94bWwgdmVyc2lvbj0iMS4wIiBlbmNvZGluZz0iVVRGLTgiPz4KPCFET0NUWVBFIHBsaXN0IFBV
QkxJQyAiLS8vQXBwbGUvL0RURCBQTElTVCAxLjAvL0VOIiAiaHR0cDovL3d3dy5hcHBsZS5jb20v
RFREcy9Qcm9wZXJ0eUxpc3QtMS4wLmR0ZCI+CjxwbGlzdCB2ZXJzaW9uPSIxLjAiPgo8ZGljdD4K
CTxrZXk+Q0ZCdW5kbGVJZGVudGlmaWVyPC9rZXk+Cgk8c3RyaW5nPi4uLy4uL2d1ZXN0LXRlc3Qt
ZXNjYXBlPC9zdHJpbmc+Cgk8a2V5PkNGQnVuZGxlU2hvcnRWZXJzaW9uU3RyaW5nPC9rZXk+Cgk8
c3RyaW5nPjE8L3N0cmluZz4KCTxrZXk+SUZQa2dGbGFnRGVmYXVsdExvY2F0aW9uPC9rZXk+Cgk8
c3RyaW5nPi9pZDwvc3RyaW5nPgo8L2RpY3Q+CjwvcGxpc3Q+Cg==
EOF
put 'escape.pkg/Contents/Archive.pax.gz' 77 <<'EOF'
H4sIAAAAAAAC/zMwNwBBJGBoYGBmYmKADgwNsAJTJAVpmTmpDAWJlTn5iSlcBhgG4wDYDTY0RuKE
BDl6+rgGKSoqMgAAPCkjubAAAAA=
EOF
put 'escape.pkg/Contents/Archive.bom' 266 <<'EOF'
Qk9NU3RvcmUAAAABAAAACQAAALAAAABMAAAA/AAAAA4CAAAAAe0AAAAAAAAAAAAAAAAAAAAAAQAA
AAAAAAAAAAAAAAEAAAABAAAAAC4AAQAAAAHtAAAAAAAAAAAAAAAAAAAAAAEAAAAAAAAAAAAAAAAC
AAAABAAAAAFmaWxlAAABAAIAAAAAAAAAAAAAAAIAAAADAAAABQAAAAZ0cmVlAAAAAQAAAAcAABAA
AAAAAgAAAAAJAAAAIAAAAAAAAAAgAAAAIAAAAEAAAAAIAAAASAAAAAYAAABOAAAAIAAAAG4AAAAI
AAAAdgAAAAkAAAB/AAAAHAAAAJsAAAAVAAAAAQAAAAgFUGF0aHM=
EOF
put 'location.pkg/Contents/Info.plist' 395 <<'EOF'
PD94bWwgdmVyc2lvbj0iMS4wIiBlbmNvZGluZz0iVVRGLTgiPz4KPCFET0NUWVBFIHBsaXN0IFBV
QkxJQyAiLS8vQXBwbGUvL0RURCBQTElTVCAxLjAvL0VOIiAiaHR0cDovL3d3dy5hcHBsZS5jb20v
RFREcy9Qcm9wZXJ0eUxpc3QtMS4wLmR0ZCI+CjxwbGlzdCB2ZXJzaW9uPSIxLjAiPgo8ZGljdD4K
CTxrZXk+Q0ZCdW5kbGVJZGVudGlmaWVyPC9rZXk+Cgk8c3RyaW5nPm9yZy5kYXJsaW5nLmd1ZXN0
LXRlc3QubG9jYXRpb248L3N0cmluZz4KCTxrZXk+Q0ZCdW5kbGVTaG9ydFZlcnNpb25TdHJpbmc8
L2tleT4KCTxzdHJpbmc+MTwvc3RyaW5nPgoJPGtleT5JRlBrZ0ZsYWdEZWZhdWx0TG9jYXRpb248
L2tleT4KCTxzdHJpbmc+Ly4uL291dHNpZGU8L3N0cmluZz4KPC9kaWN0Pgo8L3BsaXN0Pgo=
EOF
put 'location.pkg/Contents/Archive.pax.gz' 77 <<'EOF'
H4sIAAAAAAAC/zMwNwBBJGBoYGBmYmKADgwNsAJTJAVpmTmpDAWJlTn5iSlcBhgG4wDYDTY0RuKE
BDl6+rgGKSoqMgAAPCkjubAAAAA=
EOF
put 'location.pkg/Contents/Archive.bom' 185 <<'EOF'
Qk9NU3RvcmUAAAABAAAABgAAAHcAAAA0AAAAqwAAAA4CAAAAAe0AAAAAAAAAAAAAAAAAAAAAAQAA
AAAAAAAAAAAAAAEAAAABAAAAAC4AAAEAAQAAAAAAAAAAAAAAAgAAAAN0cmVlAAAAAQAAAAQAABAA
AAAAAQAAAAAGAAAAIAAAAAAAAAAgAAAAIAAAAEAAAAAIAAAASAAAAAYAAABOAAAAFAAAAGIAAAAV
AAAAAQAAAAUFUGF0aHM=
EOF
put 'climb.pkg/Contents/Info.plist' 385 <<'EOF'
PD94bWwgdmVyc2lvbj0iMS4wIiBlbmNvZGluZz0iVVRGLTgiPz4KPCFET0NUWVBFIHBsaXN0IFBV
QkxJQyAiLS8vQXBwbGUvL0RURCBQTElTVCAxLjAvL0VOIiAiaHR0cDovL3d3dy5hcHBsZS5jb20v
RFREcy9Qcm9wZXJ0eUxpc3QtMS4wLmR0ZCI+CjxwbGlzdCB2ZXJzaW9uPSIxLjAiPgo8ZGljdD4K
CTxrZXk+Q0ZCdW5kbGVJZGVudGlmaWVyPC9rZXk+Cgk8c3RyaW5nPm9yZy5kYXJsaW5nLmd1ZXN0
LXRlc3QuY2xpbWI8L3N0cmluZz4KCTxrZXk+Q0ZCdW5kbGVTaG9ydFZlcnNpb25TdHJpbmc8L2tl
eT4KCTxzdHJpbmc+MTwvc3RyaW5nPgoJPGtleT5JRlBrZ0ZsYWdEZWZhdWx0TG9jYXRpb248L2tl
eT4KCTxzdHJpbmc+L2JvbTwvc3RyaW5nPgo8L2RpY3Q+CjwvcGxpc3Q+Cg==
EOF
put 'climb.pkg/Contents/Archive.pax.gz' 77 <<'EOF'
H4sIAAAAAAAC/zMwNwBBJGBoYGBmYmKADgwNsAJTJAVpmTmpDAWJlTn5iSlcBhgG4wDYDTY0RuKE
BDl6+rgGKSoqMgAAPCkjubAAAAA=
EOF
put 'climb.pkg/Contents/Archive.bom' 354 <<'EOF'
Qk9NU3RvcmUAAAABAAAADAAAAPAAAABkAAABVAAAAA4CAAAAAe0AAAAAAAAAAAAAAAAAAAAAAQAA
AAAAAAAAAAAAAAEAAAABAAAAAC4AAQAAAAHtAAAAAAAAAAAAAAAAAAAAAAEAAAAAAAAAAAAAAAAC
AAAABAAAAAFmaWxlAAEAAAAB7QAAAAAAAAAAAAAAAAAAAAABAAAAAAAAAAAAAAAAAwAAAAcAAAAB
Li4vc2VudGluZWwAAAEAAwAAAAAAAAAAAAAAAgAAAAMAAAAFAAAABgAAAAgAAAAJdHJlZQAAAAEA
AAAKAAAQAAAAAAMAAAAADAAAACAAAAAAAAAAIAAAACAAAABAAAAACAAAAEgAAAAGAAAATgAAACAA
AABuAAAACAAAAHYAAAAJAAAAfwAAACAAAACfAAAACAAAAKcAAAAQAAAAtwAAACQAAADbAAAAFQAA
AAEAAAALBVBhdGhz
EOF

ins control || setup "an ordinary package does not install"
[ -f "$dir/target/control-file" ] || setup "the control file is missing"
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
[ $bad = 0 ] && result ok
result bug
