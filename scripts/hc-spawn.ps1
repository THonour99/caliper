[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$Name,
    [Parameter(Mandatory = $true)]
    [string]$Cwd,
    [Parameter(Mandatory = $true)]
    [string]$Template,
    [Parameter(Mandatory = $true)]
    [string]$Prompt,
    [int]$EnterDelayMs = 300
)

$ErrorActionPreference = 'Stop'

$raw = & hc run --bg --name $Name --cwd $Cwd $Template $Prompt 2>&1
$rc = $LASTEXITCODE
$text = ($raw | Out-String).Trim()

if ($rc -ne 0) {
    Write-Error "hc run failed (exit=$rc): $text"
    exit $rc
}

# Parse JSON line returned by hc run
$jsonLine = ($text -split "`r?`n" | Where-Object { $_.TrimStart().StartsWith('{') } | Select-Object -Last 1)
if (-not $jsonLine) {
    Write-Output $text
    exit 0
}

$info = $jsonLine | ConvertFrom-Json
$addr = if ($info.address) { $info.address } else { $Name }

# Surface blocked startup (e.g. new-folder trust dialog) explicitly instead of returning silently
if ($info.first_message -and $info.first_message.sent -eq $false) {
    Write-Output $jsonLine
    Write-Error ("[BLOCKED] Pane '$addr' did not receive first_message (reason: {0}). Run 'hc read {1}' to resolve any trust/permission dialog, then send the task." -f $info.first_message.reason, $addr)
    exit 9
}

# Work around Windows Codex TUI swallowing trailing Enter on bracketed paste
if ($info.first_message -and $info.first_message.sent -eq $true -and $info.first_message.started -eq $false) {
    $stateLine = $jsonLine
    for ($attempt = 1; $attempt -le 2; $attempt++) {
        Start-Sleep -Milliseconds $(if ($attempt -eq 1) { [Math]::Max($EnterDelayMs, 600) } else { 800 })
        & hc keys $addr enter | Out-Null
        Start-Sleep -Milliseconds 1200
        $stateRaw = & hc get $addr 2>&1
        $cand = (($stateRaw | Out-String) -split "`r?`n" | Where-Object { $_.TrimStart().StartsWith('{') } | Select-Object -Last 1)
        if ($cand) {
            $stateLine = $cand
            $parsed = $cand | ConvertFrom-Json
            if ($parsed.status -and $parsed.status.state -and $parsed.status.state -ne 'idle') {
                break
            }
        }
    }
    Write-Output $stateLine
    exit 0
}

Write-Output $jsonLine
