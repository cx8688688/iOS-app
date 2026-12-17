import argparse
import base64
import hashlib
import os
import plistlib
import re
import secrets
import shlex
import subprocess
import tempfile
from contextlib import ExitStack
from datetime import datetime, timezone
from pathlib import Path
from uuid import UUID
from xml.parsers.expat import ExpatError

import store_status


BUNDLE = "com.chenghao.lightday"
HEALTHKIT = "com.apple.developer.healthkit"
SIGNING = ("P12_BASE64", "P12_PASSWORD", "IOS_PROFILE_BASE64")
API = ("ASC_PRIVATE_KEY_BASE64", "ASC_KEY_ID", "ASC_ISSUER_ID")
REQUEST = "LightDay/Release/request.txt"


def require(condition, message):
    if not condition:
        raise SystemExit(message)


def request_mode(mode, env, parent, changed):
    require(mode in ("verify", "sign", "upload-internal"), "Invalid Poise release request")
    if mode == "verify" or changed != [REQUEST] or parent != env.get("BEFORE_SHA"):
        return "verify"
    if (env.get("GITHUB_EVENT_NAME") != "push"
            or env.get("GITHUB_REPOSITORY") != "cx8688688/iOS-app"
            or env.get("GITHUB_REF") != "refs/heads/codex/lightday-ios"
            or env.get("GITHUB_ACTOR") != "cx8688688"
            or env.get("GITHUB_TRIGGERING_ACTOR") != "cx8688688"
            or env.get("GITHUB_RUN_ATTEMPT") != "1"
            or env.get("FORCED_PUSH") != "false"):
        return "verify"
    return mode


def requested_mode():
    mode = Path("Release/request.txt").read_text(encoding="utf-8").strip()
    if mode == "verify":
        return mode
    parents = subprocess.check_output(["git", "show", "-s", "--format=%P", "HEAD"], text=True).strip()
    if not parents or " " in parents:
        return "verify"
    changed = subprocess.check_output(["git", "diff", "--no-renames", "--name-only", "HEAD^", "HEAD"], text=True)
    return request_mode(mode, os.environ, parents, changed.splitlines())


def private_run(message, *args):
    result = subprocess.run(args, capture_output=True)
    require(result.returncode == 0, message)
    return result.stdout


def decode(values, name):
    try:
        return base64.b64decode(values[name].strip(), validate=True)
    except ValueError:
        raise SystemExit(f"Invalid Base64 in {name}") from None


def profile_data(data):
    rights = data["Entitlements"]
    require(not data.get("ProvisionsAllDevices") and "ProvisionedDevices" not in data
            and not rights.get("get-task-allow") and rights.get("beta-reports-active") is True,
            "Poise profile must be an App Store Connect distribution profile")
    require(data["ExpirationDate"].replace(tzinfo=timezone.utc) > datetime.now(timezone.utc),
            "Poise profile has expired")
    require(rights.get(HEALTHKIT) is True, "Poise profile needs HealthKit")
    team, = data["TeamIdentifier"]
    require(re.fullmatch("[A-Z0-9]{10}", team) and team == rights.get("com.apple.developer.team-identifier"),
            "Poise profile has an invalid team")
    prefix, _, bundle = rights["application-identifier"].partition(".")
    require(re.fullmatch("[A-Z0-9]{10}", prefix) and bundle == BUNDLE, "Expected the explicit Poise App ID")
    require("iOS" in data["Platform"], "Expected an iOS profile")
    identifier = data.get("UUID")
    require(isinstance(identifier, str) and re.fullmatch(r"[0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}", identifier),
            "Expected a valid Poise profile UUID")
    fingerprints = {hashlib.sha1(cert).hexdigest().upper() for cert in data["DeveloperCertificates"]}
    return team, identifier, fingerprints


