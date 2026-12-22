#!/bin/bash
# Launches the app in the Simulator exactly as on a parent's phone (no demo mode): first with a fresh install,
# then again from the saved family. Fails if the app is not still running a while after each launch.
# Usage: launch_check.sh <path to .app> <output folder>
set -u
APP=$1; OUT=$2; mkdir -p "$OUT"
BID=$(/usr/libexec/PlistBuddy -c "Print CFBundleIdentifier" "$APP/Info.plist")
FAILED=0
xcrun simctl list runtimes | tee "$OUT/runtimes.txt"
# The oldest and the newest iOS on this machine: parents are rarely on the newest.
UDIDS=$(xcrun simctl list devices available -j | python3 -c "
import json,sys
d=json.load(sys.stdin)['devices']
r=sorted((k for k,v in d.items() if '.iOS-' in k and any(x['name'].startswith('iPhone') for x in v)), key=lambda k:[int(n) for n in k.split('iOS-')[1].split('-')])
pick=[r[0]]+([r[-1]] if len(r)>1 else [])
for k in pick:
    x=[x for x in d[k] if x['name'].startswith('iPhone')][0]
    print(k.split('iOS-')[1]+':'+x['udid'])")
for pair in $UDIDS; do
  IOS=${pair%%:*}; UDID=${pair#*:}
  echo "=== iOS $IOS"
  xcrun simctl boot "$UDID"; xcrun simctl bootstatus "$UDID" -b >/dev/null
  xcrun simctl uninstall "$UDID" "$BID" 2>/dev/null
  xcrun simctl install "$UDID" "$APP"
  n=0
  for how in seed run run; do
    n=$((n+1))
    PID=$(xcrun simctl launch --stdout="$OUT/$IOS-$n-$how.log" --stderr="$OUT/$IOS-$n-$how.err" "$UDID" "$BID" -BMReal $how | awk '{print $2}')
    ALIVE=yes
    for i in $(seq 1 25); do
      sleep 1
      [ "$i" = 4 ] && xcrun simctl io "$UDID" screenshot "$OUT/$IOS-$n-$how-4s.png" >/dev/null 2>&1
      if ! kill -0 "$PID" 2>/dev/null; then ALIVE="no, gone after ${i}s"; break; fi
    done
    xcrun simctl io "$UDID" screenshot "$OUT/$IOS-$n-$how.png" >/dev/null 2>&1
    echo "iOS $IOS launch $n ($how): alive: $ALIVE" | tee -a "$OUT/result.txt"
    [ "$ALIVE" = yes ] || FAILED=1
    xcrun simctl terminate "$UDID" "$BID" 2>/dev/null; sleep 2
  done
  # The family's additions as real notifications: who, what, the photo, the number on the icon.
  D=$(xcrun simctl get_app_container "$UDID" "$BID" data)
  for how in keep all; do
    rm -f "$D/Documents/notices.txt"
    xcrun simctl launch "$UDID" "$BID" -BMDemo today -BMDemoScreen notices -BMFilm $how -AppleLanguages "(ar)" >/dev/null
    for i in $(seq 1 30); do [ -f "$D/Documents/notices.txt" ] && break; sleep 2; done
    cat "$D/Documents/notices.txt" | tee "$OUT/$IOS-notices-$how.txt"
    xcrun simctl terminate "$UDID" "$BID" 2>/dev/null; sleep 4
    xcrun simctl io "$UDID" screenshot "$OUT/$IOS-home-$how.png" >/dev/null 2>&1
  done
  xcrun simctl shutdown "$UDID"
done
sleep 5
find ~/Library/Logs/DiagnosticReports -name "BabyMeter*" -exec cp {} "$OUT/" \; 2>/dev/null
for f in "$OUT"/*.ips; do
  [ -f "$f" ] || continue
  python3 - "$f" <<'PY'
import json,sys
t=open(sys.argv[1]).read().split('\n',1); d=json.loads(t[1])
print('CRASH', sys.argv[1].split('/')[-1], d.get('exception'), d.get('termination'), d.get('asi'))
if d.get('lastExceptionBacktrace'):
    print('exception thrown at:')
    for f in d['lastExceptionBacktrace'][:25]: print('   ', d['usedImages'][f['imageIndex']].get('name'), f.get('symbol'), f.get('sourceFile'), f.get('sourceLine'))
th=d['threads'][d.get('faultingThread',0)]
print('thread', th.get('queue') or th.get('name'))
for f in th['frames'][:45]: print('   ', d['usedImages'][f['imageIndex']].get('name'), f.get('symbol'), f.get('sourceFile'), f.get('sourceLine'))
PY
done | tee -a "$OUT/result.txt"
exit $FAILED
