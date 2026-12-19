<#
  BillKaro Windows - full test runner.

  Stages:
    1. flutter pub get
    2. flutter analyze          (static errors)
    3. flutter test             (unit + widget tests in test/)
    4. integration_test on -d windows (launches the real app, logs in,
       opens every screen)

  Usage:
    $env:BILLKARO_TEST_EMAIL    = "test@yourdomain.com"
    $env:BILLKARO_TEST_PASSWORD = "********"
    .\run_all_tests.ps1                 # everything
    .\run_all_tests.ps1 -SkipE2E        # quick: analyze + unit only
    .\run_all_tests.ps1 -SkipAnalyze

  Reports go to .\test_reports\ (summary.txt, unit.json, e2e_report.txt).
#>
param(
  [switch]$SkipAnalyze,
  [switch]$SkipUnit,
  [switch]$SkipE2E
)

$ErrorActionPreference = 'Continue'
Set-Location $PSScriptRoot
$reportDir = Join-Path $PSScriptRoot 'test_reports'
New-Item -ItemType Directory -Force $reportDir | Out-Null
$summary = [ordered]@{}
$start = Get-Date

function Invoke-Stage([string]$name, [scriptblock]$body) {
  Write-Host "`n==== $name ====" -ForegroundColor Cyan
  $t = Get-Date
  & $body
  $ok = ($LASTEXITCODE -eq 0)
  $secs = [int]((Get-Date) - $t).TotalSeconds
  $summary[$name] = if ($ok) { "PASS ($secs s)" } else { "FAIL ($secs s)" }
  Write-Host "$name -> $($summary[$name])" -ForegroundColor ($(if ($ok) { 'Green' } else { 'Red' }))
}

Invoke-Stage 'pub get' { flutter pub get }

if (-not $SkipAnalyze) {
  # Only errors fail the stage; warnings/infos are logged.
  Invoke-Stage 'analyze' {
    $out = Join-Path $reportDir 'analyze.txt'
    flutter analyze --no-fatal-infos --no-fatal-warnings | Out-File -Encoding utf8 $out
    # Ignore errors from the vendored packages\ folder (not app code).
    $appErrors = Get-Content $out | Where-Object {
      $_ -match '^\s*error -' -and $_ -notmatch 'packages\\'
    }
    $appErrors | ForEach-Object { Write-Host $_ -ForegroundColor Red }
    Write-Host "App code errors: $(@($appErrors).Count)  (full log: $out)"
    $global:LASTEXITCODE = if (@($appErrors).Count -gt 0) { 1 } else { 0 }
  }
}

if (-not $SkipUnit) {
  Invoke-Stage 'unit tests' {
    flutter test test --reporter expanded --file-reporter "json:$reportDir\unit.json"
  }
}

if (-not $SkipE2E) {
  if (-not $env:BILLKARO_TEST_EMAIL -or -not $env:BILLKARO_TEST_PASSWORD) {
    Write-Host "`nBILLKARO_TEST_EMAIL / BILLKARO_TEST_PASSWORD not set - E2E will only pass if the app is already logged in." -ForegroundColor Yellow
  }
  # The app must not already be running (single-instance / DB lock).
  Get-Process billkaro, billkaro_windows -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
  Invoke-Stage 'e2e (windows)' {
    flutter test integration_test/app_e2e_test.dart -d windows `
      "--dart-define=TEST_EMAIL=$env:BILLKARO_TEST_EMAIL" `
      "--dart-define=TEST_PASSWORD=$env:BILLKARO_TEST_PASSWORD"
  }
}

$lines = @("BillKaro test run  $start", ('=' * 50))
$summary.GetEnumerator() | ForEach-Object { $lines += ('{0,-16} {1}' -f $_.Key, $_.Value) }
$lines += "Total: $([int]((Get-Date) - $start).TotalMinutes) min"
$lines | Set-Content -Encoding utf8 (Join-Path $reportDir 'summary.txt')
Write-Host "`n$($lines -join "`n")"
Write-Host "Reports: $reportDir"

if ($summary.Values -match '^FAIL') { exit 1 } else { exit 0 }
