# run-pipeline.ps1
param([string]$SmbUser = "vagrant-smb")

$RepoRoot = (Get-Item -Path $PSScriptRoot).FullName
Set-Location $RepoRoot
$ReportFile = "$RepoRoot\logs\report_final_$(Get-Date -Format 'yyyyMMdd_HHmm').csv"
$BoxesDir = "$RepoRoot\boxes"

# === STEP 0: BOOTSTRAP CHECK ===
Write-Host "`n[0] Running Pre-flight Checks..." -ForegroundColor Cyan
# Запускаем bootstrap и проверяем результат
$BootstrapResult = & "$RepoRoot\scripts\bootstrap.ps1" -User $SmbUser

if (-not $BootstrapResult) {
    Write-Error "Bootstrap failed. Pipeline stopped to prevent errors."
    exit
}

# === STEP 1: GLOBAL CONFIGURATION ===

if (!(Test-Path $BoxesDir)) { Write-Error "No 'boxes' directory found!"; exit }
$BoxFiles = Get-ChildItem "$BoxesDir\*.box"
if ($BoxFiles.Count -eq 0) { Write-Error "No .box files found!"; exit }

# 1.1 Auth Setup (Password)
Write-Host "`n[*] Authentication Setup" -ForegroundColor Yellow
Write-Host "Enter password for local user '$SmbUser' (used for Vagrant mounts):"
$PassSecure = Read-Host -AsSecureString
$BSTR = [System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($PassSecure)
$env:VAGRANT_SMB_PASS = [System.Runtime.InteropServices.Marshal]::PtrToStringAuto($BSTR)

# 1.2 Switch Selection (Один раз для всех VM)
Write-Host "`n[*] Network Configuration (Select Switch)" -ForegroundColor Yellow
try {
    # Получаем ВСЕ свитчи (убрал фильтр Internal, чтобы не было ошибки как на скриншоте)
    $Switches = Get-VMSwitch 
    
    if ($Switches.Count -eq 0) {
        Write-Error "No Hyper-V switches found at all! Enable Hyper-V properly."
        exit
    }
    
    # Выводим список
    $i = 0
    foreach ($sw in $Switches) {
        # Подсвечиваем Internal серым, External зеленым
        $Color = if ($sw.SwitchType -eq "Internal") { "Gray" } else { "Green" }
        Write-Host "   [$i] $($sw.Name) ($($sw.SwitchType))" -ForegroundColor $Color
        $i++
    }
    
    if ($Switches.Count -gt 1) {
        # Запрашиваем выбор, если свитчей больше одного
        do {
            $Selection = Read-Host "Select Switch ID (0..$($Switches.Count - 1))"
            if ($Selection -match "^\d+$" -and [int]$Selection -lt $Switches.Count) {
                $SelectedSwitch = $Switches[[int]$Selection]
                $ValidSelection = $true
            } else {
                Write-Warning "Invalid selection. Try again."
            }
        } while (-not $ValidSelection)
    } else {
        # Если свитч всего один - берем его автоматически
        $SelectedSwitch = $Switches[0]
        Write-Host "   Auto-selecting the only available switch."
    }

    # Устанавливаем переменную окружения, которую подхватит Vagrantfile
    $env:VAGRANT_HYPERV_SWITCH = $SelectedSwitch.Name
    Write-Host "[+] Selected Switch: $($SelectedSwitch.Name)" -ForegroundColor Green

} catch {
    Write-Error "Failed to list Hyper-V switches. Ensure you run as Administrator."
    exit
}


# === STEP 2: PIPELINE EXECUTION ===

"BoxName,OS,Method,Status,Details,Timestamp" | Out-File $ReportFile -Encoding UTF8

foreach ($File in $BoxFiles) {
    $BoxName = $File.BaseName
    $env:VAGRANT_BOX_NAME = $BoxName
    
    Write-Host "`n[>>>] Processing Image: $BoxName" -ForegroundColor Magenta
    Write-Host "------------------------------------------------"

    try {
        # 1. Boot
        Write-Host "   [1/5] Booting VM..." -ForegroundColor Gray
        vagrant up --provider=hyperv 

        # 2. Upload Attack Script
        Write-Host "   [2/5] Uploading Injection Script..." -ForegroundColor Gray
        vagrant winrm --command "mkdir C:\Windows\Temp -Force" | Out-Null
        vagrant upload scripts/step1-attack.ps1 C:/Windows/Temp/step1-attack.ps1 | Out-Null
        
        # 3. PHASE 1: Injection
        Write-Host "   [3/5] Injecting Malicious Task (EventLog Trigger)..." -ForegroundColor Gray
        $Cmd1 = "powershell -ExecutionPolicy Bypass -File C:\Windows\Temp\step1-attack.ps1"
        vagrant winrm --command $Cmd1 | Out-Null

        # 4. REBOOT
        Write-Host "   [4/5] Rebooting..." -ForegroundColor Yellow
        vagrant reload 

        # 5. PHASE 2: Verification
        Write-Host "   [5/5] Verifying..." -ForegroundColor Gray
        
        vagrant upload scripts/step2-verify.ps1 C:/Windows/Temp/step2-verify.ps1 | Out-Null
        
        $Cmd2 = "powershell -ExecutionPolicy Bypass -File C:\Windows\Temp\step2-verify.ps1"
        $RawOutput = vagrant winrm --command "$Cmd2 2>&1"

        # Parsing
        $ResultLine = $null
        foreach ($line in $RawOutput) {
            $cleanLine = $line.Trim()
            if ($cleanLine -match "CSV_RESULT_START\|(.*)") {
                $ResultLine = $matches[1] -replace "\|", "," 
                break
            }
        }

        if ($ResultLine) {
            $Parts = $ResultLine -split ","
            $Parts[0] = $BoxName
            
            $StatusColor = if ($Parts[3] -like "*VULNERABLE*") { "Red" } else { "Green" }
            Write-Host "   [DONE] Verdict: $($Parts[3])" -ForegroundColor $StatusColor
            
            ($Parts -join ",") | Out-File $ReportFile -Append -Encoding UTF8
        } else {
            Write-Warning "   [FAIL] No result signature found."
            "$BoxName,Unknown,GhostEvent,Error,NoOutput,$(Get-Date)" | Out-File $ReportFile -Append
        }

    } catch {
        Write-Error "   [CRITICAL] Pipeline Error: $($_.Exception.Message)"
        "$BoxName,Unknown,GhostEvent,Error,PipelineFail:$($_.Exception.Message),$(Get-Date)" | Out-File $ReportFile -Append
    } finally {
        Write-Host "   [*] Destroying VM..." -ForegroundColor DarkGray
        vagrant destroy -f | Out-Null
    }
}

Write-Host "`n[COMPLETED] Report saved to: $ReportFile" -ForegroundColor Cyan