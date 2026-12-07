# Practical 6 - Backup and Recovery Implementation
# Windows PowerShell 5.1 or later. Run the complete script.
# Uses a fresh Desktop lab folder and deletes only two generated sample files
# after verifying the backup. Does not touch existing personal files.
$ErrorActionPreference = 'Stop'


# STEP 1: OPEN WINDOWS POWERSHELL
Write-Host "`n" -NoNewline
Write-Host 'STEP 1: OPEN WINDOWS POWERSHELL' -ForegroundColor Cyan
$PSVersionTable.PSVersion
Get-Command robocopy.exe

# STEP 2: CREATE PROJECT FOLDERS
Write-Host "`n" -NoNewline
Write-Host 'STEP 2: CREATE PROJECT FOLDERS' -ForegroundColor Cyan
$Base = Join-Path ([Environment]::GetFolderPath('Desktop')) 'BackupRecoveryLab'
if (Test-Path -LiteralPath $Base) { throw 'BackupRecoveryLab already exists. Rename the old folder before continuing.' }
New-Item -ItemType Directory -Path $Base -ErrorAction Stop | Out-Null
New-Item -ItemType Directory -Path "$Base\ImportantData","$Base\Backup","$Base\Recovery","$Base\Logs"
$Source = "$Base\ImportantData"
$RecoveryPath = "$Base\Recovery"
Get-ChildItem $Base

# STEP 3: CREATE SAMPLE DATA (3 FILES)
Write-Host "`n" -NoNewline
Write-Host 'STEP 3: CREATE SAMPLE DATA (3 FILES)' -ForegroundColor Cyan
New-Item -ItemType Directory -Path "$Source\StudentRecords","$Source\Reports"
Set-Content -Path "$Source\StudentRecords\StudentDetails.txt" -Value "Student ID: 101`nName: Rahul Sharma`nCourse: MSc IT"
Set-Content -Path "$Source\Reports\ServerReport.txt" -Value "Data Center Server Report`nServer Status: Running`nCPU Usage: 45%`nRAM Usage: 60%"
Set-Content -Path "$Source\ImportantInformation.txt" -Value "Important Data Center Information`nBackup and Recovery Practical"
Get-ChildItem $Source -File -Recurse | Select-Object Name,Length

@(Get-ChildItem $Source -File -Recurse).Count

# STEP 4: PERFORM FULL BACKUP USING ROBOCOPY
Write-Host "`n" -NoNewline
Write-Host 'STEP 4: PERFORM FULL BACKUP USING ROBOCOPY' -ForegroundColor Cyan
$Timestamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$BackupPath = "$Base\Backup\FullBackup_$Timestamp"
$BackupLog = "$Base\Logs\Backup_$Timestamp.log"
New-Item -ItemType Directory -Path $BackupPath -ErrorAction Stop | Out-Null
robocopy.exe $Source $BackupPath /E /Z /R:2 /W:5 /COPY:DAT /TEE "/LOG:$BackupLog"
$BackupStatus = $LASTEXITCODE
Write-Host "Backup Exit Code: $BackupStatus"
if ($BackupStatus -ge 8) { throw 'Backup failed. Check the log. Do not delete any files.' }
Write-Host 'Backup completed successfully' -ForegroundColor Green

# STEP 5: VERIFY BACKUP (COUNT + SHA-256)
Write-Host "`n" -NoNewline
Write-Host 'STEP 5: VERIFY BACKUP (COUNT + SHA-256)' -ForegroundColor Cyan
$OriginalCount = @(Get-ChildItem $Source -File -Recurse).Count
$BackupCount = @(Get-ChildItem $BackupPath -File -Recurse).Count
Write-Host "Original Files: $OriginalCount"
Write-Host "Backup Files: $BackupCount"
Get-ChildItem $BackupPath -File -Recurse | Select-Object Name,Length

$BackupVerified = $false
$BackupCheck = @(Get-ChildItem $Source -File -Recurse | ForEach-Object {
    $Relative = $_.FullName.Substring($Source.Length + 1)
    $Copy = Join-Path $BackupPath $Relative
    $Status = 'MISSING'
    if (Test-Path -LiteralPath $Copy -PathType Leaf) {
        $OriginalHash = (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256 -ErrorAction Stop).Hash
        $BackupHash = (Get-FileHash -LiteralPath $Copy -Algorithm SHA256 -ErrorAction Stop).Hash
        if ($OriginalHash -eq $BackupHash) { $Status = 'MATCH' } else { $Status = 'MISMATCH' }
    }
    [PSCustomObject]@{ File = $Relative; Integrity = $Status }
})
$BackupCheck | Format-Table -AutoSize
$BackupVerified = ($BackupStatus -lt 8 -and $OriginalCount -eq 3 -and $BackupCount -eq 3 -and $BackupCheck.Count -eq 3 -and @($BackupCheck | Where-Object Integrity -ne 'MATCH').Count -eq 0)
Write-Host "Backup verified: $BackupVerified"
if (-not $BackupVerified) { throw "Backup verification failed. No files will be deleted." }

