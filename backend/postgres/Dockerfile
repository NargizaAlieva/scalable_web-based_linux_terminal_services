FROM debian:13

LABEL maintainer="group7" project="cloud-computing"

ENV DEBIAN_FRONTEND=noninteractive
ENV LANG=en_US.UTF-8
ENV LC_ALL=en_US.UTF-8

RUN apt-get update && apt-get install -y --no-install-recommends \
    postgresql \
    postgresql-contrib \
    locales \
    coreutils \
    barman-cli-cloud \
    && sed -i '/en_US.UTF-8/s/^# //g' /etc/locale.gen \
    && locale-gen \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

ENV PATH="/usr/lib/postgresql/17/bin:${PATH}"

RUN OLD_UID="$(id -u postgres)" \
    && OLD_GID="$(id -g postgres)" \
    && groupmod -g 1026 tape \
    && groupmod -g 26 postgres \
    && usermod -u 26 -g 26 postgres \
    && find / -xdev -group "$OLD_GID" -exec chgrp -h 26 {} + \
    && find / -xdev -user "$OLD_UID" -exec chown -h 26 {} +
