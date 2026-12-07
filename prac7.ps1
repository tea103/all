# Practical 7 - Infrastructure Automation (Windows PowerShell 5.1+)
# Reconstructed from journal stages 1-15. Run only in the sample lab.
try {
    # STEP 1: Create project folders and initialize log
    Write-Host "`n========== STEP 1: Create project folders and initialize log ==========" -ForegroundColor Cyan
    $ErrorActionPreference = 'Stop'
    $ProjectPath = Join-Path ([Environment]::GetFolderPath('Desktop')) 'InfrastructureAutomation'
    $Folders = 'Data','Reports','Logs','Backup','Config','Scripts','ApplicationData','Recovery'
    foreach ($Folder in $Folders) {
        New-Item -ItemType Directory -Force -Path (Join-Path $ProjectPath $Folder) | Out-Null
    }
    $RunID = Get-Date -Format 'yyyyMMdd_HHmmss_fff'
    $LogPath = Join-Path $ProjectPath 'Logs\InfrastructureAutomation.log'
    function Write-LabLog {
        param([string]$Message)
        $Line = "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') | $Message"
        Add-Content -LiteralPath $LogPath -Value $Line -Encoding UTF8
        Write-Host $Line
    }
    Write-LabLog 'Practical 7 started'
    Get-ChildItem $ProjectPath | Select-Object Name
    # STEP 2: Collect disk information
    Write-Host "`n========== STEP 2: Collect disk information ==========" -ForegroundColor Cyan
    $DiskInfo = Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' |
        Select-Object DeviceID,
            @{Name='TotalGB';Expression={[math]::Round($_.Size/1GB,2)}},
            @{Name='FreeGB';Expression={[math]::Round($_.FreeSpace/1GB,2)}}
    $DiskInfo | Export-Csv "$ProjectPath\Data\DiskData.csv" -NoTypeInformation -Encoding UTF8
    $DiskInfo | Format-Table -AutoSize
    Write-LabLog 'Disk information collected'
    # STEP 3: Collect CPU information
    Write-Host "`n========== STEP 3: Collect CPU information ==========" -ForegroundColor Cyan
    $CPUInfo = Get-CimInstance Win32_Processor |
        Select-Object Name, NumberOfCores, NumberOfLogicalProcessors, LoadPercentage
    $CPUInfo | Export-Csv "$ProjectPath\Data\CPUData.csv" -NoTypeInformation -Encoding UTF8
    $CPUInfo | Format-Table -AutoSize
    Write-LabLog 'CPU information collected'
    # STEP 4: Collect RAM information
    Write-Host "`n========== STEP 4: Collect RAM information ==========" -ForegroundColor Cyan
    $OSInfo = Get-CimInstance Win32_OperatingSystem
    $RAMInfo = [PSCustomObject]@{
        TotalRAM_GB = [math]::Round($OSInfo.TotalVisibleMemorySize / 1MB, 2)
        FreeRAM_GB = [math]::Round($OSInfo.FreePhysicalMemory / 1MB, 2)
        UsedRAM_GB = [math]::Round(($OSInfo.TotalVisibleMemorySize - $OSInfo.FreePhysicalMemory) / 1MB, 2)
    }
    $RAMInfo | Export-Csv "$ProjectPath\Data\RAMData.csv" -NoTypeInformation -Encoding UTF8
    $RAMInfo | Format-Table -AutoSize
    Write-LabLog 'RAM information collected'
    # STEP 5: Collect network configuration
    Write-Host "`n========== STEP 5: Collect network configuration ==========" -ForegroundColor Cyan
    $NetworkInfo = Get-NetIPConfiguration | ForEach-Object {
        [PSCustomObject]@{
            Interface = $_.InterfaceAlias
            IPv4Address = ($_.IPv4Address.IPAddress -join ', ')
            Gateway = ($_.IPv4DefaultGateway.NextHop -join ', ')
            DNSServer = ($_.DNSServer.ServerAddresses -join ', ')
        }
    }
    $NetworkInfo | Export-Csv "$ProjectPath\Data\NetworkData.csv" -NoTypeInformation -Encoding UTF8
    $NetworkInfo | Format-Table -AutoSize
    Write-LabLog 'Network information collected'
    # STEP 6: Collect Windows service information
    Write-Host "`n========== STEP 6: Collect Windows service information ==========" -ForegroundColor Cyan
    $ServiceInfo = @(Get-CimInstance Win32_Service | Select-Object Name, DisplayName, State, StartMode)
    $ServiceInfo | Export-Csv "$ProjectPath\Data\ServiceData.csv" -NoTypeInformation -Encoding UTF8
    $ServiceInfo | Select-Object -First 10 | Format-Table -AutoSize
    Get-ChildItem "$ProjectPath\Data\*.csv" | Format-Table Name,Length -AutoSize
    Write-LabLog 'Windows service inventory collected'
    # STEP 7: Create consolidated JSON file
    Write-Host "`n========== STEP 7: Create consolidated JSON file ==========" -ForegroundColor Cyan
    $InfrastructureData = [PSCustomObject]@{
        ComputerName = $env:COMPUTERNAME
        CollectionTime = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
        CPU = $CPUInfo
        RAM = $RAMInfo
        Disk = $DiskInfo
        Network = $NetworkInfo
        Services = $ServiceInfo
    }
    $InfrastructureData | ConvertTo-Json -Depth 6 | Set-Content "$ProjectPath\Data\InfrastructureData.json" -Encoding UTF8
    $JSONData = Get-Content "$ProjectPath\Data\InfrastructureData.json" -Raw | ConvertFrom-Json
    $JSONData.PSObject.Properties.Name
    $JSONData.CPU | Format-List
    Write-LabLog 'Consolidated JSON generated and read back'
    # STEP 8: Generate service monitoring reports
    Write-Host "`n========== STEP 8: Generate service monitoring reports ==========" -ForegroundColor Cyan
    $ServiceSummary = [PSCustomObject]@{
        ComputerName = $env:COMPUTERNAME
        CollectionTime = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
        TotalServices = $ServiceInfo.Count
        RunningServices = @($ServiceInfo | Where-Object State -eq 'Running').Count
        StoppedServices = @($ServiceInfo | Where-Object State -eq 'Stopped').Count
        DisabledServices = @($ServiceInfo | Where-Object StartMode -eq 'Disabled').Count
    }
    $ServiceInfo | Export-Csv "$ProjectPath\Reports\Services_$RunID.csv" -NoTypeInformation -Encoding UTF8
    $ServiceSummary | Export-Csv "$ProjectPath\Reports\ServiceSummary_$RunID.csv" -NoTypeInformation -Encoding UTF8
    $ServiceSummary | Format-List
    Write-LabLog 'Service monitoring reports generated'
    # STEP 9: Create service policy CSV
    Write-Host "`n========== STEP 9: Create service policy CSV ==========" -ForegroundColor Cyan
    $Policy = @(
        [PSCustomObject]@{ServiceName='AudioEndpointBuilder'; ExpectedStartMode='Auto'}
        [PSCustomObject]@{ServiceName='Audiosrv'; ExpectedStartMode='Auto'}
        [PSCustomObject]@{ServiceName='BITS'; ExpectedStartMode='Manual'}
        [PSCustomObject]@{ServiceName='Spooler'; ExpectedStartMode='Auto'}
        [PSCustomObject]@{ServiceName='wuauserv'; ExpectedStartMode='Manual'}
    )
    $Policy | Export-Csv "$ProjectPath\Config\ServicePolicy.csv" -NoTypeInformation -Encoding UTF8
    Import-Csv "$ProjectPath\Config\ServicePolicy.csv" | Format-Table -AutoSize
    Write-LabLog 'Five illustrative service policies created'
    # STEP 10: Audit service startup configuration
    Write-Host "`n========== STEP 10: Audit service startup configuration ==========" -ForegroundColor Cyan
    $Policy = Import-Csv "$ProjectPath\Config\ServicePolicy.csv"
    $AuditResults = @(foreach ($Item in $Policy) {
        $Actual = $ServiceInfo | Where-Object Name -eq $Item.ServiceName | Select-Object -First 1
        $ActualMode = 'N/A'
        $CurrentState = 'N/A'
        if ($null -eq $Actual) {
            $AuditStatus = 'NOT FOUND'
        } else {
            $ActualMode = $Actual.StartMode
            $CurrentState = $Actual.State
            if ($ActualMode -eq $Item.ExpectedStartMode) {
                $AuditStatus = 'MATCH'
            } else {
                $AuditStatus = 'MISMATCH'
            }
        }
        [PSCustomObject]@{
            ComputerName = $env:COMPUTERNAME
            ServiceName = $Item.ServiceName
            ExpectedMode = $Item.ExpectedStartMode
            ActualMode = $ActualMode
            CurrentState = $CurrentState
            AuditStatus = $AuditStatus
            AuditTime = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
        }
    })
    $AuditResults | Export-Csv "$ProjectPath\Reports\ConfigurationAudit_$RunID.csv" -NoTypeInformation -Encoding UTF8
    $AuditResults | Select-Object ServiceName,ExpectedMode,ActualMode,CurrentState,AuditStatus | Format-Table -AutoSize
    $AuditResults | Group-Object AuditStatus | Format-Table Name,Count -AutoSize
    Write-LabLog 'Configuration audit report generated'
    # STEP 11: Create three sample application files
    Write-Host "`n========== STEP 11: Create three sample application files ==========" -ForegroundColor Cyan
    $AppDataPath = Join-Path $ProjectPath 'ApplicationData'
    if (-not (Test-Path "$AppDataPath\Employees.csv")) {
        @('EmployeeID,Name,Department','101,Amit,IT','102,Neha,HR','103,Rahul,Finance') |
            Set-Content "$AppDataPath\Employees.csv" -Encoding UTF8
    }
    if (-not (Test-Path "$AppDataPath\ApplicationConfig.txt")) {
        @('Application Configuration','Version=1.0','Environment=Production','BackupEnabled=True') |
            Set-Content "$AppDataPath\ApplicationConfig.txt" -Encoding UTF8
    }
    if (-not (Test-Path "$AppDataPath\SystemLog.txt")) {
        @('Sample System Log','Application started','Backup enabled') |
            Set-Content "$AppDataPath\SystemLog.txt" -Encoding UTF8
    }
    Get-ChildItem $AppDataPath | Format-Table Name,Length -AutoSize
    Import-Csv "$AppDataPath\Employees.csv" | Format-Table -AutoSize
    Write-LabLog 'Sample application data prepared'
    # STEP 12: Perform backup using Robocopy
    Write-Host "`n========== STEP 12: Perform backup using Robocopy ==========" -ForegroundColor Cyan
    $BackupDestination = Join-Path $ProjectPath "Backup\ApplicationData_$RunID"
    New-Item -ItemType Directory -Force -Path $BackupDestination | Out-Null
    robocopy.exe $AppDataPath $BackupDestination /E /R:2 /W:2 /COPY:DAT /DCOPY:DAT
    $BackupExitCode = $LASTEXITCODE
    if ($BackupExitCode -ge 8) {
        Write-LabLog "ERROR: Backup failed. Robocopy exit code: $BackupExitCode"
        throw "Backup failed. Exit code: $BackupExitCode"
    }
    Write-LabLog "Backup successful. Robocopy exit code: $BackupExitCode"
    Get-ChildItem $BackupDestination -File -Recurse | Select-Object Name,Length
    Write-Host "Source files: $(@(Get-ChildItem $AppDataPath -File -Recurse).Count)"
    Write-Host "Backup files: $(@(Get-ChildItem $BackupDestination -File -Recurse).Count)"
    # STEP 13: Recover backed-up files to a separate folder
    Write-Host "`n========== STEP 13: Recover backed-up files to a separate folder ==========" -ForegroundColor Cyan
    $RecoveryPath = Join-Path $ProjectPath "Recovery\Restore_$RunID"
    New-Item -ItemType Directory -Force -Path $RecoveryPath | Out-Null
    robocopy.exe $BackupDestination $RecoveryPath /E /R:2 /W:2 /COPY:DAT /DCOPY:DAT
    $RecoveryExitCode = $LASTEXITCODE
    if ($RecoveryExitCode -ge 8) {
        Write-LabLog "ERROR: Recovery failed. Robocopy exit code: $RecoveryExitCode"
        throw "Recovery failed. Exit code: $RecoveryExitCode"
    }
    Write-LabLog "Recovery successful. Robocopy exit code: $RecoveryExitCode"
    Get-ChildItem $RecoveryPath -File -Recurse | Select-Object Name,Length
    Write-Host "Backup files: $(@(Get-ChildItem $BackupDestination -File -Recurse).Count)"
    Write-Host "Recovered files: $(@(Get-ChildItem $RecoveryPath -File -Recurse).Count)"
    # STEP 14: Verify every recovered file using SHA-256
    Write-Host "`n========== STEP 14: Verify every recovered file using SHA-256 ==========" -ForegroundColor Cyan
    $SourceFiles = @(Get-ChildItem $AppDataPath -File -Recurse)
    if ($SourceFiles.Count -eq 0) { throw 'No source files found.' }
    $Verification = @(foreach ($File in $SourceFiles) {
        $RelativePath = $File.FullName.Substring($AppDataPath.Length + 1)
        $RestoredFile = Join-Path $RecoveryPath $RelativePath
        $SourceHash = (Get-FileHash -LiteralPath $File.FullName -Algorithm SHA256).Hash
        $RestoredHash = ''
        $Status = 'MISSING'
        if (Test-Path -LiteralPath $RestoredFile -PathType Leaf) {
            $RestoredHash = (Get-FileHash -LiteralPath $RestoredFile -Algorithm SHA256).Hash
            if ($SourceHash -eq $RestoredHash) { $Status = 'VERIFIED' }
            else { $Status = 'HASH MISMATCH' }
        }
        [PSCustomObject]@{
            File = $RelativePath
            SourceHash = $SourceHash
            RestoredHash = $RestoredHash
            Status = $Status
        }
    })
    $Verification | Export-Csv "$ProjectPath\Reports\BackupVerification_$RunID.csv" -NoTypeInformation -Encoding UTF8
    $Verification | Select-Object File,Status | Format-Table -AutoSize
    $Verification | Select-Object -First 1 | Format-List
    if (@($Verification | Where-Object Status -ne 'VERIFIED').Count -gt 0) {
        Write-LabLog 'ERROR: File integrity verification failed'
        throw 'One or more files are missing or have different hashes.'
    }
    Write-LabLog "All $($Verification.Count) source files verified using SHA-256"
    # STEP 15: Review generated reports and execution logs
    Write-Host "`n========== STEP 15: Review generated reports and execution logs ==========" -ForegroundColor Cyan
    Write-LabLog 'Practical 7 completed successfully'
    Get-ChildItem "$ProjectPath\Data" | Format-Table Name,Length -AutoSize
    Get-ChildItem "$ProjectPath\Reports\*_$RunID.csv" | Format-Table Name,Length -AutoSize
    Get-Content $LogPath -Tail 20
    Write-Host "Project location: $ProjectPath"
    explorer.exe $ProjectPath
} catch {
    $Failure = $_.Exception.Message
    if ($LogPath -and (Test-Path -LiteralPath (Split-Path -Parent $LogPath))) {
        Add-Content -LiteralPath $LogPath -Value "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') | ERROR: $Failure" -Encoding UTF8 -ErrorAction SilentlyContinue
    }
    throw
}
