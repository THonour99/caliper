[CmdletBinding()]
param(
    [ValidateSet('auto', 'grok', 'claude', 'gemini-gpt', 'gpt-only')]
    [string]$Profile = $(if ($env:CALIPER_PROFILE) { $env:CALIPER_PROFILE } elseif ($env:HERDR_KIT_PROFILE) { $env:HERDR_KIT_PROFILE } else { 'auto' }),
    [string]$CodexMainModel = $(if ($env:CALIPER_MAIN_MODEL) { $env:CALIPER_MAIN_MODEL } elseif ($env:HERDR_KIT_MAIN_MODEL) { $env:HERDR_KIT_MAIN_MODEL } else { 'gpt-6.3-astra' }),
    [string]$CodexSearchModel = $(if ($env:CALIPER_SEARCH_MODEL) { $env:CALIPER_SEARCH_MODEL } elseif ($env:HERDR_KIT_SEARCH_MODEL) { $env:HERDR_KIT_SEARCH_MODEL } else { 'gpt-6.3-astra' }),
    [string]$Ref = $(if ($env:CALIPER_REF) { $env:CALIPER_REF } elseif ($env:HERDR_KIT_REF) { $env:HERDR_KIT_REF } else { 'main' }),
    [switch]$DisableFast,
    [switch]$FixPath,
    [switch]$SetupAgyTitle,
    [switch]$SetupAgyAllowHc,
    [switch]$SetupCodexAllowHc,
    [switch]$SetupCodexAgents,
    [switch]$InstallHerdrUI,
    [switch]$Reconfigure,
    [switch]$Uninstall,
    [switch]$NonInteractive
)

$ErrorActionPreference = 'Stop'

$repoSlug = 'kovarit/caliper'
$tempDir = $null
$skillDst = Join-Path $env:USERPROFILE '.agents\skills\caliper'
$legacySkillDst = Join-Path $env:USERPROFILE '.agents\skills\hc-multi-model-dev'
$tplDst   = Join-Path $env:APPDATA 'herdr-core\templates'
$herdrAppHome = if ($env:HERDR_APP_HOME) { $env:HERDR_APP_HOME } else { Join-Path $env:USERPROFILE '.config\herdr-app' }
$managedHerdrMods = @('caliper-deck', 'caliper-status', 'caliper-links')
$managedTemplates = @(
    'codex-impl.md', 'codex-impl-high.md', 'codex-review.md', 'codex-review-high.md',
    'codex-arch.md', 'codex-search.md', 'grok-review.md', 'claude-review.md',
    'agy-hydrogen-review.md'
)

if ($Uninstall) {
    Write-Host "==========================================================" -ForegroundColor Yellow
    Write-Host "  Caliper - Uninstall (Windows)" -ForegroundColor Yellow
    Write-Host "==========================================================`n" -ForegroundColor Yellow
    if (Test-Path $skillDst) {
        Remove-Item -Recurse -Force $skillDst
        Write-Host "  [REMOVED] Skill -> $skillDst" -ForegroundColor Green
    } else {
        Write-Host "  [SKIP]    Skill not installed ($skillDst)" -ForegroundColor DarkGray
    }
    if (Test-Path $legacySkillDst) {
        Remove-Item -Recurse -Force $legacySkillDst
        Write-Host "  [REMOVED] Legacy skill -> $legacySkillDst" -ForegroundColor Green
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
        Write-Host "  [SKIP]    No Caliper-managed templates found in $tplDst" -ForegroundColor DarkGray
    }
    foreach ($ruleName in @('caliper.rules', 'herdr-multi-model-kit.rules')) {
        $codexRuleFile = Join-Path $env:USERPROFILE (".codex\rules\$ruleName")
        if (Test-Path $codexRuleFile) {
            Remove-Item -Force $codexRuleFile
            Write-Host "  [REMOVED] Codex rule -> $codexRuleFile" -ForegroundColor Green
        }
    }
    $codexAgentsFile = Join-Path $env:USERPROFILE '.codex\AGENTS.md'
    if (Test-Path $codexAgentsFile) {
        $lines = @(Get-Content -Path $codexAgentsFile -Encoding UTF8)
        $inBlock = $false
        $foundBlock = $false
        $malformed = $false
        $kept = New-Object System.Collections.Generic.List[string]
        foreach ($ln in $lines) {
            if ($ln -match '^\s*<!-- caliper:start -->\s*$') {
                if ($inBlock) { $malformed = $true; break }
                $inBlock = $true
                $foundBlock = $true
                continue
            }
            if ($ln -match '^\s*<!-- caliper:end -->\s*$') {
                if (-not $inBlock) { $malformed = $true; break }
                $inBlock = $false
                continue
            }
            if (-not $inBlock) { $kept.Add($ln) }
        }
        if ($inBlock) { $malformed = $true }
        if ($malformed) {
            Write-Host "  [WARN] Unpaired caliper markers in $codexAgentsFile; left untouched to preserve user content." -ForegroundColor DarkYellow
        } elseif ($foundBlock) {
            while ($kept.Count -gt 0 -and [string]::IsNullOrWhiteSpace($kept[$kept.Count - 1])) {
                $kept.RemoveAt($kept.Count - 1)
            }
            if ($kept.Count -eq 0) {
                Remove-Item -Force $codexAgentsFile
                Write-Host "  [REMOVED] Codex trigger file -> $codexAgentsFile" -ForegroundColor Green
            } else {
                [System.IO.File]::WriteAllText($codexAgentsFile, (($kept -join "`n") + "`n"), [System.Text.UTF8Encoding]::new($false))
                Write-Host "  [REMOVED] Caliper block from -> $codexAgentsFile (user content preserved)" -ForegroundColor Green
            }
        }
    }
    $caliperLayout = Join-Path $herdrAppHome 'layouts\caliper.json'
    if (Test-Path $caliperLayout) {
        Remove-Item -Force $caliperLayout
        Write-Host "  [REMOVED] Herdr layout -> $caliperLayout" -ForegroundColor Green
    }
    foreach ($modName in $managedHerdrMods) {
        $modDir = Join-Path $herdrAppHome ("mods\$modName")
        if (Test-Path $modDir) {
            Remove-Item -Recurse -Force $modDir
            Write-Host "  [REMOVED] Herdr mod -> $modDir" -ForegroundColor Green
        }
    }
    Write-Host "`nUninstall complete (your personal config.toml, PATH, and custom templates were untouched)." -ForegroundColor Green
    return
}

