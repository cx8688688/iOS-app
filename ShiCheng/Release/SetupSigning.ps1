[CmdletBinding()]
param(
    [string]$ProvisioningProfile,
    [string]$CertificateBundle,
    [string]$ExpectedCommit,
    [switch]$Install
)

$ErrorActionPreference = 'Stop'
$repository = 'cx8688688/iOS-app'
$environmentName = 'shicheng-signing'
$branch = 'codex/shicheng-ios'
$names = @('SHICHENG_P12_BASE64', 'SHICHENG_IOS_PROFILE_BASE64', 'SHICHENG_P12_PASSWORD')

function Get-ShiChengFile([string]$Path, [string]$Extension) {
    $item = Get-Item -LiteralPath $Path -Force
    if ($item.PSIsContainer -or $item.Extension -ne $Extension -or $item.Length -lt 128 -or
        $item.Length -gt 36000 -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw 'Invalid signing input file.'
    }
    return $item
}

function Get-ShiChengProfileCertificate([byte[]]$Data) {
    Add-Type -AssemblyName System.Security.Cryptography.Pkcs
    $cms = [System.Security.Cryptography.Pkcs.SignedCms]::new()
    $cms.Decode($Data)
    if ($cms.SignerInfos.Count -ne 1) { throw 'Unexpected profile signer count.' }
    $cms.CheckSignature($true)
    $signer = $cms.SignerInfos[0].Certificate
    $rootHash = 'B0B1730ECBC7FF4505142C49F1295E6EDA6BCAED7E2C68C5BE91B5A11001F024'
    $roots = @($cms.Certificates | Where-Object {
        $_.GetCertHashString([Security.Cryptography.HashAlgorithmName]::SHA256) -ceq $rootHash
    })
    if ($roots.Count -ne 1 -or $signer.GetNameInfo('SimpleName', $false) -cne 'Apple iPhone OS Provisioning Profile Signing') {
        throw 'Unrecognized profile signing authority.'
    }
    $chain = [Security.Cryptography.X509Certificates.X509Chain]::new()
    try {
        $chain.ChainPolicy.TrustMode = 'CustomRootTrust'
        [void]$chain.ChainPolicy.CustomTrustStore.Add($roots[0])
        $chain.ChainPolicy.RevocationMode = 'NoCheck'
        $chain.ChainPolicy.DisableCertificateDownloads = $true
        $chain.ChainPolicy.ExtraStore.AddRange($cms.Certificates)
        if (-not $chain.Build($signer)) { throw 'Invalid provisioning profile signature chain.' }
    } finally {
        $chain.Dispose()
    }
    $xml = [xml]([Text.Encoding]::UTF8.GetString($cms.ContentInfo.Content))
    $fields = @{}
    foreach ($key in $xml.plist.dict.SelectNodes('key')) { $fields.Add($key.InnerText, $key.NextSibling) }
    $rights = @{}
    foreach ($key in $fields.Entitlements.SelectNodes('key')) { $rights.Add($key.InnerText, $key.NextSibling) }
    $team = $fields.TeamIdentifier.string
    $now = [datetimeoffset]::UtcNow
    $members = $fields.DeveloperCertificates.SelectNodes('data')
    if ($team -cnotmatch '^[A-Z0-9]{10}$' -or $rights['com.apple.developer.team-identifier'].InnerText -cne $team -or
        $rights['application-identifier'].InnerText -cne "$team.com.chenghao.shicheng" -or
        $fields.Platform.string -cnotcontains 'iOS' -or $fields.ContainsKey('ProvisionedDevices') -or
        $fields.ContainsKey('ProvisionsAllDevices') -or $rights['get-task-allow'].Name -cne 'false' -or
        $rights['beta-reports-active'].Name -cne 'true' -or $members.Count -ne 1 -or
        [datetimeoffset]::Parse($fields.CreationDate.InnerText) -gt $now -or
        [datetimeoffset]::Parse($fields.ExpirationDate.InnerText) -le $now) {
        throw 'Invalid or expired ShiCheng App Store Connect profile.'
    }
    $leaf = [Security.Cryptography.X509Certificates.X509CertificateLoader]::LoadCertificate(
        [Convert]::FromBase64String($members[0].InnerText))
    try {
        if ($leaf.Subject -notmatch 'CN=Apple Distribution:' -or $leaf.Subject -notmatch "OU=$team(?:,|$)" -or
            $leaf.NotBefore -gt (Get-Date) -or $leaf.NotAfter -le (Get-Date)) {
            throw 'Invalid Apple Distribution certificate.'
        }
        return $leaf.GetCertHashString([Security.Cryptography.HashAlgorithmName]::SHA256)
    } finally {
        $leaf.Dispose()
    }
}

