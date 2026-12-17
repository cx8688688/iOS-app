import unittest

from select_simulator import select_iphone


def phone(name, available=True):
    return {"name": name, "udid": name + "-id", "isAvailable": available}


class SimulatorSelectionTests(unittest.TestCase):
    def test_special_runtime_does_not_shadow_standard_iphone(self):
        devices = {
            "SimRuntime.iOS-27-2-iPhone19-4": [phone("iPhone Duo")],
            "SimRuntime.iOS-27-2": [phone("iPhone 18 Pro"), phone("iPhone 17")],
        }
        self.assertEqual(select_iphone(devices)[-1], "iPhone 17-id")

    def test_newest_available_phone_even_if_preferred_device_is_missing(self):
        devices = {
            "SimRuntime.iOS-27-10": [phone("iPhone 18"), phone("iPhone 17", False)],
            "SimRuntime.iOS-27-9": [phone("iPhone 17")],
            "SimRuntime.watchOS-30-1": [phone("Apple Watch")],
        }
        self.assertEqual(select_iphone(devices)[-1], "iPhone 18-id")

    def test_only_duo_and_no_available_phone(self):
        self.assertEqual(select_iphone({"SimRuntime.iOS-27-2": [phone("iPhone Duo")]})[0], "iPhone Duo")
        with self.assertRaises(ValueError):
            select_iphone({"SimRuntime.iOS-27-2": [phone("iPad"), phone("iPhone 17", False)]})
