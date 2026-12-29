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
  # The refusal phone keeps its own test: an iPhone asks about notifications only once.
  local only=${ONLY:-}; { [ "$name" = refusal ] || [[ " ${DEVICE:-} " == *" $name+ "* ]]; } && only=
  for t in ${only:-$*}; do pick+=("-only-testing:$t"); done
  echo "== $name: $model, iOS $version" >> out/summary.txt
  if [ "$IOS" = 27 ] && [ "$name" != refusal ]; then
    # A fresh iOS 27 phone has no prices at first. Installing the app and one purchase nobody counts wakes its test store.
    xcrun simctl install "$sim" "$(find /tmp/dd/Build/Products/Debug-iphonesimulator -maxdepth 1 -name VerseArchway.app)"
    xcodebuild test-without-building "${FLAGS[@]:0:6}" -destination "id=$sim" -only-testing:UITests/WalkTests/testRefusedByAParentStaysFree \
      -parallel-testing-enabled NO > /dev/null 2>&1 || true
  fi
  local start=$SECONDS
  xcodebuild test-without-building "${FLAGS[@]:0:6}" -destination "id=$sim" "${pick[@]}" -skip-testing:AppTests/WaitingReminderTests -parallel-testing-enabled NO \
    -resultBundlePath "/tmp/$name.xcresult" > "$log" 2>&1 || failed=1
  local spare=
  if [ "$IOS" = 27 ] && [ "$name" = main ] && { [ -z "${ONLY:-}" ] || [[ "$ONLY" == *AppTests* ]]; }; then
    # Once "Allow" was pressed, the iOS 27.2 simulator refuses every reminder, so the reminder tests get a phone of their own.
    # A new one refuses them too, for up to 10 minutes. It starts only now, because two phones at once made the Mac crawl.
    spare=$(xcrun simctl create spare "$model" "$runtime"); xcrun simctl bootstatus "$spare" -b > /dev/null; sleep 720
  fi
  # Last, because it lets the app send reminders without the iPhone's question, which the tests above need.
  if [ "$name" != refusal ] && [ "$name" != store ] && { [ "$IOS" = 26 ] || [ -n "$spare" ]; } && { [ -z "${ONLY:-}" ] || [[ "$ONLY" == *AppTests* ]]; }; then
    xcodebuild test-without-building "${FLAGS[@]:0:6}" -destination "id=${spare:-$sim}" -only-testing:AppTests/WaitingReminderTests -parallel-testing-enabled NO >> "$log" 2>&1 || failed=1
  fi
  grep -E "error:|Test Case.*(passed|failed|skipped)|MEMORY\||AUDIT\|" "$log" | sed -E 's#^/Users/[^:]*/##' | awk '!seen[$0]++' >> out/summary.txt
  echo "   $((SECONDS - start)) seconds" >> out/summary.txt
  xcrun xcresulttool export attachments --path "/tmp/$name.xcresult" --output-path "out/shots-$name" > /dev/null 2>&1
  # GitHub refuses files over 100 MB, and one long recording of a failed test would lose every result.
  find "out/shots-$name" -name "*.mp4" -size +40M -delete
  tail -c 300000 "$log" > out/t && mv out/t "$log"
  if grep -q "The time can be picked\|the iPhone holds\|This iPhone was asked before\|No button: [$]\|Says that a parent" "$log"; then
    # What the iPhone itself did with the question or the price, not only what the app asked.
    xcrun simctl spawn "$sim" log show --last 15m --info --style compact --predicate '(process == "VerseArchway" OR process == "usernotificationsd" OR process == "SpringBoard" OR process == "storekitd") AND (subsystem CONTAINS[c] "usernotifications" OR subsystem CONTAINS[c] "storekit" OR eventMessage CONTAINS[c] "authorization")' 2>/dev/null | grep -iE "^Timestamp|archway|storekitd|Automatically create data provider" | cut -c1-400 | tail -c 400000 > "out/notifications-$name.log"
  fi
  xcrun simctl delete "$sim" $spare
}

# The refusal test has a phone of its own: an iPhone asks about notifications only once.
if [ "$IOS" = 26 ]; then
  phone main "iPhone 17" 26.2 $FULL
  phone refusal "iPhone 17" 26.2 UITests/RefusalTests
  phone small "iPhone SE (3rd generation)" 26.2 $SCREENS
  phone oldest "iPhone 16" 18.6 AppTests/PlusTests AppTests/PlanTests AppTests/LookTests AppTests/PageTests AppTests/ModelTests UITests/RandomTapTests UITests/WalkTests
  # The App Store pictures, only when asked for by name.
  [[ " ${DEVICE:-} " == *" store "* ]] && phone store "iPhone 17 Pro Max" 26.2 UITests/StorePictures AppTests/PictureTests/testStoreWidgets
else
  phone main "iPhone 17" 27.2 $FULL
  phone refusal "iPhone 17" 27.2 UITests/RefusalTests
  phone large "iPhone 18 Pro Max" 27.2 $SCREENS
  phone ipad "iPad (A16)" 27.2 UITests/RandomTapTests UITests/WalkTests
  phone duo "iPhone Duo" 27.2 $SCREENS
fi

# The version customers get must hold no test switches.
if [ -z "${ONLY:-}${DEVICE:-}" ]; then
  xcodebuild build "${FLAGS[@]}" -configuration Release -destination "generic/platform=iOS Simulator" > out/release.log 2>&1 \
    || { echo "Release build failed" >> out/summary.txt; grep "error:" out/release.log | sort -u >> out/summary.txt; failed=1; }
  app=$(find /tmp/dd/Build/Products/Release-iphonesimulator -maxdepth 1 -name "*.app" | head -1)
  echo "== Release build" >> out/summary.txt
  for f in "$app/VerseArchway" "$app"/PlugIns/*.appex/VerseArchwayWidgets; do
    if strings - "$f" | grep -E -- "-skipWelcome|-wasPlus|-reset|-newUser|-hasWidget|^-(plus|topic|style|bible|date|deaf)$" ; then echo "TEST SWITCH LEFT IN $f" >> out/summary.txt; failed=1
    else echo "no test switches in $(basename "$f")" >> out/summary.txt; fi
    # Next month's additions must stay outside the app.
    if strings - "$f" | grep -E "^(Lagoon|Garnet|Daybreak|Meadow|Iris|Summer)$" ; then echo "UNRELEASED ADDITION IN $f" >> out/summary.txt; failed=1; fi
    strings - "$f" | grep -E "https?://" | sort -u | sed 's/^/link: /' >> out/summary.txt
  done
  # Waiting languages must stay outside too.
  if find "$app" -name "verses-*.json" -o -name "Amiri*" -o -name "*.lproj" ! -name "en.lproj" ! -name "Base.lproj" | grep . ; then
    echo "UNRELEASED LANGUAGE IN THE APP" >> out/summary.txt; failed=1
  else echo "English only" >> out/summary.txt; fi
  tail -c 50000 out/release.log > out/t && mv out/t out/release.log
fi
cat out/summary.txt
exit $failed
