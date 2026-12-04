# Helpers for install-test-secrets.ps1: read-only calls to Meta with the token
# in a header (never in the address), and Meta's errors with any token
# removed. Dot-sourced; nothing here runs on its own.

function Remove-MetaSecrets([string]$text, [string]$secret) {
  if (-not $text) { return '' }
  if ($secret) { $text = $text.Replace($secret, '[token]') }
  $text = [regex]::Replace($text, 'EA[A-Za-z0-9]{20,}', '[token]')
  return [regex]::Replace($text, '(?i)(access_token|input_token|appsecret_proof|client_secret)=[^&\s"'']+', '$1=[removed]')
}

# Meta's error from a failed Invoke-RestMethod: status, message, type, code,
# subcode and trace id, each without the token.
function Get-MetaError($record, [string]$secret) {
  $status = $null
  try { $status = [int]$record.Exception.Response.StatusCode } catch { }
  $details = $null
  try { $details = ($record.ErrorDetails.Message | ConvertFrom-Json).error } catch { }
  [pscustomobject]@{
    Status  = $status
    Message = (Remove-MetaSecrets $details.message $secret)
    Type    = (Remove-MetaSecrets $details.type $secret)
    Code    = $details.code
    Subcode = $details.error_subcode
    Trace   = (Remove-MetaSecrets $details.fbtrace_id $secret)
  }
}

function Show-MetaError([string]$what, $metaError) {
  Write-Host "  $what failed: HTTP $($metaError.Status), code $($metaError.Code), subcode $($metaError.Subcode), type $($metaError.Type)"
  if ($metaError.Message) { Write-Host "  Meta says: $($metaError.Message)" }
  if ($metaError.Trace) { Write-Host "  fbtrace_id: $($metaError.Trace)" }
}

# A read-only GET. Refuses production's dataset whatever the path says.
function Invoke-MetaRead([string]$path, [string]$secret, [string]$graph, [string]$productionDataset) {
  if ($path -match $productionDataset) { throw 'Refusing to call production''s dataset.' }
  try {
    $body = Invoke-RestMethod -Method Get -Uri "$graph/$path" -Headers @{ Authorization = "Bearer $secret" } -TimeoutSec 15
    return @{ Ok = $true; Body = $body }
  } catch {
    return @{ Ok = $false; Error = (Get-MetaError $_ $secret) }
  }
}
