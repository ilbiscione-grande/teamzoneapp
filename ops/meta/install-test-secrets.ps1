# Installs Meta's access token and the worker token in the TEST Supabase
# project only (docs/implementation/meta-conversions-e2e.md, step A1).
#
# - The access token is asked for hidden (never on the command line, so it is
#   not in the shell's history) and checked first with read-only calls. No
#   event is sent, and production's dataset is never called.
# - The worker token is made here at random and goes to the Edge secret
#   META_WORKER_TOKEN and Vault meta_worker_token. Nobody needs to see it.
# - Secrets pass through two temporary files in %TEMP% that are deleted at
#   once; nothing is printed, logged or written in the repository. Meta's
#   error texts are shown with any token removed.
# - Tracking is not turned on: META_TRACKING_ENABLED is left as it is.
#
# What can be checked without sending an event (checked 2026-11-28):
#   A token from Events Manager may send events to its dataset, and with the
#   Dataset Quality API also read quality data. Reading the dataset object
#   itself is not one of its documented rights, so a 400 there is normal for
#   a token without the Dataset Quality API. The checks are therefore:
#   1. GET /me: is the token valid at all? (code 190 = invalid or expired)
#   2. GET /dataset_quality and GET /{test dataset}: can it read the test
#      dataset? Confirms the dataset when the token has read rights;
#      otherwise the dataset can only be confirmed by a test event later.
#
# Run from the repository root:  powershell -ExecutionPolicy Bypass -File ops\meta\install-test-secrets.ps1

$ErrorActionPreference = 'Stop'
$testProject = 'hgcshgunvooyudvrcpig'
$testDataset = '2734767356957604'
$productionDataset = '1165728329270371'
$graph = 'https://graph.facebook.com/v25.0'

# Only the test project, and only when the repository is linked to it.
$linkedFile = Join-Path $PSScriptRoot '..\..\supabase\.temp\project-ref'
if (-not (Test-Path $linkedFile) -or (Get-Content $linkedFile -Raw).Trim() -ne $testProject) {
  throw "The repository is not linked to the test project $testProject. Nothing was changed."
}
if ($testDataset -eq $productionDataset) { throw 'The test dataset must not be production''s.' }

# Read-only calls and Meta's errors without the token (meta-helpers.ps1).
. (Join-Path $PSScriptRoot 'meta-helpers.ps1')

$secure = Read-Host -AsSecureString "Meta access token for the TEST dataset 'Teamzone Web - Test' (hidden)"
$pointer = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
$envFile = $null
$sqlFile = $null
try {
  $token = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($pointer)
  if ([string]::IsNullOrWhiteSpace($token) -or $token.Length -lt 20 -or $token -match '\s') {
    throw 'That does not look like an access token. Nothing was changed.'
  }

  # 1. Is the token valid at all?
  Write-Host 'Checking the token (read only, no events)...'
  $me = Invoke-MetaRead 'me?fields=id' $token $graph $productionDataset
  if ($me.Ok) {
    Write-Host '  Token is valid.'
  } elseif ($me.Error.Code -eq 190) {
    Show-MetaError 'Token check' $me.Error
    throw 'Meta says the token is invalid or expired (code 190). Generate a new one for "Teamzone Web - Test". Nothing was changed.'
  } else {
    Show-MetaError 'Token check' $me.Error
    Write-Host '  Meta did not reject the token as invalid (no code 190); /me is simply not readable with it.'
  }

  # 2. Can it read the TEST dataset? Two read-only ways; neither sends an event.
  $confirmed = $false
  $quality = Invoke-MetaRead "dataset_quality?dataset_id=$testDataset&fields=web%7Bevent_name%7D" $token $graph $productionDataset
  if ($quality.Ok) { $confirmed = $true; Write-Host "  Dataset $testDataset confirmed through the Dataset Quality API." }
  else { Show-MetaError 'Dataset Quality API (expected without that option)' $quality.Error }
  if (-not $confirmed) {
    $dataset = Invoke-MetaRead "$testDataset`?fields=id,name" $token $graph $productionDataset
    if ($dataset.Ok -and $dataset.Body.id -eq $testDataset) {
      $confirmed = $true; Write-Host "  Dataset $($dataset.Body.id) ($($dataset.Body.name)) confirmed."
    } elseif (-not $dataset.Ok) {
      Show-MetaError 'Reading the dataset (expected for a Conversions API-only token)' $dataset.Error
    }
  }
  if (-not $me.Ok -and -not $confirmed) {
    Write-Host ''
    Write-Host 'Meta neither confirmed the token nor rejected it as invalid.'
  }
  if (-not $confirmed) {
    Write-Host ''
    Write-Host 'The test dataset cannot be confirmed without sending an event. That is normal for a'
    Write-Host 'token made only for the Conversions API. It will be confirmed by the first test event'
    Write-Host '(test code TEST44597) to "Teamzone Web - Test" once you approve that step.'
    $answer = Read-Host 'Save the token in the TEST project anyway? Tracking stays off. (ja/nej)'
    if ($answer -ne 'ja') { throw 'Stopped by you. Nothing was changed.' }
  }

  # 3. A new worker token, 48 random bytes.
  $bytes = New-Object byte[] 48
  [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
  $worker = [Convert]::ToBase64String($bytes).TrimEnd('=').Replace('+', '-').Replace('/', '_')

  # 4. Edge secrets from a temporary file, deleted right after.
  $envFile = Join-Path $env:TEMP ("meta-" + [Guid]::NewGuid().ToString('N') + '.env')
  Set-Content -Path $envFile -Encoding ascii -Value @("META_ACCESS_TOKEN=$token", "META_WORKER_TOKEN=$worker")
  npx supabase secrets set --env-file $envFile --project-ref $testProject --yes | Out-Null
  if ($LASTEXITCODE -ne 0) { throw 'Setting the Edge secrets failed.' }
  Remove-Item $envFile -Force; $envFile = $null
  Write-Host 'Edge secrets META_ACCESS_TOKEN and META_WORKER_TOKEN set in the test project.'

  # 5. The same worker token in Vault, for pg_cron.
  $sqlFile = Join-Path $env:TEMP ("meta-" + [Guid]::NewGuid().ToString('N') + '.sql')
  Set-Content -Path $sqlFile -Encoding ascii -Value @"
do `$`$
declare existing uuid;
begin
  select id into existing from vault.secrets where name = 'meta_worker_token';
  if existing is null then perform vault.create_secret('$worker', 'meta_worker_token');
  else perform vault.update_secret(existing, '$worker'); end if;
end `$`$;
"@
  npx supabase db query --linked --yes -f $sqlFile | Out-Null
  if ($LASTEXITCODE -ne 0) { throw 'Writing Vault meta_worker_token failed; run the script again.' }
  Remove-Item $sqlFile -Force; $sqlFile = $null
  Write-Host 'Vault meta_worker_token set in the test project.'
  Write-Host 'Done. Tracking is still off (META_TRACKING_ENABLED unchanged).'
} finally {
  [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($pointer)
  if ($envFile -and (Test-Path $envFile)) { Remove-Item $envFile -Force }
  if ($sqlFile -and (Test-Path $sqlFile)) { Remove-Item $sqlFile -Force }
  $token = $null; $worker = $null
}
