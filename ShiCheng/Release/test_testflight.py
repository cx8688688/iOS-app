import base64
import io
import json
import os
import plistlib
import subprocess
import tempfile
import unittest
from contextlib import redirect_stdout
from pathlib import Path
from unittest.mock import patch

import testflight as tf


AUTH = ("SAMPLE1234", "11111111-2222-4333-8444-555555555555", b"synthetic")
APP = {"type": "apps", "id": "123", "attributes": {"bundleId": tf.BUNDLE, "name": "拾城"}}
GROUP = {"type": "betaGroups", "id": "group-1", "attributes": {"isInternalGroup": True, "hasAccessToAllBuilds": True}}
EMPTY = {"data": []}


def store_result(state="VALID", audience="INTERNAL_ONLY", internal="READY_FOR_BETA_TESTING"):
    train = {"type": "preReleaseVersions", "id": "version-1"}
    detail = {"type": "buildBetaDetails", "id": "detail-1"}
    return {
        "data": [{"type": "builds", "attributes": {"version": tf.BUILD, "processingState": state,
                                                   "buildAudienceType": audience},
                  "relationships": {"buildBetaDetail": {"data": detail}, "preReleaseVersion": {"data": train}}}],
        "included": [{"type": "buildBetaDetails", "id": "unrelated", "attributes": {"internalBuildState": "EXPIRED"}},
                     {**train, "attributes": {"platform": "IOS", "version": tf.VERSION}},
                     {**detail, "attributes": {"internalBuildState": internal}}],
    }


class IsolatedTests(unittest.TestCase):
    def setUp(self):
        output = redirect_stdout(io.StringIO())
        output.__enter__()
        self.addCleanup(output.__exit__, None, None, None)


