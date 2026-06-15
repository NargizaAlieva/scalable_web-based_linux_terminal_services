FROM debian:13

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y \
    xfce4 \
    xfce4-goodies \
    xrdp \
    dbus-x11 \
    sudo \
    libpam-script \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

RUN echo "startxfce4" > /etc/skel/.xsession

COPY pam-create-user.sh /usr/share/libpam-script/pam_script_acct
RUN chmod +x /usr/share/libpam-script/pam_script_acct

RUN echo "account optional pam_script.so" >> /etc/pam.d/xrdp-sesman

COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

EXPOSE 3389

ENTRYPOINT ["/entrypoint.sh"]