<#
.SYNOPSIS
    Idempotent, sanitized Microsoft Graph provisioning script for m365-identity-lab.

.DESCRIPTION
    Provisions the full Option X lab in an authenticated Microsoft 365 Business Premium /
    Entra ID P1 + Intune trial tenant using ONLY Microsoft.Graph.Authentication
    (Connect-MgGraph + Invoke-MgGraphRequest).

    Creates:
      - 5 synthetic lab users (with cryptographically random passwords; zero hardcoded secrets)
      - 5 security groups (including 1 Dynamic User group: SG-Engineering)
      - Least-privilege Entra RBAC assignments (Helpdesk Admin, Intune Admin, Break-Glass Global Admin)
      - Disables legacy Security Defaults and creates Conditional Access policies CA01, CA02, CA03
      - Enterprise Application SSO demo (Lab-SSO-Demo-App, Assignment required = Yes, SG-Engineering assigned)
      - Intune Windows 11 Compliance Policy (COMP-Win11-Baseline-Lab) + Firewall Configuration Profile

.NOTES
    Zero real tenant IDs, domains, or credentials are stored in this script.
    Run interactively in PowerShell; sign in yourself when Microsoft prompts.
#>

[CmdletBinding()]
param(
    [switch]$SkipIntune,
    [string]$TenantId
)

$ErrorActionPreference = "Stop"

function New-RandomLabPassword {
    param([int]$Length = 20)
    $upper = "ABCDEFGHJKLMNPQRSTUVWXYZ"
    $lower = "abcdefghijkmnopqrstuvwxyz"
    $digits = "23456789"
    $symbols = "!@#%^*_-+="
    $all = $upper + $lower + $digits + $symbols
    $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    $bytes = New-Object byte[] ($Length)
    $rng.GetBytes($bytes)

    # Guarantee complexity across all 4 character classes
    $chars = @(
        $upper[$bytes[0] % $upper.Length],
        $lower[$bytes[1] % $lower.Length],
        $digits[$bytes[2] % $digits.Length],
        $symbols[$bytes[3] % $symbols.Length]
    )
    for ($i = 4; $i -lt $Length; $i++) {
        $chars += $all[$bytes[$i] % $all.Length]
    }
    return -join $chars
}

function Invoke-Graph {
    param(
        [Parameter(Mandatory)][string]$Method,
        [Parameter(Mandatory)][string]$Uri,
        [hashtable]$Body
    )
    if ($Body) {
        $json = $Body | ConvertTo-Json -Depth 12
        return Invoke-MgGraphRequest -Method $Method -Uri $Uri -Body $json -ContentType "application/json"
    }
    return Invoke-MgGraphRequest -Method $Method -Uri $Uri
}

Write-Host "`n[1/8] Checking Microsoft.Graph.Authentication module..." -ForegroundColor Cyan
if (-not (Get-Module -ListAvailable -Name Microsoft.Graph.Authentication)) {
    Write-Host "Installing Microsoft.Graph.Authentication for CurrentUser..." -ForegroundColor Yellow
    Install-Module Microsoft.Graph.Authentication -Scope CurrentUser -Force -AllowClobber
}
Import-Module Microsoft.Graph.Authentication

$scopes = @(
    "Organization.Read.All",
    "Domain.Read.All",
    "User.ReadWrite.All",
    "Group.ReadWrite.All",
    "RoleManagement.ReadWrite.Directory",
    "Policy.Read.All",
    "Policy.ReadWrite.ConditionalAccess",
    "Policy.ReadWrite.SecurityDefaults",
    "Application.ReadWrite.All",
    "AppRoleAssignment.ReadWrite.All",
    "DeviceManagementConfiguration.ReadWrite.All"
)

Write-Host "[2/8] Clearing any cached personal MSA session and starting device-code sign-in..." -ForegroundColor Cyan
Write-Host "      Open https://microsoft.com/devicelogin in the SAME browser where you are signed into your .onmicrosoft.com Global Admin account." -ForegroundColor Yellow
Disconnect-MgGraph -ErrorAction SilentlyContinue | Out-Null

