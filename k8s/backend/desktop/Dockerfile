FROM debian:13

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y \
    xfce4 \
    xfce4-goodies \
    xrdp \
    dbus-x11 \
    sudo \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

RUN useradd -m -s /bin/bash desktopuser && \
    echo "desktopuser:desktoppass" | chpasswd && \
    adduser desktopuser sudo

RUN echo "startxfce4" > /home/desktopuser/.xsession && \
    chown desktopuser:desktopuser /home/desktopuser/.xsession

EXPOSE 3389

CMD ["/bin/bash", "-c", "rm -f /var/run/xrdp/xrdp-sesman.pid /var/run/xrdp/xrdp.pid /run/xrdp/xrdp-sesman.pid /run/xrdp/xrdp.pid && mkdir -p /run/xrdp /var/run/xrdp && /usr/sbin/xrdp-sesman & sleep 2 && /usr/sbin/xrdp --nodaemon"]