function Test-ShiChengIdentity([byte[]]$Data, [string]$Password, [string]$ExpectedHash) {
    $certs = $private = $public = $null
    if (-not $Password -or $Password -match '[\r\n\x00]') { return $false }
    try {
        $certs = [Security.Cryptography.X509Certificates.X509CertificateLoader]::LoadPkcs12Collection(
            $Data, $Password, [Security.Cryptography.X509Certificates.X509KeyStorageFlags]::EphemeralKeySet, $null)
        $identities = @($certs | Where-Object HasPrivateKey)
        if ($identities.Count -ne 1 -or
            $identities[0].GetCertHashString([Security.Cryptography.HashAlgorithmName]::SHA256) -cne $ExpectedHash) {
            return $false
        }
        $private = [Security.Cryptography.X509Certificates.RSACertificateExtensions]::GetRSAPrivateKey($identities[0])
        $public = [Security.Cryptography.X509Certificates.RSACertificateExtensions]::GetRSAPublicKey($identities[0])
        $challenge = [Security.Cryptography.RandomNumberGenerator]::GetBytes(32)
        $hash = [Security.Cryptography.HashAlgorithmName]::SHA256
        $padding = [Security.Cryptography.RSASignaturePadding]::Pkcs1
        $signed = $private.SignData($challenge, $hash, $padding)
        return $public.VerifyData($challenge, $signed, $hash, $padding)
    } catch [Security.Cryptography.CryptographicException] {
        return $false
    } finally {
        if ($private) { $private.Dispose() }
        if ($public) { $public.Dispose() }
        foreach ($cert in $certs) { $cert.Dispose() }
    }
}

function Invoke-ShiChengGitHub([string[]]$Arguments, [string]$Value) {
    $params = [Diagnostics.ProcessStartInfo]::new()
    $params.FileName = $cli
    $params.UseShellExecute = $false
    $params.CreateNoWindow = $true
    $params.RedirectStandardInput = $true
    $params.RedirectStandardOutput = $true
    $params.RedirectStandardError = $true
    $params.StandardInputEncoding = [Text.UTF8Encoding]::new($false)
    $params.Environment['GH_HOST'] = 'github.com'
    $params.Environment['GH_PROMPT_DISABLED'] = '1'
    [void]$params.Environment.Remove('GH_DEBUG')
    [void]$params.Environment.Remove('DEBUG')
    foreach ($arg in $Arguments) { $params.ArgumentList.Add($arg) }
    $process = [Diagnostics.Process]::Start($params)
    try {
        $output = $process.StandardOutput.ReadToEndAsync()
        $errors = $process.StandardError.ReadToEndAsync()
        if ($Value) { $process.StandardInput.Write($Value) }
        $process.StandardInput.Close()
        if (-not $process.WaitForExit(60000)) {
            $process.Kill()
            throw 'GitHub timeout.'
        }
        if ($process.ExitCode -ne 0) { throw 'GitHub request failed.' }
        if ($Arguments[0] -ceq 'api') { return ($output.Result | ConvertFrom-Json) }
    } finally {
        $process.Dispose()
    }
}

