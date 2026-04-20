FROM debian:13

RUN apt update && apt install -y \
    xfce4 \
    xfce4-goodies \
    xrdp \
    dbus-x11 \
    sudo \
    && apt clean

RUN useradd -m -s /bin/bash desktopuser && \
    echo "desktopuser:desktoppass" | chpasswd && \
    adduser desktopuser sudo

RUN echo "startxfce4" > /home/desktopuser/.xsession && \
    chown desktopuser:desktopuser /home/desktopuser/.xsession

EXPOSE 3389

CMD service xrdp start && tail -f /dev/null