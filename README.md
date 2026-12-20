# BATLEXP G350 — Native USB MTP + RNDIS (dArkOS / dArkOSen)

Turns your BATLEXP G350 into a **Composite USB Device (`RNDIS + MTP`)** when booted in USB Peripheral mode:
- **MTP (`G350` in Windows Explorer):** Read and write `/roms`, `/home/ark`, and `/boot` directly like an Android phone—no SSH, no Samba setup, and no need to unmount the SD card.
- **RNDIS (`Remote NDIS Compatible Device`):** Keeps USB networking (SSH, Samba, and PC internet sharing) working at the same time over the same USB-C cable.
- **Auto-starts on boot** (only when booted with a Peripheral `.dtb` where `/sys/class/udc/ff300000.usb` exists; safely skips if booted in USB Host mode).

## Requirements
- **dArkOS / dArkOSen** running Linux kernel **`4.4.189` (`aarch64`)**
- Console booted with **`rk3326-g350-peripheral.dtb`** (USB Peripheral mode)

## Easy Installation (No code runs on your PC)
1. Plug your G350 microSD card into your PC (or copy via your existing method) and open the **`ROMS`** partition.
2. Copy the contents of this folder into **`/tools/`** on the `ROMS` partition (which appears as **Options → Tools** on the console):
   - `Install USB MTP.sh`
   - `Uninstall USB MTP.sh`
   - `Restart USB MTP.sh`
   - `g350-mtp-files/` *(entire folder)*
3. Put the SD card back in the G350 and boot it.
4. On the console, go to **Options → Tools → `Install USB MTP`** and run it.
5. Plug the G350 into your PC via USB-C: **`G350`** will appear in Windows Explorer with `ROMS`, `ark`, and `boot`!

## Notes
- **Internet Sharing on Windows:** The composite gadget creates a new `Remote NDIS Compatible Device` adapter in Windows. If you share your PC's Wi-Fi with the console, select this new adapter in Windows Network Connections → Wi-Fi Properties → Sharing.
- **Unplugging / Replugging:** If Windows doesn't re-detect `G350` after unplugging and replugging the cable, run **Options → Tools → `Restart USB MTP`**.
- **Uninstall:** Run **Options → Tools → `Uninstall USB MTP`** to cleanly remove everything and restore standard `g_ether`.

## Credits & Licenses
- `usb_f_fs.ko` (GPLv2): Compiled from `christianhaitian/linux` (`odroidgoA-4.4.y`, `4.4.189`).
- `umtprd` (GPLv3): Static `aarch64` build of [viveris/uMTP-Responder](https://github.com/viveris/uMTP-Responder).
