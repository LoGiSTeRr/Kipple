# Signing Kipple, the parts that happen on this PC (docs/release-setup.md). Windows PowerShell 5.1 + Git for Windows.
#
#   powershell -ExecutionPolicy Bypass -File scripts\apple-signing.ps1 request   makes the private key and the request Apple needs
#   powershell -ExecutionPolicy Bypass -File scripts\apple-signing.ps1 finish    packs Apple's files and hands over the 8 GitHub secrets
#
# Nothing secret is printed or sent anywhere: "finish" puts one value at a time on the clipboard (kept out of the
# clipboard history), and you paste it on GitHub. -DryRun checks the files and leaves the clipboard and browser alone.
param(
  [ValidateSet('request', 'finish')][string]$Step = 'finish',
  [string]$Folder = "$HOME\kipple-secrets",
  [string]$Downloads = "$HOME\Downloads",
  [switch]$DryRun
)
$ErrorActionPreference = 'Stop'

function Stop-With([string]$Text) { Write-Host ''; Write-Host $Text -ForegroundColor Red; exit 1 }

$OpenSSL = @("$env:ProgramFiles\Git\mingw64\bin\openssl.exe", "$env:ProgramFiles\Git\usr\bin\openssl.exe") |
  Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $OpenSSL) { Stop-With 'Git for Windows is needed (it brings openssl): https://git-scm.com' }

# openssl talks on stderr even when all is well: only its exit code counts.
function Invoke-OpenSSL([string[]]$Arguments) {
  $before = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
  try { $out = & $OpenSSL @Arguments 2>$null } finally { $ErrorActionPreference = $before }
  if ($LASTEXITCODE -ne 0) { Stop-With "openssl $($Arguments[0]) failed (code $LASTEXITCODE)." }
  return ($out -join "`n")
}

$key = Join-Path $Folder 'developer-id.key'
$csr = Join-Path $Folder 'developer-id.csr'

if ($Step -eq 'request') {
  if (-not (Test-Path $Folder)) { New-Item -ItemType Directory -Path $Folder | Out-Null }
  # A second key would make a certificate from the first one useless: never replace it.
  if (Test-Path $key) { Write-Host "The private key is there already: $key" }
  else { Invoke-OpenSSL @('genrsa', '-out', $key, '2048') | Out-Null; Write-Host "Private key made: $key (it never leaves this PC)" }
  if (-not (Test-Path $csr)) {
    Invoke-OpenSSL @('req', '-new', '-key', $key, '-out', $csr, '-subj', '/CN=Daniel Borodin/C=AZ') | Out-Null
  }
  Invoke-OpenSSL @('req', '-in', $csr, '-noout', '-verify') | Out-Null
  Write-Host "Request for Apple: $csr"
  exit 0
}

# --- finish ---------------------------------------------------------------------------------------------------------
if (-not (Test-Path $key)) { Stop-With "No private key in $Folder. Run this script with: request" }

function Find-Newest([string]$Pattern) {
  Get-ChildItem -Path @($Downloads, $Folder) -Filter $Pattern -File -ErrorAction SilentlyContinue |
    Sort-Object LastWriteTime -Descending | Select-Object -First 1
}

$cer = Find-Newest 'developerID_application*.cer'
if (-not $cer) { Stop-With "Apple's certificate (developerID_application.cer) isn't in Downloads yet. Download it, then run this again." }
$p8 = Find-Newest 'AuthKey_*.p8'
if (-not $p8) { Stop-With "Apple's notarization key (AuthKey_....p8) isn't in Downloads yet. Download it, then run this again." }
$sparkle = Join-Path $Folder 'sparkle-private-key.txt'
if (-not (Test-Path $sparkle)) { Stop-With "The update key is missing: $sparkle" }

# The certificate must belong to our private key, or nothing it signs would work.
$fromKey = Invoke-OpenSSL @('pkey', '-in', $key, '-pubout')
$fromCer = Invoke-OpenSSL @('x509', '-inform', 'DER', '-in', $cer.FullName, '-pubkey', '-noout')
if ($fromKey.Trim() -ne $fromCer.Trim()) {
  Stop-With "$($cer.Name) was made from another request. On Apple's page, make the certificate again with $csr"
}
$subject = Invoke-OpenSSL @('x509', '-inform', 'DER', '-in', $cer.FullName, '-noout', '-subject', '-nameopt', 'multiline,utf8,-esc_msb')
$name = ([regex]'commonName\s*=\s*(.+)').Match($subject).Groups[1].Value.Trim()
$team = ([regex]'organizationalUnitName\s*=\s*(\S+)').Match($subject).Groups[1].Value.Trim()
if ($name -notmatch '^Developer ID Application: ') {
  Stop-With "This certificate is '$name'. Kipple needs the type 'Developer ID Application'."
}
if ($team -notmatch '^[A-Z0-9]{10}$') { Stop-With "Couldn't read the Team ID from the certificate." }
$keyID = ([regex]'^AuthKey_([A-Z0-9]+)').Match($p8.Name).Groups[1].Value
if ((Get-Content $p8.FullName -Raw) -notmatch 'BEGIN PRIVATE KEY') { Stop-With "$($p8.Name) doesn't look like Apple's key." }

