# ScreenTune open-source components

ScreenTune, made by Miatafy, installs some open-source software on Mazda
Connect head units. This repository holds the complete corresponding source
for the components whose licences require it, along with the scripts that
build each one. Every component is tagged by the ScreenTune release that ships
it.

The full list of open-source software in ScreenTune, with licences and
notices, is at <https://miatafy.com/open-source/>.

## Components

| Component | Shipped as | Licence | Source here |
| --- | --- | --- | --- |
| GStreamer FLAC plugin (gst-plugins-good 0.10.30, `ext/flac`) with libFLAC 1.5.0 linked in statically | `libgstflac.so` (the "FLAC playback from USB" add-on) | Plugin: LGPL-2.1-or-later ([text](licenses/LGPL-2.1.txt)). libFLAC: BSD-3-Clause ([text](licenses/libFLAC-BSD-3-Clause.txt)) | [`native/gst-flac/`](native/gst-flac/) plus the upstream tarballs on each release |

## Getting the exact source of a release

Each GitHub release here (for example `screentune-1.3.6`) carries:

- the build scripts in this repository at that tag, under `native/gst-flac/`;
- the unmodified upstream tarballs the build uses, as release assets, with
  their SHA-256 sums in [`native/gst-flac/sources.sha256`](native/gst-flac/sources.sha256).

Two build changes are made to the unpacked upstream sources, both in
[`build-sdk.sh`](native/gst-flac/build-sdk.sh): GStreamer core is configured
with `--disable-loadsave`, and its parser grammar gets a one-line Bison 3
fix. The plugin's own sources (`ext/flac`) are not modified.

## Building

See [`native/gst-flac/README.md`](native/gst-flac/README.md). The build needs
Docker with `linux/arm/v5` emulation. It links against the libraries of a
Mazda Connect 74.00 root filesystem, which Mazda does not license for
redistribution, so it is not included: copy `/usr/lib` and `/lib` from your
own head unit and pass that directory as `TARGET_ROOTFS`. The output is
`assets/gst-flac/libgstflac.so`, and the build is reproducible: with the same
firmware libraries it produces the same bytes as the shipped plugin.

To use a modified plugin, replace `/usr/lib/gstreamer-0.10/libgstflac.so` on
the head unit with your build.

## Contact

Questions about these components or their source: support@miatafy.com.
