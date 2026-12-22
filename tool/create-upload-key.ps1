# Creates your Google Play upload key for Aurora Notes, once.
#
# Run it yourself in PowerShell:
#   & "E:\Mobile App Project\aurora_notes\tool\create-upload-key.ps1"
#
# It asks for a password (typed here only; it is never shown or sent anywhere),
# makes the keystore, and writes android\key.properties so release builds are
# signed with it. Both files stay out of git.
#
# BACK UP the keystore and remember the password: every future update to the
# app on Google Play must be signed with this same key. (With Play App Signing,
# Google can reset a lost upload key, but it takes days.)

$ErrorActionPreference = 'Stop'

$project  = Split-Path -Parent $PSScriptRoot
$keysDir  = Join-Path (Split-Path -Parent $project) 'keys'
$keystore = Join-Path $keysDir 'aurora-upload.jks'
$propsOut = Join-Path $project 'android\key.properties'
$keytool  = 'E:\sdk\jdk21\bin\keytool.exe'
$alias    = 'upload'

if (Test-Path $keystore) {
    Write-Host "A keystore already exists at $keystore. Nothing changed." -ForegroundColor Yellow
    Write-Host "Delete it yourself first if you really want a new one (you can't update an app already on Play with a new key)."
    exit 1
}

function Read-Plain([string]$prompt) {
    $secure = Read-Host -AsSecureString $prompt
    $ptr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
    try { [Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr) }
    finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr) }
}

$pass = Read-Plain 'Choose a keystore password (at least 8 characters)'
if ($pass.Length -lt 8) { Write-Host 'Too short. Run the script again.' -ForegroundColor Red; exit 1 }
if ($pass -cnotmatch '^[\x21-\x7E]+$') { Write-Host 'Use only English letters, numbers and symbols, with no spaces. Run the script again.' -ForegroundColor Red; exit 1 }
if ($pass -cne (Read-Plain 'Type it again')) { Write-Host "The passwords don't match. Run the script again." -ForegroundColor Red; exit 1 }

New-Item -ItemType Directory -Force $keysDir | Out-Null
$env:AURORA_UPLOAD_PASS = $pass
try {
    & $keytool -genkeypair -v -keystore $keystore -storetype PKCS12 -alias $alias `
        -keyalg RSA -keysize 4096 -validity 10000 -dname 'CN=Aurora Notes' `
        -storepass:env AURORA_UPLOAD_PASS -keypass:env AURORA_UPLOAD_PASS
    if ($LASTEXITCODE -ne 0) { throw 'keytool failed' }
} finally {
    Remove-Item Env:AURORA_UPLOAD_PASS -ErrorAction SilentlyContinue
}

# Gradle reads forward slashes; a properties file treats backslashes as escapes.
$storeFile = $keystore -replace '\\', '/'
$passOut = $pass.Replace('\', '\\')
@"
storeFile=$storeFile
storePassword=$passOut
keyAlias=$alias
keyPassword=$passOut
"@ | Set-Content -Encoding ascii $propsOut
$pass = $null; $passOut = $null

Write-Host ''
Write-Host "Upload key created: $keystore" -ForegroundColor Green
Write-Host "Signing settings:   $propsOut"
Write-Host 'Back up the keystore file and your password somewhere safe (not in the project).'
