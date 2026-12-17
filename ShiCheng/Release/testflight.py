import argparse
import base64
import http.client
import json
import os
import plistlib
import re
import subprocess
import tempfile
import time
from contextlib import ExitStack
from pathlib import Path
from urllib.parse import quote
from uuid import UUID

from signing import BUNDLE, SECRET_NAMES, decoded, make_archive, requested_mode, require


STORE_NAMES = ("ASC_PRIVATE_KEY_BASE64", "ASC_KEY_ID", "ASC_ISSUER_ID")
VERSION = "0.2.0"
BUILD = "2"
INTERNAL_STATES = {
    "MISSING_EXPORT_COMPLIANCE", "IN_EXPORT_COMPLIANCE_REVIEW", "READY_FOR_BETA_TESTING",
    "IN_BETA_TESTING", "EXPIRED", "PROCESSING_EXCEPTION", "PROCESSING", "READY_FOR_REVIEW",
}


def credentials(values):
    key_id = values["ASC_KEY_ID"].strip()
    require(re.fullmatch(r"[A-Z0-9]{10}", key_id), "Invalid key ID")
    issuer = values["ASC_ISSUER_ID"].strip().lower()
    try:
        require(str(UUID(issuer)) == issuer, "Invalid issuer ID")
    except ValueError:
        raise SystemExit("Invalid issuer ID") from None
    pem = decoded(values, "ASC_PRIVATE_KEY_BASE64")
    require(pem.startswith(b"-----BEGIN " + b"PRIVATE KEY-----") and pem.rstrip().endswith(b"-----END PRIVATE KEY-----"),
            "Invalid API key format")
    return key_id, issuer, pem


def encoded(value):
    return base64.urlsafe_b64encode(value).decode("ascii").rstrip("=")


def token(auth, path):
    key_id, issuer, pem = auth
    now = int(time.time())
    header = {"alg": "ES256", "kid": key_id, "typ": "JWT"}
    payload = {"iss": issuer, "iat": now, "exp": now + 300, "aud": "appstoreconnect-v1", "scope": ["GET " + path]}
    message = ".".join(encoded(json.dumps(part).encode()) for part in (header, payload))
    signer = """
import CryptoKit
import Foundation
let parts = Array(FileHandle.standardInput.readDataToEndOfFile()).split(separator: 10, maxSplits: 1)
guard parts.count == 2 else { exit(1) }
do {
    let key = try P256.Signing.PrivateKey(pemRepresentation: String(decoding: parts[1], as: UTF8.self))
    let signature = try key.signature(for: Data(parts[0]))
    FileHandle.standardOutput.write(signature.rawRepresentation)
} catch { exit(1) }
"""
    result = subprocess.run(["xcrun", "--sdk", "macosx", "swift", "-e", signer],
                            input=message.encode() + b"\n" + pem, capture_output=True, timeout=90)
    require(not result.returncode and len(result.stdout) == 64, "Apple read token signing failed")
    return message + "." + encoded(result.stdout)


def read(auth, path, label):
    bearer = token(auth, path)
    conn = http.client.HTTPSConnection("api.appstoreconnect.apple.com", timeout=25)
    try:
        conn.request("GET", quote(path, safe="/?&=,"), headers={"Authorization": "Bearer " + bearer})
        response = conn.getresponse()
        require(response.status == 200, f"Apple {label} check failed: HTTP {response.status}")
        data = json.load(response)
    except (OSError, ValueError, http.client.HTTPException):
        raise SystemExit(f"Apple {label} check failed: transport or response format") from None
    finally:
        conn.close()
    require(isinstance(data.get("data"), list) and not data.get("links", {}).get("next"),
            f"Apple {label} check incomplete")
    return data


def app_id(auth):
    path = f"/v1/apps?filter[bundleId]={BUNDLE}&fields[apps]=bundleId,name"
    apps = read(auth, path, "app")["data"]
    require(len(apps) == 1 and apps[0]["type"] == "apps" and re.fullmatch("[0-9]+", apps[0]["id"])
            and apps[0]["attributes"]["bundleId"] == BUNDLE and apps[0]["attributes"]["name"] == "拾城",
            "Expected one matching ShiCheng app")
    print("Apple verified the ShiCheng app name and exact bundle ID.", flush=True)
    return apps[0]["id"]


