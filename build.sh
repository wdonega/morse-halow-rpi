#!/bin/bash
# Build morse-halow-rpi_<version>_<arch>.deb on arm64 Debian bullseye, bookworm or trixie (or a derived image).
# Build deps: build-essential pkg-config libnl-3-dev libnl-genl-3-dev libnl-route-3-dev
#             libssl-dev libusb-1.0-0-dev device-tree-compiler dpkg-dev curl ca-certificates
set -euo pipefail
ROOT=$(cd "$(dirname "$0")" && pwd)
. "$ROOT/versions.env"
VERSION=${VERSION:-$PKG_VERSION}
ARCH=$(dpkg --print-architecture)
WORK=${WORK:-$ROOT/build}
OUT=${OUT:-$ROOT/dist}
JOBS=$(nproc)
GH=https://github.com/MorseMicro
SRC=$WORK/src
PKG=$WORK/pkg
NAME=morse-halow-rpi

rm -rf "$WORK"; mkdir -p "$SRC" "$PKG" "$OUT"

fetch() { # url dest
	echo "== fetch $1"
	mkdir -p "$2"
	curl -fsSL "$1" | tar -xz -C "$2" --strip-components=1
}
fetch "$GH/morse_driver/archive/refs/tags/$MORSE_TAG.tar.gz"   "$SRC/morse_driver"
fetch "$GH/mm_rate_control/archive/$MMRC_COMMIT.tar.gz"        "$SRC/morse_driver/mmrc-submodule"
fetch "$GH/hostap/archive/refs/tags/$MORSE_TAG.tar.gz"         "$SRC/hostap"
fetch "$GH/morse_cli/archive/refs/tags/$MORSE_TAG.tar.gz"      "$SRC/morse_cli"
fetch "$GH/morse-firmware/archive/refs/tags/$MORSE_TAG.tar.gz" "$SRC/morse-firmware"

