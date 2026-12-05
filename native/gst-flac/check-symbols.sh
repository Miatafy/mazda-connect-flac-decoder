#!/bin/sh
# check-symbols.sh PLUGIN ROOTFS
#
# Fails unless every DT_NEEDED library of PLUGIN exists in the extracted
# firmware ROOTFS (and none is libFLAC), and every undefined dynamic symbol is
# defined by one of those libraries, with the same symbol version when the
# reference is versioned (GLIBC_x, GLIBCXX_x, ...). Weak references may stay
# unresolved, as the loader allows.
set -eu

plugin=$1
rootfs=$2
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

readelf -d "$plugin" | sed -n 's/.*(NEEDED).*\[\(.*\)\]/\1/p' > "$tmp/needed"
test -s "$tmp/needed" || { echo "error: no NEEDED entries" >&2; exit 1; }

status=0
: > "$tmp/defs"
while read -r lib; do
	case $lib in
	libFLAC*) echo "error: plugin needs $lib; libFLAC must be static" >&2
		status=1; continue ;;
	esac
	path=
	for d in lib usr/lib; do
		if [ -e "$rootfs/$d/$lib" ]; then path=$rootfs/$d/$lib; break; fi
	done
	if [ -z "$path" ]; then
		echo "error: NEEDED $lib is not in $rootfs/lib or /usr/lib" >&2
		status=1; continue
	fi
	echo "needed: $lib -> ${path#"$rootfs"}"
	# Defined dynamic symbols as name@version (or bare name).
	readelf --dyn-syms -W "$path" | awk '
		$7 != "UND" && ($5 == "GLOBAL" || $5 == "WEAK") && $8 != "" {
			s = $8; sub(/@@/, "@", s); print s
			n = s; sub(/@.*/, "", n); print n
		}' >> "$tmp/defs"
done < "$tmp/needed"
sort -u "$tmp/defs" -o "$tmp/defs"

# Undefined references: name[@version] and binding.
readelf --dyn-syms -W "$plugin" | awk '$7 == "UND" && $8 != "" { print $8, $5 }' |
	sed 's/ ([0-9]*)//' > "$tmp/undef"

total=0
while read -r sym bind; do
	total=$((total + 1))
	if grep -qxF "$sym" "$tmp/defs"; then continue; fi
	if [ "$bind" = WEAK ]; then
		echo "weak (unresolved, allowed): $sym"
		continue
	fi
	echo "error: $sym is not provided by the plugin's NEEDED firmware libraries" >&2
	status=1
done < "$tmp/undef"

versions=$(sed -n 's/^[^@ ]*@\([^ ]*\) .*/\1/p' "$tmp/undef" | sort -uV | tr '\n' ' ')
echo "undefined symbols checked: $total; required versions: ${versions:-none}"
[ "$status" -eq 0 ] && echo "symbols: all resolved by firmware libraries"
exit "$status"
