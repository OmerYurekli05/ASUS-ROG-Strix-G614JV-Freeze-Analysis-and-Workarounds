#!/usr/bin/env bash
# limit-cstates.sh - Turns off the deep CPU idle states (C2/C3) and keeps C1
#   - adds intel_idle.max_cstate=1 to GRUB (permanent)
#   - applies the same limit right now (no reboot needed)
# Cost: the CPU runs a bit hotter at idle and the battery drains faster.
# Install:  sudo bash limit-cstates.sh
# Undo:     sudo bash limit-cstates.sh --undo
# Status:   bash limit-cstates.sh --status

GRUB=/etc/default/grub

status() {
    echo "cmdline : $(grep -o 'intel_idle.max_cstate=[0-9]*' /proc/cmdline || echo 'not set')"
    echo "GRUB    : $(grep -o 'intel_idle.max_cstate=[0-9]*' $GRUB || echo 'not set')"
    for s in /sys/devices/system/cpu/cpu0/cpuidle/state*; do
        echo "  $(cat $s/name)  disabled=$(cat $s/disable)"
    done
}

if [ "$1" = "--status" ]; then status; exit 0; fi
[ "$EUID" -eq 0 ] || { echo "ERROR: run with sudo:  sudo bash $0 $*"; exit 1; }

if [ "$1" = "--undo" ]; then
    sed -i -E 's/ ?intel_idle\.max_cstate=[0-9]+//' "$GRUB"
    for f in /sys/devices/system/cpu/cpu*/cpuidle/state*/disable; do echo 0 > "$f"; done
    update-grub >/dev/null 2>&1 || { echo "ERROR: update-grub failed"; exit 1; }
    echo "Undone. Reboot to get the deep idle states back."; status
    exit 0
fi

cp -n "$GRUB" "$GRUB.bak-cstate"
if ! grep -q 'intel_idle.max_cstate=' "$GRUB"; then
    sed -i -E 's/^(GRUB_CMDLINE_LINUX_DEFAULT="[^"]*)"/\1 intel_idle.max_cstate=1"/' "$GRUB"
fi
update-grub >/dev/null 2>&1 || { echo "ERROR: update-grub failed"; exit 1; }

# Apply now: disable everything deeper than C1 (state0=POLL, state1=C1 stay on)
for s in /sys/devices/system/cpu/cpu*/cpuidle/state*; do
    [ "${s##*state}" -ge 2 ] && echo 1 > "$s/disable"
done

grep '^GRUB_CMDLINE_LINUX_DEFAULT' "$GRUB"
echo; status
echo
echo "Done. The deep C-states are off now and stay off after a reboot."
