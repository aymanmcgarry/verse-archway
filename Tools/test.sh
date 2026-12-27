#!/bin/bash
# Builds once, then runs each simulated phone's list of tests. Everything lands in out/.
# IOS is 26 or 27. DEVICE limits it to the phones named, ONLY to some tests.
set -uo pipefail
[ "${DEVICE:-}" = all ] && DEVICE=""
mkdir -p out
FLAGS=(-project VerseArchway.xcodeproj -scheme VerseArchway -derivedDataPath /tmp/dd
  CODE_SIGN_IDENTITY=- CODE_SIGNING_REQUIRED=NO DEVELOPMENT_TEAM= COMPILER_INDEX_STORE_ENABLE=NO ARCHS=arm64)
SCREENS="UITests/WalkTests UITests/HabitTests/testLongestVerse"
FULL="AppTests UITests/WalkTests UITests/HabitTests UITests/AuditTests UITests/WidgetTests"
failed=0

if ! xcodebuild build-for-testing "${FLAGS[@]}" -destination "generic/platform=iOS Simulator" > out/build.log 2>&1; then
  grep -E "error:" out/build.log | sort -u | head -60 | tee out/errors.txt
  tail -c 200000 out/build.log > out/b && mv out/b out/build.log
  exit 1
fi
grep -E "warning:.*(deprecated|never)" out/build.log | grep -v StoreKitTest | sort -u | head -40 > out/warnings.txt

# phone <name> <model> <iOS version> <tests...>
phone() {
  local name=$1 model=$2 version=$3; shift 3
  [ -n "${DEVICE:-}" ] && [[ " $DEVICE " != *" $name "* ]] && return
  # Xcode may list the Duo under a longer name.
  [ "$name" = duo ] && model=$(xcrun simctl list devicetypes | sed -n 's/.*(\(com.apple.*Duo.*\)).*/\1/p' | head -1)
  # The Duo has an iOS build of its own.
  local runtime="com.apple.CoreSimulator.SimRuntime.iOS-${version//./-}"
  [ "$name" = duo ] && runtime=$(xcrun simctl list runtimes | grep -o 'com.apple.CoreSimulator.SimRuntime.iOS-27-2-iPhone.*' | head -1)
  local sim; sim=$(xcrun simctl create "$name" "$model" "$runtime") \
    || { echo "$name: no $model with iOS $version" | tee -a out/summary.txt; xcrun simctl list devicetypes | grep iPhone | tail -12 >> out/summary.txt; xcrun simctl list runtimes >> out/summary.txt; failed=1; return; }
  local log="out/$name.log" pick=()
  if [ -n "${LANGUAGE:-}" ]; then
    # The whole phone speaks the language, the Home Screen and the widgets too.
    xcrun simctl bootstatus "$sim" -b > /dev/null
    xcrun simctl spawn "$sim" defaults write "Apple Global Domain" AppleLanguages -array "$LANGUAGE"
    xcrun simctl spawn "$sim" defaults write "Apple Global Domain" AppleLocale -string "${LANGUAGE}_${REGION:-SA}"
    xcrun simctl shutdown "$sim"
  fi
  # Started before the tests: a slow Mac needs minutes, and the first test would give up.
  xcrun simctl bootstatus "$sim" -b > /dev/null
  if [ "$name" = store ]; then
    xcrun simctl status_bar "$sim" override --time 9:41 --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3
  fi
  # The refusal phone keeps its own test: an iPhone asks about notifications only once.
  local only=${ONLY:-}; [ "$name" = refusal ] && only=
  for t in ${only:-$*}; do pick+=("-only-testing:$t"); done
  echo "== $name: $model, iOS $version" >> out/summary.txt
  if [ "$IOS" = 27 ] && [ "$name" != refusal ]; then
    # A fresh iOS 27 phone has no prices at first. Installing the app and one purchase nobody counts wakes its test store.
    xcrun simctl install "$sim" "$(find /tmp/dd/Build/Products/Debug-iphonesimulator -maxdepth 1 -name VerseArchway.app)"
    xcodebuild test-without-building "${FLAGS[@]:0:6}" -destination "id=$sim" -only-testing:UITests/WalkTests/testRefusedByAParentStaysFree \
      -parallel-testing-enabled NO > /dev/null 2>&1 || true
  fi
  # Once "Allow" was pressed, the iOS 27.2 simulator refuses every reminder, and one that has just started refuses them
  # for minutes. So the reminder tests get a phone of their own there, started long before they run.
  local spare=
  if [ "$IOS" = 27 ] && [ "$name" = main ]; then
    spare=$(xcrun simctl create spare "$model" "$runtime"); xcrun simctl bootstatus "$spare" -b > /dev/null
  fi
  local start=$SECONDS
  xcodebuild test-without-building "${FLAGS[@]:0:6}" -destination "id=$sim" "${pick[@]}" -skip-testing:AppTests/WaitingReminderTests -parallel-testing-enabled NO \
    -resultBundlePath "/tmp/$name.xcresult" > "$log" 2>&1 || failed=1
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
if [ "${LANGUAGE:-}" = ar ]; then
  # Double and German texts test English. The rest runs in Arabic, then the main screens as in the Emirates, with 0123 digits.
  HABITS="UITests/HabitTests/testLargestTextOnEveryScreen UITests/HabitTests/testLongestVerse UITests/HabitTests/testNothingToRestore"
  phone refusal "iPhone 17" 26.2 UITests/RefusalTests
  phone main "iPhone 17" 26.2 UITests/WalkTests $HABITS UITests/AuditTests UITests/WidgetTests AppTests/DoorTests AppTests/PictureTests/testWidgetPictures
  phone small "iPhone SE (3rd generation)" 26.2 UITests/WalkTests UITests/HabitTests/testLongestVerse
  REGION=AE phone emirates "iPhone 17" 26.2 UITests/WalkTests/testFirstDayAndFreeUse UITests/WalkTests/testBuyingPlus
  phone ipad "iPad (A16)" 26.2 UITests/WalkTests/testFirstDayAndFreeUse UITests/WalkTests/testBuyingPlus
elif [ "$IOS" = 26 ]; then
  phone main "iPhone 17" 26.2 $FULL
  phone refusal "iPhone 17" 26.2 UITests/RefusalTests
  phone small "iPhone SE (3rd generation)" 26.2 $SCREENS
  phone oldest "iPhone 16" 18.6 AppTests/PlusTests AppTests/PlanTests AppTests/LookTests AppTests/ModelTests UITests/RandomTapTests UITests/WalkTests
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
if [ -z "${ONLY:-}${DEVICE:-}${LANGUAGE:-}" ]; then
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
