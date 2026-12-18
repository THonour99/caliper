[CmdletBinding()]
param(
    [string]$Cwd = '',
    [Parameter(Mandatory = $true)]
    [string]$Objective,
    [string]$Completed = 'None',
    [string]$OpenItems = 'None',
    [string]$Decisions = 'None',
    [Parameter(Mandatory = $true)]
    [string]$NextAction,
    [string]$OutFile = '',
    [switch]$OpenTab,
    [ValidateSet('agy', 'codex')]
    [string]$Coordinator = 'agy'
)

$ErrorActionPreference = 'Stop'
$PSModuleAutoLoadingPreference = 'None'
Import-Module ([IO.Path]::Combine($PSHOME, 'Modules', 'Microsoft.PowerShell.Management')), ([IO.Path]::Combine($PSHOME, 'Modules', 'Microsoft.PowerShell.Utility')) -ErrorAction Stop
if ([string]::IsNullOrWhiteSpace($Cwd)) { $Cwd = (Get-Location).Path }

$resolvedCwd = (Resolve-Path -Path $Cwd).Path
$repoName = Split-Path -Leaf $resolvedCwd
$safeRepo = ($repoName -replace '[^A-Za-z0-9._-]', '_')
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$nowIso = Get-Date -Format 'yyyy-MM-dd HH:mm'

# Collect live objective Git state
$branch = 'n/a'
$headSha = 'n/a'
$dirtySummary = 'unknown'
if (Get-Command git -CommandType Application -ErrorAction SilentlyContinue) {
    $bOut = (& git -C $resolvedCwd branch --show-current 2>$null | Out-String).Trim()
    $hOut = (& git -C $resolvedCwd rev-parse --short HEAD 2>$null | Out-String).Trim()
    if ($bOut) { $branch = $bOut }
    if ($hOut) { $headSha = $hOut }
    $stLines = @(& git -C $resolvedCwd status --short 2>$null | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
    if ($LASTEXITCODE -eq 0 -and $stLines.Count -eq 0) {
        $dirtySummary = 'clean'
    } elseif ($LASTEXITCODE -eq 0) {
        $shown = ($stLines | Select-Object -First 15) -join '; '
        $suffix = if ($stLines.Count -gt 15) { " (+$($stLines.Count - 15) more)" } else { '' }
        $dirtySummary = "$shown$suffix"
    }
}

# Collect live Herdr child panes (best-effort)
$panesSummary = 'none'
if (Get-Command hc -CommandType Application -ErrorAction SilentlyContinue) {
    try {
        $scopePattern = $null
        if ($dirtySummary -ne 'unknown') {
            $admin = (& git -C $resolvedCwd rev-parse --absolute-git-dir 2>$null | Out-String).Trim()
            if ($admin) { $scopePattern = '^' + [regex]::Escape($admin.Replace('\','/')) + '/caliper-scopes/[a-f0-9]{32}$' }
        }
        $lsRaw = (& hc ls --json 2>$null | Out-String)
        $lsJsonLine = ($lsRaw -split "`r?`n" | Where-Object { $_.TrimStart().StartsWith('{') } | Select-Object -Last 1)
        if ($lsJsonLine) {
            $lsObj = $lsJsonLine | ConvertFrom-Json
            $curParent = $env:HC_TERMINAL_ID
            $live = @($lsObj.terminals | Where-Object {
                $_.state -eq 'live' -and (
                    (-not [string]::IsNullOrWhiteSpace($curParent) -and $_.parent -eq $curParent) -or
                    ([string]::IsNullOrWhiteSpace($curParent) -and $_.parent -and $_.cwd -and (
                        $_.cwd.Replace('\','/') -eq $resolvedCwd.Replace('\','/') -or
                        ($scopePattern -and $_.cwd.Replace('\','/') -match $scopePattern)))
                )
            })
            if ($live.Count -gt 0) {
                $panesSummary = ($live | ForEach-Object {
                    $nm = if ($_.name) { $_.name } else { $_.template }
                    $lbl = ''
                    if ($_.labels) {
                        $pairs = @($_.labels.PSObject.Properties | Where-Object {
                            $_.Name -notmatch '^(alma\.|herdr\.|where$)'
                        } | ForEach-Object { "$($_.Name)=$($_.Value)" })
                        if ($pairs.Count -gt 0) { $lbl = "[$($pairs -join ',')]" }
                    }
                    "{0}({1}:{2}){3}" -f $_.address, $nm, $_.status, $lbl
                }) -join ', '
            }
        }
    } catch {}
}

if ([string]::IsNullOrWhiteSpace($OutFile)) {
    $handoffDir = Join-Path ([System.IO.Path]::GetTempPath()) 'hc-handoffs'
    if (Get-Command git -CommandType Application -ErrorAction SilentlyContinue) {
        try {
            $gitDir = (& git -C $resolvedCwd rev-parse --git-dir 2>$null | Out-String).Trim()
            if ($LASTEXITCODE -eq 0 -and -not [string]::IsNullOrWhiteSpace($gitDir)) {
                if (-not [System.IO.Path]::IsPathRooted($gitDir)) {
                    $gitDir = [System.IO.Path]::GetFullPath((Join-Path $resolvedCwd $gitDir))
                }
                $handoffDir = Join-Path $gitDir 'caliper-handoffs'
            }
        } catch {}
    }
    if (-not (Test-Path $handoffDir)) {
        New-Item -ItemType Directory -Path $handoffDir -Force | Out-Null
    }
    $OutFile = Join-Path $handoffDir ("handoff-{0}-{1}.md" -f $safeRepo, $stamp)
} else {
    $parentDir = Split-Path -Parent $OutFile
    if ($parentDir -and -not (Test-Path $parentDir)) {
        New-Item -ItemType Directory -Path $parentDir -Force | Out-Null
    }
}

$content = @(
    "## Session Handoff ($nowIso)",
    "- Repo / Branch / HEAD: ``$resolvedCwd`` | ``$branch`` @ ``$headSha``",
    "- Working Tree: $dirtySummary",
    "- Objective: $Objective",
    "- Completed (Verified): $Completed",
    "- Open / UNVERIFIED: $OpenItems",
    "- Active hc Child Panes: $panesSummary",
    "- Key Decisions / Blockers: $Decisions",
    "- Next Single Action: $NextAction",
    ""
) -join "`n"

[System.IO.File]::WriteAllText($OutFile, $content, [System.Text.UTF8Encoding]::new($false))
Write-Output "HANDOFF_FILE=$OutFile"
Write-Output $content.TrimEnd()

if ($OpenTab) {
    $resumeTask = "Read the session handoff snapshot at $OutFile and continue from Next Single Action."
    $herdrApp = Get-Command herdr-app -CommandType Application -ErrorAction SilentlyContinue
    if ($herdrApp) {
        $argv = if ($Coordinator -eq 'codex') { @('codex', '--no-daemon') } else { @('agy') }
        $payload = (@{ folder = $resolvedCwd; argv = $argv; task = $resumeTask } | ConvertTo-Json -Compress)
        & $herdrApp.Source do tab.new $payload
    } else {
        Write-Warning "herdr-app not found on PATH; open a new coordinator manually and send: $resumeTask"
    }
}
