# Reusable native-musl V production builder.
FROM alpine:3.24

ARG V_REF=master
ARG OPENSSL_VERSION=3.5.9
ARG PG_VERSION=18.7

RUN apk add --no-cache \
    build-base linux-headers git curl ca-certificates pkgconf file \
    perl perl-text-template bison flex bzip2 gzip \
    gc-dev gc-static libunwind-dev libunwind-static \
    zlib-dev zlib-static zstd-dev zstd-static

# Bootstrap V with the Alpine toolchain.
RUN git clone --depth 1 --branch "${V_REF}" https://github.com/vlang/v.git /opt/vlang \
    && make -C /opt/vlang CC=gcc \
    && ln -s /opt/vlang/v /usr/local/bin/v \
    && v version

# Static OpenSSL, with no runtime DSO or provider modules.
RUN set -eux; \
    cd /tmp; \
    curl -fSL "https://github.com/openssl/openssl/releases/download/openssl-${OPENSSL_VERSION}/openssl-${OPENSSL_VERSION}.tar.gz" -o openssl.tar.gz; \
    tar -xzf openssl.tar.gz; \
    cd "openssl-${OPENSSL_VERSION}"; \
    ./Configure --prefix=/opt/openssl-static --libdir=lib \
        --openssldir=/opt/openssl-static/ssl \
        no-shared no-dso no-module no-pinshared no-tests no-docs \
        -Os -ffunction-sections -fdata-sections; \
    make -j"$(nproc)"; \
    make install_sw; \
    cd /tmp; \
    rm -rf "openssl-${OPENSSL_VERSION}" openssl.tar.gz

# Build just the PostgreSQL client and the correct supporting static archives.
RUN set -eux; \
    cd /tmp; \
    curl -fSL "https://ftp.postgresql.org/pub/source/v${PG_VERSION}/postgresql-${PG_VERSION}.tar.bz2" -o pg.tar.bz2; \
    tar -xjf pg.tar.bz2; \
    cd "postgresql-${PG_VERSION}"; \
    PKG_CONFIG_PATH=/opt/openssl-static/lib/pkgconfig \
    CFLAGS="-Os -fPIC -ffunction-sections -fdata-sections" \
    ./configure --prefix=/opt/libpq-static \
        --with-ssl=openssl \
        --with-includes=/opt/openssl-static/include \
        --with-libraries=/opt/openssl-static/lib \
        --without-libcurl --without-gssapi --without-ldap \
        --without-icu --without-readline --with-zlib --with-zstd \
        --disable-nls --disable-rpath; \
    make -j"$(nproc)" -C src/backend generated-headers; \
    make -j"$(nproc)" -C src/port libpgport_shlib.a; \
    make -j"$(nproc)" -C src/common libpgcommon_shlib.a; \
    make -j"$(nproc)" -C src/interfaces/libpq libpq.a; \
    mkdir -p /opt/libpq-static/include /opt/libpq-static/lib/pkgconfig; \
    install -m644 src/interfaces/libpq/libpq.a src/common/libpgcommon_shlib.a \
        src/port/libpgport_shlib.a /opt/libpq-static/lib/; \
        install -m644 \
        src/interfaces/libpq/libpq-fe.h \
        src/interfaces/libpq/libpq-events.h \
        src/include/postgres_ext.h \
        src/include/pg_config.h \
        src/include/pg_config_manual.h \
        src/include/pg_config_os.h \
        /opt/libpq-static/include/; \
    printf '%s\n' \
        'prefix=/opt/libpq-static' \
        'libdir=${prefix}/lib' \
        'includedir=${prefix}/include' \
        'Name: libpq' \
        'Description: PostgreSQL static client library' \
        "Version: ${PG_VERSION}" \
        'Requires: openssl' \
        'Libs: -L${libdir} -lpq -lpgcommon_shlib -lpgport_shlib -lzstd -lz -pthread -lm' \
        'Cflags: -I${includedir}' \
        > /opt/libpq-static/lib/pkgconfig/libpq.pc; \
    cd /tmp; \
    rm -rf "postgresql-${PG_VERSION}" pg.tar.bz2

ENV PKG_CONFIG_PATH=/opt/openssl-static/lib/pkgconfig:/opt/libpq-static/lib/pkgconfig
ENV CFLAGS="-Os -static -flto -ffunction-sections -fdata-sections"
ENV LDFLAGS="-Os -s -static -flto -Wl,--gc-sections"
ENV HOME=/tmp/v-home VMODULES=/tmp/vmodules VTMP=/tmp/vtmp

# Allow builds with the host UID/GID (so mounted outputs are not root-owned).
RUN mkdir -p "$HOME" "$VMODULES" "$VTMP" \
    && chmod 1777 "$HOME" "$VMODULES" "$VTMP"

# Fail the image build if V cannot link and execute a static libpq program.
RUN set -eux; \
    mkdir /tmp/smoke; \
    printf '%s\n' 'module main' '#pkgconfig libpq' '#include <libpq-fe.h>' \
        'fn C.PQlibVersion() int' 'fn main() { println(C.PQlibVersion()) }' \
        > /tmp/smoke/main.v; \
    v -cc gcc -o /tmp/smoke/test /tmp/smoke/main.v; \
    /tmp/smoke/test; \
    file /tmp/smoke/test; \
    if readelf -l /tmp/smoke/test | grep -q INTERP; then exit 1; fi; \
    if readelf -d /tmp/smoke/test | grep -q NEEDED; then exit 1; fi; \
    rm -rf /tmp/smoke "$HOME" "$VMODULES" "$VTMP"; \
    mkdir -p "$HOME" "$VMODULES" "$VTMP"; \
    chmod 1777 "$HOME" "$VMODULES" "$VTMP"

WORKDIR /src
CMD ["v", "version"]
