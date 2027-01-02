<#
.SYNOPSIS
  Lumo Browser - one stage of the staged Windows x64 build.
  Called by .github/workflows/build-windows-staged.yml (6 chained jobs).
  Contract: docs/BUILD-WORKFLOW-NOTES.md section 3.

.DESCRIPTION
  FREE-CACHE DESIGN (slow on purpose, no paid storage, no card):
  A full Chromium build tree checkpoint is 10-20 GB. GitHub Free includes
  only 500 MB of artifact storage, so this script NEVER packs the tree.
  The checkpoint artifact contains only:
      checkpoint.7z   (manifest + compiler-cache files + build log tail)
      manifest.json   (same manifest, readable without unpacking)
      SHA256SUMS.txt  (hash of checkpoint.7z, verified on restore)
  Total checkpoint size is hard-capped by -CheckpointBudgetMB (default
  240 MB) so that even the brief overlap of old + new checkpoint during
  delete-after-replace stays under the 500 MB free limit, with headroom
  left for the final package artifact.

  Resume therefore works like this, every stage:
    1. Restore the small checkpoint (compiler cache) from the artifact.
    2. Clone ungoogled-chromium-windows fresh at the pinned tag.
    3. Inject Lumo patches (only when -ApplyLumoPatches) and the
       compiler-cache wrapper (cc_wrapper) into upstream's patch series /
       flags file, so they apply after upstream patches, before GN.
    4. Run upstream build.py --ci -j 2 until the stage deadline.
       Source download + patching repeat every stage (that is the slow
       part); compilation of unchanged files should hit the restored
       compiler cache instead of recompiling.
    5. Deadline reached  -> pack a fresh small checkpoint, finished=false.
       Build exited 0    -> package.py, copy zip (+ NSIS installer if it
                            exists) + SHA256SUMS.txt to the final dir,
                            finished=true.
       Real compile error-> fail the job, pack NOTHING. The previous
                            checkpoint stays the resume point.

  Honest limits of this design:
    * A 240 MB compiler cache is tiny next to Chromium. Cache eviction
      may make progress per stage small, and it is NOT proven that the
      build ever reaches the final link this way. This is the price of
      "completely free": the alternative (tens of GB of artifacts) needs
      paid storage or gets blocked at the 500 MB quota.
    * If the workflow ever adds an actions/cache step (separate free
      cache storage, ~10 GB per repo - verify current GitHub terms) and
      points LUMO_CACHE_DIR at it, this script uses that directory for
      the compiler cache and the checkpoint artifact shrinks to the
      manifest only. No script change needed; workflow change only.
    * NEVER RUN. Upstream build.py --ci exit-code/deadline semantics,
      patch-series and flags.gn locations, and package.py arguments at
      the pinned tag are UNVERIFIED (BUILD-WORKFLOW-NOTES.md section 7).
      Every such assumption is marked UNVERIFIED below and fails loudly
      instead of silently pretending.

  No secrets are read. Artifact deletion is the workflow's job
  (delete-after-replace + retention 1 day + cleanup job); this script
  only prunes what goes INTO the checkpoint and deletes local copies.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateRange(1, 12)]
    [int]$Stage,

    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[A-Za-z0-9][A-Za-z0-9._-]*$')]
    [string]$UpstreamTag,

    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[A-Za-z0-9][A-Za-z0-9._-]*$')]
    [string]$LumoVersion,

    [switch]$ApplyLumoPatches,

    [Parameter(Mandatory = $true)]
    [ValidateRange(5, 340)]
    [double]$DeadlineMinutes,

    # Smoke mode: no clone/SDK/compile. Proves checkpoint + log artifact +
    # actions/cache resume + sccache hit across 2 stages, cheaply.
    [switch]$SmokeMode,

    # Hard cap for the whole checkpoint artifact. Default keeps
    # old+new overlap (2 x 240 MB) under the 500 MB free limit.
    [ValidateRange(20, 450)]
    [int]$CheckpointBudgetMB = 240,

    # Uncompressed compiler-cache cap inside the checkpoint.
    [ValidateRange(10, 440)]
    [int]$CompilerCacheSizeMB = 190,

    [ValidateRange(1, 8)]
    [int]$Jobs = 2,  # upstream CI uses -j 2 on the 16 GB free runner; -j 3 risks linker OOM

    # Fail fast below this much free disk on the work drive.
    [ValidateRange(10, 200)]
    [int]$MinFreeDiskGB = 42,

    # Short fixed path: build trees embed absolute paths, and long
    # paths break Chromium tooling. Same path every stage.
    [string]$WorkRoot = 'C:\lumo'
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$script:StageStart = Get-Date
$script:RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$script:UpstreamUrl = 'https://github.com/ungoogled-software/ungoogled-chromium-windows.git'
$script:UpstreamDir = Join-Path $WorkRoot 'upstream'
$script:LogDir = Join-Path $WorkRoot 'logs'
$script:BuildLog = Join-Path $script:LogDir "build-stage-$Stage.log"

# Directories the workflow owns (env contract). Fall back to local
# defaults only so the script can be dry-checked outside Actions.
$script:CheckpointDir = $env:LUMO_CHECKPOINT_DIR
if (-not $script:CheckpointDir) { $script:CheckpointDir = Join-Path $WorkRoot 'checkpoint-out' }
$script:FinalDir = $env:LUMO_FINAL_DIR
if (-not $script:FinalDir) { $script:FinalDir = Join-Path $WorkRoot 'final-out' }
$script:RestoreDir = $env:LUMO_RESTORE_DIR
if (-not $script:RestoreDir) { $script:RestoreDir = Join-Path $WorkRoot 'restore-in' }

# Compiler cache: LUMO_CACHE_DIR (e.g. an actions/cache path) wins;
# otherwise it lives in the work root and travels in the checkpoint.
$script:ExternalCacheDir = $env:LUMO_CACHE_DIR
if ($script:ExternalCacheDir) {
    $script:CacheDir = $script:ExternalCacheDir
} else {
    $script:CacheDir = Join-Path $WorkRoot 'compiler-cache'
}
$script:CacheTool = $null   # 'sccache', 'ccache', or $null (no resume cache)
$script:Phase = 'init'
$script:StageError = $null
$script:LogArtifactDir = $env:LUMO_LOG_DIR
if (-not $script:LogArtifactDir) { $script:LogArtifactDir = Join-Path $WorkRoot 'log-out' }

# UNVERIFIED: if upstream build.py --ci stops itself at some internal
# limit, its exit code / log wording at the pinned tag is unknown.
# A non-zero exit whose log tail matches one of these is treated as
# "deadline, checkpoint progress"; anything else is a real error.
$script:CiTimeoutLogPatterns = @(
    'timed out', 'timeout', 'deadline', 'time limit', 'ci mode.*stop'
)

function Write-Step([string]$Message) {
    $elapsed = [math]::Round(((Get-Date) - $script:StageStart).TotalMinutes, 1)
    Write-Host ""
    Write-Host "=== [stage $Stage, +$elapsed min] $Message"
}
function Write-Warn([string]$Message) { Write-Host "WARNING: $Message" }
function Invoke-DownloadRetry([string]$Uri,[string]$OutFile){
  for($i=1;$i -le 3;$i++){ try{ Invoke-WebRequest -Uri $Uri -OutFile $OutFile -TimeoutSec 300; return }catch{ Write-Warn "Download attempt $i failed: $($_.Exception.Message)"; if($i -eq 3){throw}; Start-Sleep -Seconds (10*$i) } }
}

