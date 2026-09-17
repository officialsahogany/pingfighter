param(
    [switch]$Sanjeok,
    [switch]$EncounterCombat,
    [switch]$SanjeokSkill,
    [switch]$SanjeokBomb,
    [switch]$SanjeokCards,
    [switch]$SanjeokMap,
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
)

$ErrorActionPreference = "Stop"
if ($Sanjeok -and $EncounterCombat) { throw 'Select one Tower visual QA scenario per run' }
if ($SanjeokSkill -and -not $EncounterCombat) { throw 'SanjeokSkill requires EncounterCombat' }
if ($SanjeokBomb -and -not $EncounterCombat) { throw 'SanjeokBomb requires EncounterCombat' }
if ($SanjeokCards -and -not $EncounterCombat) { throw 'SanjeokCards requires EncounterCombat' }
if ($SanjeokMap -and -not $EncounterCombat) { throw 'SanjeokMap requires EncounterCombat' }

. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
$validationPriorityContext = $null
$qaCaller = [System.Diagnostics.Process]::GetCurrentProcess()
$qaOriginalPriority = $qaCaller.PriorityClass
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame `
        -ProjectPath $ProjectPath `
        -OperationName "Tower scripted-event Vulkan visual QA" `
        -AllowDuringPlay
    # Other isolated checkouts may be running a live game too. Keep this
    # operation BelowNormal even when the same-project guard has no match.
    $qaCaller.PriorityClass = 'BelowNormal'
    if ($qaCaller.PriorityClass -ne 'BelowNormal') {
        throw "Tower visual QA requires BelowNormal priority"
    }
    Write-Host "Tower visual QA priority verified: $($qaCaller.PriorityClass)"

    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $qaPath = "res://tools/tower_scripted_event_visual_qa.gd"
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $runToken = "{0}_{1}" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff")
    $logPath = Join-Path $logDir ("tower_scripted_event_visual_qa_{0}.log" -f $runToken)

    $previousErrorActionPreference = $ErrorActionPreference
    $qaArguments = ""
    if ($EncounterCombat) { $qaArguments = " --verbose -- --encounter-combat" }
    if ($SanjeokSkill) { $qaArguments += " --sanjeok-skill" }
    if ($SanjeokBomb) { $qaArguments += " --sanjeok-bomb" }
    if ($SanjeokCards) { $qaArguments += " --sanjeok-cards" }
    if ($SanjeokMap) { $qaArguments += " --sanjeok-map" }
    if ($Sanjeok) { $qaArguments = " -- --sanjeok" }
    $ErrorActionPreference = "Continue"
    try {
        $startInfo = [Diagnostics.ProcessStartInfo]::new()
        $startInfo.FileName = $godot
        $startInfo.Arguments = ('--path "{0}" --windowed --rendering-method mobile --rendering-driver vulkan --resolution 760x750 --log-file "{1}" -s "{2}"' -f $ProjectPath.Replace('"', '\"'), $logPath.Replace('"', '\"'), $qaPath) + $qaArguments
        $startInfo.UseShellExecute = $false
        $startInfo.CreateNoWindow = $true
        $startInfo.RedirectStandardOutput = $true
        $startInfo.RedirectStandardError = $true
        $startInfo.StandardOutputEncoding = [Text.UTF8Encoding]::new()
        $startInfo.StandardErrorEncoding = [Text.UTF8Encoding]::new()
        $qaProcess = [Diagnostics.Process]::new()
        $qaProcess.StartInfo = $startInfo
        if (-not $qaProcess.Start()) { throw "Could not start Tower visual QA" }
        $stdoutTask = $qaProcess.StandardOutput.ReadToEndAsync()
        $stderrTask = $qaProcess.StandardError.ReadToEndAsync()
        $ownedIds = [Collections.Generic.HashSet[int]]::new()
        $null = $ownedIds.Add($qaProcess.Id)
        $prioritySamples = 0
        while (-not $qaProcess.HasExited) {
            # The console executable spawns the rendering executable. Some
            # Windows environments change its priority after launch, so verify
            # the owned process tree throughout the run, not just its parent.
            foreach ($ownedId in @($ownedIds)) {
                foreach ($child in @(Get-CimInstance Win32_Process -Filter "ParentProcessId=$ownedId")) {
                    if ($child.Name -like 'Godot*') { $null = $ownedIds.Add([int]$child.ProcessId) }
                }
                $ownedProcess = Get-Process -Id $ownedId -ErrorAction SilentlyContinue
                if ($null -ne $ownedProcess -and -not $ownedProcess.HasExited) {
                    $ownedProcess.PriorityClass = 'BelowNormal'
                    if ($ownedProcess.PriorityClass -ne 'BelowNormal') { throw "Godot QA priority verification failed" }
                    $prioritySamples += 1
                }
            }
            $null = $qaProcess.WaitForExit(250)
        }
        $qaProcess.WaitForExit()
        $output = ($stdoutTask.GetAwaiter().GetResult() + $stderrTask.GetAwaiter().GetResult()) -split "\r?\n"
        $exitCode = $qaProcess.ExitCode
        $qaProcess.Dispose()
        Write-Host "Tower visual QA Godot priority verified: BelowNormal samples=$prioritySamples"
    }
    finally {
        $ErrorActionPreference = $previousErrorActionPreference
    }

    $output | ForEach-Object { Write-Host $_ }
    $outputText = ($output | Out-String)
    $seriousErrors = @($output | Where-Object {
        Test-GodotSeriousErrorLine -Line $_.ToString()
    })
    if ($Sanjeok) {
        $sanjeokMarker = "tower_sanjeok_visual: windowed=1 vulkan=1 size=760x750 production_descriptor=1 production_modal=1 production_renderer=1 transaction_currency_fx=1 captures=14"
        if ($exitCode -ne 0 -or $seriousErrors.Count -gt 0 -or -not $outputText.Contains($sanjeokMarker) -or -not $outputText.Contains("tower_sanjeok_visual: ok")) {
            Write-Host "Tower sanjeok visual QA log preserved for triage: $logPath"
            throw "Tower sanjeok visual QA failed: exit=$exitCode serious_errors=$($seriousErrors.Count)"
        }
        Write-Host "Tower sanjeok Vulkan visual QA passed."
        return
    }
    if ($EncounterCombat) {
        if ($SanjeokCards -and (-not $outputText.Contains('sanjeok_skillcard_visual: size=1440x900 cards=2 dedicated_art=1 missing_cache_reverse=1') -or -not $outputText.Contains('sanjeok_skillcard_visual: size=2020x1246 cards=2 dedicated_art=1 missing_cache_reverse=1'))) {
            throw "Sanjeok dedicated skill-card art visual QA missing marker; log: $logPath"
        }
        if ($SanjeokBomb -and -not $outputText.Contains('sanjeok_bomb_visual: windup=1 windup_frames=36 host_held_bomb=1')) {
            throw "Sanjeok bomb visual QA missing wind-up marker (feedback28 B7); log: $logPath"
        }
        if ($SanjeokBomb -and -not $outputText.Contains('sanjeok_bomb_visual: knockback=fire_event input_locked=1 settled_during_stun=1')) {
            throw "Sanjeok bomb visual QA missing knockback marker; log: $logPath"
        }
        if ($SanjeokBomb -and (-not $outputText.Contains('sanjeok_bomb_visual: ok size=1440x900 production_effects=1 parabola=1 fuse=3 radius=133 stun=1.2 hud=2 pixels=1 cleanup=1') -or -not $outputText.Contains('sanjeok_bomb_visual: clip=playfield prewarmed_host=1'))) {
            throw "Sanjeok bomb visual QA missing production marker; log: $logPath"
        }
        $encounterMarker = "tower_event_encounter_visual: windowed=1 vulkan=1 size=760x750 production_transition=1 sanjeok_states=7 scoreboard_name=1 restored_name=1 runtime_cells=64 restored_art=1"
        if ($SanjeokMap -and (-not $outputText.Contains('sanjeok_stockade_map_visual: ok sizes=1440x900,2020x1246 layers=3 missing_layer_reverse=1 restored=1') -or -not $outputText.Contains('sanjeok_stockade_map_visual: border_pixels=1'))) {
            throw "Sanjeok map visual QA missing production marker; log: $logPath"
        }
        if ($SanjeokMap -and -not $outputText.Contains('sanjeok_stockade_map_visual: floor_direct_pixels=1 bitmap_layers=2 retired_floor_unloaded=1')) {
            throw "Sanjeok direct floor QA missing pixel marker; log: $logPath"
        }
        if ($SanjeokMap -and -not $outputText.Contains('sanjeok_stockade_map_visual: plank_palette_pixels=3')) {
            throw "Sanjeok plank pattern QA missing pixel marker; log: $logPath"
        }
        if ($SanjeokMap -and -not $outputText.Contains('sanjeok_stockade_map_visual: frame_contact_edges=4 interior_clear=1 sizes=2')) {
            throw "Sanjeok timber frame QA missing edge-contact marker; log: $logPath"
        }
        if ($SanjeokSkill -and (-not $outputText.Contains('sanjeok_club_strike_visual: ok size=1440x900 production_ball=1 windup=1 vertical=1 boost=1.5 guard_restore=1 hud_only_sanjeok=1') -or -not $outputText.Contains('sanjeok_club_strike_visual: reentry_cooldown=1') -or -not $outputText.Contains('sanjeok_club_strike_visual: charge_seconds=1 pinned_ball=1 pinned_boss=1 release_frame=3 energy_pixels=') -or -not $outputText.Contains('sanjeok_club_strike_visual: baseline=ordinary_return incoming_restore=1'))) {
            throw "Sanjeok skill visual QA missing production marker; log: $logPath"
        }
        if ($exitCode -ne 0 -or $seriousErrors.Count -gt 0 -or -not $outputText.Contains($encounterMarker) -or -not $outputText.Contains("tower_event_encounter_visual: ok")) {
            Write-Host "Tower encounter visual QA log preserved for triage: $logPath"
            throw "Tower encounter visual QA failed: exit=$exitCode serious_errors=$($seriousErrors.Count)"
        }
        Write-Host "Tower event-encounter Vulkan visual QA passed."
        return
    }
    $routeMarker = "tower_scripted_event_visual_qa: windowed=1 vulkan=1 size=760x750 production_modal_state=1 production_renderer=1 procedural_fallback=1 captures=12"
    $rectMarker = "tower_scripted_event_visual_qa: rects=portrait(42,118,220,354) nameplate(52,430,200,42) question(286,432,420,72) card(334,126,324,286) actions_y=526"
    $captureMarker = "tower_scripted_event_visual_qa: captures=taiji_elder_intro.png,taiji_elder_final_offer.png,dialogue_line_speaker.png,dialogue_line_monologue.png,dialogue_line_pose_switch.png,currency_spend.png,currency_gain.png"
    if (
        $exitCode -ne 0 `
        -or $seriousErrors.Count -gt 0 `
        -or -not $outputText.Contains($routeMarker) `
        -or -not $outputText.Contains($rectMarker) `
        -or -not $outputText.Contains($captureMarker) `
        -or -not $outputText.Contains("tower_scripted_event_visual_qa: intro portrait_non_dark=") `
        -or -not $outputText.Contains("tower_scripted_event_visual_qa: final portrait_non_dark=") `
        -or -not $outputText.Contains("tower_scripted_event_visual_qa: speaker_text_color_pixels=") `
        -or -not $outputText.Contains("tower_scripted_event_visual_qa: monologue_text_color_pixels=") `
        -or -not $outputText.Contains("tower_scripted_event_visual_qa: pose_changed_pixels=") `
        -or -not $outputText.Contains("tower_scripted_event_visual_qa: currency_spend_changed_pixels=") `
        -or -not $outputText.Contains("tower_scripted_event_visual_qa: currency_gain_changed_pixels=") `
        -or -not $outputText.Contains("tower_shadow_visual: named shadow_pixels=") `
        -or -not $outputText.Contains("tower_shadow_visual: unnamed_restored shadow_pixels=") `
        -or -not $outputText.Contains("tower_shadow_visual: nameplate_combinations=4 ") `
        -or -not $outputText.Contains("tower_shadow_visual: directive_removed=1 original_portrait_diff=0") `
        -or -not $outputText.Contains("tower_shadow_visual: captures=shadow_portrait_named.png,shadow_portrait_revealed.png,shadow_portrait_unnamed.png,normal_portrait_unnamed.png,shadow_directive_removed.png") `
        -or -not $outputText.Contains("tower_scripted_event_visual_qa: ok")
    ) {
        Write-Host "Tower scripted-event visual QA log preserved for triage: $logPath"
        if ($exitCode -ne 0) {
            throw "$qaPath failed with exit code $exitCode"
        }
        if ($seriousErrors.Count -gt 0) {
            throw "$qaPath emitted a Godot error despite exit code 0"
        }
        throw "$qaPath did not emit its terminal markers"
    }
    Remove-Item -LiteralPath $logPath -Force
    if (-not (Get-ChildItem -LiteralPath $logDir -Force)) {
        Remove-Item -LiteralPath $logDir -Force
    }
    Write-Host "Tower scripted-event Vulkan visual QA passed."
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
    $qaCaller.PriorityClass = $qaOriginalPriority
}