def install_profile(values, folder, cleanup):
    data = decode(values, "IOS_PROFILE_BASE64")
    path = folder / "Poise.mobileprovision"
    path.write_bytes(data)
    raw = private_run("Cannot decode IOS_PROFILE_BASE64", "security", "cms", "-D", "-i", path)
    team, profile, allowed = profile_data(plistlib.loads(raw))
    destination = Path.home() / "Library/Developer/Xcode/UserData/Provisioning Profiles"
    destination.mkdir(parents=True, exist_ok=True)
    installed = destination / f"{profile}.mobileprovision"
    with installed.open("xb") as stream:
        cleanup.callback(installed.unlink, missing_ok=True)
        stream.write(data)
    return team, profile, allowed


def install_identity(values, folder, cleanup):
    path = folder / "distribution.p12"
    path.write_bytes(decode(values, "P12_BASE64"))
    keychain = folder / "poise.keychain-db"
    password = secrets.token_hex(32)
    keychains = ["security", "list-keychains", "-d", "user"]
    error = "Unable to configure the temporary keychain"
    previous = shlex.split(private_run(error, *keychains).decode())
    private_run(error, "security", "create-keychain", "-p", password, keychain)
    cleanup.callback(private_run, error, "security", "delete-keychain", keychain)
    cleanup.callback(private_run, error, *keychains, "-s", *previous)
    private_run(error, "security", "set-keychain-settings", "-lut", "3600", keychain)
    private_run(error, "security", "unlock-keychain", "-p", password, keychain)
    private_run("Check P12_BASE64 and P12_PASSWORD", "security", "import", path, "-k", keychain,
                "-P", values["P12_PASSWORD"], "-T", "/usr/bin/codesign", "-T", "/usr/bin/security", "-f", "pkcs12")
    private_run(error, "security", "set-key-partition-list", "-S", "apple-tool:,apple:,codesign:", "-s", "-k", password, keychain)
    private_run(error, *keychains, "-s", keychain, *previous)
    identities = private_run(error, "security", "find-identity", "-v", "-p", "codesigning", keychain)
    matches = re.findall(rb'([A-F0-9]{40}) "Apple Distribution:', identities)
    require(len(matches) == 1, "The P12 must contain one valid Apple Distribution identity and its private key")
    return matches[0].decode()


def export_options(mode, team, profile, identity):
    require(mode in ("sign", "upload-internal"), "Invalid export mode")
    upload = mode == "upload-internal"
    return {
        "method": "app-store-connect",
        "destination": "upload" if upload else "export",
        "teamID": team,
        "signingStyle": "manual",
        "signingCertificate": identity,
        "provisioningProfiles": {BUNDLE: profile},
        "manageAppVersionAndBuildNumber": False,
        "testFlightInternalTestingOnly": True,
    }


