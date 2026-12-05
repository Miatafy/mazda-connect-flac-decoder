# gst-flac: FLAC decoder plugin for Mazda Connect

Builds `assets/gst-flac/libgstflac.so`, a GStreamer 0.10 plugin (elements
`flacdec`, `flacenc`, `flactag`) for the 74.00.324A CMU. libFLAC is linked in
statically, so the plugin is one file with no `libFLAC.so` dependency. The
stock firmware has GStreamer 0.10 and `flacparse` but no FLAC decoder.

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
| gst-plugins-good 0.10.30 | Released with core/base 0.10.35 (June 2011; requires >= 0.10.33); same version as the MZD-AIO plugin known to work on the CMU. Unmodified `ext/flac`. |
| libFLAC 1.5.0 | Current upstream release, with all fixes since the 1.2.x/1.3.x libFLAC.so.8 that MZD-AIO ships. The 0.10.30 plugin uses only long-stable decoder/encoder API. |

The glib, GStreamer and gst-plugins-base trees are built only to supply
headers, generated headers and `pkg-config` files at the firmware's versions.
The plugin is linked against the firmware's own libraries from
`TARGET_ROOTFS` (as `mfy-relay`'s helpers are), never against these builds.
GStreamer core is configured with `--disable-loadsave` because the firmware
core has no XML load/save; its parser grammar gets a one-line Bison 3 fix
(see `build-sdk.sh`) that does not affect any header.
[configure-good.sh](configure-good.sh) runs gst-plugins-good's `configure`
only for `config.h` and copies the unmodified `ext/flac` sources.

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
  exported, no `FLAC__*` exported, libFLAC 1.5.0 embedded.
- [check-symbols.sh](check-symbols.sh): every `NEEDED` library exists in the
  firmware rootfs (none is libFLAC) and every undefined dynamic symbol,
  including its `GLIBC_` version, is defined by those firmware libraries.

`runtime-test` then runs the firmware's own `gst-inspect-0.10` and
`gst-launch-0.10`, loader and libraries (emulated) with only this plugin plus
the firmware's coreelements, audiotestsrc and audioconvert: it inspects
`flacdec` and checks lossless round trips (audiotestsrc to raw and to flacenc,
then flacdec, then `cmp`) at 16-bit/44.1 kHz and 24-bit/96 kHz.

`flacdec` outputs 24-bit audio as right-justified 32-bit samples
(`width=32, depth=24`), as in every 0.10 release.

## Licensing

The plugin source is LGPL-2.1 (gst-plugins-good); libFLAC is BSD-3-Clause
(Xiph). Distributing the binary carries the LGPL obligation to provide the
corresponding source: the pinned tarballs plus this directory.
