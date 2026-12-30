#!/usr/bin/env python3
"""Helpers for CI's ATT recording (att-recording.sh).

attachments <exported dir> <out dir> <tag>
    Copies the UI test's screenshot attachments (xcresulttool export attachments) to
    <out>/<tag>-01-launch.png and so on, using the export's manifest.json.

order <out dir>
    Reads privacy-log-*.txt (the app's own startup log, category "privacy") and checks the order:
    the tracking request is shown, Google's consent step and the ad SDK come only after an answer,
    and no ad is requested before the SDK starts. With the request left open (iPad), the SDK must not start at all.
    Prints the relevant lines and a verdict; exits 1 if the order is wrong.
"""
import glob
import json
import os
import re
import shutil
import sys

SHOWN = "tracking: showing the App Tracking Transparency request"
ANSWER = re.compile(r"tracking: (answer=|already answered \()(denied|authorized)")
SDK = "ads: starting Google Mobile Ads SDK"
REQUEST = "ads: requesting"
CONSENT = "consent: requesting Google consent info"
MARKERS = ("startup:", "consent:", "tracking:", "ads:", "Google Mobile Ads")


def attachments(src, out, tag):
    manifest = os.path.join(src, "manifest.json")
    if not os.path.exists(manifest):
        print(f"no manifest in {src}")
        return
    with open(manifest) as f:
        data = json.load(f)
    tests = data if isinstance(data, list) else [data]
    copied = 0
    for test in tests:
        for item in test.get("attachments", []):
            name = item.get("suggestedHumanReadableName", "")
            m = re.search(r"\d\d-[a-z-]+", name)
            exported = item.get("exportedFileName")
            if m and exported and os.path.exists(os.path.join(src, exported)):
                shutil.copy(os.path.join(src, exported), os.path.join(out, f"{tag}-{m.group(0)}.png"))
                copied += 1
    print(f"{tag}: {copied} screenshots")


def order(out):
    ok = True
    logs = sorted(glob.glob(os.path.join(out, "privacy-log-*.txt")))
    if not logs:
        print("FAIL: no privacy log captured")
        return False
    for path in logs:
        tag = os.path.basename(path)[len("privacy-log-"):-4]
        lines = [l.rstrip() for l in open(path, errors="replace") if any(k in l for k in MARKERS)]
        shown = next((i for i, l in enumerate(lines) if SHOWN in l), None)
        answer = next((i for i, l in enumerate(lines) if ANSWER.search(l)), None)
        sdk = next((i for i, l in enumerate(lines) if SDK in l), None)
        request = next((i for i, l in enumerate(lines) if REQUEST in l), None)
        consent = next((i for i, l in enumerate(lines) if CONSENT in l), None)
        print(f"== {tag} ==")
        for l in lines[:40]:
            print("   " + re.sub(r"^\S+ \S+ \S+ ", "", l)[:220])
        problems = []
        if shown is None:
            problems.append("the tracking request was never shown")
        if sdk is not None and (answer is None or answer > sdk):
            problems.append("the ad SDK started before a tracking answer")
        if consent is not None and (answer is None or consent < answer):
            problems.append("Google's consent step ran before the tracking answer")
        if request is not None and (sdk is None or request < sdk):
            problems.append("an ad was requested before the SDK started")
        if tag == "ipad" and answer is None and sdk is not None:
            problems.append("the ad SDK started while the request was open")
        if problems:
            ok = False
            print(f"   FAIL: {'; '.join(problems)}")
        else:
            state = "answered" if answer is not None else "left open"
            print(f"   PASS: request shown ({state}); ad SDK " +
                  ("started only after the answer" if sdk is not None else "not started") +
                  ("; Google consent only after the answer" if consent is not None else "") +
                  "; no ad requested before that")
    return ok


if __name__ == "__main__":
    if sys.argv[1] == "attachments":
        attachments(sys.argv[2], sys.argv[3], sys.argv[4])
    elif sys.argv[1] == "order":
        sys.exit(0 if order(sys.argv[2]) else 1)
