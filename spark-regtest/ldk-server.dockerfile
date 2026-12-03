# The SSP author's public server fork, with the held-payment field and LDK node
# revision used by the pinned SSP. Both the daemon and the CLI use the same schema.
FROM rust:1.85 AS builder

WORKDIR /app
COPY --from=ldk_source . .
COPY ldk-server-ssp.patch /tmp/
RUN git apply /tmp/ldk-server-ssp.patch && \
    cargo build --release --locked -p ldk-server -p ldk-server-cli

FROM debian:bookworm-slim

RUN apt-get update -qq && \
    apt-get install -y --no-install-recommends ca-certificates && \
    rm -rf /var/lib/apt/lists/*

COPY --from=builder /app/target/release/ldk-server /usr/local/bin/ldk-server
COPY --from=builder /app/target/release/ldk-server-cli /usr/local/bin/ldk-server-cli

ENV LDK_SERVER_NODE_GRPC_SERVICE_ADDRESS=0.0.0.0:3536
EXPOSE 9735 3536
ENTRYPOINT ["ldk-server"]
