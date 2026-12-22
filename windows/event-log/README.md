# Boots and unclean shutdowns from the Windows event log

Lists the sessions from a copy of `System.evtx`, even when Windows does not start. It needs only Python 3 and does not change the file.

File location: `C:\Windows\System32\winevt\Logs\System.evtx`

```bash
python3 sessions.py System.evtx Application.evtx
```

- `FREEZE/SUDDEN`: the next boot has a Kernel-Power 41 record. It does not tell a freeze from a forced power-off.
- Times are shown in the local time zone of the computer that runs the script.
- The parser is small and cannot read every record. Do not share `.evtx` files; they contain personal data.
