#!/usr/bin/env python3
"""
Deterministic mock udev watcher for headless QML integration tests.
Emits one simulated coalesced hotplug burst on the first invocation,
then sleeps quietly until disconnected on subsequent invocations.
"""
import json
import os
import sys
import time

marker = os.environ.get("WC_TEST_WATCH_MARKER", "")
if marker and not os.path.exists(marker):
    with open(marker, "w", encoding="utf-8") as fh:
        fh.write("fired\n")
    time.sleep(0.15)
    print(json.dumps({"events": 4, "subsystems": ["typec", "power_supply"], "actions": ["add", "change"]}))
    sys.exit(0)

time.sleep(30)
sys.exit(0)