def check_distribution(auth, app):
    path = f"/v1/apps/{app}/betaGroups?fields[betaGroups]=isInternalGroup,hasAccessToAllBuilds&limit=200"
    groups = read(auth, path, "groups")["data"]
    internal = automatic = 0
    for group in groups:
        attrs = group["attributes"]
        require(group["type"] == "betaGroups" and type(attrs.get("isInternalGroup")) is bool,
                "Unconfirmed group type. Stop before upload.")
        if not attrs["isInternalGroup"]:
            continue
        internal += 1
        require(type(attrs.get("hasAccessToAllBuilds")) is bool, "Unconfirmed automatic distribution. Stop before upload.")
        if attrs["hasAccessToAllBuilds"]:
            automatic += 1
            identifier = group["id"]
            require(re.fullmatch("[A-Za-z0-9-]+", identifier), "Unexpected group ID")
            testers = read(auth, f"/v1/betaGroups/{identifier}/relationships/betaTesters?limit=200", "members")
            require(not testers["data"], "Automatic internal group has testers. Stop before upload.")
    print(f"Internal groups: {internal}. Automatic groups: {automatic}. Automatic recipients: 0.", flush=True)


def find_build(auth, app):
    path = (f"/v1/builds?filter[app]={app}&filter[version]={BUILD}&include=buildBetaDetail,preReleaseVersion"
            "&fields[builds]=version,processingState,buildAudienceType,buildBetaDetail,preReleaseVersion"
            "&fields[preReleaseVersions]=version,platform&fields[buildBetaDetails]=internalBuildState")
    result = read(auth, path, "builds")
    if not result["data"]:
        return None
    require(len(result["data"]) == 1, "Build number already used on multiple versions. Stop.")
    item = result["data"][0]
    attrs = item["attributes"]
    require(item["type"] == "builds" and attrs["version"] == BUILD, "Unexpected build response")
    included = {(entry["type"], entry["id"]): entry["attributes"] for entry in result.get("included", [])}
    relations = item.get("relationships", {})

    def related(name, kind):
        link = relations.get(name, {}).get("data")
        return included.get((kind, link["id"]), {}) if link and link["type"] == kind else {}

    train = related("preReleaseVersion", "preReleaseVersions")
    detail = related("buildBetaDetail", "buildBetaDetails")
    return attrs, train, detail.get("internalBuildState")


def preflight(auth, app):
    check_distribution(auth, app)
    require(find_build(auth, app) is None, "Build number already present. No upload attempted.")
    print(f"Build number {BUILD} is unused for ShiCheng.", flush=True)


def report(auth, app, attempts=25):
    for attempt in range(attempts):
        if attempt:
            time.sleep(20)
        result = find_build(auth, app)
        if result is None:
            continue
        attrs, train, internal = result
        state = attrs.get("processingState")
        require(state in ("PROCESSING", "VALID", "INVALID", "FAILED"), "Unknown processing state")
        print(f"Apple processing: {state}", flush=True)
        require(state not in ("INVALID", "FAILED"), "Apple processing failed. Do not re-upload.")
        if state == "PROCESSING":
            continue
        require(train.get("version") == VERSION and train.get("platform") == "IOS",
                "Unexpected build version or platform. Inspect before proceeding.")
        require(attrs.get("buildAudienceType") == "INTERNAL_ONLY", "Internal-only audience not confirmed")
        print(f"Apple verified iOS {VERSION} ({BUILD}), audience INTERNAL_ONLY.", flush=True)
        if internal in INTERNAL_STATES:
            print(f"Apple internal state: {internal}", flush=True)
            if internal != "PROCESSING":
                return
    raise SystemExit("Processing or internal state unconfirmed. Check status only. Do not re-upload.")