Write-Host ''
Write-Host "Certificate:  $name"
Write-Host "Team ID:      $team"
Write-Host "Key ID:       $keyID"

# Keep Apple's two files next to the private key (the .p8 can be downloaded only once).
foreach ($file in @($cer, $p8)) {
  $target = Join-Path $Folder $file.Name
  if ($file.FullName -ne $target) { Copy-Item $file.FullName $target -Force }
}

# The certificate and its key in one file, under a fresh random password. Made new on every run, so nobody has to
# keep the password: GitHub gets both.
$bytes = New-Object byte[] 24
$random = [Security.Cryptography.RandomNumberGenerator]::Create(); $random.GetBytes($bytes); $random.Dispose()
$password = ([Convert]::ToBase64String($bytes)) -replace '[+/=]', 'x'
$pem = Join-Path $Folder 'developer-id.pem'
$p12 = Join-Path $Folder 'Certificates.p12'
$env:KIPPLE_P12 = $password
try {
  Invoke-OpenSSL @('x509', '-inform', 'DER', '-in', $cer.FullName, '-out', $pem) | Out-Null
  # -legacy: macOS refuses the newer encryption.
  Invoke-OpenSSL @('pkcs12', '-export', '-legacy', '-inkey', $key, '-in', $pem, '-out', $p12, '-name', 'Developer ID Application', '-passout', 'env:KIPPLE_P12') | Out-Null
  Invoke-OpenSSL @('pkcs12', '-legacy', '-in', $p12, '-noout', '-passin', 'env:KIPPLE_P12') | Out-Null
} finally { Remove-Item Env:KIPPLE_P12 -ErrorAction SilentlyContinue }

$issuer = '00000000-0000-0000-0000-000000000000'
if (-not $DryRun) {
  do {
    Write-Host ''
    $issuer = (Read-Host 'Paste the Issuer ID (top of the Team Keys page in App Store Connect) and press Enter').Trim()
  } until ($issuer -match '^[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$')
}

$secrets = @(
  @('MACOS_CERTIFICATE_P12_BASE64', [Convert]::ToBase64String([IO.File]::ReadAllBytes($p12))),
  @('MACOS_CERTIFICATE_PASSWORD', $password),
  @('DEVELOPER_ID_APPLICATION', $name),
  @('APPLE_TEAM_ID', $team),
  @('APPLE_API_KEY_P8_BASE64', [Convert]::ToBase64String([IO.File]::ReadAllBytes($p8.FullName))),
  @('APPLE_API_KEY_ID', $keyID),
  @('APPLE_API_ISSUER_ID', $issuer),
  @('SPARKLE_ED_PRIVATE_KEY', (Get-Content $sparkle -Raw).Trim())
)
foreach ($secret in $secrets) { if (-not $secret[1]) { Stop-With "$($secret[0]) is empty." } }
if ($DryRun) {
  Write-Host ''
  foreach ($secret in $secrets) { Write-Host ("ready  {0} ({1} characters)" -f $secret[0], $secret[1].Length) }
  exit 0
}

Add-Type -AssemblyName System.Windows.Forms
function Set-PrivateClipboard([string]$Text) {
  $data = New-Object Windows.Forms.DataObject
  $data.SetData([Windows.Forms.DataFormats]::UnicodeText, $Text)
  # Windows' own switches: not in the clipboard history (Windows-V), not on your other devices.
  foreach ($format in 'ExcludeClipboardContentFromMonitorProcessing', 'CanIncludeInClipboardHistory', 'CanUploadToCloudClipboard') {
    $data.SetData($format, (New-Object IO.MemoryStream (, [byte[]](0, 0, 0, 0))))
  }
  try { [Windows.Forms.Clipboard]::SetDataObject($data, $true, 10, 100) } catch { Set-Clipboard -Value $Text }
}

$page = 'https://github.com/LoGiSTeRr/Kipple/settings/secrets/actions/new'
Write-Host ''
Write-Host 'Now 8 values for GitHub. For each one a page opens with two boxes: Name and Secret.'
$n = 0
foreach ($secret in $secrets) {
  $n++
  Write-Host ''
  Write-Host "$n of 8: $($secret[0])" -ForegroundColor Green
  Set-PrivateClipboard $secret[0]
  Start-Process $page
  Read-Host '  1. The name is copied. Paste it into Name, come back here and press Enter' | Out-Null
  Set-PrivateClipboard $secret[1]
  Read-Host '  2. The value is copied. Paste it into Secret, click Add secret, come back and press Enter' | Out-Null
}
[Windows.Forms.Clipboard]::Clear()
Write-Host ''
Write-Host 'Done. All 8 are on GitHub. Tell Claude: "secrets are in".' -ForegroundColor Green
Write-Host "Keep a copy of the folder $Folder in your password manager: it can sign apps in your name."
