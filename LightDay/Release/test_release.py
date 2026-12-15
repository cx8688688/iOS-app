import hashlib
import os
import unittest
from datetime import datetime, timedelta, timezone
from pathlib import Path
from unittest.mock import patch

import testflight as release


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

    def test_archive_identity_and_privacy(self):
        info = {
            "CFBundleIdentifier": release.BUNDLE, "CFBundleDisplayName": "Poise", "CFBundleVersion": "7",
            "CFBundleSupportedPlatforms": ["iPhoneOS"], "UIDeviceFamily": [1], "CFBundleExecutable": "LightDay",
            "CFBundleShortVersionString": "1.0.0", "NSCameraUsageDescription": "Camera",
            "NSHealthShareUsageDescription": "Health",
        }
        privacy = release.plistlib.loads((Path(__file__).resolve().parents[1] / "App/PrivacyInfo.xcprivacy").read_bytes())
        release.check_app(info, privacy, "7")
        with self.assertRaisesRegex(SystemExit, "UIDeviceFamily"):
            release.check_app({**info, "UIDeviceFamily": [1, 2]}, privacy, "7")
        for key in info:
            with self.subTest(key=key), self.assertRaises(SystemExit):
                release.check_app({**info, key: ""}, privacy, "7")
        for key, value in [("NSPrivacyTracking", True), ("NSPrivacyAccessedAPITypes", [])]:
            with self.assertRaises(SystemExit):
                release.check_app(info, {**privacy, key: value}, "7")
