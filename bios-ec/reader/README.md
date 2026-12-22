# EC log reader

Reads the charge fault counters from the laptop. It does not write to the EC.

> **Use at your own risk.** This is a kernel module that reads physical memory addresses. It is only for the **G614JV with BIOS 334**. The module checks the BIOS version and stops if it differs; do not remove that check.

Requirements: `linux-headers`, `build-essential`, `gcc-12` (it builds the Ubuntu 22.04 HWE kernel) and, for Secure Boot, an enrolled MOK signing key (`/var/lib/shim-signed/mok`).

```bash
make -C /lib/modules/$(uname -r)/build M=$PWD modules
```

```bash
sudo bash read.sh
```

- Build it again after every kernel update.
- The raw output can contain battery information. Remove the lines starting with `86` before sharing.
- This folder is licensed under GPL-2.0 (`COPYING`) because it contains a kernel module.
