# Ubuntu: PCIe and NVIDIA power saving

**Result: not enough on its own.** The laptop froze four times on 2026-11-22 with these settings enabled.

The script does three things:

- It adds `pcie_aspm=off` to GRUB.
- It turns off dynamic power management in the NVIDIA driver. A file shipped with Ubuntu overrode this setting, so the script writes `/etc/modprobe.d/nvidia-runtimepm.conf`.
- It stops the GPU and its root port from going to sleep.

**Limit:** the kernel on this laptop prints "using BIOS configuration", so `pcie_aspm=off` does not change the PCIe settings made by the BIOS.

```bash
sudo bash disable-pcie-power-saving.sh
```

Undo:

```bash
sudo bash disable-pcie-power-saving.sh --undo
```

Reboot after either one. The root port address (`00:01.0`) is for this laptop; check yours with `lspci`.
