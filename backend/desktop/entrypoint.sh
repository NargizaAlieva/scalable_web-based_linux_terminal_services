#!/bin/bash
set -e

rm -f /var/run/xrdp/xrdp-sesman.pid \
      /var/run/xrdp/xrdp.pid \
      /run/xrdp/xrdp-sesman.pid \
      /run/xrdp/xrdp.pid

mkdir -p /run/xrdp /var/run/xrdp

dbus-daemon --system --fork

if ! id "desktopuser" &>/dev/null; then
    useradd -m -s /bin/bash desktopuser
    adduser desktopuser sudo
    usermod -p "$(openssl passwd -6 "${DESKTOP_PASSWORD:-changeme}")" desktopuser
    cp /etc/skel/.xsession /home/desktopuser/.xsession
    chown desktopuser:desktopuser /home/desktopuser/.xsession
fi

/usr/sbin/xrdp-sesman &
TIMEOUT=30
COUNT=0
until [ -S /var/run/xrdp/xrdp-sesman.sock ]; do
    sleep 0.5
    COUNT=$((COUNT + 1))
    if [ $COUNT -ge $TIMEOUT ]; then
        echo "xrdp-sesman failed to start"
        exit 1
    fi
done
exec /usr/sbin/xrdp --nodaemon