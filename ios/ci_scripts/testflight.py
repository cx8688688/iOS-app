import argparse
import base64
import hashlib
import json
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

from check_app import check_app


PROJECT = ["-project", "TrainLog.xcodeproj", "-configuration", "Release"]
TARGETS = (("TrainLog", "iphoneos"), ("TrainLogWatch", "watchos"))
SIGNING = ("P12_BASE64", "P12_PASSWORD", "IOS_PROFILE_BASE64", "WATCH_PROFILE_BASE64")
API = ("ASC_PRIVATE_KEY_BASE64", "ASC_KEY_ID", "ASC_ISSUER_ID")
HEALTHKIT = "com.apple.developer.healthkit"


def require(condition, message):
    if not condition:
        raise SystemExit(message)


def check_request(mode, env):
    if mode == "verify":
        return
    require(mode in ("sign", "upload-internal")
            and env.get("GITHUB_EVENT_NAME") == "workflow_dispatch"
            and env.get("GITHUB_REPOSITORY") == "cx8688688/iOS-app"
            and env.get("GITHUB_REF") == "refs/heads/native/ios-app"
            and env.get("GITHUB_ACTOR") == env.get("GITHUB_TRIGGERING_ACTOR") == "cx8688688",
            "Signing requires an owner dispatch on native/ios-app")
    if mode == "upload-internal":
        require(env.get("GITHUB_RUN_ATTEMPT") == "1", "Check App Store Connect first. Start a new run for a new build number.")


def xcode_failure(result):
    reasons = (
        (r"does not match the bundle|doesn't match the bundle|has app id", "bundle ID mismatch"),
        (r"no profiles? for|couldn't find .*profile|no matching .*profile", "profile not found"),
        (r"requires a provisioning profile|missing provisioning profile", "profile not selected"),
        (r"doesn't include signing certificate|does not include signing certificate", "profile certificate mismatch"),
        (r"no signing certificate|no .*signing identit", "missing signing certificate"),
        (r"errSecInternalComponent|user interaction is not allowed", "keychain access"),
        (r"unable to build chain|not trusted|certificate has expired", "certificate trust"),
        (r"conflicting provisioning|automatically signed|xcode managed", "signing style conflict"),
        (r"requires a development team", "team not selected"),
        (r"doesn't support .*platform|not valid for .*platform", "profile platform mismatch"),
        (r"entitlement|capability|healthkit", "entitlement mismatch"),
        (r"embedded binary|validateembeddedbinary|watchkit app", "embedded app validation"),
        (r"provisioning profile", "profile rejected"),
        (r"\bcodesign\b", "code signing failed"),
        (r"compileassetcatalog|app icon", "asset catalog"),
        (r"swiftcompile|swiftdriver|swiftemitmodule", "Swift compilation"),
        (r"exportarchive", "archive export"),
    )
    issues = []
    for line in (result.stdout + b"\n" + result.stderr).decode(errors="replace").splitlines():
        if not re.search(r"error:|errSec|^Command |^\s*(?:CodeSign|SwiftCompile|ValidateEmbeddedBinary) ", line, re.I):
            continue
        target = next((name for name, _ in TARGETS if f"in target '{name}'" in line), "Xcode")
        reason = next((label for pattern, label in reasons if re.search(pattern, line, re.I)), None)
        if reason:
            issues.append(f"{target}: {reason}")
    return (f"(Xcode {result.returncode}) " + " | ".join(dict.fromkeys(issues))).rstrip()


def private_run(message, *args):
    result = subprocess.run(args, capture_output=True)
    if result.returncode and args[0] == "xcodebuild":
        raise SystemExit(f"{message} {xcode_failure(result)}")
    require(result.returncode == 0, message)
    return result.stdout


def decode(values, name):
    try:
        return base64.b64decode(values[name].strip(), validate=True)
    except ValueError:
        raise SystemExit(f"Invalid Base64 in {name}") from None


def profile_data(data, label):
    rights = data["Entitlements"]
    require(not data.get("ProvisionsAllDevices") and "ProvisionedDevices" not in data
            and not rights.get("get-task-allow") and rights.get("beta-reports-active") is True,
            f"{label} must be an App Store Connect distribution profile")
    require(data["ExpirationDate"].replace(tzinfo=timezone.utc) > datetime.now(timezone.utc),
            f"{label} has expired")
    require(rights.get(HEALTHKIT) is True, f"{label} needs HealthKit")
    team, = data["TeamIdentifier"]
    require(re.fullmatch("[A-Z0-9]{10}", team) and team == rights.get("com.apple.developer.team-identifier"),
            f"{label} has an invalid team")
    bundle = rights["application-identifier"].partition(".")[2]
    require(bundle and "*" not in bundle, f"{label} needs an explicit App ID")
    identifier = data.get("UUID")
    require(isinstance(identifier, str) and re.fullmatch(r"[0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}", identifier),
            f"{label} has an invalid profile UUID")
    fingerprints = {hashlib.sha1(cert).hexdigest().upper() for cert in data["DeveloperCertificates"]}
    return team, bundle, identifier, fingerprints


