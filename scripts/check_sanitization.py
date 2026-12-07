"""Deterministic pre-publish sanitization gate for m365-identity-lab.

Scans text files in the repository to prevent accidental commits of:
- Real Entra Tenant IDs / Object IDs / Subscription GUIDs
- Real personal or corporate email addresses (outside RFC 2606 placeholder domains)
- Real .onmicrosoft.com tenant names
- Bearer/JWT tokens or private key headers
"""

from __future__ import annotations

import argparse
import re
import sys
from dataclasses import dataclass
from pathlib import Path

SKIP_DIRS = {".git", "__pycache__", ".venv", "venv", "raw-screenshots", "node_modules"}
TEXT_EXTENSIONS = {
    ".md",
    ".txt",
    ".json",
    ".csv",
    ".yml",
    ".yaml",
    ".ps1",
    ".sh",
    ".py",
    ".xml",
    ".cfg",
    ".ini",
}

ALLOWED_PLACEHOLDER_GUIDS = {
    "00000000-0000-0000-0000-000000000000",
    "11111111-1111-1111-1111-111111111111",
    "ffffffff-ffff-ffff-ffff-ffffffffffff",
}

ALLOWED_EMAIL_DOMAINS = (
    ".example.invalid",
    "example.invalid",
    "example.com",
    "example.org",
    "example.net",
)

GUID_RE = re.compile(
    r"\b[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}\b"
)
EMAIL_RE = re.compile(r"\b[A-Za-z0-9._%+-]+@([A-Za-z0-9.-]+\.[A-Za-z]{2,})\b")
ONMICROSOFT_RE = re.compile(r"\b([A-Za-z0-9-]+)\.onmicrosoft\.com\b", re.IGNORECASE)
JWT_RE = re.compile(r"\beyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\b")
PRIVATE_KEY_RE = re.compile(r"-----BEGIN [A-Z0-9 ]*PRIVATE KEY-----")


@dataclass(frozen=True)
class Finding:
    file_path: str
    line_number: int
    rule_id: str
    detail: str


def _is_allowed_email_domain(domain: str) -> bool:
    d = domain.lower()
    return any(d == allowed or d.endswith(allowed) for allowed in ALLOWED_EMAIL_DOMAINS)


def scan_text(content: str, file_label: str) -> list[Finding]:
    findings: list[Finding] = []
    for line_no, line in enumerate(content.splitlines(), start=1):
        for match in GUID_RE.finditer(line):
            guid = match.group(0).lower()
            if guid not in ALLOWED_PLACEHOLDER_GUIDS:
                findings.append(
                    Finding(
                        file_path=file_label,
                        line_number=line_no,
                        rule_id="SAN-001-GUID",
                        detail=f"Non-placeholder GUID detected ({guid[:8]}...)",
                    )
                )

        for match in EMAIL_RE.finditer(line):
            domain = match.group(1)
            if not _is_allowed_email_domain(domain):
                findings.append(
                    Finding(
                        file_path=file_label,
                        line_number=line_no,
                        rule_id="SAN-002-EMAIL",
                        detail=f"Non-placeholder email domain detected (@{domain})",
                    )
                )

        for match in ONMICROSOFT_RE.finditer(line):
            prefix = match.group(1).lower()
            if prefix not in {"contoso", "contoso-lab", "example", "lab-placeholder"}:
                findings.append(
                    Finding(
                        file_path=file_label,
                        line_number=line_no,
                        rule_id="SAN-003-TENANT-DOMAIN",
                        detail=f"Potential real .onmicrosoft.com tenant detected ({prefix}.onmicrosoft.com)",
                    )
                )

        if JWT_RE.search(line):
            findings.append(
                Finding(
                    file_path=file_label,
                    line_number=line_no,
                    rule_id="SAN-004-JWT",
                    detail="Unredacted JWT/Bearer token detected",
                )
            )

        if PRIVATE_KEY_RE.search(line):
            findings.append(
                Finding(
                    file_path=file_label,
                    line_number=line_no,
                    rule_id="SAN-005-PRIVATE-KEY",
                    detail="Private key material detected",
                )
            )

    return findings


def scan_repository(root: Path) -> list[Finding]:
    findings: list[Finding] = []
    for path in sorted(root.rglob("*")):
        if any(part in SKIP_DIRS for part in path.parts):
            continue
        if not path.is_file():
            continue
        if path.suffix.lower() not in TEXT_EXTENSIONS:
            continue
        # Skip the unit test file that intentionally contains synthetic negative fixtures
        rel = path.relative_to(root).as_posix()
        if rel == "tests/test_sanitization.py":
            continue
        try:
            content = path.read_text(encoding="utf-8")
        except UnicodeDecodeError:
            continue
        findings.extend(scan_text(content, rel))
    return findings


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Verify zero real tenant IDs, emails, or tokens exist in the lab repository."
    )
    parser.add_argument("target", nargs="?", default=".", help="Repository root directory")
    args = parser.parse_args(argv)

    root = Path(args.target).resolve()
    findings = scan_repository(root)
    if findings:
        print(f"FAIL: Found {len(findings)} sanitization violation(s):")
        for f in findings:
            print(f"  - [{f.rule_id}] {f.file_path}:{f.line_number}: {f.detail}")
        return 1

    print(f"PASS: 0 sanitization violations in {root}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