def upload_error(output):
    cases = (
        ("duplicate build", r"redundant binary|previously uploaded|already been used|bundle version must be higher"),
        ("Apple agreements", r"agreement|license|contract"),
        ("API authentication", r"authentication credentials|authenticate|unauthorized|invalid issuer|invalid token|401\b"),
        ("API permission", r"not permitted|not authorized|forbidden|permission|403\b"),
        ("app record", r"no suitable application|app record|application record|bundle identifier.*not found"),
        ("Apple account or team", r"no accounts|could not find.*team|account.*required|app store connect access"),
        ("provisioning", r"provisioning profile|signing certificate|distribution certificate|requires a profile"),
        ("icon or assets", r"app icon|appicon|missing.*icon|alpha channel"),
        ("bundle metadata", r"info\.plist|cfbundle|invalid bundle|missing purpose string"),
        ("toolchain", r"sdk version|built with|unsupported xcode"),
        ("network", r"timed out|connection.*lost|not connected|network|service unavailable"),
        ("validation", r"validation.*failed|validation error"),
        ("missing value", r"missing|must include|must contain|not specified"),
        ("invalid value", r"invalid value|invalid bundle|not valid for|incorrect value"),
        ("orientation", r"orientation|multitasking|full screen"),
        ("entitlements", r"entitlement|capabilit"),
        ("extension", r"extension|embedded binary|nested bundle"),
        ("privacy", r"privacy|purpose string|usage description"),
        ("launch screen", r"launch screen|storyboard"),
        ("executable", r"executable|mach-o|architecture|unsupported framework"),
        ("invalid tool options", r"unknown option|unrecognized option|invalid option|option requires"),
    )
    message = output.decode("utf-8", errors="replace")
    codes = sorted(set(re.findall(r'\b(ITMS-9[0-9]{4})\b', message)))
    codes += sorted(set(re.findall(r'(?i)\b(?:code|error|itms)[":= \t(-]{1,12}(9[0-9]{4})\b', message)))
    fields = (
        "CFBundleIconName", "CFBundleIcons", "CFBundleIconFiles", "CFBundleName", "CFBundleShortVersionString",
        "CFBundleDisplayName", "CFBundleVersion", "CFBundleIdentifier", "CFBundleExecutable", "CFBundleURLTypes",
        "CFBundleSupportedPlatforms", "CFBundleDevelopmentRegion", "CFBundlePackageType", "CFBundleLocalizations",
        "MinimumOSVersion", "UIDeviceFamily", "UIRequiredDeviceCapabilities", "UISupportedInterfaceOrientations",
        "UIApplicationSceneManifest", "UIRequiresFullScreen", "UILaunchScreen", "UILaunchStoryboardName",
        "NSPhotoLibraryUsageDescription", "NSPhotoLibraryAddUsageDescription", "NSCameraUsageDescription",
        "NSHealthShareUsageDescription", "NSHealthUpdateUsageDescription", "NSMicrophoneUsageDescription",
        "NSLocationWhenInUseUsageDescription", "NSPrivacyAccessedAPITypes", "PrivacyInfo.xcprivacy",
        "ITSAppUsesNonExemptEncryption", "LSApplicationQueriesSchemes", "LSMinimumSystemVersion",
        "NSAppTransportSecurity", "UIBackgroundModes", "com.apple.developer.healthkit",
    )
    keys = [field for field in fields if field in message]
    categories = [name for name, pattern in cases if re.search(pattern, message, re.I)]
    return "Upload failed. " + ", ".join(codes[:4] + keys + categories or ["No recognized Apple error code"])


def validate_ipa(archive, options, key_id, issuer):
    folder = archive.parent
    output = folder / "validation"
    settings = folder / "ValidateOptions.plist"
    settings.write_bytes(plistlib.dumps({**options, "destination": "export"}))
    private_run("Poise validation export failed.", "xcodebuild", "-exportArchive", "-archivePath", archive,
                "-exportPath", output, "-exportOptionsPlist", settings)
    packages = list(output.glob("*.ipa"))
    require(len(packages) == 1, "Expected one Poise validation IPA")
    print("Validating the internal IPA before upload.", flush=True)
    result = subprocess.run(["xcrun", "altool", "--validate-app", "-f", packages[0], "-t", "ios",
                             "--apiKey", key_id, "--apiIssuer", issuer, "--output-format", "json"],
                            env={**os.environ, "API_PRIVATE_KEYS_DIR": str(folder)}, capture_output=True)
    if result.returncode:
        raise SystemExit("IPA validation stopped submission. " + upload_error(result.stdout + b"\n" + result.stderr))
    print("Apple IPA validation succeeded.", flush=True)