function Assert-ShiChengEnvironment([switch]$Complete) {
    $prefix = "repos/$repository"
    $route = "$prefix/environments/$environmentName"
    $user = Invoke-ShiChengGitHub @('api', 'user')
    $repo = Invoke-ShiChengGitHub @('api', $prefix)
    $head = Invoke-ShiChengGitHub @('api', "$prefix/git/ref/heads/$branch")
    if ($user.login -cne 'cx8688688' -or $repo.full_name -cne $repository -or
        $repo.permissions.admin -ne $true -or $ExpectedCommit -cnotmatch '^[a-f0-9]{40}$' -or
        $head.object.sha -cne $ExpectedCommit -or $head.ref -cne "refs/heads/$branch") {
        throw 'Unexpected account, repository or branch.'
    }
    $target = Invoke-ShiChengGitHub @('api', $route)
    $rules = Invoke-ShiChengGitHub @('api', "$route/deployment-branch-policies?per_page=100")
    if ($target.name -cne $environmentName -or $target.deployment_branch_policy.protected_branches -ne $false -or
        $target.deployment_branch_policy.custom_branch_policies -ne $true -or $rules.total_count -ne 1 -or
        $rules.branch_policies[0].name -cne $branch -or $rules.branch_policies[0].type -cne 'branch') {
        throw 'Signing environment must allow only the ShiCheng branch.'
    }
    $metadata = Invoke-ShiChengGitHub @('api', "$route/secrets?per_page=100")
    $keys = @($metadata.secrets | ForEach-Object { $_.name })
    $allowed = $names + @('SHICHENG_ASC_PRIVATE_KEY_BASE64', 'SHICHENG_ASC_KEY_ID', 'SHICHENG_ASC_ISSUER_ID')
    if ($metadata.total_count -ne $keys.Count -or ($keys | Where-Object { $_ -cnotin $allowed })) {
        throw 'Unexpected secrets in environment.'
    }
    if ($Complete -and ($names | Where-Object { $_ -cnotin $keys })) { throw 'Environment incomplete.' }
}

