// SPDX-License-Identifier: GPL-2.0
/*
 * Applies the HaLow SPI device tree overlay (/lib/firmware/morse-mm6108-spi.dtbo) when loaded,
 * for boards whose boot loader cannot load overlays (FriendlyElec's Rockchip images keep the
 * device tree in a "resource" partition). morse-halow-rpi loads it at boot from
 * /etc/modules-load.d/morse-halow-rpi.conf on those boards only.
 */
#include <linux/module.h>
#include <linux/version.h>
#include <linux/firmware.h>
#include <linux/of.h>

static char *overlay = "morse-mm6108-spi.dtbo";
module_param(overlay, charp, 0444);
MODULE_PARM_DESC(overlay, "Overlay file, looked up like firmware (/lib/firmware)");

#if IS_ENABLED(CONFIG_OF_OVERLAY)
static int ovcs_id;

static int __init morse_dtoverlay_init(void)
{
	const struct firmware *fw;
	int ret = request_firmware_direct(&fw, overlay, NULL);

	if (ret) {
		pr_err("morse_dtoverlay: %s not found (%d)\n", overlay, ret);
		return ret;
	}
#if LINUX_VERSION_CODE >= KERNEL_VERSION(6, 6, 0)
	ret = of_overlay_fdt_apply(fw->data, fw->size, &ovcs_id, NULL);
#else
	ret = of_overlay_fdt_apply(fw->data, fw->size, &ovcs_id);
#endif
	release_firmware(fw);
	if (ret) {
		pr_err("morse_dtoverlay: applying %s failed (%d)\n", overlay, ret);
		return ret;
	}
	pr_info("morse_dtoverlay: %s applied\n", overlay);
	return 0;
}

static void __exit morse_dtoverlay_exit(void)
{
	of_overlay_remove(&ovcs_id);
}
#else
static int __init morse_dtoverlay_init(void)
{
	pr_err("morse_dtoverlay: kernel built without CONFIG_OF_OVERLAY\n");
	return -ENODEV;
}

static void __exit morse_dtoverlay_exit(void)
{
}
#endif

module_init(morse_dtoverlay_init);
module_exit(morse_dtoverlay_exit);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("Apply the Morse Micro HaLow SPI device tree overlay at runtime");
