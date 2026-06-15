#!/bin/bash
set -e

rm -f /var/run/xrdp/xrdp-sesman.pid \
      /var/run/xrdp/xrdp.pid \
      /run/xrdp/xrdp-sesman.pid \
      /run/xrdp/xrdp.pid

mkdir -p /run/xrdp /var/run/xrdp

/usr/sbin/xrdp-sesman &
sleep 2
exec /usr/sbin/xrdp --nodaemon