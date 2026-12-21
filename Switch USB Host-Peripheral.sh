#!/bin/bash
# Toggle RK3326 (G350 / R36S) between USB Peripheral mode (MTP + RNDIS) and USB Host mode (OTG Wi-Fi / Controllers)
export PATH="/usr/sbin:/sbin:/usr/bin:/bin:$PATH"

detect_dtb() {
    local dtb_rel=""
    if [ -f /boot/boot.ini ]; then
        dtb_rel=$(grep -E 'dtb_loadaddr.*\.dtb' /boot/boot.ini 2>/dev/null | head -n1 | awk '{print $NF}' | tr -d '"\r')
        if [ -z "$dtb_rel" ]; then
            dtb_rel=$(grep -E '^[[:space:]]*setenv[[:space:]]+dtb_name' /boot/boot.ini 2>/dev/null | head -n1 | sed -E 's/.*dtb_name[[:space:]]+"?([^"[:space:]]+)"?.*/\1/' | tr -d '\r')
        fi
    fi
    dtb_rel="${dtb_rel#/}"
    if [ -n "$dtb_rel" ] && [ -f "/boot/$dtb_rel" ]; then
        echo "/boot/$dtb_rel"
        return 0
    fi
    local fallback
    fallback=$(ls /boot/rk3326-*-linux.dtb 2>/dev/null | grep -vE '\.(original|peripheral|host)\.dtb$' | head -n1)
    [ -n "$fallback" ] && [ -f "$fallback" ] && echo "$fallback" && return 0
    return 1
}

if [ -z "$SSH_CONNECTION" ]; then
    for tty in /dev/tty0 /dev/tty1; do
        if [ -e "$tty" ]; then
            sudo chmod 666 "$tty" 2>/dev/null
            exec > "$tty" 2>&1
            break
        fi
    done
fi

DTB_MAIN="$(detect_dtb || true)"
DTB_PERIPH="${DTB_MAIN%.dtb}.peripheral.dtb"
DTB_HOST="${DTB_MAIN%.dtb}.host.dtb"

if [ -z "$DTB_MAIN" ] || [ ! -s "$DTB_PERIPH" ] || [ ! -s "$DTB_HOST" ]; then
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