$connectParams = @{
    Scopes        = $scopes
    UseDeviceCode = $true
    NoWelcome     = $true
}
if ($TenantId) {
    $connectParams["TenantId"] = $TenantId
}
Connect-MgGraph @connectParams

# Resolve tenant's initial .onmicrosoft.com domain dynamically in memory only
$domains = (Invoke-Graph -Method GET -Uri "https://graph.microsoft.com/v1.0/domains").value
$tenantDomain = ($domains | Where-Object { $_.isInitial -eq $true } | Select-Object -First 1).id
if (-not $tenantDomain) {
    $tenantDomain = ($domains | Where-Object { $_.isDefault -eq $true } | Select-Object -First 1).id
}
Write-Host "Connected cleanly to lab tenant (domain redacted from logs)." -ForegroundColor Green

# ------------------------------------------------------------------------------
# [3/8] Synthetic Lab Users
# ------------------------------------------------------------------------------
Write-Host "`n[3/8] Creating 5 synthetic lab users..." -ForegroundColor Cyan
$userSpecs = @(
    @{ DisplayName = "Alex Mercer (Lab)";   Alias = "alex.mercer";    Given = "Alex";       Surname = "Mercer";      Dept = "Engineering";       Title = "Software Engineer";        ForceChange = $true },
    @{ DisplayName = "Jordan Patel (Lab)";  Alias = "jordan.patel";   Given = "Jordan";     Surname = "Patel";       Dept = "Operations";        Title = "Operations Specialist";    ForceChange = $true },
    @{ DisplayName = "Taylor Brooks (Lab)"; Alias = "taylor.brooks";  Given = "Taylor";     Surname = "Brooks";      Dept = "IT Support";        Title = "IT Helpdesk Technician";   ForceChange = $true },
    @{ DisplayName = "Morgan Lee (Lab)";    Alias = "morgan.lee";     Given = "Morgan";     Surname = "Lee";         Dept = "IT Infrastructure"; Title = "Endpoint Administrator";   ForceChange = $true },
    @{ DisplayName = "BG-Emergency-01";     Alias = "bg.emergency01"; Given = "BreakGlass"; Surname = "Emergency01"; Dept = "IT Security";       Title = "Emergency Access Account"; ForceChange = $false }
)

$userIds = @{}
foreach ($u in $userSpecs) {
    $upn = "$($u.Alias)@$tenantDomain"
    $existing = (Invoke-Graph -Method GET -Uri "https://graph.microsoft.com/v1.0/users?`$filter=userPrincipalName eq '$upn'").value
    if ($existing -and $existing.Count -gt 0) {
        $userIds[$u.Alias] = $existing[0].id
        Write-Host "  [exists] $($u.DisplayName)" -ForegroundColor DarkGray
    } else {
        $body = @{
            accountEnabled    = $true
            displayName       = $u.DisplayName
            mailNickname      = $u.Alias.Replace(".", "")
            userPrincipalName = $upn
            givenName         = $u.Given
            surname           = $u.Surname
            department        = $u.Dept
            jobTitle          = $u.Title
            usageLocation     = "US"
            passwordProfile   = @{
                forceChangePasswordNextSignIn = $u.ForceChange
                password                      = (New-RandomLabPassword)
            }
        }
        $created = Invoke-Graph -Method POST -Uri "https://graph.microsoft.com/v1.0/users" -Body $body
        $userIds[$u.Alias] = $created.id
        Write-Host "  [created] $($u.DisplayName)" -ForegroundColor Green
    }
}

