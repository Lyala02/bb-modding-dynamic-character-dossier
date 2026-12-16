"""Focused native flag reader checks; the installed codec is tested separately."""
import importlib.util
from pathlib import Path
import struct
import unittest

spec = importlib.util.spec_from_file_location("reader", Path(__file__).resolve().parents[1] / "tools" / "inspect-saved-archive.py")
reader = importlib.util.module_from_spec(spec)
spec.loader.exec_module(reader)
KEY = reader.PREFIX.decode()


def string(value):
    data = value.encode("utf-8")
    return struct.pack("<H", len(data)) + data


def collection(entries):
    return b"unrelated game data" + struct.pack("<H", len(entries)) + b"".join(
        string(key) + bytes([kind]) + data for key, kind, data in entries)


class ReaderChecks(unittest.TestCase):
    def test_scalar_types_and_unrelated_flags(self):
        entries = [(KEY, 0, struct.pack("<i", 4)),
                   (KEY + ".float", 1, struct.pack("<f", 2.5)),
                   (KEY + ".bool", 2, b"\x01"),
                   (KEY + ".data.0", 3, string("é, an oath\n")),
                   ("OtherMod.Flag", 0, struct.pack("<i", 17))]
        flags, count = reader.archive_flags(collection(entries))
        self.assertEqual((flags, count), ({KEY: 4, KEY + ".float": 2.5,
            KEY + ".bool": True, KEY + ".data.0": "é, an oath\n"}, 5))

    def test_absent_header(self):
        with self.assertRaises(ValueError):
            reader.archive_flags(b"not a supported native collection")

    def test_former_stream_can_be_first(self):
        former = "MSU.mod_dynamic_character_dossier.FormerArchive.type.31"
        payload = collection([(former, 0, struct.pack("<i", 4)),
                              (KEY + ".data.0", 0, struct.pack("<i", 13)),
                              (KEY, 0, struct.pack("<i", 4))])
        flags, count = reader.archive_flags(payload)
        self.assertEqual(count, 3)
        self.assertEqual(flags[KEY], 4)

    def test_ambiguous_collections_refuse(self):
        payload = collection([(KEY, 0, struct.pack("<i", 4))])
        with self.assertRaises(ValueError):
            reader.archive_flags(payload + payload)

    def test_zero_count(self):
        with self.assertRaises(ValueError):
            reader.archive_flags(b"game" + b"\x00\x00" + string(KEY))

    def test_truncated_string(self):
        with self.assertRaises(ValueError):
            reader.archive_flags(collection([(KEY, 3, struct.pack("<H", 20) + b"short")]))

    def test_unknown_type(self):
        with self.assertRaises(ValueError):
            reader.archive_flags(collection([(KEY, 4, b"")]))

    def test_invalid_bool(self):
        with self.assertRaises(ValueError):
            reader.archive_flags(collection([(KEY, 2, b"\x02")]))

    def test_duplicate_key(self):
        with self.assertRaises(ValueError):
            reader.archive_flags(collection([(KEY, 0, struct.pack("<i", 0))] * 2))

    def test_literal_preserves_unicode_and_backslashes(self):
        self.assertEqual(reader.literal("é \\utils\n"), '"é \\\\utils\\n"')
        with self.assertRaises(ValueError):
            reader.literal("invalid\x00control")


if __name__ == "__main__":
    unittest.main()
