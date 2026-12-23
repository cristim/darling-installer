#!/bin/sh
# darling-installer#23: a gzip payload is read to its end, not to the size in its last four bytes
# Exit 0: fixed, 1: the bug, 2: setup failed. Self-contained: the packages are below, base64. Run it only in a
# disposable guest: it installs and removes packages of its own.
name=gzip-members dir=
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
put 'control.pkg/Contents/Info.plist' 397 <<'EOF'
PD94bWwgdmVyc2lvbj0iMS4wIiBlbmNvZGluZz0iVVRGLTgiPz4KPCFET0NUWVBFIHBsaXN0IFBV
QkxJQyAiLS8vQXBwbGUvL0RURCBQTElTVCAxLjAvL0VOIiAiaHR0cDovL3d3dy5hcHBsZS5jb20v
RFREcy9Qcm9wZXJ0eUxpc3QtMS4wLmR0ZCI+CjxwbGlzdCB2ZXJzaW9uPSIxLjAiPgo8ZGljdD4K
CTxrZXk+Q0ZCdW5kbGVJZGVudGlmaWVyPC9rZXk+Cgk8c3RyaW5nPm9yZy5kYXJsaW5nLmd1ZXN0
LXRlc3QuY29udHJvbC5nemlwLW1lbWJlcnM8L3N0cmluZz4KCTxrZXk+Q0ZCdW5kbGVTaG9ydFZl
cnNpb25TdHJpbmc8L2tleT4KCTxzdHJpbmc+MTwvc3RyaW5nPgoJPGtleT5JRlBrZ0ZsYWdEZWZh
dWx0TG9jYXRpb248L2tleT4KCTxzdHJpbmc+Lzwvc3RyaW5nPgo8L2RpY3Q+CjwvcGxpc3Q+Cg==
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
put 'members.pkg/Contents/Info.plist' 384 <<'EOF'
PD94bWwgdmVyc2lvbj0iMS4wIiBlbmNvZGluZz0iVVRGLTgiPz4KPCFET0NUWVBFIHBsaXN0IFBV
QkxJQyAiLS8vQXBwbGUvL0RURCBQTElTVCAxLjAvL0VOIiAiaHR0cDovL3d3dy5hcHBsZS5jb20v
RFREcy9Qcm9wZXJ0eUxpc3QtMS4wLmR0ZCI+CjxwbGlzdCB2ZXJzaW9uPSIxLjAiPgo8ZGljdD4K
CTxrZXk+Q0ZCdW5kbGVJZGVudGlmaWVyPC9rZXk+Cgk8c3RyaW5nPm9yZy5kYXJsaW5nLmd1ZXN0
LXRlc3QubWVtYmVyczwvc3RyaW5nPgoJPGtleT5DRkJ1bmRsZVNob3J0VmVyc2lvblN0cmluZzwv
a2V5PgoJPHN0cmluZz4xPC9zdHJpbmc+Cgk8a2V5PklGUGtnRmxhZ0RlZmF1bHRMb2NhdGlvbjwv
a2V5PgoJPHN0cmluZz4vPC9zdHJpbmc+CjwvZGljdD4KPC9wbGlzdD4K
EOF
put 'members.pkg/Contents/Archive.pax.gz' 196 <<'EOF'
H4sIAAAAAAAC/+3cMQqDQABEUY80Gxb3QImCTQIx90fERkRsbFK8N8Xc4qdl3U5J+lpzVHKq3662
1IzTd/51BQAAAAAAAAAAAAAAAAAAAAAAAIC/kJvFubYrzs3D8/N+dQ8AAAAAAAAAAAC4tgCyOukn
MHUAAB+LCAAAAAAAAv/tyCEOwCAUREGu8m9AqUAjEE1QhPufpUlVRZM61MxTu6UAAAAAAAAAAAAA
W+T69O/4fs/XWLNdo8+ISDe1CPKRDCgAAA==
EOF
put 'members.pkg/Contents/Archive.bom' 185 <<'EOF'
Qk9NU3RvcmUAAAABAAAABgAAAHcAAAA0AAAAqwAAAA4CAAAAAe0AAAAAAAAAAAAAAAAAAAAAAQAA
AAAAAAAAAAAAAAEAAAABAAAAAC4AAAEAAQAAAAAAAAAAAAAAAgAAAAN0cmVlAAAAAQAAAAQAABAA
AAAAAQAAAAAGAAAAIAAAAAAAAAAgAAAAIAAAAEAAAAAIAAAASAAAAAYAAABOAAAAFAAAAGIAAAAV
AAAAAQAAAAUFUGF0aHM=
EOF

ins control || setup "an ordinary package does not install"
[ -f "$dir/target/control-file" ] || setup "the control file is missing"
check "the package installs" ins members
check "the first file is whole" [ "$(cat "$dir/target/first" 2>/dev/null | wc -c)" -eq 20000 ]
check "the second file is whole" [ "$(cat "$dir/target/second" 2>/dev/null | wc -c)" -eq 20000 ]
[ $bad = 0 ] && result ok
result bug
