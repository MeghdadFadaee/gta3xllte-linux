#!/bin/bash
set -euo pipefail
umask 022
mount --make-rprivate /
if [ ! -e root/bin/bash ]; then
 mkdir -p root
 tar -xpf ../inputs/ubuntu-base-26.04.1-base-arm64.tar.gz -C root
fi
mount --rbind /dev root/dev
mount -o remount,bind,ro root/dev
mount --rbind /proc root/proc
mount --rbind /sys root/sys
mount -o remount,bind,ro root/sys
cp --remove-destination /etc/resolv.conf root/etc/resolv.conf
printf '#!/bin/sh\nexit 101\n' >root/usr/sbin/policy-rc.d
chmod +x root/usr/sbin/policy-rc.d
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
export DEBIAN_FRONTEND=noninteractive LC_ALL=C
chroot root /bin/bash -ec "$1"
