# Step 3 — Intune MDM Enrollment & Windows 11 Compliance Policy

## Objective
Configure **Microsoft Intune** MDM scope, enroll an isolated **Windows 11 test VM**, enforce a baseline device compliance policy, and confirm Conditional Access (`CA03`) evaluates the device's compliance state.

> **Safety Warning — Never Enroll Your Personal Daily-Driver PC:**
> Always use an isolated **Windows 11 VM** (Hyper-V, VirtualBox, or VMware Workstation) for MDM lab enrollment. Enrolling a personal workstation into a work MDM tenant can apply BitLocker/PIN/wipe policies to your main OS.

## 1. Configure Automatic MDM Enrollment Scope
In **Entra Admin Center → Identity → Mobility (MDM and WIP) → Microsoft Intune**:
1. Set **MDM user scope** to **Some** → select `SG-Pilot-MDM-Devices`.
2. Leave **MAM user scope** as **None** (keeps lab clean and predictable).
3. Save changes.

## 2. Create Windows 11 Compliance Policy
In **Microsoft Intune Admin Center (`intune.microsoft.com`) → Devices → Compliance → Create policy**:
- **Platform:** `Windows 10 and later`
- **Name:** `COMP-Win11-Baseline-Lab`
- Reference settings (see [templates/intune-win11-compliance.json](../templates/intune-win11-compliance.json)):
  - **Device Health:**
    - Require BitLocker: `Require` *(set to `Not configured` only if testing on a VM without virtual TPM, and document why)*
    - Require Secure Boot: `Require`
    - Require code integrity: `Require`
  - **Device Properties:**
    - Minimum OS version: `10.0.22621` (Windows 11 22H2+)
  - **System Security:**
    - Require encryption of data storage on device: `Require`
    - Firewall: `Require`
    - Microsoft Defender Antimalware: `Require`
    - Real-time protection: `Require`
- **Actions for noncompliance:**
  - `Mark device noncompliant`: `Immediately` (0 days) for lab verification (in production, typically 1–3 days grace + email notification).
- **Assignments:** Assign to `SG-Pilot-MDM-Devices`.

## 3. Create Endpoint Security / Configuration Baseline (Optional Companion)
In **Intune Admin Center → Devices → Configuration → Create → New policy**:
- Platform: `Windows 10 and later` · Profile: `Settings catalog`
- Name: `CFG-Win11-Security-Baseline-Lab`
- Configure:
  - Windows Defender Firewall enabled on Domain, Private, Public profiles
  - Windows Update automatic download/install schedule

## 4. Enroll Isolated Windows 11 Test VM & Verify Compliance
1. Inside the isolated Windows 11 VM:
   - Open **Settings → Accounts → Access work or school → Connect → Join this device to Microsoft Entra ID**.
   - Sign in as `Alex Mercer (Lab)` (complete MFA from `CA01`).
2. Trigger a policy sync:
   - **Settings → Accounts → Access work or school → [Lab Account] → Info → Sync**.
3. Verify in **Intune Admin Center → Devices → All devices**:
   - Confirm device appears with **Ownership = Corporate** (or Personal), **MDM = Microsoft Intune**, and **Compliance = Compliant** (or inspect specific failing setting under **Device compliance → COMP-Win11-Baseline-Lab** if testing non-compliance!).
4. **End-to-End Zero Trust Proof:**
   - Enable `CA03` (`Require Compliant Device`) and sign into `https://portal.office.com` from the **compliant VM** (succeeds) vs. an **unmanaged browser/session** (blocked by `CA03` with device compliance prompt).

## 5. Screenshot Targets for Step 3
- `06-intune-compliance-policy.png`: `COMP-Win11-Baseline-Lab` settings summary & assignment.
- `07-intune-device-compliance-status.png`: Enrolled test VM showing `Compliant` (and/or `CA03` Sign-in Log showing `Compliant Device` grant satisfaction).
