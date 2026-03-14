# ============================================================
# Inbox Rule Audit Script
# Audits inbox rule changes (create, modify, delete) for a
# specified mailbox over a user-defined number of days.
# ============================================================

# Install and import the Exchange Online module if not already available
if (-not (Get-Module -ListAvailable -Name ExchangeOnlineManagement)) {
    Write-Host "ExchangeOnlineManagement module not found. Installing..." -ForegroundColor Yellow
    Install-Module ExchangeOnlineManagement -Scope CurrentUser -Force
}
Import-Module ExchangeOnlineManagement

# Prompt for user input
$Mailbox = Read-Host "Enter the mailbox email address to audit (e.g. shared@yourdomain.com)"
$Days    = Read-Host "Enter the number of days to look back (default: 90)"

# Default to 90 days if left blank or invalid
if ([string]::IsNullOrWhiteSpace($Days) -or -not [int]::TryParse($Days, [ref]$null)) {
    $Days = 90
}
$Days = [int]$Days

$StartDate = (Get-Date).AddDays(-$Days)
$EndDate   = Get-Date

Write-Host "`nConnecting to Exchange Online..." -ForegroundColor Cyan
Connect-ExchangeOnline

Write-Host "`nSearching audit logs for inbox rule changes on: $Mailbox" -ForegroundColor Cyan
Write-Host "Date range: $($StartDate.ToString('MM/dd/yyyy')) - $($EndDate.ToString('MM/dd/yyyy'))`n" -ForegroundColor Cyan

$Results = Search-UnifiedAuditLog -StartDate $StartDate -EndDate $EndDate -UserIds $Mailbox -Operations New-InboxRule,Set-InboxRule,Remove-InboxRule -ResultSize 5000

if ($Results) {
    Write-Host "Found $($Results.Count) audit record(s):`n" -ForegroundColor Green
    $Results | Format-List CreationDate, UserIds, Operations, AuditData
} else {
    Write-Host "No inbox rule changes found for $Mailbox in the last $Days days." -ForegroundColor Yellow
}

# Disconnect when done
Disconnect-ExchangeOnline -Confirm:$false
Write-Host "`nDisconnected from Exchange Online." -ForegroundColor Cyan