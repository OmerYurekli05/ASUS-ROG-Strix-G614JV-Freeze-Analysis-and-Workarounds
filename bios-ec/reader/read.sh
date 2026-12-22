#!/usr/bin/env bash
# Reads the ASUS embedded controller (EC) fault log. Read only, installs nothing.
# Usage: sudo bash read.sh
[ "$EUID" -eq 0 ] || { echo "ERROR: run with sudo: sudo bash $0"; exit 1; }
D=$(dirname "$(readlink -f "$0")"); K=$(uname -r); M=/var/lib/shim-signed/mok
if mokutil --test-key $M/MOK.der 2>/dev/null | grep -q "is not enrolled"; then
    echo "The signing key is not enrolled. Run this once:"
    echo "  sudo mokutil --import $M/MOK.der"
    echo "Set a one-time password, reboot and choose Enroll MOK on the blue screen."
    exit 1
fi
OWNER=$(stat -c %u:%g "$D")
[ "$(modinfo -F vermagic "$D/ec_log_reader.ko" | cut -d' ' -f1)" = "$K" ] || { echo "The module is missing or built for another kernel ($K). Build it again."; exit 1; }
T=$(mktemp -d) || exit 1; trap 'rm -rf "$T"' EXIT
cp "$D/ec_log_reader.ko" "$T/"
/usr/src/linux-headers-$K/scripts/sign-file sha256 $M/MOK.priv $M/MOK.der "$T/ec_log_reader.ko" || { echo "Signing failed"; exit 1; }
MARK="ec-read-start-$$-$(date +%s)"; echo "$MARK" > /dev/kmsg
ERR=$(insmod "$T/ec_log_reader.ko" 2>&1)
C="$D/ec-$(date +%Y-%m-%d_%H-%M-%S).txt"
dmesg | sed -n "/$MARK/,\$p" | grep "ec_log_reader: " > "$C"; chown "$OWNER" "$C"
if ! grep -q "ec_log_reader: done" "$C"; then echo "READ FAILED: $ERR"; dmesg | tail -5; exit 1; fi
if grep -q "NO SIGNATURE" "$C"; then echo "Read, but the log is not at the expected place (no signature). Saved: $C"
else echo "OK, log found. Saved: $C"; fi
byte() { grep -i "ec_log_reader: $1 $2 " "$C" | sed 's/.*ec_log_reader: //' | cut -d' ' -f$(($3 + 3)); }
for x in "86 40" "86 e0" "8b b0" "8d 20"; do grep -qi "ec_log_reader: $x " "$C" || { echo "Line not found: $x (no result shown)"; exit 1; }; done
echo "Charger connected (according to the EC): $(( (0x$(byte 86 40 0) >> 3) & 1 ))   Linux: $(cat /sys/class/power_supply/A*/online 2>/dev/null | head -1)"
echo "Charge state: 0x$(byte 86 e0 2)   Counter enabled: $(( 0x$(byte 8b b0 8) & 1 ))"
grep -q "NO SIGNATURE" "$C" || echo "Fault counter, cause 2: $((0x$(byte 8d 20 14)))   cause 3: $((0x$(byte 8d 20 15)))"
echo; ls "$D"/ec-*.txt | tail -2 | xargs -d "\n" python3 -I "$D/decode.py"
