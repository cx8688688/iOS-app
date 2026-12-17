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

from ci import verify_bundle


BUNDLE = "com.chenghao.shicheng"
REQUEST = "ShiCheng/Release/request.txt"
SECRET_NAMES = ("P12_BASE64", "P12_PASSWORD", "IOS_PROFILE_BASE64")


def require(condition, message):
    if not condition:
        raise SystemExit(message)


def requested_mode():
    request = Path("Release/request.txt")
    require(request.is_file() and not request.is_symlink(), "Missing signing request")
    mode = request.read_text(encoding="utf-8").strip()
    require(mode in ("verify", "sign", "status", "upload-internal"), "Unknown ShiCheng request")
    required = {
        "GITHUB_EVENT_NAME": "push", "GITHUB_REPOSITORY": "cx8688688/iOS-app",
        "GITHUB_REF": "refs/heads/codex/shicheng-ios", "GITHUB_ACTOR": "cx8688688",
        "GITHUB_TRIGGERING_ACTOR": "cx8688688", "GITHUB_RUN_ATTEMPT": "1", "FORCED_PUSH": "false",
    }
    if mode == "verify" or any(os.environ.get(key) != value for key, value in required.items()):
        return "verify"
    rev = subprocess.check_output(["git", "show", "-s", "--format=%H %P", "HEAD"], text=True).split()
    if len(rev) != 2 or rev != [os.environ.get("GITHUB_SHA"), os.environ.get("BEFORE_SHA")]:
        return "verify"
    changed = subprocess.check_output(["git", "diff", "--name-only", "--no-renames", "-z", "HEAD^", "HEAD"])
    if changed != REQUEST.encode() + b"\0":
        return "verify"
    previous = subprocess.check_output(["git", "show", "HEAD^:" + REQUEST]).strip()
    current = subprocess.check_output(["git", "show", "HEAD:" + REQUEST]).strip()
    return mode if previous == b"verify" and current == mode.encode() else "verify"


def private_run(message, *args):
    result = subprocess.run(args, capture_output=True)
    require(result.returncode == 0, message)
    return result.stdout


def decoded(values, key):
    try:
        data = base64.b64decode(values.pop(key), validate=True)
    except (ValueError, KeyError):
        raise SystemExit("Invalid signing inputs") from None
    require(data, "Empty signing input")
    return data


def profile_data(data):
    rights = data["Entitlements"]
    require("iOS" in data["Platform"] and "ProvisionedDevices" not in data
            and not data.get("ProvisionsAllDevices") and rights.get("get-task-allow") is False
            and rights.get("beta-reports-active") is True, "Expected an App Store Connect profile for iOS")
    now = datetime.now(timezone.utc)
    require(data["CreationDate"].replace(tzinfo=timezone.utc) <= now < data["ExpirationDate"].replace(tzinfo=timezone.utc),
            "Profile outside its validity period")
    team, = data["TeamIdentifier"]
    require(re.fullmatch("[A-Z0-9]{10}", team) and rights.get("com.apple.developer.team-identifier") == team,
            "Invalid signing team")
    require(rights.get("application-identifier") == f"{team}.{BUNDLE}", "Expected the explicit ShiCheng App ID")
    identifier = data["UUID"]
    require(re.fullmatch(r"[0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}", identifier), "Invalid profile UUID")
    certs = data["DeveloperCertificates"]
    require(len(certs) == 1 and isinstance(certs[0], bytes) and certs[0], "Expected one distribution certificate")
    return team, identifier, hashlib.sha1(certs[0]).hexdigest().upper()


def install_profile(profile, folder, cleanup):
    path = folder / "ShiCheng.mobileprovision"
    path.write_bytes(profile)
    raw = private_run("Invalid profile format", "security", "cms", "-D", "-i", path)
    team, identifier, identity = profile_data(plistlib.loads(raw))
    directory = Path.home() / "Library/Developer/Xcode/UserData/Provisioning Profiles"
    directory.mkdir(parents=True, exist_ok=True)
    installed = directory / f"{identifier}.mobileprovision"
    with installed.open("xb") as stream:
        cleanup.callback(installed.unlink, missing_ok=True)
        stream.write(profile)
    return team, identifier, identity


def install_identity(values, folder, cleanup):
    path = folder / "distribution.p12"
    path.write_bytes(decoded(values, "P12_BASE64"))
    keychain = folder / "shicheng.keychain-db"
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
                "-P", values.pop("P12_PASSWORD"), "-T", "/usr/bin/codesign", "-T", "/usr/bin/security", "-f", "pkcs12")
    path.unlink()
    private_run(error, "security", "set-key-partition-list", "-S", "apple-tool:,apple:,codesign:", "-s", "-k", password, keychain)
    private_run(error, *keychains, "-s", keychain, *previous)
    identities = private_run(error, "security", "find-identity", "-v", "-p", "codesigning", keychain)
    matches = re.findall(rb'([A-F0-9]{40}) "Apple Distribution:', identities)
    require(len(matches) == 1, "The P12 must contain one valid Apple Distribution identity and its private key")
    return matches[0].decode()


