# Find Uninstall Commands for EXE Files in Downloads Folder
# For Intune Win32 App Deployment
# Run as Administrator for best results

param(
    [string]$DownloadsPath = ""
)

# Function to get file version info
function Get-FileVersionInfo {
    param($FilePath)
    try {
        $versionInfo = [System.Diagnostics.FileVersionInfo]::GetVersionInfo($FilePath)
        return @{
            ProductName = $versionInfo.ProductName
            CompanyName = $versionInfo.CompanyName
            FileVersion = $versionInfo.FileVersion
            FileName = [System.IO.Path]::GetFileNameWithoutExtension($FilePath)
        }
    }
    catch {
        return @{
            ProductName = ""
            CompanyName = ""
            FileVersion = ""
            FileName = [System.IO.Path]::GetFileNameWithoutExtension($FilePath)
        }
    }
}

# Function to search registry for uninstall information
function Get-UninstallInfo {
    param($SearchTerm)
    
    $uninstallPaths = @(
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
    )
    
    $results = @()
    
    foreach ($path in $uninstallPaths) {
        try {
            $items = Get-ItemProperty $path -ErrorAction SilentlyContinue |
                Where-Object { 
                    $_.DisplayName -like "*$SearchTerm*" -or 
                    $_.DisplayName -like "*$($SearchTerm.Replace('.exe',''))*" -or
                    $_.Publisher -like "*$SearchTerm*"
                }
            
            foreach ($item in $items) {
                if ($item.DisplayName) {
                    $results += $item
                }
            }
        }
        catch {
            # Silently continue if path doesn't exist
        }
    }
    
    return $results | Sort-Object DisplayName -Unique
}

