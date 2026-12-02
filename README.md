# morse-halow-rpi

[![build](https://github.com/wdonega/morse-halow-rpi/actions/workflows/build.yml/badge.svg)](https://github.com/wdonega/morse-halow-rpi/actions/workflows/build.yml)
[![release](https://img.shields.io/github/v/release/wdonega/morse-halow-rpi)](https://github.com/wdonega/morse-halow-rpi/releases/latest)
[![license](https://img.shields.io/badge/license-GPL--2.0-blue)](LICENSE)

**Wi-Fi HaLow (802.11ah) on stock Raspberry Pi OS** for SPI boards built on the **Morse Micro MM6108**,
such as the **Heltec HT-HC01P** and the **Seeed Studio Wio-WM6108 (WM1302 Pi HAT)**.

No custom image and no kernel rebuild: one `.deb` installs the patched driver (DKMS), firmware,
device tree overlay and the S1G builds of `hostapd` / `wpa_supplicant`, and sets the Pi up as a
HaLow **access point** or **station**. Tested on a Raspberry Pi 5 and a Raspberry Pi 400 with kernel 6.18,
on an **Orange Pi 4 Pro** and a **Radxa Cubie A7S** (both Allwinner A733) and on a **FriendlyElec CM3588**
(Rockchip RK3588) with their vendor kernels.

## Install

```sh
curl -fLO https://github.com/wdonega/morse-halow-rpi/releases/latest/download/morse-halow-rpi_arm64.deb
sudo apt install ./morse-halow-rpi_arm64.deb linux-headers-$(uname -r)
sudo reboot
```

The install asks for the board, the role (access point or station), the network name and password.
After the reboot the Pi is on the HaLow network.

Pick the `.deb` for the Debian release your image is based on (`cat /etc/debian_version`):

| Image | File |
|---|---|
| Debian 13 trixie (current Raspberry Pi OS, Orange Pi 1.1.x, FriendlyElec) | `morse-halow-rpi_arm64.deb` |
| Debian 12 bookworm (older Raspberry Pi OS, Armbian) | `morse-halow-rpi_bookworm_arm64.deb` |
| Debian 11 bullseye (Radxa Cubie images) | `morse-halow-rpi_bullseye_arm64.deb` |

### Unattended (no questions)

Answer the questions in advance with a preseed file, for scripts or many Pis:

```sh
curl -fLO https://raw.githubusercontent.com/wdonega/morse-halow-rpi/main/examples/sta.preseed
nano sta.preseed          # board, ssid, password, address (ap.preseed for an access point)
sudo debconf-set-selections sta.preseed
curl -fLO https://github.com/wdonega/morse-halow-rpi/releases/latest/download/morse-halow-rpi_arm64.deb
sudo DEBIAN_FRONTEND=noninteractive apt install -y ./morse-halow-rpi_arm64.deb linux-headers-$(uname -r)
sudo reboot
```

Change anything later with `sudo dpkg-reconfigure morse-halow-rpi` or `halow-setup`.

## Hardware

### Tested

| Host | OS / kernel | Board | Result |
|---|---|---|---|
| Raspberry Pi 5 (RP1 SPI) | Raspberry Pi OS trixie, 6.18 `rpi-2712` | Heltec HT-HC01P V2 | works, used as AP |
| Raspberry Pi 400 | Raspberry Pi OS trixie, 6.18 `rpi-v8` | Seeed Wio-WM6108 on WM1302 Pi HAT | works, used as STA |
| Orange Pi 4 Pro (Allwinner A733) | Orange Pi 1.1.0 trixie, vendor 6.6.98 `sun60iw2` | Heltec HT-HC01P V2 | works, used as STA |
| Radxa Cubie A7S (Allwinner A733, 30-pin header) | Radxa Debian 11 bullseye, vendor 5.15.147 `a733` | Heltec HT-HC01P V2 | works, used as STA, SPI at 20 MHz |
| FriendlyElec CM3588 NAS Kit (Rockchip RK3588) | FriendlyElec Debian 13 trixie, vendor 6.1.141 | Heltec HT-HC01P V2 | works, used as STA |

Link tests: Pi 5 as AP, WPA3-SAE, small strip antennas 70 cm apart, signal -23 to -31 dBm, iperf3 TCP:

| Width (US channel) | Station | Up / down (Mbit/s) | Ping |
|---|---|---|---|
| 2 MHz (ch 38, 921 MHz) | Pi 400 | 2.9 / 4.0 | 22 ms |
| **4 MHz (ch 40, 922 MHz), default** | Pi 400 | 8.6 / 8.7 | 5 ms |
| 4 MHz (ch 40, 922 MHz) | Orange Pi 4 Pro | 10.0 / 10.0 | 4 ms |
| 4 MHz (ch 40, 922 MHz) | Radxa Cubie A7S (SPI 20 MHz) | 7.3 / 7.1 | 4 ms |
| 4 MHz (ch 40, 922 MHz) | FriendlyElec CM3588 | 8.4 / 9.0 | 4-12 ms |
| 8 MHz (ch 44, 924 MHz) | Pi 400 | 7.0 / 7.1 | 3-7 ms |

8 MHz is no faster than 4 MHz: the SPI bus is the limit, not the radio. The clock is set per board in its
overlay: 25 MHz on the Raspberry Pi, Orange Pi and CM3588 (higher gives `cmd53_write` errors), 20 MHz on the Cubie A7S
(25 MHz fails at probe).

Install paths tested on both Pis: interactive install (debconf questions), unattended install from a
preseed file, upgrade with no questions, and both Pis rebooting at the same time.
Package lifecycle tested on both Pis: fresh install on a clean system, `apt purge` (removes the
`config.txt` block, DKMS module, firmware and `/etc/halow`), upgrade with the link up, and reboots
(the AP comes back and the station reconnects without help).

Not yet tested, but expected to work: the Heltec board on a Pi 4/400, and the Seeed board on a Pi 5
(it was only tried there before the right pin map was known).

### Should work (untested)

- **Other MM6108 SPI boards** with the same wiring (CS on GPIO8 / CE0, reset on GPIO5, IRQ on GPIO25),
  for example other Quectel FGH100M carriers or the Morse Micro evaluation boards. Pick their BCF with
  `halow-setup board /usr/lib/firmware/morse/<bcf>.bin`; every BCF from `morse-firmware` is installed.
- **Other wiring**: edit `overlay/morse-mm6108-spi.dts` (pins) and rebuild.
- **Raspberry Pi 3, 4, Zero 2 W, CM4/CM5** on a **64-bit** Raspberry Pi OS (bookworm or trixie).
  The overlay uses generic labels and the driver patch is not Pi 5 specific.
- **Other 40-pin boards** (Orange Pi, Radxa, Armbian images): the HAT works where the header carries an SPI
  bus on pins 19/21/23/24 and two free GPIOs on pins 22 and 29. Each board needs its own overlay in
  `overlay/boards/`, named after its base device tree (the `fdtfile=` in `orangepiEnv.txt` or
  `armbianEnv.txt`); see [Orange Pi 4 Pro](#orange-pi-4-pro) for an example. Pull requests welcome.

### Not supported

- 32-bit Raspberry Pi OS (the package is arm64 only).
- USB or SDIO HaLow adapters, and MM8108 boards: the MM8108 firmware is included but nothing here
  was tested with it.
- HaLow chips from other vendors (e.g. Newracom NRC7292/NRC7394): different driver.

## Orange Pi 4 Pro

Same install as on a Pi; the package finds `/boot/orangepiEnv.txt` and adds its overlay
(`overlay/boards/sun60i-a733-orangepi-4-pro.dts`) to `user_overlays=`. The Orange Pi image ships the kernel
headers as a file, so install them first:

```sh
sudo dpkg -i /opt/linux-headers-*.deb
sudo apt install ./morse-halow-rpi_arm64.deb
sudo reboot
```

Its vendor kernel is built without `CONFIG_CRC7`; patch 3 below builds CRC7 into the driver.
The HaLow interface becomes `wlan0` there (the onboard Wi-Fi is `wlan1`); the package does not care.

## Radxa Cubie A7S

Its header has 30 pins, laid out like pins 1-30 of the Raspberry Pi header, and every pin the HAT uses is
there: the HAT fits with its last 10 pins hanging off the edge. Install the `bullseye` package; the
package copies the overlay (`overlay/boards/radxa-cubie-a7s.dts`) to `/boot/dtbo` and runs `u-boot-update`.

Radxa's Debian 11 image points at `deb.debian.org/debian-security`, which no longer serves bullseye.
If `apt` fails with 404 errors, switch it to the archive first:

```sh
sudo sed -i 's|https://deb.debian.org/debian-security|http://archive.debian.org/debian-security|' /etc/apt/sources.list.d/*.list
sudo apt update
```

## FriendlyElec CM3588 NAS Kit

**The HAT goes on the other way round:** the header has the Raspberry Pi pinout but is turned 180 degrees,
so the HAT faces out, over the edge of the board. Plugged in facing the board, the radio gets no power on
the right pins and every read returns `0xffffffff` (`cmd53_read ... ret:-71`).

FriendlyElec's boot loader takes the device tree from the eMMC `resource` partition and loads no overlays.
The package leaves the boot partitions alone: it installs the overlay
(`overlay/boards/friendlyelec-cm3588.dts`) as `/lib/firmware/morse-mm6108-spi.dtbo` and loads
`morse_dtoverlay`, a small module built with the driver, from `/etc/modules-load.d/morse-halow-rpi.conf`;
the module applies the overlay at boot. The kernel headers are installed in FriendlyElec's image.
Its 6.1 kernel carries the 6.2 `cfg80211_port_authorized()` signature; patch 4 below handles it.

## Pins

| Signal | Header pin | Raspberry Pi (BCM) | Orange Pi 4 Pro | Radxa Cubie A7S | CM3588 |
|---|---|---|---|---|---|
| SPI MOSI / MISO / SCLK | 19 / 21 / 23 | GPIO 10 / 9 / 11 | SPI3: PE2 / PE3 / PE1 | SPI1: PD12 / PD13 / PD11 | SPI0 M2: GPIO1_B2 / B1 / B3 |
| CS | 24 | GPIO 8 (CE0, driven as GPIO) | PE12 (SPI3 CS0, hardware) | PD10 (SPI1 CS0, hardware) | GPIO1_B4 (SPI0 CS0, hardware) |
| Reset | 29 | GPIO 5 | PD0 | PB2 | GPIO3_B5 |
| SPI IRQ (active low) | 22 | GPIO 25 | PD23 | PL5 | GPIO1_B5 |

`power-gpios` (wake on GPIO3, busy on GPIO7) is not used: GPIO3 is I2C1 SCL and is often taken
(e.g. by an Argon case fan). The driver then runs without hardware power save.
The pin map published for the WM1302 HAT (reset 17 / IRQ 5) did not match the Seeed HAT tested here;
these pins were measured on the hardware.

## Preseed reference

| Question | Values |
|---|---|
| `morse-halow-rpi/board` | `hc01p`, `wm6108`, `other` (then `morse-halow-rpi/bcf` = BCF file), `none` |
| `morse-halow-rpi/country` | country code present in the BCF, default `US` |
| `morse-halow-rpi/role` | `ap`, `sta`, `none` |
| `morse-halow-rpi/ssid` | network name, default `halow` |
| `morse-halow-rpi/password` | WPA3-SAE password, 8+ characters; empty on an AP = generate one |
| `morse-halow-rpi/address` | IPv4 CIDR; empty = `10.42.0.1/24` (AP) or `10.42.0.2/24` (station) |
| `morse-halow-rpi/width` | AP channel width in MHz: `4` (default), `2`, `8` |

The board cannot be detected: the tested modules leave the board type in OTP unset and the HATs have no
ID EEPROM. Questions are asked only on a fresh install or `dpkg-reconfigure`; upgrades keep the current
setup. The password is not kept in the debconf database, only in `/etc/halow` (mode 600);
`sudo halow-setup password` prints it.

## Usage

| Command | What it does |
|---|---|
| `halow-setup board hc01p [COUNTRY]` | Heltec HT-HC01P; downloads its BCF from Heltec (checksum pinned) |
| `halow-setup board wm6108 [COUNTRY]` | Seeed Wio-WM6108 / Quectel FGH100M-H |
| `halow-setup board FILE.bin [COUNTRY]` | any other BCF |
| `halow-setup ap [--ssid S] [--password P] [--address CIDR] [--width 2\|4\|8]` | access point, default `halow`, `10.42.0.1/24`, 4 MHz; keeps the current password, or generates one |
| `halow-setup sta [--password P] [--ssid S] [--address CIDR]` | station, default `10.42.0.2/24`; keeps the current password |
| `halow-setup password` | print the network password |
| `halow-setup off` / `status` | stop the service / show board, role, link |
| `halow-check` | driver, overlay, dmesg and interface diagnostics |

The role survives reboots (`halow-ap.service` or `halow-sta.service`). Files live in `/etc/halow/`.
The HaLow interface is found by driver, so its name (`wlan0`, `wlan1`, ...) does not matter, and
NetworkManager is told to leave it alone (`driver:morse_spi` in `conf.d`, plus a udev rule setting
`NM_UNMANAGED`, which holds even when another `conf.d` file sets `unmanaged-devices`).

Stations follow the access point's channel and width. COUNTRY must exist in the board's BCF (default `US`).
Only US channels 38, 40 and 44 (920-928 MHz) have been tested. In Brazil they fall inside the 915-928 MHz
band; check your local rules before transmitting.

## What the package changes

- Builds the `morse` module with DKMS for every installed kernel that has headers (rebuilt on kernel updates).
- Adds this block to `config.txt` (backup in `config.txt.bak-morse-halow`); removing the package removes it:
  ```
  # >>> morse-halow-rpi
  [all]
  dtparam=spi=on
  dtoverlay=morse-mm6108-spi
  # <<< morse-halow-rpi
  ```
- On Orange Pi / Armbian images: copies the board's overlay to `/boot/overlay-user/morse-mm6108-spi.dtbo`
  and adds it to `user_overlays=` (backup in `*Env.txt.bak-morse-halow`); removing the package removes both.
- On Radxa images: copies the board's overlay to `/boot/dtbo` and runs `u-boot-update`.
- On boards whose boot loader loads no overlays (FriendlyElec CM3588): copies the board's overlay to
  `/lib/firmware/morse-mm6108-spi.dtbo` and writes `/etc/modules-load.d/morse-halow-rpi.conf`, which loads
  `morse_dtoverlay` at boot; removing the package removes both.
- Writes `/etc/modprobe.d/morse.conf` when you run `halow-setup board`.

## Driver patches

The package applies four patches to Morse Micro's `morse_driver` (`patches/morse_driver/`).
All four are submitted upstream in [MorseMicro/morse_driver#21](https://github.com/MorseMicro/morse_driver/pull/21):

1. **GPIO chip select during init.** On kernels >= 6.4 `SPI_CS_HIGH` is ignored for GPIO chip selects, so
   the chip's SPI-mode training burst goes out with CS asserted. Every response then arrives two bits off
   and probe fails at CMD63 with `-71`. The patch releases the CS GPIO for the burst. (`spi_transfer.cs_off`
   is no help: the Pi 5's DesignWare controller stops the clock and the transfer times out.)
   [#16](https://github.com/MorseMicro/morse_driver/pull/16) fixes the same symptom differently, tested on a Pi 4.
2. **`ignore_user_regdom` parameter.** Keeps the `country` module parameter when the host sets another
   regulatory domain (e.g. `cfg80211.ieee80211_regdom=BR` for the onboard Wi-Fi) that the BCF lacks.
3. **CRC7 fallback.** Some vendor kernels (Orange Pi 4 Pro) are built without `CONFIG_CRC7`, and the module
   fails to link (`crc7_be` undefined). The patch builds the same table and function into the driver,
   only when the kernel lacks them.
4. **Backported `cfg80211_port_authorized()`.** Some vendor 6.1 kernels (FriendlyElec's Rockchip kernel for the
   CM3588) carry the 6.2 signature with `td_bitmap`, and the version check picks the old call (`too few
   arguments`). The Makefile looks for `td_bitmap` in the kernel's `cfg80211.h` and uses the new call.

## Troubleshooting

- **Only `RX signal field error` in dmesg and the station keeps scanning:** antennas. Neither side hears
  anything without them. Power off before connecting them.
- **`cmd53_write` errors or CMD63 `-71` on a new board:** the SPI clock is too fast. Try a lower one with
  `options morse ... spi_clock_speed=20000000` in `/etc/modprobe.d/morse.conf`, then lower `spi-max-frequency`
  in the board's overlay.
- **`Country code XX not found in BCF`:** pick a country the BCF has (`halow-setup board <board> US`).
- **CMD63 `-71` at probe on a Raspberry Pi:** the driver was not built from this package (unpatched).
- **`Firmware morse/mm6108.bin not found`:** the image does not merge `/usr`; the package links
  `/lib/firmware/morse` to `/usr/lib/firmware/morse` (reinstall it if the link is missing).
- **Power:** use the official supply. The boards brown out on weak ones.

## Building

`build.sh` downloads the pinned upstream sources (`versions.env`), applies the patches, builds the
userspace tools and produces `dist/morse-halow-rpi_<version>_arm64.deb`. It runs on arm64 Debian bullseye, bookworm or trixie
(or an image based on one) with the build dependencies listed at the top of the script; the package then fits
that release. GitHub Actions builds all three on every push and attaches them to a release for every `v*` tag.

## Licensing

- This repository (patches, scripts, overlay): GPL-2.0, see `LICENSE`.
- `morse_driver`: GPL-2.0. `hostap`: BSD. `morse_cli`: GPL-2.0-or-later.
- MM6108 firmware and the BCFs from `morse-firmware`: Morse Micro binary distribution license, for use only with
  Morse Micro HaLow chips. They are redistributed unmodified with their licenses in `/usr/share/doc/morse-halow-rpi/`.
- The Heltec BCF is not redistributed; `halow-setup` downloads it from Heltec.

Not affiliated with Morse Micro, Heltec, Seeed Studio or Quectel.
