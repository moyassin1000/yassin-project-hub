import unittest

from sign_owner_release import check_certificate, normalize_fingerprint

class FingerprintTest(unittest.TestCase):
    def test_matching_fingerprint(self):
        digest = "ab" * 32
        check_certificate("Signer #1 certificate SHA-256 digest: " + digest, digest.upper())

    def test_fails_closed_for_missing_or_different_certificate(self):
        digest = "ab" * 32
        for report in ("", "Signer #1 certificate SHA-256 digest: " + "cd" * 32):
            with self.assertRaises(ValueError):
                check_certificate(report, digest)

    def test_rejects_unexpected_second_signer(self):
        digest = "ab" * 32
        with self.assertRaises(ValueError):
            check_certificate("Signer #1 certificate SHA-256 digest: " + digest +
                              "\nSigner #2 certificate SHA-256 digest: " + "cd" * 32, digest)

    def test_normalizes_owner_pin(self):
        self.assertEqual(normalize_fingerprint(":".join(["AB"] * 32)), "ab" * 32)
        with self.assertRaises(ValueError):
            normalize_fingerprint("not a pin")

if __name__ == "__main__":
    unittest.main()
