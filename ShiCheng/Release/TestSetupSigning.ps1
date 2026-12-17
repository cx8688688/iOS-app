$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'SetupSigning.ps1')

$rsa = [Security.Cryptography.RSA]::Create(2048)
$hash = [Security.Cryptography.HashAlgorithmName]::SHA256
$padding = [Security.Cryptography.RSASignaturePadding]::Pkcs1
$testPassword = [guid]::NewGuid().ToString() + ' 测试$!'
$request = [Security.Cryptography.X509Certificates.CertificateRequest]::new('CN=LocalFixture', $rsa, $hash, $padding)
$time = [datetimeoffset]::UtcNow
$cert = $request.CreateSelfSigned($time.AddMinutes(-1), $time.AddMinutes(5))
$bytes = $cert.Export([Security.Cryptography.X509Certificates.X509ContentType]::Pkcs12, $testPassword)
try {
    $fingerprint = $cert.GetCertHashString($hash)
    if (-not (Test-ShiChengIdentity $bytes $testPassword $fingerprint)) { throw 'Synthetic identity rejected.' }
    if ((Test-ShiChengIdentity $bytes 'wrong' $fingerprint) -or
        (Test-ShiChengIdentity $bytes $testPassword 'wrong') -or
        (Test-ShiChengIdentity $bytes '' $fingerprint) -or
        (Test-ShiChengIdentity $bytes ($testPassword + [char]10) $fingerprint)) {
        throw 'Invalid identity accepted.'
    }
} finally {
    $cert.Dispose()
    $rsa.Dispose()
    [Array]::Clear($bytes, 0, $bytes.Length)
}
Write-Host 'Synthetic P12 identity and rejection tests passed.'

$ExpectedCommit = 'a' * 40
$owner = 'cx8688688'
$ref = "refs/heads/$branch"
$rule = @{name = $branch; type = 'branch'}
$prefix = "repos/$repository"
$route = "$prefix/environments/$environmentName"
$inputs = [Collections.Generic.List[string]]::new()
$testProfile = [byte[]](1, 2, 3)
$fixture = Get-Item -LiteralPath $PSCommandPath
$simulatedValues = @{
    SHICHENG_P12_BASE64 = [Convert]::ToBase64String([IO.File]::ReadAllBytes($fixture.FullName))
    SHICHENG_IOS_PROFILE_BASE64 = [Convert]::ToBase64String($testProfile)
    SHICHENG_P12_PASSWORD = $testPassword
}

function Invoke-ShiChengGitHub([string[]]$Arguments, [string]$Value) {
    if ($Arguments[0] -ceq 'secret') {
        $key = $Arguments[2]
        if (($Arguments -join ' ') -cne "secret set $key --env shicheng-signing --repo cx8688688/iOS-app" -or
            $key -cnotin $names -or $Value -cne $simulatedValues[$key]) { throw 'Incorrect destination or input.' }
        $inputs.Add($key)
        return
    }
    switch -CaseSensitive ($Arguments[1]) {
        'user' { return @{login = $owner} }
        $prefix { return @{full_name = $repository; permissions = @{admin = $true}} }
        "$prefix/git/ref/heads/$branch" { return @{ref = $ref; object = @{sha = 'a' * 40}} }
        $route { return @{name = $environmentName; deployment_branch_policy = @{
            protected_branches = $false; custom_branch_policies = $true
        }} }
        "$route/deployment-branch-policies?per_page=100" { return @{total_count = 1; branch_policies = @($rule)} }
        "$route/secrets?per_page=100" {
            return @{total_count = $inputs.Count; secrets = @($inputs | ForEach-Object { @{name = $_} })}
        }
        default { throw 'Unexpected API.' }
    }
}

function Assert-SetupBlocked([scriptblock]$Action) {
    try { & $Action } catch { return }
    throw 'Expected rejection.'
}

function Show-ShiChengPassword { return $testPassword }
function Test-ShiChengIdentity { return $true }
Assert-ShiChengEnvironment
Assert-SetupBlocked { Assert-ShiChengEnvironment -Complete }
Assert-SetupBlocked { $owner = 'other'; Assert-ShiChengEnvironment }
Assert-SetupBlocked { $ExpectedCommit = 'b' * 40; Assert-ShiChengEnvironment }
Assert-SetupBlocked { $ref = 'refs/tags/codex/shicheng-ios'; Assert-ShiChengEnvironment }
Assert-SetupBlocked { $rule = @{name = '*'; type = 'branch'}; Assert-ShiChengEnvironment }
Assert-SetupBlocked { $rule = @{name = $branch; type = 'tag'}; Assert-ShiChengEnvironment }
Assert-SetupBlocked { $inputs = @('OTHER'); Assert-ShiChengEnvironment }
$uploadKeys = @('SHICHENG_ASC_PRIVATE_KEY_BASE64', 'SHICHENG_ASC_KEY_ID', 'SHICHENG_ASC_ISSUER_ID')
Assert-SetupBlocked { $inputs = $uploadKeys; Assert-ShiChengEnvironment -Complete }
& { $inputs = $names + $uploadKeys; Assert-ShiChengEnvironment -Complete }
Assert-SetupBlocked { $testPassword = ''; Set-ShiChengSigningMaterial $fixture $testProfile 'synthetic' }
if ($inputs.Count -ne 0) { throw 'Setup proceeded after cancellation.' }
Set-ShiChengSigningMaterial $fixture $testProfile 'synthetic' 6>$null
if (($inputs -join ',') -cne ($names -join ',')) { throw 'Unexpected secret keys.' }
Write-Host 'Simulated environment, cancellation and input routing tests passed. No network used.'
