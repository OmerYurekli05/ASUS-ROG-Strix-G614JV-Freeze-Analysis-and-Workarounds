// SPDX-License-Identifier: GPL-2.0
/* Reads the EC log of the ASUS G614JV (BIOS 334). READ ONLY, it never writes to the EC.
 * EC RAM 0x8600/0x8B00/0x8D00 -> 0xFE700600/B00/D00 (256 bytes each).
 * Reads once on load, prints to dmesg and does not stay loaded. */
#include <linux/module.h>
#include <linux/io.h>
#include <linux/dmi.h>

static int __init ecl_read(phys_addr_t adr, const char *name, bool check_sig)
{
	static const char expected[] = "%asus ec logger%";
	u8 b[256];
	void __iomem *p = ioremap(adr, sizeof(b));
	int i;

	if (!p)
		return -ENOMEM;
	for (i = 0; i < sizeof(b); i++)
		b[i] = readb(p + i);
	iounmap(p);
	if (check_sig && memcmp(b, expected, 16))
		pr_info("ec_log_reader: NO SIGNATURE\n");
	for (i = 0; i < sizeof(b); i += 16)
		pr_info("ec_log_reader: %s %02x %*ph\n", name, i, 16, b + i);
	return 0;
}

static int __init ecl_init(void)
{
	const char *bios = dmi_get_system_info(DMI_BIOS_VERSION);

	if (!bios || strcmp(bios, "G614JV.334")) {
		pr_info("ec_log_reader: different BIOS (%s), nothing read\n", bios ? bios : "?");
		return -ENODEV;
	}
	/* windows from ASUS's own table first, the log window last */
	ecl_read(0xFE700600, "86", false);
	ecl_read(0xFE700B00, "8B", false);
	ecl_read(0xFE700D00, "8D", true);
	pr_info("ec_log_reader: done\n");
	return -EAGAIN;	/* on purpose: do not stay loaded */
}
module_init(ecl_init);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("Read-only ASUS EC log reader");
