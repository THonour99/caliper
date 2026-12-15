[CmdletBinding()]
param(
    [ValidateSet('auto', 'grok', 'claude', 'gemini-gpt', 'gpt-only')]
    [string]$Profile = $(if ($env:HERDR_KIT_PROFILE) { $env:HERDR_KIT_PROFILE } else { 'auto' }),
    [string]$CodexMainModel = $(if ($env:HERDR_KIT_MAIN_MODEL) { $env:HERDR_KIT_MAIN_MODEL } else { 'gpt-6.3-astra' }),
    [string]$CodexSearchModel = $(if ($env:HERDR_KIT_SEARCH_MODEL) { $env:HERDR_KIT_SEARCH_MODEL } else { 'gpt-6.2-sol' }),
    [string]$Ref = $(if ($env:HERDR_KIT_REF) { $env:HERDR_KIT_REF } else { 'main' }),
    [switch]$DisableFast,
    [switch]$FixPath,
    [switch]$Uninstall,
    [switch]$NonInteractive
)

$ErrorActionPreference = 'Stop'

$repoSlug = 'THonour99/herdr-multi-model-kit'
$tempDir = $null
$skillDst = Join-Path $env:USERPROFILE '.agents\skills\hc-multi-model-dev'
$tplDst   = Join-Path $env:APPDATA 'herdr-core\templates'
$managedTemplates = @(
    'codex-impl.md', 'codex-impl-high.md', 'codex-review.md', 'codex-review-high.md',
    'codex-arch.md', 'codex-search.md', 'grok-review.md', 'claude-review.md',
    'agy-hydrogen-review.md'
)

if ($Uninstall) {
    Write-Host "==========================================================" -ForegroundColor Yellow
    Write-Host "  Herdr Multi-Model Dev Kit - Uninstall (Windows)" -ForegroundColor Yellow
    Write-Host "==========================================================`n" -ForegroundColor Yellow
    if (Test-Path $skillDst) {
        Remove-Item -Recurse -Force $skillDst
        Write-Host "  [REMOVED] Skill -> $skillDst" -ForegroundColor Green
    } else {
        Write-Host "  [SKIP]    Skill not installed ($skillDst)" -ForegroundColor DarkGray
    }
    $removed = @()
    foreach ($file in $managedTemplates) {
        $p = Join-Path $tplDst $file
        if (Test-Path $p) {
            Remove-Item -Force $p
            $removed += $file
        }
    }
    if ($removed.Count -gt 0) {
        Write-Host ("  [REMOVED] Templates -> {0}" -f ($removed -join ', ')) -ForegroundColor Green
    } else {
        Write-Host "  [SKIP]    No kit-managed templates found in $tplDst" -ForegroundColor DarkGray
    }
    Write-Host "`nUninstall complete (your personal config.toml, PATH, and custom templates were untouched)." -ForegroundColor Green
    return
}

