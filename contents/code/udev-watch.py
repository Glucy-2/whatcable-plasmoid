#!/usr/bin/env python3
"""
Zero-CPU one-burst udev event watcher for WhatCable Plasmoid.
Blocks until at least one udev event occurs in usb/typec/usb_power_delivery/power_supply,
coalesces bursts over a quiet window, prints a JSON summary, and exits.
"""

import argparse
import ctypes
import json
import os
import select
import shutil
import signal
import subprocess
import sys
import time

PR_SET_PDEATHSIG = 1
VALID_ACTIONS = frozenset({"add", "remove", "change", "bind", "unbind", "move"})


def set_parent_death_signal(sig=signal.SIGTERM):
    if sys.platform.startswith("linux"):
        try:
            ctypes.CDLL("libc.so.6", use_errno=True).prctl(PR_SET_PDEATHSIG, int(sig), 0, 0, 0)
        except Exception:
            pass


def parse_udev_line(line):
    # Example: "UDEV  [1234.567890] add      /devices/.../typec/port0/port0-partner (typec)"
    s = line.strip()
    if not s.startswith("UDEV") or not s.endswith(")") or "(" not in s:
        return None
    parts = s.split()
    if len(parts) < 5 or parts[0] != "UDEV":
        return None
    ts, action, devpath = parts[1], parts[2], parts[3]
    if not (ts.startswith("[") and ts.endswith("]")) or action not in VALID_ACTIONS or not devpath.startswith("/"):
        return None
    subsystem = s.rsplit("(", 1)[-1][:-1].strip()
    return {"action": action, "devpath": devpath, "subsystem": subsystem} if subsystem else None


def is_noisy_battery_tick(evt):
    return (
        evt["subsystem"] == "power_supply"
        and evt["action"] == "change"
        and evt["devpath"].rsplit("/", 1)[-1].upper().startswith("BAT")
    )


def main():
    set_parent_death_signal(signal.SIGTERM)
    if os.getppid() == 1:
        return 0

    parser = argparse.ArgumentParser(description="Coalesced one-burst udev watcher")
    parser.add_argument("--quiet-ms", type=int, default=400)
    parser.add_argument("--max-wait-ms", type=int, default=2000)
    args = parser.parse_args()

    quiet_sec = max(0.05, min(5.0, args.quiet_ms / 1000.0))
    max_wait_sec = max(quiet_sec, min(10.0, args.max_wait_ms / 1000.0))

    udevadm = shutil.which("udevadm") or "/usr/bin/udevadm"
    if not os.path.exists(udevadm):
        sys.stderr.write("udevadm not found\n")
        return 127

    proc = subprocess.Popen(
        [udevadm, "monitor", "--udev", "-s", "usb", "-s", "typec", "-s", "usb_power_delivery", "-s", "power_supply"],
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
        bufsize=1,
        preexec_fn=lambda: set_parent_death_signal(signal.SIGTERM),
    )

    def stop_proc():
        if proc.poll() is None:
            proc.terminate()
            try:
                proc.wait(timeout=0.3)
            except subprocess.TimeoutExpired:
                proc.kill()

    def on_signal(*_unused):
        stop_proc()
        sys.exit(0)

    signal.signal(signal.SIGTERM, on_signal)
    signal.signal(signal.SIGINT, on_signal)

    poller = select.poll()
    poller.register(proc.stdout.fileno(), select.POLLIN | select.POLLHUP | select.POLLERR)

    first_t = last_t = None
    event_count = 0
    subsystems, actions = [], []

    try:
        while True:
            if first_t is None:
                ready = poller.poll()
            else:
                now = time.monotonic()
                wait_sec = min(quiet_sec - (now - last_t), max_wait_sec - (now - first_t))
                if wait_sec <= 0:
                    break
                ready = poller.poll(max(1, int(wait_sec * 1000)))
                if not ready:
                    break

            eof = False
            for _fd, mask in ready:
                if mask & select.POLLIN:
                    line = proc.stdout.readline()
                    if not line:
                        eof = True
                        break
                    evt = parse_udev_line(line)
                    if evt is None or is_noisy_battery_tick(evt):
                        continue
                    now = time.monotonic()
                    if first_t is None:
                        first_t = now
                    last_t = now
                    event_count += 1
                    if evt["subsystem"] not in subsystems:
                        subsystems.append(evt["subsystem"])
                    if evt["action"] not in actions:
                        actions.append(evt["action"])
                elif mask & (select.POLLHUP | select.POLLERR):
                    eof = True
                    break
            if eof:
                break
    finally:
        stop_proc()

    if event_count == 0:
        err = (proc.stderr.read().strip() if proc.stderr else "")
        if err:
            sys.stderr.write(err + "\n")
        return proc.returncode or 1

    print(json.dumps({"events": event_count, "subsystems": subsystems, "actions": actions}))
    return 0


if __name__ == "__main__":
    sys.exit(main())
