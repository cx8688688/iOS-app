import base64
import os
import plistlib
import tempfile
import unittest
from contextlib import ExitStack
from datetime import datetime
from pathlib import Path
from unittest.mock import patch

import testflight as tf


OWNER = {
    "GITHUB_EVENT_NAME": "workflow_dispatch",
    "GITHUB_REPOSITORY": "cx8688688/iOS-app",
    "GITHUB_REF": "refs/heads/native/ios-app",
    "GITHUB_ACTOR": "cx8688688",
    "GITHUB_TRIGGERING_ACTOR": "cx8688688",
    "GITHUB_RUN_ATTEMPT": "1",
    "GITHUB_RUN_NUMBER": "42",
}


class SigningTests(unittest.TestCase):
    @patch("testflight.subprocess.run")
    def test_xcode_errors_only_expose_known_categories_and_targets(self, run):
        run.return_value.returncode = 65
        run.return_value.stdout = (
            b"error: Provisioning profile 'private name' has app ID 'private.id', "
            b"which does not match the bundle ID 'another.id'. (in target 'TrainLogWatch' from project 'TrainLog')"
        )
        run.return_value.stderr = b"error: No signing certificate for team 'SENSITIVE1' (in target 'TrainLog' from project 'TrainLog')"
        with self.assertRaises(SystemExit) as error:
            tf.private_run("Archive failed", "xcodebuild", "archive")
        self.assertEqual(str(error.exception),
                         "Archive failed (Xcode 65) TrainLogWatch: bundle ID mismatch | TrainLog: missing signing certificate")

    @patch("testflight.subprocess.run")
    def test_unrecognized_errors_and_non_xcode_output_remain_private(self, run):
        run.return_value.returncode = 1
        run.return_value.stdout = b"password and private metadata"
        run.return_value.stderr = b"error: unknown failure (in target 'untrusted name')\n::warning::hidden"
        with self.assertRaisesRegex(SystemExit, r"^Archive failed \(Xcode 1\)$"):
            tf.private_run("Archive failed", "xcodebuild", "archive")
        run.return_value.stderr = b"error: No signing certificate for team SENSITIVE1"
        with self.assertRaisesRegex(SystemExit, "^Keychain failed$"):
            tf.private_run("Keychain failed", "security", "import")

    def test_owner_dispatch_only(self):
        for mode in ("sign", "upload-internal"):
            tf.check_request(mode, OWNER)
            for key in ("GITHUB_EVENT_NAME", "GITHUB_REPOSITORY", "GITHUB_REF", "GITHUB_ACTOR", "GITHUB_TRIGGERING_ACTOR"):
                with self.subTest(mode=mode, key=key), self.assertRaises(SystemExit):
                    tf.check_request(mode, {**OWNER, key: "other"})

    def test_repeated_upload_and_unknown_mode_rejected(self):
        with self.assertRaises(SystemExit):
            tf.check_request("upload-internal", {**OWNER, "GITHUB_RUN_ATTEMPT": "2"})
        with self.assertRaises(SystemExit):
            tf.check_request("upload", OWNER)
        with self.assertRaises(SystemExit):
            tf.export_options("verify", "", {}, "")

    @patch("builtins.print")
    def test_verify_archives_without_signing_or_export(self, _print):
        with tempfile.TemporaryDirectory() as temp, ExitStack() as stack:
            stack.enter_context(patch.dict(os.environ, {"GITHUB_RUN_NUMBER": "42"}, clear=True))
            run = stack.enter_context(patch.object(tf.subprocess, "run"))
            run.return_value.stdout = b"app-store-connect testFlightInternalTestingOnly -authenticationKeyPath"
            stack.enter_context(patch.object(tf, "check_settings"))
            stack.enter_context(patch.object(tf, "check_app"))
            private = stack.enter_context(patch.object(tf, "private_run"))
            export = stack.enter_context(patch.object(tf, "export_archive"))
            tf.build_app("verify", Path(temp), stack)
            command = run.call_args.args[0]
            for value in ("archive", "generic/platform=iOS", "Release", "CURRENT_PROJECT_VERSION=42",
                          "CODE_SIGNING_ALLOWED=NO", "CODE_SIGNING_REQUIRED=NO"):
                self.assertIn(value, command)
            self.assertNotIn("-xcconfig", command)
            private.assert_not_called()
            export.assert_not_called()

    def test_missing_secrets_stop_before_subprocess(self):
        with patch.dict(os.environ, OWNER, clear=True), patch.object(tf.subprocess, "run") as run:
            with self.assertRaisesRegex(SystemExit, "P12_BASE64"), ExitStack() as stack:
                tf.build_app("sign", Path("."), stack)
            run.assert_not_called()

    def test_invalid_upload_inputs_stop_before_xcode(self):
        env = {**OWNER, **dict.fromkeys(tf.SIGNING, "test"), "ASC_KEY_ID": "EXAMPLE123",
               "ASC_ISSUER_ID": "12345678-abcd-4123-aaaa-123456789012",
               "ASC_PRIVATE_KEY_BASE64": base64.b64encode(b"-----BEGIN PRIVATE KEY-----\nfixture\n-----END PRIVATE KEY-----").decode()}
        for name, bad in (("ASC_ISSUER_ID", "not-a-uuid"), ("ASC_ISSUER_ID", "EXAMPLE123"),
                          ("ASC_KEY_ID", "invalid"), ("ASC_PRIVATE_KEY_BASE64", "bm8=")):
            with self.subTest(name=name), patch.dict(os.environ, {**env, name: bad}, clear=True), ExitStack() as stack:
                run = stack.enter_context(patch.object(tf.subprocess, "run"))
                with self.assertRaisesRegex(SystemExit, f"^Invalid {name}"):
                    tf.build_app("upload-internal", Path("."), stack)
                run.assert_not_called()

    @patch("builtins.print")
    def test_internal_export_uses_only_validated_credentials_once(self, _print):
        key = b"-----BEGIN PRIVATE KEY-----\nfixture\n-----END PRIVATE KEY-----\n"
        values = {"ASC_KEY_ID": "EXAMPLE123", "ASC_ISSUER_ID": "12345678-abcd-4123-aaaa-123456789012",
                  "ASC_PRIVATE_KEY_BASE64": base64.b64encode(key).decode()}
        options = tf.export_options("upload-internal", "TESTTEAM01", {}, "sample")
        with tempfile.TemporaryDirectory() as temp, patch.object(tf, "private_run") as command:
            folder = Path(temp)
            credentials = tf.upload_credentials(values)
            tf.export_archive(folder / "Vigor.xcarchive", options, credentials)
            command.assert_called_once()
            args = command.call_args.args
            self.assertEqual(args[args.index("-authenticationKeyPath") + 1].read_bytes(), key)
            self.assertEqual(args[args.index("-authenticationKeyIssuerID") + 1], values["ASC_ISSUER_ID"])
            with self.assertRaises(SystemExit):
                tf.export_archive(folder / "Vigor.xcarchive", {**options, "testFlightInternalTestingOnly": False}, credentials)
            command.assert_called_once()

    @patch("builtins.print")
    def test_signed_export_requires_healthkit_in_both_xml_signatures(self, _print):
        valid = plistlib.dumps({tf.HEALTHKIT: True})
        bundles = ("example.app", "example.app.watchkitapp")
        env = {**OWNER, **dict.fromkeys(tf.SIGNING, "test")}
        with tempfile.TemporaryDirectory() as temp, ExitStack() as stack:
            stack.enter_context(patch.dict(os.environ, env, clear=True))
            run = stack.enter_context(patch.object(tf.subprocess, "run"))
            run.return_value.stdout = b"app-store-connect testFlightInternalTestingOnly -authenticationKeyPath"
            pair = ("TESTTEAM01", bundles, ("phone", "watch"), {"identity"})
            stack.enter_context(patch.object(tf, "install_profiles", return_value=pair))
            stack.enter_context(patch.object(tf, "install_identity", return_value="identity"))
            stack.enter_context(patch.object(tf, "check_settings", return_value=bundles))
            stack.enter_context(patch.object(tf, "check_app"))
            private = stack.enter_context(patch.object(tf, "private_run"))
            export = stack.enter_context(patch.object(tf, "export_archive"))
            private.side_effect = [b"", b"", valid, b"", valid]
            tf.build_app("sign", Path(temp), stack)
            export.assert_called_once()
            self.assertEqual(export.call_args.args[1]["destination"], "export")
            calls = [call.args for call in private.call_args_list if call.args[1] == "codesign"]
            self.assertEqual([args[-1].name for args in calls], ["TrainLog.app"] * 2 + ["TrainLogWatch.app"] * 2)
            for verify, display in (calls[:2], calls[2:]):
                self.assertEqual(verify[2:-1], ("--verify", "--strict"))
                self.assertEqual(display[2:-1], ("--display", "--entitlements", "-", "--xml"))
            export.reset_mock()
            for bad, error in ((b"[Dict]\n[Key] private", "Invalid signed entitlements"),
                               (plistlib.dumps({tf.HEALTHKIT: False}), "Missing signed HealthKit")):
                private.side_effect = [b"", b"", valid, b"", bad]
                with patch.dict(os.environ, env, clear=True), self.assertRaisesRegex(SystemExit, error + " on TrainLogWatch.app"):
                    tf.build_app("sign", Path(temp), stack)
                export.assert_not_called()

    @patch("builtins.print")
    def test_export_never_uploads_or_uses_api_keys(self, _print):
        options = tf.export_options("sign", "TESTTEAM01", {}, "sample")
        with tempfile.TemporaryDirectory() as temp, patch.object(tf, "private_run") as command:
            folder = Path(temp)
            (folder / "export").mkdir()
            (folder / "export/Vigor.ipa").touch()
            tf.export_archive(folder / "Vigor.xcarchive", options)
            saved = plistlib.loads((folder / "ExportOptions.plist").read_bytes())
            self.assertEqual(saved["destination"], "export")
            self.assertNotIn("-allowProvisioningUpdates", command.call_args.args)
            self.assertNotIn("-authenticationKeyPath", command.call_args.args)

    def test_upload_is_internal_with_explicit_build_number(self):
        profiles = {"example.app": "phone", "example.app.watchkitapp": "watch"}
        options = tf.export_options("upload-internal", "TESTTEAM01", profiles, "sample")
        self.assertEqual(options["destination"], "upload")
        self.assertTrue(options["testFlightInternalTestingOnly"])
        self.assertFalse(options["manageAppVersionAndBuildNumber"])
        self.assertEqual(options["provisioningProfiles"], profiles)

    def test_profile_restrictions(self):
        valid = {
            "TeamIdentifier": ["TESTTEAM01"],
            "ExpirationDate": datetime(2100, 1, 1),
            "UUID": "1a234567-bbbb-4cde-8abc-0fedcba98765",
            "DeveloperCertificates": [b"test certificate"],
            "Entitlements": {
                "com.apple.developer.team-identifier": "TESTTEAM01",
                "application-identifier": "TESTTEAM01.example.app",
                "beta-reports-active": True,
                tf.HEALTHKIT: True,
            },
        }
        for identifier in (valid["UUID"], valid["UUID"].upper()):
            with self.subTest(identifier=identifier):
                self.assertEqual(tf.profile_data({**valid, "UUID": identifier}, "test")[:3],
                                 ("TESTTEAM01", "example.app", identifier))
        for change in ({"ExpirationDate": datetime(2000, 1, 1)}, {"ProvisionedDevices": []},
                       {"ProvisionsAllDevices": True}, {"TeamIdentifier": ["OTHERTEAM1"]}):
            with self.subTest(change=change), self.assertRaises(SystemExit):
                tf.profile_data({**valid, **change}, "test")
        for change in ({tf.HEALTHKIT: False}, {"get-task-allow": True}, {"beta-reports-active": False},
                       {"application-identifier": "TESTTEAM01.*"}):
            with self.subTest(change=change), self.assertRaises(SystemExit):
                tf.profile_data({**valid, "Entitlements": {**valid["Entitlements"], **change}}, "test")
        for invalid in (None, "../" + valid["UUID"], "{" + valid["UUID"] + "}", valid["UUID"].replace("-", "")):
            with self.subTest(invalid=invalid), self.assertRaisesRegex(SystemExit, "UUID"):
                tf.profile_data({**valid, "UUID": invalid}, "test")


if __name__ == "__main__":
    unittest.main()
