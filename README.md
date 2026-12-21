# RK3326 (dArkOS / dArkOSen) — Native USB MTP + RNDIS

Turns your **RK3326** handheld (**BATLEXP G350**, **R36S**, and similar devices) running **dArkOS / dArkOSen (kernel `4.4.189`)** into a **Composite USB Device (`RNDIS + MTP`)**:
- **MTP (`RK3326` in Windows Explorer):** Read and write `/roms`, `/home/ark`, and `/boot` directly like an Android phone—no SSH, no Samba setup, and no need to pull the SD card.
- **RNDIS (`Remote NDIS Compatible Device`):** Keeps USB networking (SSH, Samba, and PC internet sharing) working at the same time over the same USB-C cable.
- **Automatic DTB setup:** Auto-detects your active `.dtb` from `/boot/boot.ini`, backs it up as `.original`, generates `.peripheral.dtb` & `.host.dtb`, and switches to Peripheral mode for you.
- **Safe in Host mode:** Only starts MTP + RNDIS when booted in Peripheral mode; safely skips if you switch back to Host mode for USB Wi-Fi dongles or wired controllers.

## Requirements
- **dArkOS / dArkOSen** running Linux kernel **`4.4.189` (`aarch64`)**
- A **USB-A to USB-C cable** *(USB-C to USB-C cables often do not enumerate on RK3326; on R36S, use the **OTG** USB-C port, not the DC charging port)*

## Installation
1. Download `rk3326-darkos-mtp.zip` from the [Releases](https://github.com/Just-Luis/rk3326-darkos-mtp/releases) page.
2. Open your **`ROMS`** SD card partition and extract the contents into **`/tools/`** (which appears as **Options → Tools** on the console):
   - `Install USB MTP.sh`
   - `Switch USB Host-Peripheral.sh`
   - `Restart USB MTP.sh`
   - `Uninstall USB MTP.sh`
   - `rk3326-mtp-files/` *(entire folder)*
3. Put the SD card back in the console, boot it, and run **Options → Tools → `Install USB MTP`**.
4. The console will generate the DTBs, switch to Peripheral mode, install MTP + RNDIS, and reboot automatically if needed.
5. Plug the console into your PC with a **USB-A to USB-C cable**: **`RK3326`** will appear in Windows Explorer with `ROMS`, `ark`, and `boot`!

## Included Tools
- **`Switch USB Host-Peripheral.sh`:** One-click toggle between **Peripheral mode** (PC MTP + RNDIS) and **Host mode** (OTG Wi-Fi dongles / controllers) with automatic reboot.
- **`Restart USB MTP.sh`:** Re-binds the composite gadget if Windows doesn't re-detect the console after unplugging/replugging.
- **`Uninstall USB MTP.sh`:** Cleanly removes all MTP files and service.

## Companion Script
If you also want a full on-device TUI to share your PC's Wi-Fi over USB, check out [BatleXP-G350_USBNetworkManager](https://github.com/Just-Luis/BatleXP-G350_USBNetworkManager).

## Credits & Licenses
- `usb_f_fs.ko` (GPLv2): Compiled from `christianhaitian/linux` (`odroidgoA-4.4.y`, `4.4.189`).
- `umtprd` (GPLv3): Static `aarch64` build of [viveris/uMTP-Responder](https://github.com/viveris/uMTP-Responder).
