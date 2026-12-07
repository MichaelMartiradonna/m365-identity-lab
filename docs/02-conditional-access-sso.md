# Step 2 — Conditional Access, MFA & Enterprise Application SSO

## Objective
Enforce Zero Trust sign-in controls using **Microsoft Entra Conditional Access** (always staged in **Report-Only** mode first, validated with the **What If** tool, then enforced) and configure a **SAML / OIDC Enterprise Application** with group-scoped access and claims mapping.

## 1. Conditional Access Policies (Staged Safely)
Disable legacy **Security Defaults** (if enabled) *only after* verifying your Break-Glass account (`SG-BreakGlass-Admins`) is ready:
- **Entra Admin Center → Identity → Overview → Properties → Manage security defaults → Disabled** (reason: migrating to Conditional Access).

Create three policies in **Entra Admin Center → Protection → Conditional Access → Policies → New policy** (reference template in [templates/conditional-access-baseline.json](../templates/conditional-access-baseline.json)):

### Policy 1: `CA01 - Require MFA for All Users (Exclude Break-Glass)`
- **Users:** Include `All users` · Exclude `SG-BreakGlass-Admins`
- **Target resources:** `All cloud apps`
- **Grant:** `Grant access` → `Require multifactor authentication`
- **Enable policy:** Start in **Report-only** → validate via **What If** → switch to **On**.

### Policy 2: `CA02 - Block Legacy Authentication Protocols`
- **Users:** Include `All users` · Exclude `SG-BreakGlass-Admins`
- **Target resources:** `All cloud apps`
- **Conditions → Client apps:** Configure = Yes → select **Exchange ActiveSync clients** and **Other clients** (blocks IMAP/POP/SMTP basic auth)
- **Grant:** `Block access`
- **Enable policy:** Start in **Report-only** → validate via **What If** → switch to **On**.

### Policy 3: `CA03 - Require Compliant Device for Corporate Apps (Pilot)`
- **Users:** Include `SG-Pilot-MDM-Devices` · Exclude `SG-BreakGlass-Admins`
- **Target resources:** `Office 365` (or test Enterprise App)
- **Grant:** `Grant access` → `Require device to be marked as compliant`
- **Enable policy:** Keep in **Report-only** until [Step 3 (Intune Compliance)](03-intune-compliance.md) marks the test Windows 11 VM compliant, then switch to **On** to prove compliant-allow vs. non-compliant-block behavior.

### Validation with Conditional Access "What If" Tool
In **Conditional Access → Policies → What If**:
1. Test `Alex Mercer (Lab)` + `Office 365` + `Legacy Auth client` → verify `CA02` shows **Block**.
2. Test `Alex Mercer (Lab)` + `Office 365` + `Browser` → verify `CA01` shows **Require MFA** and `CA03` shows **Require compliant device**.
3. Test `BG-Emergency-01` → verify **zero policies apply** (break-glass exclusion confirmed).

## 2. Enterprise Application SSO Integration (SAML 2.0 / OIDC)
Demonstrate enterprise SSO federation + least-privilege app assignment:
1. Go to **Entra Admin Center → Identity → Applications → Enterprise applications → New application**.
2. Choose **Create your own application** (name: `Lab-SSO-Demo-App`, type: *Integrate any other application you don't find in the gallery (Non-gallery)*) — or register a test OIDC app in **App registrations**.
3. Under **Properties**:
   - Set **Assignment required?** = **Yes** (blocks unassigned tenant users from signing in!).
4. Under **Users and groups**:
   - Assign `SG-Engineering` (verify `Alex Mercer (Lab)` is allowed while unassigned `Jordan Patel (Lab)` is denied with `AADSTS50105`).
5. Under **Single sign-on → SAML**:
   - Configure Identifier (Entity ID): `https://sso-demo.example.invalid/saml/metadata`
   - Reply URL (ACS): `https://sso-demo.example.invalid/saml/acs`
   - Review **Attributes & Claims**: map `user.mail`, `user.givenname`, `user.surname`, and optional **Group claim** (`Security groups` filtered to assigned groups).
   - Export/inspect the SAML metadata XML structure (do **not** commit real tenant signing certificates or tenant IDs).
6. *(Optional SCIM note)* Document where automatic user provisioning (**Provisioning → Automatic → Tenant URL + Secret Token**) attaches for SaaS targets (e.g., Zendesk, Slack, HubSpot) so user offboarding in Entra automatically deprovisions SaaS seats.

## 3. Screenshot Targets for Step 2
- `03-conditional-access-policies.png`: Policy list showing `CA01`, `CA02`, `CA03` states.
- `04-conditional-access-whatif.png`: What-If evaluation proving `CA02` block + `CA01` MFA + `BG-Emergency-01` exclusion.
- `05-enterprise-app-sso.png`: Enterprise App SAML claims & `Assignment required = Yes` + group assignment (`SG-Engineering`).
