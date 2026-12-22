# Ubuntu: freeze logging

`freeze-logger-setup.sh` writes the GPU, CPU, fan, charging and PCIe error state to disk once per second. If the GPU stops answering, it saves a detailed dump.

**Before you install it:**

- It reboots the laptop on purpose after a serious hang (`panic=10`). Unsaved work can be lost.
- It enables all SysRq keys.
- It writes to disk all the time. Remove it when you are done.

```bash
sudo bash freeze-logger-setup.sh
```

Report after a freeze:

```bash
sudo bash freeze-logger-setup.sh --report
```

Remove:

```bash
sudo bash freeze-logger-setup.sh --remove
```

The report can contain your user name and program names. Read it before sharing.
