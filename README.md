# FLAC decoder for Mazda Connect

The source of the GStreamer FLAC plugin (`libgstflac.so`) that ScreenTune's
"FLAC playback from USB" add-on installs on Mazda Connect head units running
firmware 74.00. Stock 74.00 firmware lists FLAC files on a USB drive but can't
play them, because its player is configured for a decoder Mazda never shipped.
This plugin supplies one.

This repository is the complete corresponding source required by the plugin's
licence. ScreenTune's full list of open-source software, with licences and
notices, is at <https://miatafy.com/open-source/>.

## What's here

| Part | Licence |
| --- | --- |
| GStreamer FLAC plugin: gst-plugins-good 0.10.30 `ext/flac`, unmodified | LGPL-2.1-or-later ([text](licenses/LGPL-2.1.txt)) |
| libFLAC 1.5.0, linked into the plugin statically | BSD-3-Clause ([text](licenses/libFLAC-BSD-3-Clause.txt)) |
| Build scripts in [`native/gst-flac/`](native/gst-flac/) | Same as the plugin |

Each GitHub release is named after the ScreenTune release that first ships
that build (for example `screentune-1.3.6`). It carries the build scripts at
that tag and, as release assets, the unmodified upstream tarballs the build
uses: GLib 2.22.1, GStreamer 0.10.35, gst-plugins-base 0.10.35 (headers
only), gst-plugins-good 0.10.30 and flac 1.5.0. Their SHA-256 sums are in
[`native/gst-flac/sources.sha256`](native/gst-flac/sources.sha256).

Two build changes are made to the unpacked upstream sources, both in
[`build-sdk.sh`](native/gst-flac/build-sdk.sh): GStreamer core is configured
with `--disable-loadsave`, and its parser grammar gets a one-line Bison 3
fix. The plugin's own sources are not modified.

## Building

See [`native/gst-flac/README.md`](native/gst-flac/README.md). The build needs
Docker with `linux/arm/v5` emulation. It links against the libraries of a
Mazda Connect 74.00 root filesystem, which Mazda does not license for
redistribution, so it is not included: copy `/usr/lib` and `/lib` from your
own head unit and pass that directory as `TARGET_ROOTFS`. The output is
`assets/gst-flac/libgstflac.so`. The build is reproducible: with the same
firmware libraries it produces the same bytes as the shipped plugin (SHA-256
`e875d00767875bffe9485c73b024d0da7a4ce6b2019fc36c245764278984b591` for
`screentune-1.3.6`).

To use a modified plugin, replace `/usr/lib/gstreamer-0.10/libgstflac.so` on
the head unit with your build.

## Contact

Questions about this plugin or its source: support@miatafy.com.
