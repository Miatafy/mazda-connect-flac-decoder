# gst-flac: FLAC decoder plugin for Mazda Connect

Builds `assets/gst-flac/libgstflac.so`, a GStreamer 0.10 plugin (elements
`flacdec`, `flacenc`, `flactag` and `mfyflacparse`) for the 74.00.324A CMU.
libFLAC is linked in statically, so the plugin is one file with no
`libFLAC.so` dependency. The stock firmware has GStreamer 0.10 and
`flacparse` but no FLAC decoder.

## Why mfyflacparse

Mazda's `media_player` builds its own FLAC chain: `typefind ! queue !
capsfilter ! <parser> ! flacdec ! audioconvert ! capsfilter ! volume !
alsasink`, with the parser element named in `/etc/race_mp_config.xml`. Its
capsfilter sets `audio/x-flac, endianness=1234, framed=TRUE, signed=TRUE,
width=16, depth=16, rate=44100, channels=2`, but the firmware's `flacparse`
(gst-plugins-good 0.10.30 audioparsers) accepts only `framed=false`, so the
link fails and nothing plays. `mfyflacparse` is that same parser with three
changes, applied by [mfyflacparse.patch](mfyflacparse.patch):

1. Sink caps are plain `audio/x-flac`, so it links after media_player's
   capsfilter. It still frames the byte stream itself.
2. Its GType is `MfyFlacParse`, not `GstFlacParse`, so it can live in the
   same process as the firmware's flacparse (GObject refuses a duplicate type
   name). [exports.map](exports.map) exports only `gst_plugin_desc`, so its
   `gst_flac_parse_*` functions stay local too.
3. The last frame is no longer dropped at EOS. Stock asks for more data when
   the remaining bytes equal the stream's minimum frame size, which the
   final, shortest frame usually does; it now accepts it while draining.

It is registered with rank NONE: it is used only where named (media_player's
configuration) and never autoplugged in place of the firmware's flacparse.

```sh
make            # fetch + verify sources, build image, build, check, install asset
make artifact-check   # same; the checks run on every build
```

`make` needs Docker with `linux/arm/v5` emulation and the extracted firmware at
`../firmware/rootfs_74` relative to the repository (override with
`TARGET_ROOTFS=/abs/path`). The first build compiles the SDK under emulation
and takes roughly 25 minutes; later builds reuse the image and take about a
minute. The output is reproducible: two separate image builds produced a
byte-identical plugin.

The top-level `make gst-flac` (part of `make assets`) runs this Makefile.

## Sources

Downloaded by `make fetch` and checked against [sources.sha256](sources.sha256)
on the host and again inside the image.

| Source | Why this version |
| --- | --- |
| glib 2.22.1 | Exactly the firmware's `libglib-2.0.so.0.2200.1`. Headers only. |
| gstreamer 0.10.35 | The firmware core reports 0.10.35. Headers only. |
| gst-plugins-base 0.10.35 | The firmware's audio/tag libs were built from 0.10.35. Headers only. |
| gst-plugins-good 0.10.30 | Released with core/base 0.10.35 (June 2011; requires >= 0.10.33); same version as the MZD-AIO plugin known to work on the CMU, and as the firmware's audioparsers. `ext/flac` plus `gst/audioparsers/gstflacparse.[ch]`, patched as below. |
| libFLAC 1.5.0 | Current upstream release, with all fixes since the 1.2.x/1.3.x libFLAC.so.8 that MZD-AIO ships. The 0.10.30 plugin uses only long-stable decoder/encoder API. |

The glib, GStreamer and gst-plugins-base trees are built only to supply
headers, generated headers and `pkg-config` files at the firmware's versions.
The plugin is linked against the firmware's own libraries from
`TARGET_ROOTFS` (as `mfy-relay`'s helpers are), never against these builds.
GStreamer core is configured with `--disable-loadsave` because the firmware
core has no XML load/save; its parser grammar gets a one-line Bison 3 fix
(see `build-sdk.sh`) that does not affect any header.
[configure-good.sh](configure-good.sh) applies
[mfyflacparse.patch](mfyflacparse.patch) to the unpacked tarball, runs
gst-plugins-good's `configure` only for `config.h`, and copies the `ext/flac`
sources and `gst/audioparsers/gstflacparse.[ch]`. The tarball itself stays
pinned and unmodified; the patch is the whole of our change.

libFLAC is configured static, PIC, without Ogg, C++, programs or threads.
`--exclude-libs,ALL` keeps its symbols local to the plugin, so it cannot clash
with any other libFLAC in the process.

## Build ABI

The builder is the same pinned `arm32v5/debian:stretch-slim` image (gcc 6.3,
binutils 2.28) as `mfy-relay/route-helper`: ARMv5TE, `-mfloat-abi=soft`, EABI5.
It links with `-z defs`, so every symbol must resolve at link time.

## Checks

`artifact-check-existing` (run on every build) requires:

- ELF ET_DYN, ARM, EABI5, soft-float flag, no `PT_INTERP`, stripped (no
  `.symtab`/debug sections), SONAME `libgstflac.so`, `gst_plugin_desc`
  the only exported symbol (so no `FLAC__*` or `gst_flac_parse_*`), no
  `GstFlacParse` type name (the firmware's), `MfyFlacParse` and all four
  element names present, libFLAC 1.5.0 embedded.
- [check-symbols.sh](check-symbols.sh): every `NEEDED` library exists in the
  firmware rootfs (none is libFLAC) and every undefined dynamic symbol,
  including its `GLIBC_` version, is defined by those firmware libraries.

`runtime-test` then runs the firmware's own `gst-inspect-0.10` and
`gst-launch-0.10`, loader and libraries (emulated) with only this plugin plus
the firmware's coreelements, coreindexers, audiotestsrc, audioconvert,
typefindfunctions and audioparsers. It checks that the plugin registers all
four elements and `mfyflacparse` has rank none, then, at 16-bit/44.1 kHz and
24-bit/96 kHz:

- lossless round trips: audiotestsrc to raw and to flacenc, then flacdec,
  then `cmp`;
- the same file through media_player's chain (typefind, queue, its
  `framed=TRUE` capsfilter, `mfyflacparse`, flacdec) is identical to the
  input, including the last frame, with the firmware's `flacparse` running
  in the same process;
- the firmware's `flacparse` in that chain fails with "could not link".

`flacdec` outputs 24-bit audio as right-justified 32-bit samples
(`width=32, depth=24`), as in every 0.10 release.

## Licensing

The plugin source is LGPL-2.1 (gst-plugins-good); libFLAC is BSD-3-Clause
(Xiph). Distributing the binary carries the LGPL obligation to provide the
corresponding source: the pinned tarballs plus this directory.

Modified files: `ext/flac/gstflac.c`, `gst/audioparsers/gstflacparse.c` and
`gst/audioparsers/gstflacparse.h` were changed for Miatafy ScreenTune on
2026-12-08 by [mfyflacparse.patch](mfyflacparse.patch), which describes each
change. The patch also adds a notice with the change and date to the top of
each modified file (LGPL-2.1 section 2a). Everything else is unmodified
upstream source.
