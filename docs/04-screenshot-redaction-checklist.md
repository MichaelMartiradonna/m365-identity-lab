# Step 4 — Screenshot Capture & Mandatory Sanitization Checklist

> **Zero-Leak Rule:** No real Tenant ID, Object ID, personal email, custom domain tied to real identity, public IP address, browser bookmark bar, or billing detail may ever be committed to this public repository.

## Workflow
1. Capture raw screenshots into `raw-screenshots/` (explicitly listed in `.gitignore`).
2. Crop browser chrome, bookmarks bar, Windows taskbar clock/notifications, and any unrelated tabs.
3. Redact every sensitive field below using solid black rectangles (never light blur/pixelation, which can be reversed).
4. Save final redacted PNGs into `docs/screenshots/` using the exact filenames below.
5. Run `python scripts/check_sanitization.py .` and verify **0 findings** before staging or committing.

## Required Redaction Targets

| Field | Action Required | Safe Placeholder in Docs |
|---|---|---|
| Tenant ID (GUID) | Solid black box in screenshots; never paste in `.md`/`.json` | `00000000-0000-0000-0000-000000000000` or `<TENANT_ID_REDACTED>` |
| Object IDs / App IDs / Subscription IDs | Solid black box in screenshots | `<OBJECT_ID_REDACTED>` |
| `.onmicrosoft.com` tenant prefix (if personally identifiable) | Solid black box | `contoso-lab.example.invalid` |
| Personal email (`@gmail.com`, etc.) | Never use in lab; redact if visible in account switcher | `alex.mercer@contoso-lab.example.invalid` |
| Public IP address (in Entra Sign-In Logs) | Solid black box | `198.51.100.10` (RFC 5737 TEST-NET-2) |
| Device serial number / MAC / Hostname (if personal) | Solid black box | `WIN11-LAB-VM01` |
| Billing / card / invoice IDs | Never screenshot billing pages with PII | Text summary only |

## Screenshot Checklist (`docs/screenshots/`)

| # | Filename | Portal View to Capture | Status |
|---|---|---|---|
| 1 | `01-entra-users-groups.png` | Entra ID → Groups (`SG-*`) & Dynamic Group membership type | `[x]` Captured & redacted (2026-12-09) |
| 2 | `02-entra-rbac-roles.png` | Entra ID → Roles & admins (`Helpdesk Administrator` assignment) | `[x]` Captured & redacted (2026-12-09) |
| 3 | `03-conditional-access-policies.png` | Entra ID → Conditional Access policy list (`CA01`, `CA02`, `CA03`) | `[x]` Captured & redacted (2026-12-09) |
| 4 | `04-conditional-access-whatif.png` | Conditional Access → What If output (`Alex Mercer (Lab)` → `CA01` + `CA03`) | `[x]` Captured & redacted (2026-12-09) |
| 5 | `05-enterprise-app-sso.png` | Enterprise Application → `Lab-SSO-Demo-App` (`SG-Engineering` group assignment) | `[x]` Captured & redacted (2026-12-09) |
| 6 | `06-intune-compliance-policy.png` | Intune → `COMP-Win11-Baseline-Lab` Windows 11 compliance policy | `[x]` Captured & redacted (2026-12-09) |
| 7 | `07-intune-mdm-scope-config.png` | Intune → `CFG-Win11-Security-Baseline-Lab` Endpoint Protection profile | `[x]` Captured & redacted (2026-12-09) |
