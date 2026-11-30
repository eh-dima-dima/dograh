# Asterisk 22 for the Dograh ARI integration (no official image exists).
FROM debian:bookworm-slim AS build
ARG ASTERISK_VERSION=22.12.0
ARG ASTERISK_SHA256=f8b2ba98aac6c4ff3376bc0a2868bea6ed577ca684efb7ec739ae6e8ce6e35e2
# Few parallel jobs: the build host also runs other services.
ARG JOBS=2

RUN apt-get update && apt-get install -y --no-install-recommends \
      build-essential ca-certificates curl pkg-config patch bzip2 \
      libedit-dev libjansson-dev libsqlite3-dev libssl-dev libsrtp2-dev \
      libxml2-dev uuid-dev
WORKDIR /src
RUN curl -fsSLo asterisk.tar.gz \
      "https://downloads.asterisk.org/pub/telephony/asterisk/releases/asterisk-${ASTERISK_VERSION}.tar.gz" \
 && echo "${ASTERISK_SHA256}  asterisk.tar.gz" | sha256sum -c - \
 && tar xzf asterisk.tar.gz --strip-components=1
RUN ./configure --with-jansson-bundled=no --with-pjproject-bundled \
 && make menuselect.makeopts \
 && menuselect/menuselect --disable BUILD_NATIVE \
      --enable chan_websocket --enable res_websocket_client \
      --enable res_ari --enable chan_pjsip menuselect.makeopts \
 && make -j"${JOBS}" \
 && make install DESTDIR=/out \
 && rm -rf /out/var/run

FROM debian:bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends \
      ca-certificates libedit2 libjansson4 libsqlite3-0 libssl3 libsrtp2-1 \
      libxml2 libuuid1 \
 && rm -rf /var/lib/apt/lists/*
COPY --from=build /out/ /
RUN ldconfig
COPY entrypoint.sh /entrypoint.sh
RUN chmod 0755 /entrypoint.sh
ENTRYPOINT ["/entrypoint.sh"]
