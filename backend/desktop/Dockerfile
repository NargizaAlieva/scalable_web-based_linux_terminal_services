FROM debian:13

LABEL maintainer="group7" project="cloud-computing"

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y \
    xfce4 \
    xfce4-goodies \
    xrdp \
    dbus-x11 \
    dbus \
    sudo \
    openssl \
    libpam-modules \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

RUN echo "startxfce4" > /etc/skel/.xsession

COPY create-user.sh /usr/local/bin/create-user.sh
RUN sed -i 's/\r$//' /usr/local/bin/create-user.sh && chmod +x /usr/local/bin/create-user.sh

COPY xrdp-sesman /etc/pam.d/xrdp-sesman
RUN sed -i 's/\r$//' /etc/pam.d/xrdp-sesman

COPY entrypoint.sh /entrypoint.sh
RUN sed -i 's/\r$//' /entrypoint.sh && chmod +x /entrypoint.sh

EXPOSE 3389

ENTRYPOINT ["/entrypoint.sh"]