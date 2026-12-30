#!/bin/bash
# Records Purl's App Tracking Transparency request on clean simulators (App Review 2.1, 1.5.3).
#
# iPhone: a freshly created simulator, a UI test launches Purl, waits for the request and taps
#         "Ask App Not to Track"; the flow after it stays on screen for about 12 seconds.
# iPad:   Purl is an iPhone app (Apple reviews it on iPad in compatibility mode), so the UI test
#         does not run there; Purl is launched with simctl and the request is recorded, unanswered.
#         The log then shows the ad SDK staying off while the question is open.
#
# Output in att/: att-iphone.mp4, att-ipad.mp4, iphone-0N-*.png, ipad-0N-*.png,
# privacy-log-*.txt (the app's own startup log), order-check.txt, xcodebuild logs.
# Expects $UDID (the unit-test iPhone) and the app built in build/ by the unit test step.
set -uo pipefail

OUT=att
APP=build/Build/Products/Debug-iphonesimulator/Snakedoku.app
BUNDLE=com.keremsekerci.snakedoku
SIGN=(CODE_SIGNING_ALLOWED=YES CODE_SIGNING_REQUIRED=NO CODE_SIGN_STYLE=Manual "CODE_SIGN_IDENTITY=-" DEVELOPMENT_TEAM=)
PREDICATE='subsystem == "com.keremsekerci.snakedoku" OR (process == "Snakedoku" AND eventMessage CONTAINS[c] "Google Mobile Ads")'
mkdir -p "$OUT"

# Same runtime and iPhone model as the unit-test simulator; an iPad Air (or any iPad) on that runtime.
read -r RUNTIME PHONE_TYPE IPAD_TYPE < <(python3 - "$UDID" <<'PY'
import json, subprocess, sys
udid = sys.argv[1]
devices = json.loads(subprocess.check_output(["xcrun", "simctl", "list", "devices", "-j"]))["devices"]
runtime = phone = None
for rt, items in devices.items():
    for d in items:
        if d["udid"] == udid:
            runtime, phone = rt, d["deviceTypeIdentifier"]
runtimes = json.loads(subprocess.check_output(["xcrun", "simctl", "list", "runtimes", "-j"]))["runtimes"]
types = next(r for r in runtimes if r["identifier"] == runtime).get("supportedDeviceTypes", [])
ipads = [t for t in types if t["name"].startswith("iPad")]
pick = ([t for t in ipads if "iPad Air 11" in t["name"]] or [t for t in ipads if "iPad Air" in t["name"]] or ipads)
print(runtime, phone, pick[-1]["identifier"] if pick else "none")
PY
)
echo "runtime=$RUNTIME iphone=$PHONE_TYPE ipad=$IPAD_TYPE"

fresh_device() {  # name type -> udid of a new, booted simulator (no apps, no answers)
    local udid
    udid=$(xcrun simctl create "$1" "$2" "$RUNTIME")
    xcrun simctl boot "$udid" >/dev/null 2>&1 || true
    xcrun simctl bootstatus "$udid" -b >/dev/null
    xcrun simctl status_bar "$udid" override --time "9:41" --batteryState charged --batteryLevel 100 \
        --cellularMode active --cellularBars 4 --wifiBars 3 >/dev/null 2>&1 || true
    echo "$udid"
}

start_capture() {  # udid tag
    xcrun simctl spawn "$1" log stream --style compact --level info --predicate "$PREDICATE" \
        > "$OUT/privacy-log-$2.txt" 2>&1 &
    LOG_PID=$!
    xcrun simctl io "$1" recordVideo --codec=h264 --force "$OUT/att-$2.mp4" > "$OUT/record-$2.log" 2>&1 &
    REC_PID=$!
    sleep 3  # the recorder needs a moment before the first frame
}

stop_capture() {
    sleep 1
    kill -INT "$REC_PID" 2>/dev/null; wait "$REC_PID" 2>/dev/null
    kill "$LOG_PID" 2>/dev/null; wait "$LOG_PID" 2>/dev/null
}

STATUS=0

# --- iPhone: clean install, UI test answers the request ---
PHONE=$(fresh_device "ATT iPhone" "$PHONE_TYPE")
echo "iPhone simulator: $PHONE"
if xcodebuild build-for-testing -project Snakedoku.xcodeproj -scheme PurlATT -destination "id=$PHONE" \
        -configuration Debug -derivedDataPath build "${SIGN[@]}" > "$OUT/build-for-testing.log" 2>&1; then
    start_capture "$PHONE" iphone
    ATT_RC=0
    TEST_RUNNER_ATT_CHOICE=deny xcodebuild test-without-building -project Snakedoku.xcodeproj -scheme PurlATT \
        -destination "id=$PHONE" -derivedDataPath build -resultBundlePath "$OUT/iphone.xcresult" \
        -only-testing:SnakedokuUITests/TrackingPromptUITests "${SIGN[@]}" > "$OUT/uitest-iphone.log" 2>&1 || ATT_RC=$?
    stop_capture
    grep -E "Test Case .*(passed|failed)|error:|XCTAssert" "$OUT/uitest-iphone.log" | head -20
    [ "$ATT_RC" -eq 0 ] || { echo "iPhone UI test failed ($ATT_RC)"; STATUS=1; }
    if xcrun xcresulttool export attachments --path "$OUT/iphone.xcresult" --output-path "$OUT/iphone-attachments" >/dev/null 2>&1; then
        python3 .github/scripts/att_check.py attachments "$OUT/iphone-attachments" "$OUT" iphone
        rm -rf "$OUT/iphone.xcresult" "$OUT/iphone-attachments"
    else
        echo "xcresulttool could not export attachments; the xcresult bundle stays in the artifact"
    fi
else
    echo "build-for-testing failed:"; tail -40 "$OUT/build-for-testing.log"; STATUS=1
fi
xcrun simctl shutdown "$PHONE" >/dev/null 2>&1 || true

# --- iPad: clean install, launched with simctl, the request recorded unanswered ---
if [ "$IPAD_TYPE" != "none" ]; then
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
    echo "No iPad simulator on $RUNTIME; iPad recording skipped"
fi

# --- order check: nothing ad-related before the tracking answer ---
python3 .github/scripts/att_check.py order "$OUT" | tee "$OUT/order-check.txt"
[ "${PIPESTATUS[0]}" -eq 0 ] || STATUS=1
ls -la "$OUT"
exit $STATUS