def export_archive(archive, options, values):
    folder = archive.parent
    output = folder / "export"
    settings = folder / "ExportOptions.plist"
    settings.write_bytes(plistlib.dumps(options))
    command = ["xcodebuild", "-exportArchive", "-archivePath", archive,
               "-exportPath", output, "-exportOptionsPlist", settings]
    if options["destination"] == "export":
        private_run("Signing export failed. Check the Poise profile and the Apple Distribution certificate.", *command)
        require(len(list(output.glob("*.ipa"))) == 1, "Expected one exported IPA")
        print("Signed export succeeded. No upload. The temporary IPA will be removed.")
        return
    require(options["destination"] == "upload" and options["testFlightInternalTestingOnly"], "Internal uploads only")
    key_id = values["ASC_KEY_ID"].strip()
    require(re.fullmatch("[A-Z0-9]{10}", key_id), "Invalid ASC_KEY_ID")
    try:
        issuer = str(UUID(values["ASC_ISSUER_ID"].strip()))
    except ValueError:
        raise SystemExit("Invalid ASC_ISSUER_ID") from None
    key = folder / f"AuthKey_{key_id}.p8"
    key.write_bytes(decode(values, "ASC_PRIVATE_KEY_BASE64"))
    require(key.read_bytes().startswith(b"-----BEGIN " + b"PRIVATE KEY-----"), "Invalid ASC_PRIVATE_KEY_BASE64")
    build = os.environ["GITHUB_RUN_NUMBER"]
    status = store_status.check_before_upload(BUNDLE, build, key, key_id, issuer)
    print("Poise upload preflight passed.", flush=True)
    validate_ipa(archive, options, key_id, issuer)
    result = subprocess.run([*command, "-allowProvisioningUpdates", "-authenticationKeyPath", key,
                             "-authenticationKeyID", key_id, "-authenticationKeyIssuerID", issuer], capture_output=True)
    if result.returncode:
        store_status.report(status, attempts=1)
        raise SystemExit(upload_error(result.stdout + b"\n" + result.stderr))
    print("Uploaded for TestFlight internal testing. Check processing in App Store Connect.", flush=True)
    store_status.report(status)


def check_app(info, privacy, build):
    expected = {
        "CFBundleIdentifier": BUNDLE, "CFBundleDisplayName": "Poise", "CFBundleVersion": build,
        "CFBundleSupportedPlatforms": ["iPhoneOS"], "UIDeviceFamily": [1], "CFBundleExecutable": "LightDay",
    }
    for key, value in expected.items():
        require(info.get(key) == value, f"Unexpected {key} in Poise Release")
    for key in ("CFBundleShortVersionString", "NSCameraUsageDescription",
                "NSHealthShareUsageDescription", "NSHealthUpdateUsageDescription"):
        require(info.get(key, "").strip(), f"Missing {key}")
    require(privacy.get("NSPrivacyTracking") is False, "Unexpected tracking declaration")
    require(any(item.get("NSPrivacyAccessedAPIType") == "NSPrivacyAccessedAPICategoryUserDefaults"
                and "CA92.1" in item.get("NSPrivacyAccessedAPITypeReasons", [])
                for item in privacy.get("NSPrivacyAccessedAPITypes", [])), "Missing UserDefaults privacy reason")


def check_archive(archive, build):
    apps = archive / "Products/Applications"
    app = apps / "LightDay.app"
    require(list(apps.glob("*.app")) == [app], "Expected exactly one Poise application")
    info = plistlib.loads((app / "Info.plist").read_bytes())
    privacy = plistlib.loads((app / "PrivacyInfo.xcprivacy").read_bytes())
    print(f"Archived UIDeviceFamily = {info.get('UIDeviceFamily')}")
    check_app(info, privacy, build)
    icons = info.get("CFBundleIcons", {}).get("CFBundlePrimaryIcon", {})
    print("Poise icon metadata:", "present" if icons.get("CFBundleIconName") and icons.get("CFBundleIconFiles") else "missing")
    orientations = info.get("UISupportedInterfaceOrientations~iphone", info.get("UISupportedInterfaceOrientations"))
    print("Poise portrait orientation:", "present" if orientations == ["UIInterfaceOrientationPortrait"] else "other")
    archs = private_run("Cannot inspect the iOS binary", "xcrun", "lipo", "-archs", app / "LightDay")
    require(b"arm64" in archs.split(), "Missing arm64")
    print(f"Poise {info['CFBundleShortVersionString']} ({build}) | {BUNDLE} | iPhoneOS arm64 | privacy checks passed")
    return app


