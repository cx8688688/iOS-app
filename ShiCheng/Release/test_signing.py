import base64
import hashlib
import io
import os
import plistlib
import subprocess
import tempfile
import unittest
from contextlib import redirect_stdout
from datetime import datetime, timedelta, timezone
from pathlib import Path
from unittest.mock import patch

import signing


class RequestTests(unittest.TestCase):
    def setUp(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.request = Path(work.name) / signing.REQUEST
        self.request.parent.mkdir(parents=True)
        self.addCleanup(os.chdir, os.getcwd())
        os.chdir(self.request.parent.parent)
        variables = {
            "GITHUB_EVENT_NAME": "push", "GITHUB_REPOSITORY": "cx8688688/iOS-app",
            "GITHUB_REF": "refs/heads/codex/shicheng-ios", "GITHUB_ACTOR": "cx8688688",
            "GITHUB_TRIGGERING_ACTOR": "cx8688688", "GITHUB_RUN_ATTEMPT": "1", "FORCED_PUSH": "false",
            "GIT_CONFIG_NOSYSTEM": "1", "GIT_CONFIG_GLOBAL": os.devnull,
        }
        self.environment = patch.object(os, "environ", {**os.environ, **variables})
        self.environment.start()
        self.addCleanup(self.environment.stop)
        self.git("init", "-q", work.name)
        self.commit("verify")
        self.commit("sign")

    def git(self, *args):
        return subprocess.check_output(["git", "-c", "user.name=Test", "-c", "user.email=ci@example.invalid",
                                        "-c", "core.autocrlf=false", *args], text=True, env=os.environ).strip()

    def commit(self, mode):
        self.request.write_text(mode + "\n", encoding="utf-8")
        self.git("add", "-A")
        self.git("commit", "-q", "-m", "request")
        os.environ["BEFORE_SHA"] = os.environ.get("GITHUB_SHA", "")
        os.environ["GITHUB_SHA"] = self.git("rev-parse", "HEAD")

    def test_only_fresh_single_owner_request(self):
        self.assertEqual(signing.requested_mode(), "sign")
        for key, value in {
            "GITHUB_REF": "refs/tags/codex/shicheng-ios", "GITHUB_RUN_ATTEMPT": "2",
            "GITHUB_REPOSITORY": "other/iOS-app", "GITHUB_ACTOR": "other", "GITHUB_TRIGGERING_ACTOR": "other",
            "GITHUB_EVENT_NAME": "pull_request", "FORCED_PUSH": "true", "BEFORE_SHA": "c" * 40, "GITHUB_SHA": "",
        }.items():
            with self.subTest(key=key), patch.dict(os.environ, {key: value}):
                self.assertEqual(signing.requested_mode(), "verify")
        self.commit("verify")
        self.assertEqual(signing.requested_mode(), "verify")
        Path("extra").write_text("unrelated")
        self.commit("sign")
        self.assertEqual(signing.requested_mode(), "verify")
        Path("extra").write_text("changed")
        self.commit("sign")
        self.assertEqual(signing.requested_mode(), "verify")
        self.commit("sign ")
        self.assertEqual(signing.requested_mode(), "verify")

    def test_explicit_status_and_internal_upload_require_separate_requests(self):
        self.commit("verify")
        self.commit("status")
        self.assertEqual(signing.requested_mode(), "status")
        self.commit("upload-internal")
        self.assertEqual(signing.requested_mode(), "verify")
        self.commit("verify")
        Path("extra").write_text("unrelated")
        self.commit("upload-internal")
        self.assertEqual(signing.requested_mode(), "verify")
        self.commit("verify")
        self.commit("upload-internal")
        self.assertEqual(signing.requested_mode(), "upload-internal")
        for key, value in (("GITHUB_RUN_ATTEMPT", "2"), ("GITHUB_ACTOR", "other"),
                           ("FORCED_PUSH", "true"), ("GITHUB_EVENT_NAME", "pull_request")):
            with patch.dict(os.environ, {key: value}):
                self.assertEqual(signing.requested_mode(), "verify")
        self.request.write_text("sign")
        self.assertEqual(signing.requested_mode(), "verify")

    def test_no_public_upload_or_implicit_signing(self):
        for bad in ("upload", "upload-public", "", "verify\nsign"):
            self.request.write_text(bad)
            with self.assertRaises(SystemExit):
                signing.requested_mode()
        self.request.write_text("verify")
        with patch.object(os, "environ", dict.fromkeys(signing.SECRET_NAMES, "test")):
            with self.assertRaisesRegex(SystemExit, "explicit"):
                signing.sign(None, None)
            self.assertFalse(set(signing.SECRET_NAMES) & set(os.environ))


class SigningTests(unittest.TestCase):
    def setUp(self):
        self.team = "EXAMPLE001"
        self.rights = {
            "application-identifier": f"{self.team}.{signing.BUNDLE}",
            "com.apple.developer.team-identifier": self.team, "beta-reports-active": True, "get-task-allow": False,
        }
        self.now = datetime.now(timezone.utc)
        self.profile = {
            "TeamIdentifier": [self.team], "Platform": ["iOS"], "Entitlements": self.rights,
            "CreationDate": self.now - timedelta(hours=1), "ExpirationDate": self.now + timedelta(days=5),
            "UUID": "11111111-1111-4111-8111-111111111111", "DeveloperCertificates": [b"fixture"],
        }

    def test_profile_and_export_are_limited_to_shicheng(self):
        team, identifier, fingerprint = signing.profile_data(self.profile)
        self.assertEqual(fingerprint, hashlib.sha1(b"fixture").hexdigest().upper())
        options = signing.export_options(team, identifier, fingerprint)
        self.assertEqual(options["provisioningProfiles"], {signing.BUNDLE: self.profile["UUID"]})
        self.assertEqual(options["signingCertificate"], fingerprint)
        self.assertEqual(options["destination"], "export")
        self.assertEqual(options["method"], "app-store-connect")
        self.assertIs(options["manageAppVersionAndBuildNumber"], False)
        self.assertIs(options["testFlightInternalTestingOnly"], True)

    def test_invalid_profiles_fail(self):
        for fields in (
            {"Platform": ["macOS"]}, {"ProvisionedDevices": []}, {"ProvisionsAllDevices": True},
            {"UUID": "../directory"}, {"TeamIdentifier": ["OTHER00001"]},
            {"ExpirationDate": self.now - timedelta(minutes=1)}, {"CreationDate": self.now + timedelta(hours=1)},
            {"DeveloperCertificates": []}, {"DeveloperCertificates": [b"one", b"two"]},
            *({"Entitlements": {**self.rights, key: value}} for key, value in (
                ("application-identifier", self.team + ".*"), ("application-identifier", "OTHER00001." + signing.BUNDLE),
                ("application-identifier", self.team + ".com.example.other"),
                ("get-task-allow", True), ("beta-reports-active", False),
            )),
        ):
            with self.subTest(fields=fields), self.assertRaises(SystemExit):
                signing.profile_data({**self.profile, **fields})

    def test_signed_rights_are_for_the_release_app(self):
        signing.verify_rights(self.rights, self.team)
        for key, value in (
            ("get-task-allow", True), ("application-identifier", "EXAMPLE001.*"),
            ("com.apple.developer.team-identifier", "OTHER00001"), ("com.apple.developer.healthkit", True),
            ("aps-environment", "production"), ("com.apple.security.application-groups", ["test"]),
        ):
            with self.subTest(key=key), self.assertRaises(SystemExit):
                signing.verify_rights({**self.rights, key: value}, self.team)

    def test_private_failures_do_not_print_subprocess_details(self):
        failed = subprocess.CompletedProcess([], 1, b"private-stdout", b"private-stderr")
        with patch("signing.subprocess.run", return_value=failed), self.assertRaises(SystemExit) as error:
            signing.private_run("Signing failed", "example", "private-argument")
        self.assertEqual(str(error.exception), "Signing failed")
        for value in ("", "invalid?", "clear text"):
            with self.assertRaisesRegex(SystemExit, "signing"):
                signing.decoded({"key": value}, "key")

    @patch("signing.requested_mode", return_value="sign")
    @patch("signing.install_profile")
    @patch("signing.install_identity")
    @patch("signing.private_run")
    @patch("signing.inspect_app")
    def test_only_matched_identity_can_sign_and_export(self, inspect, run, identity, profile, _):
        env = dict.fromkeys(signing.SECRET_NAMES, base64.b64encode(b"example").decode())
        profile.return_value = signing.profile_data(self.profile)
        identity.return_value = "different"
        with patch.object(os, "environ", env.copy()), self.assertRaisesRegex(SystemExit, "certificate"):
            signing.sign(None, None)
        run.assert_not_called()
        identity.return_value = profile.return_value[-1]
        result = {"version": "0.2.0", "build": "2", "routes": 3}
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)

            def fake_run(message, command, *args):
                self.assertFalse(set(signing.SECRET_NAMES) & set(os.environ))
                self.assertNotIn("-allowProvisioningUpdates", args)
                self.assertNotIn("-authenticationKeyPath", args)
                if "-exportArchive" in args:
                    settings = plistlib.loads((root / "ExportOptions.plist").read_bytes())
                    self.assertEqual(settings["destination"], "export")
                    (root / "export").mkdir(exist_ok=True)
                    (root / "export/app.ipa").write_bytes(b"synthetic")

            run.side_effect = fake_run
            inspect.side_effect = [result, {**result, "build": "3"}, result, result]
            with patch.object(os, "environ", env.copy()), redirect_stdout(io.StringIO()), self.assertRaisesRegex(SystemExit, "metadata"):
                signing.sign(root, None)
            with patch.object(os, "environ", env.copy()), redirect_stdout(io.StringIO()):
                signing.sign(root, None)
            self.assertEqual(inspect.call_count, 4)
            self.assertEqual(inspect.call_args.args[0], root / "unpacked/Payload")


if __name__ == "__main__":
    unittest.main()
