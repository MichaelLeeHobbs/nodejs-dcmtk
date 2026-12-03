# Global build arguments (declared before any FROM)
# Needs a default even for --target alpine-node: BuildKit parses every FROM, used or not
ARG NODE_VER=24.22.1-alpine3.24
ARG DCMTK_VER
# The alpine-node target needs BUILDER_IMAGE=$ALPINE_IMAGE so DCMTK links the sonames its runtime has
ARG BUILDER_IMAGE=alpine:3.18
ARG ALPINE_IMAGE=alpine:3.24@sha256:f59abe656b692d901e184be3445e084786602108599d2a51d229c0f5a48c71bf

# ============ Builder stage ============
FROM ${BUILDER_IMAGE} AS builder

# Re-declare build args for this stage
ARG DCMTK_VER

WORKDIR /usr/src/app

# Install dev packages so we can compile with XML/zlib/PNG/TIFF support
RUN apk update && \
    apk add --no-cache \
        g++ \
        make \
        cmake \
        git \
        rsync \
        # XML support
        libxml2-dev \
        # zlib support
        zlib-dev \
        # PNG support
        libpng-dev \
        # TIFF support
        tiff-dev \
        # TLS + digital signatures
        openssl-dev

# Get DCMTK source
RUN git clone https://github.com/DCMTK/dcmtk.git dcmtk-src \
    && cd dcmtk-src \
    && git checkout tags/DCMTK-$DCMTK_VER \
    && cd .. \
    && mkdir dcmtk-install

# Configure & build DCMTK with libxml2 (xml), zlib, PNG, TIFF, and codec support
RUN cd dcmtk-install \
    && cmake \
       -DDCMTK_WITH_XML=ON \
       -DDCMTK_WITH_ZLIB=ON \
       -DDCMTK_WITH_PNG=ON \
       -DDCMTK_WITH_TIFF=ON \
       -DDCMTK_WITH_IJG8=ON \
       -DDCMTK_WITH_IJG12=ON \
       -DDCMTK_WITH_IJG16=ON \
       -DDCMTK_WITH_CHARLS=ON \
       -DDCMTK_WITH_OPENSSL=ON \
       -DDCMTK_USE_DCMDICTPATH=ON \
       ../dcmtk-src \
    && make -j"$(nproc)" \
    && make install

# Collect the resulting DCMTK files into /out
RUN mkdir /out \
    && rsync --files-from=dcmtk-install/install_manifest.txt / /out

# ============ alpine-node target (docker build --target alpine-node) ============
# Node and OpenSSL come from Alpine's packages rather than the official node image's bundled
# copies, so `apk upgrade` patches both. No npm/yarn/corepack: their vendored trees are scan findings.
FROM ${ALPINE_IMAGE} AS alpine-node

ARG DCMTK_VER
# apk version constraint, e.g. nodejs~24 or nodejs-current~26
ARG NODE_APK=nodejs~24

RUN apk upgrade --no-cache && \
    apk add --no-cache \
        "$NODE_APK" \
        icu-data-full \
        libxml2 \
        zlib \
        libpng \
        tiff \
        openssl && \
    addgroup -g 1000 node && \
    adduser -u 1000 -G node -h /home/node -s /bin/sh -D node

COPY --from=builder /out/ /

RUN ln -s /usr/local/share/dcmtk-$DCMTK_VER /usr/local/share/dcmtk && \
    if ldd /usr/local/bin/* 2>&1 | grep 'not found'; then \
        echo 'DCMTK was built against other library versions: pass BUILDER_IMAGE=$ALPINE_IMAGE' >&2; exit 1; \
    fi

ENV DCMDICTPATH=/usr/local/share/dcmtk/dicom.dic

CMD ["node"]

# ============ Final stage (default target: official node image) ============
FROM node:$NODE_VER

# Re-declare build args for this stage
ARG NODE_VER
ARG DCMTK_VER

# For Alpine-based 'node' images, ensure libxml2, zlib, libpng & libtiff are installed at runtime:
# (If the base node image is Debian/Ubuntu, you'd do apt-get install libxml2 zlib1g, etc.)
RUN apk update && \
    apk add --no-cache \
        libxml2 \
        zlib \
        libpng \
        tiff \
        openssl

# Clean up any caches (for Alpine):
RUN rm -rf /var/cache/apk/* /tmp/* /var/tmp/*

# Copy DCMTK artifacts from the builder
COPY --from=builder /out/ /

# Create a versioned symlink to the installed dictionary location
RUN ln -s /usr/local/share/dcmtk-$DCMTK_VER /usr/local/share/dcmtk

# Set DCMDICTPATH so that DCMTK tools can find dicom.dic
ENV DCMDICTPATH=/usr/local/share/dcmtk/dicom.dic

# set an entrypoint or CMD here
# CMD ["sh"]
