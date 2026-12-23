#!/bin/sh
# darling-installer#25: a damaged flat package is reported; it does not hang or abort the installer
# Exit 0: fixed, 1: the bug, 2: setup failed. Self-contained: the packages are below, base64. Run it only in a
# disposable guest: it installs and removes packages of its own.
name=xar-damaged dir=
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
put 'control.pkg/Contents/Info.plist' 396 <<'EOF'
PD94bWwgdmVyc2lvbj0iMS4wIiBlbmNvZGluZz0iVVRGLTgiPz4KPCFET0NUWVBFIHBsaXN0IFBV
QkxJQyAiLS8vQXBwbGUvL0RURCBQTElTVCAxLjAvL0VOIiAiaHR0cDovL3d3dy5hcHBsZS5jb20v
RFREcy9Qcm9wZXJ0eUxpc3QtMS4wLmR0ZCI+CjxwbGlzdCB2ZXJzaW9uPSIxLjAiPgo8ZGljdD4K
CTxrZXk+Q0ZCdW5kbGVJZGVudGlmaWVyPC9rZXk+Cgk8c3RyaW5nPm9yZy5kYXJsaW5nLmd1ZXN0
LXRlc3QuY29udHJvbC54YXItZGFtYWdlZDwvc3RyaW5nPgoJPGtleT5DRkJ1bmRsZVNob3J0VmVy
c2lvblN0cmluZzwva2V5PgoJPHN0cmluZz4xPC9zdHJpbmc+Cgk8a2V5PklGUGtnRmxhZ0RlZmF1
bHRMb2NhdGlvbjwva2V5PgoJPHN0cmluZz4vPC9zdHJpbmc+CjwvZGljdD4KPC9wbGlzdD4K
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
put 'flatgood.pkg' 485 <<'EOF'
eGFyIQAcAAEAAAAAAAAA0AAAAAAAAAGyAAAAAHjavZHBasMwDEB/JfjeKS2l2UFRb4Pddlg/QNhK
ZubYIRaj6de3cVu6sZ13e4gHeki4Pw6h+pIp+xRbs36qTSXRJudj35rD+8vq2ewJjzwRarKEnQ9S
eXdRDWHkQeiN7Sf38hq7hFAmqPMotJgIBXFITqjebbcIBdGxMuF9U5V1DtIaHsfgLeulBZJV0VXW
SXgwQBgk9vpB62aDcGNMXZdFqUa4EWZ/kqtTCOG6CJaYb/GbR/wcErt/CG+aX92l80f5Iv0VDuX2
sLzhDCKQlB08cGtnLWluZm8gZm9ybWF0LXZlcnNpb249IjIiIGlkZW50aWZpZXI9Im9yZy5kYXJs
aW5nLmd1ZXN0LXRlc3QuZmxhdCIgdmVyc2lvbj0iMSIgaW5zdGFsbC1sb2NhdGlvbj0iLyIgYXV0
aD0ibm9uZSI+PHBheWxvYWQgaW5zdGFsbEtCeXRlcz0iMSIgbnVtYmVyT2ZGaWxlcz0iMSIvPjwv
cGtnLWluZm8+H4sIAAAAAAAC/zMwNwBBJGBoYGBmYmKADgwNsAJTJAVpmTmpDAWJlTn5iSlcBhgG
4wDYDTY0RuKEBDl6+rgGKSoqMgAAPCkjubAAAAA=
EOF
put 'mismatch.pkg' 493 <<'EOF'
eGFyIQAcAAEAAAAAAAAA1AAAAAAAAAGyAAAAAHjavZHBTsMwDIZfpcp9c7tN6w6ud0PixgEewErc
EpEmVWOhladnDUOA4Mztk/VL/2cbz5cxVK8yZ59iZ5ptbSqJNjkfh848Pd5tTuZMeOGZUJMl7H2Q
yrtr1BBGHoUe2L7wIPexTwhlgrpMQmsSoSCOyQnVx8MBoSA6Vib8bKqyLkE6w9MUvGW9ukCyKrrJ
OguPBgiDxEGfqWmPCDfG1PdZlGqEG2H2b0LNaY9QCOGjCFaZb/K7L/klJHb/IN62v7zLLj/M19Bf
4lBuD+sb3gEpD5QnPHBrZy1pbmZvIGZvcm1hdC12ZXJzaW9uPSIyIiBpZGVudGlmaWVyPSJvcmcu
ZGFybGluZy5ndWVzdC10ZXN0Lm1pc21hdGNoIiB2ZXJzaW9uPSIxIiBpbnN0YWxsLWxvY2F0aW9u
PSIvIiBhdXRoPSJub25lIj48cGF5bG9hZCBpbnN0YWxsS0J5dGVzPSIxIiBudW1iZXJPZkZpbGVz
PSIxIi8+PC9wa2ctaW5mbz4fiwgAAAAAAAL/MzA3AEEkYGhgYGZiYoAODA2wAlMkBWmZOakMBYmV
OfmJKVwGGAbjANgNNjRG4oQEOXr6uAYpKioyAAA8KSO5sAAAAA==
EOF
put 'dictionary.pkg' 483 <<'EOF'
eGFyIQAcAAEAAAAAAAAAzgAAAAAAAAGyAAAAAHj5IGgE872RQU7DQAxFrxLNvnVaVYTFj9khsesC
DmDNOGFEMhM1XhBOTzMtogjW7J6tL/0nG7dD63bb2lWafA4x9a17eX7c3LsHxrucGJY9o4uDVjGc
o46RZFQ+in+TXp9Sl0FlA1sm5TUJKogxB+X67nAAFUQQE8ZXUzXbMmjrZJqG6MXOLpS9qW1mO6mM
jhiDpt5eedfsQVdG7rpZjWvQlTDHD71kCoEuRbTK3Mjvv+WXIUv4B/Gm+eVdPH+Yr6G/xKncntY3
fAIikJQdPHBrZy1pbmZvIGZvcm1hdC12ZXJzaW9uPSIyIiBpZGVudGlmaWVyPSJvcmcuZGFybGlu
Zy5ndWVzdC10ZXN0LmRpY3QiIHZlcnNpb249IjEiIGluc3RhbGwtbG9jYXRpb249Ii8iIGF1dGg9
Im5vbmUiPjxwYXlsb2FkIGluc3RhbGxLQnl0ZXM9IjEiIG51bWJlck9mRmlsZXM9IjEiLz48L3Br
Zy1pbmZvPh+LCAAAAAAAAv8zMDcAQSRgaGBgZmJigA4MDbACUyQFaZk5qQwFiZU5+YkpXAYYBuMA
2A02NEbihAQ5evq4BikqKjIAADwpI7mwAAAA
EOF

ins control || setup "an ordinary package does not install"
[ -f "$dir/target/control-file" ] || setup "the control file is missing"
ins flatgood || setup "an ordinary flat package does not install"
[ -f "$dir/target/file" ] || setup "the file of the flat package is missing"
ins mismatch; check "size and length differ: exit status 1" [ $rc -eq 1 ]
check "size and length differ: the reason" grep -q "Damaged XAR file" "$dir/mismatch.log"
ins dictionary; check "table of contents wants a dictionary: exit status 1" [ $rc -eq 1 ]
check "table of contents wants a dictionary: the reason" grep -q "Damaged XAR file" "$dir/dictionary.log"
[ $bad = 0 ] && result ok
result bug
