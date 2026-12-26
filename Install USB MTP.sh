#!/bin/bash
# Single-pass installer for RK3326 (G350 / R36S / R36H) Composite USB (MTP + RNDIS) on dArkOS (4.4.189) & DavOS (5.10)
# - Auto-detects active DTB from /boot/boot.ini (supports G350, R36S, and other RK3326 dArkOS devices)
# - Generates host & peripheral DTBs from the stock DTB (preserving .original backup)
# - Switches the active DTB to USB Peripheral mode
# - Installs usb_f_fs.ko, umtprd, usb-composite.sh, and enables usb-composite.service
# - Reboots if needed so Peripheral mode + MTP are active immediately

export PATH="/usr/sbin:/sbin:/usr/bin:/bin:/usr/local/bin:$PATH"

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
FILES_DIR="$SCRIPT_DIR/rk3326-mtp-files"
KVER="$(uname -r)"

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

echo "=========================================="
echo " RK3326 (G350/R36S) USB MTP Installer"
echo "=========================================="

if [ ! -d "$FILES_DIR" ]; then
    echo "ERROR: Missing folder $FILES_DIR"
    sleep 4
    exit 1
fi

echo "[1/4] Preparing USB Peripheral & Host DTBs..."
DTB_MAIN="$(detect_dtb || true)"
if [ -n "$DTB_MAIN" ] && [ -f "$DTB_MAIN" ]; then
    DTB_ORIG="${DTB_MAIN}.original"
    DTB_PERIPH="${DTB_MAIN%.dtb}.peripheral.dtb"
    DTB_HOST="${DTB_MAIN%.dtb}.host.dtb"
    echo " -> Detected DTB: $DTB_MAIN"

    if [ ! -s "$DTB_ORIG" ]; then
        sudo cp "$DTB_MAIN" "$DTB_ORIG"
        sync
    fi

    if [ ! -s "$DTB_PERIPH" ] || [ ! -s "$DTB_HOST" ]; then
        sudo python3 - "$DTB_ORIG" "$DTB_PERIPH" "$DTB_HOST" <<'PYEOF'
import struct, sys

src_path, periph_path, host_path = sys.argv[1], sys.argv[2], sys.argv[3]

class FdtNode:
    def __init__(self, name):
        self.name = name; self.props = {}; self.children = []

def parse_fdt(data):
    magic, totalsize, off_struct, off_strings, off_memrsv, version, last_comp, boot_cpuid, sz_strings, sz_struct = struct.unpack('>10I', data[:40])
    assert magic == 0xd00dfeed
    def get_str(offset):
        s = data[off_strings + offset:]
        return s[:s.find(b'\0')].decode('latin1')
    pos = off_struct; root = None; stack = []
    while pos < off_struct + sz_struct:
        token = struct.unpack('>I', data[pos:pos+4])[0]; pos += 4
        if token == 1:
            name_end = data.find(b'\0', pos)
            node = FdtNode(data[pos:name_end].decode('latin1'))
            pos = (name_end + 1 + 3) & ~3
            if stack: stack[-1].children.append(node)
            else: root = node
            stack.append(node)
        elif token == 2:
            stack.pop()
        elif token == 3:
            val_len, name_off = struct.unpack('>II', data[pos:pos+8]); pos += 8
            val = data[pos:pos+val_len]; pos = (pos + val_len + 3) & ~3
            stack[-1].props[get_str(name_off)] = val
        elif token == 4:
            continue
        elif token == 9:
            break
    return root, data[off_memrsv:off_struct]

