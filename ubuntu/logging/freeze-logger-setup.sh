#!/usr/bin/env bash
# freeze-logger-setup.sh - Logging setup for diagnosing hard freezes
#   1) freeze-logger service : one line per second (GPU, CPU, power, fans), synced to disk
#   2) journald              : logs reach the disk every second
#   3) kernel lockups        : soft/hard lockup or hung task -> panic -> record in pstore -> reboot after 10 s
#   4) SysRq                 : all Magic SysRq keys enabled (Alt+PrtSc+<letter>)
#   5) gpu-hang-detector     : dumps the system state when nvidia-smi stops answering
# Install:              sudo bash freeze-logger-setup.sh
# Remove:               sudo bash freeze-logger-setup.sh --remove
# Report after a freeze: sudo bash freeze-logger-setup.sh --report

[ "$EUID" -eq 0 ] || { echo "ERROR: run with sudo:  sudo bash $0 $*"; exit 1; }

BIN=/usr/local/bin/freeze-logger.sh
SVC=/etc/systemd/system/freeze-logger.service
JRN=/etc/systemd/journald.conf.d/90-freeze-fast-sync.conf
SYS=/etc/sysctl.d/90-freeze-diagnosis.conf
LOGDIR=/var/log/freeze
DBIN=/usr/local/bin/gpu-hang-detector.sh
DSVC=/etc/systemd/system/gpu-hang-detector.service

if [ "$1" = "--remove" ]; then
    systemctl disable --now freeze-logger gpu-hang-detector 2>/dev/null
    rm -f "$BIN" "$SVC" "$JRN" "$SYS" "$DBIN" "$DSVC"
    systemctl daemon-reload
    systemctl restart systemd-journald
    sysctl -q kernel.softlockup_panic=0 kernel.hardlockup_panic=0 kernel.hung_task_panic=0 kernel.panic=0 kernel.sysrq=176
    echo "Removed. The collected logs are still in $LOGDIR"
    exit 0
fi

if [ "$1" = "--report" ]; then
    OUT=$PWD/freeze-report-$(date +%F_%H-%M).txt
    {
        echo "=== last -x"; last -x | head -12
        echo; echo "=== RTC / clock"; timedatectl
        echo; echo "=== pstore (kernel panic records)"; ls -la /var/lib/systemd/pstore/ /sys/fs/pstore/ 2>&1
        for f in $(find /var/lib/systemd/pstore -type f 2>/dev/null | tail -3); do echo "--- $f"; tail -n 60 "$f"; done
        echo; echo "=== GPU hang detector dumps (last 2)"
        for f in $(ls -t $LOGDIR/gpu-hang_*.txt 2>/dev/null | head -2); do echo "######## $f"; head -c 60000 "$f"; done
        echo; echo "=== freeze-logger: last 40 lines of the previous session"
        prev=$(ls -t $LOGDIR/status_*.log 2>/dev/null | sed -n 2p); echo "file: $prev"; tail -n 40 "$prev" 2>/dev/null
        echo; echo "=== journal, previous boot: last 60 lines"; journalctl -b -1 --no-pager -o short-precise 2>&1 | tail -n 60
        echo; echo "=== journal, previous boot: kernel warnings and errors"; journalctl -b -1 -k -p warning --no-pager -o short-precise 2>&1 | tail -n 40
    } > "$OUT" 2>&1
    [ -n "$SUDO_USER" ] && chown "$SUDO_USER": "$OUT"
    echo "Report: $OUT"
    exit 0
fi

mkdir -p "$LOGDIR"

# ---------- 1) freeze-logger ----------
cat > "$BIN" <<'EOF'
#!/usr/bin/env bash
# One status line per second; every line is synced to disk.
LOGDIR=/var/log/freeze
mkdir -p "$LOGDIR"
find "$LOGDIR" -name 'status_*.log' -mtime +14 -delete
LOG="$LOGDIR/status_$(date +%F_%H-%M-%S).log"

hw() { for d in /sys/class/hwmon/hwmon*; do [ "$(cat $d/name 2>/dev/null)" = "$1" ] && { echo $d; return; }; done; }
CORE=$(hw coretemp); ASUS=$(hw asus)

log() { echo "$*" >> "$LOG"; sync "$LOG"; }

