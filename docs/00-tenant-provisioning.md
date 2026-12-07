# Step 0 — Tenant Provisioning & Cost Guardrails ($0–$30 Cap)

> **Budget Guardrail:** Check free eligibility first. Never leave a paid subscription or trial with auto-renew enabled without a calendar cancel reminder set for **Day 25**.

## Path A (Try First — $0): Microsoft 365 Developer Program Sandbox

Microsoft provides a free, renewable 90-day **Microsoft 365 E5 Developer Sandbox** (25 synthetic user licenses, Entra ID P2, Intune, Defender) **only to qualifying developer accounts**.

### Eligibility Check Steps
1. Open the official Microsoft 365 Developer Program portal: `https://developer.microsoft.com/en-us/microsoft-365/dev-program`
2. Sign in with your Microsoft account (or Visual Studio account if you have one).
3. Click **Join now** and complete the short developer profile.
4. Check the dashboard for **Set up E5 subscription** (Instant Sandbox):
   - **Eligible automatically** if you hold a qualifying standard Visual Studio Professional / Enterprise subscription or belong to an eligible Microsoft AI Cloud Partner Program / ISV Success organization.
   - **Not eligible** if Microsoft displays *"You don't currently qualify for a Microsoft 365 Developer Program sandbox subscription."* (Microsoft tightened instant-sandbox eligibility in 2024; most individual personal accounts without a qualifying Visual Studio subscription will see this message.)

If you **do** qualify:
- Select **Instant sandbox** (pre-populated sample data optional — we still create our own lab groups/policies in Steps 1–3).
- Choose a neutral, non-identifying lab domain prefix (e.g., `labdemo-sec` rather than your full name).
- Record the admin UPN in a password manager (never in this repo) and proceed to [Step 1](01-entra-users-groups-rbac.md).

---

## Path B (Fallback — ~$22–$30 for 1 Month): Microsoft 365 Business Premium (Monthly Term)

If Path A is unavailable, **Microsoft 365 Business Premium** is the cleanest single-license fallback because one license includes:
- **Microsoft Entra ID P1** (Conditional Access, dynamic groups, Enterprise App SSO)
- **Microsoft Intune Plan 1** (Windows 11 MDM enrollment, compliance policies, configuration profiles)
- **Microsoft Defender for Business** & core M365 admin centers

> **Important Billing Pitfall — Monthly vs. Annual Commitment:**
> - Standard list price is **$22/user/month with an annual commitment** (canceling after 1 month on an annual commitment can incur early-termination charges!).
> - Select **Monthly commitment / pay monthly** (typically ~20% higher, ~$26.40/user/mo before tax — still under the $30 single-lab budget) **OR** verify whether a **1-month free trial** is offered with immediate **Recurring billing = OFF** before entering payment info.

### Alternative Lean Breakdown (If Only Identity + MDM Needed)
- **Microsoft Entra ID P1** standalone (~$6/user/mo annual or ~$7.20/user/mo monthly) + **Microsoft Intune Plan 1** standalone (~$8/user/mo annual or ~$9.60/user/mo monthly) = **~$14–$17/month** on monthly commitment (verify current monthly-term pricing at checkout before confirming).

### Mandatory Teardown & Cancel Checklist (Before Paying $1)
1. **Day 0 (Sign-up):** Immediately open **Microsoft 365 Admin Center → Billing → Your products → [Subscription] → Recurring billing → Off**.
2. **Day 0 (Calendar):** Create two calendar reminders:
   - **Day 7:** Confirm all lab steps & sanitized screenshots are captured; cancel early if done.
   - **Day 25 (Hard Stop):** Verify subscription is canceled/expired and `$0.00` recurring charges remain.
3. **Day 0 (Naming Hygiene):** Use a neutral `.onmicrosoft.com` lab prefix that does not expose personal emails or real employers.
4. **Teardown Proof:** Once screenshots are captured and redacted, cancel the trial/monthly subscription and save a redacted billing-cancellation confirmation note (zero card digits, zero invoice IDs, zero personal email).
