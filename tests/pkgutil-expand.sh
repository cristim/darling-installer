#!/bin/sh
# pkgutil --expand. Usage: pkgutil-expand.sh [PKGUTIL [PACKAGES]]. PACKAGES is what make-expand-pkgs.py wrote;
# without it the script runs that, which needs python3 (a Darling guest has none: make the packages outside).
set -u
pkgutil=${1:-pkgutil}
dir=$(mktemp -d "${TMPDIR:-/tmp}/pkgutil-expand.XXXXXX") || exit 2
trap 'chmod -R u+rwx "$dir"; rm -rf "$dir"' EXIT
pkgs=${2:-}
if [ -z "$pkgs" ]; then
    pkgs=$dir/pkgs
    python3 -I "$(dirname "$0")/make-expand-pkgs.py" "$pkgs" || exit 2
else
    pkgs=$(cd "$pkgs" && pwd) || exit 2
fi
case $pkgutil in */*) pkgutil=$(cd "$(dirname "$pkgutil")" && pwd)/$(basename "$pkgutil") ;; esac
mkdir "$dir/work" && cd "$dir/work" || exit 2
umask 022
bad=0
check() { what=$1; shift; "$@" || { echo "FAIL: $what"; bad=1; }; }
# GNU stat, or the one of macOS
mode() { stat -c %a "$1" 2>/dev/null || stat -f %Lp "$1"; }
modes() { want=$1; shift; for f; do check "$f has mode $want, not $(mode "$f")" [ "$(mode "$f")" = "$want" ]; done; }
# <status> <arguments...>: stdout and stderr go to ../out and ../err
run() {
    want=$1; shift
    "$pkgutil" --expand "$@" > ../out 2> ../err; rc=$?
    check "--expand $*: exit status $rc, not $want: $(cat ../err)" [ $rc -eq "$want" ]
}
says() { check "stderr is not '$1' but: $(cat ../err)" [ "$(cat ../err)" = "$1" ]; }

run 0 "$pkgs/comp.pkg" comp
check "success is silent" [ ! -s ../out -a ! -s ../err ]
check "Payload stays packed" [ "$(od -An -tx1 -N2 comp/Payload | tr -d ' ')" = 1f8b ]
check "Scripts is unpacked" [ "$(cat comp/Scripts/postinstall 2>/dev/null)" = '#!/bin/sh' ]
modes 755 comp comp/Scripts comp/Scripts/postinstall
modes 644 comp/PackageInfo comp/Payload
modes 600 comp/Scripts/mode0600.sh
modes 777 comp/Scripts/mode0777.sh
(umask 077; "$pkgutil" --expand "$pkgs/comp.pkg" private) || check "expand under umask 077" false
modes 700 private
modes 755 private/Scripts private/Scripts/postinstall
modes 777 private/Scripts/mode0777.sh

run 0 "$pkgs/product.pkg" product
check "the component is there" [ -f product/comp.pkg/Scripts/postinstall -a -f product/Distribution ]
check "an empty directory is there" [ -d product/Resources/empty.lproj ]
check "a resource called Scripts stays a file" [ -f product/Resources/Scripts ]
modes 700 product/comp.pkg
run 0 "$pkgs/noscripts.pkg" noscripts
check "no Scripts directory appears" [ ! -e noscripts/Scripts ]
run 0 "$pkgs/link.pkg" link
check "a link in Scripts stays a link" [ -L link/Scripts/s ]

mkdir empty full && echo marker > full/marker && echo marker > afile
for d in empty full full/ afile; do
    run 1 "$pkgs/comp.pkg" $d
    says "Error encountered while creating $d. Error 17: File exists"
done
check "what exists is untouched" [ "$(ls -A empty)$(ls -A full)$(cat afile)" = markermarker ]
run 1 "$pkgs/comp.pkg" no/such/dest
says "Error encountered while creating no/such/dest. Error 2: No such file or directory"
for p in missing.pkg notapkg.pkg zero.pkg .; do
    case $p in .) p=$pkgs ;; *) p=$pkgs/$p ;; esac
    run 1 "$p" fresh
    says "Could not open package for expansion: $p"
    check "$p: no directory is made" [ ! -e fresh ]
done
run 1 "$pkgs/comp.pkg"
check "one argument: the message" grep -q "^error: 'pkgutil --expand' requires two arguments$" ../err
run 1
check "no argument: no usage text" [ "$(grep -c . ../err)" = 1 ]
run 1 "$pkgs/comp.pkg" one two
check "three arguments: nothing is made" [ ! -e one -a ! -e two ]

for p in name-dotdot name-slash name-absolute scripts-dotdot through-link onto-link bad-scripts cut; do
    mkdir "$p"
    run 1 "$pkgs/$p.pkg" "$p/dest"
    check "$p: a message" [ -s ../err ]
    check "$p: nothing outside the destination" [ "$(ls -A "$p")" = dest -a ! -e escaped -a ! -e ../escaped -a ! -e /escaped ]
done

[ $bad = 0 ] && echo PASS && exit 0
exit 1
