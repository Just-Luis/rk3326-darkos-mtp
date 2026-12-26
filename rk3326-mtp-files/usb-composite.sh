#!/bin/bash
# Composite USB Gadget: RNDIS (Network/Internet Sharing) + MTP (uMTP-Responder)
export PATH="/sbin:/usr/sbin:/bin:/usr/bin:/usr/local/bin:$PATH"

GADGET_DIR="/sys/kernel/config/usb_gadget/g_multi"
FFS_DIR="/dev/ffs-mtp"
UDC_NAME="ff300000.usb"

is_peripheral_mode() {
    if [ -f /proc/device-tree/usb@ff300000/dr_mode ]; then
        grep -aq "peripheral" /proc/device-tree/usb@ff300000/dr_mode && return 0
        return 1
    fi
    [ -e "/sys/class/udc/$UDC_NAME" ]
}

stop_composite() {
    if [ -d "$GADGET_DIR" ]; then
        echo "" > "$GADGET_DIR/UDC" 2>/dev/null || true
    fi
    pkill -x umtprd 2>/dev/null || true
    sleep 0.5
    if mountpoint -q "$FFS_DIR" 2>/dev/null; then
        umount "$FFS_DIR" 2>/dev/null || true
    fi
    rmdir "$FFS_DIR" 2>/dev/null || true
    if [ -d "$GADGET_DIR" ]; then
        rm -f "$GADGET_DIR/os_desc/c.1" 2>/dev/null || true
        rm -f "$GADGET_DIR/configs/c.1/rndis.usb0" 2>/dev/null || true
        rm -f "$GADGET_DIR/configs/c.1/ffs.mtp" 2>/dev/null || true
        rmdir "$GADGET_DIR/configs/c.1/strings/0x409" 2>/dev/null || true
        rmdir "$GADGET_DIR/configs/c.1" 2>/dev/null || true
        rmdir "$GADGET_DIR/functions/rndis.usb0" 2>/dev/null || true
        rmdir "$GADGET_DIR/functions/ffs.mtp" 2>/dev/null || true
        rmdir "$GADGET_DIR/strings/0x409" 2>/dev/null || true
        rmdir "$GADGET_DIR" 2>/dev/null || true
    fi
}

start_composite() {
    if ! is_peripheral_mode || [ ! -e "/sys/class/udc/$UDC_NAME" ]; then
        echo "Console is not in USB Peripheral mode. Skipping MTP + RNDIS."
        exit 0
    fi

    stop_composite

    if lsmod | grep -q "^g_ether"; then
        modprobe -r g_ether 2>/dev/null || true
        modprobe -r usb_f_rndis 2>/dev/null || true
        modprobe -r usb_f_eem 2>/dev/null || true
        modprobe -r u_ether 2>/dev/null || true
    fi

    modprobe libcomposite 2>/dev/null || true
    modprobe usb_f_rndis 2>/dev/null || true
    modprobe usb_f_fs 2>/dev/null || true
    if ! mountpoint -q /sys/kernel/config 2>/dev/null; then
        mount -t configfs none /sys/kernel/config 2>/dev/null || true
    fi

    mkdir -p "$GADGET_DIR"
    cd "$GADGET_DIR"

    echo 0x1d6b > idVendor
    echo 0x0104 > idProduct
    echo 0x0100 > bcdDevice
    echo 0x0200 > bcdUSB
    echo 0xEF   > bDeviceClass
    echo 0x02   > bDeviceSubClass
    echo 0x01   > bDeviceProtocol

    mkdir -p strings/0x409
    echo "RK3326-0001" > strings/0x409/serialnumber
    echo "dArkOS"      > strings/0x409/manufacturer
    echo "RK3326"      > strings/0x409/product

    echo 1         > os_desc/use
    echo 0xcd      > os_desc/b_vendor_code
    echo "MSFT100" > os_desc/qw_sign

    mkdir -p configs/c.1/strings/0x409
    echo "RNDIS + MTP" > configs/c.1/strings/0x409/configuration
    echo 500 > configs/c.1/MaxPower
    ln -sf configs/c.1 os_desc/c.1

    mkdir -p functions/rndis.usb0
    echo "02:C3:D9:B8:00:01" > functions/rndis.usb0/host_addr
    echo "02:C3:D9:B8:00:02" > functions/rndis.usb0/dev_addr
    echo "RNDIS"   > functions/rndis.usb0/os_desc/interface.rndis/compatible_id
    echo "5162001" > functions/rndis.usb0/os_desc/interface.rndis/sub_compatible_id
    ln -sf functions/rndis.usb0 configs/c.1/rndis.usb0

    mkdir -p functions/ffs.mtp
    ln -sf functions/ffs.mtp configs/c.1/ffs.mtp

    mkdir -p "$FFS_DIR"
    if ! mountpoint -q "$FFS_DIR"; then
        mount -t functionfs mtp "$FFS_DIR"
    fi

    /usr/local/bin/umtprd >/var/log/umtprd.log 2>&1 &
    for i in $(seq 1 30); do
        [ -e "$FFS_DIR/ep1" ] && break
        sleep 0.1
    done

    if [ ! -e "$FFS_DIR/ep1" ]; then
        echo "ERROR: umtprd failed to create $FFS_DIR/ep1"
        exit 1
    fi

    echo "$UDC_NAME" > "$GADGET_DIR/UDC"
    sleep 1
    ip link set usb0 up 2>/dev/null || true
    echo "Composite RNDIS + MTP enabled!"
}

case "${1:-start}" in
    start)
        start_composite
        ;;
    stop)
        stop_composite
        modprobe g_ether 2>/dev/null || true
        ;;
    restart)
        start_composite
        ;;
    *)
        echo "Usage: $0 {start|stop|restart}"
        exit 1
        ;;
esac
