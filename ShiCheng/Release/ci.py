import argparse
import json
import plistlib
import re
import shutil
import subprocess
from pathlib import Path


def choose_device(devices, compact=False):
    choices = []
    for runtime, group in devices.items():
        match = re.search(r"\.iOS-(\d+)((?:-\d+)*)$", runtime)
        if not match:
            continue
        version = tuple(int(n) for n in (match[1] + match[2]).split("-"))
        if compact and not 17 <= version[0] < 26:
            continue
        if not compact and version[0] < 26:
            continue
        for phone in group:
            name = phone.get("name", "")
            udid = phone.get("udid", "")
            if not phone.get("isAvailable") or not name.startswith("iPhone "):
                continue
            if compact and name != "iPhone SE (3rd generation)":
                continue
            if not re.fullmatch(r"[a-fA-F0-9]{8}(?:-[a-fA-F0-9]{4}){3}-[a-fA-F0-9]{12}", udid):
                continue
            choices.append((version, name.endswith("Pro Max"), name, udid))
    if not choices:
        if compact:
            raise ValueError("No available iPhone SE (3rd generation) on a pre-iOS 26 runtime")
        raise ValueError("No available iOS 26+ iPhone simulator")
    return max(choices)


def verify_bundle(app, platform, architectures, *, expected_profile=None, allow_profile=False):
    info = plistlib.loads((app / "Info.plist").read_bytes())
    expected = {
        "CFBundleIdentifier": "com.chenghao.shicheng",
        "CFBundleDisplayName": "拾城",
        "CFBundleExecutable": "ShiCheng",
        "CFBundlePackageType": "APPL",
        "DTPlatformName": platform,
        "UIDeviceFamily": [1],
        "MinimumOSVersion": "17.0",
        "ITSAppUsesNonExemptEncryption": False,
    }
    for key, value in expected.items():
        if info.get(key) != value:
            raise ValueError(f"Unexpected {key} {info.get(key)}")
    for field in ("CFBundleVersion", "CFBundleShortVersionString", "NSLocationWhenInUseUsageDescription"):
        if not str(info.get(field, "")).strip():
            raise ValueError(f"Missing {field}")
    if any(key in info for key in ("NSLocationAlwaysAndWhenInUseUsageDescription", "NSLocationAlwaysUsageDescription",
                                   "NSHealthShareUsageDescription", "NSHealthUpdateUsageDescription")):
        raise ValueError("Unexpected location or health permissions")
    if "location" in info.get("UIBackgroundModes", []):
        raise ValueError("Unexpected background location")
    if platform == "iphoneos" and set(architectures) != {"arm64"}:
        raise ValueError("Expected an arm64 iPhone archive")
    if platform == "iphonesimulator" and not set(architectures).intersection({"arm64", "x86_64"}):
        raise ValueError("No iPhone simulator architecture")
    for filename in ("Assets.car", "ShiCheng"):
        if not (app / filename).is_file() or not (app / filename).stat().st_size:
            raise ValueError(f"Missing {filename}")
    if (app / "Watch").exists():
        raise ValueError("Unexpected embedded companion")
    plugins = app / "PlugIns"
    if plugins.exists():
        tests = plugins / "ShiChengTests.xctest"
        if (platform != "iphonesimulator" or plugins.is_symlink() or not plugins.is_dir()
                or list(plugins.iterdir()) != [tests] or tests.is_symlink() or not tests.is_dir()
                or plistlib.loads((tests / "Info.plist").read_bytes()).get("CFBundleIdentifier")
                != "com.chenghao.shicheng.tests"):
            raise ValueError("Unexpected embedded extension")
    embedded = app / "embedded.mobileprovision"
    if expected_profile is None:
        if allow_profile:
            if platform != "iphoneos":
                raise ValueError("Unexpected provisioning profile")
            if (embedded.exists() or embedded.is_symlink()) and (
                embedded.is_symlink() or not embedded.is_file() or not embedded.stat().st_size
            ):
                raise ValueError("Signed app has an invalid provisioning profile")
        elif embedded.exists() or embedded.is_symlink():
            raise ValueError("Unexpected provisioning profile")
    elif (platform != "iphoneos" or not expected_profile or embedded.is_symlink()
          or not embedded.is_file() or embedded.read_bytes() != expected_profile):
        raise ValueError("Signed app has a missing or mismatched provisioning profile")
    source = Path(__file__).resolve().parents[1]
    privacy = plistlib.loads((app / "PrivacyInfo.xcprivacy").read_bytes())
    if privacy != plistlib.loads((source / "App/PrivacyInfo.xcprivacy").read_bytes()) or privacy.get("NSPrivacyTracking") is not False:
        raise ValueError("Unexpected privacy declaration")
    guide = json.loads((app / "Guidebook.json").read_text(encoding="utf-8"))
    if guide != json.loads((source / "Core/Guidebook.json").read_text(encoding="utf-8")):
        raise ValueError("Guidebook does not match the checkout")
    city = json.loads((app / "Beijing.json").read_text(encoding="utf-8"))
    if city != json.loads((source / "Core/Beijing.json").read_text(encoding="utf-8")):
        raise ValueError("Beijing guide does not match the checkout")
    return {
        "name": info["CFBundleDisplayName"], "bundle": info["CFBundleIdentifier"],
        "version": info["CFBundleShortVersionString"], "build": info["CFBundleVersion"],
        "platform": platform, "arch": architectures, "routes": len(guide["trails"]),
        "destinations": len(city["places"]), "dayPlans": len(city["plans"]),
    }


