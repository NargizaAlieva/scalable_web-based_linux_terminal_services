#!/bin/bash
PAM_USER="$1"

if [ -z "$PAM_USER" ]; then
    exit 0
fi

if id "$PAM_USER" &>/dev/null; then
    exit 0
fi

useradd -m -s /bin/bash "$PAM_USER"
echo "$PAM_USER:$PAM_USER" | chpasswd
adduser "$PAM_USER" sudo
cp /etc/skel/.xsession /home/"$PAM_USER"/.xsession
chown "$PAM_USER":"$PAM_USER" /home/"$PAM_USER"/.xsession