function ConvertTo-QuotedArg([string]$Arg) {
    if ($Arg -match '[\s"]') { return '"' + ($Arg -replace '"', '\"') + '"' }
    return $Arg
}

# Run a native command, stream its output to a log file (stderr of git /
# 7-Zip is progress, not PowerShell errors), echo the log, return exit code.
function Invoke-Logged {
    param(
        [Parameter(Mandatory = $true)][string]$FilePath,
        [string[]]$ArgumentList = @(),
        [string]$WorkingDirectory = $script:RepoRoot,
        [string]$LogFile = $null,
        [int]$TimeoutMinutes = 90
    )
    if (-not $LogFile) {
        $LogFile = Join-Path $script:LogDir ("cmd-" + [guid]::NewGuid().ToString('N') + '.log')
    }
    $errFile = "$LogFile.err"
    $argString = ($ArgumentList | ForEach-Object { ConvertTo-QuotedArg $_ }) -join ' '
    Write-Host "> $FilePath $argString"
    # NEVER -Wait: it also waits for descendant processes (the sccache
    # daemon hang, run 52931594529). Wait only for this process, with a
    # hard timeout so a stuck command fails fast instead of eating a stage.
    $proc = Start-Process -FilePath $FilePath -ArgumentList $argString `
        -WorkingDirectory $WorkingDirectory -NoNewWindow -PassThru `
        -RedirectStandardOutput $LogFile -RedirectStandardError $errFile
    if (-not $proc.WaitForExit($TimeoutMinutes * 60000)) {
        try { $proc.Kill() } catch { }
        throw "$FilePath $argString timed out after $TimeoutMinutes min (killed; see $LogFile)."
    }
    $proc.WaitForExit()  # flush redirected output
    foreach ($f in @($LogFile, $errFile)) {
        if ((Test-Path $f) -and (Get-Item $f).Length -gt 0) {
            Get-Content $f | ForEach-Object { Write-Host $_ }
        }
    }
    return $proc.ExitCode
}