def verify_tests(report, source):
    expected = {}
    for group in ("Tests", "UITests"):
        methods = [name for path in (source / group).glob("*.swift")
                   for name in re.findall(r"^\s*func (test\w+)\(\)", path.read_text(encoding="utf-8"), re.M)]
        if not methods:
            raise ValueError(f"No XCTest methods found in {group}")
        expected[group] = len(methods)
    total = sum(expected.values())
    if (report.get("result") != "Passed" or report.get("passedTests") != total or
            report.get("totalTestCount") != total or
            any(report.get(k) != 0 for k in ("failedTests", "skippedTests", "expectedFailures"))):
        raise ValueError(f"Expected every test to pass {expected}, passed {report.get('passedTests')}")
    print(f"Verified complete test run {expected}")


def collect_shots(folder, destination):
    raw = folder.resolve(strict=True)
    manifest = json.loads((raw / "manifest.json").read_text(encoding="utf-8"))
    destination.mkdir(parents=True, exist_ok=True)
    seen = set()
    for test in manifest:
        for item in test.get("attachments", []):
            path = (raw / item.get("exportedFileName", "")).resolve()
            if raw not in path.parents or not path.is_file() or path.suffix.lower() != ".png":
                continue
            with path.open("rb") as stream:
                if stream.read(8) != b"\x89PNG\r\n\x1a\n":
                    continue
            name = item.get("suggestedHumanReadableName") or path.stem
            safe = re.sub(r"[^\w-]+", "-", name.split("_")[0].split(".png")[0]).strip("-")[:64] or "screen"
            number = 1
            filename = safe + ".png"
            while filename.casefold() in seen:
                number += 1
                filename = f"{safe}-{number}.png"
            seen.add(filename.casefold())
            shutil.copyfile(path, destination / filename)
    print("Simulator screenshots", len(seen))
    return len(seen)


def main():
    parser = argparse.ArgumentParser()
    commands = parser.add_subparsers(required=True, dest="command")
    device = commands.add_parser("device")
    device.add_argument("--compact", action="store_true")
    bundle = commands.add_parser("audit")
    bundle.add_argument("platform", choices=["iphonesimulator", "iphoneos"])
    bundle.add_argument("app", type=Path)
    bundle.add_argument("--allow-profile", action="store_true")
    shots = commands.add_parser("shots")
    shots.add_argument("folder", type=Path)
    shots.add_argument("destination", type=Path)
    args = parser.parse_args()
    if args.command == "device":
        devices = json.loads(subprocess.check_output(["xcrun", "simctl", "list", "devices", "available", "-j"]))
        _, _, _, udid = choose_device(devices["devices"], compact=args.compact)
        print(udid)
    elif args.command == "audit":
        archs = subprocess.check_output(["xcrun", "lipo", "-archs", str(args.app / "ShiCheng")], text=True).split()
        print(json.dumps(verify_bundle(args.app, args.platform, archs, allow_profile=args.allow_profile), ensure_ascii=False))
    else:
        count = collect_shots(args.folder, args.destination)
        summary = json.loads((args.destination / "summary.json").read_text(encoding="utf-8"))
        verify_tests(summary, Path(__file__).resolve().parents[1])
        if not count:
            raise SystemExit("No PNG screenshots in the test result")


if __name__ == "__main__":
    main()