def export_options(team, identifier, identity):
    return {
        "method": "app-store-connect", "destination": "export",
        "teamID": team, "signingStyle": "manual", "signingCertificate": identity,
        "provisioningProfiles": {BUNDLE: identifier}, "manageAppVersionAndBuildNumber": False,
        "testFlightInternalTestingOnly": True,
    }


def verify_rights(rights, team):
    require(rights.get("application-identifier") == f"{team}.{BUNDLE}"
            and rights.get("com.apple.developer.team-identifier") == team, "Invalid signed application ID or team")
    require(rights.get("get-task-allow", False) is False, "Unexpected debugging entitlement")
    require(not any(key in rights for key in ("com.apple.developer.healthkit", "aps-environment",
                                              "com.apple.security.application-groups")),
            "Unexpected application entitlement")


def inspect_app(directory, team, identity, profile):
    app = directory / "ShiCheng.app"
    require(list(directory.glob("*.app")) == [app], "Expected exactly one ShiCheng application")
    rule = f'anchor apple generic and certificate leaf = H"{identity}" and identifier "{BUNDLE}"'
    private_run("Invalid signature, signer or identifier", "codesign", "--verify", "--strict", "-R=" + rule, app)
    raw = private_run("Cannot inspect signed entitlements",
                      "codesign", "--display", "--entitlements", "-", "--xml", app)
    verify_rights(plistlib.loads(raw), team)
    archs = private_run("Cannot inspect signed binary", "xcrun", "lipo", "-archs", app / "ShiCheng")
    try:
        return verify_bundle(app, "iphoneos", archs.decode().split(), expected_profile=profile)
    except (OSError, ValueError):
        raise SystemExit("Invalid signed bundle, content, privacy manifest or embedded profile") from None


def sign(folder, cleanup):
    values = {key: os.environ.pop(key, "") for key in SECRET_NAMES}
    require(requested_mode() == "sign", "An explicit owner request is required")
    make_archive(folder, cleanup, values)


def make_archive(folder, cleanup, values):
    require(all(values.values()), "Signing environment is incomplete")
    profile = decoded(values, "IOS_PROFILE_BASE64")
    team, identifier, allowed = install_profile(profile, folder, cleanup)
    identity = install_identity(values, folder, cleanup)
    require(identity == allowed, "The certificate does not match the profile")
    print("ShiCheng App Store profile and signing identity matched.", flush=True)
    archive = folder / "ShiCheng.xcarchive"
    private_run("Signed archive failed. Check Xcode signing settings.", "xcodebuild", "-quiet", "archive",
                "-project", "ShiCheng.xcodeproj", "-scheme", "ShiCheng", "-configuration", "Release",
                "-destination", "generic/platform=iOS", "-archivePath", archive,
                "-derivedDataPath", folder / "DerivedData", "CODE_SIGN_STYLE=Manual",
                f"DEVELOPMENT_TEAM={team}", "CODE_SIGN_IDENTITY=Apple Distribution",
                f"PROVISIONING_PROFILE_SPECIFIER={identifier}")
    result = inspect_app(archive / "Products/Applications", team, identity, profile)
    print("Archive signature, certificate, entitlements and resources verified.", flush=True)
    options = folder / "ExportOptions.plist"
    settings = export_options(team, identifier, identity)
    options.write_bytes(plistlib.dumps(settings))
    output = folder / "export"
    private_run("App Store Connect export failed", "xcodebuild", "-exportArchive",
                "-archivePath", archive, "-exportPath", output, "-exportOptionsPlist", options)
    files = list(output.glob("*.ipa"))
    require(len(files) == 1 and files[0].stat().st_size > 0, "Expected one nonempty IPA")
    unpacked = folder / "unpacked"
    private_run("Unable to open exported IPA", "ditto", "-x", "-k", files[0], unpacked)
    final = inspect_app(unpacked / "Payload", team, identity, profile)
    require(result == final, "Export changed app metadata")
    print(f"IPA verified: {BUNDLE} {final['version']} ({final['build']}), iPhoneOS arm64, {final['routes']} routes.", flush=True)
    return archive, files[0], settings, final


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("command", choices=("request", "sign"))
    args = parser.parse_args()
    if args.command == "request":
        print(requested_mode())
        raise SystemExit(0)
    os.umask(0o077)
    try:
        with tempfile.TemporaryDirectory(dir=os.environ["RUNNER_TEMP"]) as tmp, ExitStack() as cleanup:
            sign(Path(tmp), cleanup)
        print("Temporary signing files and IPA removed. No upload.")
    except Exception:
        raise SystemExit("Signing checks failed. Private diagnostics suppressed.") from None
