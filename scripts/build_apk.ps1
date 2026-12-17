# Advanced Snake — Android APK Build Script (Windows PowerShell)
# Produces a zipaligned, V1/V2/V3 signed APK ready to install on Android phones.

$ErrorActionPreference = "Stop"

$Root = Split-Path -Parent $PSScriptRoot
Set-Location $Root

$SdkRoot = if ($env:ANDROID_HOME) { $env:ANDROID_HOME } else { Join-Path $env:LOCALAPPDATA "Android\Sdk" }
$BuildToolsDir = Get-ChildItem (Join-Path $SdkRoot "build-tools") | Sort-Object Name -Descending | Select-Object -First 1
if (-not $BuildToolsDir) {
    throw "Android SDK build-tools not found under $SdkRoot"
}

$ZipAlign = Join-Path $BuildToolsDir.FullName "zipalign.exe"
$ApkSigner = Join-Path $BuildToolsDir.FullName "apksigner.bat"

$JavaBin = $null
foreach ($candidate in @(
    "C:\Program Files\Android\Android Studio\jbr\bin",
    "C:\Program Files\Java\jdk-17\bin",
    "C:\Program Files\Java\jdk-21\bin"
)) {
    if (Test-Path (Join-Path $candidate "keytool.exe")) {
        $JavaBin = $candidate
        break
    }
}
if (-not $JavaBin) {
    $anyJdk = Get-ChildItem "C:\Program Files\Java\*\bin\keytool.exe" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($anyJdk) { $JavaBin = Split-Path -Parent $anyJdk.FullName }
}
if (-not $JavaBin) {
    throw "keytool.exe not found. Install JDK or Android Studio."
}

$env:JAVA_HOME = Split-Path -Parent $JavaBin
$env:PATH = "$JavaBin;$env:PATH"
$Keytool = Join-Path $JavaBin "keytool.exe"

New-Item -ItemType Directory -Force -Path dist, build | Out-Null

Write-Host "[1/5] Packaging dist/game.love (POSIX paths)..."
if (Test-Path "dist/game.zip") { Remove-Item "dist/game.zip" -Force }
tar -a -c -f dist/game.zip main.lua conf.lua src assets libs
Move-Item dist/game.zip dist/game.love -Force

$BaseApk = "build/love-embed-base.apk"
if (-not (Test-Path $BaseApk)) {
    Write-Host "[2/5] Downloading official LÖVE 11.5a embed-norecording APK..."
    Invoke-WebRequest -Uri "https://github.com/love2d/love-android/releases/download/11.5a/love-11.5-android-embed-norecording.apk" -OutFile $BaseApk
} else {
    Write-Host "[2/5] Using cached $BaseApk"
}

Write-Host "[3/5] Embedding assets/game.love into APK..."
$UnsignedApk = Join-Path $Root "build\unsigned.apk"
$AlignedApk = Join-Path $Root "build\aligned.apk"
$FinalApk = Join-Path $Root "dist\advanced-snake.apk"
$GameLovePath = Join-Path $Root "dist\game.love"

Copy-Item $BaseApk $UnsignedApk -Force

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$zip = [System.IO.Compression.ZipFile]::Open($UnsignedApk, [System.IO.Compression.ZipArchiveMode]::Update)
try {
    $toDelete = @()
    foreach ($entry in $zip.Entries) {
        if ($entry.FullName -match '^META-INF/.*\.(SF|RSA|DSA)$' -or $entry.FullName -eq 'META-INF/MANIFEST.MF' -or $entry.FullName -eq 'assets/game.love') {
            $toDelete += $entry
        }
    }
    foreach ($e in $toDelete) {
        $e.Delete()
    }
    [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
        $zip,
        $GameLovePath,
        "assets/game.love",
        [System.IO.Compression.CompressionLevel]::NoCompression
    ) | Out-Null
} finally {
    $zip.Dispose()
}

Write-Host "[4/5] Aligning APK (zipalign -p -f 4)..."
& $ZipAlign -p -f 4 $UnsignedApk $AlignedApk
if ($LASTEXITCODE -ne 0) { throw "zipalign failed with exit code $LASTEXITCODE" }

$Keystore = Join-Path $Root "build\snake-local.keystore"
if (-not (Test-Path $Keystore)) {
    Write-Host "      Generating local signing keystore ($Keystore)..."
    & $Keytool -genkeypair -v -keystore $Keystore -alias snake -keyalg RSA -keysize 2048 -validity 10000 `
        -storepass advancedsnake123 -keypass advancedsnake123 `
        -dname "CN=Advanced Snake, OU=Dev, O=AdvancedSnake, L=Istanbul, ST=TR, C=TR" | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "keytool failed with exit code $LASTEXITCODE" }
}

Write-Host "[5/5] Signing & verifying dist/advanced-snake.apk..."
& $ApkSigner sign --ks $Keystore --ks-pass pass:advancedsnake123 --ks-key-alias snake --key-pass pass:advancedsnake123 --out $FinalApk $AlignedApk
if ($LASTEXITCODE -ne 0) { throw "apksigner sign failed with exit code $LASTEXITCODE" }

& $ApkSigner verify --verbose $FinalApk
if ($LASTEXITCODE -ne 0) { throw "apksigner verify failed with exit code $LASTEXITCODE" }

$apkInfo = Get-Item $FinalApk
Write-Host ""
Write-Host ("SUCCESS! Built signed Android APK: {0} ({1:N2} MB)" -f $apkInfo.FullName, ($apkInfo.Length / 1MB))
