# Step 1 — Entra ID Users, Groups, Least-Privilege RBAC & Break-Glass Hygiene

## Objective
Establish a clean, role-segmented identity foundation in **Microsoft Entra ID** using synthetic lab personas, security groups, dynamic membership (Entra ID P1+), least-privilege administrative roles, and an emergency break-glass account.

## 1. Synthetic Lab Persona Roster
Create 5 synthetic users (or import via [templates/entra-users-template.csv](../templates/entra-users-template.csv) after replacing `@contoso-lab.example.invalid` with your private lab domain):

| Display Name | Role / Persona | Target Security Group | Entra RBAC Role |
|---|---|---|---|
| `Alex Mercer (Lab)` | Standard Employee | `SG-Engineering`, `SG-Pilot-MDM-Devices` | None (Standard User) |
| `Jordan Patel (Lab)` | Standard Employee | `SG-Operations`, `SG-Pilot-MDM-Devices` | None (Standard User) |
| `Taylor Brooks (Lab)` | IT Helpdesk Tech | `SG-IT-Helpdesk` | **Helpdesk Administrator** |
| `Morgan Lee (Lab)` | Endpoint / MDM Admin | `SG-IT-Endpoints` | **Intune Administrator** |
| `BG-Emergency-01` | Break-Glass Admin | `SG-BreakGlass-Admins` | **Global Administrator** (Cloud-only, excluded from CA) |

> **Why Break-Glass matters:** Before enabling any Conditional Access policy, always keep at least one cloud-only emergency account excluded from Conditional Access and protected with a long random passphrase + FIDO2/hardware key (in production) so a misconfigured CA rule never locks you out of the tenant.

## 2. Create Security Groups
In **Entra Admin Center → Identity → Groups → All groups → New group**:
1. `SG-BreakGlass-Admins` — Type: Security · Membership: Assigned · Member: `BG-Emergency-01`
2. `SG-IT-Helpdesk` — Type: Security · Membership: Assigned · Member: `Taylor Brooks (Lab)`
3. `SG-IT-Endpoints` — Type: Security · Membership: Assigned · Member: `Morgan Lee (Lab)`
4. `SG-Engineering` — Type: Security · Membership: Dynamic User *(Entra ID P1+)*
   - Dynamic rule syntax: `(user.department -eq "Engineering") and (user.accountEnabled -eq true)`
5. `SG-Pilot-MDM-Devices` — Type: Security · Membership: Assigned · Members: `Alex Mercer (Lab)`, `Jordan Patel (Lab)`

## 3. Assign Least-Privilege Entra RBAC
In **Entra Admin Center → Identity → Roles & admins → Roles & admins**:
1. Assign **Helpdesk Administrator** to `Taylor Brooks (Lab)` (can reset non-admin passwords and manage support requests; cannot modify Conditional Access or Global Admins).
2. Assign **Intune Administrator** to `Morgan Lee (Lab)` (manages device enrollment, compliance policies, and endpoint security without Global Admin blast radius).
3. Verify **no standard users** hold directory roles.

## 4. Read-Only Verification Commands (Microsoft Graph PowerShell)
Run these read-only checks locally to confirm configuration (never commit raw outputs containing real tenant IDs or UPNs):

```powershell
# Connect with read-only least-privilege scopes
Connect-MgGraph -Scopes "User.Read.All", "Group.Read.All", "RoleManagement.Read.Directory"

# Verify lab users and departments
Get-MgUser -Property DisplayName, Department, AccountEnabled |
    Select-Object DisplayName, Department, AccountEnabled |
    Format-Table -AutoSize

# Verify security groups and membership types
Get-MgGroup -Property DisplayName, GroupTypes, SecurityEnabled |
    Where-Object { $_.DisplayName -like "SG-*" } |
    Select-Object DisplayName, GroupTypes, SecurityEnabled

# Verify active directory role assignments
Get-MgRoleManagementDirectoryRoleAssignment |
    Select-Object RoleDefinitionId, PrincipalId, DirectoryScopeId
```

## 5. Screenshot Targets for Step 1
- `01-entra-users-groups.png`: Security groups list (`SG-*`) + Dynamic membership rule preview (redacted).
- `02-entra-rbac-roles.png`: Helpdesk Administrator & Intune Administrator least-privilege assignments (redacted).
