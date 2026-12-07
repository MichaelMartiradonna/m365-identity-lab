"""Unit tests for the m365-identity-lab pre-publish sanitization gate."""

from pathlib import Path
import sys
import unittest

REPO_ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(REPO_ROOT / "scripts"))

import check_sanitization  # noqa: E402


class TestSanitizationGate(unittest.TestCase):
    def test_placeholder_guid_and_rfc2606_email_pass(self) -> None:
        sample = (
            "tenantId: 00000000-0000-0000-0000-000000000000\n"
            "user: alex.mercer@contoso-lab.example.invalid\n"
            "example domain: contoso-lab.onmicrosoft.com\n"
        )
        findings = check_sanitization.scan_text(sample, "sample.md")
        self.assertEqual(findings, [])

    def test_real_guid_is_flagged(self) -> None:
        sample = "tenantId: 8f3c2d1a-4b5e-6f7a-8b9c-0d1e2f3a4b5c\n"
        findings = check_sanitization.scan_text(sample, "leak.json")
        self.assertEqual(len(findings), 1)
        self.assertEqual(findings[0].rule_id, "SAN-001-GUID")

    def test_personal_email_is_flagged(self) -> None:
        sample = "contact: someone@gmail.com\n"
        findings = check_sanitization.scan_text(sample, "leak.md")
        self.assertEqual(len(findings), 1)
        self.assertEqual(findings[0].rule_id, "SAN-002-EMAIL")

    def test_custom_onmicrosoft_tenant_is_flagged(self) -> None:
        sample = "tenant: acmeprod123.onmicrosoft.com\n"
        findings = check_sanitization.scan_text(sample, "leak.md")
        self.assertEqual(len(findings), 1)
        self.assertEqual(findings[0].rule_id, "SAN-003-TENANT-DOMAIN")

    def test_jwt_and_private_key_are_flagged(self) -> None:
        fake_jwt = "eyJhbGciOiJSUzI1NiJ9.eyJzdWIiOiIxMjM0NTY3ODkwIn0.abcdefghijk123456"
        sample = f"Authorization: Bearer {fake_jwt}\n-----BEGIN RSA PRIVATE KEY-----\n"
        findings = check_sanitization.scan_text(sample, "leak.txt")
        rule_ids = {f.rule_id for f in findings}
        self.assertEqual(rule_ids, {"SAN-004-JWT", "SAN-005-PRIVATE-KEY"})

    def test_current_repository_is_clean(self) -> None:
        findings = check_sanitization.scan_repository(REPO_ROOT)
        self.assertEqual(findings, [], f"Unexpected leaks in repo: {findings}")


if __name__ == "__main__":
    unittest.main()
