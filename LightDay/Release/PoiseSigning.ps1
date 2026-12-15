using namespace System.Security.Cryptography
using namespace System.Security.Cryptography.X509Certificates

[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateSet('csr','p12')][string]$Action,
    [switch]$UseGitEmail
)

$ErrorActionPreference = 'Stop'
if ($env:OS -ne 'Windows_NT') { throw 'Use Windows with the account that created the Poise request.' }
Add-Type -AssemblyName System.Security
$root = [IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'PoiseSigning'))
$project = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..')) + [IO.Path]::DirectorySeparatorChar
if ($root.StartsWith($project, [StringComparison]::OrdinalIgnoreCase)) { throw 'Signing files must stay outside the project.' }
if (Test-Path -LiteralPath $root) {
    if ((Get-Item -LiteralPath $root -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'The signing folder cannot be a link.' }
}
$private = Join-Path $root 'Poise.private.dpapi'
$csr = Join-Path $root 'Poise.certSigningRequest'
$cer = Join-Path $root 'distribution.cer'
$p12 = Join-Path $root 'Poise.p12'
$scope = [DataProtectionScope]::CurrentUser

function Write-PoiseNewFile([string]$Path, [byte[]]$Data) {
    $file = [IO.File]::Open($Path, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::None)
    try { $file.Write($Data, 0, $Data.Length) } finally { $file.Dispose() }
}

if ($Action -eq 'csr') {
    if ($UseGitEmail) {
        $email = git config --get user.email
        if ($LASTEXITCODE -ne 0) { throw 'No Git email configured. Omit -UseGitEmail to enter one locally.' }
    } else {
        $email = Read-Host 'Contact email for the Poise certificate request'
    }
    if ($email -notmatch '^[A-Za-z0-9_.+%-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$') { throw 'Invalid email format.' }
    if (-not [IO.File]::Exists($private) -and ([IO.File]::Exists($csr) -or [IO.File]::Exists($cer) -or [IO.File]::Exists($p12))) {
        throw 'Signing materials exist without the original protected key. No files changed.'
    }
} else {
    if (-not [IO.File]::Exists($private) -or -not [IO.File]::Exists($cer)) { throw 'Keep the original key and save the issued certificate as distribution.cer in PoiseSigning.' }
    if ([IO.File]::Exists($p12)) { throw 'Poise.p12 already exists. It has not been replaced.' }
}

$params = [CspParameters]::new(24)
$params.Flags = [CspProviderFlags]::CreateEphemeralKey
$rsa = [RSACryptoServiceProvider]::new(2048, $params)
try {
    if ([IO.File]::Exists($private)) {
        $raw = [ProtectedData]::Unprotect([IO.File]::ReadAllBytes($private), $null, $scope)
        try { $rsa.ImportCspBlob($raw) } finally { [Array]::Clear($raw, 0, $raw.Length) }
    } else {
        [void][IO.Directory]::CreateDirectory($root)
        $note = Join-Path $root 'README.md'
        if (-not [IO.File]::Exists($note)) {
            Write-PoiseNewFile $note ([Text.Encoding]::UTF8.GetBytes("# Poise signing files`n`nSend only Poise.certSigningRequest to Apple. Keep the Windows user-protected key on this PC. Save the issued certificate as distribution.cer and the Poise App Store Connect profile as Poise.mobileprovision. Keep Poise.p12 and its password private. Never commit this directory.`n"))
        }
        $raw = $rsa.ExportCspBlob($true)
        try { Write-PoiseNewFile $private ([ProtectedData]::Protect($raw, $null, $scope)) }
        finally { [Array]::Clear($raw, 0, $raw.Length) }
    }
    if ($Action -eq 'csr') {
        $subject = [X500DistinguishedName]::new("CN=Poise Apple Distribution, E=`"$email`"")
        $req = [CertificateRequest]::new($subject, $rsa, [HashAlgorithmName]::SHA256, [RSASignaturePadding]::Pkcs1)
        $encoded = [Convert]::ToBase64String($req.CreateSigningRequest(), [Base64FormattingOptions]::InsertLineBreaks)
        $pem = "-----BEGIN CERTIFICATE REQUEST-----`r`n$encoded`r`n-----END CERTIFICATE REQUEST-----`r`n"
        if ([IO.File]::Exists($csr)) {
            if ([IO.File]::ReadAllText($csr) -cne $pem) { throw 'An existing request differs. No files replaced.' }
            Write-Output 'The existing Poise request matches the protected private key.'
        } else {
            Write-PoiseNewFile $csr ([Text.Encoding]::ASCII.GetBytes($pem))
        }
        Write-Output "Apple certificate request: $csr"
        return
    }

    $certificate = [X509Certificate2]::new($cer)
    try {
        if ($certificate.GetNameInfo([X509NameType]::SimpleName, $false) -notlike 'Apple Distribution:*') { throw 'Expected an Apple Distribution certificate.' }
        if ((Get-Date) -lt $certificate.NotBefore -or (Get-Date) -ge $certificate.NotAfter) { throw 'Certificate is not valid today.' }
        $paired = [RSACertificateExtensions]::CopyWithPrivateKey($certificate, $rsa)
        try {
            $password = Read-Host 'Set a strong password for Poise.p12 (16+ characters)' -AsSecureString
            try {
                if ($password.Length -lt 16) { throw 'Use a password with at least 16 characters.' }
                $export = $paired.Export([X509ContentType]::Pfx, $password)
            } finally { $password.Dispose() }
            $check = Read-Host 'Confirm the Poise.p12 password' -AsSecureString
            try {
                $verified = [X509Certificate2]::new($export, $check, [X509KeyStorageFlags]::EphemeralKeySet)
                try {
                    if (-not $verified.HasPrivateKey -or $verified.Thumbprint -ne $certificate.Thumbprint) { throw 'Certificate verification failed.' }
                    Write-PoiseNewFile $p12 $export
                } finally { $verified.Dispose() }
            } finally { $check.Dispose() }
            Write-Output "Verified encrypted distribution package: $p12"
        } finally { $paired.Dispose() }
    } finally { $certificate.Dispose() }
} finally { $rsa.Dispose() }
