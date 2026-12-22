#!/usr/bin/env python3
import sys

sys.stderr.write("mock error: permission denied reading /sys/class/typec\n")
sys.exit(1)
