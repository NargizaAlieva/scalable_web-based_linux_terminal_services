#!/bin/bash
set -e

DESKTOP_USER=${DESKTOP_USER:-desktopuser}
DESKTOP_PASSWORD=${DESKTOP_PASSWORD:-changeme}

if ! id "$DESKTOP_USER" &>/dev/null; then
    useradd -m -s /bin/bash "$DESKTOP_USER"
    echo "$DESKTOP_USER:$DESKTOP_PASSWORD" | chpasswd
    adduser "$DESKTOP_USER" sudo
    cp /etc/skel/.xsession /home/"$DESKTOP_USER"/.xsession
    chown "$DESKTOP_USER":"$DESKTOP_USER" /home/"$DESKTOP_USER"/.xsession
fi

rm -f /var/run/xrdp/xrdp-sesman.pid \
      /var/run/xrdp/xrdp.pid \
      /run/xrdp/xrdp-sesman.pid \
      /run/xrdp/xrdp.pid

mkdir -p /run/xrdp /var/run/xrdp

/usr/sbin/xrdp-sesman &
sleep 2
exec /usr/sbin/xrdp --nodaemon