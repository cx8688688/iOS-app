import json
import re
import sys


def select_iphone(devices):
    choices = []
    for runtime, entries in devices.items():
        version = re.search(r"\.iOS-(\d+)-(\d+)", runtime)
        if not version:
            continue
        major, minor = map(int, version.groups())
        for device in entries:
            name = device.get("name", "")
            if not (device.get("isAvailable") and device.get("udid") and name.startswith("iPhone")):
                continue
            choices.append((
                "Duo" not in name, major, minor, name == "iPhone 17", name, runtime, device["udid"]
            ))
    if not choices:
        raise ValueError("No available iPhone simulator")
    return max(choices)[-3:]


if __name__ == "__main__":
    name, runtime, udid = select_iphone(json.load(sys.stdin)["devices"])
    print(runtime, name, file=sys.stderr)
    print(udid)