log "=== freeze-logger started  kernel=$(uname -r)  driver=$(cat /sys/module/nvidia/version 2>/dev/null)"
log "RTC=$(cat /sys/class/rtc/rtc0/date 2>/dev/null) $(cat /sys/class/rtc/rtc0/time 2>/dev/null) UTC  system=$(date -u '+%F %T') UTC  (they differ by the UTC offset when the RTC keeps local time; any other large difference means the RTC was reset)"
log "cmdline: $(cat /proc/cmdline)"
log "columns: time | GPU pstate,core,mem,gen,width,W,C,util,throttle,VRAM MiB | free RAM MB | CPU package C, max MHz, load | fans | AC, battery W, battery % | aer"

aer_count() {
    local t=0 f
    for f in /sys/bus/pci/devices/0000:0{0:01.0,1:00.0}/aer_dev_{correctable,nonfatal,fatal}; do
        [ -r "$f" ] && t=$((t + $(awk '/TOTAL/{print $2}' "$f" 2>/dev/null || echo 0)))
    done
    echo $t
}

nvidia-smi --query-gpu=pstate,clocks.gr,clocks.mem,pcie.link.gen.current,pcie.link.width.current,power.draw,temperature.gpu,utilization.gpu,clocks_throttle_reasons.active,memory.used \
    --format=csv,noheader,nounits -lms 1000 2>&1 |
while IFS= read -r gpu; do
    ct=$(( $(cat $CORE/temp1_input 2>/dev/null || echo 0) / 1000 ))
    mhz=$(awk -F: '/MHz/{if($2>m)m=$2}END{printf "%d",m}' /proc/cpuinfo)
    load=$(cut -d' ' -f1 /proc/loadavg)
    fan="$(cat $ASUS/fan1_input 2>/dev/null)/$(cat $ASUS/fan2_input 2>/dev/null)"
    ac=$(cat /sys/class/power_supply/ADP0/online 2>/dev/null)
    pw=$(awk '{printf "%.1f",$1/1e6}' /sys/class/power_supply/BAT0/power_now 2>/dev/null)
    cap=$(cat /sys/class/power_supply/BAT0/capacity 2>/dev/null)
    ram=$(awk '/MemAvailable/{printf "%d",$2/1024}' /proc/meminfo)
    log "$(date +%T.%3N) | GPU $gpu | RAM ${ram} | CPU ${ct}C ${mhz}MHz load$load | fan $fan | AC$ac bat${pw}W ${cap}% | aer$(aer_count)"
done
EOF
chmod +x "$BIN"

cat > "$SVC" <<'EOF'
[Unit]
Description=Freeze diagnosis: one status line per second
After=nvidia-persistenced.service

[Service]
ExecStart=/usr/local/bin/freeze-logger.sh
Restart=always
RestartSec=3
Nice=-5

[Install]
WantedBy=multi-user.target
EOF

# ---------- 2) journald ----------
mkdir -p /etc/systemd/journald.conf.d
cat > "$JRN" <<'EOF'
[Journal]
Storage=persistent
SyncIntervalSec=1s
EOF

# ---------- 3+4) kernel ----------
cat > "$SYS" <<'EOF'
# Freeze diagnosis
kernel.sysrq = 1
kernel.nmi_watchdog = 1
kernel.softlockup_panic = 1
kernel.hardlockup_panic = 1
kernel.panic = 10
# Panic when a task hangs for more than 120 s, so its call stack reaches pstore
kernel.hung_task_panic = 1
kernel.softlockup_all_cpu_backtrace = 1
kernel.hardlockup_all_cpu_backtrace = 1
EOF

# Set the RTC now, so a reset during the next freeze is visible in the log
hwclock --systohc && echo "RTC set: $(cat /sys/class/rtc/rtc0/date) $(cat /sys/class/rtc/rtc0/time)"

systemctl daemon-reload
systemctl restart systemd-journald
sysctl -q -p "$SYS"
systemctl enable --now systemd-pstore.service >/dev/null 2>&1
systemctl enable freeze-logger && systemctl restart freeze-logger

# ---------- 5) GPU hang detector ----------
# Asks nvidia-smi for an answer every 5 s. After 8 s of silence it dumps the state to disk:
# stuck tasks and where they wait in the kernel, GPU PCIe config, AER, memory, kernel log, SysRq-W.
# The commands run in the background without waiting, so a hung GPU cannot block the detector.
cat > "$DBIN" <<'EOF'
#!/usr/bin/env bash
LOGDIR=${LOGDIR:-/var/log/freeze}
TIMEOUT=${TIMEOUT:-8}    # seconds without an answer before it counts as hung
INTERVAL=${INTERVAL:-5}
TEST_COMMAND=${TEST_COMMAND:-"nvidia-smi -L"}
mkdir -p "$LOGDIR"
count=0