class StoreTests(IsolatedTests):
    def test_internal_build_matches_project_and_spec(self):
        root = Path(__file__).resolve().parents[1]
        spec = (root / "project.yml").read_text(encoding="utf-8")
        project = (root / "ShiCheng.xcodeproj/project.pbxproj").read_text(encoding="utf-8")
        for key, value in (("MARKETING_VERSION", tf.VERSION), ("CURRENT_PROJECT_VERSION", tf.BUILD)):
            with self.subTest(setting=key):
                self.assertIn(f'{key}: "{value}"', spec)
                values = {line.split("=", 1)[1].strip().rstrip(";").strip('"')
                          for line in project.splitlines() if line.lstrip().startswith(key + " =")}
                self.assertEqual(values, {value})

    def test_credentials_and_get_scope(self):
        pem = b"-----BEGIN " + b"PRIVATE KEY-----\nfixture\n-----END PRIVATE KEY-----"
        values = dict(zip(tf.STORE_NAMES, [base64.b64encode(pem).decode(), *AUTH[:2]]))
        self.assertEqual(tf.credentials(values.copy()), (*AUTH[:2], pem))
        for key in tf.STORE_NAMES:
            with self.assertRaises(SystemExit):
                tf.credentials({**values, key: "../invalid"})
        path = "/v1/apps?filter[bundleId]=" + tf.BUNDLE
        with patch("testflight.subprocess.run", return_value=subprocess.CompletedProcess([], 0, b"a" * 64)) as sign:
            jwt = tf.token(AUTH, path)
        payload = json.loads(base64.urlsafe_b64decode(jwt.split(".")[1] + "=="))
        self.assertEqual(payload["scope"], ["GET " + path])
        self.assertEqual(payload["exp"] - payload["iat"], 300)
        self.assertNotIn(AUTH[2].decode(), str(sign.call_args.args))
        self.assertTrue(sign.call_args.kwargs["input"].endswith(AUTH[2]))

    @patch("testflight.token", return_value="unprinted")
    @patch("testflight.http.client.HTTPSConnection")
    def test_only_get_and_no_private_failure_details(self, connection, _):
        conn = connection.return_value
        response = conn.getresponse.return_value
        response.status = 401
        with self.assertRaisesRegex(SystemExit, "app check failed: HTTP 401") as error:
            tf.app_id(AUTH)
        self.assertNotIn("unprinted", str(error.exception))
        connection.assert_called_once_with("api.appstoreconnect.apple.com", timeout=25)
        self.assertEqual(conn.request.call_args.args[0], "GET")
        self.assertIn("filter%5BbundleId%5D=com.chenghao.shicheng", conn.request.call_args.args[1])
        response.status = 200
        response.read.return_value = b'{"data":[],"links":{"next":"ignored"}}'
        with self.assertRaisesRegex(SystemExit, "incomplete"):
            tf.check_distribution(AUTH, "123")

    @patch("testflight.read")
    def test_only_exact_app_record(self, read):
        for records in ([], [APP, APP], [{**APP, "id": "../bad"}],
                        [{**APP, "attributes": {"name": "Other", "bundleId": tf.BUNDLE}}],
                        [{**APP, "attributes": {"name": "拾城", "bundleId": "other.app"}}]):
            read.return_value = {"data": records}
            with self.assertRaisesRegex(SystemExit, "matching"):
                tf.app_id(AUTH)
        read.return_value = {"data": [APP]}
        self.assertEqual(tf.app_id(AUTH), "123")

    @patch("testflight.read")
    def test_automatic_distribution_and_unknown_status_block(self, read):
        for attrs in ({}, {"isInternalGroup": True}, {"isInternalGroup": True, "hasAccessToAllBuilds": None}):
            read.return_value = {"data": [{**GROUP, "attributes": attrs}]}
            with self.assertRaisesRegex(SystemExit, "Stop before upload"):
                tf.check_distribution(AUTH, "123")
        read.side_effect = [{"data": [GROUP]}, {"data": [{"type": "betaTesters", "id": "private"}]}]
        with self.assertRaisesRegex(SystemExit, "Automatic internal group"):
            tf.check_distribution(AUTH, "123")
        self.assertEqual(read.call_args.args[1], "/v1/betaGroups/group-1/relationships/betaTesters?limit=200")
        manual = {**GROUP, "attributes": {"isInternalGroup": True, "hasAccessToAllBuilds": False}}
        read.side_effect = [{"data": [manual, GROUP]}, EMPTY]
        tf.check_distribution(AUTH, "123")

    @patch("testflight.app_id", return_value="123")
    @patch("testflight.credentials", return_value=AUTH)
    @patch("testflight.requested_mode", return_value="status")
    @patch("testflight.read", side_effect=[EMPTY, EMPTY])
    @patch("testflight.upload")
    def test_status_cannot_upload(self, upload, read, *_):
        with patch.object(os, "environ", dict.fromkeys(tf.STORE_NAMES + tf.SECRET_NAMES, "synthetic")):
            tf.run("status")
            self.assertFalse(set(os.environ) & set(tf.STORE_NAMES + tf.SECRET_NAMES))
            with self.assertRaisesRegex(SystemExit, "matching owner"):
                tf.run("upload-internal")
        self.assertEqual(read.call_count, 2)
        upload.assert_not_called()

    @patch("testflight.time.sleep")
    @patch("testflight.read")
    def test_processing_requires_exact_version_audience_and_linked_state(self, read, delay):
        read.side_effect = [EMPTY, store_result("PROCESSING"), store_result(internal="MISSING_EXPORT_COMPLIANCE")]
        output = io.StringIO()
        with redirect_stdout(output):
            tf.report(AUTH, "123", attempts=3)
        self.assertEqual(delay.call_count, 2)
        self.assertIn("MISSING_EXPORT_COMPLIANCE", output.getvalue())
        self.assertNotIn("EXPIRED", output.getvalue())
        wrong = store_result()
        wrong["included"][1]["attributes"]["version"] = "9.9.9"
        for payload in (EMPTY, wrong, store_result("FAILED"), store_result("INVALID"),
                        store_result(audience="APP_STORE_ELIGIBLE"), store_result(internal="UNKNOWN")):
            read.side_effect = [payload]
            with self.assertRaises(SystemExit):
                tf.report(AUTH, "123", attempts=1)


