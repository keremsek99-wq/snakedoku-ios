#!/bin/bash
# Records Purl's App Tracking Transparency request on a clean simulator (App Review 2.1, 1.5.3).
# Runs in its own CI job (build.yml, att-recording): builds only the app and the UI test for one
# iPhone simulator, no unit tests.
#
# iPhone: a freshly created simulator (no app, no answer), booted while the build runs. The screen
#         recording starts once the UI test runner is up (on Intel simulators that takes minutes);
#         the test then waits 6 s, launches Purl, checks it is in the foreground, waits for the
#         request and taps "Ask App Not to Track"; the flow after it stays on screen ~12 seconds.
# iPad (ATT_IPAD=1 only): Purl is an iPhone app (Apple reviews it on iPad in compatibility mode),
#         so it is launched with simctl and the request is recorded unanswered.
#
# Output in att/: att-iphone.mp4, iphone-0N-*.png (UI test screenshots), frames/iphone-tNN.png
# (screenshots taken every few seconds during the test, as a backup), privacy-log-*.txt (the app's
# own startup log), order-check.txt, xcodebuild logs.
set -uo pipefail

OUT=att
APP=build/Build/Products/Debug-iphonesimulator/Snakedoku.app
BUNDLE=com.keremsekerci.snakedoku
SIGN=(CODE_SIGNING_ALLOWED=YES CODE_SIGNING_REQUIRED=NO CODE_SIGN_STYLE=Manual "CODE_SIGN_IDENTITY=-" DEVELOPMENT_TEAM=
      COMPILER_INDEX_STORE_ENABLE=NO)
PREDICATE='subsystem == "com.keremsekerci.snakedoku" OR (process == "Snakedoku" AND eventMessage CONTAINS[c] "Google Mobile Ads")'
mkdir -p "$OUT/frames"

# Newest iOS runtime; a large iPhone and an iPad Air (or any iPad) that it supports.
read -r RUNTIME PHONE_TYPE IPAD_TYPE < <(python3 - <<'PY'
import json, subprocess
runtimes = json.loads(subprocess.check_output(["xcrun", "simctl", "list", "runtimes", "-j"]))["runtimes"]
ios = [r for r in runtimes if r.get("platform") == "iOS" and r.get("isAvailable")]
ios.sort(key=lambda r: [int(x) for x in r["version"].split(".")])
rt = ios[-1]
types = rt.get("supportedDeviceTypes", [])
names = [t["name"] for t in types]
def pick(prefs, prefix):
    for p in prefs:
        for t in types:
            if t["name"] == p:
                return t["identifier"]
    cands = [t for t in types if t["name"].startswith(prefix)]
    return cands[-1]["identifier"] if cands else "none"
phone = pick(["iPhone 16 Pro Max", "iPhone 17 Pro Max", "iPhone 16 Pro", "iPhone 16"], "iPhone")
ipad = pick([n for n in names if n.startswith("iPad Air 11")] + [n for n in names if n.startswith("iPad Air")], "iPad")
print(rt["identifier"], phone, ipad)
PY
)
echo "runtime=$RUNTIME iphone=$PHONE_TYPE ipad=$IPAD_TYPE"
[ "$PHONE_TYPE" != "none" ] || { echo "no iPhone simulator type on $RUNTIME"; exit 1; }

boot_device() {  # udid: boot, wait until ready, clean status bar
    xcrun simctl boot "$1" >/dev/null 2>&1 || true
    xcrun simctl bootstatus "$1" -b >/dev/null
    xcrun simctl status_bar "$1" override --time "9:41" --batteryState charged --batteryLevel 100 \
        --cellularMode active --cellularBars 4 --wifiBars 3 >/dev/null 2>&1 || true
}

fresh_device() {  # name type -> udid of a new, booted simulator (no apps, no answers)
    local udid
    udid=$(xcrun simctl create "$1" "$2" "$RUNTIME")
    boot_device "$udid"
    echo "$udid"
}

start_capture() {  # udid tag
    xcrun simctl spawn "$1" log stream --style compact --level info --predicate "$PREDICATE" \
        > "$OUT/privacy-log-$2.txt" 2>&1 &
    LOG_PID=$!
    xcrun simctl io "$1" recordVideo --codec=h264 --force "$OUT/att-$2.mp4" > "$OUT/record-$2.log" 2>&1 &
    REC_PID=$!
    for _ in $(seq 1 10); do  # the recorder prints a line once it is capturing
        grep -qi "recording" "$OUT/record-$2.log" 2>/dev/null && break
        sleep 0.5
    done
    CAPTURE_START=$(date +%s)
}

stop_capture() {
    sleep 1
    kill -INT "$REC_PID" 2>/dev/null; wait "$REC_PID" 2>/dev/null
    kill "$LOG_PID" 2>/dev/null; wait "$LOG_PID" 2>/dev/null
}

STATUS=0

