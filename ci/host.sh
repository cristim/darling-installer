#!/bin/bash
# <source tree> <build dir> [compiler flags]: builds installer/pkgutil/uninstaller for the host, as tests/host-paths.sh of #26 does.
set -eu
src=$1/src; b=$2; shift 2; mkdir -p "$b/db"
S=$(dirname "$(readlink -f "$(command -v swift)")")/../lib/swift; S=$(cd "$S" && pwd)
export src b S; flags="$*"; export flags
for f in "$src"/main*.cpp "$src"/pkg/{Installer,BundlePackage,PackageInfoXml,ReceiptsDb,Uninstaller,InstallerDelegate,Expand}.cpp "$src"/bom/*.cpp "$src"/archive/*.cpp; do
	case $f in */main-test.cpp) continue ;; esac
	[ -e "$f" ] && echo "$f"
done | xargs -P 4 -I{} bash -c 'clang++ -std=c++11 -fblocks -D_FILE_OFFSET_BITS=64 -DRECEIPTS_DIR="\"$b/db/receipts\"" -I"$src" \
	-include algorithm -include stdexcept -include cstring -isystem "$S" $(pkg-config --cflags libxml-2.0) $flags -w -c "$1" -o "$b/$(basename "$1" .cpp).o"' _ {}
clang++ -no-pie $flags "$b"/*.o -o "$b/installer" -L"$S/linux" -Wl,-rpath,"$S/linux" -Wl,--unresolved-symbols=ignore-all -lFoundation -lBlocksRuntime -lxml2 -lz -llzma -lbz2
ln -sf installer "$b/pkgutil"; ln -sf installer "$b/uninstaller"