# ------------------------------------------------------------------------------
# [4/8] Security & Dynamic Groups
# ------------------------------------------------------------------------------
Write-Host "`n[4/8] Creating 5 security & dynamic groups..." -ForegroundColor Cyan
$groupSpecs = @(
    @{ Name = "SG-BreakGlass-Admins";  Nick = "sgbreakglass";  Dynamic = $false; Members = @("bg.emergency01") },
    @{ Name = "SG-IT-Helpdesk";        Nick = "sgithelpdesk";  Dynamic = $false; Members = @("taylor.brooks") },
    @{ Name = "SG-IT-Endpoints";       Nick = "sgitendpoints"; Dynamic = $false; Members = @("morgan.lee") },
    @{ Name = "SG-Pilot-MDM-Devices";  Nick = "sgpilotmdm";    Dynamic = $false; Members = @("alex.mercer", "jordan.patel") },
    @{ Name = "SG-Engineering";        Nick = "sgengineering"; Dynamic = $true;  Rule = '(user.department -eq "Engineering") and (user.accountEnabled -eq true)'; Members = @() }
)

$groupIds = @{}
foreach ($g in $groupSpecs) {
    $existing = (Invoke-Graph -Method GET -Uri "https://graph.microsoft.com/v1.0/groups?`$filter=displayName eq '$($g.Name)'").value
    if ($existing -and $existing.Count -gt 0) {
        $groupIds[$g.Name] = $existing[0].id
        Write-Host "  [exists] $($g.Name)" -ForegroundColor DarkGray
    } else {
        $body = @{
            displayName     = $g.Name
            mailEnabled     = $false
            mailNickname    = $g.Nick
            securityEnabled = $true
        }
        if ($g.Dynamic) {
            $body["groupTypes"] = @("DynamicMembership")
            $body["membershipRule"] = $g.Rule
            $body["membershipRuleProcessingState"] = "On"
        }
        $created = Invoke-Graph -Method POST -Uri "https://graph.microsoft.com/v1.0/groups" -Body $body
        $groupIds[$g.Name] = $created.id
        Write-Host "  [created] $($g.Name)" -ForegroundColor Green
    }

    if (-not $g.Dynamic) {
        $currentMembers = (Invoke-Graph -Method GET -Uri "https://graph.microsoft.com/v1.0/groups/$($groupIds[$g.Name])/members?`$select=id").value | ForEach-Object { $_.id }
        foreach ($alias in $g.Members) {
            $uid = $userIds[$alias]
            if ($currentMembers -notcontains $uid) {
                $refBody = @{ "@odata.id" = "https://graph.microsoft.com/v1.0/directoryObjects/$uid" }
                Invoke-Graph -Method POST -Uri "https://graph.microsoft.com/v1.0/groups/$($groupIds[$g.Name])/members/`$ref" -Body $refBody | Out-Null
                Write-Host "    + added member ($alias) -> $($g.Name)" -ForegroundColor DarkGreen
            }
        }
    }
}

# ------------------------------------------------------------------------------
# [5/8] Least-Privilege Entra RBAC Assignments
# ------------------------------------------------------------------------------
Write-Host "`n[5/8] Assigning least-privilege Entra RBAC roles..." -ForegroundColor Cyan
$rbacSpecs = @(
    @{ RoleName = "Helpdesk Administrator"; Alias = "taylor.brooks" },
    @{ RoleName = "Intune Administrator";   Alias = "morgan.lee" },
    @{ RoleName = "Global Administrator";   Alias = "bg.emergency01" }
)

