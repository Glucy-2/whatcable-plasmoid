#!/usr/bin/env python3
import json
import sys

if "--help" in sys.argv or "-h" in sys.argv:
    print(
        "Usage: whatcable-linux [options]\n"
        "WhatCable-Linux — shows what each USB cable/device can do.\n"
        "Options:\n"
        "  -h, --help     Displays help on commandline options.\n"
        "  -v, --version  Displays version information.\n"
        "  --json         Output structured JSON\n"
        "  --watch        Stream updates as devices come and go\n"
        "  --raw          Include raw sysfs attributes"
    )
    sys.exit(0)

if "--version" in sys.argv or "-v" in sys.argv:
    print("whatcable-linux 0.1.0")
    sys.exit(0)

# Simulates Zetaphor/whatcable-linux legacy JSON (no typec.pd, no cable.trustNotes, no charging.bottleneck)
devices = [
    {
        "category": "typec",
        "headline": "USB-C Port 0",
        "subtitle": "Device connected",
        "icon": "plug",
        "bullets": ["Data: host, Power: source"],
        "typec": {
            "port": 0,
            "dataRole": "host",
            "powerRole": "source",
            "portType": "dual",
            "powerOpMode": "default",
            "connected": True,
        },
    }
]
print(json.dumps(devices, indent=2))
