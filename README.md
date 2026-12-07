# Microsoft 365 / Entra ID / Intune Identity & MDM Lab

> **Status:** Sanitized runbook, policy templates, and pre-publish redaction gate are complete and tested offline. Live tenant provisioning and redacted screenshot captures are pending final tenant setup (no live tenant claims are made until verified screenshots are added).

A structured, reproducible **Microsoft 365, Microsoft Entra ID, and Microsoft Intune** enterprise administration lab demonstrating identity lifecycle management, least-privilege RBAC, Zero Trust Conditional Access, Enterprise Application SSO, and Windows 11 MDM device compliance — built with strict **zero-PII / zero-tenant-leak** documentation hygiene.

## Lab Architecture

```mermaid
flowchart TB
    subgraph Identity["Microsoft Entra ID (Identity & Access)"]
        Users["Synthetic Lab Users<br/>(Standard, Helpdesk, Break-Glass)"]
        Groups["Security & Dynamic Groups<br/>(SG-IT-Helpdesk, SG-Engineering, SG-Pilot-MDM)"]
        RBAC["Least-Privilege Entra RBAC<br/>(Helpdesk Admin, User Admin, Intune Admin)"]
        CA["Conditional Access Policies<br/>(CA01 MFA, CA02 Block Legacy Auth, CA03 Compliant Device)"]
        SSO["Enterprise Application SSO<br/>(SAML / OIDC + Claims & Group Assignment)"]
    end

    subgraph Endpoint["Microsoft Intune (MDM / Endpoint Security)"]
        Enroll["Windows 11 Test VM Enrollment<br/>(Isolated VM — never personal daily-driver PC)"]
        Comp["Windows 11 Compliance Policy<br/>(BitLocker, Defender, Secure Boot/TPM, Min OS)"]
        Config["Device Configuration Profile<br/>(Firewall, Encryption, Update Ring)"]
    end

    Users --> Groups
    Groups --> RBAC
    Groups --> CA
    Groups --> SSO
    Enroll --> Comp
    Comp -->|"Compliance Signal"| CA
    Enroll --> Config
```

## Repository Contents

| Path | Purpose |
|---|---|
| [docs/00-tenant-provisioning.md](docs/00-tenant-provisioning.md) | Free M365 Developer Sandbox eligibility check first, plus low-cost 1-month Business Premium / Entra P1 fallback with renewal-cancel guardrails |
| [docs/01-entra-users-groups-rbac.md](docs/01-entra-users-groups-rbac.md) | Synthetic user roster, security/dynamic groups, least-privilege Entra RBAC, and break-glass account hygiene |
| [docs/02-conditional-access-sso.md](docs/02-conditional-access-sso.md) | Conditional Access policies (Report-Only → What-If → Enforced) and Enterprise App SAML/OIDC SSO setup |
| [docs/03-intune-compliance.md](docs/03-intune-compliance.md) | Isolated Windows 11 VM enrollment, Intune compliance baseline, non-compliance actions, and CA03 enforcement |
| [docs/04-screenshot-redaction-checklist.md](docs/04-screenshot-redaction-checklist.md) | Exact screenshot checklist and mandatory PII/Tenant-ID redaction rules before publishing |
| [templates/](templates/) | Sanitized bulk-user CSV, Conditional Access policy JSON reference, and Intune compliance baseline JSON |
| [scripts/check_sanitization.py](scripts/check_sanitization.py) | Automated pre-commit / CI scanner verifying zero real tenant GUIDs, personal emails, or unredacted tokens |

## Sanitization & Security Guarantees

Before any screenshot, export, or doc update is committed to this repository:
1. All unredacted captures stay in `raw-screenshots/` (gitignored) and are redacted into `docs/screenshots/`.
2. All Tenant IDs, Object IDs, personal email addresses, IP addresses, and custom domain names are replaced with RFC 2606 / placeholder values (`*.example.invalid`, `00000000-0000-0000-0000-000000000000`, `<TENANT_ID_REDACTED>`).
3. Run the deterministic sanitization gate locally (also enforced automatically in GitHub Actions CI):

```powershell
python scripts/check_sanitization.py .
python -m unittest discover -s tests -p "test_*.py" -v
```

## License

MIT — see [LICENSE](LICENSE).
