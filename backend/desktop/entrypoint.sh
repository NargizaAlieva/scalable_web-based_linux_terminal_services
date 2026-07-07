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

# xrdp 0.10 (Debian 13) uses a unix socket instead of TCP port 3350
ready=0
for i in $(seq 1 30); do
    if pgrep -x xrdp-sesman >/dev/null && [ -S /run/xrdp/sockdir/sesman.socket ]; then
        ready=1
        break
    fi
    sleep 1
done
if [ "$ready" -ne 1 ]; then
    echo "ERROR: xrdp-sesman did not become ready within 30s" >&2
    exit 1
fi
echo "xrdp-sesman is ready, starting xrdp"

touch /var/log/xrdp-sesman.log
tail -n +1 -F /var/log/xrdp-sesman.log &

exec /usr/sbin/xrdp --nodaemon