def submission_error(result):
    message = (result.stdout + b"\n" + result.stderr).decode("utf-8", "replace")
    codes = sorted(set(re.findall(r"\bITMS-9[0-9]{4}\b", message)))
    checks = (
        ("authentication", r"unauthorized|authentication|unauthenticated|invalid issuer|401\b|403\b"),
        ("permission", r"not authorized|permission|agreement|contract"),
        ("duplicate", r"redundant binary|previously uploaded|already been used|must be higher"),
        ("version", r"CFBundleShortVersionString|CFBundleVersion"),
        ("icon", r"app icon|appicon|CFBundleIcon|alpha channel"),
        ("signing", r"provisioning|certificate|entitlement"),
        ("privacy", r"privacy|purpose string|usage description"),
        ("bundle", r"invalid bundle|info\.plist|bundle identifier"),
        ("toolchain", r"unsupported xcode|unknown option|sdk version"),
        ("network", r"timed out|connection.*lost|network|service unavailable"),
    )
    return ", ".join(codes[:4] + [label for label, pattern in checks if re.search(pattern, message, re.I)]) or "unclassified"


def upload(auth, app, folder, cleanup, values):
    preflight(auth, app)
    archive, ipa, options, info = make_archive(folder, cleanup, values)
    require(info["bundle"] == BUNDLE and info["version"] == VERSION and info["build"] == BUILD,
            "Unexpected app version or build number")
    require(options["destination"] == "export" and options["method"] == "app-store-connect"
            and options["testFlightInternalTestingOnly"] is True and options["manageAppVersionAndBuildNumber"] is False
            and set(options["provisioningProfiles"]) == {BUNDLE}, "Internal-only export required")
    key_id, issuer, pem = auth
    key = folder / f"AuthKey_{key_id}.p8"
    key.write_bytes(pem)
    try:
        checked = subprocess.run(["xcrun", "altool", "--validate-app", "-f", ipa, "-t", "ios",
                                  "--apiKey", key_id, "--apiIssuer", issuer, "--output-format", "json"],
                                 env={**os.environ, "API_PRIVATE_KEYS_DIR": str(folder)}, capture_output=True)
        if checked.returncode:
            raise SystemExit("Apple validation failed before upload: " + submission_error(checked))
        print("Apple IPA validation succeeded.", flush=True)
        preflight(auth, app)
        settings = folder / "InternalUpload.plist"
        settings.write_bytes(plistlib.dumps({**options, "destination": "upload"}))
        print(f"Starting one internal-only upload: {BUNDLE} {VERSION} ({BUILD}).", flush=True)
        result = subprocess.run(["xcodebuild", "-exportArchive", "-archivePath", archive,
                                 "-exportPath", folder / "upload", "-exportOptionsPlist", settings,
                                 "-allowProvisioningUpdates", "-authenticationKeyPath", key,
                                 "-authenticationKeyID", key_id, "-authenticationKeyIssuerID", issuer],
                                capture_output=True)
        if result.returncode:
            raise SystemExit("Upload response requires a status check. No retry: " + submission_error(result))
        print("Xcode upload succeeded. Waiting for Apple processing.", flush=True)
    finally:
        key.unlink(missing_ok=True)


def run(mode):
    secrets = {key: os.environ.pop(key, "") for key in STORE_NAMES}
    signing = {key: os.environ.pop(key, "") for key in SECRET_NAMES}
    require(mode in ("status", "upload-internal") and requested_mode() == mode,
            "An explicit matching owner request is required")
    auth = credentials(secrets)
    app = app_id(auth)
    if mode == "status":
        print("Read-only Apple status. No upload.", flush=True)
        check_distribution(auth, app)
        if find_build(auth, app) is None:
            print(f"Build number {BUILD} is unused for ShiCheng.")
        else:
            report(auth, app)
        return
    with tempfile.TemporaryDirectory(dir=os.environ["RUNNER_TEMP"]) as tmp, ExitStack() as cleanup:
        upload(auth, app, Path(tmp), cleanup, signing)
    print("Temporary signing and upload files removed.", flush=True)
    report(auth, app)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("mode", choices=("status", "upload-internal"))
    os.umask(0o077)
    try:
        run(parser.parse_args().mode)
    except Exception:
        raise SystemExit("TestFlight check interrupted. Private diagnostics suppressed. Check status before any retry.") from None