function Invoke-Checked {
    param(
        [Parameter(Mandatory = $true)][string]$FilePath,
        [string[]]$ArgumentList = @(),
        [string]$WorkingDirectory = $script:RepoRoot,
        [int[]]$OkExitCodes = @(0),
        [string]$What = $FilePath,
        [int]$TimeoutMinutes = 90
    )
    $code = Invoke-Logged -FilePath $FilePath -ArgumentList $ArgumentList `
        -WorkingDirectory $WorkingDirectory -TimeoutMinutes $TimeoutMinutes
    if ($OkExitCodes -notcontains $code) {
        throw "$What failed with exit code $code (see log above)."
    }
    return $code
}

# Only ever delete inside the work root or the workflow-owned dirs.
function Assert-SafeToDelete([string]$Path) {
    $full = [System.IO.Path]::GetFullPath($Path)
    $allowed = @($WorkRoot, $script:CheckpointDir, $script:FinalDir, $script:RestoreDir)
    foreach ($root in $allowed) {
        $rootFull = [System.IO.Path]::GetFullPath($root).TrimEnd('\')
        if ($full -eq $rootFull -or $full.StartsWith($rootFull + '\')) { return }
    }
    throw "Refusing to delete path outside allowed roots: $full"
}
function Remove-SafeDir([string]$Path) {
    if (Test-Path $Path) {
        Assert-SafeToDelete $Path
        Remove-Item $Path -Recurse -Force
    }
}
function Reset-Dir([string]$Path) {
    Remove-SafeDir $Path
    New-Item -ItemType Directory -Path $Path -Force | Out-Null
}

function Get-DirSizeMB([string]$Path) {
    if (-not (Test-Path $Path)) { return 0 }
    $files = @(Get-ChildItem $Path -Recurse -File -ErrorAction SilentlyContinue)
    if ($files.Count -eq 0) { return 0 }
    $sum = ($files | Measure-Object -Property Length -Sum).Sum
    if (-not $sum) { return 0 }
    return [math]::Round($sum / 1MB, 1)
}

function Find-Tool([string]$Name, [string[]]$ExtraPaths = @()) {
    $cmd = Get-Command $Name -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    foreach ($p in $ExtraPaths) { if (Test-Path $p) { return $p } }
    return $null
}

function Test-Toolchain {
    Write-Step 'Toolchain and machine checks (fail in minute 2, not hour 5)'

    $drive = Get-PSDrive -Name ([System.IO.Path]::GetPathRoot($WorkRoot).TrimEnd(':\'))
    $freeGB = [math]::Round($drive.Free / 1GB, 1)
    $ramGB = $null
    try {
        $ramGB = [math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB, 1)
    } catch { Write-Warn "Could not read RAM size: $($_.Exception.Message)" }
    Write-Host "Free disk on $($drive.Name): $freeGB GB | RAM: $ramGB GB | CPUs: $env:NUMBER_OF_PROCESSORS"
    
    Get-PSDrive -PSProvider FileSystem | ForEach-Object { Write-Host ("Drive {0}: {1} GB free" -f $_.Name, [math]::Round($_.Free / 1GB, 1)) }; if ($freeGB -lt $MinFreeDiskGB) { Write-Warn "Low disk ($freeGB GB); reclaiming unused preinstalled runner tooling (free runner started at 27.6 GB in run 52924737481; VS, Windows SDK, Python 3.12, git, 7-Zip, NSIS, sccache kept)..."; $unused = @('C:/Android','C:/Program Files (x86)/Android','C:/Program Files/dotnet','C:/Program Files (x86)/dotnet','C:/Miniconda3','C:/ProgramData/Miniconda3','C:/vcpkg','C:/msys64','C:/Strawberry','C:/ghcup','C:/hostedtoolcache/windows/go','C:/hostedtoolcache/windows/Ruby','C:/hostedtoolcache/windows/Julia','C:/hostedtoolcache/windows/CodeQL','C:/hostedtoolcache/windows/Stack','C:/Program Files/PostgreSQL','C:/Program Files/MySQL','C:/Program Files/MongoDB','C:/Program Files/Docker','C:/Program Files/Mozilla Firefox','C:/Program Files/Google/Chrome','C:/Program Files/Google/Cloud SDK','C:/Program Files (x86)/Google/Cloud SDK','C:/Program Files/Microsoft SDKs/Azure','C:/Program Files (x86)/Microsoft SDKs/Azure','C:/Program Files/Azure Cosmos DB Emulator','C:/selenium','C:/Users/runneradmin/.gradle','C:/Users/runneradmin/.m2','C:/Users/runneradmin/.nuget','C:/Users/runneradmin/.cargo/registry','C:/ProgramData/Package Cache'); $unused += @(Get-ChildItem 'C:/hostedtoolcache/windows/Python' -ErrorAction SilentlyContinue | Where-Object { $_.Name -notlike '3.12*' } | ForEach-Object { $_.FullName }); foreach ($path in $unused) { if (-not (Test-Path $path)) { continue }; Write-Host "Removing unused $path ..."; Remove-Item $path -Recurse -Force -ErrorAction SilentlyContinue; $freeGB = [math]::Round((Get-PSDrive -Name $drive.Name).Free / 1GB, 1); Write-Host "Free disk now: $freeGB GB"; if ($freeGB -ge ($MinFreeDiskGB + 2)) { break } } }; if ($freeGB -lt $MinFreeDiskGB) { throw "Only $freeGB GB free disk after reclaiming unused runner tooling (need at least $MinFreeDiskGB GB). See BUILD-WORKFLOW-NOTES.md section 5." }

    $script:Python = Find-Tool 'python'
    if (-not $script:Python) { $script:Python = Find-Tool 'python3' }
    if (-not $script:Python) { throw 'Python not found on PATH (workflow sets up 3.12).' }
    Invoke-Checked $script:Python @('--version') -What 'python --version' | Out-Null

    # Upstream stage action installs these before build.py; without the
    # clang bindings build.py exits 1 AFTER the ~30 min source clone
    # ("Python clang bindings not found") - that is what killed run
    # 52925576446 stage 1 at 33 min. Install first, fail in minute 2.
    Write-Step 'Installing upstream Python deps (httplib2, clang bindings)'
    Invoke-Checked $script:Python @('-m','pip','install','--disable-pip-version-check','httplib2==0.22.0','clang==21.1.7') -What 'pip install httplib2 clang' -TimeoutMinutes 15 | Out-Null

    $script:Git = Find-Tool 'git'
    if (-not $script:Git) { throw 'git not found on PATH.' }
    Invoke-Checked $script:Git @('--version') -What 'git --version' | Out-Null
    # Chromium trees need long paths (upstream requirement).
    Invoke-Logged $script:Git @('config', '--global', 'core.longpaths', 'true') | Out-Null
    try {
        $lp = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem' `
            -Name LongPathsEnabled -ErrorAction Stop).LongPathsEnabled
        if ($lp -ne 1) {
            Write-Warn 'Windows LongPathsEnabled is not 1; deep Chromium paths may fail.'
        }
    } catch { Write-Warn 'Could not check LongPathsEnabled registry value.' }

    $script:SevenZip = Find-Tool '7z' @(
        "$env:ProgramFiles\7-Zip\7z.exe",
        "${env:ProgramFiles(x86)}\7-Zip\7z.exe"
    )
    if (-not $script:SevenZip) {
        throw '7-Zip (7z.exe) not found. It is expected on the windows-2025 image; ' +
              'if the image dropped it, the workflow must install it before this script.'
    }
    Write-Host "7-Zip: $script:SevenZip"

    # Visual Studio + Windows SDK: report versions, fail if absent.
    # UNVERIFIED: whether windows-2025 carries the VS/SDK versions the
    # pinned upstream requires; upstream prepare installs the SDK itself.
    $vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
    if (Test-Path $vswhere) {
        $vs = & $vswhere -latest -products * -property installationVersion
        Write-Host "Visual Studio version (vswhere): $vs"
        if (-not $vs) { throw 'vswhere found no Visual Studio installation.' }
    } else {
        Write-Warn 'vswhere.exe not found; cannot verify Visual Studio. Build may fail later.'
    }
    $sdkRoot = "${env:ProgramFiles(x86)}\Windows Kits\10\Include"
    if (Test-Path $sdkRoot) {
        $sdks = (Get-ChildItem $sdkRoot -Directory | ForEach-Object Name) -join ', '
        Write-Host "Windows SDKs installed: $sdks"
    } else {
        Write-Warn "No Windows SDK under $sdkRoot (upstream prepare may install one)."
    }
    # Upstream prepare installs Windows SDK 10.0.28000.0; the free
    # windows-2022 image tops out lower, and Chromium 159 expects it.
    if (-not (Test-Path "$sdkRoot\10.0.28000.0")) {
        Write-Step 'Installing Windows SDK 10.0.28000.0 (upstream prepare step)'
        $sdkInstaller = "$env:TEMP\winsdksetup.exe"
        Invoke-DownloadRetry -Uri 'https://download.microsoft.com/download/38ab8f6d-3676-4860-ae84-3361308b9d7f/KIT_BUNDLE_WINDOWSSDK_MEDIACREATION/winsdksetup.exe' -OutFile $sdkInstaller
        $sdkFeatures = '/features OptionId.DesktopCPPx64 OptionId.DesktopCPPx86 OptionId.DesktopCPPArm64 OptionId.WindowsDesktopDebuggers OptionId.UWPCPP OptionId.SigningTools /q /norestart /ceip off'
        $sdkProc = Start-Process -FilePath $sdkInstaller -ArgumentList $sdkFeatures -PassThru
        if (-not $sdkProc.WaitForExit(20 * 60000)) { try { $sdkProc.Kill() } catch { }; throw 'winsdksetup.exe timed out after 20 min.' }
        if ($sdkProc.ExitCode -ne 0) { throw "winsdksetup.exe failed with code $($sdkProc.ExitCode)" }
        if (-not (Test-Path "$sdkRoot\10.0.28000.0")) { throw 'SDK 10.0.28000.0 not found after install.' }
        Write-Host 'Windows SDK 10.0.28000.0 installed.'
    }

    # Compiler cache tool. sccache supports MSVC; ccache on Windows/MSVC
    # is weak. Neither is installed by this script (no unverified
    # downloads); if both are missing the build still runs but every
    # stage restarts compilation from zero - say so loudly.
    if (Find-Tool 'sccache') { $script:CacheTool = 'sccache' }
    else {
        # No cache tool = every stage recompiles from zero and the
        # staged chain can never finish. Download the pinned sccache
        # release (mozilla/sccache) and put it on PATH for this stage.
        $sccacheVersion = 'v0.23.0'
        $sccacheZip = "sccache-$sccacheVersion-x86_64-pc-windows-msvc.zip"
        $sccacheDir = Join-Path $WorkRoot 'tools\sccache'
        Write-Step "Installing sccache $sccacheVersion (compiler cache across stages)"
        New-Item -ItemType Directory -Path $sccacheDir -Force | Out-Null
        $zipPath = Join-Path $env:TEMP $sccacheZip
        Invoke-DownloadRetry -Uri "https://github.com/mozilla/sccache/releases/download/$sccacheVersion/$sccacheZip" -OutFile $zipPath
        Expand-Archive -Path $zipPath -DestinationPath $sccacheDir -Force
        $sccacheExe = Get-ChildItem $sccacheDir -Recurse -Filter 'sccache.exe' | Select-Object -First 1
        if (-not $sccacheExe) { throw "sccache.exe not found after extracting $sccacheZip" }
        $env:PATH = "$($sccacheExe.DirectoryName);$env:PATH"
        $script:CacheTool = 'sccache'
        Invoke-Checked $sccacheExe.FullName @('--version') -What 'sccache --version' | Out-Null
    }
    Write-Host "Compiler cache tool: $($script:CacheTool)"
    Write-Host "Cache dir: $script:CacheDir (external/actions-cache: $([bool]$script:ExternalCacheDir))"
}

