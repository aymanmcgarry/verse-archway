#!/bin/bash
# Looks for the endless drawing on "Add the widget" (iOS 27.2). Never merged into main.
set -uo pipefail
mkdir -p out
xcodebuild build -project VerseArchway.xcodeproj -scheme VerseArchway -derivedDataPath /tmp/dd CODE_SIGN_IDENTITY=- CODE_SIGNING_REQUIRED=NO DEVELOPMENT_TEAM= \
  COMPILER_INDEX_STORE_ENABLE=NO ARCHS=arm64 -destination "generic/platform=iOS Simulator" > out/build.log 2>&1 || { grep error: out/build.log | sort -u | tee out/errors.txt; exit 1; }
APP=$(find /tmp/dd/Build/Products/Debug-iphonesimulator -maxdepth 1 -name VerseArchway.app)
sim=$(xcrun simctl create main "iPhone 17" "com.apple.CoreSimulator.SimRuntime.iOS-${IOS/27/27-2}"); [ "$IOS" = 26 ] && sim=$(xcrun simctl create main "iPhone 17" com.apple.CoreSimulator.SimRuntime.iOS-26-2)
xcrun simctl bootstatus "$sim" -b > /dev/null; xcrun simctl install "$sim" "$APP"
secs() { ps -o time= -p "$1" | awk -F: '{print $1*60+$2}'; }
try() { # name, then the arguments of the app
  local name=$1; shift
  xcrun simctl terminate "$sim" app.versearchway.ios 2>/dev/null
  xcrun simctl launch --console-pty "$sim" app.versearchway.ios "$@" > /tmp/trace 2>&1 &
  local job=$! pid=
  for _ in $(seq 60); do pid=$(pgrep -f "VerseArchway.app/VerseArchway -reset" | head -1); [ -n "$pid" ] && break; sleep 0.5; done
  sleep 14
  [ -z "$pid" ] && { echo "$name no app" >> out/summary.txt; return; }
  local a; a=$(secs "$pid"); sleep 4; local b; b=$(secs "$pid")
  local used; used=$(echo "$b - $a" | bc)
  echo "$name | cpu in 4 s: $used | trace lines: $(grep -c . /tmp/trace) | load $(sysctl -n vm.loadavg)" >> out/summary.txt
  if [ "$(echo "$used > 1" | bc)" = 1 ]; then
    n=$((${n:-0} + 1))
    if [ "$n" -le 12 ]; then
      { head -60 /tmp/trace; echo ...; tail -60 /tmp/trace; } > "out/trace-$n-$name.txt"; sample "$pid" 2 -file "out/sample-$n-$name.txt" > /dev/null 2>&1
      xcrun simctl io "$sim" screenshot "out/hang-$n-$name.png" 2>/dev/null
    fi
    sleep 20; a=$(secs "$pid"); sleep 4; b=$(secs "$pid"); echo "   20 s later: $(echo "$b - $a" | bc)" >> out/summary.txt
  fi
  xcrun simctl terminate "$sim" app.versearchway.ios 2>/dev/null; wait $job 2>/dev/null
}
one_round() {
  for v in A B C BC; do try "steps-$1-$v" -reset -newUser -auto -variant $v; done
  try "topics-$1-A" -reset -skipWelcome -auto -variant A
  try "olive-$1-A" -reset -skipWelcome -plus yearly -style Olive -variant A
}
SECONDS=0
one_round fresh; one_round fresh
for _ in 1 2 3 4; do yes > /dev/null & done
while [ $SECONDS -lt 3000 ]; do one_round busy; done
kill $(jobs -p) 2>/dev/null
cat out/summary.txt; exit 0
