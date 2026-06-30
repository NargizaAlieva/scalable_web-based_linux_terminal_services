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

if [ -n "${DESKTOP_USERS:-}" ]; then
    IFS=',' read -ra USER_ENTRIES <<< "$DESKTOP_USERS"
    for USER_ENTRY in "${USER_ENTRIES[@]}"; do
        USERNAME="${USER_ENTRY%%:*}"
        PASSWORD="${USER_ENTRY#*:}"

        case "$USERNAME" in
            ""|[!a-zA-Z_]*|*[!a-zA-Z0-9_-]*)
                echo "[desktop] Skipping invalid DESKTOP_USERS entry: $USERNAME" >&2
                continue
                ;;
        esac

        if ! id "$USERNAME" &>/dev/null; then
            useradd -m -s /bin/bash "$USERNAME"
        fi

        echo "$USERNAME:$PASSWORD" | chpasswd
        cp /etc/skel/.xsession "/home/$USERNAME/.xsession"
        chown "$USERNAME:$USERNAME" "/home/$USERNAME/.xsession"
        chmod +x "/home/$USERNAME/.xsession"
    done
fi

su - desktopuser -c "mkdir -p /home/desktopuser/.config/xfce4"
echo 'startxfce4' > /home/desktopuser/.xsession
chown desktopuser:desktopuser /home/desktopuser/.xsession
chmod +x /home/desktopuser/.xsession

/usr/sbin/xrdp-sesman &
sleep 3
exec /usr/sbin/xrdp --nodaemon
