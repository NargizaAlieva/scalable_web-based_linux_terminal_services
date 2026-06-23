#!/bin/bash
if [ -z "$PAM_USER" ]; then
    exit 0
fi

if id "$PAM_USER" &>/dev/null; then
    exit 0
fi

useradd -m -s /bin/bash "$PAM_USER"
usermod -p "$(openssl passwd -6 "$PAM_USER")" "$PAM_USER"
chmod 700 /home/"$PAM_USER"
cp /etc/skel/.xsession /home/"$PAM_USER"/.xsession
chown "$PAM_USER":"$PAM_USER" /home/"$PAM_USER"/.xsession

exit 0