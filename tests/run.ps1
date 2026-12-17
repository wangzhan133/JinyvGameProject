# Windows test runner. Use the Godot console executable to capture startup and script errors.
[CmdletBinding()]
param(
    [string]$Godot = 'godot',
    [string[]]$Suite = @(),
    [switch]$Graphics
)
$ErrorActionPreference = 'Stop'
$engine = (Get-Command -Name $Godot -CommandType Application | Select-Object -First 1).Source
$project = Split-Path -Parent $PSScriptRoot
$names = @(Get-ChildItem -LiteralPath $PSScriptRoot -Filter 'check_*.gd' -File |
    Where-Object { $_.BaseName -ne 'check_release' } |
    ForEach-Object { $_.BaseName.Substring(6) })
if (-not $Suite.Count) { $Suite = $names }
foreach ($name in $Suite) {
    if ($name -notin $names) { throw "Unknown suite '$name'. Choose from $($names -join ', ')." }
}
$logRoot = Join-Path $project ("build/test-" + [guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $logRoot
$null = New-Item -ItemType File -Path (Join-Path $logRoot '.gdignore')
Write-Output "Logs and test profiles in $logRoot"
$baseArgs = @('--path', '.', '--audio-driver', 'Dummy')
if ($Graphics) { $baseArgs += @('--position', '-6000,-6000', '--disable-vsync') }
else { $baseArgs += '--headless' }

function Invoke-WhaleSuite([string]$Name, [string[]]$Roles, [int]$Port) {
    $jobs = @{}
    try {
        foreach ($role in $Roles) {
            $prefix = if ($Port) { "$Name-$role" } else { $Name }
            $label = $prefix
            for ($run = 2; Test-Path -LiteralPath (Join-Path $logRoot $label); $run++) {
                $label = "$prefix-$run"
            }
            $env:APPDATA = Join-Path $logRoot $label
            $env:LOCALAPPDATA = $env:APPDATA
            $profileDir = Join-Path $env:APPDATA 'WhaleRealm'
            $null = New-Item -ItemType Directory -Path $profileDir
            Set-Content -LiteralPath (Join-Path $profileDir 'controls.json') -Value '{"sound_level":0}' -Encoding ascii
            $arguments = $baseArgs + @('--script', "res://tests/check_$Name.gd")
            if ($Port) { $arguments += @('--max-fps', '60', '--', $role, $Port) }
            $jobs[$label] = Start-Process -FilePath $engine -WorkingDirectory $project -WindowStyle Hidden `
                -ArgumentList $arguments -PassThru -RedirectStandardOutput "$logRoot/$label.log" `
                -RedirectStandardError "$logRoot/$label.err"
            if ($role -eq 'host') { Start-Sleep -Milliseconds 1150 }
        }
        $failed = @()
        foreach ($label in $jobs.Keys) {
            $proc = $jobs[$label]
            if (-not $proc.WaitForExit(90000)) { throw "Timeout in $label. See $logRoot" }
            $proc.WaitForExit()
            $log = @(Get-Content -LiteralPath "$logRoot/$label.log","$logRoot/$label.err" -Encoding utf8)
            $summary = $log -match '\[check_.*\].*PASS'
            if ($proc.ExitCode -ne 0 -or -not $summary -or ($log -match 'ERROR:|\[FAIL\]')) {
                $failed += $label
                Write-Output $log
            } else {
                Write-Output $summary
            }
        }
        if ($failed.Count) { throw "Failed $($failed -join ', '). See $logRoot" }
    } finally {
        foreach ($proc in $jobs.Values) {
            if (-not $proc.HasExited) { $proc.Kill() }
            $proc.Dispose()
        }
    }
}

$originalAppData = $env:APPDATA
$originalLocal = $env:LOCALAPPDATA
try {
    foreach ($name in $Suite) {
        switch ($name) {
            lan        { Invoke-WhaleSuite $name @('host','guest') 24980 }
            lan_garden { Invoke-WhaleSuite $name @('host','guest') 24982 }
            lan_groups { Invoke-WhaleSuite $name @('host','east','west','north') 24981 }
            default    { Invoke-WhaleSuite $name @('solo') 0 }
        }
    }
} finally {
    $env:APPDATA = $originalAppData
    $env:LOCALAPPDATA = $originalLocal
}
