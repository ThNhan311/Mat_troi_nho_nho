[CmdletBinding()]
param(
 [Parameter(Mandatory=$true)][string]$DemoDirectory,
 [Parameter(Mandatory=$true)][ValidatePattern('^[a-f0-9]{64}$')][string]$ExpectedContainerId
)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'portable-resources.ps1')
$private=Assert-PrivateRehearsalDirectory $DemoDirectory
$null=Get-VerifiedPortableResource $private $ExpectedContainerId 'Account'
$saved=$env:PGPASSWORD
try {
 $env:PGPASSWORD=[Net.NetworkCredential]::new('',((Get-Content -Raw -LiteralPath (Join-Path $private 'app.dpapi')).Trim()|ConvertTo-SecureString)).Password
 & node (Join-Path $PSScriptRoot 'seed-demo-data.mjs') $private $ExpectedContainerId
 if($LASTEXITCODE){throw 'Presentation seed did not complete; reconcile private state before retrying'}
} finally {$env:PGPASSWORD=$saved}
