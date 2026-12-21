#!/bin/bash
# Toggle BATLEXP G350 between USB Peripheral mode (MTP + RNDIS) and USB Host mode (OTG Wi-Fi / Controllers)
export PATH="/usr/sbin:/sbin:/usr/bin:/bin:$PATH"

DTB_MAIN="/boot/rk3326-g350-linux.dtb"
DTB_PERIPH="/boot/rk3326-g350-peripheral.dtb"
DTB_HOST="/boot/rk3326-g350-host.dtb"

if [ -z "$SSH_CONNECTION" ]; then
    for tty in /dev/tty0 /dev/tty1; do
        if [ -e "$tty" ]; then
            sudo chmod 666 "$tty" 2>/dev/null
            exec > "$tty" 2>&1
            break
        fi
    done
fi

if [ ! -s "$DTB_PERIPH" ] || [ ! -s "$DTB_HOST" ]; then
    echo "ERROR: Run 'Install USB MTP' first to generate the Host/Peripheral DTBs."
    sleep 4
    exit 1
fi

if [ -f /proc/device-tree/usb@ff300000/dr_mode ] && grep -aq "peripheral" /proc/device-tree/usb@ff300000/dr_mode; then
    echo "Switching to USB HOST mode (for OTG Wi-Fi / controllers)..."
    sudo cp "$DTB_HOST" "$DTB_MAIN"
else
    echo "Switching to USB PERIPHERAL mode (for PC MTP + RNDIS)..."
    sudo cp "$DTB_PERIPH" "$DTB_MAIN"
fi

sync
echo "Rebooting in 2 seconds..."
sleep 2
sudo reboot
