# Both services use the Spark SDK revision compatible with the public regtest operator.
FROM debian:bookworm-slim AS sdk-source
WORKDIR /app
COPY --from=sdk . .
# The original Boltz remote is unavailable. The mirror serves the same locked Git object.
RUN sed -i 's|https://github.com/breez/boltz-client|https://github.com/coincubetech/boltz-client|g' Cargo.toml Cargo.lock

FROM rust:1.88 AS sspd-build

RUN apt-get update -qq && \
    apt-get install -qq -y --no-install-recommends \
        git \
        protobuf-compiler \
        libprotobuf-dev && \
    rm -rf /var/lib/apt/lists/*

WORKDIR /app
COPY --from=sdk-source /app .
COPY sspd-silent-payment-proof.patch /tmp/
RUN git apply /tmp/sspd-silent-payment-proof.patch
RUN cargo build --release --locked -p sspd -p ssp-cli

FROM debian:bookworm-slim AS sspd

RUN apt-get update -qq && \
    apt-get install -qq -y --no-install-recommends \
        ca-certificates && \
    rm -rf /var/lib/apt/lists/*

COPY --from=sspd-build /app/target/release/sspd /usr/local/bin/sspd
COPY --from=sspd-build /app/target/release/ssp-cli /usr/local/bin/ssp-cli

ENTRYPOINT ["sspd"]

# Preserve the upstream LNURL build profile, toolchain and optional features.
FROM rust:slim-bookworm AS lnurl-build
RUN apt-get update -qq && \
    apt-get install -y --no-install-recommends libprotobuf-dev libssl-dev pkg-config protobuf-compiler && \
    rm -rf /var/lib/apt/lists/*
WORKDIR /app
COPY --from=sdk-source /app .
ARG CARGO_FEATURES=""
RUN cargo build --locked --profile release-lnurl -p lnurl --features "$CARGO_FEATURES"

FROM debian:bookworm-slim AS lnurl
RUN apt-get update -qq && \
    apt-get install -y --no-install-recommends ca-certificates openssl && \
    rm -rf /var/lib/apt/lists/*
COPY --from=lnurl-build /app/target/release-lnurl/lnurl /usr/local/bin/lnurl
ENTRYPOINT ["/usr/local/bin/lnurl"]