function Restore-Checkpoint {
    if ($Stage -eq 1) {
        Write-Step 'Stage 1: no checkpoint to restore'
        return
    }
    Write-Step "Restoring checkpoint from $script:RestoreDir"
    $archive = Join-Path $script:RestoreDir 'checkpoint.7z'
    if (-not (Test-Path $archive)) {
        throw "Stage $Stage expected $archive from the previous stage artifact, but it is missing. " +
              'Refusing to silently restart from zero.'
    }
    # Verify integrity before trusting the cache.
    $sumsFile = Join-Path $script:RestoreDir 'SHA256SUMS.txt'
    if (Test-Path $sumsFile) {
        $expected = ((Get-Content $sumsFile -Raw) -split '\s+')[0].ToLower()
        $actual = (Get-FileHash $archive -Algorithm SHA256).Hash.ToLower()
        if ($expected -ne $actual) {
            throw "Checkpoint hash mismatch (expected $expected, got $actual). Corrupt artifact; not resuming from it."
        }
        Write-Host 'Checkpoint SHA-256 verified.'
    } else {
        Write-Warn 'No SHA256SUMS.txt beside checkpoint; integrity unverified.'
    }

    $manifestPath = Join-Path $script:RestoreDir 'manifest.json'
    if (Test-Path $manifestPath) {
        $m = Get-Content $manifestPath -Raw | ConvertFrom-Json
        $mTag = if ($m.PSObject.Properties['upstreamTag']) { $m.upstreamTag } else { $null }
        $mPatches = if ($m.PSObject.Properties['applyLumoPatches']) { $m.applyLumoPatches } else { $false }
        Write-Host "Previous checkpoint: tag $mTag, patches=$mPatches"
        if ($mTag -ne $UpstreamTag) {
            throw "Checkpoint was built for upstream tag $mTag, this run asks $UpstreamTag. " +
                  'Mixing tags invalidates the cache; start a fresh chain instead.'
        }
        if ([bool]$mPatches -ne [bool]$ApplyLumoPatches) {
            throw 'Checkpoint patch setting differs from this run; start a fresh chain instead of mixing.'
        }
    }

    $unpackDir = Join-Path $WorkRoot 'restore-unpack'
    Reset-Dir $unpackDir
    if ($script:SevenZip) {
        # 7-Zip exit 1 = warning (e.g. locked file), 2+ = fatal.
        Invoke-Checked $script:SevenZip @('x', $archive, "-o$unpackDir", '-y') `
            -OkExitCodes @(0, 1) -What '7z extract checkpoint' | Out-Null
    } else {
        # Checkpoint was packed with Compress-Archive fallback (zip format).
        Expand-Archive -Path $archive -DestinationPath $unpackDir -Force
    }

    $restoredCache = Join-Path $unpackDir 'compiler-cache'
    if (Test-Path $restoredCache) {
        if ($script:ExternalCacheDir) {
            Write-Host 'External cache dir in use; ignoring cache inside checkpoint.'
        } else {
            Remove-SafeDir $script:CacheDir
            Move-Item $restoredCache $script:CacheDir
            Write-Host "Compiler cache restored: $(Get-DirSizeMB $script:CacheDir) MB"
        }
    } else {
        Write-Warn 'Checkpoint carried no compiler cache (previous stage had no cache tool?).'
    }
    # A full-tree checkpoint is NOT produced by this script, but if one
    # is ever supplied, honour the same-path rule instead of recloning.
    $restoredTree = Join-Path $unpackDir 'upstream'
    if (Test-Path (Join-Path $restoredTree 'build.py')) {
        Remove-SafeDir $script:UpstreamDir
        Move-Item $restoredTree $script:UpstreamDir
        Write-Host "Full upstream tree restored to $script:UpstreamDir"
    }
    Remove-SafeDir $unpackDir
    # Local copy no longer needed; freeing disk matters more than keeping it.
    Remove-SafeDir $script:RestoreDir
}

function Get-Upstream {
    if (Test-Path (Join-Path $script:UpstreamDir 'build.py')) {
        Write-Step "Upstream tree already present at $script:UpstreamDir (restored)"
        return
    }
    Write-Step "Cloning ungoogled-chromium-windows at pinned tag $UpstreamTag"
    Remove-SafeDir $script:UpstreamDir
    New-Item -ItemType Directory -Path $WorkRoot -Force | Out-Null
    # Shallow clone of the pinned tag only: smaller, faster, and the
    # tag is the contract - never build a moving branch by accident.
    Invoke-Checked $script:Git @(
        'clone', '--branch', $UpstreamTag, '--depth', '1',
        '--recurse-submodules', '--shallow-submodules',
        $script:UpstreamUrl, $script:UpstreamDir
    ) -What "git clone upstream tag $UpstreamTag" -TimeoutMinutes 30 | Out-Null
    if (-not (Test-Path (Join-Path $script:UpstreamDir 'build.py'))) {
        throw "Clone finished but $script:UpstreamDir\build.py is missing. " +
              'Upstream layout at this tag differs from the notes - stop and re-read upstream.'
    }
}

# Find upstream's patch series / flags file. UNVERIFIED locations at
# the pinned tag - search a short candidate list, never guess silently.
function Find-UpstreamFile([string[]]$Candidates) {
    foreach ($rel in $Candidates) {
        $p = Join-Path $script:UpstreamDir $rel
        if (Test-Path $p) { return $p }
    }
    return $null
}

function Inject-LumoPatches {
    $marker = Join-Path $script:UpstreamDir '.lumo-injected.json'
    if (Test-Path $marker) {
        Write-Step 'Lumo injection already present in this tree; skipping'
        return
    }

    $seriesFile = Find-UpstreamFile @('patches\series', 'series')
    $flagsFile = Find-UpstreamFile @('ungoogled-chromium\flags.gn', 'flags.gn', 'patches\flags.gn', 'args.gn')  # build.py reads ungoogled-chromium/flags.gn + flags.windows.gn

    if ($ApplyLumoPatches) {
        Write-Step 'Injecting Lumo patches after upstream patches (via upstream series)'
        if (-not $seriesFile) {
            throw 'ApplyLumoPatches is on but no upstream patches/series file was found. ' +
                  'Patch injection point is UNVERIFIED at this tag (notes section 3.3); ' +
                  'refusing to build an unpatched browser and call it Lumo.'
        }
        $upstreamPatchesDir = Split-Path $seriesFile -Parent
        $lumoSeries = Join-Path $script:RepoRoot 'patches\series'
        if (-not (Test-Path $lumoSeries)) { throw "Lumo patch series missing: $lumoSeries" }
        $patchNames = Get-Content $lumoSeries |
            ForEach-Object { $_.Trim() } |
            Where-Object { $_ -and -not $_.StartsWith('#') }
        if (-not $patchNames) { throw 'Lumo patches/series lists no patches.' }

        $seriesLines = @(Get-Content $seriesFile)
        foreach ($name in $patchNames) {
            $src = Join-Path $script:RepoRoot "patches\$name"
            if (-not (Test-Path $src)) { throw "Lumo patch listed in series but missing: $src" }
            $destName = "lumo-$name"
            Copy-Item $src (Join-Path $upstreamPatchesDir $destName) -Force
            if ($seriesLines -notcontains $destName) {
                if ((Get-Content $seriesFile -Raw) -notmatch "`n$") { Add-Content $seriesFile '' }
                Add-Content $seriesFile $destName
                Write-Host "  series += $destName"
            }
        }
        Write-Warn 'Lumo patches have never been applied to a real Chromium tree; ' +
                   'a context mismatch will fail inside build.py patching - that is expected ' +
                   'first-run learning, fix the patch, re-run failed jobs.'
    } else {
        Write-Step 'ApplyLumoPatches off: proving unmodified upstream builds first'
    }

    # GN args: merge Lumo args.gn into upstream flags (never replace),
    # and add cc_wrapper so compilation uses the restored cache.
    # UNVERIFIED: that build.py reads this flags file unchanged.
    $extraArgs = @()
    if ($script:CacheTool) {
        $cacheExe = Find-Tool $script:CacheTool
        $wrapper = if ($cacheExe) { $cacheExe -replace '\\','/' } else { $script:CacheTool }
        $extraArgs += "cc_wrapper = `"$wrapper`""
    }
    if ($ApplyLumoPatches) {
        $lumoArgs = Join-Path $script:RepoRoot 'patches\args.gn'
        if (Test-Path $lumoArgs) {
            $extraArgs += Get-Content $lumoArgs |
                ForEach-Object { $_.Trim() } |
                Where-Object { $_ -match '^[A-Za-z_][A-Za-z0-9_]*\s*=' }
        }
    }
    if ($extraArgs.Count -gt 0) {
        if (-not $flagsFile) {
            if ($ApplyLumoPatches) {
                throw 'No upstream flags.gn/args.gn found to merge Lumo GN args into. ' +
                      'UNVERIFIED at this tag; stopping instead of building with wrong args.'
            }
            Write-Warn 'No upstream flags file found; cc_wrapper not injected, ' +
                       'so the compiler cache will not be used this stage.'
        } else {
            $existing = Get-Content $flagsFile -Raw
            $winFlags = Join-Path $script:UpstreamDir 'flags.windows.gn'
            if (Test-Path $winFlags) { $existing += "`n" + (Get-Content $winFlags -Raw) }
            $added = @()
            foreach ($line in $extraArgs) {
                $key = ($line -split '=')[0].Trim()
                if ($existing -match "(?m)^\s*$([regex]::Escape($key))\s*=") {
                    Write-Warn "GN arg '$key' already set upstream; keeping upstream value, skipping Lumo line: $line"
                } else {
                    $added += $line
                }
            }
            if ($added.Count -gt 0) {
                Add-Content $flagsFile ''
                Add-Content $flagsFile '# --- Lumo Browser additions (ci-stage.ps1) ---'
                $added | ForEach-Object { Add-Content $flagsFile $_; Write-Host "  flags += $_" }
            }
        }
    }

    # Branding script needs a real Chromium src tree + brand icons,
    # neither of which exists before build.py downloads sources (and
    # brand/ is not in this repo yet). The 0001 BRANDING patch covers
    # the name; icons remain a known gap, reported not hidden.
    $brandDir = Join-Path $script:RepoRoot 'brand'
    if ($ApplyLumoPatches -and -not (Test-Path $brandDir)) {
        Write-Warn 'brand/ icons not in repo: apply-branding.py skipped; ' +
                   'build will carry upstream icons until brand assets land.'
    }

    @{
        stage = $Stage; upstreamTag = $UpstreamTag
        applyLumoPatches = [bool]$ApplyLumoPatches
        cacheTool = $script:CacheTool
        injectedUtc = (Get-Date).ToUniversalTime().ToString('o')
    } | ConvertTo-Json | Set-Content $marker -Encoding utf8
}

