FROM debian:13

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y \
    xfce4 \
    xfce4-goodies \
    xrdp \
    dbus-x11 \
    sudo \
    openssl \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

RUN echo "startxfce4" > /etc/skel/.xsession

COPY create-user.sh /usr/local/bin/create-user.sh
RUN chmod +x /usr/local/bin/create-user.sh

RUN echo "session optional pam_exec.so /usr/local/bin/create-user.sh" >> /etc/pam.d/xrdp-sesman

COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

EXPOSE 3389

ENTRYPOINT ["/entrypoint.sh"]