try {
    # Support both local clone (`.\install.ps1`) and remote one-liner (`irm ... | iex`)
    $scriptPath = $MyInvocation.MyCommand.Path
    $kitRoot = if (-not [string]::IsNullOrWhiteSpace($scriptPath)) { Split-Path -Parent $scriptPath } else { $null }

    if ([string]::IsNullOrWhiteSpace($kitRoot) -or -not (Test-Path (Join-Path $kitRoot 'skills\hc-multi-model-dev\SKILL.md'))) {
        $tempDir = Join-Path ([System.IO.Path]::GetTempPath()) ("herdr-multi-model-kit-" + [guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Force -Path $tempDir | Out-Null
        $zipPath = Join-Path $tempDir 'kit.zip'
        $zipUrl = "https://github.com/$repoSlug/archive/refs/heads/$Ref.zip"
        Write-Host "[Bootstrap] Downloading $repoSlug ($Ref)..." -ForegroundColor Cyan
        Invoke-WebRequest -Uri $zipUrl -OutFile $zipPath -UseBasicParsing
        Expand-Archive -Path $zipPath -DestinationPath $tempDir -Force
        $extracted = Get-ChildItem -Path $tempDir -Directory | Where-Object { Test-Path (Join-Path $_.FullName 'skills\hc-multi-model-dev\SKILL.md') } | Select-Object -First 1
        if (-not $extracted) {
            throw "Downloaded archive did not contain skills/hc-multi-model-dev/SKILL.md."
        }
        $kitRoot = $extracted.FullName
    }

    $skillSrc = Join-Path $kitRoot 'skills\hc-multi-model-dev'
    $tplSrc   = Join-Path $kitRoot 'herdr-templates'

    Write-Host "==========================================================" -ForegroundColor Cyan
    Write-Host "  Herdr Multi-Model Dev Kit - Guided Installer (Windows)" -ForegroundColor Cyan
    Write-Host "==========================================================`n" -ForegroundColor Cyan

    # 1. Detect installed CLIs
    $hasHc     = [bool](Get-Command hc -ErrorAction SilentlyContinue)
    $hasCodex  = [bool](Get-Command codex -ErrorAction SilentlyContinue)
    $hasGrok   = [bool](Get-Command grok -ErrorAction SilentlyContinue)
    $hasClaude = [bool](Get-Command claude -ErrorAction SilentlyContinue)
    $hasAgy    = [bool]((Get-Command agy -ErrorAction SilentlyContinue) -or (Get-Command antigravity -ErrorAction SilentlyContinue) -or (Test-Path (Join-Path $env:USERPROFILE '.gemini\antigravity-cli')))

    Write-Host "[Step 1/4] Local CLI Environment Check" -ForegroundColor Yellow
    foreach ($item in @(
        @{ Name = 'Herdr (hc)';       Ok = $hasHc;     Req = 'Required for multi-pane orchestration' },
        @{ Name = 'Codex CLI (GPT)';  Ok = $hasCodex;  Req = 'Required for codex-* panes' },
        @{ Name = 'Antigravity';      Ok = $hasAgy;    Req = 'Recommended coordinator (Gemini)' },
        @{ Name = 'Grok CLI';         Ok = $hasGrok;   Req = 'Optional high-risk reviewer' },
        @{ Name = 'Claude Code CLI';  Ok = $hasClaude; Req = 'Optional high-risk reviewer' }
    )) {
        if ($item.Ok) {
            Write-Host ("  [FOUND]   {0,-18} ({1})" -f $item.Name, $item.Req) -ForegroundColor Green
        } else {
            Write-Host ("  [MISSING] {0,-18} ({1})" -f $item.Name, $item.Req) -ForegroundColor DarkYellow
        }
    }

    # Recommend best profile for this machine
    if ($hasAgy -and $hasCodex -and $hasGrok) {
        $recommended = 'grok'
    } elseif ($hasAgy -and $hasCodex -and $hasClaude) {
        $recommended = 'claude'
    } elseif ($hasAgy -and $hasCodex) {
        $recommended = 'gemini-gpt'
    } elseif ($hasCodex) {
        $recommended = 'gpt-only'
    } else {
        $recommended = 'gemini-gpt'
    }

    # 2. Choose Profile & Fast Mode (Interactive or Non-Interactive)
    $enableFast = -not ($DisableFast.IsPresent -or $env:HERDR_KIT_FAST -eq '0' -or $env:HERDR_KIT_FAST -eq 'false')
    $selectedProfile = $Profile
    if ($selectedProfile -eq 'auto') {
        if ($NonInteractive) {
            $selectedProfile = $recommended
        } else {
            Write-Host "`n[Step 2/4] Select Collaboration Profile (press Enter for recommended)" -ForegroundColor Yellow
            $options = @(
                @{ Key = '1'; Id = 'grok';       Label = 'Antigravity (Gemini) + Codex (GPT) + Grok       [Full 3-vendor setup]' },
                @{ Key = '2'; Id = 'claude';     Label = 'Antigravity (Gemini) + Codex (GPT) + Claude     [3-vendor alt]' },
                @{ Key = '3'; Id = 'gemini-gpt'; Label = 'Antigravity (Gemini) + Codex (GPT) only         [2-vendor cross-review]' },
                @{ Key = '4'; Id = 'gpt-only';   Label = 'Codex (GPT) only                                [Clean-room single-vendor]' }
            )
            $defaultKey = ($options | Where-Object { $_.Id -eq $recommended }).Key
            foreach ($opt in $options) {
                $tag = if ($opt.Id -eq $recommended) { ' (Recommended)' } else { '' }
                Write-Host ("  [{0}] {1}{2}" -f $opt.Key, $opt.Label, $tag)
            }
            $choice = Read-Host "Choose [1-4] (default $defaultKey)"
            if ([string]::IsNullOrWhiteSpace($choice)) { $choice = $defaultKey }
            $picked = $options | Where-Object { $_.Key -eq $choice.Trim() }
            if ($picked) {
                $selectedProfile = $picked.Id
            } else {
                Write-Host "  Invalid choice '$choice', using recommended: $recommended" -ForegroundColor DarkYellow
                $selectedProfile = $recommended
            }

            $fastAns = Read-Host "Enable Codex Fast mode (-c service_tier=priority, ~2x quota)? [Y/n]"
            if (-not [string]::IsNullOrWhiteSpace($fastAns) -and ($fastAns.Trim() -match '^[Nn]')) {
                $enableFast = $false
            }

            $customMain = Read-Host "Codex main model (default: $CodexMainModel)"
            if (-not [string]::IsNullOrWhiteSpace($customMain)) { $CodexMainModel = $customMain.Trim() }
            $customSearch = Read-Host "Codex fast-search model (default: $CodexSearchModel)"
            if (-not [string]::IsNullOrWhiteSpace($customSearch)) { $CodexSearchModel = $customSearch.Trim() }
        }
    }

    Write-Host "`n  -> Selected profile : $selectedProfile" -ForegroundColor Cyan
    Write-Host ("  -> Codex models     : main={0}, search={1}, fast={2}" -f $CodexMainModel, $CodexSearchModel, $(if ($enableFast) { 'ON' } else { 'OFF (Standard)' })) -ForegroundColor Cyan

    # 3. Install Skill + Machine Profile Binding + Matching Herdr Templates
    Write-Host "`n[Step 3/4] Installing Global Skill & Herdr Templates..." -ForegroundColor Yellow

    New-Item -ItemType Directory -Force -Path (Join-Path $skillDst 'references'), (Join-Path $skillDst 'scripts') | Out-Null
    New-Item -ItemType Directory -Force -Path $tplDst | Out-Null

    Copy-Item -Path (Join-Path $skillSrc 'references\*.md') -Destination (Join-Path $skillDst 'references\') -Force
    $spawnPs1 = Join-Path $kitRoot 'scripts\hc-spawn.ps1'
    $spawnSh  = Join-Path $kitRoot 'scripts\hc-spawn.sh'
    if (Test-Path $spawnPs1) { Copy-Item -Path $spawnPs1 -Destination (Join-Path $skillDst 'scripts\hc-spawn.ps1') -Force }
    if (Test-Path $spawnSh)  { Copy-Item -Path $spawnSh  -Destination (Join-Path $skillDst 'scripts\hc-spawn.sh')  -Force }

    $skillText = Get-Content -Path (Join-Path $skillSrc 'SKILL.md') -Raw -Encoding UTF8
    $profileBinding = switch ($selectedProfile) {
        'grok'       { '- **本机已安装档位（`grok` 三厂异构）**：施工 `codex-impl` / `codex-impl-high`，常规审 `codex-review`，高危首选 `codex-review` + `agy-hydrogen-review` 跨厂复核（重度底层异步加 `grok-review`），挑刺 `codex-arch`，调研优先 `Hydrogen` / 备选 `codex-search`。' }
        'claude'     { '- **本机已安装档位（`claude` 三厂异构）**：施工 `codex-impl` / `codex-impl-high`，常规审 `codex-review`，高危跨厂审 `agy-hydrogen-review` / `claude-review`，挑刺 `codex-arch`，调研优先 `Hydrogen` / 备选 `codex-search`。' }
        'gemini-gpt' { '- **本机已安装档位（`gemini-gpt` 双厂异构）**：施工 `codex-impl` / `codex-impl-high`，常规审 `codex-review`，**高危跨厂审用 `agy-hydrogen-review`（Gemini 异构）+ 按需 `codex-review-high`**，挑刺 `codex-arch`，调研优先 `Hydrogen` / 备选 `codex-search`。' }
        'gpt-only'   { '- **本机已安装档位（`gpt-only` 纯 Codex）**：施工 `codex-impl` / `codex-impl-high`，常规审 `codex-review`，**高危审用全新只读 `codex-review-high`（`high` 档，禁 `xhigh`）**，挑刺 `codex-arch`，调研 `codex-search`。' }
    }
    $skillText = $skillText.TrimEnd() + "`n`n## 5. 本机设备绑定（由安装向导自动生成）`n`n$profileBinding`n"
    [System.IO.File]::WriteAllText((Join-Path $skillDst 'SKILL.md'), $skillText, [System.Text.UTF8Encoding]::new($false))

    $baseTemplates = @('codex-impl.md', 'codex-impl-high.md', 'codex-review.md', 'codex-arch.md', 'codex-search.md')
    $extraTemplates = switch ($selectedProfile) {
        'grok'       { @('agy-hydrogen-review.md', 'grok-review.md') }
        'claude'     { @('agy-hydrogen-review.md', 'claude-review.md') }
        'gemini-gpt' { @('agy-hydrogen-review.md', 'codex-review-high.md') }
        'gpt-only'   { @('codex-review-high.md') }
    }

    $selectedTemplates = $baseTemplates + $extraTemplates
    # Clean up mutually exclusive kit-managed templates from a previous profile switch
    $cleaned = @()
    foreach ($file in $managedTemplates) {
        if ($selectedTemplates -notcontains $file) {
            $stale = Join-Path $tplDst $file
            if (Test-Path $stale) {
                Remove-Item -Force $stale
                $cleaned += $file
            }
        }
    }

    $installedTpls = @()
    foreach ($file in $selectedTemplates) {
        $srcPath = Join-Path $tplSrc $file
        $dstPath = Join-Path $tplDst $file
        $content = Get-Content -Path $srcPath -Raw -Encoding UTF8
        if ($CodexMainModel -ne 'gpt-6.3-astra') {
            $content = $content.Replace('gpt-6.3-astra', $CodexMainModel)
        }
        if ($CodexSearchModel -ne 'gpt-6.2-sol') {
            $content = $content.Replace('gpt-6.2-sol', $CodexSearchModel)
        }
        if (-not $enableFast -and $file.StartsWith('codex-')) {
            $content = $content.Replace(' -c service_tier=priority', '')
            $content = $content.Replace(', Fast,', ', Standard,')
        }
        [System.IO.File]::WriteAllText($dstPath, $content, [System.Text.UTF8Encoding]::new($false))
        $installedTpls += $file
    }

    Write-Host "  [OK] Skill     -> $skillDst" -ForegroundColor Green
    Write-Host ("  [OK] Templates -> {0} ({1})" -f $tplDst, ($installedTpls -join ', ')) -ForegroundColor Green
    if ($cleaned.Count -gt 0) {
        Write-Host ("  [CLEAN] Removed stale profile template(s): {0}" -f ($cleaned -join ', ')) -ForegroundColor DarkYellow
    }

    # 4. Windows sh.exe PATH check + Codex Fast hint + Verify
    Write-Host "`n[Step 4/4] Environment Checks & Verification" -ForegroundColor Yellow

    $shCmd = Get-Command sh -ErrorAction SilentlyContinue
    $gitUsrBin = 'C:\Program Files\Git\usr\bin'
    $userPathParts = @(([Environment]::GetEnvironmentVariable('Path', 'User') -split ';') | Where-Object { $_ -ne '' })
    if ($shCmd) {
        Write-Host "  [OK] Found sh -> $($shCmd.Source)" -ForegroundColor Green
    } elseif ($userPathParts -contains $gitUsrBin -and (Test-Path (Join-Path $gitUsrBin 'sh.exe'))) {
        Write-Host "  [OK] $gitUsrBin is already in User PATH (sh.exe ready for new terminals/Herdr)." -ForegroundColor Green
    } elseif (Test-Path (Join-Path $gitUsrBin 'sh.exe')) {
        $doFix = $FixPath.IsPresent
        if (-not $doFix -and -not $NonInteractive) {
            $ans = Read-Host "  Windows hc templates need sh.exe. Add '$gitUsrBin' to your User PATH now? [Y/n]"
            $doFix = [string]::IsNullOrWhiteSpace($ans) -or ($ans.Trim() -match '^[Yy]')
        }
        if ($doFix) {
            $newPath = ($userPathParts + $gitUsrBin) -join ';'
            [Environment]::SetEnvironmentVariable('Path', $newPath, 'User')
            $env:PATH = "$env:PATH;$gitUsrBin"
            Write-Host "  [OK] Added $gitUsrBin to User PATH." -ForegroundColor Green
        } else {
            Write-Host "  [WARN] Skipped PATH update. Re-run with -FixPath if 'hc run <template>' reports sh not found." -ForegroundColor DarkYellow
        }
    } else {
        Write-Host "  [WARN] sh.exe not found. Install Git for Windows and add Git\usr\bin to PATH for hc templates." -ForegroundColor DarkYellow
    }

    if ($enableFast) {
        Write-Host '  [OK] Codex Fast mode (-c service_tier=priority) enabled in codex-* templates (re-run with -DisableFast to switch to Standard).' -ForegroundColor Green
    } else {
        Write-Host '  [OK] Codex Standard mode enabled in codex-* templates (Fast disabled by user).' -ForegroundColor Cyan
        $codexCfg = Join-Path $env:USERPROFILE '.codex\config.toml'
        if ((Test-Path $codexCfg) -and ((Get-Content -Path $codexCfg -Raw -ErrorAction SilentlyContinue) -match 'service_tier\s*=\s*"priority"')) {
            Write-Host '  [TIP] Your ~/.codex/config.toml still sets `service_tier = "priority"`; comment it out if you want Standard tier globally.' -ForegroundColor DarkYellow
        }
    }

    if ($hasHc) {
        Write-Host "`n  Verifying 'hc templates'..." -ForegroundColor Cyan
        try {
            & hc templates
        } catch {
            Write-Host "  [WARN] Could not query running Herdr Core now. Open Herdr APP and run 'hc templates' to verify." -ForegroundColor DarkYellow
        }
    }

    Write-Host "`n==========================================================" -ForegroundColor Green
    Write-Host "  Installation Complete! Next Step:" -ForegroundColor Green
    Write-Host "  Open any project in Herdr and tell your coordinator:" -ForegroundColor Green
    Write-Host '  "Generate AGENTS.md for this repo using hc-multi-model-dev"' -ForegroundColor White
    Write-Host "==========================================================" -ForegroundColor Green
} finally {
    if ($tempDir -and (Test-Path $tempDir)) {
        Remove-Item -Recurse -Force $tempDir -ErrorAction SilentlyContinue
    }
}