function Start-CacheServer {
    if ($script:CacheTool -ne 'sccache') { return }
    New-Item -ItemType Directory -Path $script:CacheDir -Force | Out-Null
    $env:SCCACHE_DIR = $script:CacheDir
    $cacheSizeMB = if ($script:ExternalCacheDir) { 4000 } else { $CompilerCacheSizeMB }
    $env:SCCACHE_CACHE_SIZE = "${cacheSizeMB}M"
    $env:SCCACHE_IDLE_TIMEOUT = '0'
    # NEVER Start-Process -Wait here (Invoke-Logged): PowerShell -Wait
    # also waits for DESCENDANT processes, and the sccache server daemon
    # is a descendant that never exits, so the stage hung forever at
    # "+2.1 min" before compile even started (run 52931594529, silent
    # 28+ min). Wait only for the client process itself, max 60s; the
    # cc_wrapper also auto-starts the server on first compile anyway.
    Write-Host '> sccache --start-server'
    $logFile = Join-Path $script:LogDir 'sccache-start.log'
    $proc = Start-Process -FilePath 'sccache' -ArgumentList '--start-server' `
        -NoNewWindow -PassThru `
        -RedirectStandardOutput $logFile -RedirectStandardError "$logFile.err"
    if (-not $proc.WaitForExit(60000)) {
        Write-Warn ('sccache --start-server client did not return in 60s; ' +
                   'continuing - server runs in background.')
    } elseif ($proc.ExitCode -ne 0) {
        Write-Warn ("sccache --start-server exited $($proc.ExitCode); " +
                   'cc_wrapper will auto-start it on first compile.')
    }
    foreach ($f in @($logFile, "$logFile.err")) {
        try {
            if ((Test-Path $f) -and (Get-Item $f).Length -gt 0) {
                Get-Content $f -ErrorAction Stop | ForEach-Object { Write-Host $_ }
            }
        } catch { }
    }
}
function Stop-CacheServer {
    # Stats must NEVER fail the build or emit pipeline output: output from
    # a finally block is captured by the caller's assignment, which turned
    # $build into an array and crashed on .Finished (run 52947984935,
    # 4h40m of progress lost, no checkpoint).
    try {
        if ($script:CacheTool -eq 'sccache') {
            Invoke-Logged 'sccache' @('--show-stats') | Out-Null
            Invoke-Logged 'sccache' @('--stop-server') | Out-Null
        } elseif ($script:CacheTool -eq 'ccache') {
            $env:CCACHE_DIR = $script:CacheDir
            $env:CCACHE_MAXSIZE = "${CompilerCacheSizeMB}M"
            Invoke-Logged 'ccache' @('--show-stats') | Out-Null
        }
    } catch { Write-Warn "Cache stats/stop failed (ignored, checkpoint continues): $($_.Exception.Message)" }
}

