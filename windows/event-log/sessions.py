"""Lists Windows sessions: python3 sessions.py System.evtx [Application.evtx]
Times are shown in the local time zone of this computer."""
import struct, sys
from datetime import datetime
from evtx import read

fmt = lambda t: t.astimezone().strftime('%Y-%m-%d %H:%M:%S')
length = lambda d: f'{int(d.total_seconds() // 3600)}h {int(d.total_seconds() % 3600 // 60):02}m'
is_from = lambda e, no, name: e[2] in no and name in e[3]

events = sorted(read(sys.argv[1]), key=lambda x: x[0])
app = sorted(e[1] for e in read(sys.argv[2])) if len(sys.argv) > 2 else []
boots = [i for i, e in enumerate(events) if e[2] == 12 and e[3].endswith('Kernel-General')]

for k, i in enumerate(boots):
    j = boots[k + 1] if k + 1 < len(boots) else len(events)
    session, start = events[i:j], events[i][4][-1]
    after = events[j:boots[k + 2] if k + 2 < len(boots) else len(events)]
    next_boot = events[j][1] if j < len(events) else None
    stops = [e for e in session if e[2] == 13 and e[3].endswith('Kernel-General')]
    power41 = [e for e in after if is_from(e, (41,), 'Kernel-Power')]
    sleeps = [e for e in session if is_from(e, (42, 506), 'Kernel-Power')]
    if stops and not power41:
        end = stops[-1][1]
    else:
        end = max([e[1] for e in session] + [a for a in app if a >= start and (next_boot is None or a < next_boot)])
    # Event 6008 stores the last known running time as a local SYSTEMTIME
    raw = next((e[4][2] for e in after if e[2] == 6008 and len(e[4]) > 2 and isinstance(e[4][2], bytes) and len(e[4][2]) >= 16), None)
    if power41 and raw:
        y = struct.unpack('<8H', raw[:16])
        last = datetime(y[0], y[1], y[3], *y[4:7]).astimezone()
        if last < next_boot: end = max(end, last)
    kind = 'FREEZE/SUDDEN' if power41 else 'normal' if stops else '?'
    boot = next((e[4][0] for e in session if e[2] == 27 and 'Kernel-Boot' in e[3]), '?')
    line = [fmt(start), '->', fmt(end), length(end - start), kind, f'sleeps={len(sleeps)}', {0: 'cold', 1: 'fast'}.get(boot, str(boot))]
    if power41: line += ['next boot', fmt(next_boot), 'bugcheck', str([e[4][0] for e in power41])]
    print(*line)
