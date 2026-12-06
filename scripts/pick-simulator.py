import json
import subprocess
import sys

# Picks the newest available iPhone simulator and prints its UDID.
data = json.loads(subprocess.check_output(["xcrun", "simctl", "list", "devices", "available", "-j"]))
for runtime in sorted(data["devices"], reverse=True):
    for device in data["devices"][runtime]:
        if device.get("isAvailable") and device["name"].startswith("iPhone"):
            print(device["udid"])
            sys.exit(0)
print("no iPhone simulator found", file=sys.stderr)
sys.exit(1)
