import json
import plistlib
import shutil
import tempfile
import unittest
from pathlib import Path

from ci import choose_device, collect_shots, verify_bundle, verify_tests


class SimulatorTests(unittest.TestCase):
    def test_newest_available_phone_with_valid_identifier(self):
        phone = dict(name="iPhone 17", isAvailable=True, udid="01234567-1234-1234-1234-123456789abc")
        large = dict(phone, name="iPhone 17 Pro Max")
        devices = {
            "runtime.iOS-26-9": [large],
            "runtime.iOS-26-10": [phone, large, dict(phone, name="iPad Pro")],
            "runtime.iOS-27-1": [dict(phone, isAvailable=False), dict(phone, udid="invalid")],
            "runtime.tvOS-29-0": [phone],
        }
        self.assertEqual(choose_device(devices), ((26, 10), True, large["name"], large["udid"]))

    def test_no_supported_phone(self):
        with self.assertRaisesRegex(ValueError, "No available"):
            choose_device({"runtime.iOS-18-0": [], "runtime.iOS-26-0": []})

    def test_compact_phone_covers_pre_glass_system(self):
        phone = dict(name="iPhone SE (3rd generation)", isAvailable=True, udid="12345678-1234-1234-1234-123456789abc")
        devices = {"runtime.iOS-26-2": [phone], "runtime.iOS-16-7": [phone],
                   "runtime.iOS-18-6": [dict(phone, name="iPhone 16 Pro Max")]}
        with self.assertRaisesRegex(ValueError, "iPhone SE"):
            choose_device(devices, compact=True)
        devices["runtime.iOS-18-5"] = [phone]
        devices["runtime.iOS-18-6"].append(phone)
        self.assertEqual(choose_device(devices, compact=True), ((18, 6), False, phone["name"], phone["udid"]))

    def test_missing_bundle_or_skipped_tests_do_not_pass(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            for group in ("Tests", "UITests"):
                (root / group).mkdir()
                (root / group / "Suite.swift").write_text("    func testJourney() async throws {}", encoding="utf-8")
            report = dict(result="Passed", totalTestCount=2, passedTests=2, failedTests=0,
                          skippedTests=0, expectedFailures=0)
            verify_tests(report, root)
            for missing in (dict(totalTestCount=1, passedTests=1), dict(skippedTests=1, passedTests=1),
                            dict(result="Failed"), dict(failedTests=1), dict(expectedFailures=1)):
                with self.assertRaisesRegex(ValueError, "Expected every test"):
                    verify_tests({**report, **missing}, root)

    def test_screenshots_stay_in_export_and_keep_duplicates(self):
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp) / "attachments"
            folder.mkdir()
            png = b"\x89PNG\r\n\x1a\n"
            (folder / "a.png").write_bytes(png + b"1")
            (folder / "b.png").write_bytes(png + b"2")
            (folder / "bad.png").write_bytes(b"invalid")
            (folder.parent / "other.png").write_bytes(png + b"3")
            attachments = [
                dict(exportedFileName=name, suggestedHumanReadableName="发现_1.png")
                for name in ("a.png", "b.png", "bad.png", "../other.png", "bad.log", "missing.png")
            ]
            (folder / "manifest.json").write_text(json.dumps([dict(attachments=attachments)]), encoding="utf-8")
            output = folder.parent / "evidence"
            self.assertEqual(collect_shots(folder, output), 2)
            self.assertEqual((output / "发现.png").read_bytes(), png + b"1")
            self.assertEqual((output / "发现-2.png").read_bytes(), png + b"2")
            self.assertEqual(len(list(output.iterdir())), 2)


class BundleTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.app = Path(temp.name)
        source = Path(__file__).resolve().parents[1]
        for resource in ("App/PrivacyInfo.xcprivacy", "Core/Guidebook.json", "Core/Beijing.json"):
            shutil.copyfile(source / resource, self.app / Path(resource).name)
        for file in ("Assets.car", "ShiCheng"):
            (self.app / file).write_bytes(b"fixture")
        self.info = dict(CFBundleIdentifier="com.chenghao.shicheng", CFBundleDisplayName="拾城",
                         CFBundleExecutable="ShiCheng", CFBundlePackageType="APPL", DTPlatformName="iphoneos",
                         UIDeviceFamily=[1], MinimumOSVersion="17.0", CFBundleVersion="3",
                         CFBundleShortVersionString="0.3.0", NSLocationWhenInUseUsageDescription="查看位置",
                         ITSAppUsesNonExemptEncryption=False)
        self.save()

    def save(self):
        (self.app / "Info.plist").write_bytes(plistlib.dumps(self.info))

    def test_archive_and_simulator(self):
        self.assertEqual(verify_bundle(self.app, "iphoneos", ["arm64"])["routes"], 6)
        self.info["DTPlatformName"] = "iphonesimulator"
        self.save()
        self.assertEqual(verify_bundle(self.app, "iphonesimulator", ["arm64"])["name"], "拾城")

    def test_permission_and_identity_regressions(self):
        for field, bad in [("CFBundleIdentifier", "wrong.app"), ("DTPlatformName", "iphonesimulator"),
                           ("UIDeviceFamily", [1, 2]), ("NSLocationWhenInUseUsageDescription", ""),
                           ("ITSAppUsesNonExemptEncryption", True),
                           ("NSHealthShareUsageDescription", "unexpected"), ("UIBackgroundModes", ["location"])]:
            with self.subTest(field=field):
                valid = self.info.copy()
                self.info[field] = bad
                self.save()
                with self.assertRaises(ValueError):
                    verify_bundle(self.app, "iphoneos", ["arm64"])
                self.info = valid

    def test_reject_wrong_architecture_or_provisioning(self):
        with self.assertRaisesRegex(ValueError, "arm64"):
            verify_bundle(self.app, "iphoneos", ["x86_64"])
        (self.app / "embedded.mobileprovision").touch()
        with self.assertRaisesRegex(ValueError, "profile"):
            verify_bundle(self.app, "iphoneos", ["arm64"])

    def test_signed_archive_requires_the_exact_profile(self):
        profile = self.app / "embedded.mobileprovision"
        for value in (None, b"", b"different"):
            if value is not None:
                profile.write_bytes(value)
            with self.assertRaisesRegex(ValueError, "profile"):
                verify_bundle(self.app, "iphoneos", ["arm64"], expected_profile=b"issued")
        profile.write_bytes(b"issued")
        signed = verify_bundle(self.app, "iphoneos", ["arm64"], expected_profile=b"issued")
        self.assertEqual(signed["bundle"], self.info["CFBundleIdentifier"])
        cloud = verify_bundle(self.app, "iphoneos", ["arm64"], allow_profile=True)
        self.assertEqual(cloud["bundle"], self.info["CFBundleIdentifier"])
        profile.unlink()
        cloud_archive = verify_bundle(self.app, "iphoneos", ["arm64"], allow_profile=True)
        self.assertEqual(cloud_archive["bundle"], self.info["CFBundleIdentifier"])
        profile.write_bytes(b"")
        with self.assertRaisesRegex(ValueError, "profile"):
            verify_bundle(self.app, "iphoneos", ["arm64"], allow_profile=True)
        profile.write_bytes(b"issued")
        with self.assertRaisesRegex(ValueError, "profile"):
            verify_bundle(self.app, "iphoneos", ["arm64"])
        self.info["DTPlatformName"] = "iphonesimulator"
        self.save()
        with self.assertRaisesRegex(ValueError, "profile"):
            verify_bundle(self.app, "iphonesimulator", ["arm64"], allow_profile=True)
        with self.assertRaisesRegex(ValueError, "profile"):
            verify_bundle(self.app, "iphonesimulator", ["arm64"], expected_profile=b"issued")

    def test_only_simulator_may_embed_the_hosted_unit_tests(self):
        plugins = self.app / "PlugIns"
        tests = plugins / "ShiChengTests.xctest"
        tests.mkdir(parents=True)
        info = tests / "Info.plist"
        info.write_bytes(plistlib.dumps({"CFBundleIdentifier": "com.chenghao.shicheng.tests"}))
        with self.assertRaisesRegex(ValueError, "extension"):
            verify_bundle(self.app, "iphoneos", ["arm64"])
        self.info["DTPlatformName"] = "iphonesimulator"
        self.save()
        self.assertEqual(verify_bundle(self.app, "iphonesimulator", ["arm64"])["platform"], "iphonesimulator")
        unexpected = plugins / "Extra.appex"
        unexpected.mkdir()
        with self.assertRaisesRegex(ValueError, "extension"):
            verify_bundle(self.app, "iphonesimulator", ["arm64"])
        unexpected.rmdir()
        info.write_bytes(plistlib.dumps({"CFBundleIdentifier": "wrong.app"}))
        with self.assertRaisesRegex(ValueError, "extension"):
            verify_bundle(self.app, "iphonesimulator", ["arm64"])
        shutil.rmtree(plugins)
        (self.app / "Watch").mkdir()
        with self.assertRaisesRegex(ValueError, "companion"):
            verify_bundle(self.app, "iphonesimulator", ["arm64"])

    def test_mismatched_beijing_guide(self):
        (self.app / "Beijing.json").write_text("{}", encoding="utf-8")
        with self.assertRaisesRegex(ValueError, "Beijing guide"):
            verify_bundle(self.app, "iphoneos", ["arm64"])

    def test_mismatched_resources(self):
        (self.app / "Guidebook.json").write_text("{}", encoding="utf-8")
        with self.assertRaisesRegex(ValueError, "Guidebook"):
            verify_bundle(self.app, "iphoneos", ["arm64"])
        (self.app / "PrivacyInfo.xcprivacy").write_bytes(plistlib.dumps({"NSPrivacyTracking": True}))
        with self.assertRaisesRegex(ValueError, "privacy"):
            verify_bundle(self.app, "iphoneos", ["arm64"])


if __name__ == "__main__":
    unittest.main()
