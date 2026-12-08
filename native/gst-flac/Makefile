# GStreamer 0.10 FLAC decoder plugin for Mazda Connect 74.00.324A
# (flacdec, flacenc, flactag, and the mfyflacparse parser for media_player).
#
#   make             fetch + verify sources, build the pinned ARMv5/soft-float
#                    builder image, build the plugin, check it, and install it
#                    at ../../assets/gst-flac/libgstflac.so
#   make artifact-check
#                    rebuild in the container and run every check (static
#                    ELF/symbol checks and a decode run under the firmware's
#                    own loader, gst-launch and GStreamer libraries)
#
# Targets ending in -existing and `plugin` run inside the builder container.
# See README.md.

REPO_ROOT     := $(abspath ../..)
TARGET_ROOTFS ?= $(abspath $(REPO_ROOT)/../firmware/rootfs_74)
ASSET         := $(REPO_ROOT)/assets/gst-flac/libgstflac.so

DOCKER_IMG      ?= mfy-gst-flac-builder
DOCKER_PLATFORM ?= linux/arm/v5

SOURCES = \
	https://download.gnome.org/sources/glib/2.22/glib-2.22.1.tar.bz2 \
	https://gstreamer.freedesktop.org/src/gstreamer/gstreamer-0.10.35.tar.bz2 \
	https://gstreamer.freedesktop.org/src/gst-plugins-base/gst-plugins-base-0.10.35.tar.bz2 \
	https://gstreamer.freedesktop.org/src/gst-plugins-good/gst-plugins-good-0.10.30.tar.bz2 \
	https://downloads.xiph.org/releases/flac/flac-1.5.0.tar.xz

# ---- inside the container -------------------------------------------------
BUILDDIR  = build
FWLIB     = $(BUILDDIR)/fwlib
GOOD      = /opt/gst-good
SDK       = /opt/gst-sdk
FLAC      = /opt/flac
CC       ?= cc
STRIP    ?= strip
OBJCOPY  ?= objcopy

PLUGIN_SRCS = gstflac.c gstflacdec.c gstflacenc.c gstflactag.c gstflacparse.c
PLUGIN_OBJS = $(addprefix $(BUILDDIR)/,$(PLUGIN_SRCS:.c=.o))

# Same ABI as the mfy-relay helpers: Debian armel (ARMv5TE), soft float.
CFLAGS_TARGET = -O2 -g0 -mfloat-abi=soft -fPIC -Wall -Wno-deprecated-declarations
PKG_CFLAGS = $(shell PKG_CONFIG_PATH=$(SDK)/lib/pkgconfig:$(FLAC)/lib/pkgconfig \
	pkg-config --cflags gstreamer-0.10 gstreamer-base-0.10 \
	gstreamer-audio-0.10 gstreamer-tag-0.10 flac)

# Link against the firmware's own libraries (symlinked into $(FWLIB)), and
# against libFLAC statically with its symbols kept local to the plugin.
# exports.map exports only gst_plugin_desc.
FW_LIBS = gsttag-0.10 gstaudio-0.10 gstbase-0.10 gstreamer-0.10 gobject-2.0 glib-2.0
LDFLAGS_TARGET = -shared -Wl,-soname,libgstflac.so -Wl,--as-needed \
	-Wl,--exclude-libs,ALL -Wl,-z,defs -Wl,--hash-style=both \
	-Wl,--version-script,exports.map \
	-Wl,-rpath-link,$(TARGET_ROOTFS)/usr/lib:$(TARGET_ROOTFS)/lib

.PHONY: all fetch docker-builder docker-cross artifact-check plugin \
	artifact-check-existing runtime-test clean

all: docker-cross

