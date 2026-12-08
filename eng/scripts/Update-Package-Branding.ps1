<#
.SYNOPSIS
Fills placeholder DisplayName and ServiceName values in the package CSVs.

.DESCRIPTION
Targets rows whose Notes column is "Needs Review" and whose DisplayName or
ServiceName is a placeholder ("unknown", "Unknown Display Name", "Unknown Service").

Without -ProposalsPath the script:
  1. Copies ServiceName from other packages with the same RepoPath when they agree on one value.
  2. Writes the remaining rows, with lookup context, to -WorklistPath for an agent to research.

With -ProposalsPath the script applies agent proposals. Only placeholder values are replaced;
all other columns, including Notes, are left unchanged so the rows remain flagged for review.

.EXAMPLE
./Update-Package-Branding.ps1 -WorklistPath ./branding-worklist.json
./Update-Package-Branding.ps1 -ProposalsPath ./branding-proposals.json
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
  [string[]]$Languages = @(),
  [string]$WorklistPath = "",
  [string]$ProposalsPath = ""
)

Set-StrictMode -Version 4
$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot PackageList-Helpers.ps1)

$ReviewNote = "Needs Review"
$DisplayNamePlaceholders = @("unknown", "Unknown Display Name")
$ServiceNamePlaceholders = @("unknown", "Unknown Service")

# CSV file to the GitHub repository whose main branch contains the package source.
$LanguageRepositories = [ordered]@{
  android = "Azure/azure-sdk-for-android"
  c = "Azure/azure-sdk-for-c"
  cpp = "Azure/azure-sdk-for-cpp"
  dotnet = "Azure/azure-sdk-for-net"
  go = "Azure/azure-sdk-for-go"
  ios = "Azure/azure-sdk-for-ios"
  java = "Azure/azure-sdk-for-java"
  js = "Azure/azure-sdk-for-js"
  python = "Azure/azure-sdk-for-python"
  rust = "Azure/azure-sdk-for-rust"
}

function Test-DisplayNamePlaceholder([string]$value) {
  return $value -in $DisplayNamePlaceholders
}

function Test-ServiceNamePlaceholder([string]$value) {
  return $value -in $ServiceNamePlaceholders
}

function Test-NeedsBranding($pkg) {
  return $pkg.Notes -eq $ReviewNote -and
    ((Test-DisplayNamePlaceholder $pkg.DisplayName) -or (Test-ServiceNamePlaceholder $pkg.ServiceName))
}

function Test-KnownRepoPath([string]$repoPath) {
  return $repoPath -and $repoPath -ne "NA"
}

function Get-GroupId($pkg) {
  if ($pkg.PSObject.Properties.Name -contains "GroupId") {
    return $pkg.GroupId
  }
  return ""
}

function Get-PeerPackages($pkg, [Array]$packageList) {
  if (!(Test-KnownRepoPath $pkg.RepoPath)) {
    return @()
  }
  return @($packageList.Where({ $_ -ne $pkg -and $_.RepoPath -eq $pkg.RepoPath }))
}

function Get-PeerServiceNames([Array]$peers) {
  return @($peers.Where({ $_.ServiceName -and !(Test-ServiceNamePlaceholder $_.ServiceName) }) | ForEach-Object { $_.ServiceName } | Sort-Object -Unique)
}

function Get-TargetLanguages() {
  if ($Languages.Count -gt 0) {
    return $Languages
  }
  return @($LanguageRepositories.Keys.Where({ Test-Path (Get-LangCsvFilePath $_) }))
}

function Update-ServiceNamesFromPeers([string]$lang, [Array]$packageList) {
  $updated = 0
  foreach ($pkg in $packageList.Where({ (Test-NeedsBranding $_) -and (Test-ServiceNamePlaceholder $_.ServiceName) })) {
    $serviceNames = @(Get-PeerServiceNames @(Get-PeerPackages $pkg $packageList))
    if ($serviceNames.Count -eq 1) {
      Write-Host "[$lang] $($pkg.Package): ServiceName '$($pkg.ServiceName)' -> '$($serviceNames[0])' (from RepoPath peers)"
      $pkg.ServiceName = $serviceNames[0]
      $updated++
    }
  }
  return $updated
}