foreach ($r in $rbacSpecs) {
    $roleDef = (Invoke-Graph -Method GET -Uri "https://graph.microsoft.com/v1.0/roleManagement/directory/roleDefinitions?`$filter=displayName eq '$($r.RoleName)'").value | Select-Object -First 1
    if (-not $roleDef) {
        Write-Warning "Role definition not found: $($r.RoleName)"
        continue
    }
    $uid = $userIds[$r.Alias]
    $existingAssign = (Invoke-Graph -Method GET -Uri "https://graph.microsoft.com/v1.0/roleManagement/directory/roleAssignments?`$filter=principalId eq '$uid' and roleDefinitionId eq '$($roleDef.id)'").value
    if ($existingAssign -and $existingAssign.Count -gt 0) {
        Write-Host "  [exists] $($r.RoleName) -> $($r.Alias)" -ForegroundColor DarkGray
    } else {
        $assignBody = @{
            "@odata.type"    = "#microsoft.graph.unifiedRoleAssignment"
            roleDefinitionId = $roleDef.id
            principalId      = $uid
            directoryScopeId = "/"
        }
        Invoke-Graph -Method POST -Uri "https://graph.microsoft.com/v1.0/roleManagement/directory/roleAssignments" -Body $assignBody | Out-Null
        Write-Host "  [assigned] $($r.RoleName) -> $($r.Alias)" -ForegroundColor Green
    }
}

# ------------------------------------------------------------------------------
# [6/8] Disable Legacy Security Defaults & Create Conditional Access CA01-CA03
# ------------------------------------------------------------------------------
Write-Host "`n[6/8] Disabling Security Defaults and creating Conditional Access policies CA01-CA03..." -ForegroundColor Cyan
try {
    Invoke-Graph -Method PATCH -Uri "https://graph.microsoft.com/v1.0/policies/identitySecurityDefaultsEnforcementPolicy" -Body @{ isEnabled = $false } | Out-Null
    Write-Host "  [ok] Security Defaults disabled (migrated to Conditional Access)" -ForegroundColor Green
} catch {
    Write-Warning "Could not disable Security Defaults via API (toggle manually in Entra -> Identity -> Overview -> Properties -> Manage security defaults if CA01/CA02 fail to enable): $($_.Exception.Message)"
}

$bgGroupId = $groupIds["SG-BreakGlass-Admins"]
$mdmGroupId = $groupIds["SG-Pilot-MDM-Devices"]

$caSpecs = @(
    @{
        displayName = "CA01 - Require MFA for All Users (Exclude Break-Glass)"
        state       = "enabled"
        conditions  = @{
            users          = @{ includeUsers = @("All"); excludeGroups = @($bgGroupId) }
            applications   = @{ includeApplications = @("All") }
            clientAppTypes = @("all")
        }
        grantControls = @{ operator = "OR"; builtInControls = @("mfa") }
    },
    @{
        displayName = "CA02 - Block Legacy Authentication Protocols"
        state       = "enabled"
        conditions  = @{
            users          = @{ includeUsers = @("All"); excludeGroups = @($bgGroupId) }
            applications   = @{ includeApplications = @("All") }
            clientAppTypes = @("exchangeActiveSync", "other")
        }
        grantControls = @{ operator = "OR"; builtInControls = @("block") }
    },
    @{
        displayName = "CA03 - Require Compliant Device for Corporate Apps (Pilot)"
        state       = "enabledForReportingButNotEnforced"
        conditions  = @{
            users          = @{ includeGroups = @($mdmGroupId); excludeGroups = @($bgGroupId) }
            applications   = @{ includeApplications = @("Office365") }
            clientAppTypes = @("browser", "mobileAppsAndDesktopClients")
        }
        grantControls = @{ operator = "OR"; builtInControls = @("compliantDevice") }
    }
)

$existingCa = (Invoke-Graph -Method GET -Uri "https://graph.microsoft.com/v1.0/identity/conditionalAccess/policies").value
foreach ($ca in $caSpecs) {
    $match = $existingCa | Where-Object { $_.displayName -eq $ca.displayName } | Select-Object -First 1
    if ($match) {
        Write-Host "  [exists] $($ca.displayName)" -ForegroundColor DarkGray
    } else {
        Invoke-Graph -Method POST -Uri "https://graph.microsoft.com/v1.0/identity/conditionalAccess/policies" -Body $ca | Out-Null
        Write-Host "  [created] $($ca.displayName) ($($ca.state))" -ForegroundColor Green
    }
}

