import plistlib
import subprocess
import sys
from pathlib import Path


HEALTH_USAGE = ("NSHealthShareUsageDescription", "NSHealthUpdateUsageDescription")
PHONE_USAGE = HEALTH_USAGE + ("NSCameraUsageDescription", "NSMicrophoneUsageDescription", "NSSpeechRecognitionUsageDescription")
COMMON = ("CFBundleVersion", "CFBundleShortVersionString", "CFBundleDisplayName")


def check_bundle(bundle, usage):
    info = plistlib.loads((bundle / "Info.plist").read_bytes())
    for key in usage + COMMON + ("CFBundleIdentifier",):
        if not info.get(key, "").strip():
            raise SystemExit(f"{bundle.name} is missing {key}")
    privacy = plistlib.loads((bundle / "PrivacyInfo.xcprivacy").read_bytes())
    apis = privacy.get("NSPrivacyAccessedAPITypes", [])
    if not any(api.get("NSPrivacyAccessedAPIType") == "NSPrivacyAccessedAPICategoryUserDefaults"
               and "CA92.1" in api.get("NSPrivacyAccessedAPITypeReasons", []) for api in apis):
        raise SystemExit(f"{bundle.name} is missing the UserDefaults reason")
    print(f"{bundle.name}: checked {len(usage)} permission descriptions and privacy manifest")
    return info


def check_app(phone, build=None, identifiers=None):
    watch = phone / "Watch/TrainLogWatch.app"
    app = check_bundle(phone, PHONE_USAGE)
    companion = check_bundle(watch, HEALTH_USAGE)
    if companion.get("WKCompanionAppBundleIdentifier") != app["CFBundleIdentifier"]:
        raise SystemExit("Watch companion does not point to the iPhone bundle")
    for key in COMMON:
        if app[key] != companion[key]:
            raise SystemExit(f"App and Watch disagree on {key}")
    print("Embedded Watch companion, versions and display names match")
    if build is None:
        return
    archive = phone.parents[2]
    metadata = plistlib.loads((archive / "Info.plist").read_bytes()).get("ApplicationProperties", {})
    if metadata.get("ApplicationPath") != "Applications/TrainLog.app" or list(phone.parent.glob("*.app")) != [phone]:
        raise SystemExit("Expected a single distributable iPhone app with an embedded Watch app")
    if companion.get("WKApplication") is not True:
        raise SystemExit("Missing single-target Watch application marker")
    orientations = app.get("UISupportedInterfaceOrientations", [])
    if app.get("UISupportedInterfaceOrientations~iphone", orientations) != ["UIInterfaceOrientationPortrait"]:
        raise SystemExit("Unexpected iPhone interface orientations")
    if 2 in app.get("UIDeviceFamily", []) and len(set(app.get("UISupportedInterfaceOrientations~ipad", orientations))) != 4:
        raise SystemExit("Missing iPad multitasking orientations")
    if app["CFBundleVersion"] != build:
        raise SystemExit("Archive did not use this workflow's build number")
    if (app["CFBundleIdentifier"], companion["CFBundleIdentifier"]) != identifiers:
        raise SystemExit("Archive bundle identifiers differ from the Release targets")
    for bundle, info, platform in [(phone, app, "iPhoneOS"), (watch, companion, "WatchOS")]:
        if info.get("CFBundleSupportedPlatforms") != [platform]:
            raise SystemExit(f"{bundle.name} is not a {platform} device build")
        executable = bundle / info["CFBundleExecutable"]
        archs = subprocess.check_output(["xcrun", "lipo", "-archs", executable], text=True).split()
        expected = {"arm64"} if platform == "iPhoneOS" else {"arm64", "arm64_32"}
        if not expected.intersection(archs) or not set(archs) <= expected:
            raise SystemExit(f"{bundle.name} has unexpected device architectures")
        print(f"{platform}: {info['CFBundleIdentifier']} {info['CFBundleShortVersionString']} ({build}), {' '.join(archs)}")


if __name__ == "__main__":
    check_app(Path(sys.argv[1]))