# --- iPhone: clean install, the UI test answers the request ---
PHONE=$(xcrun simctl create "ATT iPhone" "$PHONE_TYPE" "$RUNTIME")
echo "iPhone simulator: $PHONE (booting while the build runs)"
boot_device "$PHONE" > "$OUT/boot-iphone.log" 2>&1 &
BOOT_PID=$!
echo "::group::build-for-testing (app + UI test, one simulator)"
BUILD_START=$(date +%s)
xcodebuild build-for-testing -project Snakedoku.xcodeproj -scheme PurlATT -destination "id=$PHONE" \
    -configuration Debug -derivedDataPath build "${SIGN[@]}" > "$OUT/build-for-testing.log" 2>&1
BUILD_RC=$?
echo "build-for-testing: rc=$BUILD_RC in $(( $(date +%s) - BUILD_START ))s"
echo "::endgroup::"
wait "$BOOT_PID"
echo "simulator ready after $(( $(date +%s) - BUILD_START ))s"
if [ "$BUILD_RC" -eq 0 ]; then
    TEST_START=$(date +%s)
    TEST_RUNNER_ATT_CHOICE=deny xcodebuild test-without-building -project Snakedoku.xcodeproj -scheme PurlATT \
        -destination "id=$PHONE" -derivedDataPath build -resultBundlePath "$OUT/iphone.xcresult" \
        -parallel-testing-enabled NO -only-testing:SnakedokuUITests/TrackingPromptUITests "${SIGN[@]}" \
        > "$OUT/uitest-iphone.log" 2>&1 &
    TEST_PID=$!
    # Start the recording when the UI test runner is up, not minutes earlier on an idle home screen.
    # The runner is a host process; xcodebuild's log is the fallback signal.
    while kill -0 "$TEST_PID" 2>/dev/null; do
        if pgrep -f "SnakedokuUITests-Runner" >/dev/null 2>&1 \
            || grep -qE "Test (Suite|Case) .* started" "$OUT/uitest-iphone.log" 2>/dev/null \
            || [ $(( $(date +%s) - TEST_START )) -ge 900 ]; then
            break
        fi
        sleep 1
    done
    echo "UI test runner up after $(( $(date +%s) - TEST_START ))s; recording"
    start_capture "$PHONE" iphone
    # Backup screenshots every 2 s while the test runs, in case the result bundle can't be exported.
    n=0
    while kill -0 "$TEST_PID" 2>/dev/null && [ $n -lt 90 ]; do
        sleep 2
        n=$((n + 1))
        xcrun simctl io "$PHONE" screenshot "$OUT/frames/iphone-t$(printf %03d $(( $(date +%s) - CAPTURE_START ))).png" >/dev/null 2>&1 || true
    done
    wait "$TEST_PID"; ATT_RC=$?
    stop_capture
    echo "recording: $(( $(date +%s) - CAPTURE_START ))s"
    grep -E "Test Case .*(passed|failed)|error:|XCTAssert|\*\* TEST" "$OUT/uitest-iphone.log" | head -20
    [ "$ATT_RC" -eq 0 ] || { echo "iPhone UI test failed (rc=$ATT_RC)"; tail -30 "$OUT/uitest-iphone.log"; STATUS=1; }
    if xcrun xcresulttool export attachments --path "$OUT/iphone.xcresult" --output-path "$OUT/iphone-attachments" >/dev/null 2>&1; then
        python3 .github/scripts/att_check.py attachments "$OUT/iphone-attachments" "$OUT" iphone
        rm -rf "$OUT/iphone.xcresult" "$OUT/iphone-attachments"
    else
        echo "xcresulttool could not export attachments; frames/ has the backup screenshots, the xcresult stays"
    fi
else
    echo "build-for-testing failed:"; grep -E "error:" "$OUT/build-for-testing.log" | head -20; tail -30 "$OUT/build-for-testing.log"
    STATUS=1
fi
xcrun simctl shutdown "$PHONE" >/dev/null 2>&1 || true

# --- iPad (second): clean install, launched with simctl, the request recorded unanswered ---
if [ "${ATT_IPAD:-0}" = "1" ] && [ "$IPAD_TYPE" != "none" ] && [ -d "$APP" ]; then
    IPAD=$(fresh_device "ATT iPad" "$IPAD_TYPE")
    echo "iPad simulator: $IPAD"
    xcrun simctl install "$IPAD" "$APP"
    start_capture "$IPAD" ipad
    xcrun simctl launch "$IPAD" "$BUNDLE" >/dev/null
    sleep 1.5; xcrun simctl io "$IPAD" screenshot "$OUT/ipad-01-launch.png" >/dev/null
    sleep 6;   xcrun simctl io "$IPAD" screenshot "$OUT/ipad-02-att-request.png" >/dev/null
    sleep 10;  xcrun simctl io "$IPAD" screenshot "$OUT/ipad-03-still-waiting.png" >/dev/null
    stop_capture
    xcrun simctl shutdown "$IPAD" >/dev/null 2>&1 || true
else
    echo "iPad recording off (ATT_IPAD=${ATT_IPAD:-0})"
fi

# --- order check: nothing ad-related before the tracking answer ---
if ls "$OUT"/privacy-log-*.txt >/dev/null 2>&1; then
    python3 .github/scripts/att_check.py order "$OUT" | tee "$OUT/order-check.txt"
    [ "${PIPESTATUS[0]}" -eq 0 ] || STATUS=1
fi
ls -la "$OUT"
exit $STATUS
