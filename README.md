# Device Management Scripts

PowerShell scripts for device inventory, Intune deployment, audit logging, and Windows Autopilot enrollment.

## Scripts

| Script | Description |
|--------|-------------|
| `Checking Install Commands.ps1` | Scans EXE files in a folder, finds their uninstall commands in the registry, and formats them for Intune Win32 app deployment. Exports results to CSV. |
| `Computer Information Scripts .ps1` | Quick commands to check disk usage (`Get-PSDrive`), system properties (`Get-ComputerInfo`), and OS version info. |
| `Search-UnifiedAuditLog -StartDate (Get-D.ps1` | Audits inbox rule changes (create, modify, delete) for a specified mailbox over a user-defined number of days using Exchange Online audit logs. |
| `Upload Hardware Hash.ps1` | Collects the device hardware hash and uploads it to Windows Autopilot for device enrollment. |

## Prerequisites

- PowerShell 5.1 or later
- **ExchangeOnlineManagement** module (for audit log script)
- **Get-WindowsAutopilotInfo** script (auto-installed by Upload Hardware Hash)
- Admin privileges recommended for registry access and Autopilot enrollment

## Configuration

These scripts are designed to be environment-agnostic. You will be prompted for any required values such as:

- Mailbox email addresses
- Export file paths
- Admin credentials

No hardcoded API keys, tenant IDs, or domain names are included.

## License

MIT
