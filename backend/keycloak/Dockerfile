FROM debian:13

LABEL maintainer="group7" project="cloud-computing"

ENV DEBIAN_FRONTEND=noninteractive
ARG KEYCLOAK_VERSION=26.6.3
ENV KC_HOME=/opt/keycloak

RUN apt-get update && apt-get install -y --no-install-recommends \
    openjdk-21-jre-headless \
    curl \
    ca-certificates \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

RUN curl -fsSL -o /tmp/keycloak.tar.gz \
      "https://github.com/keycloak/keycloak/releases/download/${KEYCLOAK_VERSION}/keycloak-${KEYCLOAK_VERSION}.tar.gz" \
    && mkdir -p "${KC_HOME}" \
    && tar -xzf /tmp/keycloak.tar.gz -C "${KC_HOME}" --strip-components=1 \
    && rm /tmp/keycloak.tar.gz

RUN groupadd -r keycloak \
    && useradd -r -g keycloak -d "${KC_HOME}" -s /usr/sbin/nologin keycloak \
    && mkdir -p "${KC_HOME}/data/import" \
    && chown -R keycloak:keycloak "${KC_HOME}"

ENV PATH="${KC_HOME}/bin:${PATH}"
WORKDIR ${KC_HOME}
USER keycloak

EXPOSE 8080 7800 9000

ENTRYPOINT ["/opt/keycloak/bin/kc.sh"]
CMD ["start"]