echo "== patch morse_driver"
for p in "$ROOT"/patches/morse_driver/*.patch; do
	patch -d "$SRC/morse_driver" -p1 --no-backup-if-mismatch < "$p"
done

echo "== build hostapd / wpa_supplicant (S1G)"
for d in hostapd wpa_supplicant; do
	cp "$SRC/hostap/$d/defconfig" "$SRC/hostap/$d/.config"
	make -C "$SRC/hostap/$d" -j"$JOBS" EXTRA_CFLAGS=-Wno-error >"$WORK/$d.log" 2>&1 \
		|| { tail -30 "$WORK/$d.log"; exit 1; }
done

echo "== build morse_cli"
# NL80211 transport: hostapd_s1g calls morse_cli to set the S1G channel.
make -C "$SRC/morse_cli" -j"$JOBS" CONFIG_MORSE_TRANS_NL80211=1 >"$WORK/morse_cli.log" 2>&1 \
	|| { tail -30 "$WORK/morse_cli.log"; exit 1; }

echo "== assemble package"
install -d "$PKG/DEBIAN" "$PKG/usr/sbin" "$PKG/usr/libexec/$NAME" "$PKG/usr/share/$NAME" \
	"$PKG/usr/lib/firmware/morse" "$PKG/usr/lib/systemd/system" "$PKG/usr/src" \
	"$PKG/etc/NetworkManager/conf.d" "$PKG/usr/share/doc/$NAME"

install -m755 "$SRC/hostap/hostapd/hostapd_s1g" "$SRC/hostap/hostapd/hostapd_cli_s1g" \
	"$SRC/hostap/wpa_supplicant/wpa_supplicant_s1g" "$SRC/hostap/wpa_supplicant/wpa_cli_s1g" \
	"$SRC/morse_cli/morse_cli" "$PKG/usr/sbin/"
strip --strip-unneeded "$PKG"/usr/sbin/*
install -m755 "$ROOT/scripts/halow-setup" "$ROOT/scripts/halow-check" "$PKG/usr/sbin/"
install -m755 "$ROOT/scripts/halow-run" "$PKG/usr/libexec/$NAME/"
install -m644 "$ROOT"/systemd/*.service "$PKG/usr/lib/systemd/system/"
install -m644 "$ROOT/versions.env" "$PKG/usr/share/$NAME/"
printf '[keyfile]\nunmanaged-devices=driver:morse_spi;driver:morse_sdio;driver:morse_usb\n' > "$PKG/etc/NetworkManager/conf.d/99-morse-halow.conf"
# The keyfile setting is lost when a later conf.d file sets unmanaged-devices too (FriendlyElec's
# 99-unmanaged-wlan1.conf); the udev property holds whatever the other files say.
install -d "$PKG/usr/lib/udev/rules.d"
printf '%s\n' '# HaLow interfaces are set up by halow-setup (hostapd_s1g / wpa_supplicant_s1g), not NetworkManager.' \
	'SUBSYSTEM=="net", ACTION=="add|change", DRIVERS=="morse_spi|morse_sdio|morse_usb", ENV{NM_UNMANAGED}="1"' \
	> "$PKG/usr/lib/udev/rules.d/80-morse-halow.rules"

# driver source for DKMS
DSRC=$PKG/usr/src/morse-$DRIVER_VERSION
cp -r "$SRC/morse_driver" "$DSRC"
cp -r "$ROOT/dtoverlay" "$DSRC/dtoverlay"
sed "s/@DRIVER_VERSION@/$DRIVER_VERSION/" "$ROOT/debian/dkms.conf" > "$DSRC/dkms.conf"

# device tree overlay
dtc -@ -q -I dts -O dtb -o "$PKG/usr/share/$NAME/morse-mm6108-spi.dtbo" "$ROOT/overlay/morse-mm6108-spi.dts"
# other boards: one overlay per base device tree, named after it (fdtfile= in orangepiEnv/armbianEnv.txt)
install -d "$PKG/usr/share/$NAME/boards"
for d in "$ROOT"/overlay/boards/*.dts; do
	dtc -@ -q -I dts -O dtb -o "$PKG/usr/share/$NAME/boards/$(basename "${d%.dts}").dtbo" "$d"
done

# firmware and BCFs, unmodified, with their licenses (Morse Micro binary distribution license)
FWS=$SRC/morse-firmware
install -m644 "$FWS"/firmware/*.bin "$PKG/usr/lib/firmware/morse/"
install -m644 "$FWS"/bcf/*/*.bin "$PKG/usr/lib/firmware/morse/"
install -m644 "$FWS/firmware/LICENSE" "$PKG/usr/share/doc/$NAME/LICENSE.firmware"
for l in "$FWS"/bcf/*/LICENSE*; do
	install -m644 "$l" "$PKG/usr/share/doc/$NAME/LICENSE.bcf-$(basename "$(dirname "$l")")"
done
install -m644 "$SRC/hostap/COPYING" "$PKG/usr/share/doc/$NAME/LICENSE.hostap"
install -m644 "$ROOT/LICENSE" "$PKG/usr/share/doc/$NAME/LICENSE"
install -m644 "$ROOT/README.md" "$PKG/usr/share/doc/$NAME/"

# maintainer scripts and control
for s in postinst prerm postrm; do
	sed "s/@DRIVER_VERSION@/$DRIVER_VERSION/" "$ROOT/debian/$s" > "$PKG/DEBIAN/$s"
	chmod 755 "$PKG/DEBIAN/$s"
done
install -m644 "$ROOT/debian/conffiles" "$ROOT/debian/templates" "$PKG/DEBIAN/"
install -m755 "$ROOT/debian/config" "$PKG/DEBIAN/"
mkdir -p "$WORK/debian"; printf 'Source: %s\nPackage: %s\nArchitecture: any\n' $NAME $NAME > "$WORK/debian/control"
SHLIBS=$(cd "$WORK" && dpkg-shlibdeps -O "$PKG"/usr/sbin/*_s1g "$PKG/usr/sbin/morse_cli" 2>/dev/null | sed -n 's/^shlibs:Depends=//p')
sed -e "s/@VERSION@/$VERSION/" -e "s/@ARCH@/$ARCH/" -e "s/@SHLIBS@/$SHLIBS/" \
	"$ROOT/debian/control.in" > "$PKG/DEBIAN/control"
echo "Installed-Size: $(du -sk --exclude=DEBIAN "$PKG" | cut -f1)" >> "$PKG/DEBIAN/control"

DEB=$OUT/${NAME}_${VERSION}_${ARCH}.deb
dpkg-deb --root-owner-group -Zxz --build "$PKG" "$DEB"
echo "== built $DEB"