# ------------------------------------------------------------------------------
# [7/8] Enterprise Application SAML SSO (Lab-SSO-Demo-App)
# ------------------------------------------------------------------------------
Write-Host "`n[7/8] Configuring Enterprise Application SSO (Lab-SSO-Demo-App)..." -ForegroundColor Cyan
$appName = "Lab-SSO-Demo-App"
$existingSp = (Invoke-Graph -Method GET -Uri "https://graph.microsoft.com/v1.0/servicePrincipals?`$filter=displayName eq '$appName'").value | Select-Object -First 1

if ($existingSp) {
    $spId = $existingSp.id
    Write-Host "  [exists] $appName" -ForegroundColor DarkGray
} else {
    $appObj = Invoke-Graph -Method POST -Uri "https://graph.microsoft.com/v1.0/applications" -Body @{
        displayName = $appName
        web         = @{
            redirectUris = @("https://sso-demo.example.invalid/saml/acs")
        }
    }
    # Set standard api://<appId> identifier URI (works without custom domain verification)
    try {
        Invoke-Graph -Method PATCH -Uri "https://graph.microsoft.com/v1.0/applications/$($appObj.id)" -Body @{
            identifierUris = @("api://$($appObj.appId)")
        } | Out-Null
    } catch {
        Write-Warning "Identifier URI note: $($_.Exception.Message)"
    }

    $spObj = Invoke-Graph -Method POST -Uri "https://graph.microsoft.com/v1.0/servicePrincipals" -Body @{
        appId                     = $appObj.appId
        appRoleAssignmentRequired = $true
        preferredSingleSignOnMode = "saml"
        tags                      = @("WindowsAzureActiveDirectoryIntegratedApp")
    }
    $spId = $spObj.id
    Write-Host "  [created] $appName (Assignment required = Yes, SAML SSO mode)" -ForegroundColor Green
}

# Assign SG-Engineering to Lab-SSO-Demo-App using the standard Default Access role
$engGroupId = $groupIds["SG-Engineering"]
$existingAppAssign = (Invoke-Graph -Method GET -Uri "https://graph.microsoft.com/v1.0/servicePrincipals/$spId/appRoleAssignedTo").value
if (-not ($existingAppAssign | Where-Object { $_.principalId -eq $engGroupId })) {
    Invoke-Graph -Method POST -Uri "https://graph.microsoft.com/v1.0/servicePrincipals/$spId/appRoleAssignedTo" -Body @{
        principalId = $engGroupId
        resourceId  = $spId
        appRoleId   = "00000000-0000-0000-0000-000000000000"
    } | Out-Null
    Write-Host "    + assigned SG-Engineering -> $appName" -ForegroundColor DarkGreen
}

