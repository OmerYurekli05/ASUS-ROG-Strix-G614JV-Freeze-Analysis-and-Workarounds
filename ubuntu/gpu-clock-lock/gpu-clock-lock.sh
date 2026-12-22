#!/usr/bin/env bash
# gpu-clock-lock.sh - Applies the NVIDIA clock lock on every boot
# (the GPU never drops to P8, so the PCIe link stays at gen4)
# Install:  sudo bash gpu-clock-lock.sh
# Remove:   sudo bash gpu-clock-lock.sh --remove
# The clock values are for an RTX 4060 Laptop GPU. Change them for other cards.

[ "$EUID" -eq 0 ] || { echo "ERROR: run with sudo:  sudo bash $0"; exit 1; }

if [ "$1" = "--remove" ]; then
    systemctl disable --now gpu-clock-lock 2>/dev/null
    rm -f /etc/systemd/system/gpu-clock-lock.service /usr/local/bin/gpu-clock-lock.sh
    systemctl daemon-reload
    nvidia-smi --reset-gpu-clocks >/dev/null
    nvidia-smi --reset-memory-clocks >/dev/null
    echo "Clock lock removed, the GPU is back to its normal behaviour."
    exit 0
fi

cat > /usr/local/bin/gpu-clock-lock.sh <<'EOF'
#!/usr/bin/env bash
# Wait until the driver is ready (60 s at most)
for i in $(seq 1 60); do nvidia-smi -L >/dev/null 2>&1 && break; sleep 1; done
# Persistence mode: keep the settings even when nothing uses the GPU
nvidia-smi -pm 1
nvidia-smi --lock-gpu-clocks=1000,2370
nvidia-smi --lock-memory-clocks=8001,8001
echo "GPU lock: $(nvidia-smi --query-gpu=pstate,clocks.gr,clocks.mem,pcie.link.gen.current,power.draw --format=csv,noheader)"
EOF
chmod +x /usr/local/bin/gpu-clock-lock.sh

cat > /etc/systemd/system/gpu-clock-lock.service <<'EOF'
[Unit]
Description=NVIDIA clock lock (keeps the GPU out of P8)
After=multi-user.target

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/usr/local/bin/gpu-clock-lock.sh

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable --now gpu-clock-lock || { echo "ERROR: the service did not start"; exit 1; }
echo
systemctl status gpu-clock-lock --no-pager | tail -n 3
echo
echo "Installed: the clock lock is applied on every boot."