# STEP 6: SIMULATE ACCIDENTAL DATA LOSS
Write-Host "`n" -NoNewline
Write-Host 'STEP 6: SIMULATE ACCIDENTAL DATA LOSS' -ForegroundColor Cyan
& {
    $ExpectedSource = Join-Path ([Environment]::GetFolderPath('Desktop')) 'BackupRecoveryLab\ImportantData'
    if ($Source -ne $ExpectedSource -or $BackupVerified -ne $true) { throw 'Unsafe path or backup not verified. Stopping.' }
    $SampleFiles = @('StudentRecords\StudentDetails.txt','Reports\ServerReport.txt')
    foreach ($Relative in $SampleFiles) {
        $Original = Join-Path $Source $Relative
        $Copy = Join-Path $BackupPath $Relative
        if (-not (Test-Path -LiteralPath $Original -PathType Leaf) -or -not (Test-Path -LiteralPath $Copy -PathType Leaf)) { throw 'Missing original or backup file. Stopping.' }
        if ((Get-FileHash -LiteralPath $Original -Algorithm SHA256 -ErrorAction Stop).Hash -ne (Get-FileHash -LiteralPath $Copy -Algorithm SHA256 -ErrorAction Stop).Hash) { throw 'Hash mismatch. Stopping.' }
    }
    Remove-Item -LiteralPath "$Source\StudentRecords\StudentDetails.txt" -ErrorAction Stop
    Remove-Item -LiteralPath "$Source\Reports\ServerReport.txt" -ErrorAction Stop
    Get-ChildItem $Source -File -Recurse | Select-Object Name
}

# STEP 7: RECOVER DATA INTO RECOVERY FOLDER
Write-Host "`n" -NoNewline
Write-Host 'STEP 7: RECOVER DATA INTO RECOVERY FOLDER' -ForegroundColor Cyan
$RecoveryLog = "$Base\Logs\Recovery_$Timestamp.log"
robocopy.exe $BackupPath $RecoveryPath /E /Z /R:2 /W:5 /COPY:DAT /TEE "/LOG:$RecoveryLog"
$RecoveryStatus = $LASTEXITCODE
if ($RecoveryStatus -ge 8) { throw 'Recovery failed. Check the recovery log.' }
Get-ChildItem $RecoveryPath -File -Recurse | Select-Object Name
Write-Host "Recovered files: $(@(Get-ChildItem $RecoveryPath -File -Recurse).Count)"

# STEP 8: RESTORE TO ORIGINAL LOCATION
Write-Host "`n" -NoNewline
Write-Host 'STEP 8: RESTORE TO ORIGINAL LOCATION' -ForegroundColor Cyan
robocopy.exe $RecoveryPath $Source /E /Z /R:2 /W:5 /COPY:DAT /TEE "/LOG+:$RecoveryLog"
$RestoreStatus = $LASTEXITCODE
if ($RestoreStatus -ge 8) { throw 'Restore failed. Check the recovery log.' }
Get-ChildItem $Source -File -Recurse | Select-Object Name

# STEP 9: VERIFY RESTORED DATA
Write-Host "`n" -NoNewline
Write-Host 'STEP 9: VERIFY RESTORED DATA' -ForegroundColor Cyan
$RestoredCount = @(Get-ChildItem $Source -File -Recurse).Count
Write-Host "Total Restored Files: $RestoredCount"
Get-Content "$Source\StudentRecords\StudentDetails.txt"
Get-Content "$Source\Reports\ServerReport.txt"
Get-Content "$Source\ImportantInformation.txt"

$RestoreCheck = @(Get-ChildItem $BackupPath -File -Recurse | ForEach-Object {
    $Relative = $_.FullName.Substring($BackupPath.Length + 1)
    $RestoredFile = Join-Path $Source $Relative
    $Status = 'FAILED'
    if (Test-Path -LiteralPath $RestoredFile -PathType Leaf) {
        $BackupHash = (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256 -ErrorAction Stop).Hash
        $RestoredHash = (Get-FileHash -LiteralPath $RestoredFile -Algorithm SHA256 -ErrorAction Stop).Hash
        if ($BackupHash -eq $RestoredHash) { $Status = 'SUCCESS' }
    }
    [PSCustomObject]@{ File = $Relative; RecoveryStatus = $Status }
})
$RestoreCheck | Format-Table -AutoSize
if ($RestoredCount -eq 3 -and $RestoreCheck.Count -eq 3 -and @($RestoreCheck | Where-Object RecoveryStatus -ne 'SUCCESS').Count -eq 0) {
    Write-Host 'All restored files verified successfully.' -ForegroundColor Green
} else {
    throw 'Recovery verification failed. Investigate before finishing.'
}

# STEP 10: VIEW BACKUP AND RECOVERY LOGS
Write-Host "`n" -NoNewline
Write-Host 'STEP 10: VIEW BACKUP AND RECOVERY LOGS' -ForegroundColor Cyan
Get-ChildItem "$Base\Logs"
Get-Content $BackupLog
Get-Content $RecoveryLog

# STEP 11: CHECK FINAL FOLDER STRUCTURE
Write-Host "`n" -NoNewline
Write-Host 'STEP 11: CHECK FINAL FOLDER STRUCTURE' -ForegroundColor Cyan
tree.com $Base /F
Write-Host "Practical 6 completed. Reports and logs: $Base" -ForegroundColor Green
