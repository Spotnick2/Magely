<#
    deploy.ps1 - Deploy Magely into the WoW: Forever AddOns folder.

    The repo keeps `## Version: @project-version@` because the CurseForge/BigWigs
    packager substitutes it at release time. The client would display that literal
    string, so the deployed copy gets `## Version: dev` instead. The repo copy is
    never modified.

    Magely embeds two libraries side by side, which a release gets from
    .pkgmeta externals:
      - LibGlass-1.0, the glass material. Deployed by the library's own
        Tools\deploy.ps1, which checks the copy is complete and prints its
        commit. It runs FIRST: a refusal there leaves the deployed Magely
        untouched.
      - LibGroupBuffs-1.0, copied into Magely\Libs\LibGroupBuffs-1.0, exactly
        the files its XML lists. Nothing is written until every one of them
        has been found, and every texture it draws is in LibGlass.

    By default both are the .pkgmeta pins, what a release ships (#89): the
    shared Use-LibAt.ps1 -Pin -KeepSet makes clean cached copies at the pins
    (References\Tools; wow-dev-tools#79, #131) and prints each one's commit;
    with -PassThru it returns the paths and sets nothing in the session. A
    variable already set wins ($env:LIBGLASS, $env:LIBGROUPBUFFS), so
    Use-LibAt.ps1 -Lib LibGlass -PR <n> -Deploy deploys that pull request, and
    -Library / -LibGlass win over everything. If a pin can't be resolved (no
    network for a pin not cached yet, an external missing from .pkgmeta),
    nothing is deployed. -SiblingLibs skips the pins, to try local library
    work: each library is then its variable, else the checkout next to this
    repository (..\LibGlass, ..\LibGroupBuffs), as it is. A copy that is not at
    its .pkgmeta pin is a warning, not a refusal.

    Usage:
        pwsh Tools/deploy.ps1                # Magely, its libraries at the pins
        pwsh Tools/deploy.ps1 -AddOnsPath "D:\...\_forever_\Interface\AddOns"
        pwsh Tools/deploy.ps1 -SiblingLibs   # ...with ..\LibGlass and ..\LibGroupBuffs as they are
        pwsh Tools/deploy.ps1 -Library "D:\src\LibGroupBuffs" -LibGlass "D:\src\LibGlass"
        pwsh Tools/deploy.ps1 -Probe         # addon + ForeverProbe + MagelyProbe
        pwsh Tools/deploy.ps1 -ProbeOnly     # just ForeverProbe + MagelyProbe

    MagelyProbe is a ForeverProbe module (## Dependencies: ForeverProbe), so
    -Probe and -ProbeOnly hand it to the ForeverProbe checkout's own
    Tools\deploy.ps1 -Module ($env:FOREVERPROBE, else ..\ForeverProbe; #87). It
    deploys the host first, refuses a module that doesn't depend on it, lists
    a missing file or fails luac -p (copying nothing then, the host included),
    stamps the copy's TOC with the commit, lints the module's globals, and
    removes files the module no longer lists.
#>

param(
    [string]$AddOnsPath = "C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns",
    [string]$Library = "",
    [string]$LibGlass = "",
    [string]$Lua = "C:\Program Files (x86)\Lua\5.1\lua.exe",
    [switch]$Probe,
    [switch]$ProbeOnly,
    [switch]$SiblingLibs
)

$ErrorActionPreference = "Stop"

# Repo root = parent of this script's folder.
$RepoRoot = Split-Path -Parent $PSScriptRoot
$ForeverProbe = if ($env:FOREVERPROBE) { $env:FOREVERPROBE } else { Join-Path (Split-Path -Parent $RepoRoot) "ForeverProbe" }

if (-not (Test-Path $AddOnsPath)) {
    Write-Error "AddOns path not found: $AddOnsPath"
    exit 1
}

# Every file the library needs in the addon folder - its XMLs and its Lua -
# from tests/libfiles.lua, the one reader of its XML that the test harness,
# run.ps1 and CI also use. It fails, naming the file, if anything listed is
# missing, so nothing is copied until the whole library has been found.
function Get-LibraryFiles {
    param([string]$Root, [string]$GlassRoot)
    if (-not (Test-Path $Lua)) {
        throw "Lua 5.1 not found at $Lua (pass -Lua <path>); deploy reads the library's file list with it."
    }
    $files = & $Lua (Join-Path $RepoRoot "tests\libfiles.lua") $Root ship $GlassRoot 2>&1
    if ($LASTEXITCODE -ne 0) {
        # Only a MISSING checkout gets the "clone it" advice, as in the test
        # harness. The reader also fails when LibGroupBuffs names a texture
        # the LibGlass checkout lacks, and sending someone with a good clone
        # off to re-clone it hides the one line that says what is wrong.
        $why = "$files"
        if ($why -match 'not found in') {
            $why += ". Clone https://github.com/Spotnick2/LibGroupBuffs next to this repository, or pass -Library."
        }
        throw $why
    }
    return @($files)
}

function Copy-AddonFile {
    param([string]$Source, [string]$Destination)

    if ($Source -like "*.toc") {
        # Substitute the packager token so the client shows something sane.
        (Get-Content -LiteralPath $Source -Raw) `
            -replace '## Version: @project-version@', '## Version: dev' |
            Set-Content -LiteralPath $Destination -NoNewline
    } else {
        Copy-Item -LiteralPath $Source -Destination $Destination -Force
    }
}

# Warn when a checkout is not at the ref .pkgmeta pins for it. The comparison
# is tests/pins.ps1, shared with tests/run.ps1.
. (Join-Path $RepoRoot "tests\pins.ps1")
function Test-Pin {
    param([string]$Name, [string]$Path, [string]$Root)
    $s = Get-PinState -Lua $Lua -RepoRoot $RepoRoot -Path $Path -Root $Root
    if (-not $s.Pin) {
        Write-Host "  (no $Name pin found in .pkgmeta)" -ForegroundColor Yellow
    } elseif (-not $s.AtPin) {
        Write-Host ("  WARNING: the $Name checkout at $Root ($($s.Revision)) is not at the .pkgmeta pin ($($s.Pin))" +
            "$(if ($s.Dirty) { ', or has uncommitted changes' }); a release ships the pin") -ForegroundColor Yellow
    }
    return $s
}

# Where each library comes from: -Library / -LibGlass, else the .pkgmeta pin
# (a variable already set is kept), else with -SiblingLibs the variable or the
# sibling checkout. Use-LibAt.ps1 -PassThru returns the paths and sets nothing,
# so the caller's session is untouched. Each library must come back from it:
# one that doesn't (an external missing from .pkgmeta, a pin with no network)
# stops the deploy before anything is copied, never a silent fall back to the
# siblings. Only -SiblingLibs reads the sibling checkouts.
function Resolve-Libraries {
    $sibling = { param($Var, $Folder)
        $v = [Environment]::GetEnvironmentVariable($Var)
        if ($v) { $v } else { Join-Path (Split-Path -Parent $RepoRoot) $Folder }
    }
    if ($LibGlass -and $Library) { return @{ LIBGLASS = $LibGlass; LIBGROUPBUFFS = $Library } }
    if ($SiblingLibs) {
        $libs = @{ LIBGLASS = (& $sibling "LIBGLASS" "LibGlass"); LIBGROUPBUFFS = (& $sibling "LIBGROUPBUFFS" "LibGroupBuffs") }
    } else {
        $useLibAt = "C:\Projects\WoW\References\Tools\Use-LibAt.ps1"
        Write-Host "Libraries at their .pkgmeta pins (-SiblingLibs for the sibling checkouts):" -ForegroundColor Cyan
        $libs = $null
        # A lone -Library or -LibGlass goes in as its variable, which -KeepSet
        # keeps unresolved: only the other library's pin is fetched, so a deploy
        # with one explicit path never fails on that library's pin (Codex on
        # #97). The caller's variables are put back afterwards.
        $explicit = @{ LIBGLASS = $LibGlass; LIBGROUPBUFFS = $Library }
        $saved = @{}
        foreach ($k in $explicit.Keys) { $saved[$k] = [Environment]::GetEnvironmentVariable($k) }
        try {
            foreach ($k in $explicit.Keys) {
                if ($explicit[$k]) { [Environment]::SetEnvironmentVariable($k, $explicit[$k]) }
            }
            $global:LASTEXITCODE = 0
            $libs = & $useLibAt -Repo $RepoRoot -Pin -KeepSet -PassThru |
                Where-Object { $_ -is [Collections.IDictionary] } | Select-Object -Last 1
            if ($LASTEXITCODE -ne 0) { $libs = $null }
        } catch {
            Write-Host $_.Exception.Message -ForegroundColor Red
        } finally {
            foreach ($k in $saved.Keys) { [Environment]::SetEnvironmentVariable($k, $saved[$k]) }
        }
        $missing = @("LIBGLASS", "LIBGROUPBUFFS") | Where-Object { -not ($libs -and $libs[$_]) }
        if ($missing) {
            throw ("the libraries' pins could not be resolved by $useLibAt (no $($missing -join ', ')); " +
                "nothing was deployed (-SiblingLibs deploys the sibling checkouts)")
        }
    }
    return @{
        LIBGLASS      = if ($LibGlass) { $LibGlass } else { $libs["LIBGLASS"] }
        LIBGROUPBUFFS = if ($Library) { $Library } else { $libs["LIBGROUPBUFFS"] }
    }
}

function Deploy-Magely {
    $dest = Join-Path $AddOnsPath "Magely"

    # Preflight: find the whole library before touching the AddOns folder, so a
    # missing checkout cannot leave half a deploy behind.
    $roots = Resolve-Libraries
    $glassRoot = $roots["LIBGLASS"]
    if (-not (Test-Path -LiteralPath (Join-Path $glassRoot "Tools\deploy.ps1"))) {
        throw ("LibGlass not found at $glassRoot. Clone https://github.com/Spotnick2/LibGlass " +
            "next to this repository for -SiblingLibs, or set `$env:LIBGLASS / pass -LibGlass.")
    }
    $glassRoot = (Resolve-Path $glassRoot).Path
    $libRoot = $roots["LIBGROUPBUFFS"]
    $libFiles = Get-LibraryFiles -Root $libRoot -GlassRoot $glassRoot
    $libRoot = (Resolve-Path $libRoot).Path
    $null = Test-Pin -Name "LibGlass" -Path "Libs/LibGlass-1.0" -Root $glassRoot
    # Its revision is printed with the copy below; pins.ps1 already asked git.
    $revision = (Test-Pin -Name "LibGroupBuffs" -Path "Libs/LibGroupBuffs-1.0" -Root $libRoot).Revision

    # Magely's own files are what the TOC loads (#92): the root files and
    # Buffy's Family/ recipe, each at the path the TOC gives it. The library
    # lines are .xml and deploy below. Every listed file must exist before
    # anything is copied: a TOC naming a missing file would load half an addon.
    $addonFiles = @(Get-Content -LiteralPath (Join-Path $RepoRoot "Magely.toc") |
        ForEach-Object { $_.Trim() } |
        Where-Object { $_ -and -not $_.StartsWith("#") -and $_ -like "*.lua" } |
        ForEach-Object { $_ -replace '\\', '/' })
    if ($addonFiles.Count -eq 0) { throw "Magely.toc lists no Lua files; nothing was deployed" }
    foreach ($f in $addonFiles) {
        if ($f -like "Libs/*" -or $f -like "*..*" -or [System.IO.Path]::IsPathRooted($f)) {
            throw "Magely.toc lists $f, which is not one of Magely's own files; nothing was deployed"
        }
        if (-not (Test-Path -LiteralPath (Join-Path $RepoRoot $f) -PathType Leaf)) {
            throw "Magely.toc lists $f, which is not in the repository; nothing was deployed"
        }
    }

    # LibGlass first, by its own deploy: a refusal there must leave the
    # deployed Magely untouched.
    & pwsh -NoProfile -File (Join-Path $glassRoot "Tools\deploy.ps1") -Addon Magely -AddOnsPath $AddOnsPath -Lua $Lua
    if ($LASTEXITCODE -ne 0) { throw "LibGlass deploy refused; Magely was not touched" }

    Write-Host "Deploying Magely -> $dest" -ForegroundColor Cyan
    if (-not (Test-Path $dest)) { New-Item -ItemType Directory -Path $dest | Out-Null }

    $files = @("Magely.toc") + $addonFiles
    foreach ($f in $files) {
        $target = Join-Path $dest $f
        $dir = Split-Path -Parent $target
        if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
        Copy-AddonFile -Source (Join-Path $RepoRoot $f) -Destination $target
        Write-Host "  $f"
    }

    # Purge what the TOC no longer lists, so the client cannot find it: a root
    # file (a removed Lua file), and anything under Family/ that a re-export
    # dropped. Libs/ is the libraries', replaced whole below and by LibGlass.
    Get-ChildItem -LiteralPath $dest -File | Where-Object { $files -notcontains $_.Name } |
        ForEach-Object {
            Write-Host "  removing stale $($_.Name)" -ForegroundColor DarkYellow
            Remove-Item -LiteralPath $_.FullName -Force
        }
    $familyDest = Join-Path $dest "Family"
    if (Test-Path -LiteralPath $familyDest) {
        # As the client's folder really is: -AddOnsPath may be relative or hold a
        # "..", and the cut below needs the same spelling as FullName's.
        $familyDest = (Resolve-Path -LiteralPath $familyDest).ProviderPath
        Get-ChildItem -LiteralPath $familyDest -File -Recurse |
            Where-Object { $files -notcontains ("Family/" + $_.FullName.Substring($familyDest.Length + 1).Replace('\', '/')) } |
            ForEach-Object {
                Write-Host "  removing stale Family/$($_.Name)" -ForegroundColor DarkYellow
                Remove-Item -LiteralPath $_.FullName -Force
            }
    }

    # The embedded library. The subtree is ours, so it is replaced whole: a file
    # the library no longer ships must not linger where the client can load it.
    $libDest = Join-Path $dest "Libs\LibGroupBuffs-1.0"
    if (Test-Path $libDest) { Remove-Item -LiteralPath $libDest -Recurse -Force }
    foreach ($f in $libFiles) {
        $target = Join-Path $libDest $f
        $dir = Split-Path -Parent $target
        if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
        Copy-Item -LiteralPath (Join-Path $libRoot $f) -Destination $target -Force
    }
    Write-Host "  Libs\LibGroupBuffs-1.0  ($($libFiles.Count) files from $libRoot @ $revision)"
}

# MagelyProbe, the in-game release check (/fp steps mp check; AGENTS.md,
# Validation). Its own addon folder, never shipped.
function Deploy-Probe {
    $src = Join-Path $RepoRoot "Tools\MagelyProbe"
    if (-not (Test-Path $src)) {
        Write-Host "No Tools\MagelyProbe - skipping" -ForegroundColor DarkYellow
        return
    }
    # MagelyProbe has ## Dependencies: ForeverProbe, so the host's own deploy
    # does both (-Module, ForeverProbe#47; #87): the host first, then the
    # module, checked, linted and stamped. A refused module is copied nowhere.
    $hostDeploy = Join-Path $ForeverProbe "Tools\deploy.ps1"
    if (-not (Test-Path -LiteralPath $hostDeploy)) {
        Write-Error "ForeverProbe checkout not found at $ForeverProbe (clone github.com/Spotnick2/ForeverProbe there, or set `$env:FOREVERPROBE)"
        exit 1
    }
    # A checkout from before ForeverProbe#47 has no -Module: PowerShell would put
    # the argument in $args, deploy only the host and exit 0 (GlassPanel#191's
    # review).
    if (-not (Get-Command -Name $hostDeploy).Parameters.ContainsKey("Module")) {
        Write-Error "ForeverProbe at $ForeverProbe has no deploy.ps1 -Module (ForeverProbe#47): update that checkout"
        exit 1
    }
    & pwsh -NoProfile -File $hostDeploy -AddOnsPath $AddOnsPath -Lua $Lua -Module $src
    if ($LASTEXITCODE -ne 0) { Write-Error "probe deploy refused (MagelyProbe)"; exit 1 }
}

if (-not $ProbeOnly) { Deploy-Magely }
if ($Probe -or $ProbeOnly) { Deploy-Probe }

Write-Host ""
Write-Host "Done. In game:  /console scriptErrors 1  then  /reload" -ForegroundColor Green
Write-Host "Check the AddOn list: enabled AND not flagged out of date." -ForegroundColor Green
