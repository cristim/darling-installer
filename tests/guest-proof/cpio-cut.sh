#!/bin/sh
# darling-installer#24: a payload that ends early is an error, not an installed package
# Exit 0: fixed, 1: the bug, 2: setup failed. Self-contained: the packages are below, base64. Run it only in a
# disposable guest: it installs and removes packages of its own.
name=cpio-cut dir=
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
put 'control.pkg/Contents/Info.plist' 393 <<'EOF'
PD94bWwgdmVyc2lvbj0iMS4wIiBlbmNvZGluZz0iVVRGLTgiPz4KPCFET0NUWVBFIHBsaXN0IFBV
QkxJQyAiLS8vQXBwbGUvL0RURCBQTElTVCAxLjAvL0VOIiAiaHR0cDovL3d3dy5hcHBsZS5jb20v
RFREcy9Qcm9wZXJ0eUxpc3QtMS4wLmR0ZCI+CjxwbGlzdCB2ZXJzaW9uPSIxLjAiPgo8ZGljdD4K
CTxrZXk+Q0ZCdW5kbGVJZGVudGlmaWVyPC9rZXk+Cgk8c3RyaW5nPm9yZy5kYXJsaW5nLmd1ZXN0
LXRlc3QuY29udHJvbC5jcGlvLWN1dDwvc3RyaW5nPgoJPGtleT5DRkJ1bmRsZVNob3J0VmVyc2lv
blN0cmluZzwva2V5PgoJPHN0cmluZz4xPC9zdHJpbmc+Cgk8a2V5PklGUGtnRmxhZ0RlZmF1bHRM
b2NhdGlvbjwva2V5PgoJPHN0cmluZz4vPC9zdHJpbmc+CjwvZGljdD4KPC9wbGlzdD4K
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
put 'cut.pkg/Contents/Info.plist' 380 <<'EOF'
PD94bWwgdmVyc2lvbj0iMS4wIiBlbmNvZGluZz0iVVRGLTgiPz4KPCFET0NUWVBFIHBsaXN0IFBV
QkxJQyAiLS8vQXBwbGUvL0RURCBQTElTVCAxLjAvL0VOIiAiaHR0cDovL3d3dy5hcHBsZS5jb20v
RFREcy9Qcm9wZXJ0eUxpc3QtMS4wLmR0ZCI+CjxwbGlzdCB2ZXJzaW9uPSIxLjAiPgo8ZGljdD4K
CTxrZXk+Q0ZCdW5kbGVJZGVudGlmaWVyPC9rZXk+Cgk8c3RyaW5nPm9yZy5kYXJsaW5nLmd1ZXN0
LXRlc3QuY3V0PC9zdHJpbmc+Cgk8a2V5PkNGQnVuZGxlU2hvcnRWZXJzaW9uU3RyaW5nPC9rZXk+
Cgk8c3RyaW5nPjE8L3N0cmluZz4KCTxrZXk+SUZQa2dGbGFnRGVmYXVsdExvY2F0aW9uPC9rZXk+
Cgk8c3RyaW5nPi88L3N0cmluZz4KPC9kaWN0Pgo8L3BsaXN0Pgo=
EOF
put 'cut.pkg/Contents/Archive.pax.gz' 54 <<'EOF'
H4sIAAAAAAAC/zMwNwBBJGBoYGBmYmKADgwNsAJTJAVpmTmpDAWJlTn5iSlcAJHvNE9ZAAAA
EOF
put 'cut.pkg/Contents/Archive.bom' 185 <<'EOF'
Qk9NU3RvcmUAAAABAAAABgAAAHcAAAA0AAAAqwAAAA4CAAAAAe0AAAAAAAAAAAAAAAAAAAAAAQAA
AAAAAAAAAAAAAAEAAAABAAAAAC4AAAEAAQAAAAAAAAAAAAAAAgAAAAN0cmVlAAAAAQAAAAQAABAA
AAAAAQAAAAAGAAAAIAAAAAAAAAAgAAAAIAAAAEAAAAAIAAAASAAAAAYAAABOAAAAFAAAAGIAAAAV
AAAAAQAAAAUFUGF0aHM=
EOF

ins control || setup "an ordinary package does not install"
[ -f "$dir/target/control-file" ] || setup "the control file is missing"
check "the cut package is refused" not ins cut
check "it is an ordinary error, exit status 1" [ $rc -eq 1 ]
check "there is no receipt" absent "$receipts/org.darling.guest-test.cut.plist"
[ $bad = 0 ] && result ok
result bug
