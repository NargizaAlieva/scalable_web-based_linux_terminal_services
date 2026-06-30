FROM debian:13

ARG KUBECTL_VERSION=v1.30.0

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
    curl \
    ca-certificates \
    jq \
    bash \
    procps \
    && rm -rf /var/lib/apt/lists/*

RUN curl -fsSLo /usr/local/bin/kubectl \
      "https://dl.k8s.io/release/${KUBECTL_VERSION}/bin/linux/amd64/kubectl" \
    && curl -fsSLo /tmp/kubectl.sha256 \
      "https://dl.k8s.io/release/${KUBECTL_VERSION}/bin/linux/amd64/kubectl.sha256" \
    && echo "$(cat /tmp/kubectl.sha256)  /usr/local/bin/kubectl" | sha256sum --check \
    && chmod +x /usr/local/bin/kubectl \
    && rm -f /tmp/kubectl.sha256

COPY sync.sh /usr/local/bin/sync.sh

RUN sed -i 's/\r$//' /usr/local/bin/sync.sh \
    && chmod +x /usr/local/bin/sync.sh

CMD ["/usr/local/bin/sync.sh"]
