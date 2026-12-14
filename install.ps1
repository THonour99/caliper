[CmdletBinding()]
param(
    [switch]$FixPath
)

$ErrorActionPreference = 'Stop'

$kitRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$skillSrc = Join-Path $kitRoot 'skills\hc-multi-model-dev'
$tplSrc = Join-Path $kitRoot 'herdr-templates'

$skillDst = Join-Path $env:USERPROFILE '.agents\skills\hc-multi-model-dev'
$tplDst = Join-Path $env:APPDATA 'herdr-core\templates'

if (-not (Test-Path (Join-Path $skillSrc 'SKILL.md'))) {
    throw "Missing source skill at: $skillSrc"
}
if (-not (Test-Path $tplSrc)) {
    throw "Missing source templates at: $tplSrc"
}

New-Item -ItemType Directory -Force -Path (Join-Path $skillDst 'references') | Out-Null
New-Item -ItemType Directory -Force -Path $tplDst | Out-Null

Copy-Item -Path (Join-Path $skillSrc 'SKILL.md') -Destination (Join-Path $skillDst 'SKILL.md') -Force
Copy-Item -Path (Join-Path $skillSrc 'references\*.md') -Destination (Join-Path $skillDst 'references\') -Force
Copy-Item -Path (Join-Path $tplSrc '*.md') -Destination $tplDst -Force

Write-Host "[OK] Installed global skill  -> $skillDst" -ForegroundColor Green
Write-Host "[OK] Installed Herdr templates -> $tplDst" -ForegroundColor Green

# Check sh.exe on PATH (required by herdr-core templates on Windows)
$shCmd = Get-Command sh -ErrorAction SilentlyContinue
$gitUsrBin = 'C:\Program Files\Git\usr\bin'
$userPathParts = @(([Environment]::GetEnvironmentVariable('Path', 'User') -split ';') | Where-Object { $_ -ne '' })
if ($shCmd) {
    Write-Host "[OK] Found sh -> $($shCmd.Source)" -ForegroundColor Green
} elseif ($userPathParts -contains $gitUsrBin -and (Test-Path (Join-Path $gitUsrBin 'sh.exe'))) {
    Write-Host "[OK] $gitUsrBin is already in User PATH (sh.exe ready for new terminals/Herdr)." -ForegroundColor Green
} elseif (Test-Path (Join-Path $gitUsrBin 'sh.exe')) {
    if ($FixPath) {
        $newPath = ($userPathParts + $gitUsrBin) -join ';'
        [Environment]::SetEnvironmentVariable('Path', $newPath, 'User')
        $env:PATH = "$env:PATH;$gitUsrBin"
        Write-Host "[OK] Added $gitUsrBin to User PATH (for hc templates)." -ForegroundColor Green
    } else {
        Write-Host "[WARN] 'sh' not found in PATH. Windows hc templates need sh.exe." -ForegroundColor Yellow
        Write-Host "       Re-run with: .\install.ps1 -FixPath  (adds $gitUsrBin to User PATH)" -ForegroundColor Yellow
    }
} else {
    Write-Host "[WARN] 'sh.exe' not found. Install Git for Windows and add Git\usr\bin to PATH for hc templates." -ForegroundColor Yellow
}

# Check CLI availability
foreach ($cli in @('hc', 'codex', 'grok')) {
    $found = Get-Command $cli -ErrorAction SilentlyContinue
    if ($found) {
        Write-Host "[OK] CLI $cli -> $($found.Source)" -ForegroundColor Cyan
    } else {
        Write-Host "[INFO] CLI $cli not found in PATH (optional for grok if using another reviewer)." -ForegroundColor DarkYellow
    }
}

# Verify hc templates registration
if (Get-Command hc -ErrorAction SilentlyContinue) {
    Write-Host "`nVerifying 'hc templates'..." -ForegroundColor Cyan
    try {
        & hc templates
    } catch {
        Write-Host "[WARN] Could not query running Herdr Core now. Open Herdr APP and run 'hc templates' to verify." -ForegroundColor Yellow
    }
}

Write-Host "`nDone! Open any project in Herdr and ask Antigravity to generate AGENTS.md from hc-multi-model-dev." -ForegroundColor Green
