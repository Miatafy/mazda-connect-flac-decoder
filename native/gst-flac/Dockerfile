# Same pinned ARMv5/soft-float base as mfy-relay's route-helper builder and
# mfy-fastdata. The image also holds the compile-time SDK (see build-sdk.sh).
FROM arm32v5/debian:stretch-slim@sha256:16cda367c342f74431ef231be4a51836c3f7d5a92f70ad36a346783123323aec

RUN sed -i 's|deb.debian.org|archive.debian.org|g' /etc/apt/sources.list && \
    sed -i 's|security.debian.org|archive.debian.org|g' /etc/apt/sources.list && \
    sed -i '/stretch-updates/d' /etc/apt/sources.list && \
    echo 'Acquire::Check-Valid-Until "false";' > /etc/apt/apt.conf.d/99no-check && \
    apt-get update && \
    apt-get install -y --no-install-recommends \
        binutils=2.28-5 \
        gcc=4:6.3.0-4 \
        g++=4:6.3.0-4 \
        libc6-dev=2.24-11+deb9u4 \
        make=4.1-9.1 \
        pkg-config=0.29-4+b1 \
        perl=5.24.1-3+deb9u7 \
        gettext=0.19.8.1-2+deb9u1 \
        bison=2:3.0.4.dfsg-1+b1 \
        flex=2.6.1-1.3 \
        m4=1.4.18-1 \
        xz-utils=5.2.2-1.2+deb9u1 \
        bzip2=1.0.6-8.1 \
        zlib1g-dev=1:1.2.8.dfsg-5+deb9u1 && \
    rm -rf /var/lib/apt/lists/*

COPY sources.sha256 build-sdk.sh /build/
COPY downloads/ /build/downloads/
RUN sh /build/build-sdk.sh glib
RUN sh /build/build-sdk.sh gstreamer
RUN sh /build/build-sdk.sh base
RUN sh /build/build-sdk.sh flac
# Applies mfyflacparse.patch (configure-good.sh). A separate layer keeps the
# SDK layers above cached.
RUN apt-get update && \
    apt-get install -y --no-install-recommends patch=2.7.5-1+deb9u2 && \
    rm -rf /var/lib/apt/lists/*
COPY configure-good.sh mfyflacparse.patch /build/
RUN sh /build/configure-good.sh

WORKDIR /repo/native/gst-flac
