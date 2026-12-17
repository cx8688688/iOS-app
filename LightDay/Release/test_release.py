import hashlib
import io
import json
import os
import subprocess
import sys
import tempfile
import unittest
from contextlib import redirect_stdout
from datetime import datetime, timedelta, timezone
from pathlib import Path
from unittest.mock import patch

import testflight as release
import store_status


class ReleaseTests(unittest.TestCase):
    def setUp(self):
        self.env = {
            "GITHUB_EVENT_NAME": "push", "GITHUB_REPOSITORY": "cx8688688/iOS-app",
            "GITHUB_REF": "refs/heads/codex/lightday-ios", "GITHUB_RUN_ATTEMPT": "1",
            "GITHUB_ACTOR": "cx8688688", "GITHUB_TRIGGERING_ACTOR": "cx8688688",
            "BEFORE_SHA": "a" * 40, "FORCED_PUSH": "false",
        }
        self.team = "TESTTEAM01"
        self.profile = {
            "UUID": "11111111-1111-4111-8111-111111111111", "TeamIdentifier": [self.team],
            "ExpirationDate": datetime.now(timezone.utc) + timedelta(days=1),
            "Platform": ["iOS"], "DeveloperCertificates": [b"test-certificate"],
            "Entitlements": {
                "beta-reports-active": True, "get-task-allow": False, release.HEALTHKIT: True,
                "application-identifier": self.team + "." + release.BUNDLE,
                "com.apple.developer.team-identifier": self.team,
            },
        }

    def test_only_owner_request_on_poise_branch(self):
        for mode in ["verify", "sign", "upload-internal"]:
            self.assertEqual(release.request_mode(mode, self.env, "a" * 40, [release.REQUEST]), mode)
        for key in self.env:
            with self.subTest(key=key):
                env = dict(self.env)
                del env[key]
                self.assertEqual(release.request_mode("upload-internal", env, "a" * 40, [release.REQUEST]), "verify")
        with self.assertRaises(SystemExit):
            release.request_mode("upload", self.env, "a" * 40, [release.REQUEST])

    def test_no_stale_request_or_rerun(self):
        for changed in [[], ["LightDay/project.yml"], [release.REQUEST, "LightDay/App/a.swift"]]:
            self.assertEqual(release.request_mode("upload-internal", self.env, "a" * 40, changed), "verify")
        for key, value in [("FORCED_PUSH", "true"), ("GITHUB_RUN_ATTEMPT", "2"),
                           ("GITHUB_REF", "refs/tags/codex/lightday-ios"), ("BEFORE_SHA", "b" * 40)]:
            env = {**self.env, key: value}
            self.assertEqual(release.request_mode("sign", env, "a" * 40, [release.REQUEST]), "verify")

    @patch.object(release, "requested_mode", return_value="verify")
    @patch.dict(os.environ, {"GITHUB_RUN_NUMBER": "1"}, clear=True)
    def test_direct_signing_cannot_skip_request(self, _):
        with self.assertRaisesRegex(SystemExit, "explicit Poise release request"):
            release.build_app("sign", None, None)

    def test_profile_for_poise(self):
        team, uuid, identities = release.profile_data(self.profile)
        self.assertEqual((team, uuid), (self.team, self.profile["UUID"]))
        self.assertEqual(identities, {hashlib.sha1(b"test-certificate").hexdigest().upper()})

    def test_profile_uuid_keeps_issued_case_and_format(self):
        issued = "01a23BC4-d012-4bb0-86f7-11111111abcd"
        for value in [issued, issued.lower(), issued.upper()]:
            with self.subTest(value=value):
                self.assertEqual(release.profile_data({**self.profile, "UUID": value})[1], value)
        for value in [None, "../" + issued, "{" + issued + "}", issued.replace("-", "")]:
            with self.subTest(value=value), self.assertRaisesRegex(SystemExit, "UUID"):
                release.profile_data({**self.profile, "UUID": value})

    def test_wrong_distribution_profile(self):
        for key, value in [("ProvisionsAllDevices", True), ("ProvisionedDevices", []), ("Platform", ["watchOS"]),
                           ("ExpirationDate", datetime.now(timezone.utc) - timedelta(days=1))]:
            with self.subTest(key=key), self.assertRaises(SystemExit):
                release.profile_data({**self.profile, key: value})
        for key, value in [(release.HEALTHKIT, False), ("get-task-allow", True), ("beta-reports-active", False),
                           ("com.apple.developer.team-identifier", "OTHERTEAM1"),
                           ("application-identifier", self.team + ".com.example.other"),
                           ("application-identifier", self.team + ".*")]:
            rights = {**self.profile["Entitlements"], key: value}
            with self.subTest(key=key), self.assertRaises(SystemExit):
                release.profile_data({**self.profile, "Entitlements": rights})

    def test_export_is_separate_from_internal_upload(self):
        for mode, target in [("sign", "export"), ("upload-internal", "upload")]:
            options = release.export_options(mode, self.team, self.profile["UUID"], "test")
            self.assertEqual(options["destination"], target)
            self.assertTrue(options["testFlightInternalTestingOnly"])
            self.assertFalse(options["manageAppVersionAndBuildNumber"])
            self.assertEqual(options["provisioningProfiles"], {release.BUNDLE: self.profile["UUID"]})
        with self.assertRaises(SystemExit):
            release.export_options("verify", self.team, self.profile["UUID"], "test")

    def test_signed_export_requires_verified_healthkit_xml(self):
        xml = release.plistlib.dumps({release.HEALTHKIT: True})
        app = Path("LightDay.app")
        env = {"GITHUB_RUN_NUMBER": "1", **dict.fromkeys(release.SIGNING, "example")}
        with release.ExitStack() as stack:
            simulated = stack.enter_context(patch.object(os, "environ", env.copy()))
            stack.enter_context(patch.object(release, "requested_mode", return_value="sign"))
            stack.enter_context(patch.object(Path, "read_bytes", return_value=xml))
            run = stack.enter_context(patch.object(release.subprocess, "run"))
            run.return_value.stdout = b"app-store-connect testFlightInternalTestingOnly -authenticationKeyPath"
            profile = (self.team, self.profile["UUID"], {"example"})
            stack.enter_context(patch.object(release, "install_profile", return_value=profile))
            stack.enter_context(patch.object(release, "install_identity", return_value="example"))
            stack.enter_context(patch.object(release, "check_archive", return_value=app))
            private = stack.enter_context(patch.object(release, "private_run"))
            export = stack.enter_context(patch.object(release, "export_archive"))
            stack.enter_context(patch("builtins.print"))
            private.side_effect = [b"", b"", xml]
            release.build_app("sign", Path("."), stack)
            self.assertTrue(all(name not in simulated for name in release.SIGNING))
            calls = [c.args[1:] for c in private.call_args_list if c.args[1] == "codesign"]
            self.assertEqual(calls, [("codesign", "--verify", "--strict", app),
                                     ("codesign", "--display", "--entitlements", "-", "--xml", app)])
            export.assert_called_once()
            self.assertEqual(export.call_args.args[1]["destination"], "export")
            export.reset_mock()
            for raw, message in [(b"[Dict]\n[Key] com.apple.developer.healthkit", "Invalid signed entitlements"),
                                 (b'<?xml version="1.0"?><plist>', "Invalid signed entitlements"),
                                 (release.plistlib.dumps([]), "Invalid signed entitlements"),
                                 (release.plistlib.dumps({release.HEALTHKIT: False}), "Missing signed HealthKit")]:
                simulated.update(env)
                private.side_effect = [b"", b"", raw]
                with self.assertRaisesRegex(SystemExit, message):
                    release.build_app("sign", Path("."), stack)
                export.assert_not_called()

    @patch.dict(os.environ, {"GITHUB_RUN_NUMBER": "9"}, clear=True)
    @patch.object(store_status, "check_before_upload", return_value=("status", "redacted"))
    @patch.object(store_status, "report")
    @patch.object(release, "validate_ipa")
    def test_failed_upload_shows_safe_reason_only(self, validate, report, check):
        key_id = "A123456789"
        values = {"ASC_KEY_ID": key_id, "ASC_ISSUER_ID": self.profile["UUID"],
                  "ASC_PRIVATE_KEY_BASE64": release.base64.b64encode(b"-----BEGIN " + b"PRIVATE KEY-----\nsynthetic").decode()}
        options = release.export_options("upload-internal", self.team, self.profile["UUID"], "test")
        output = io.StringIO()
        with tempfile.TemporaryDirectory() as folder, patch.object(release.subprocess, "run") as run, redirect_stdout(output):
            run.return_value = subprocess.CompletedProcess([], 1, b"", b"Asset validation failed ITMS-90717 private_example")
            with self.assertRaises(SystemExit) as failure:
                release.export_archive(Path(folder) / "Poise.xcarchive", options, values)
        self.assertIn("ITMS-90717", str(failure.exception))
        check.assert_called_once()
        validate.assert_called_once()
        report.assert_called_once_with(("status", "redacted"), attempts=1)
        run.assert_called_once()
        for secret in (key_id, self.profile["UUID"], "private_example", values["ASC_PRIVATE_KEY_BASE64"]):
            self.assertNotIn(secret, str(failure.exception) + output.getvalue())

    def test_validation_identifies_bundle_fields_without_response_text(self):
        message = b"Asset validation failed: Missing Info.plist value. CFBundleIconName private_example (code: 90713)"
        issue = release.upload_error(message)
        self.assertIn("CFBundleIconName", issue)
        self.assertIn("90713", issue)
        self.assertNotIn("private_example", issue)
        self.assertNotIn("91234", release.upload_error(b"synthetic value 91234"))
        self.assertNotIn("private_example", release.upload_error(b"unexpected private_example"))

    @patch.object(release.subprocess, "run")
    def test_validation_uses_local_export_and_cannot_upload(self, run):
        options = release.export_options("upload-internal", self.team, self.profile["UUID"], "test")
        with tempfile.TemporaryDirectory() as directory, redirect_stdout(io.StringIO()):
            root = Path(directory)
            archive = root / "Poise.xcarchive"
            def simulate(command, **kwargs):
                if command[0] == "xcodebuild":
                    plist = command[command.index("-exportOptionsPlist") + 1]
                    export = release.plistlib.loads(plist.read_bytes())
                    self.assertEqual(export["destination"], "export")
                    self.assertTrue(export["testFlightInternalTestingOnly"])
                    output = command[command.index("-exportPath") + 1]
                    output.mkdir()
                    (output / "test.ipa").touch()
                    return subprocess.CompletedProcess([], 0, b"", b"")
                self.assertIn("--validate-app", command)
                self.assertNotIn("--upload-app", command)
                self.assertEqual(kwargs["env"]["API_PRIVATE_KEYS_DIR"], str(root))
                return subprocess.CompletedProcess([], 1, b"", b"ITMS-90717 invalid icon example_private")
            run.side_effect = simulate
            with self.assertRaisesRegex(SystemExit, "ITMS-90717") as failure:
                release.validate_ipa(archive, options, "A123456789", self.profile["UUID"])
            self.assertEqual(run.call_count, 2)
            self.assertNotIn("example_private", str(failure.exception))
            self.assertEqual(options["destination"], "upload")

    @patch.object(store_status, "token", return_value="redacted")
    @patch.object(store_status, "read")
    def test_upload_checks_only_poise_and_current_number(self, read, token):
        apps = {"data": [{"id": "123", "attributes": {"bundleId": release.BUNDLE}}]}
        args = (release.BUNDLE, "9", None, None, None)
        read.side_effect = [apps, {"data": []}]
        path, _ = store_status.check_before_upload(*args)
        self.assertIn("filter[bundleId]=" + release.BUNDLE, read.call_args_list[0].args[0])
        self.assertIn("filter[app]=123&filter[version]=9", path)
        self.assertEqual([c.args[3] for c in token.call_args_list], [c.args[0] for c in read.call_args_list])
        read.side_effect = [apps, {"data": [{"id": "1234"}]}]
        with self.assertRaisesRegex(SystemExit, "already exists"):
            store_status.check_before_upload(*args)
        for result in [[], [{"id": "123", "attributes": {"bundleId": "com.example.other"}}]]:
            read.side_effect = [{"data": result}]
            with self.assertRaisesRegex(SystemExit, "matching Poise"):
                store_status.check_before_upload(*args)

    @patch.object(store_status.time, "sleep")
    @patch.object(store_status, "read")
    def test_processing_status_is_filtered_and_does_not_resubmit(self, read, sleep):
        output = io.StringIO()
        read.side_effect = [{"data": []}, {"data": [{"attributes": {"processingState": "PROCESSING"}}]},
                            {"data": [{"attributes": {"processingState": "VALID", "buildAudienceType": "INTERNAL_ONLY"}}],
                             "included": [{"attributes": {"internalBuildState": "MISSING_EXPORT_COMPLIANCE"}}]},
                            SystemExit("private_example")]
        with redirect_stdout(output):
            store_status.report(("url", "redacted"), attempts=3)
            store_status.report(("url", "redacted"), attempts=1)
        self.assertEqual(sleep.call_count, 2)
        for expected in ("VALID", "INTERNAL_ONLY", "MISSING_EXPORT_COMPLIANCE", "not confirmed"):
            self.assertIn(expected, output.getvalue())
        self.assertNotIn("private_example", output.getvalue())
        read.side_effect = [{"data": [{"attributes": {"processingState": "INVALID"}}]}]
        with redirect_stdout(output), self.assertRaisesRegex(SystemExit, "Apple processing failed"):
            store_status.report(("url", "redacted"))

    @patch.object(store_status.http.client, "HTTPSConnection")
    def test_api_redirects_and_errors_do_not_forward_credentials(self, connection):
        for code in (302, 401, 403, 429, 500):
            client = connection.return_value
            client.reset_mock()
            client.getresponse.return_value.status = code
            with self.assertRaisesRegex(SystemExit, f"HTTP {code}$"):
                store_status.read("/v1/apps?filter[bundleId]=" + release.BUNDLE, "redacted")
            self.assertEqual(connection.call_args.args[0], "api.appstoreconnect.apple.com")
            client.request.assert_called_once()
            self.assertEqual(client.request.call_args.args[0], "GET")
            client.close.assert_called_once()

    @patch.object(store_status.subprocess, "run")
    def test_apple_token_scope_only_allows_its_query(self, run):
        path = "/v1/apps?filter[bundleId]=" + release.BUNDLE
        run.return_value = subprocess.CompletedProcess([], 0, b"s" * 64, b"")
        with patch.object(Path, "read_bytes", return_value=b"synthetic-private"):
            token = store_status.token(Path("fake"), "A123456789", self.profile["UUID"], path)
        claims = json.loads(release.base64.urlsafe_b64decode(token.split(".")[1] + "=="))
        self.assertEqual(claims["scope"], ["GET " + path])
        self.assertEqual(claims["aud"], "appstoreconnect-v1")
        self.assertLessEqual(claims["exp"] - claims["iat"], 1200)
        self.assertNotIn("synthetic-private", str(run.call_args.args))

    @unittest.skipUnless(sys.platform == "darwin", "requires Xcode CryptoKit")
    def test_apple_token_with_ephemeral_p256_key(self):
        with tempfile.TemporaryDirectory() as directory:
            key = Path(directory) / "test.p8"
            subprocess.run(["openssl", "genpkey", "-algorithm", "EC", "-pkeyopt", "ec_paramgen_curve:prime256v1",
                            "-out", key], capture_output=True, check=True)
            token = store_status.token(key, "A123456789", self.profile["UUID"], "/v1/apps?filter[bundleId]=" + release.BUNDLE)
            self.assertEqual(len(token.split(".")[2]), 86)

    def test_archive_identity_and_privacy(self):
        info = {
            "CFBundleIdentifier": release.BUNDLE, "CFBundleDisplayName": "Poise", "CFBundleVersion": "7",
            "CFBundleSupportedPlatforms": ["iPhoneOS"], "UIDeviceFamily": [1], "CFBundleExecutable": "LightDay",
            "CFBundleShortVersionString": "1.0.0", "NSCameraUsageDescription": "Camera",
            "NSHealthShareUsageDescription": "Read active energy",
            "NSHealthUpdateUsageDescription": "Poise does not write health data.",
        }
        privacy = release.plistlib.loads((Path(__file__).resolve().parents[1] / "App/PrivacyInfo.xcprivacy").read_bytes())
        release.check_app(info, privacy, "7")
        with self.assertRaisesRegex(SystemExit, "NSHealthUpdateUsageDescription"):
            release.check_app({**info, "NSHealthUpdateUsageDescription": "  "}, privacy, "7")
        with self.assertRaisesRegex(SystemExit, "UIDeviceFamily"):
            release.check_app({**info, "UIDeviceFamily": [1, 2]}, privacy, "7")
        for key in info:
            with self.subTest(key=key), self.assertRaises(SystemExit):
                release.check_app({**info, key: ""}, privacy, "7")
        for key, value in [("NSPrivacyTracking", True), ("NSPrivacyAccessedAPITypes", [])]:
            with self.assertRaises(SystemExit):
                release.check_app(info, {**privacy, key: value}, "7")
