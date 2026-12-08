# FLAC decoder for Mazda Connect

The source of the GStreamer FLAC plugin (`libgstflac.so`) that ScreenTune's
"FLAC playback from USB" add-on installs on Mazda Connect head units running
firmware 74.00. Stock 74.00 firmware can't play FLAC: its player is configured
for a decoder Mazda never shipped, and it feeds its FLAC parser a stream the
firmware's own parser refuses. This plugin supplies a decoder (`flacdec`) and
a parser the player can use (`mfyflacparse`).

This repository is the complete corresponding source required by the plugin's
licence. ScreenTune's full list of open-source software, with licences and
notices, is at <https://miatafy.com/open-source/>.

## What's here

| Part | Licence |
| --- | --- |
| GStreamer FLAC plugin: gst-plugins-good 0.10.30 `ext/flac` and `gst/audioparsers/gstflacparse.[ch]`, modified by [`mfyflacparse.patch`](native/gst-flac/mfyflacparse.patch) (2026-12-08) | LGPL-2.1-or-later ([text](licenses/LGPL-2.1.txt)) |
| libFLAC 1.5.0, linked into the plugin statically | BSD-3-Clause ([text](licenses/libFLAC-BSD-3-Clause.txt)) |
| Build scripts in [`native/gst-flac/`](native/gst-flac/) | Same as the plugin |

Each GitHub release is named after the ScreenTune release that first ships
that build (for example `screentune-1.3.6`). It carries the build scripts at
that tag and, as release assets, the unmodified upstream tarballs the build
uses: GLib 2.22.1, GStreamer 0.10.35, gst-plugins-base 0.10.35 (headers
only), gst-plugins-good 0.10.30 and flac 1.5.0. Their SHA-256 sums are in
[`native/gst-flac/sources.sha256`](native/gst-flac/sources.sha256).

Changes to the unpacked upstream sources:

- [`mfyflacparse.patch`](native/gst-flac/mfyflacparse.patch), applied to
  gst-plugins-good: registers gst-plugins-good's FLAC parser as
  `mfyflacparse` (rank none, its own type name), accepting any
  `audio/x-flac` and keeping a stream's last frame at end of stream. Its
  header explains each change.
- [`build-sdk.sh`](native/gst-flac/build-sdk.sh), for the headers the plugin
  is compiled against: GStreamer core is configured with `--disable-loadsave`,
  and its parser grammar gets a one-line Bison 3 fix.

## Building

See [`native/gst-flac/README.md`](native/gst-flac/README.md). The build needs
Docker with `linux/arm/v5` emulation. It links against the libraries of a
Mazda Connect 74.00 root filesystem, which Mazda does not license for
redistribution, so it is not included: copy `/usr/lib` and `/lib` from your
own head unit and pass that directory as `TARGET_ROOTFS`. The output is
`assets/gst-flac/libgstflac.so`. The build is reproducible: with the same
firmware libraries it produces the same bytes as the shipped plugin (SHA-256
`2c3e300cf580f5273e460475dd2d8208b78edfc8ed400fdb941ca5134a50139b` for
`screentune-1.3.6`).

To use a modified plugin, replace `/usr/lib/gstreamer-0.10/libgstflac.so` on
the head unit with your build.

## Contact

Questions about this plugin or its source: support@miatafy.com.
