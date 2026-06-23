FROM debian:13

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
    curl \
    ca-certificates \
    jq \
    postgresql-client \
    bash \
    && rm -rf /var/lib/apt/lists/*

RUN curl -fsSLo /usr/local/bin/kubectl \
    https://dl.k8s.io/release/v1.34.0/bin/linux/amd64/kubectl \
    && chmod +x /usr/local/bin/kubectl

COPY sync.sh /usr/local/bin/sync.sh

RUN sed -i 's/\r$//' /usr/local/bin/sync.sh \
    && chmod +x /usr/local/bin/sync.sh

CMD ["/usr/local/bin/sync.sh"]