def install_profiles(values, folder, cleanup):
    destination = Path.home() / "Library/Developer/Xcode/UserData/Provisioning Profiles"
    destination.mkdir(parents=True, exist_ok=True)
    profiles = []
    for label in ("IOS_PROFILE_BASE64", "WATCH_PROFILE_BASE64"):
        path = folder / f"{label}.mobileprovision"
        path.write_bytes(decode(values, label))
        raw = private_run(f"Cannot decode {label}", "security", "cms", "-D", "-i", path)
        profile = profile_data(plistlib.loads(raw), label)
        installed = destination / f"{profile[2]}.mobileprovision"
        with installed.open("xb") as stream:
            cleanup.callback(installed.unlink, missing_ok=True)
            stream.write(path.read_bytes())
        profiles.append(profile)
    phone, watch = profiles
    require(phone[0] == watch[0], "Both profiles must use the same team")
    return phone[0], (phone[1], watch[1]), (phone[2], watch[2]), phone[3] & watch[3]


def install_identity(values, folder, cleanup):
    path = folder / "distribution.p12"
    path.write_bytes(decode(values, "P12_BASE64"))
    keychain = folder / "vigor.keychain-db"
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


def check_settings(config, team, uuids):
    lines = ["CODE_SIGN_STYLE = Manual", "CODE_SIGN_IDENTITY = Apple Distribution", f"DEVELOPMENT_TEAM = {team}"]
    for (_, sdk), profile in zip(TARGETS, uuids):
        lines.append(f"PROVISIONING_PROFILE_SPECIFIER[sdk={sdk}*] = {profile}")
    config.write_text("\n".join(lines) + "\n")
    identifiers = []
    for (target, sdk), profile in zip(TARGETS, uuids):
        settings = private_run(f"Cannot read {target} Release settings", "xcodebuild", *PROJECT, "-target", target,
                               "-sdk", sdk, "-xcconfig", config, "-showBuildSettings", "-json")
        item = next(item for item in json.loads(settings) if item["target"] == target)
        build = item["buildSettings"]
        require(build["PROVISIONING_PROFILE_SPECIFIER"] == profile and build["DEVELOPMENT_TEAM"] == team
                and build["CODE_SIGN_STYLE"] == "Manual" and build["CODE_SIGN_IDENTITY"] == "Apple Distribution",
                f"Wrong signing settings for {target}")
        rights = Path(build["SRCROOT"]) / build["CODE_SIGN_ENTITLEMENTS"]
        require(plistlib.loads(rights.read_bytes()).get(HEALTHKIT) is True, f"Missing HealthKit in {target}")
        identifiers.append(build["PRODUCT_BUNDLE_IDENTIFIER"])
    require(identifiers[1] == identifiers[0] + ".watchkitapp", "Unexpected Watch bundle identifier")
    print("Both Release targets select their own profiles and declare HealthKit")
    return tuple(identifiers)


def export_options(mode, team, profiles, identity):
    require(mode in ("sign", "upload-internal"), "Invalid export mode")
    upload = mode == "upload-internal"
    return {
        "method": "app-store-connect",
        "destination": "upload" if upload else "export",
        "teamID": team,
        "signingStyle": "manual",
        "signingCertificate": identity,
        "provisioningProfiles": profiles,
        "manageAppVersionAndBuildNumber": False,
        "testFlightInternalTestingOnly": True,
    }


def upload_credentials(values):
    key_id = values["ASC_KEY_ID"].strip()
    require(re.fullmatch("[A-Z0-9]{10}", key_id), "Invalid ASC_KEY_ID")
    issuer = values["ASC_ISSUER_ID"].strip()
    try:
        normalized = str(UUID(issuer))
    except ValueError:
        raise SystemExit("Invalid ASC_ISSUER_ID. Copy the Issuer ID from Team Keys. Upload not started.") from None
    require(normalized == issuer.lower(), "Invalid ASC_ISSUER_ID. Expected a hyphenated UUID.")
    pem = decode(values, "ASC_PRIVATE_KEY_BASE64")
    require(pem.startswith(b"-----BEGIN PRIVATE KEY-----") and pem.rstrip().endswith(b"-----END PRIVATE KEY-----"),
            "Invalid ASC_PRIVATE_KEY_BASE64")
    return key_id, normalized, pem