# ------------------------------------------------------------------------------
# [8/8] Intune Windows 11 Compliance Policy & Security Baseline Profile
# ------------------------------------------------------------------------------
if (-not $SkipIntune) {
    Write-Host "`n[8/8] Creating Intune Windows 11 Compliance Policy & Firewall Configuration Profile..." -ForegroundColor Cyan

    # 8a. Windows 11 Compliance Policy
    $compName = "COMP-Win11-Baseline-Lab"
    $existingComp = (Invoke-Graph -Method GET -Uri "https://graph.microsoft.com/v1.0/deviceManagement/deviceCompliancePolicies").value |
        Where-Object { $_.displayName -eq $compName } | Select-Object -First 1

    if ($existingComp) {
        $compId = $existingComp.id
        Write-Host "  [exists] $compName" -ForegroundColor DarkGray
    } else {
        $compBody = @{
            "@odata.type"            = "#microsoft.graph.windows10CompliancePolicy"
            displayName              = $compName
            description              = "Baseline Windows 11 endpoint compliance policy for isolated lab VMs."
            bitLockerEnabled         = $true
            secureBootEnabled        = $true
            codeIntegrityEnabled     = $true
            storageRequireEncryption = $true
            osMinimumVersion         = "10.0.22621"
            firewallEnabled          = $true
            defenderEnabled          = $true
            rtpEnabled               = $true
            scheduledActionsForRule  = @(
                @{
                    ruleName                      = "PasswordRequired"
                    scheduledActionConfigurations = @(
                        @{
                            actionType             = "block"
                            gracePeriodHours       = 0
                            notificationTemplateId = ""
                        }
                    )
                }
            )
        }
        $createdComp = Invoke-Graph -Method POST -Uri "https://graph.microsoft.com/v1.0/deviceManagement/deviceCompliancePolicies" -Body $compBody
        $compId = $createdComp.id
        Write-Host "  [created] $compName" -ForegroundColor Green
    }

    Invoke-Graph -Method POST -Uri "https://graph.microsoft.com/v1.0/deviceManagement/deviceCompliancePolicies/$compId/assign" -Body @{
        assignments = @(
            @{
                target = @{
                    "@odata.type" = "#microsoft.graph.groupAssignmentTarget"
                    groupId       = $mdmGroupId
                }
            }
        )
    } | Out-Null
    Write-Host "    + assigned SG-Pilot-MDM-Devices -> $compName" -ForegroundColor DarkGreen

    # 8b. Windows 11 Endpoint Protection / Firewall Configuration Profile
    $cfgName = "CFG-Win11-Security-Baseline-Lab"
    $existingCfg = (Invoke-Graph -Method GET -Uri "https://graph.microsoft.com/v1.0/deviceManagement/deviceConfigurations").value |
        Where-Object { $_.displayName -eq $cfgName } | Select-Object -First 1

    if ($existingCfg) {
        $cfgId = $existingCfg.id
        Write-Host "  [exists] $cfgName" -ForegroundColor DarkGray
    } else {
        $cfgBody = @{
            "@odata.type"            = "#microsoft.graph.windows10EndpointProtectionConfiguration"
            displayName              = $cfgName
            description              = "Companion Windows 11 Defender Firewall security baseline for isolated lab VMs."
            firewallBlockStatefulFTP = $true
            firewallProfileDomain    = @{ firewallEnabled = "allowed" }
            firewallProfilePrivate   = @{ firewallEnabled = "allowed" }
            firewallProfilePublic    = @{ firewallEnabled = "allowed" }
        }
        $createdCfg = Invoke-Graph -Method POST -Uri "https://graph.microsoft.com/v1.0/deviceManagement/deviceConfigurations" -Body $cfgBody
        $cfgId = $createdCfg.id
        Write-Host "  [created] $cfgName" -ForegroundColor Green
    }

    Invoke-Graph -Method POST -Uri "https://graph.microsoft.com/v1.0/deviceManagement/deviceConfigurations/$cfgId/assign" -Body @{
        assignments = @(
            @{
                target = @{
                    "@odata.type" = "#microsoft.graph.groupAssignmentTarget"
                    groupId       = $mdmGroupId
                }
            }
        )
    } | Out-Null
    Write-Host "    + assigned SG-Pilot-MDM-Devices -> $cfgName" -ForegroundColor DarkGreen
}

Write-Host "`n==================================================================" -ForegroundColor Cyan
Write-Host "M365 / Entra ID / Intune Lab Provisioning Complete!" -ForegroundColor Green
Write-Host "One quick 2-click UI step remaining (not exposed in Graph v1.0):" -ForegroundColor Yellow
Write-Host "  Entra -> Identity -> Mobility (MDM and WIP) -> Microsoft Intune"
Write-Host "  Set MDM user scope = Some -> SG-Pilot-MDM-Devices -> Save."
Write-Host "Then capture the 7 raw screenshots into raw-screenshots\ per docs\04-screenshot-redaction-checklist.md."
Write-Host "==================================================================`n" -ForegroundColor Cyan