def serialize_fdt(root, memrsv):
    strings_map = {}; strings_data = bytearray()
    def add_string(s):
        if s not in strings_map:
            strings_map[s] = len(strings_data)
            strings_data.extend(s.encode('latin1') + b'\0')
        return strings_map[s]
    struct_data = bytearray()
    def write_node(node):
        struct_data.extend(struct.pack('>I', 1))
        struct_data.extend(node.name.encode('latin1') + b'\0')
        while len(struct_data) % 4 != 0: struct_data.append(0)
        for k, v in node.props.items():
            name_off = add_string(k)
            struct_data.extend(struct.pack('>III', 3, len(v), name_off))
            struct_data.extend(v)
            while len(struct_data) % 4 != 0: struct_data.append(0)
        for ch in node.children: write_node(ch)
        struct_data.extend(struct.pack('>I', 2))
    write_node(root); struct_data.extend(struct.pack('>I', 9))
    off_memrsv = 48
    off_struct = (off_memrsv + len(memrsv) + 7) & ~7
    off_strings = (off_struct + len(struct_data) + 7) & ~7
    totalsize = off_strings + len(strings_data)
    hdr = struct.pack('>10I', 0xd00dfeed, totalsize, off_struct, off_strings, off_memrsv, 17, 16, 0, len(strings_data), len(struct_data)) + b'\0' * (off_memrsv - 40)
    res = bytearray(totalsize)
    res[:len(hdr)] = hdr
    res[off_memrsv:off_memrsv+len(memrsv)] = memrsv
    res[off_struct:off_struct+len(struct_data)] = struct_data
    res[off_strings:off_strings+len(strings_data)] = strings_data
    return bytes(res)

def find_node(node, path):
    curr = node
    for part in [p for p in path.split('/') if p]:
        found = next((ch for ch in curr.children if ch.name == part), None)
        if not found: return None
        curr = found
    return curr

orig_data = open(src_path, 'rb').read()
for mode, out_path in [('peripheral', periph_path), ('host', host_path)]:
    root, memrsv = parse_fdt(orig_data)
    usb_node = find_node(root, '/usb@ff300000')
    otg_port = find_node(root, '/syscon@ff2c0000/usb2-phy@100/otg-port')
    if usb_node:
        usb_node.props['dr_mode'] = mode.encode('latin1') + b'\x00'
        if otg_port:
            otg_port.props['status'] = b'okay\x00'
        open(out_path, 'wb').write(serialize_fdt(root, memrsv))
PYEOF
        sync
    fi

    if [ -s "$DTB_PERIPH" ]; then
        sudo cp "$DTB_PERIPH" "$DTB_MAIN"
        sync
        echo " -> Peripheral DTB applied."
    fi
else
    echo "WARNING: Could not detect active DTB in /boot; skipping DTB patching."
fi

echo "[2/4] Installing uMTP-Responder & kernel support..."
sudo bash -c "
set -e
mkdir -p /etc/umtprd

if [ '$KVER' = '4.4.189' ]; then
    mkdir -p /lib/modules/$KVER/kernel/drivers/usb/gadget/function
    cp '$FILES_DIR/usb_f_fs.ko' '/lib/modules/$KVER/kernel/drivers/usb/gadget/function/usb_f_fs.ko'
    chown root:root '/lib/modules/$KVER/kernel/drivers/usb/gadget/function/usb_f_fs.ko'
    chmod 644 '/lib/modules/$KVER/kernel/drivers/usb/gadget/function/usb_f_fs.ko'
    /sbin/depmod -a
elif ! grep -q functionfs /proc/filesystems 2>/dev/null; then
    echo 'WARNING: Kernel $KVER is not 4.4.189 and functionfs is not built-in.'
fi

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

systemctl daemon-reload
systemctl enable usb-composite.service
"

echo "[3/4] Checking current USB mode..."
if [ -f /proc/device-tree/usb@ff300000/dr_mode ] && grep -aq "peripheral" /proc/device-tree/usb@ff300000/dr_mode; then
    echo "[4/4] Already in Peripheral mode! Starting MTP + RNDIS now..."
    sudo systemctl restart usb-composite.service || true
    echo "Done! Plug into PC with a USB-A to USB-C cable."
    sleep 3
else
    echo "[4/4] Rebooting in 3 seconds to activate USB Peripheral mode + MTP..."
    sync
    sleep 3
    sudo reboot
fi