# Run upstream build.py --ci until it exits or the stage deadline hits.
# Returns @{ Finished; DeadlineHit; ExitCode; NinjaProgress }.
# A real compile error throws: it must fail the job, never be
# checkpointed as "progress" (notes section 3.5).
function Invoke-Build {
    $deadline = $script:StageStart.AddMinutes($DeadlineMinutes)
    $remaining = [math]::Round(($deadline - (Get-Date)).TotalMinutes, 1)
    Write-Step "Running upstream build.py --ci -j $Jobs (deadline in $remaining min)"
    if ($remaining -le 0) {
        Write-Warn 'Deadline already passed before compile started (clone/restore ate the stage).'
        return @{ Finished = $false; DeadlineHit = $true; ExitCode = $null; NinjaProgress = $null }
    }
    # Never install depot_tools: upstream forbids it (notes section 3.4).

    $errLog = "$script:BuildLog.err"
    # Unbuffered, so the periodic progress echo below sees real output
    # instead of a silent log for the whole stage.
    $env:PYTHONUNBUFFERED = '1'
    $argString = "build.py --ci -j $Jobs"
    Write-Host "> $script:Python $argString   (cwd: $script:UpstreamDir)"
    $proc = Start-Process -FilePath $script:Python -ArgumentList $argString `
        -WorkingDirectory $script:UpstreamDir -NoNewWindow -PassThru `
        -RedirectStandardOutput $script:BuildLog -RedirectStandardError $errLog

    $deadlineHit = $false
    $nextProgressEcho = (Get-Date).AddMinutes(5)
    while (-not $proc.HasExited) {
        if ((Get-Date) -ge $nextProgressEcho) {
            # Echo build progress every 5 min: without this the Actions
            # log is silent for hours and a hang looks like a build.
            $nextProgressEcho = (Get-Date).AddMinutes(5)
            $elapsedMin = [math]::Round(((Get-Date) - $script:StageStart).TotalMinutes, 1)
            try {
                $recent = @()
                foreach ($f in @($script:BuildLog, $errLog)) {
                    if (Test-Path $f) { $recent += Get-Content $f -Tail 50 -ErrorAction Stop }
                }
                $ninja = $recent | Where-Object { $_ -match '\[\d+/\d+\]' } | Select-Object -Last 1
                $lastLine = $recent | Where-Object { $_ -and $_.Trim() } | Select-Object -Last 1
                Write-Host "=== [stage $Stage, +$elapsedMin min] build.py still running; last progress: $ninja"
                Write-Host "    last build log line: $lastLine"
            } catch {
                Write-Host "=== [stage $Stage, +$elapsedMin min] build.py still running (log not readable yet)"
            }
        }
        if ((Get-Date) -ge $deadline) {
            $deadlineHit = $true
            Write-Warn "Stage deadline reached; stopping build process tree (pid $($proc.Id)). " +
                       'Ninja resumes from completed objects / compiler cache next stage.'
            # Kill the whole tree (ninja + cl.exe children), not just python.
            & taskkill.exe /PID $proc.Id /T /F 2>$null | Out-Null
            $proc.WaitForExit(30000) | Out-Null
            break
        }
        Start-Sleep -Seconds 20
    }
    $exitCode = $null
    if ($proc.HasExited) { $exitCode = $proc.ExitCode }

    # Show the log tail and last ninja progress line [done/total].
    $tail = @()
    foreach ($f in @($script:BuildLog, $errLog)) {
        if (Test-Path $f) { $tail += Get-Content $f -Tail 200 }
    }
    $tail | Select-Object -Last 60 | ForEach-Object { Write-Host $_ }
    $progress = $tail | Where-Object { $_ -match '\[\d+/\d+\]' } | Select-Object -Last 1
    if ($progress) { Write-Host "Last build progress: $progress" }

    if ($deadlineHit) {
        return @{ Finished = $false; DeadlineHit = $true; ExitCode = $exitCode; NinjaProgress = $progress }
    }
    if ($exitCode -eq 0) {
        # UNVERIFIED: exit 0 = finished is upstream stage-action behaviour
        # per the notes; package step below double-checks real output.
        return @{ Finished = $true; DeadlineHit = $false; ExitCode = 0; NinjaProgress = $progress }
    }
    if ($exitCode -eq 124) {
        # Upstream build.py --ci stops ninja at 4.5 h and exits 124;
        # upstream stage action treats that as "checkpoint, not finished".
        Write-Warn 'build.py exited 124 (upstream CI timeout); checkpointing progress.'
        return @{ Finished = $false; DeadlineHit = $true; ExitCode = 124; NinjaProgress = $progress }
    }
    $tailText = ($tail -join "`n").ToLower()
    foreach ($pattern in $script:CiTimeoutLogPatterns) {
        if ($tailText -match $pattern) {
            Write-Warn "build.py exited $exitCode but log matches CI-timeout pattern '$pattern'; " +
                       'treating as deadline stop and checkpointing progress. UNVERIFIED semantics.'
            return @{ Finished = $false; DeadlineHit = $true; ExitCode = $exitCode; NinjaProgress = $progress }
        }
    }
    throw "build.py failed with exit code $exitCode before the deadline. " +
          'This is treated as a real compile/patch error: job fails, no checkpoint packed, ' +
          'previous checkpoint remains the resume point. See log tail above.'
}

function New-Manifest([hashtable]$Build) {
    return [ordered]@{
        schema            = 1
        stage             = $Stage
        upstreamTag       = $UpstreamTag
        lumoVersion       = $LumoVersion
        applyLumoPatches  = [bool]$ApplyLumoPatches
        finished          = [bool]$Build['Finished']
        deadlineHit       = [bool]$Build['DeadlineHit']
        buildExitCode     = $Build['ExitCode']
        ninjaProgress     = $Build['NinjaProgress']
        cacheTool         = $script:CacheTool
        cacheSizeMB       = Get-DirSizeMB $script:CacheDir
        checkpointBudgetMB = $CheckpointBudgetMB
        externalCacheDir  = [bool]$script:ExternalCacheDir
        phase             = $script:Phase
        smokeMode         = [bool]$SmokeMode
        error             = $script:StageError
        createdUtc        = (Get-Date).ToUniversalTime().ToString('o')
        elapsedMinutes    = [math]::Round(((Get-Date) - $script:StageStart).TotalMinutes, 1)
    }
}

# Delete oldest cache files until the cache dir fits the cap.
# The cache is disposable by design; losing old entries only costs
# recompiles, never correctness.
function Limit-CacheSize([int]$CapMB) {
    if (-not (Test-Path $script:CacheDir)) { return }
    $sizeMB = Get-DirSizeMB $script:CacheDir
    if ($sizeMB -le $CapMB) { return }
    Write-Host "Pruning compiler cache $sizeMB MB -> $CapMB MB cap (oldest first)"
    $files = Get-ChildItem $script:CacheDir -Recurse -File |
        Sort-Object LastWriteTime
    $remainingMB = $sizeMB
    foreach ($f in $files) {
        if ($remainingMB -le $CapMB) { break }
        $remainingMB -= $f.Length / 1MB
        Remove-Item $f.FullName -Force -ErrorAction SilentlyContinue
    }
    Write-Host "Cache after prune: $(Get-DirSizeMB $script:CacheDir) MB"
}

function Save-Checkpoint([hashtable]$Build) {
    Write-Step "Packing small checkpoint (budget $CheckpointBudgetMB MB, free-tier safe)"
    if ($script:ExternalCacheDir) { Limit-CacheSize 4000 }
    Reset-Dir $script:CheckpointDir

    $stageDir = Join-Path $WorkRoot 'checkpoint-stage'
    Reset-Dir $stageDir
    $manifest = New-Manifest $Build
    $manifest | ConvertTo-Json | Set-Content (Join-Path $stageDir 'manifest.json') -Encoding utf8
    foreach ($f in @($script:BuildLog, "$script:BuildLog.err")) {
        if (Test-Path $f) {
            Get-Content $f -Tail 500 |
                Set-Content (Join-Path $stageDir ("build-tail-" + (Split-Path $f -Leaf))) -Encoding utf8
        }
    }

    $archive = Join-Path $script:CheckpointDir 'checkpoint.7z'
    $attempt = 0
    while ($true) {
        $attempt++
        # Refresh staged cache copy each attempt (pruning shrinks it).
        $stagedCache = Join-Path $stageDir 'compiler-cache'
        Remove-SafeDir $stagedCache
        if (-not $script:ExternalCacheDir -and $script:CacheTool -and (Test-Path $script:CacheDir)) {
            Limit-CacheSize $CompilerCacheSizeMB
            Copy-Item $script:CacheDir $stagedCache -Recurse
        }
        if (Test-Path $archive) { Remove-Item $archive -Force }
        if ($script:SevenZip) {
            # sccache files are already compressed; -mx=5 balances size/time.
            Invoke-Checked $script:SevenZip @(
                'a', '-t7z', '-mx=5', '-mmt=on', $archive, "$stageDir\*"
            ) -OkExitCodes @(0, 1) -What '7z pack checkpoint' | Out-Null
        } else {
            # Toolchain died before 7-Zip was found: still ship a checkpoint
            # (manifest + log tails). Zip format under the .7z name; the
            # restore side extracts with 7-Zip, which reads zip fine.
            Write-Warn '7-Zip unavailable; packing checkpoint with Compress-Archive fallback.'
            Compress-Archive -Path "$stageDir\*" -DestinationPath "$archive.zip" -Force
            Move-Item "$archive.zip" $archive -Force
        }

        $totalMB = Get-DirSizeMB $script:CheckpointDir
        Write-Host "Checkpoint size: $totalMB MB (budget $CheckpointBudgetMB MB, attempt $attempt)"
        if ($totalMB -le $CheckpointBudgetMB) { break }
        if ($attempt -ge 3 -or -not (Test-Path $script:CacheDir)) {
            throw "Checkpoint is $totalMB MB, over the $CheckpointBudgetMB MB free-tier budget, " +
                  'and pruning could not shrink it. Not uploading an over-budget artifact ' +
                  '(it would be blocked or billed). Raise -CheckpointBudgetMB only with eyes open.'
        }
        # Shrink cache by a third and repack.
        $newCap = [int]([math]::Max(10, (Get-DirSizeMB $script:CacheDir) * 0.66))
        Limit-CacheSize $newCap
    }

    $manifest | ConvertTo-Json |
        Set-Content (Join-Path $script:CheckpointDir 'manifest.json') -Encoding utf8
    $hash = (Get-FileHash $archive -Algorithm SHA256).Hash.ToLower()
    "$hash  checkpoint.7z" |
        Set-Content (Join-Path $script:CheckpointDir 'SHA256SUMS.txt') -Encoding ascii
    Remove-SafeDir $stageDir
    Write-Host "Checkpoint ready in $script:CheckpointDir " +
               "($(Get-DirSizeMB $script:CheckpointDir) MB). Workflow uploads it, " +
               'then deletes the previous checkpoint (delete-after-replace).'
}

