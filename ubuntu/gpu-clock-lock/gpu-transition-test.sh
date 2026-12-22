#!/usr/bin/env bash
# gpu-transition-test.sh - Forces GPU power-state jumps:
#   P8 (210 MHz, VRAM 405, PCIe gen1)  ->  P0 (2370 MHz, VRAM 8001, PCIe gen4)  ->  released
# Also reads the PCIe error registers (AER). This can freeze the laptop: save your work first.
# Usage:  sudo bash gpu-transition-test.sh [rounds=30] [high_s=3] [low_s=8]
# Ctrl+C stops it and releases the clocks.

ROUNDS=${1:-30}
HIGH=${2:-3}
LOW=${3:-8}

[ "$EUID" -eq 0 ] || { echo "ERROR: run with sudo:  sudo bash $0"; exit 1; }
command -v nvidia-smi >/dev/null || { echo "ERROR: nvidia-smi not found"; exit 1; }

LOGDIR=/var/log/gpu-test
mkdir -p "$LOGDIR"
LOG="$LOGDIR/transition_$(date +%F_%H-%M).log"

# Every line goes straight to disk, so a freeze does not lose it
L() { echo "$(date +%T.%3N) $*" | tee -a "$LOG"; sync "$LOG"; }

state() {
    nvidia-smi --query-gpu=pstate,clocks.gr,clocks.mem,pcie.link.gen.current,power.draw \
        --format=csv,noheader,nounits | awk -F', ' '{printf "%s core%s vram%s gen%s %sW", $1, $2, $3, $4, $5}'
}

# A '+' in the CESta/UESta lines means a PCIe error was recorded
aer() {
    for d in 00:01.0 01:00.0; do
        echo "  $d $(lspci -vvv -s $d | grep -E 'CESta|UESta' | tr -s '\t ' ' ')"
    done
}

release() {
    nvidia-smi --reset-gpu-clocks >/dev/null
    nvidia-smi --reset-memory-clocks >/dev/null
}

finish() {
    release
    L "clocks released"
    L "AER (end):"; aer | tee -a "$LOG"
    if systemctl is-enabled --quiet gpu-clock-lock 2>/dev/null; then
        systemctl restart gpu-clock-lock && L "gpu-clock-lock service applied again"
    fi
    sync
}
trap finish EXIT
trap 'exit 130' INT TERM

if ! nvidia-smi --lock-memory-clocks=8001,8001 >/dev/null 2>&1; then
    echo "ERROR: this driver does not support locking the memory clock"; exit 1
fi
release
sleep "$LOW"

L "=== GPU TRANSITION TEST STARTED: $ROUNDS rounds, high=$HIGH s, low=$LOW s ==="
L "kernel: $(uname -r)  driver: $(nvidia-smi --query-gpu=driver_version --format=csv,noheader)"
L "AER (start):"; aer | tee -a "$LOG"
L "start: $(state)"

for ((i = 1; i <= ROUNDS; i++)); do
    L "[$i/$ROUNDS] >>> FORCE P0 (before: $(state))"
    nvidia-smi --lock-memory-clocks=8001,8001 >/dev/null
    nvidia-smi --lock-gpu-clocks=2370,2370 >/dev/null
    sleep "$HIGH"
    L "[$i/$ROUNDS]     full speed: $(state)"
    release
    L "[$i/$ROUNDS] <<< released"
    sleep "$LOW"
    L "[$i/$ROUNDS]     idle: $(state)"
    if (( i % 5 == 0 )); then aer | tee -a "$LOG"; fi
done

L "=== TEST FINISHED, NO FREEZE ==="
echo "Log: $LOG"