# Function to format uninstall command for Intune
function Format-IntuneCommand {
    param($UninstallString)
    
    if ([string]::IsNullOrWhiteSpace($UninstallString)) {
        return "Not found"
    }
    
    # Clean up the command
    $command = $UninstallString.Trim()
    
    # Check if it's an MSI
    if ($command -match '{[\w\-]+}') {
        $guid = [regex]::Match($command, '{[\w\-]+}').Value
        return "msiexec.exe /x `"$guid`" /qn REBOOT=ReallySuppress"
    }
    # Check if it's already an msiexec command
    elseif ($command -like "msiexec*") {
        # Add silent parameters if not present
        if ($command -notlike "*/q*") {
            $command += " /qn"
        }
        if ($command -notlike "*REBOOT*") {
            $command += " REBOOT=ReallySuppress"
        }
        return $command
    }
    # For EXE uninstallers
    else {
        # Common silent switches for different installers
        $silentSwitches = @{
            "unins*.exe" = "/VERYSILENT /NORESTART"
            "setup.exe" = "/s /v/qn"
            "install.exe" = "/quiet /norestart"
            "*.exe" = "/S"  # Default NSIS switch
        }
        
        # Try to add appropriate silent switch
        $addedSwitch = $false
        foreach ($pattern in $silentSwitches.Keys) {
            if ($command -like "*$pattern*" -and $command -notlike "*/*" -and $command -notlike "*-*") {
                $command += " " + $silentSwitches[$pattern]
                $addedSwitch = $true
                break
            }
        }
        
        # If no switch added and command doesn't have parameters
        if (-not $addedSwitch -and $command -notlike "*/*" -and $command -notlike "*-*") {
            $command += " /S"  # Add default silent switch
        }
        
        return $command
    }
}

# Main script
Clear-Host
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "  EXE Uninstall Command Finder for Intune" -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host ""

# Get Downloads path if not provided
if ([string]::IsNullOrWhiteSpace($DownloadsPath)) {
    $defaultPath = [Environment]::GetFolderPath("UserProfile") + "\Downloads"
    $input = Read-Host "Enter Downloads folder path (default: $defaultPath)"
    $DownloadsPath = if ([string]::IsNullOrWhiteSpace($input)) { $defaultPath } else { $input }
}

# Validate path
if (-not (Test-Path $DownloadsPath)) {
    Write-Host "Error: Path '$DownloadsPath' does not exist!" -ForegroundColor Red
    exit 1
}

Write-Host "Scanning: $DownloadsPath" -ForegroundColor Yellow
Write-Host ""

# Get all EXE files
$exeFiles = Get-ChildItem -Path $DownloadsPath -Filter "*.exe" -File -ErrorAction SilentlyContinue

if ($exeFiles.Count -eq 0) {
    Write-Host "No EXE files found in the specified directory." -ForegroundColor Yellow
    exit 0
}

Write-Host "Found $($exeFiles.Count) EXE file(s). Analyzing..." -ForegroundColor Green
Write-Host ""

$results = @()

foreach ($exe in $exeFiles) {
    Write-Host "Processing: $($exe.Name)" -ForegroundColor Gray
    
    # Get file information
    $fileInfo = Get-FileVersionInfo -FilePath $exe.FullName
    
    # Search for product name first, then company name, then filename
    $searchTerms = @($fileInfo.ProductName, $fileInfo.CompanyName, $fileInfo.FileName) | 
                   Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
    
    $uninstallInfo = $null
    foreach ($term in $searchTerms) {
        $uninstallInfo = Get-UninstallInfo -SearchTerm $term
        if ($uninstallInfo) { break }
    }
    
    # Create result object
    $result = [PSCustomObject]@{
        'EXE File' = $exe.Name
        'Product Name' = if ($fileInfo.ProductName) { $fileInfo.ProductName } else { "Unknown" }
        'Company' = if ($fileInfo.CompanyName) { $fileInfo.CompanyName } else { "Unknown" }
        'Version' = if ($fileInfo.FileVersion) { $fileInfo.FileVersion } else { "Unknown" }
        'Installed App' = ""
        'Uninstall Command' = ""
        'Intune Command' = ""
        'Registry Path' = ""
    }
    
    if ($uninstallInfo -and $uninstallInfo.Count -gt 0) {
        # Take the first match
        $app = $uninstallInfo[0]
        $result.'Installed App' = $app.DisplayName
        $result.'Uninstall Command' = $app.UninstallString
        $result.'Intune Command' = Format-IntuneCommand -UninstallString $app.UninstallString
        $result.'Registry Path' = $app.PSPath -replace 'Microsoft.PowerShell.Core\\Registry::', ''
    }
    else {
        $result.'Installed App' = "Not found in registry"
        $result.'Uninstall Command' = "Not found"
        $result.'Intune Command' = "Manual configuration required"
    }
    
    $results += $result
}

# Display results
Write-Host ""
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "              RESULTS SUMMARY             " -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host ""

foreach ($result in $results) {
    Write-Host "EXE FILE: " -NoNewline -ForegroundColor Yellow
    Write-Host $result.'EXE File'
    
    Write-Host "Product: " -NoNewline
    Write-Host "$($result.'Product Name') (v$($result.Version))" -ForegroundColor Cyan
    
    Write-Host "Company: " -NoNewline
    Write-Host $result.Company
    
    if ($result.'Installed App' -ne "Not found in registry") {
        Write-Host "Installed As: " -NoNewline
        Write-Host $result.'Installed App' -ForegroundColor Green
        
        Write-Host "Original Uninstall: " -NoNewline
        Write-Host $result.'Uninstall Command' -ForegroundColor Gray
        
        Write-Host "INTUNE UNINSTALL: " -NoNewline -ForegroundColor Magenta
        Write-Host $result.'Intune Command' -ForegroundColor White
        
        Write-Host "Registry: " -NoNewline
        Write-Host $result.'Registry Path' -ForegroundColor DarkGray
    }
    else {
        Write-Host "Status: " -NoNewline
        Write-Host "NOT INSTALLED or NOT FOUND in registry" -ForegroundColor Red
        Write-Host "Note: " -NoNewline
        Write-Host "This EXE may be an installer that hasn't been run yet." -ForegroundColor Yellow
    }
    
    Write-Host "-----------------------------------------" -ForegroundColor DarkGray
}

# Export to CSV
$exportPath = Join-Path $DownloadsPath "Intune_Uninstall_Commands.csv"
$results | Export-Csv -Path $exportPath -NoTypeInformation -Force

Write-Host ""
Write-Host "Results exported to: " -NoNewline
Write-Host $exportPath -ForegroundColor Green

# Additional recommendations
Write-Host ""
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "         INTUNE DEPLOYMENT TIPS           " -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "1. TEST all uninstall commands before deploying" -ForegroundColor Yellow
Write-Host "2. For Adobe products, consider using:" -ForegroundColor Yellow
Write-Host "   - Adobe Admin Console for package creation" -ForegroundColor Gray
Write-Host "   - setup.exe --uninstall=1 --silent" -ForegroundColor Gray
Write-Host ""
Write-Host "3. Common silent switches to try if needed:" -ForegroundColor Yellow
Write-Host "   - InstallShield: /s /v/qn" -ForegroundColor Gray
Write-Host "   - NSIS: /S" -ForegroundColor Gray
Write-Host "   - Inno Setup: /VERYSILENT /NORESTART" -ForegroundColor Gray
Write-Host "   - MSI: /qn REBOOT=ReallySuppress" -ForegroundColor Gray
Write-Host ""
Write-Host "4. Detection rules for Intune:" -ForegroundColor Yellow
Write-Host "   - Use registry paths shown above" -ForegroundColor Gray
Write-Host "   - Or file/folder existence checks" -ForegroundColor Gray
Write-Host ""

# Prompt to open CSV
$openFile = Read-Host "Do you want to open the CSV file now? (Y/N)"
if ($openFile -eq 'Y' -or $openFile -eq 'y') {
    Start-Process $exportPath
}