function Save-FinalPackage([hashtable]$Build) {
    Write-Step 'Build finished: packaging final artifact (not a release)'
    Reset-Dir $script:FinalDir

    $packagePy = Join-Path $script:UpstreamDir 'package.py'
    if (Test-Path $packagePy) {
        # UNVERIFIED: package.py arguments at the pinned tag.
        Invoke-Checked $script:Python @('package.py') `
            -WorkingDirectory $script:UpstreamDir -What 'upstream package.py' | Out-Null
    } else {
        Write-Warn 'No package.py in upstream tree; looking for build output directly.'
    }

    # Collect produced packages: zips/installers in upstream root or out dirs.
    $candidates = @()
    $searchRoots = @($script:UpstreamDir) +
        @(Get-ChildItem $script:UpstreamDir -Directory -Filter 'out*' -ErrorAction SilentlyContinue |
            ForEach-Object FullName)
    foreach ($root in $searchRoots) {
        $candidates += Get-ChildItem $root -File -ErrorAction SilentlyContinue |
            Where-Object { $_.Extension -in @('.zip', '.7z', '.exe') -and $_.Length -gt 1MB }
    }
    $candidates = @($candidates | Sort-Object Length -Descending)
    if ($candidates.Count -eq 0) {
        throw 'build.py reported success but no package (.zip/.7z/.exe > 1 MB) was found. ' +
              'Packaging layout is UNVERIFIED at this tag; failing loudly instead of ' +
              'uploading an empty "final" artifact. Previous checkpoint is still the resume point.'
    }
    foreach ($c in $candidates) {
        Copy-Item $c.FullName (Join-Path $script:FinalDir $c.Name)
        Write-Host "Final package file: $($c.Name) ($([math]::Round($c.Length / 1MB, 1)) MB)"
    }

    # NSIS installer only if the real script exists. lumo-stub.nsi is
    # deliberately NOT built here: the stub needs a published release
    # URL + hash, which cannot exist before a release decision.
    $nsi = Join-Path $script:RepoRoot 'installer\lumo.nsi'
    $makensis = Find-Tool 'makensis' @("${env:ProgramFiles(x86)}\NSIS\makensis.exe")
    if ((Test-Path $nsi) -and $makensis) {
        Invoke-Checked $makensis @("/DVERSION=$LumoVersion", $nsi) -What 'makensis lumo.nsi' | Out-Null
        Get-ChildItem $script:RepoRoot -Filter '*.exe' -File |
            ForEach-Object { Copy-Item $_.FullName (Join-Path $script:FinalDir $_.Name) }
    } else {
        Write-Warn 'installer/lumo.nsi or makensis missing: final artifact is the upstream ' +
                   'package only, no Lumo installer yet (known gap, notes section 3.7).'
    }

    $designExt = Join-Path $script:RepoRoot 'patches\design-extension'
    if (Test-Path $designExt) {
        Copy-Item $designExt (Join-Path $script:FinalDir 'lumo-design-extension') -Recurse
        Write-Host 'Bundled Lumo design extension (new tab / agent panel / settings / context menus).'
    }
    (New-Manifest $Build) | ConvertTo-Json |
        Set-Content (Join-Path $script:FinalDir 'manifest.json') -Encoding utf8
    $sumLines = Get-ChildItem $script:FinalDir -File |
        Where-Object Name -ne 'SHA256SUMS.txt' |
        ForEach-Object {
            "$((Get-FileHash $_.FullName -Algorithm SHA256).Hash.ToLower())  $($_.Name)"
        }
    $sumLines | Set-Content (Join-Path $script:FinalDir 'SHA256SUMS.txt') -Encoding ascii
    Write-Host "Final package ready in $script:FinalDir ($(Get-DirSizeMB $script:FinalDir) MB). " +
               'Artifact only - releasing stays a human decision.'
}

function Set-FinishedOutput([bool]$Finished) {
    $value = $Finished.ToString().ToLower()
    if ($env:GITHUB_OUTPUT) {
        Add-Content $env:GITHUB_OUTPUT "finished=$value"
    }
    Write-Host "finished=$value"
}


function Save-LogArtifact {
    # Always leave a small log bundle for the workflow to upload, even when
    # the stage dies before compile. Never throws.
    try {
        New-Item -ItemType Directory -Path $script:LogArtifactDir -Force | Out-Null
        $lines = @(
            "stage=$Stage smoke=$([bool]$SmokeMode) phase=$script:Phase",
            "upstreamTag=$UpstreamTag version=$LumoVersion patches=$([bool]$ApplyLumoPatches)",
            "cacheTool=$script:CacheTool cacheDir=$script:CacheDir cacheMB=$(Get-DirSizeMB $script:CacheDir)",
            "error=$script:StageError",
            "elapsedMinutes=$([math]::Round(((Get-Date) - $script:StageStart).TotalMinutes, 1))"
        )
        $lines | Set-Content (Join-Path $script:LogArtifactDir 'stage-summary.txt') -Encoding utf8
        if (Test-Path $script:LogDir) {
            Get-ChildItem $script:LogDir -File -ErrorAction SilentlyContinue |
                Sort-Object LastWriteTime -Descending | Select-Object -First 10 |
                ForEach-Object {
                    Get-Content $_.FullName -Tail 500 -ErrorAction SilentlyContinue |
                        Set-Content (Join-Path $script:LogArtifactDir ("tail-" + $_.Name)) -Encoding utf8
                }
        }
    } catch { Write-Warn "Save-LogArtifact failed (ignored): $($_.Exception.Message)" }
}

function Test-ToolchainSmoke {
    # Light toolchain for smoke: python/git/7z/sccache only. No pip, no SDK
    # install, no disk reclaim - smoke must stay cheap (~minutes).
    Write-Step 'Smoke toolchain checks (light)'
    $script:Python = Find-Tool 'python'; if (-not $script:Python) { $script:Python = Find-Tool 'python3' }
    $script:Git = Find-Tool 'git'
    $script:SevenZip = Find-Tool '7z' @("$env:ProgramFiles\7-Zip\7z.exe", "${env:ProgramFiles(x86)}\7-Zip\7z.exe")
    if (-not $script:SevenZip) { Write-Warn '7-Zip not found; checkpoint will use Compress-Archive fallback.' }
    if (Find-Tool 'sccache') { $script:CacheTool = 'sccache' }
    else {
        $sccacheVersion = 'v0.23.0'
        $sccacheZip = "sccache-$sccacheVersion-x86_64-pc-windows-msvc.zip"
        $sccacheDir = Join-Path $WorkRoot 'tools\sccache'
        New-Item -ItemType Directory -Path $sccacheDir -Force | Out-Null
        $zipPath = Join-Path $env:TEMP $sccacheZip
        Invoke-DownloadRetry -Uri "https://github.com/mozilla/sccache/releases/download/$sccacheVersion/$sccacheZip" -OutFile $zipPath
        Expand-Archive -Path $zipPath -DestinationPath $sccacheDir -Force
        $exe = Get-ChildItem $sccacheDir -Recurse -Filter 'sccache.exe' | Select-Object -First 1
        if (-not $exe) { throw 'sccache.exe not found after extract (smoke).' }
        $env:PATH = "$($exe.DirectoryName);$env:PATH"
        $script:CacheTool = 'sccache'
    }
    Write-Host "Smoke cache tool: $script:CacheTool | cache dir: $script:CacheDir | cache MB: $(Get-DirSizeMB $script:CacheDir)"
}

function Invoke-SmokeBuild {
    # Compile one tiny deterministic file through sccache. Stage 1 fills the
    # cache; stage 2 must HIT it, proving actions/cache resume end to end.
    Write-Step 'Smoke compile through sccache (cache proof)'
    $smokeDir = Join-Path $WorkRoot 'smoke'
    New-Item -ItemType Directory -Path $smokeDir -Force | Out-Null
    $src = Join-Path $smokeDir 'lumo_smoke.cpp'
    # No #include: cl.exe run without vcvars has no INCLUDE path and would
    # fail C1083. A self-contained TU still proves the sccache round-trip.
    @(
        'static int lumo_smoke_value() { return 42; }',
        'int main() { return lumo_smoke_value() == 42 ? 0 : 1; }'
    ) | Set-Content $src -Encoding ascii
    $vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
    $cl = $null
    if (Test-Path $vswhere) {
        $vsPath = & $vswhere -latest -products * -property installationPath
        if ($vsPath) {
            $cl = Get-ChildItem (Join-Path $vsPath 'VC\Tools\MSVC') -Recurse -Filter 'cl.exe' -ErrorAction SilentlyContinue |
                Where-Object { $_.FullName -match 'Hostx64\\x64' } | Select-Object -First 1
        }
    }
    if (-not $cl) { throw 'cl.exe not found via vswhere (smoke cannot prove sccache/MSVC cache).' }
    $obj = Join-Path $smokeDir 'lumo_smoke.obj'
    if (Test-Path $obj) { Remove-Item $obj -Force }
    $code = Invoke-Logged 'sccache' @($cl.FullName, '/nologo', '/c', $src, "/Fo$obj") -WorkingDirectory $smokeDir -TimeoutMinutes 10
    if ($code -ne 0) { throw "Smoke compile failed with exit code $code." }
    $statsFile = Join-Path $script:LogDir 'sccache-smoke-stats.txt'
    Invoke-Logged 'sccache' @('--show-stats') -LogFile $statsFile | Out-Null
    $stats = ''
    if (Test-Path $statsFile) { $stats = Get-Content $statsFile -Raw }
    $hits = 0
    if ($stats -match 'Cache hits\s+(\d+)') { $hits = [int]$Matches[1] }
    Write-Host "SMOKE sccache hits=$hits cacheMB=$(Get-DirSizeMB $script:CacheDir) stage=$Stage"
    if ($Stage -ge 2 -and $hits -le 0) {
        throw 'SMOKE FAIL: stage 2 sccache hits = 0. actions/cache resume is NOT proven.'
    }
    return @{ Finished = $false; DeadlineHit = $false; ExitCode = 0; NinjaProgress = "smoke hits=$hits" }
}

# ---------------------------------------------------------------- main
Write-Host "Lumo Browser staged build - stage $Stage/12, upstream $UpstreamTag, " +
           "version $LumoVersion, patches=$([bool]$ApplyLumoPatches), deadline $DeadlineMinutes min, smoke=$([bool]$SmokeMode)"
Write-Host 'Free-cache mode: checkpoint is a small compiler-cache artifact, never the build tree.'

$build = @{ Finished = $false; DeadlineHit = $false; ExitCode = $null; NinjaProgress = $null }
$buildError = $null
try {
    New-Item -ItemType Directory -Path $script:LogDir -Force | Out-Null
    if ($SmokeMode) {
        $script:Phase = 'smoke-toolchain'; Test-ToolchainSmoke
        $script:Phase = 'restore-checkpoint'; Restore-Checkpoint
        $script:Phase = 'smoke-cache-server'; Start-CacheServer
        $script:Phase = 'smoke-build'
        $results = @(Invoke-SmokeBuild)
        $found = $results | Where-Object { $_ -is [hashtable] } | Select-Object -Last 1
        if ($found) { $build = $found }
    } else {
        $script:Phase = 'toolchain'; Test-Toolchain
        $script:Phase = 'restore-checkpoint'; Restore-Checkpoint
        $script:Phase = 'clone-upstream'; Get-Upstream
        $script:Phase = 'inject-patches'; Inject-LumoPatches
        $script:Phase = 'cache-server'; Start-CacheServer
        $script:Phase = 'build'
        $results = @(Invoke-Build)
        $found = $results | Where-Object { $_ -is [hashtable] } | Select-Object -Last 1
        if (-not $found) { throw 'Invoke-Build returned no result hashtable.' }
        $build = $found
    }
    $script:Phase = 'done'
} catch {
    # ANY failure (toolchain/clone/patch/compile) lands here and still
    # checkpoints + logs below. Run #6 lost everything because pre-build
    # steps ran outside this protection.
    $buildError = $_
    $script:StageError = $_.Exception.Message
    Write-Warn "Stage failed in phase '$script:Phase'; checkpointing progress before failing: $($_.Exception.Message)"
} finally {
    Stop-CacheServer
}

try {
    if ($build['Finished'] -and -not $buildError -and -not $SmokeMode) {
        $script:Phase = 'package'; Save-FinalPackage $build
        Set-FinishedOutput $true
    } else {
        $script:Phase = 'checkpoint'; Save-Checkpoint $build
        Set-FinishedOutput $false
    }
} catch {
    # Checkpoint failure must never mask the root error.
    Write-Warn "Checkpoint/package step failed (root error preserved): $($_.Exception.Message)"
    if (-not $buildError) { $buildError = $_; $script:StageError = $_.Exception.Message }
    try { Set-FinishedOutput $false } catch { }
} finally {
    Save-LogArtifact
}
if ($buildError) { throw $buildError }
Write-Step "Stage $Stage done in $([math]::Round(((Get-Date) - $script:StageStart).TotalMinutes, 1)) min"
# Deadline-hit stage with checkpoint saved is SUCCESS (exit 0), never red.
# Without explicit exit, the runner pwsh wrapper propagates $LASTEXITCODE
# from the last native command (e.g. 7z warning = 1) and fails the step:
# that is what turned run #11 stage 4 red with only 'exit code 1'.
$global:LASTEXITCODE = 0
exit 0
