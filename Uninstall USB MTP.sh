#!/bin/bash
# Uninstaller for BATLEXP G350 Composite USB (MTP + RNDIS)

echo "Stopping and removing USB MTP + RNDIS..."
sudo bash -c "
systemctl stop usb-composite.service 2>/dev/null || true
systemctl disable usb-composite.service 2>/dev/null || true
rm -f /etc/systemd/system/usb-composite.service
systemctl daemon-reload
rm -f /usr/local/bin/usb-composite.sh /usr/local/bin/umtprd
rm -rf /etc/umtprd
rm -f /lib/modules/\$(uname -r)/kernel/drivers/usb/gadget/function/usb_f_fs.ko
/sbin/depmod -a
"
echo "Uninstalled! Rebooting or restoring g_ether..."
sudo /sbin/modprobe g_ether 2>/dev/null || true
sleep 3
