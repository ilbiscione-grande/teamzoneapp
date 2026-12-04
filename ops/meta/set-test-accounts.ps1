# Sets the temporary list of synthetic test accounts that may make Meta events
# in the TEST project (docs/implementation/meta-conversions-e2e.md, "Bara
# testkonton"). Outside production every other account, and every browser
# without a test session, is left out of both the pixel and the Conversions
# API. The test database also holds real club members.
#
# - Exact e-mail addresses only, no patterns. An address can be listed before
#   the account exists, so the sign-up itself can be tested.
# - The list is an Edge secret (META_TEST_ACCOUNTS), never in Git; it passes
#   through a temporary file in %TEMP% that is deleted at once.
# - An empty list (-Clear) means no account at all: the rule fails closed.
# - Production never reads the list, and this script refuses any project but test.
#
# Run from the repository root:
#   powershell -ExecutionPolicy Bypass -File ops\meta\set-test-accounts.ps1 -Addresses a@example.test,b@example.test
#   powershell -ExecutionPolicy Bypass -File ops\meta\set-test-accounts.ps1 -Clear

param([string[]]$Addresses = @(), [switch]$Clear)

$ErrorActionPreference = 'Stop'
$testProject = 'hgcshgunvooyudvrcpig'
$linkedFile = Join-Path $PSScriptRoot '..\..\supabase\.temp\project-ref'
if (-not (Test-Path $linkedFile) -or (Get-Content $linkedFile -Raw).Trim() -ne $testProject) {
  throw "The repository is not linked to the test project $testProject. Nothing was changed."
}

$clean = @($Addresses | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim().ToLowerInvariant() } | Where-Object { $_ })
foreach ($address in $clean) {
  if ($address -notmatch '^[^\s@,]+@[^\s@,]+\.[a-z]{2,}$') { throw "Not an e-mail address: $address. Nothing was changed." }
}
if (-not $Clear -and $clean.Count -eq 0) { throw 'Give -Addresses, or -Clear for no account at all. Nothing was changed.' }
if ($Clear) {
  # Missing is the same as empty: no account outside production.
  npx supabase secrets unset META_TEST_ACCOUNTS --project-ref $testProject --yes | Out-Null
  if ($LASTEXITCODE -ne 0) { throw 'Removing the secret failed.' }
  Write-Host "META_TEST_ACCOUNTS removed from ${testProject}: no account may make Meta events there."
  return
}

$envFile = Join-Path $env:TEMP ("tz-meta-accounts-" + [guid]::NewGuid().ToString('N') + '.env')
try {
  Set-Content -Path $envFile -Value ("META_TEST_ACCOUNTS=" + ($clean -join ',')) -Encoding ascii -NoNewline
  npx supabase secrets set --env-file $envFile --project-ref $testProject --yes | Out-Null
  if ($LASTEXITCODE -ne 0) { throw 'Setting the secret failed.' }
} finally {
  if (Test-Path $envFile) { Remove-Item $envFile -Force }
}
Write-Host ("META_TEST_ACCOUNTS set in $testProject with {0} address(es). The Edge function reads it on its next start (within a minute)." -f $clean.Count)