try {
    # Support both local clone (`.\install.ps1`) and remote one-liner (`irm ... | iex`)
    $scriptPath = $MyInvocation.MyCommand.Path
    $kitRoot = if (-not [string]::IsNullOrWhiteSpace($scriptPath)) { Split-Path -Parent $scriptPath } else { $null }

    if ([string]::IsNullOrWhiteSpace($kitRoot) -or -not (Test-Path (Join-Path $kitRoot 'skills\caliper\SKILL.md'))) {
        $tempDir = Join-Path ([System.IO.Path]::GetTempPath()) ("caliper-" + [guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Force -Path $tempDir | Out-Null
        $zipPath = Join-Path $tempDir 'caliper.zip'
        if ($Ref -match '^refs/') {
            $zipUrl = "https://github.com/$repoSlug/archive/$Ref.zip"
        } elseif ($Ref -match '^v\d+\.\d+\.\d+') {
            $zipUrl = "https://github.com/$repoSlug/archive/refs/tags/$Ref.zip"
        } else {
            $zipUrl = "https://github.com/$repoSlug/archive/$Ref.zip"
        }
        Write-Host "[Bootstrap] Downloading $repoSlug ($Ref)..." -ForegroundColor Cyan
        try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}
        Invoke-WebRequest -Uri $zipUrl -OutFile $zipPath -UseBasicParsing
        Expand-Archive -Path $zipPath -DestinationPath $tempDir -Force
        $extracted = Get-ChildItem -Path $tempDir -Directory | Where-Object { Test-Path (Join-Path $_.FullName 'skills\caliper\SKILL.md') } | Select-Object -First 1
        if (-not $extracted) {
            throw "Downloaded archive did not contain skills/caliper/SKILL.md."
        }
        $kitRoot = $extracted.FullName
    }

    $skillSrc = Join-Path $kitRoot 'skills\caliper'
    $tplSrc   = Join-Path $kitRoot 'herdr-templates'

    Write-Host "==========================================================" -ForegroundColor Cyan
    Write-Host "  Caliper - Guided Installer (Windows)" -ForegroundColor Cyan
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

    if (-not $hasHc) {
        Write-Host "  [HINT] Install Herdr APP / herdr-core so 'hc' is available on PATH." -ForegroundColor DarkYellow
    }
    if (-not $hasCodex) {
        Write-Host "  [HINT] Install Codex CLI (e.g. 'npm install -g @openai/codex') for codex-* templates." -ForegroundColor DarkYellow
    }

    # Recommend best profile for this machine (prefer fast Gemini+GPT / Claude; Grok kept as explicit opt-in)
    if ($hasAgy -and $hasCodex -and $hasClaude) {
        $recommended = 'claude'
    } elseif ($hasAgy -and $hasCodex) {
        $recommended = 'gemini-gpt'
    } elseif ($hasCodex) {
        $recommended = 'gpt-only'
    } else {
        $recommended = 'gemini-gpt'
    }

    # Load saved .kit-config for zero-prompt returning-user upgrades (unless -Reconfigure is passed)
    $configFile = Join-Path $skillDst '.kit-config'
    $savedCfg = @{}
    $fastUpgrade = $false
    if ((-not $Reconfigure.IsPresent) -and (Test-Path $configFile)) {
        foreach ($line in (Get-Content -Path $configFile -Encoding UTF8 -ErrorAction SilentlyContinue)) {
            if ($line -match '^\s*([A-Z0-9_]+)=(.*)$') {
                $savedCfg[$matches[1]] = $matches[2].Trim()
            }
        }
        if ($savedCfg.ContainsKey('PROFILE') -and $savedCfg['PROFILE'] -in @('grok', 'claude', 'gemini-gpt', 'gpt-only')) {
            $fastUpgrade = $true
        }
    }

    $explicitProfile = $PSBoundParameters.ContainsKey('Profile') -or (-not [string]::IsNullOrWhiteSpace($env:CALIPER_PROFILE)) -or (-not [string]::IsNullOrWhiteSpace($env:HERDR_KIT_PROFILE))
    $explicitMain    = $PSBoundParameters.ContainsKey('CodexMainModel') -or (-not [string]::IsNullOrWhiteSpace($env:CALIPER_MAIN_MODEL)) -or (-not [string]::IsNullOrWhiteSpace($env:HERDR_KIT_MAIN_MODEL))
    $explicitSearch  = $PSBoundParameters.ContainsKey('CodexSearchModel') -or (-not [string]::IsNullOrWhiteSpace($env:CALIPER_SEARCH_MODEL)) -or (-not [string]::IsNullOrWhiteSpace($env:HERDR_KIT_SEARCH_MODEL))
    $fastEnv = if (-not [string]::IsNullOrWhiteSpace($env:CALIPER_FAST)) { $env:CALIPER_FAST } else { $env:HERDR_KIT_FAST }
    $explicitFast = $DisableFast.IsPresent -or (-not [string]::IsNullOrWhiteSpace($fastEnv))

    if ($fastUpgrade) {
        if (-not $explicitProfile) { $Profile = $savedCfg['PROFILE'] }
        if ((-not $explicitMain) -and $savedCfg.ContainsKey('CODEX_MAIN_MODEL') -and $savedCfg['CODEX_MAIN_MODEL']) {
            $CodexMainModel = $savedCfg['CODEX_MAIN_MODEL']
        }
        if ((-not $explicitSearch) -and $savedCfg.ContainsKey('CODEX_SEARCH_MODEL') -and $savedCfg['CODEX_SEARCH_MODEL']) {
            $CodexSearchModel = $savedCfg['CODEX_SEARCH_MODEL']
        }
        if ((-not $explicitFast) -and $savedCfg.ContainsKey('ENABLE_FAST')) {
            $fastEnv = $savedCfg['ENABLE_FAST']
        }
        Write-Host ("`n[Fast Upgrade] Reusing saved config (profile={0}, main={1}, fast={2}). Pass -Reconfigure to change options." -f $Profile, $CodexMainModel, $(if ($fastEnv -eq '0' -or $fastEnv -eq 'false') { 'OFF' } else { 'ON' })) -ForegroundColor Cyan
    }

    $skipPrompts = $NonInteractive.IsPresent -or $fastUpgrade

    # 2. Choose Profile & Fast Mode (Interactive or Non-Interactive)
    $enableFast = -not ($DisableFast.IsPresent -or $fastEnv -eq '0' -or $fastEnv -eq 'false')
    $selectedProfile = $Profile
    if ($selectedProfile -eq 'auto') {
        if ($skipPrompts) {
            $selectedProfile = $recommended
        } else {
            Write-Host "`n[Step 2/4] Select Collaboration Profile (press Enter for recommended)" -ForegroundColor Yellow
            $options = @(
                @{ Key = '1'; Id = 'gemini-gpt'; Label = 'Antigravity (Gemini) + Codex (GPT)              [Gemini lead + GPT workers/review]' },
                @{ Key = '2'; Id = 'claude';     Label = 'Antigravity (Gemini) + Codex (GPT) + Claude     [3-vendor fast cross-review]' },
                @{ Key = '3'; Id = 'gpt-only';   Label = 'Codex (GPT) only                                [Clean-room single-vendor]' },
                @{ Key = '4'; Id = 'grok';       Label = 'Antigravity (Gemini) + Codex (GPT) + Grok       [Optional compat; grok low ~2-3m]' }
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

            $explicitSearch = $PSBoundParameters.ContainsKey('CodexSearchModel') -or (-not [string]::IsNullOrWhiteSpace($env:CALIPER_SEARCH_MODEL)) -or (-not [string]::IsNullOrWhiteSpace($env:HERDR_KIT_SEARCH_MODEL))
            $customMain = Read-Host "Codex main model (default: $CodexMainModel)"
            if (-not [string]::IsNullOrWhiteSpace($customMain)) {
                $CodexMainModel = $customMain.Trim()
                if (-not $explicitSearch) { $CodexSearchModel = $CodexMainModel }
            }
            $customSearch = Read-Host "Codex fast-search model (default: $CodexSearchModel)"
            if (-not [string]::IsNullOrWhiteSpace($customSearch)) { $CodexSearchModel = $customSearch.Trim() }
        }
    }

    Write-Host "`n  -> Selected profile : $selectedProfile" -ForegroundColor Cyan
    Write-Host ("  -> Codex models     : main={0}, search={1}, fast={2}" -f $CodexMainModel, $CodexSearchModel, $(if ($enableFast) { 'ON' } else { 'OFF (Standard)' })) -ForegroundColor Cyan

    # 3. Install Skill + Machine Profile Binding + Matching Herdr Templates
    Write-Host "`n[Step 3/4] Installing Global Skill & Herdr Templates..." -ForegroundColor Yellow

    $kitVersionFile = Join-Path $kitRoot 'VERSION'
    $kitVersion = if (Test-Path $kitVersionFile) { (Get-Content -Path $kitVersionFile -Raw -Encoding UTF8).Trim() } else { 'unknown' }
    $hasLegacySkill = Test-Path $legacySkillDst
    $isUpgrade = (Test-Path (Join-Path $skillDst 'SKILL.md')) -or $hasLegacySkill
    $prevVersionFile = Join-Path $skillDst '.kit-version'
    $legacyVersionFile = Join-Path $legacySkillDst '.kit-version'
    $prevVersion = if (Test-Path $prevVersionFile) { (Get-Content -Path $prevVersionFile -Raw -Encoding UTF8).Trim() } elseif (Test-Path $legacyVersionFile) { (Get-Content -Path $legacyVersionFile -Raw -Encoding UTF8).Trim() } elseif ($isUpgrade) { 'pre-1.0.2' } else { '' }
    if ($hasLegacySkill) {
        Remove-Item -Recurse -Force $legacySkillDst
        Write-Host "  [MIGRATE] Removed legacy skill 'hc-multi-model-dev' ($prevVersion) -> installing 'caliper' ($kitVersion)." -ForegroundColor Cyan
    } elseif ($isUpgrade) {
        Write-Host "  [UPGRADE] Updating caliper ($prevVersion -> $kitVersion) with clean references/scripts sync." -ForegroundColor Cyan
    }

    # Clean kit-managed subdirectories so deleted/renamed files from older versions never linger
    foreach ($sub in @('references', 'scripts')) {
        $subPath = Join-Path $skillDst $sub
        if (Test-Path $subPath) {
            Remove-Item -Recurse -Force $subPath
        }
    }
    New-Item -ItemType Directory -Force -Path (Join-Path $skillDst 'references'), (Join-Path $skillDst 'scripts') | Out-Null
    New-Item -ItemType Directory -Force -Path $tplDst | Out-Null

    Copy-Item -Path (Join-Path $skillSrc 'references\*.md') -Destination (Join-Path $skillDst 'references\') -Force
    foreach ($helperName in @('hc-spawn.ps1', 'hc-spawn.sh', 'hc-send.ps1', 'hc-send.sh', 'hc-handoff.ps1', 'hc-handoff.sh')) {
        $srcHelper = Join-Path $kitRoot ("scripts\$helperName")
        if (Test-Path $srcHelper) {
            Copy-Item -Path $srcHelper -Destination (Join-Path $skillDst ("scripts\$helperName")) -Force
        }
    }

    $skillText = Get-Content -Path (Join-Path $skillSrc 'SKILL.md') -Raw -Encoding UTF8
    $profileBinding = switch ($selectedProfile) {
        'grok'       { '- **Local profile (`grok` optional 3-vendor)**: impl `codex-impl` / `codex-impl-high`, regular review `codex-review`, high-risk review `grok-review` (`low` no-memory `plan`), arch `codex-arch`, search `codex-search` / native read-only research.' }
        'claude'     { '- **Local profile (`claude` 3-vendor)**: impl `codex-impl` / `codex-impl-high`, regular review `codex-review`, high-risk cross-review `claude-review` (`plan` mode), arch `codex-arch`, search `codex-search` / native read-only research.' }
        'gemini-gpt' { '- **Local profile (`gemini-gpt` 2-vendor)**: impl `codex-impl` / `codex-impl-high`, regular review `codex-review`, **high-risk review `codex-review-high` (GPT `high`, no `xhigh`) + coordinator Gemini final check**, arch `codex-arch`, search `codex-search` / native read-only research.' }
        'gpt-only'   { '- **Local profile (`gpt-only` clean-room Codex)**: impl `codex-impl` / `codex-impl-high`, regular review `codex-review`, **high-risk review `codex-review-high` (`high`, no `xhigh`)**, arch `codex-arch`, search `codex-search`.' }
    }
    $skillText = $skillText.TrimEnd() + "`n`n## 5. Local Machine Profile Binding (Auto-Generated)`n`n$profileBinding`n"
    [System.IO.File]::WriteAllText((Join-Path $skillDst 'SKILL.md'), $skillText, [System.Text.UTF8Encoding]::new($false))
    [System.IO.File]::WriteAllText($prevVersionFile, ($kitVersion + "`n"), [System.Text.UTF8Encoding]::new($false))

    $baseTemplates = @('codex-impl.md', 'codex-impl-high.md', 'codex-review.md', 'codex-arch.md', 'codex-search.md')
    $extraTemplates = switch ($selectedProfile) {
        'grok'       { @('grok-review.md') }
        'claude'     { @('claude-review.md') }
        'gemini-gpt' { @('codex-review-high.md') }
        'gpt-only'   { @('codex-review-high.md') }
    }

    $selectedTemplates = @($baseTemplates + $extraTemplates)
    # Preserve and refresh opt-in agy-hydrogen-review.md if user already enabled it on an Antigravity profile
    if ($selectedProfile -ne 'gpt-only' -and (Test-Path (Join-Path $tplDst 'agy-hydrogen-review.md')) -and (Test-Path (Join-Path $tplSrc 'agy-hydrogen-review.md'))) {
        $selectedTemplates += 'agy-hydrogen-review.md'
    }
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
        if ($file -eq 'codex-search.md') {
            if ($CodexSearchModel -ne 'gpt-6.3-astra') {
                $content = $content.Replace('gpt-6.3-astra', $CodexSearchModel)
            }
        } elseif ($file.StartsWith('codex-') -and $CodexMainModel -ne 'gpt-6.3-astra') {
            $content = $content.Replace('gpt-6.3-astra', $CodexMainModel)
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
    $gitUsrBin = $null
    if (-not $shCmd -and $env:OS -eq 'Windows_NT') {
        $gitCmd = Get-Command git -ErrorAction SilentlyContinue
        if ($gitCmd -and $gitCmd.Source) {
            $gitDir = Split-Path -Parent $gitCmd.Source
            foreach ($rel in @('..\usr\bin', '..\..\usr\bin')) {
                $cand = [System.IO.Path]::GetFullPath((Join-Path $gitDir $rel))
                if (Test-Path (Join-Path $cand 'sh.exe')) {
                    $gitUsrBin = $cand
                    break
                }
            }
        }
        if (-not $gitUsrBin) {
            foreach ($fallback in @('C:\Program Files\Git\usr\bin', 'C:\Program Files (x86)\Git\usr\bin')) {
                if (Test-Path (Join-Path $fallback 'sh.exe')) {
                    $gitUsrBin = $fallback
                    break
                }
            }
        }
    }
    $userPathParts = @(([Environment]::GetEnvironmentVariable('Path', 'User') -split ';') | Where-Object { $_ -ne '' } | ForEach-Object { $_.TrimEnd('\') })
    if ($shCmd) {
        Write-Host "  [OK] Found sh -> $($shCmd.Source)" -ForegroundColor Green
    } elseif ($gitUsrBin -and ($userPathParts -contains $gitUsrBin.TrimEnd('\'))) {
        Write-Host "  [OK] $gitUsrBin is already in User PATH (restart Herdr/terminal if 'hc run <template>' still reports sh not found)." -ForegroundColor Green
    } elseif ($gitUsrBin) {
        $doFix = $FixPath.IsPresent
        if (-not $doFix -and -not $skipPrompts) {
            $ans = Read-Host "  Windows hc templates need sh.exe. Add '$gitUsrBin' to your User PATH now? [Y/n]"
            $doFix = [string]::IsNullOrWhiteSpace($ans) -or ($ans.Trim() -match '^[Yy]')
        }
        if ($doFix) {
            $newPath = ($userPathParts + $gitUsrBin) -join ';'
            [Environment]::SetEnvironmentVariable('Path', $newPath, 'User')
            $env:PATH = "$env:PATH;$gitUsrBin"
            Write-Host "  [OK] Added $gitUsrBin to User PATH. Restart Herdr/terminal for new PATH to take effect." -ForegroundColor Green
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

    # Optional Antigravity CLI integrations (only when Antigravity is detected and profile != gpt-only)
    $wantTitle = $false
    $wantAllow = $false
    if ($hasAgy -and $selectedProfile -ne 'gpt-only') {
        $agyDir = Join-Path $env:USERPROFILE '.gemini\antigravity-cli'
        $agyCfgPath = Join-Path $agyDir 'settings.json'
        $nodeCmd = Get-Command node -ErrorAction SilentlyContinue
        $pyCmd   = Get-Command python -ErrorAction SilentlyContinue

        $titleEnv = if (-not [string]::IsNullOrWhiteSpace($env:CALIPER_AGY_TITLE)) { $env:CALIPER_AGY_TITLE } else { $env:HERDR_KIT_AGY_TITLE }
        $allowEnv = if (-not [string]::IsNullOrWhiteSpace($env:CALIPER_AGY_ALLOW_HC)) { $env:CALIPER_AGY_ALLOW_HC } else { $env:HERDR_KIT_AGY_ALLOW_HC }
        if ($fastUpgrade -and [string]::IsNullOrWhiteSpace($titleEnv) -and $savedCfg.ContainsKey('SETUP_AGY_TITLE')) { $titleEnv = $savedCfg['SETUP_AGY_TITLE'] }
        if ($fastUpgrade -and [string]::IsNullOrWhiteSpace($allowEnv) -and $savedCfg.ContainsKey('SETUP_AGY_ALLOW_HC')) { $allowEnv = $savedCfg['SETUP_AGY_ALLOW_HC'] }
        $wantTitle = $SetupAgyTitle.IsPresent -or ($titleEnv -eq '1') -or ($titleEnv -eq 'true')
        $wantAllow = $SetupAgyAllowHc.IsPresent -or ($allowEnv -eq '1') -or ($allowEnv -eq 'true')

        if (-not $skipPrompts) {
            if (-not $wantTitle) {
                $ansTitle = Read-Host "  Configure Antigravity -> Herdr dynamic session titles (replaces '1/2/3' tabs)? [Y/n]"
                $wantTitle = [string]::IsNullOrWhiteSpace($ansTitle) -or ($ansTitle.Trim() -match '^[Yy]')
            }
            if (-not $wantAllow) {
                Write-Host "  Antigravity allowlist option adds minimal cross-project rules for:" -ForegroundColor DarkGray
                Write-Host "    - hc collaboration subcommands (excludes 'hc server' and 'hc exec')" -ForegroundColor DarkGray
                Write-Host "    - hc-spawn/hc-send/hc-handoff scripts and read-only git queries (excludes add/commit/push)" -ForegroundColor DarkGray
                $ansAllow = Read-Host "  Add minimal hc + read-only git allowlist to Antigravity settings.json? [Y/n]"
                $wantAllow = [string]::IsNullOrWhiteSpace($ansAllow) -or ($ansAllow.Trim() -match '^[Yy]')
            }
        }

        if ($wantTitle -or $wantAllow) {
            if ($nodeCmd) {
                New-Item -ItemType Directory -Force -Path $agyDir | Out-Null
                $titleScript = Join-Path $agyDir 'agy-title.js'
                if ($wantTitle) {
                    $titleBody = @(
                        'let raw = "";',
                        'process.stdin.setEncoding("utf8");',
                        'process.stdin.on("data", (c) => { raw += c; });',
                        'process.stdin.on("end", () => {',
                        '  try {',
                        '    const t = (JSON.parse(raw).conversation_title || "").trim();',
                        '    process.stdout.write(t || "Antigravity");',
                        '  } catch {',
                        '    process.stdout.write("Antigravity");',
                        '  }',
                        '});',
                        ''
                    ) -join "`n"
                    [System.IO.File]::WriteAllText($titleScript, $titleBody, [System.Text.UTF8Encoding]::new($false))
                }
                $mergeJs = @'
const fs = require("fs");
const cfgPath = process.argv[2];
const titleScript = process.argv[3];
const wantTitle = process.argv[4] === "1";
const wantAllow = process.argv[5] === "1";

let cfg = {};
if (fs.existsSync(cfgPath)) {
  fs.copyFileSync(cfgPath, cfgPath + ".bak");
  cfg = JSON.parse(fs.readFileSync(cfgPath, "utf8"));
}

const changed = [];
if (wantTitle) {
  if (!cfg.title) {
    cfg.title = {
      type: "command",
      command: "node " + titleScript.replace(/\\/g, "/"),
      enabled: true
    };
    changed.push("title-hook");
  } else {
    changed.push("title-kept-existing");
  }
}

if (wantAllow) {
  const legacyRules = new Set([
    "command(regex:hc (ls|get|read|wait|send|keys|interrupt|run|kill|rm|label|templates|events))",
    "unsandboxed(regex:hc (ls|get|read|wait|send|keys|interrupt|run|kill|rm|label|templates|events))",
    "command(regex:.*hc-spawn\\.ps1)",
    "unsandboxed(regex:.*hc-spawn\\.ps1)",
    "command(regex:.*(hc-spawn|hc-send|hc-handoff)\\.ps1)",
    "unsandboxed(regex:.*(hc-spawn|hc-send|hc-handoff)\\.ps1)",
    "command(regex:git (status|diff|log|show|branch|rev-parse|describe|merge-base|ls-files|ls-tree|cat-file|blame|tag))",
    "unsandboxed(regex:git (status|diff|log|show|branch|rev-parse|describe|merge-base|ls-files|ls-tree|cat-file|blame|tag))",
    "command(git worktree list)",
    "unsandboxed(git worktree list)"
  ]);
  const patterns = [
    "^hc (ls|get|read|wait|send|keys|interrupt|run|kill|rm|label|templates|events)(\\s+.*)?$",
    "^((&\\s*)?|pwsh(\\s+-NoProfile)?\\s+-File\\s+)[\"']?([^\"'\\s]*[\\\\/])?(hc-spawn|hc-send|hc-handoff)\\.ps1[\"']?(\\s+[^;&|]+)?$",
    "^git(\\s+-C\\s+(\\S+|\"[^\"]+\"|'[^']+'))?\\s+(status|diff|log|show|branch|rev-parse|describe|merge-base|ls-files|ls-tree|cat-file|blame|tag|worktree\\s+list)(\\s+[^;&|]+)?$"
  ];
  cfg.permissions = cfg.permissions || {};
  cfg.permissions.allow = Array.isArray(cfg.permissions.allow) ? cfg.permissions.allow : [];
  const beforeLen = cfg.permissions.allow.length;
  cfg.permissions.allow = cfg.permissions.allow.filter((r) => !legacyRules.has(r));
  const pruned = beforeLen - cfg.permissions.allow.length;
  let added = 0;
  for (const p of patterns) {
    for (const r of [`command(regex:${p})`, `unsandboxed(regex:${p})`]) {
      if (!cfg.permissions.allow.includes(r)) {
        cfg.permissions.allow.push(r);
        added++;
      }
    }
  }
  changed.push("allowlist(+" + added + (pruned > 0 ? ",-" + pruned + " legacy" : "") + ")");
}

fs.writeFileSync(cfgPath, JSON.stringify(cfg, null, 2) + "\n", "utf8");
console.log(changed.join(", "));
'@
                $tmpMerge = Join-Path ([System.IO.Path]::GetTempPath()) ("herdr-kit-merge-" + [guid]::NewGuid().ToString('N') + ".js")
                try {
                    [System.IO.File]::WriteAllText($tmpMerge, $mergeJs, [System.Text.UTF8Encoding]::new($false))
                    $res = & $nodeCmd.Source $tmpMerge $agyCfgPath $titleScript $(if ($wantTitle) { '1' } else { '0' }) $(if ($wantAllow) { '1' } else { '0' })
                } finally {
                    Remove-Item -Force -ErrorAction SilentlyContinue $tmpMerge
                }
                Write-Host "  [OK] Antigravity settings updated ($res) -> $agyCfgPath (backup: settings.json.bak)" -ForegroundColor Green
                Write-Host "  [NOTE] Restart any already-running 'agy' sessions for settings.json changes to take effect." -ForegroundColor Cyan
            } elseif ($pyCmd) {
                New-Item -ItemType Directory -Force -Path $agyDir | Out-Null
                $titleScript = Join-Path $agyDir 'agy-title.py'
                if ($wantTitle) {
                    $titleBody = @(
                        'import json, sys',
                        'try:',
                        '    d = json.loads(sys.stdin.read() or "{}")',
                        '    t = (d.get("conversation_title") or "").strip()',
                        '    sys.stdout.write(t or "Antigravity")',
                        'except Exception:',
                        '    sys.stdout.write("Antigravity")',
                        ''
                    ) -join "`n"
                    [System.IO.File]::WriteAllText($titleScript, $titleBody, [System.Text.UTF8Encoding]::new($false))
                }
                $mergePy = @'
import json, os, shutil, sys
cfg_path, title_script, want_title, want_allow = sys.argv[1], sys.argv[2], sys.argv[3] == "1", sys.argv[4] == "1"
cfg = {}
if os.path.exists(cfg_path):
    shutil.copy2(cfg_path, cfg_path + ".bak")
    with open(cfg_path, "r", encoding="utf-8") as f:
        cfg = json.load(f)
changed = []
if want_title:
    if "title" not in cfg:
        cfg["title"] = {"type": "command", "command": "python -X utf8 " + title_script.replace("\\", "/"), "enabled": True}
        changed.append("title-hook")
    else:
        changed.append("title-kept-existing")
if want_allow:
    legacy_rules = {
        "command(regex:hc (ls|get|read|wait|send|keys|interrupt|run|kill|rm|label|templates|events))",
        "unsandboxed(regex:hc (ls|get|read|wait|send|keys|interrupt|run|kill|rm|label|templates|events))",
        r"command(regex:.*hc-spawn\.ps1)",
        r"unsandboxed(regex:.*hc-spawn\.ps1)",
        r"command(regex:.*(hc-spawn|hc-send|hc-handoff)\.ps1)",
        r"unsandboxed(regex:.*(hc-spawn|hc-send|hc-handoff)\.ps1)",
        "command(regex:git (status|diff|log|show|branch|rev-parse|describe|merge-base|ls-files|ls-tree|cat-file|blame|tag))",
        "unsandboxed(regex:git (status|diff|log|show|branch|rev-parse|describe|merge-base|ls-files|ls-tree|cat-file|blame|tag))",
        "command(git worktree list)",
        "unsandboxed(git worktree list)",
    }
    patterns = [
        r"^hc (ls|get|read|wait|send|keys|interrupt|run|kill|rm|label|templates|events)(\s+.*)?$",
        r"^((&\s*)?|pwsh(\s+-NoProfile)?\s+-File\s+)[\"']?([^\"'\s]*[\\/])?(hc-spawn|hc-send|hc-handoff)\.ps1[\"']?(\s+[^;&|]+)?$",
        r"^git(\s+-C\s+(\S+|\"[^\"]+\"|'[^']+'))?\s+(status|diff|log|show|branch|rev-parse|describe|merge-base|ls-files|ls-tree|cat-file|blame|tag|worktree\s+list)(\s+[^;&|]+)?$",
    ]
    perms = cfg.setdefault("permissions", {})
    allow = perms.setdefault("allow", [])
    if not isinstance(allow, list):
        allow = []
    before_len = len(allow)
    allow = [r for r in allow if r not in legacy_rules]
    perms["allow"] = allow
    pruned = before_len - len(allow)
    added = 0
    for p in patterns:
        for r in (f"command(regex:{p})", f"unsandboxed(regex:{p})"):
            if r not in allow:
                allow.append(r)
                added += 1
    suffix = f",-{pruned} legacy" if pruned > 0 else ""
    changed.append(f"allowlist(+{added}{suffix})")
with open(cfg_path, "w", encoding="utf-8", newline="\n") as f:
    json.dump(cfg, f, ensure_ascii=False, indent=2)
    f.write("\n")
print(", ".join(changed))
'@
                $tmpMerge = Join-Path ([System.IO.Path]::GetTempPath()) ("herdr-kit-merge-" + [guid]::NewGuid().ToString('N') + ".py")
                try {
                    [System.IO.File]::WriteAllText($tmpMerge, $mergePy, [System.Text.UTF8Encoding]::new($false))
                    $res = & $pyCmd.Source -X utf8 $tmpMerge $agyCfgPath $titleScript $(if ($wantTitle) { '1' } else { '0' }) $(if ($wantAllow) { '1' } else { '0' })
                } finally {
                    Remove-Item -Force -ErrorAction SilentlyContinue $tmpMerge
                }
                Write-Host "  [OK] Antigravity settings updated ($res) -> $agyCfgPath (backup: settings.json.bak)" -ForegroundColor Green
                Write-Host "  [NOTE] Restart any already-running 'agy' sessions for settings.json changes to take effect." -ForegroundColor Cyan
            } else {
                Write-Host "  [SKIP] Neither 'node' nor 'python' found; skipped Antigravity settings.json update." -ForegroundColor DarkYellow
            }
        }
    }

    # Optional Codex execpolicy rule for gpt-only / Codex coordinators (excludes hc server/exec/file)
    $codexAllowEnv = if (-not [string]::IsNullOrWhiteSpace($env:CALIPER_CODEX_ALLOW_HC)) { $env:CALIPER_CODEX_ALLOW_HC } else { $env:HERDR_KIT_CODEX_ALLOW_HC }
    if ($fastUpgrade -and [string]::IsNullOrWhiteSpace($codexAllowEnv) -and $savedCfg.ContainsKey('SETUP_CODEX_ALLOW_HC')) { $codexAllowEnv = $savedCfg['SETUP_CODEX_ALLOW_HC'] }
    $wantCodexAllow = $SetupCodexAllowHc.IsPresent -or ($codexAllowEnv -eq '1') -or ($codexAllowEnv -eq 'true')
    $codexRulesDir = Join-Path $env:USERPROFILE '.codex\rules'
    $legacyCodexRule = Join-Path $codexRulesDir 'herdr-multi-model-kit.rules'
    if ($hasCodex -and ($selectedProfile -eq 'gpt-only' -or $wantCodexAllow)) {
        if (-not $skipPrompts -and -not $wantCodexAllow) {
            $ansCodex = Read-Host "  Add minimal hc collaboration rule to ~/.codex/rules/caliper.rules (for Codex coordinator)? [Y/n]"
            $wantCodexAllow = [string]::IsNullOrWhiteSpace($ansCodex) -or ($ansCodex.Trim() -match '^[Yy]')
        }
        if ($wantCodexAllow) {
            New-Item -ItemType Directory -Force -Path $codexRulesDir | Out-Null
            if (Test-Path $legacyCodexRule) {
                Remove-Item -Force $legacyCodexRule
                Write-Host "  [MIGRATE] Removed legacy Codex rule -> $legacyCodexRule" -ForegroundColor Cyan
            }
            $codexRulePath = Join-Path $codexRulesDir 'caliper.rules'
            $hcCandidates = @('"hc"', '"hc.exe"')
            $hcCmdObj = Get-Command hc -ErrorAction SilentlyContinue
            if ($hcCmdObj -and $hcCmdObj.Source) {
                $escapedHc = $hcCmdObj.Source.Replace('\', '\\')
                $hcCandidates += ('"' + $escapedHc + '"')
            }
            $hcList = ($hcCandidates | Select-Object -Unique) -join ', '
            $ruleBody = @(
                '# Managed by caliper (safe to remove via install.ps1 -Uninstall).',
                '# Allows Herdr multi-pane collaboration subcommands outside sandbox, excluding',
                '# destructive/host-wide subcommands like hc server, hc exec, and hc file.',
                'prefix_rule(',
                '    pattern = [',
                "        [$hcList],",
                '        ["ls", "get", "read", "wait", "send", "keys", "interrupt", "run", "kill", "rm", "label", "templates", "events"],',
                '    ],',
                '    decision = "allow",',
                '    justification = "Allow Herdr multi-pane collaboration subcommands outside sandbox (excludes server/exec/file).",',
                ')',
                ''
            ) -join "`n"
            [System.IO.File]::WriteAllText($codexRulePath, $ruleBody, [System.Text.UTF8Encoding]::new($false))
            Write-Host "  [OK] Codex rule -> $codexRulePath" -ForegroundColor Green
        }
    }

    # Optional Codex >= 0.176.0 auto-trigger block in ~/.codex/AGENTS.md (since Codex omits skill descriptions at startup)
    $codexAgentsEnv = $env:CALIPER_CODEX_AGENTS
    if ($fastUpgrade -and [string]::IsNullOrWhiteSpace($codexAgentsEnv) -and $savedCfg.ContainsKey('SETUP_CODEX_AGENTS')) { $codexAgentsEnv = $savedCfg['SETUP_CODEX_AGENTS'] }
    $wantCodexAgents = $SetupCodexAgents.IsPresent -or ($codexAgentsEnv -eq '1') -or ($codexAgentsEnv -eq 'true')
    if ($hasCodex -and ($selectedProfile -eq 'gpt-only' -or $wantCodexAgents)) {
        if (-not $skipPrompts -and -not $wantCodexAgents) {
            $ansAgents = Read-Host "  Add 3-line caliper auto-trigger block to ~/.codex/AGENTS.md (needed for Codex >= 0.176.0)? [Y/n]"
            $wantCodexAgents = [string]::IsNullOrWhiteSpace($ansAgents) -or ($ansAgents.Trim() -match '^[Yy]')
        }
        if ($wantCodexAgents) {
            $codexDir = Join-Path $env:USERPROFILE '.codex'
            New-Item -ItemType Directory -Force -Path $codexDir | Out-Null
            $codexAgentsPath = Join-Path $codexDir 'AGENTS.md'
            $triggerBlock = @(
                '<!-- caliper:start -->',
                'In Herdr (`$HC_TERMINAL_ID` set), for multi-file features, refactors, tricky bug debugging, perf optimizations, architecture design, or code reviews, read and follow `~/.agents/skills/caliper/SKILL.md` first (skip for trivial 1-2 line edits, routine builds, and read-only Q&A).',
                '<!-- caliper:end -->'
            ) -join "`n"
            $existingLines = if (Test-Path $codexAgentsPath) { @(Get-Content -Path $codexAgentsPath -Encoding UTF8) } else { @() }
            $inBlock = $false
            $malformed = $false
            $kept = New-Object System.Collections.Generic.List[string]
            foreach ($ln in $existingLines) {
                if ($ln -match '^\s*<!-- caliper:start -->\s*$') {
                    if ($inBlock) { $malformed = $true; break }
                    $inBlock = $true
                    continue
                }
                if ($ln -match '^\s*<!-- caliper:end -->\s*$') {
                    if (-not $inBlock) { $malformed = $true; break }
                    $inBlock = $false
                    continue
                }
                if (-not $inBlock) { $kept.Add($ln) }
            }
            if ($inBlock) { $malformed = $true }
            if ($malformed) {
                Write-Host "  [WARN] Unpaired caliper markers in $codexAgentsPath; skipped update to preserve user content." -ForegroundColor DarkYellow
            } else {
                while ($kept.Count -gt 0 -and [string]::IsNullOrWhiteSpace($kept[$kept.Count - 1])) {
                    $kept.RemoveAt($kept.Count - 1)
                }
                $updatedAgents = if ($kept.Count -eq 0) { $triggerBlock + "`n" } else { ($kept -join "`n") + "`n`n" + $triggerBlock + "`n" }
                [System.IO.File]::WriteAllText($codexAgentsPath, $updatedAgents, [System.Text.UTF8Encoding]::new($false))
                Write-Host "  [OK] Codex auto-trigger -> $codexAgentsPath" -ForegroundColor Green
            }
        }
    }

    # Optional Herdr App UI (caliper layout + caliper-deck / caliper-status / caliper-links mods)
    $herdrUiSrc = Join-Path $kitRoot 'herdr-ui'
    $wantHerdrUI = [bool]$InstallHerdrUI
    if (-not $wantHerdrUI -and $savedCfg -and $savedCfg['INSTALL_HERDR_UI'] -eq '1') {
        $wantHerdrUI = $true
    }
    if ((Test-Path $herdrUiSrc) -and (Test-Path $herdrAppHome)) {
        if (-not $skipPrompts -and -not $wantHerdrUI) {
            $ansUi = Read-Host "  Install Caliper Herdr UI (caliper layout + caliper-deck / status / links mods)? [Y/n]"
            $wantHerdrUI = [string]::IsNullOrWhiteSpace($ansUi) -or ($ansUi.Trim() -match '^[Yy]')
        }
        if ($wantHerdrUI) {
            $layoutsDst = Join-Path $herdrAppHome 'layouts'
            New-Item -ItemType Directory -Force -Path $layoutsDst | Out-Null
            Copy-Item -Path (Join-Path $herdrUiSrc 'layouts\caliper.json') -Destination (Join-Path $layoutsDst 'caliper.json') -Force
            foreach ($modName in $managedHerdrMods) {
                $mSrc = Join-Path $herdrUiSrc ("mods\$modName")
                $mDst = Join-Path $herdrAppHome ("mods\$modName")
                if (Test-Path $mSrc) {
                    if (Test-Path $mDst) { Remove-Item -Recurse -Force $mDst }
                    New-Item -ItemType Directory -Force -Path $mDst | Out-Null
                    Copy-Item -Path (Join-Path $mSrc '*') -Destination $mDst -Recurse -Force
                }
            }
            Write-Host "  [OK] Herdr UI (caliper layout + 3 mods) -> $herdrAppHome" -ForegroundColor Green
            Write-Host "       Switch layout anytime: herdr-app do layout.switch --name caliper" -ForegroundColor DarkGray
        }
    }

    # Save .kit-config so future upgrades run with zero interactive prompts (use -Reconfigure to change)
    $cfgLines = @(
        "PROFILE=$selectedProfile",
        "CODEX_MAIN_MODEL=$CodexMainModel",
        "CODEX_SEARCH_MODEL=$CodexSearchModel",
        "ENABLE_FAST=$(if ($enableFast) { '1' } else { '0' })",
        "SETUP_AGY_TITLE=$(if ($wantTitle) { '1' } else { '0' })",
        "SETUP_AGY_ALLOW_HC=$(if ($wantAllow) { '1' } else { '0' })",
        "SETUP_CODEX_ALLOW_HC=$(if ($wantCodexAllow) { '1' } else { '0' })",
        "SETUP_CODEX_AGENTS=$(if ($wantCodexAgents) { '1' } else { '0' })",
        "INSTALL_HERDR_UI=$(if ($wantHerdrUI) { '1' } else { '0' })",
        ""
    ) -join "`n"
    [System.IO.File]::WriteAllText($configFile, $cfgLines, [System.Text.UTF8Encoding]::new($false))

    if ($hasHc) {
        Write-Host "`n  Verifying 'hc templates'..." -ForegroundColor Cyan
        try {
            & hc templates
        } catch {
            Write-Host "  [WARN] Could not query running Herdr Core now. Open Herdr APP and run 'hc templates' to verify." -ForegroundColor DarkYellow
        }
    }

    if ($isUpgrade) {
        Write-Host "`n  [UPGRADE NOTE] Restart any running 'agy' / 'codex' sessions to load the updated skill & templates." -ForegroundColor Cyan
        Write-Host "  [UPGRADE NOTE] Project AGENTS.md overrides global SKILL.md: check existing repos for outdated skill/model names." -ForegroundColor Cyan
    }

    Write-Host "`n==========================================================" -ForegroundColor Green
    Write-Host "  Installation Complete! Next Step:" -ForegroundColor Green
    Write-Host "  Open any project in Herdr and tell your coordinator:" -ForegroundColor Green
    Write-Host '  "Generate AGENTS.md for this repo using caliper"' -ForegroundColor White
    Write-Host "==========================================================" -ForegroundColor Green
} finally {
    if ($tempDir -and (Test-Path $tempDir)) {
        Remove-Item -Recurse -Force $tempDir -ErrorAction SilentlyContinue
    }
}