dump() {
    local F="$LOGDIR/gpu-hang_$(date +%F_%H-%M-%S).txt"
    local T=$(mktemp -d)
    b() { local name=$1; shift; ( "$@" > "$T/$name" 2>&1 ) & }   # in the background, without waiting
    b lspci    lspci -vvv -s 01:00.0
    b lspci_rp lspci -vvv -s 00:01.0
    b nvproc   sh -c 'cat /proc/driver/nvidia/gpus/*/information; cat /proc/driver/nvidia/version'
    {
        echo "=== GPU HANG: $TEST_COMMAND did not answer within ${TIMEOUT} s"
        date '+%F %T.%N'
        echo; echo "=== uptime / pressure"; uptime
        for p in cpu memory io; do echo "$p: $(cat /proc/pressure/$p 2>/dev/null | tr '\n' ' ')"; done
        echo; echo "=== memory"; grep -E 'MemTotal|MemAvailable|Dirty|Writeback:' /proc/meminfo
        echo; echo "=== tasks stuck in D state and where they wait in the kernel"
        for d in /proc/[0-9]*; do
            st=$(awk '{print $3}' $d/stat 2>/dev/null)
            [ "$st" = "D" ] || continue
            echo "--- PID ${d#/proc/} $(cat $d/comm 2>/dev/null)  wchan=$(cat $d/wchan 2>/dev/null)"
            tr '\0' ' ' < $d/cmdline 2>/dev/null | cut -c1-200; echo
            cat $d/stack 2>/dev/null
        done
        echo; echo "=== programs using nvidia"
        for d in /proc/[0-9]*; do ls -l $d/fd 2>/dev/null | grep -q /dev/nvidia && echo "${d#/proc/} $(cat $d/comm 2>/dev/null)"; done | sort -u | head -40
        echo; echo "=== AER counters"
        grep -H TOTAL /sys/bus/pci/devices/0000:0{0:01.0,1:00.0}/aer_dev_* 2>/dev/null
        echo; echo "=== GPU power state"
        for k in power_state power/runtime_status current_link_speed; do echo "$k: $(cat /sys/bus/pci/devices/0000:01:00.0/$k 2>/dev/null)"; done
        echo; echo "=== kernel log (last 80)"; dmesg -T | tail -n 80
    } > "$F" 2>&1
    sync "$F"
    echo w > /proc/sysrq-trigger      # also write the stuck tasks to the kernel log
    sleep 4
    {
        for name in lspci lspci_rp nvproc; do echo; echo "=== $name (what arrived within 4 s)"; cat "$T/$name"; done
        echo; echo "=== kernel log after SysRq-W (last 150)"; dmesg -T | tail -n 150
    } >> "$F" 2>&1
    sync "$F"
    logger -t gpu-hang "GPU hang captured: $F"
}

while true; do
    $TEST_COMMAND >/dev/null 2>&1 &
    p=$!
    for ((i = 0; i < TIMEOUT * 2; i++)); do kill -0 $p 2>/dev/null || break; sleep 0.5; done
    if kill -0 $p 2>/dev/null; then
        count=$((count + 1))
        # dump on the first hit, then at most once every 10 min
        if [ $count -eq 1 ] || [ $(( $(date +%s) - ${last:-0} )) -ge 600 ]; then
            last=$(date +%s); dump
        fi
    else
        wait $p 2>/dev/null
        count=0
    fi
    sleep "$INTERVAL"
done
EOF
chmod +x "$DBIN"

cat > "$DSVC" <<'EOF'
[Unit]
Description=GPU hang detector (dumps the state when nvidia-smi stops answering)
After=nvidia-persistenced.service

[Service]
ExecStart=/usr/local/bin/gpu-hang-detector.sh
Restart=always
RestartSec=5
Nice=-10

[Install]
WantedBy=multi-user.target
EOF
systemctl daemon-reload
systemctl enable gpu-hang-detector && systemctl restart gpu-hang-detector
echo "gpu-hang-detector: $(systemctl is-active gpu-hang-detector)"
sleep 3
echo
echo "== Check"
systemctl is-active freeze-logger
newest=$(ls -t $LOGDIR/status_*.log 2>/dev/null | head -1)
if [ -n "$newest" ]; then tail -n 2 "$newest"; else echo "WARNING: no log file yet, check: systemctl status freeze-logger"; fi
sysctl kernel.sysrq kernel.softlockup_panic kernel.hardlockup_panic kernel.panic
echo
echo "Installed. No reboot needed."
echo "After a freeze: power off with the button, boot, then run:  sudo bash $0 --report"
