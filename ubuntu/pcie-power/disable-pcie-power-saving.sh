#!/usr/bin/env bash
# disable-pcie-power-saving.sh - Turns off power saving for the NVIDIA GPU and its PCIe link
#   1) pcie_aspm=off (GRUB)             : the kernel does not manage PCIe link power saving
#   2) NVreg_DynamicPowerManagement=0   : the NVIDIA driver does not put the GPU into D3
#   3) udev power/control=on            : no runtime sleep for the GPU and its root port
# Install:  sudo bash disable-pcie-power-saving.sh          (then REBOOT)
# Undo:     sudo bash disable-pcie-power-saving.sh --undo   (then REBOOT)

[ "$EUID" -eq 0 ] || { echo "ERROR: run with sudo:  sudo bash $0"; exit 1; }

GRUB=/etc/default/grub
MODP=/etc/modprobe.d/nvidia-runtimepm.conf
UDEV=/etc/udev/rules.d/80-gpu-pcie-no-sleep.rules

if [ "$1" = "--undo" ]; then
    sed -i -E 's/ ?pcie_aspm=off//' "$GRUB"
    rm -f "$MODP" "$UDEV"
    update-grub && update-initramfs -u || { echo "ERROR: could not update the boot files"; exit 1; }
    echo "Undone. REBOOT now."
    exit 0
fi

# 1) GRUB
cp -n "$GRUB" "$GRUB.bak-pcie"
if ! grep -q 'pcie_aspm=off' "$GRUB"; then
    sed -i -E 's/^(GRUB_CMDLINE_LINUX_DEFAULT="[^"]*)"/\1 pcie_aspm=off"/' "$GRUB"
fi
grep '^GRUB_CMDLINE_LINUX_DEFAULT' "$GRUB"

# 2) NVIDIA driver. Ubuntu ships /lib/modprobe.d/nvidia-runtimepm.conf with 0x02.
# A file with the same name in /etc replaces it completely.
echo 'options nvidia NVreg_DynamicPowerManagement=0x00' > "$MODP"

# 3) udev: keep the NVIDIA GPU (10de) and its root port 00:01.0 awake
cat > "$UDEV" <<'EOF'
ACTION=="add|bind", SUBSYSTEM=="pci", ATTR{vendor}=="0x10de", ATTR{class}=="0x030000", ATTR{power/control}="on"
ACTION=="add|bind", SUBSYSTEM=="pci", KERNEL=="0000:00:01.0", ATTR{power/control}="on"
EOF
# Apply now as well
for d in 0000:01:00.0 0000:00:01.0; do
    [ -w /sys/bus/pci/devices/$d/power/control ] && echo on > /sys/bus/pci/devices/$d/power/control
done

update-grub && update-initramfs -u || { echo "ERROR: could not update the boot files"; exit 1; }
echo
echo "Done. REBOOT to make it active."