function Show-ShiChengPassword([string]$FileName, [bool]$Retry) {
    Add-Type -AssemblyName PresentationFramework
    $window = [Windows.Markup.XamlReader]::Parse(@"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        Title="拾城 · 分发证书验证" Width="516" SizeToContent="Height" ResizeMode="NoResize"
        WindowStartupLocation="CenterScreen" Topmost="True" Background="#F3F4F7" FontFamily="Microsoft YaHei UI">
    <StackPanel Margin="26">
        <TextBlock Text="拾城　/　签名验证" FontSize="14" Foreground="#525762"/>
        <TextBlock Text="输入 P12 导出密码" FontWeight="Bold" FontSize="24" Margin="0,8,0,10"/>
        <TextBlock Name="File" FontSize="15" FontWeight="SemiBold" TextWrapping="Wrap"/>
        <TextBlock Text="请使用当初导出这份证书时设置的密码。无需 Apple 账号密码或验证码。"
                   TextWrapping="Wrap" FontSize="14" Margin="0,7,0,12" Foreground="#434752"/>
        <PasswordBox Name="Secret" FontSize="17" Padding="9,8" AutomationProperties.Name="证书导出密码"/>
        <TextBlock Name="Warning" Foreground="#A3241D" TextWrapping="Wrap" Margin="0,6,0,0"/>
        <Border Background="White" CornerRadius="14" Padding="14" Margin="0,10,0,18">
            <StackPanel>
                <TextBlock Text="cx8688688/iOS-app · shicheng-signing" FontSize="14" FontWeight="SemiBold"/>
                <TextBlock Text="先在本机核对证书。通过后，GitHub CLI 将加密保存这份 P12、密码和拾城描述文件。仅供拾城分支验证签名，不上传 TestFlight。"
                           FontSize="13" Foreground="#454956" TextWrapping="Wrap" Margin="0,5,0,0"/>
            </StackPanel>
        </Border>
        <StackPanel Orientation="Horizontal" HorizontalAlignment="Right">
            <Button IsCancel="True" Content="取消" Padding="19,9" Margin="0,0,12,0" FontSize="14" Background="White" BorderThickness="0"/>
            <Button Name="Confirm" IsDefault="True" Content="核对并加密保存" Padding="22,9" FontSize="14"
                    Background="#FFD644" BorderThickness="0" FontWeight="SemiBold"/>
        </StackPanel>
    </StackPanel>
</Window>
"@)
    $box = $window.FindName('Secret')
    $window.FindName('File').Text = $FileName
    if ($Retry) { $window.FindName('Warning').Text = '未通过本机核对。请重新输入，或点取消。尚未发送签名材料。' }
    $window.FindName('Confirm').Add_Click({ if ($box.SecurePassword.Length) { $window.DialogResult = $true } })
    $window.Add_ContentRendered({
        [void]$box.Focus()
        [Console]::WriteLine('Local password window ready.')
    })
    try {
        if ($window.ShowDialog() -eq $true) { return $box.Password }
    } finally {
        $box.Clear()
    }
}

function Set-ShiChengSigningMaterial([IO.FileInfo]$Bundle, [byte[]]$ProfileData, [string]$Hash) {
    $p12 = [IO.File]::ReadAllBytes($Bundle.FullName)
    $password = $null
    try {
        $retry = $false
        do {
            $password = Show-ShiChengPassword $Bundle.Name $retry
            if (-not $password) { throw 'Cancelled. No signing material sent.' }
            $retry = -not (Test-ShiChengIdentity $p12 $password $Hash)
            if ($retry) { Write-Host 'Identity check failed. No signing material sent.' }
        } while ($retry)
        Write-Host 'P12 certificate and private key verified locally.'
        Assert-ShiChengEnvironment
        foreach ($name in $names) {
            $value = switch -CaseSensitive ($name) {
                'SHICHENG_P12_BASE64' { [Convert]::ToBase64String($p12) }
                'SHICHENG_IOS_PROFILE_BASE64' { [Convert]::ToBase64String($ProfileData) }
                'SHICHENG_P12_PASSWORD' { $password }
                default { throw 'Unsupported signing secret.' }
            }
            Invoke-ShiChengGitHub -Arguments @('secret', 'set', $name, '--env', $environmentName, '--repo', $repository) -Value $value
            $value = $null
            Write-Host "Stored $name."
        }
        Assert-ShiChengEnvironment -Complete
        Write-Host 'Verified three ShiCheng environment secret names and branch restriction.'
    } finally {
        $password = $value = $null
        [Array]::Clear($p12, 0, $p12.Length)
    }
}

if ($MyInvocation.InvocationName -eq '.') { return }

if (-not $IsWindows -or $PSVersionTable.PSVersion -lt [version]'7.5' -or
    [Threading.Thread]::CurrentThread.GetApartmentState() -ne 'STA') {
    throw 'Requires Windows PowerShell 7.5 or later in STA mode.'
}
$profile = Get-ShiChengFile $ProvisioningProfile '.mobileprovision'
$bundle = Get-ShiChengFile $CertificateBundle '.p12'
$data = [IO.File]::ReadAllBytes($profile.FullName)
$hash = Get-ShiChengProfileCertificate $data
Write-Host 'ShiCheng distribution profile verified.'
$cli = (Get-Command gh.exe -CommandType Application -ErrorAction Stop).Source
Assert-ShiChengEnvironment
Write-Host 'Verified repository owner, branch commit and environment policy.'
if ($Install) {
    try {
        Set-ShiChengSigningMaterial $bundle $data $hash
    } catch {
        [Console]::Error.WriteLine('Setup cancelled or incomplete. Check the local choices and environment metadata before retrying.')
        exit 1
    }
}
