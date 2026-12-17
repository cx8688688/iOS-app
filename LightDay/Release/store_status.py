import base64
import http.client
import json
import re
import subprocess
import time
from urllib.parse import quote


def encoded(data):
    return base64.urlsafe_b64encode(data).decode().rstrip("=")


def token(key, key_id, issuer, path):
    now = int(time.time())
    header = {"alg": "ES256", "kid": key_id, "typ": "JWT"}
    payload = {"iss": issuer, "iat": now, "exp": now + 900,
               "aud": "appstoreconnect-v1", "scope": ["GET " + path]}
    message = ".".join(encoded(json.dumps(part).encode()) for part in (header, payload))
    signer = """
import CryptoKit
import Foundation
let data = Array(FileHandle.standardInput.readDataToEndOfFile()).split(separator: 10, maxSplits: 1)
guard data.count == 2 else { exit(1) }
do {
    let key = try P256.Signing.PrivateKey(pemRepresentation: String(decoding: data[1], as: UTF8.self))
    let signature = try key.signature(for: Data(data[0]))
    FileHandle.standardOutput.write(signature.rawRepresentation)
} catch { exit(1) }
"""
    result = subprocess.run(["xcrun", "--sdk", "macosx", "swift", "-e", signer], capture_output=True,
                            input=message.encode() + b"\n" + key.read_bytes(), timeout=75)
    if result.returncode or len(result.stdout) != 64:
        raise SystemExit("Poise API signing failed. Check ASC_PRIVATE_KEY_BASE64.")
    return message + "." + encoded(result.stdout)


def read(path, bearer):
    conn = http.client.HTTPSConnection("api.appstoreconnect.apple.com", timeout=20)
    try:
        conn.request("GET", quote(path, safe="/?&=,"), headers={"Authorization": "Bearer " + bearer})
        response = conn.getresponse()
        if response.status != 200:
            raise SystemExit(f"Poise API read failed: HTTP {response.status}")
        return json.load(response)
    except (OSError, ValueError, http.client.HTTPException):
        raise SystemExit("Poise API read failed: transport or response format") from None
    finally:
        conn.close()


def check_before_upload(bundle, build, key, key_id, issuer):
    path = f"/v1/apps?filter[bundleId]={bundle}&fields[apps]=bundleId"
    apps = read(path, token(key, key_id, issuer, path))["data"]
    if (len(apps) != 1 or apps[0]["attributes"]["bundleId"] != bundle
            or not re.fullmatch("[0-9]+", apps[0]["id"])):
        raise SystemExit("Expected exactly one matching Poise app in App Store Connect.")
    path = (f"/v1/builds?filter[app]={apps[0]['id']}&filter[version]={build}"
            "&include=buildBetaDetail&fields[builds]=version,processingState,buildAudienceType,buildBetaDetail")
    bearer = token(key, key_id, issuer, path)
    if read(path, bearer)["data"]:
        raise SystemExit("Poise build already exists. No upload attempted.")
    return path, bearer


def report(status, attempts=16):
    for attempt in range(attempts):
        if attempt:
            time.sleep(20)
        try:
            result = read(*status)
            if not result["data"]:
                continue
            attrs = result["data"][0]["attributes"]
            state = attrs.get("processingState")
            if state not in ("PROCESSING", "VALID", "FAILED", "INVALID"):
                continue
            print(f"Poise processing: {state}", flush=True)
            if state == "PROCESSING":
                continue
            states = [item["attributes"].get("internalBuildState") for item in result.get("included", [])]
        except (SystemExit, LookupError, TypeError, AttributeError):
            break
        if state in ("FAILED", "INVALID"):
            raise SystemExit("Apple processing failed. Check App Store Connect before retrying.")
        if attrs.get("buildAudienceType") == "INTERNAL_ONLY":
            print("Poise audience: INTERNAL_ONLY")
        for internal in states:
            if internal in ("MISSING_EXPORT_COMPLIANCE", "IN_EXPORT_COMPLIANCE_REVIEW", "READY_FOR_BETA_TESTING",
                            "IN_BETA_TESTING", "EXPIRED", "PROCESSING_EXCEPTION"):
                print(f"Poise internal state: {internal}")
        return
    print("Poise processing not confirmed. Check App Store Connect before retrying.")