function Get-WorklistItems([string]$lang, [Array]$packageList) {
  $items = @()
  foreach ($pkg in $packageList.Where({ Test-NeedsBranding $_ })) {
    $peers = @(Get-PeerPackages $pkg $packageList)
    $items += [ordered]@{
      Language = $lang
      CsvFile = "_data/releases/latest/$lang-packages.csv"
      Repository = $LanguageRepositories[$lang]
      Package = $pkg.Package
      GroupId = Get-GroupId $pkg
      RepoPath = $pkg.RepoPath
      DisplayName = $pkg.DisplayName
      ServiceName = $pkg.ServiceName
      NeedsDisplayName = Test-DisplayNamePlaceholder $pkg.DisplayName
      NeedsServiceName = Test-ServiceNamePlaceholder $pkg.ServiceName
      PeerServiceNames = @(Get-PeerServiceNames $peers)
      PeerDisplayNames = @($peers.Where({ !(Test-DisplayNamePlaceholder $_.DisplayName) }) | ForEach-Object { $_.DisplayName } | Sort-Object -Unique | Select-Object -First 10)
    }
  }
  return $items
}

function Test-ProposedValue([string]$value) {
  return $value -and $value.Trim() -and $value -notmatch "unknown"
}

function Invoke-ApplyProposals([string]$path) {
  if (!(Test-Path $path)) {
    Write-Warning "No proposals file at $path; nothing to apply."
    return
  }
  $proposals = @(Get-Content $path -Raw | ConvertFrom-Json)
  $applied = 0

  foreach ($lang in ($proposals | ForEach-Object { $_.Language } | Sort-Object -Unique)) {
    $packageList = @(Get-PackageListForLanguage $lang)
    $changed = $false

    foreach ($proposal in $proposals.Where({ $_.Language -eq $lang })) {
      $groupId = if ($proposal.PSObject.Properties.Name -contains "GroupId") { [string]$proposal.GroupId } else { "" }
      $rows = @($packageList.Where({ $_.Package -eq $proposal.Package -and (Get-GroupId $_) -eq $groupId -and (Test-NeedsBranding $_) }))
      if ($rows.Count -ne 1) {
        Write-Warning "[$lang] $($proposal.Package): expected one row needing branding, found $($rows.Count); skipping."
        continue
      }
      $pkg = $rows[0]

      foreach ($field in @("DisplayName", "ServiceName")) {
        if ($proposal.PSObject.Properties.Name -notcontains $field) {
          continue
        }
        $value = ([string]$proposal.$field).Trim()
        $isPlaceholder = if ($field -eq "DisplayName") { Test-DisplayNamePlaceholder $pkg.$field } else { Test-ServiceNamePlaceholder $pkg.$field }
        if (!$isPlaceholder) {
          continue
        }
        if (!(Test-ProposedValue $value)) {
          Write-Warning "[$lang] $($pkg.Package): rejected $field '$value'."
          continue
        }
        Write-Host "[$lang] $($pkg.Package): $field '$($pkg.$field)' -> '$value'"
        $pkg.$field = $value
        $changed = $true
        $applied++
      }
    }

    if ($changed -and $PSCmdlet.ShouldProcess((Get-LangCsvFilePath $lang), "Write branding updates")) {
      Set-PackageListForLanguage $lang $packageList
    }
  }

  Write-Host "Applied $applied proposed value(s)."
}

if ($ProposalsPath) {
  Invoke-ApplyProposals $ProposalsPath
  return
}

$worklist = @()
foreach ($lang in Get-TargetLanguages) {
  $packageList = @(Get-PackageListForLanguage $lang)
  $updated = Update-ServiceNamesFromPeers $lang $packageList
  if ($updated -gt 0 -and $PSCmdlet.ShouldProcess((Get-LangCsvFilePath $lang), "Write ServiceName updates")) {
    Set-PackageListForLanguage $lang $packageList
  }
  $worklist += @(Get-WorklistItems $lang $packageList)
}

Write-Host "$($worklist.Count) package(s) still need branding."
if ($WorklistPath) {
  New-Item -ItemType Directory -Force -Path (Split-Path $WorklistPath -Parent) | Out-Null
  ConvertTo-Json -InputObject @($worklist) -Depth 5 | Out-File $WorklistPath -Encoding utf8
  Write-Host "Wrote worklist to $WorklistPath"
}
