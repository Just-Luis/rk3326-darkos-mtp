#!/bin/bash
# Installer for BATLEXP G350 Composite USB (MTP + RNDIS) on dArkOS (kernel 4.4.189 aarch64)
# Runs entirely on the console from Options -> Tools.

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
FILES_DIR="$SCRIPT_DIR/g350-mtp-files"
KVER="$(uname -r)"

echo "=========================================="
echo " BATLEXP G350 USB MTP + RNDIS Installer"
echo "=========================================="

if [ "$KVER" != "4.4.189" ]; then
    echo "WARNING: Expected kernel 4.4.189, found $KVER."
    echo "usb_f_fs.ko may not load on a different kernel."
fi

if [ ! -d "$FILES_DIR" ]; then
    echo "ERROR: Missing folder $FILES_DIR"
    sleep 4
    exit 1
fi

sudo bash -c "
set -e
mkdir -p /etc/umtprd
mkdir -p /lib/modules/$KVER/kernel/drivers/usb/gadget/function

cp '$FILES_DIR/usb_f_fs.ko' '/lib/modules/$KVER/kernel/drivers/usb/gadget/function/usb_f_fs.ko'
chown root:root '/lib/modules/$KVER/kernel/drivers/usb/gadget/function/usb_f_fs.ko'
chmod 644 '/lib/modules/$KVER/kernel/drivers/usb/gadget/function/usb_f_fs.ko'

cp '$FILES_DIR/umtprd' '/usr/local/bin/umtprd'
cp '$FILES_DIR/usb-composite.sh' '/usr/local/bin/usb-composite.sh'
chown root:root /usr/local/bin/umtprd /usr/local/bin/usb-composite.sh
chmod 755 /usr/local/bin/umtprd /usr/local/bin/usb-composite.sh

cp '$FILES_DIR/umtprd.conf' '/etc/umtprd/umtprd.conf'
chown root:root /etc/umtprd/umtprd.conf
chmod 644 /etc/umtprd/umtprd.conf

cp '$FILES_DIR/usb-composite.service' '/etc/systemd/system/usb-composite.service'
chown root:root /etc/systemd/system/usb-composite.service
chmod 644 /etc/systemd/system/usb-composite.service

/sbin/depmod -a
systemctl daemon-reload
systemctl enable usb-composite.service
"

echo ""
echo "Installation complete!"
echo "Starting USB MTP + RNDIS now (if in Peripheral mode)..."
sudo systemctl restart usb-composite.service || true
echo "Done! You can also run 'Restart USB MTP' from Tools if needed."
sleep 3
