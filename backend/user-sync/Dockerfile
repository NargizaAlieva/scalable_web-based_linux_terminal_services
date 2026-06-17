FROM alpine:3.19

RUN apk add --no-cache \
    curl \
    jq \
    postgresql-client \
    bash

RUN curl -sLO https://dl.k8s.io/release/v1.34.0/bin/linux/amd64/kubectl && \
    chmod +x kubectl && \
    mv kubectl /usr/local/bin/kubectl

COPY sync.sh /usr/local/bin/sync.sh

RUN chmod +x /usr/local/bin/sync.sh

CMD ["/usr/local/bin/sync.sh"]