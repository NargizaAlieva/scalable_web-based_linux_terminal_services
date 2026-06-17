#!/bin/bash
set -e

rm -f /var/run/xrdp/xrdp-sesman.pid \
      /var/run/xrdp/xrdp.pid \
      /run/xrdp/xrdp-sesman.pid \
      /run/xrdp/xrdp.pid

mkdir -p /run/xrdp /var/run/xrdp

if ! id "desktopuser" &>/dev/null; then
    useradd -m -s /bin/bash desktopuser
    adduser desktopuser sudo
    usermod -p "$(openssl passwd -6 "${DESKTOP_PASSWORD:-changeme}")" desktopuser
    cp /etc/skel/.xsession /home/desktopuser/.xsession
    chown desktopuser:desktopuser /home/desktopuser/.xsession
fi

su - desktopuser -c "mkdir -p /home/desktopuser/.config/xfce4"
echo 'startxfce4' > /home/desktopuser/.xsession
chown desktopuser:desktopuser /home/desktopuser/.xsession
chmod +x /home/desktopuser/.xsession

/usr/sbin/xrdp-sesman &
sleep 3
exec /usr/sbin/xrdp --nodaemon