# scripts/step2-verify.ps1
$ErrorActionPreference = "SilentlyContinue"
$TaskName   = "GhostProbe_Event"
$MarkerFile = "C:\pwned.txt"
$EventSrc   = "GhostTest"
$EventID    = 777

function Write-Result {
    param($Status, $Details)
    $Box = $env:COMPUTERNAME
    $OS = (Get-WmiObject -Class Win32_OperatingSystem).Caption.Trim()
    $Time = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    Write-Output "CSV_RESULT_START|$Box|$OS|GhostTask_EventLog|$Status|$Details|$Time"
}

Write-Host "[VERIFY] Checking stealth..."
# 1. Проверяем скрытность
$QueryOutput = schtasks /query /tn $TaskName 2>&1
$IsVisible = ($QueryOutput -match $TaskName -and $QueryOutput -notmatch "ERROR")

# 2. Активация триггера (Пишем в лог)
Write-Host "[VERIFY] Firing Event ID $EventID to trigger execution..."
try {
    Write-EventLog -LogName Application -Source $EventSrc -EventId $EventID -EntryType Information -Message "GhostTask Activation Trigger"
} catch {
    Write-Result "ERROR" "Failed to write to EventLog: $($_.Exception.Message)"
    exit
}

# 3. Ждем появления файла
$Timer = 0
$IsExecuted = $false
# Даем 20 секунд на реакцию планировщика
while ($Timer -lt 20) {
    if (Test-Path $MarkerFile) {
        $IsExecuted = $true
        break
    }
    Start-Sleep -Seconds 2
    $Timer += 2
    Write-Host "." -NoNewline
}
Write-Host ""

# 4. Вердикт
if ($IsExecuted) {
    if (-not $IsVisible) {
        Write-Result "VULNERABLE" "CRITICAL: Task triggered by EventLog while HIDDEN from schtasks."
    } else {
        Write-Result "VULNERABLE" "HIGH: Task triggered by EventLog (Visible but tampered)."
    }
} else {
    Write-Result "RESISTANT" "Exploit failed. Task ignored the Event Trigger."
}

# Cleanup
schtasks /delete /tn $TaskName /f > $null 2>&1
Remove-Item $MarkerFile -Force > $null 2>&1