def build_app(mode, folder, cleanup):
    signed = mode != "verify"
    build = os.environ["GITHUB_RUN_NUMBER"]
    require(re.fullmatch("[1-9][0-9]{0,3}", build), "Expected a positive build number of up to four digits")
    values = {name: os.environ.pop(name, "") for name in SIGNING + API}
    if signed:
        require(mode == requested_mode(), "Missing an explicit Poise release request")
        required = SIGNING + API if mode == "upload-internal" else SIGNING
        for name in required:
            require(values[name], f"Missing environment secret {name}")
    entitlements = plistlib.loads(Path("App/LightDay.entitlements").read_bytes())
    require(entitlements.get(HEALTHKIT) is True, "Poise needs HealthKit")
    help_text = subprocess.run(["xcodebuild", "-help"], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, check=True).stdout
    for option in (b"app-store-connect", b"testFlightInternalTestingOnly", b"-authenticationKeyPath"):
        require(option in help_text, f"Xcode does not advertise {option.decode()}")
    archive = folder / "Poise.xcarchive"
    command = ["xcodebuild", "-quiet", "archive", "-project", "LightDay.xcodeproj", "-scheme", "LightDay",
               "-configuration", "Release", "-destination", "generic/platform=iOS", "-archivePath", archive,
               "-derivedDataPath", folder / "DerivedData", f"CURRENT_PROJECT_VERSION={build}"]
    if signed:
        team, profile, allowed = install_profile(values, folder, cleanup)
        identity = install_identity(values, folder, cleanup)
        require(identity in allowed, "The distribution certificate is not in the Poise profile")
        private_run("Poise archive failed. Check the profile and signing certificate.", *command,
                    "CODE_SIGN_STYLE=Manual", f"DEVELOPMENT_TEAM={team}", "CODE_SIGN_IDENTITY=Apple Distribution",
                    f"PROVISIONING_PROFILE_SPECIFIER={profile}")
    else:
        subprocess.run([*command, "CODE_SIGNING_ALLOWED=NO", "CODE_SIGNING_REQUIRED=NO"], check=True)
    app = check_archive(archive, build)
    if signed:
        private_run("Invalid Poise signature", "codesign", "--verify", "--strict", app)
        raw = private_run("Cannot read Poise entitlements", "codesign", "--display", "--entitlements", "-", "--xml", app)
        try:
            rights = plistlib.loads(raw)
        except (plistlib.InvalidFileException, ValueError, ExpatError):
            raise SystemExit("Invalid signed entitlements on Poise") from None
        require(isinstance(rights, dict), "Invalid signed entitlements on Poise")
        require(rights.get(HEALTHKIT) is True, "Missing signed HealthKit entitlement")
        print("Poise distribution signature and HealthKit entitlement verified.")
        export_archive(archive, export_options(mode, team, profile, identity), values)
    else:
        require(not (app / "embedded.mobileprovision").exists(), "Unexpected provisioning profile")
        print("Unsigned Release archive passed. No signing or upload.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("mode", choices=("mode", "verify", "sign", "upload-internal"))
    args = parser.parse_args()
    if args.mode == "mode":
        print(requested_mode())
        raise SystemExit(0)
    os.umask(0o077)
    try:
        with tempfile.TemporaryDirectory(dir=os.environ["RUNNER_TEMP"]) as temp, ExitStack() as cleanup:
            build_app(args.mode, Path(temp), cleanup)
    except Exception:
        if args.mode == "verify":
            raise
        raise SystemExit("Check signing file formats, identifiers and Xcode environment. Private diagnostics are suppressed.") from None
