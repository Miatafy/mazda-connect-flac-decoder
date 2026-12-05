#!/bin/sh
# Build the compile-time SDK inside the pinned ARMv5/soft-float image:
#   /opt/gst-sdk  glib 2.22.1, GStreamer 0.10.35 core and gst-plugins-base
#                 0.10.35 libraries. Used only for headers, pkg-config and
#                 configure; the plugin is linked against the firmware's own
#                 libraries (see Makefile), not these.
#   /opt/flac     libFLAC 1.5.0 as a PIC static archive.
# configure-good.sh then prepares the gst-plugins-good 0.10.30 sources.
#
# Tarballs are copied in by the Dockerfile after `make fetch` verified them
# against sources.sha256; this script verifies them again.
set -eu

SRC=/build/downloads
WORK=/build/work
SDK=/opt/gst-sdk
FLAC=/opt/flac
JOBS=$(nproc)

export PKG_CONFIG_PATH=$SDK/lib/pkgconfig
export PATH=$SDK/bin:$PATH
export LD_LIBRARY_PATH=$SDK/lib

# One stage per Docker layer so a failure late in the chain does not rebuild
# glib under emulation.
unpack() {
	(cd "$SRC" && grep " $1\$" /build/sources.sha256 | sha256sum -c -)
	mkdir -p "$WORK"
	tar xf "$SRC/$1" -C "$WORK"
}

case ${1:?stage} in
glib)
unpack glib-2.22.1.tar.bz2
# glib: the firmware ships exactly 2.22.1. Building against its headers keeps
# inline helpers and macros (g_once_init_enter etc.) at the firmware's ABI.
cd "$WORK/glib-2.22.1"
./configure --prefix=$SDK --disable-gtk-doc --disable-man --disable-fam \
    --disable-selinux --disable-xattr --with-pcre=internal \
    CFLAGS="-O1 -g0"
make -j"$JOBS"
make install
;;

gstreamer)
unpack gstreamer-0.10.35.tar.bz2
# GStreamer core 0.10.35, the version the firmware's libgstreamer reports.
# Feature set matches the firmware: debug and parse on, XML load/save off
# (its libgstreamer exports no gst_xml_* and does not link libxml2).
cd "$WORK/gstreamer-0.10.35"
# Bison 3 no longer honours YYLEX_PARAM; declare the scanner argument the way
# GStreamer itself later did (upstream "parse: make grammar.y work with
# Bison 3"). Affects only how the SDK's own parser compiles.
sed -i 's/^%parse-param { void \*scanner }$/&\n%lex-param { void *scanner }/' \
    gst/parse/grammar.y
grep -q '^%lex-param { void \*scanner }$' gst/parse/grammar.y
./configure --prefix=$SDK --disable-loadsave --disable-nls --disable-docbook --disable-gtk-doc \
    --disable-tests --disable-examples --disable-check --disable-introspection \
    --disable-valgrind CFLAGS="-O1 -g0"
make -j"$JOBS"
make install
;;

base)
unpack gst-plugins-base-0.10.35.tar.bz2
# gst-plugins-base 0.10.35: only the libraries and pkg-config files.
cd "$WORK/gst-plugins-base-0.10.35"
./configure --prefix=$SDK --disable-nls --disable-gtk-doc --disable-examples \
    --disable-introspection --disable-orc --disable-x --disable-xvideo \
    --disable-xshm --disable-gnome_vfs --disable-gio --disable-alsa \
    --disable-cdparanoia --disable-ivorbis --disable-libvisual --disable-ogg \
    --disable-pango --disable-theora --disable-vorbis \
    CFLAGS="-O1 -g0"
make -j"$JOBS" -C gst-libs
make -C gst-libs install
make -C pkgconfig install
;;

flac)
unpack flac-1.5.0.tar.xz
# libFLAC 1.5.0: static, PIC, decoder+encoder library only. No Ogg (the
# 0.10.30 plugin never uses Ogg FLAC), no threads, no C++.
cd "$WORK/flac-1.5.0"
./configure --prefix=$FLAC --enable-static --disable-shared --with-pic \
    --disable-ogg --disable-cpplibs --disable-programs --disable-examples \
    --disable-doxygen-docs --disable-multithreading \
    --disable-version-from-git \
    CFLAGS="-O2 -mfloat-abi=soft"
make -j"$JOBS" -C src/libFLAC
make -C src/libFLAC install
make -C include install
test -f "$FLAC/lib/pkgconfig/flac.pc"
;;

*) echo "unknown stage $1" >&2; exit 2 ;;
esac

rm -rf "$WORK"
