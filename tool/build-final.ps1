# Run with PowerShell 7. Build only the timestamped project copy.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
$stage = Join-Path $root "build/final-$stamp"
$out = Join-Path $root "deliverables/$stamp"
$baseline = 'F62B4E94A0E431C103FBBA5D7B5D7DA60AAC9F67227BEF9E309C63FA46DA7A5E'
$apks = @('build/QuickPocketExpense-debug.apk', 'build/app/outputs/flutter-apk/app-debug.apk')
$config = @('lib/firebase_options.dart', 'android/app/google-services.json', 'firebase.json')
$expected = @{
    'lib/firebase_options.dart' = 'EC136C3648B73EAF1002E12FCF893EFF612D4BA60CA493DF754066512982AD44'
    'android/app/google-services.json' = 'A5699DF749E193DA78DCB10AC504FBD6801FC5F080407671DEEA85A4401BDB8F'
    'firebase.json' = 'CAC8290C742982735716776429626E5150D773B1D6BCD960C470E993248894BA'
}
foreach ($file in $apks) { $expected[$file] = $baseline }
$audit = [Collections.Generic.List[string]]::new()

function Assert-BuildInputs($base, $files, $phase) {
    $bad = @()
    foreach ($file in $files) {
        $path = Join-Path $base $file
        try { $hash = (Get-FileHash -LiteralPath $path -Algorithm SHA256 -ErrorAction Stop).Hash }
        catch { $hash = 'MISSING OR UNREADABLE' }
        $audit.Add("$phase $file $hash")
        Write-Output "$phase $file $hash"
        if ($hash -ne $expected[$file]) { $bad += $file }
    }
    if ($bad.Count) { throw "$phase integrity check failed for $($bad -join ', ')" }
}

# Include test, analysis options, assets, platform sources and project metadata.
$skip = @(
    'build', 'deliverables', '.git', '.dart_tool', '.flutter-plugins-dependencies',
    '.pub-cache', 'coverage', 'android/.gradle', 'android/.kotlin',
    'android/build', 'android/app/build', 'android/app/.cxx'
)
function Copy-ProjectTree($source, $destination, $prefix) {
    foreach ($item in Get-ChildItem -LiteralPath $source -Force) {
        $relative = $prefix + $item.Name
        if ($relative -in $skip) { continue }
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) {
            throw "Unexpected link in project: $relative"
        }
        $target = Join-Path $destination $item.Name
        if ($item.PSIsContainer) {
            New-Item -ItemType Directory -Path $target | Out-Null
            Copy-ProjectTree $item.FullName $target "$relative/"
        } else {
            [IO.File]::Copy($item.FullName, $target, $false)
        }
    }
}

function Invoke-FlutterStep([string]$name, [string[]]$arguments) {
    $log = Join-Path $out "$name.log"
    Write-Output "flutter $($arguments -join ' ')"
    & $flutter @arguments *> $log
    $code = $LASTEXITCODE
    if ($code -ne 0) {
        Get-Content -LiteralPath $log -Tail 20
        throw "$name failed with exit code $code. See $log"
    }
}

Assert-BuildInputs $root ($apks + $config) 'Before'
$cache = 'D:\GradleCache'
$userCache = [Environment]::GetEnvironmentVariable('GRADLE_USER_HOME', 'User')
if ($userCache -ne $cache -or !(Test-Path -LiteralPath $cache -PathType Container)) {
    throw "Expected Windows user GRADLE_USER_HOME=$cache and an existing cache directory. Found [$userCache]."
}
if ([IO.Path]::GetPathRoot($stage) -ne 'D:\') {
    throw "Build workspace must be on D: $stage"
}
$oldCache = $env:GRADLE_USER_HOME
$oldTemp = $env:TEMP
$oldTmp = $env:TMP
if ((Get-PSDrive D).Free -lt 12GB -or (Get-PSDrive C).Free -lt 4GB) {
    throw 'Insufficient build space. Require 12 GiB on D and 4 GiB on C.'
}
if ((Test-Path -LiteralPath $stage) -or (Test-Path -LiteralPath $out)) {
    throw "Build directory already exists for $stamp"
}
$flutter = (Get-Command flutter.bat -CommandType Application | Select-Object -First 1).Source
New-Item -ItemType Directory -Path $out | Out-Null
Write-Output "Logs and outputs: $out"
try {
    New-Item -ItemType Directory -Path $stage | Out-Null
    Copy-ProjectTree $root $stage ''
    if (!(Test-Path -LiteralPath "$stage/test" -PathType Container)) {
        throw 'Missing staged test directory.'
    }
    Assert-BuildInputs $stage $config 'Staged'
    $tempDir = (New-Item -ItemType Directory -Path (Join-Path $stage '.build-temp')).FullName
    $env:GRADLE_USER_HOME = $cache
    $env:TEMP = $tempDir
    $env:TMP = $tempDir
    if ($env:GRADLE_USER_HOME -ne $cache -or $env:TEMP -ne $tempDir -or
        $env:TMP -ne $tempDir -or !(Test-Path -LiteralPath $tempDir -PathType Container)) {
        throw 'Build environment verification failed.'
    }
    Write-Output "Windows user GRADLE_USER_HOME: $userCache"
    Write-Output "Process GRADLE_USER_HOME: $env:GRADLE_USER_HOME"
    Write-Output "TEMP: $env:TEMP"
    Write-Output "TMP: $env:TMP"
    Push-Location -LiteralPath $stage
    try {
        Invoke-FlutterStep 'pub' @('pub', 'get', '--offline')
        Invoke-FlutterStep 'tests' @('test', '--no-pub', '--concurrency=1')
        Invoke-FlutterStep 'analysis' @('analyze', '--no-pub', 'lib', 'test')
        Invoke-FlutterStep 'android' @('build', 'apk', '--debug', '--no-pub')
        Invoke-FlutterStep 'web' @('build', 'web', '--no-pub')
        Assert-BuildInputs $stage $config 'Staged after build'
        $apk = Join-Path $out 'QuickPocketExpense-final-debug.apk'
        Copy-Item -LiteralPath 'build/app/outputs/flutter-apk/app-debug.apk' -Destination $apk
        Copy-Item -LiteralPath 'build/web' -Destination "$out/web" -Recurse
        Get-FileHash -LiteralPath $apk,"$out/web/index.html","$out/web/main.dart.js" -Algorithm SHA256 |
            ForEach-Object { "$($_.Hash)  $($_.Path)" } |
            Set-Content -LiteralPath "$out/SHA256.txt"
    } finally {
        Pop-Location
    }
} catch {
    $_.Exception.Message | Set-Content -LiteralPath "$out/failure.log"
    throw
} finally {
    $env:GRADLE_USER_HOME = $oldCache
    $env:TEMP = $oldTemp
    $env:TMP = $oldTmp
    try { Assert-BuildInputs $root ($apks + $config) 'After' }
    finally { $audit | Set-Content -LiteralPath "$out/integrity.log" }
}
Write-Output "APK: $apk"
Write-Output "Web: $out/web"