# ---- host -----------------------------------------------------------------
fetch:
	@mkdir -p downloads
	@set -e; for u in $(SOURCES); do f=downloads/$${u##*/}; \
		if [ ! -f "$$f" ]; then \
			curl -fsSL -o "$$f.part" "$$u"; mv "$$f.part" "$$f"; \
		fi; done
	@cd downloads && if command -v sha256sum >/dev/null; then \
		sha256sum -c ../sources.sha256; else shasum -a 256 -c ../sources.sha256; fi

docker-builder: fetch
	docker build --platform $(DOCKER_PLATFORM) -t $(DOCKER_IMG) .

docker-cross: docker-builder
	@test -e $(TARGET_ROOTFS)/usr/lib/libgstreamer-0.10.so.0 || { \
		echo "error: no v74 rootfs at $(TARGET_ROOTFS)" >&2; exit 1; }
	docker run --rm --platform $(DOCKER_PLATFORM) \
		-v "$(REPO_ROOT):/repo" -v "$(TARGET_ROOTFS):/rootfs:ro" \
		-w /repo/native/gst-flac $(DOCKER_IMG) \
		sh -ec 'make plugin TARGET_ROOTFS=/rootfs && \
			make artifact-check-existing TARGET_ROOTFS=/rootfs && \
			make runtime-test TARGET_ROOTFS=/rootfs'
	@mkdir -p $(dir $(ASSET))
	install -m 0755 $(BUILDDIR)/libgstflac.so $(ASSET)
	@shasum -a 256 $(ASSET) 2>/dev/null || sha256sum $(ASSET)

artifact-check: docker-cross

# ---- container ------------------------------------------------------------
$(BUILDDIR) $(FWLIB):
	mkdir -p $@

$(BUILDDIR)/%.o: $(GOOD)/%.c | $(BUILDDIR)
	$(CC) $(CFLAGS_TARGET) -DHAVE_CONFIG_H -I$(GOOD) $(PKG_CFLAGS) -c $< -o $@

plugin: $(PLUGIN_OBJS) exports.map | $(FWLIB)
	@for l in $(FW_LIBS); do f=$(TARGET_ROOTFS)/usr/lib/lib$$l.so.0; \
		test -e $$f || { echo "error: missing $$f" >&2; exit 1; }; \
		ln -sf $$f $(FWLIB)/lib$$l.so; done
	$(CC) $(CFLAGS_TARGET) $(LDFLAGS_TARGET) -o $(BUILDDIR)/libgstflac.so \
		$(PLUGIN_OBJS) $(FLAC)/lib/libFLAC.a \
		-L$(FWLIB) $(addprefix -l,$(FW_LIBS)) -lm
	$(OBJCOPY) --remove-section .comment $(BUILDDIR)/libgstflac.so
	$(STRIP) --strip-all $(BUILDDIR)/libgstflac.so

artifact-check-existing:
	@f=$(BUILDDIR)/libgstflac.so; test -f $$f || { echo "error: $$f missing" >&2; exit 1; }; \
	readelf -h $$f | grep -q 'Type:.*DYN' || { echo "error: not ET_DYN" >&2; exit 1; }; \
	readelf -h $$f | grep -q 'Machine:.*ARM' || { echo "error: not ARM" >&2; exit 1; }; \
	readelf -h $$f | grep -q 'Version5 EABI' || { echo "error: not EABI5" >&2; exit 1; }; \
	readelf -h $$f | grep -q 'soft-float ABI' || { echo "error: not soft-float" >&2; exit 1; }; \
	if readelf -S $$f | grep -qE '\.symtab|\.debug'; then echo "error: not stripped" >&2; exit 1; fi; \
	if readelf -l $$f | grep -q INTERP; then echo "error: has PT_INTERP" >&2; exit 1; fi; \
	readelf -d $$f | grep -q 'Library soname: \[libgstflac.so\]' || { echo "error: soname" >&2; exit 1; }; \
	if readelf --dyn-syms -W $$f | awk '$$7 != "UND"' | grep -q ' FLAC__'; then \
		echo "error: libFLAC symbols are exported" >&2; exit 1; fi; \
	exports=$$(readelf --dyn-syms -W $$f | \
		awk '$$1 ~ /^[0-9]+:$$/ && $$7 != "UND" && $$4 != "SECTION" && $$8 != "" { print $$8 }' | tr '\n' ' '); \
	[ "$$exports" = "gst_plugin_desc " ] || { \
		echo "error: exports must be only gst_plugin_desc, got: $$exports" >&2; exit 1; }; \
	if strings $$f | grep -qx 'GstFlacParse'; then \
		echo "error: GType GstFlacParse would collide with the firmware's flacparse" >&2; exit 1; fi; \
	for s in MfyFlacParse mfyflacparse flacdec flacenc flactag; do \
		strings $$f | grep -qx $$s || { echo "error: $$s not in plugin" >&2; exit 1; }; done; \
	strings $$f | grep -qx 'FLAC 1.5.0' || strings $$f | grep -q 'libFLAC 1.5.0' || { \
		echo "error: static libFLAC 1.5.0 not found in plugin" >&2; exit 1; }; \
	sh ./check-symbols.sh $$f $(TARGET_ROOTFS); \
	echo "gst-flac artifact: ARM EABI5 soft-float ET_DYN, stripped, exports only gst_plugin_desc, no libFLAC.so, v74 symbols OK"

# Load and run the plugin with the firmware's own loader, gst-launch-0.10 and
# GStreamer/glib libraries (emulated). Lossless round trips at 16-bit/44.1 kHz
# and 24-bit/96 kHz: audiotestsrc -> raw file + flacenc; flacdec -> raw; cmp.
# The same files through media_player's chain (typefind, queue, its framed=TRUE
# capsfilter, mfyflacparse, flacdec) must also match, with the firmware's
# flacparse loaded in the same process; the firmware's flacparse in that chain
# must fail to link.
FW_RUN = LD_BIND_NOW=1 GST_REGISTRY_FORK=no GST_REGISTRY=$(RT)/registry.bin \
	GST_PLUGIN_SYSTEM_PATH=$(RT)/plugins GST_PLUGIN_PATH= \
	$(TARGET_ROOTFS)/lib/ld-linux.so.3 \
	--library-path $(TARGET_ROOTFS)/lib:$(TARGET_ROOTFS)/usr/lib
RT = /tmp/gst-flac-runtime
# The capsfilter media_player 74.00.324A puts in front of its FLAC parser.
MP_CAPS = audio/x-flac, endianness=1234, framed=TRUE, signed=TRUE, width=16, depth=16, rate=44100, channels=2
runtime-test:
	rm -rf $(RT) && mkdir -p $(RT)/plugins
	cp $(BUILDDIR)/libgstflac.so $(RT)/plugins/
	for p in coreelements audiotestsrc audioconvert typefindfunctions audioparsers coreindexers; do \
		ln -s $(TARGET_ROOTFS)/usr/lib/gstreamer-0.10/libgst$$p.so $(RT)/plugins/; done
	$(FW_RUN) $(TARGET_ROOTFS)/usr/bin/gst-inspect-0.10 flacdec > $(RT)/inspect.txt
	grep -q 'libFLAC\|FLAC' $(RT)/inspect.txt
	grep -E 'Version|Source module|Long name' $(RT)/inspect.txt
	$(FW_RUN) $(TARGET_ROOTFS)/usr/bin/gst-inspect-0.10 flac > $(RT)/plugin.txt
	for e in flacdec flacenc flactag mfyflacparse; do \
		grep -q "^  $$e:" $(RT)/plugin.txt || { cat $(RT)/plugin.txt; \
			echo "error: $$e not registered" >&2; exit 1; }; done
	$(FW_RUN) $(TARGET_ROOTFS)/usr/bin/gst-inspect-0.10 mfyflacparse > $(RT)/parse.txt
	grep -q 'Rank:.*none (0)' $(RT)/parse.txt
	echo "plugin flac: flacdec flacenc flactag mfyflacparse (rank none)"
	set -e; for fmt in 16:16:44100 24:32:96000; do \
		d=$${fmt%%:*}; r=$${fmt##*:}; w=$${fmt#*:}; w=$${w%%:*}; \
		$(FW_RUN) $(TARGET_ROOTFS)/usr/bin/gst-launch-0.10 -q \
			audiotestsrc wave=pink-noise num-buffers=37 samplesperbuffer=4321 ! \
			audioconvert ! \
			"audio/x-raw-int,width=$$w,depth=$$d,channels=2,rate=$$r" ! \
			tee name=t t. ! queue ! filesink location=$(RT)/in-$$d.raw \
			t. ! queue ! flacenc ! filesink location=$(RT)/t-$$d.flac; \
		$(FW_RUN) $(TARGET_ROOTFS)/usr/bin/gst-launch-0.10 -q \
			filesrc location=$(RT)/t-$$d.flac ! flacdec ! \
			filesink location=$(RT)/out-$$d.raw; \
		test -s $(RT)/in-$$d.raw; \
		cmp $(RT)/in-$$d.raw $(RT)/out-$$d.raw; \
		echo "round trip $$d-bit/$$r Hz: $$(wc -c < $(RT)/in-$$d.raw) bytes identical"; \
		$(FW_RUN) $(TARGET_ROOTFS)/usr/bin/gst-launch-0.10 -q \
			filesrc location=$(RT)/t-$$d.flac ! typefind ! queue ! \
			capsfilter caps="$(MP_CAPS)" ! mfyflacparse ! flacdec ! \
			filesink location=$(RT)/mp-$$d.raw \
			filesrc location=$(RT)/t-$$d.flac ! flacparse ! flacdec ! fakesink; \
		cmp $(RT)/in-$$d.raw $(RT)/mp-$$d.raw; \
		echo "media_player chain (mfyflacparse, firmware flacparse loaded too) $$d-bit/$$r Hz: identical"; \
		if $(FW_RUN) $(TARGET_ROOTFS)/usr/bin/gst-launch-0.10 -q \
			filesrc location=$(RT)/t-$$d.flac ! typefind ! queue ! \
			capsfilter caps="$(MP_CAPS)" ! flacparse ! flacdec ! fakesink \
			>$(RT)/neg.txt 2>&1; then \
			echo "error: firmware flacparse linked after framed=TRUE caps" >&2; exit 1; fi; \
		grep -q "could not link capsfilter.* to flacparse" $(RT)/neg.txt; \
		rm -f $(RT)/*-$$d.raw; \
	done
	echo "firmware flacparse after media_player's framed=TRUE capsfilter: link refused (expected)"
	rm -rf $(RT)

clean:
	rm -rf $(BUILDDIR)
