# scripts/bootstrap.ps1
param([string]$User = "vagrant-smb")

Write-Host "[*] == Checking System Prerequisites ==" -ForegroundColor Cyan

# 1. Check Hyper-V
if ((Get-WindowsOptionalFeature -Online -FeatureName Microsoft-Hyper-V-All).State -ne "Enabled") {
    Write-Error "CRITICAL: Hyper-V is NOT enabled via Windows Features."
    return $false
}

# 2. Check Vagrant
if (!(Get-Command vagrant -ErrorAction SilentlyContinue)) {
    Write-Error "CRITICAL: Vagrant binary not found in PATH."
    return $false
}

# 3. Check/Create SMB User
try {
    $SmbUserObj = Get-LocalUser -Name $User -ErrorAction SilentlyContinue
    if (!$SmbUserObj) {
        Write-Host "[!] User '$User' not found. Creating..." -ForegroundColor Yellow
        $Password = Read-Host -Prompt "Set password for $User (Input Hidden)" -AsSecureString
        New-LocalUser -Name $User -Password $Password -Description "Vagrant Hyper-V SMB Share User" -PasswordNeverExpires | Out-Null
        Add-LocalGroupMember -Group "Administrators" -Member $User | Out-Null
        Write-Host "[+] User created." -ForegroundColor Green
    } else {
        Write-Host "[+] SMB User '$User' exists." -ForegroundColor Green
    }
} catch {
    Write-Error "Failed to manage local user: $($_.Exception.Message)"
    return $false
}

# 4. Check Scripts Presence
if (!(Test-Path "$PSScriptRoot/step1-attack.ps1") -or !(Test-Path "$PSScriptRoot/step2-verify.ps1")) {
    Write-Error "CRITICAL: Attack/Verify scripts are missing in scripts/ folder."
    return $false
}

Write-Host "[+] System is ready." -ForegroundColor Green
return $true