class UploadTests(IsolatedTests):
    def setUp(self):
        super().setUp()
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)
        self.options = {"destination": "export", "method": "app-store-connect", "testFlightInternalTestingOnly": True,
                        "manageAppVersionAndBuildNumber": False, "provisioningProfiles": {tf.BUNDLE: "test"}}
        self.info = {"bundle": tf.BUNDLE, "version": tf.VERSION, "build": tf.BUILD}
        archive = (self.root / "archive", self.root / "package.ipa", self.options, self.info)
        for name, target in (("archive", "make_archive"), ("read", "read"), ("command", "subprocess.run")):
            replacement = patch("testflight." + target)
            setattr(self, name, replacement.start())
            self.addCleanup(replacement.stop)
        self.archive.return_value = archive
        self.good = subprocess.CompletedProcess([], 0, b"", b"")
        self.bad = subprocess.CompletedProcess([], 1, b"private-stdout", b"private-stderr ITMS-90000")

    def submit(self):
        try:
            tf.upload(AUTH, "123", self.root, None, {})
        finally:
            self.assertEqual(list(self.root.glob("*.p8")), [])

    def test_duplicate_fails_before_archive_and_again_before_transfer(self):
        self.read.side_effect = [EMPTY, store_result()]
        with self.assertRaisesRegex(SystemExit, "already present"):
            self.submit()
        self.command.assert_not_called()
        self.archive.assert_not_called()
        self.read.side_effect = [EMPTY, EMPTY, EMPTY, store_result()]
        self.command.return_value = self.good
        with self.assertRaisesRegex(SystemExit, "already present"):
            self.submit()
        self.assertEqual(self.command.call_count, 1)
        self.assertIn("--validate-app", self.command.call_args.args[0])

    def test_automatic_distribution_change_and_failed_validation_stop_upload(self):
        self.read.side_effect = [EMPTY, EMPTY, {"data": [GROUP]}, {"data": [{}]}]
        self.command.return_value = self.good
        with self.assertRaisesRegex(SystemExit, "Automatic internal"):
            self.submit()
        self.read.side_effect = [EMPTY, EMPTY]
        self.command.return_value = self.bad
        with self.assertRaisesRegex(SystemExit, "validation failed before upload") as error:
            self.submit()
        self.assertNotIn("private-", str(error.exception))
        self.assertTrue(all("--validate-app" in call.args[0] for call in self.command.call_args_list))

    def test_only_exact_metadata_and_internal_option(self):
        self.read.return_value = EMPTY
        for mapping, key, bad in ((self.info, "version", "other"), (self.info, "build", "20"),
                                  (self.info, "bundle", "test"), (self.options, "testFlightInternalTestingOnly", False),
                                  (self.options, "manageAppVersionAndBuildNumber", True),
                                  (self.options, "provisioningProfiles", {"other": "bad"})):
            with patch.dict(mapping, {key: bad}), self.assertRaises(SystemExit):
                self.submit()
        self.command.assert_not_called()

    def test_only_one_upload_even_if_response_fails(self):
        self.read.return_value = EMPTY
        for result in (self.good, self.bad):
            self.command.reset_mock()
            self.command.side_effect = [self.good, result]
            if result.returncode:
                with self.assertRaisesRegex(SystemExit, "No retry") as error:
                    self.submit()
                self.assertNotIn("private-", str(error.exception))
            else:
                self.submit()
            validate, upload = self.command.call_args_list
            self.assertIn("--validate-app", validate.args[0])
            self.assertEqual(upload.args[0][:2], ["xcodebuild", "-exportArchive"])
            self.assertTrue(upload.kwargs["capture_output"])
            options = plistlib.loads((self.root / "InternalUpload.plist").read_bytes())
            self.assertEqual(options["destination"], "upload")
            self.assertIs(options["testFlightInternalTestingOnly"], True)
            self.assertIs(options["manageAppVersionAndBuildNumber"], False)


if __name__ == "__main__":
    unittest.main()