def export_archive(archive, options, credentials=None):
    folder = archive.parent
    output = folder / "export"
    settings = folder / "ExportOptions.plist"
    settings.write_bytes(plistlib.dumps(options))
    command = ["xcodebuild", "-exportArchive", "-archivePath", archive,
               "-exportPath", output, "-exportOptionsPlist", settings]
    if options["destination"] == "export":
        private_run("Signing export failed. Check both profiles and the Apple Distribution certificate.", *command)
        require(len(list(output.glob("*.ipa"))) == 1, "Expected one exported IPA")
        print("Signed export succeeded. No upload. The temporary IPA will be removed.")
        return
    require(options["destination"] == "upload" and options["testFlightInternalTestingOnly"] is True, "Internal uploads only")
    require(credentials is not None, "Missing App Store Connect credentials")
    key_id, issuer, pem = credentials
    key = folder / f"AuthKey_{key_id}.p8"
    key.write_bytes(pem)
    print("Starting internal-only upload via Xcode.", flush=True)
    private_run("Upload failed. Check App Store Connect processing, app record, agreements and API team key before retrying.",
                *command, "-allowProvisioningUpdates", "-authenticationKeyPath", key,
                "-authenticationKeyID", key_id, "-authenticationKeyIssuerID", issuer)
    print("Uploaded for TestFlight internal testing. Check processing in App Store Connect.")


def build_app(mode, folder, cleanup):
    check_request(mode, os.environ)
    signed = mode != "verify"
    build = os.environ["GITHUB_RUN_NUMBER"]
    require(re.fullmatch("[1-9][0-9]{0,3}", build), "Expected a positive build number of up to four digits")
    if signed:
        values = {name: os.environ.pop(name, "") for name in SIGNING + API}
        required = SIGNING + API if mode == "upload-internal" else SIGNING
        for name in required:
            require(values[name], f"Missing environment secret {name}")
        credentials = upload_credentials(values) if mode == "upload-internal" else None
    help_text = subprocess.run(["xcodebuild", "-help"], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, check=True).stdout
    for option in (b"app-store-connect", b"testFlightInternalTestingOnly", b"-authenticationKeyPath"):
        require(option in help_text, f"Xcode does not advertise {option.decode()}")
    archive = folder / "Vigor.xcarchive"
    config = folder / "Signing.xcconfig"
    command = ["xcodebuild", "-quiet", "archive", *PROJECT, "-scheme", "TrainLog", "-destination", "generic/platform=iOS",
               "-archivePath", archive, "-derivedDataPath", folder / "DerivedData", f"CURRENT_PROJECT_VERSION={build}"]
    if signed:
        team, bundles, uuids, allowed = install_profiles(values, folder, cleanup)
        identity = install_identity(values, folder, cleanup)
        require(identity in allowed, "The distribution certificate must be present in both profiles")
        identifiers = check_settings(config, team, uuids)
        require(bundles == identifiers, "iOS or Watch profile does not match the target bundle identifier")
        private_run("Release archive failed. Run verify on this commit and check signing.", *command, "-xcconfig", config)
    else:
        dummy_profiles = ("11111111-1111-4111-8111-111111111111", "22222222-2222-4222-8222-222222222222")
        identifiers = check_settings(config, "TESTTEAM01", dummy_profiles)
        subprocess.run([*command, "CODE_SIGNING_ALLOWED=NO", "CODE_SIGNING_REQUIRED=NO"], check=True)
    phone = archive / "Products/Applications/TrainLog.app"
    check_app(phone, build, identifiers)
    if signed:
        for app in (phone, phone / "Watch/TrainLogWatch.app"):
            private_run(f"Invalid signature on {app.name}", "codesign", "--verify", "--strict", app)
            raw = private_run(f"Cannot read {app.name} entitlements", "codesign", "--display", "--entitlements", "-", "--xml", app)
            try:
                rights = plistlib.loads(raw)
            except (plistlib.InvalidFileException, ExpatError, ValueError):
                raise SystemExit(f"Invalid signed entitlements on {app.name}") from None
            require(isinstance(rights, dict), f"Invalid signed entitlements on {app.name}")
            require(rights.get(HEALTHKIT) is True, f"Missing signed HealthKit on {app.name}")
            print(f"{app.name}: signature and signed HealthKit entitlement verified")
        export_archive(archive, export_options(mode, team, dict(zip(bundles, uuids)), identity), credentials)
    else:
        print("Unsigned Release archive passed. No signing or upload.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("mode", choices=("verify", "sign", "upload-internal"))
    args = parser.parse_args()
    os.umask(0o077)
    try:
        with tempfile.TemporaryDirectory(dir=os.environ["RUNNER_TEMP"]) as temp, ExitStack() as cleanup:
            build_app(args.mode, Path(temp), cleanup)
    except Exception:
        if args.mode == "verify":
            raise
        raise SystemExit("Check signing file formats, identifiers and Xcode environment. Private diagnostics are suppressed.") from None
