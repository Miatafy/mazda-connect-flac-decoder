#!/bin/sh
# Prepare gst-plugins-good 0.10.30 for the plugin build (run by the
# Dockerfile after build-sdk.sh). Configure only, for config.h; every plugin
# is disabled except the FLAC extension. mfyflacparse.patch is applied to the
# unpacked tarball; the ext/flac sources, gst/audioparsers/gstflacparse.[ch]
# and the private gst-libs/gst headers they include go to /opt/gst-good.
set -eu

SRC=/build/downloads
WORK=/build/work
SDK=/opt/gst-sdk
FLAC=/opt/flac
TARBALL=gst-plugins-good-0.10.30.tar.bz2

(cd "$SRC" && grep " $TARBALL\$" /build/sources.sha256 | sha256sum -c -)
mkdir -p "$WORK"
tar xf "$SRC/$TARBALL" -C "$WORK"
cd "$WORK/gst-plugins-good-0.10.30"
patch -p1 --no-backup-if-mismatch < /build/mfyflacparse.patch

PATH=$SDK/bin:$PATH LD_LIBRARY_PATH=$SDK/lib \
PKG_CONFIG_PATH=$SDK/lib/pkgconfig:$FLAC/lib/pkgconfig ./configure \
    --prefix=/usr --disable-nls --disable-gtk-doc --disable-examples \
    --disable-orc --disable-x --disable-schemas-install \
    --with-plugins= --enable-flac \
    --with-package-name="Miatafy ScreenTune GStreamer FLAC" \
    --with-package-origin="https://miatafy.com"
grep -q '^#define USE_FLAC\|^#define HAVE_' config.h

mkdir -p /opt/gst-good/gst
cp config.h /opt/gst-good/config.h
cp ext/flac/*.c ext/flac/*.h /opt/gst-good/
cp gst/audioparsers/gstflacparse.c gst/audioparsers/gstflacparse.h /opt/gst-good/
cp gst-libs/gst/*.h /opt/gst-good/gst/

rm -rf "$WORK"
