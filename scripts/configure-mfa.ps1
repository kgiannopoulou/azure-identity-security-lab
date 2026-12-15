<#
.SYNOPSIS
  Phase 5 - Check Security Defaults and create a report-only MFA policy for the lab groups.

.DESCRIPTION
  Without parameters the script only reads: Security Defaults state, Entra ID licence
  level and the CA-Require-MFA-Lab policy, if there is one.

  With -CreatePolicy it creates CA-Require-MFA-Lab for the three CloudSecure groups in
  report-only mode. It never enforces a policy, never edits an existing one and never
  changes Security Defaults. Those are deliberate manual steps in the admin center.

  This is PowerShell rather than Azure CLI because the CLI's sign-in does not carry the
  Microsoft Graph permissions needed for Conditional Access.

.EXAMPLE
  ./scripts/configure-mfa.ps1

.EXAMPLE
  ./scripts/configure-mfa.ps1 -CreatePolicy -EmergencyAccount breakglass@yourlab.onmicrosoft.com

.NOTES
  Requires: Install-Module Microsoft.Graph.Authentication -Scope CurrentUser
#>
[CmdletBinding()]
param(
    [switch]$CreatePolicy,
    [string]$EmergencyAccount
)

$ErrorActionPreference = 'Stop'

$PolicyName = 'CA-Require-MFA-Lab'
$LabGroups = @(
    'CloudSecure-Resource-Admins'
    'CloudSecure-Developers'
    'CloudSecure-Security-Readers'
)
$Graph = 'https://graph.microsoft.com/v1.0'

if ($CreatePolicy -and -not $EmergencyAccount) {
    throw 'With -CreatePolicy, also pass -EmergencyAccount <UPN> so that account is excluded from the policy.'
}
if (-not (Get-Command Connect-MgGraph -ErrorAction SilentlyContinue)) {
    throw 'Microsoft Graph module missing. Run: Install-Module Microsoft.Graph.Authentication -Scope CurrentUser'
}

# Ask for write access only when something will be created.
$scopes = @('Policy.Read.All', 'LicenseAssignment.Read.All')
if ($CreatePolicy) {
    $scopes += 'Policy.ReadWrite.ConditionalAccess', 'Application.Read.All', 'GroupMember.Read.All', 'User.Read.All'
}
Connect-MgGraph -Scopes $scopes -NoWelcome

function Get-Graph([string]$Path) {
    Invoke-MgGraphRequest -Method GET -Uri "$Graph/$Path" -OutputType PSObject
}

Write-Host '== Security Defaults =='
$defaults = Get-Graph 'policies/identitySecurityDefaultsEnforcementPolicy'
if ($defaults.isEnabled) { Write-Host 'Enabled' } else { Write-Host 'Disabled' }

Write-Host ''
Write-Host '== Entra ID licence =='
$plans = @((Get-Graph 'subscribedSkus').value |
    Where-Object { $_.capabilityStatus -eq 'Enabled' } |
    ForEach-Object { $_.servicePlans.servicePlanName })
$licence = if ($plans -contains 'AAD_PREMIUM_P2') { 'P2' } elseif ($plans -contains 'AAD_PREMIUM') { 'P1' } else { 'Free' }
Write-Host $licence

if ($licence -eq 'Free') {
    Write-Host ''
    Write-Host 'Conditional Access needs Entra ID P1. Use Security Defaults for this lab.'
    if (-not $defaults.isEnabled) {
        Write-Warning 'Security Defaults is disabled, so this tenant has no MFA baseline.'
    }
    if ($CreatePolicy) { throw "Cannot create ${PolicyName}: no Entra ID P1 licence." }
    return
}

Write-Host ''
Write-Host "== $PolicyName =="
$existing = @((Get-Graph 'identity/conditionalAccess/policies').value |
    Where-Object { $_.displayName -eq $PolicyName })
if ($existing.Count -gt 0) {
    foreach ($policy in $existing) {
        Write-Host "State:           $($policy.state)"
        Write-Host "Included groups: $(@($policy.conditions.users.includeGroups).Count)"
        Write-Host "Excluded users:  $(@($policy.conditions.users.excludeUsers).Count)"
        Write-Host "Grant controls:  $($policy.grantControls.builtInControls -join ', ')"
        if ($policy.conditions.users.includeUsers -contains 'All') {
            Write-Warning 'The policy targets ALL users, not just the lab groups.'
        }
    }
    if ($CreatePolicy) { Write-Host 'Policy already exists. Nothing changed.' }
    return
}
if (-not $CreatePolicy) {
    Write-Host 'Not created yet.'
    return
}

# Resolve every account before creating anything.
$groupIds = foreach ($name in $LabGroups) {
    $found = @((Get-Graph "groups?`$filter=displayName eq '$name'&`$select=id").value)
    if ($found.Count -ne 1) {
        throw "Expected one group named $name, found $($found.Count). Run ./scripts/create-identities.sh first."
    }
    $found[0].id
}
$emergencyId = (Get-Graph "users/$([uri]::EscapeDataString($EmergencyAccount))?`$select=id").id
if (-not $emergencyId) { throw "Emergency account $EmergencyAccount not found." }

$body = @{
    displayName   = $PolicyName
    state         = 'enabledForReportingButNotEnforced'   # report-only
    conditions    = @{
        users          = @{
            includeGroups = @($groupIds)
            excludeUsers  = @($emergencyId)
        }
        applications   = @{ includeApplications = @('All') }
        clientAppTypes = @('all')
    }
    grantControls = @{
        operator        = 'OR'
        builtInControls = @('mfa')
    }
} | ConvertTo-Json -Depth 6

$created = Invoke-MgGraphRequest -Method POST -Uri "$Graph/identity/conditionalAccess/policies" `
    -Body $body -ContentType 'application/json' -OutputType PSObject
Write-Host "Created in state: $($created.state)"
Write-Host 'Review the sign-in logs (Report-only tab) before switching it on in the admin center.'
