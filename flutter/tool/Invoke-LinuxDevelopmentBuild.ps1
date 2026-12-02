#requires -Version 5.1
[CmdletBinding()]
param(
    [ValidateSet('Both', 'BSTV', 'GET')][string]$Edition = 'Both',
    [string]$Ref = 'codex/build17-r3-linux',
    [switch]$FreeUsageConfirmed,
    [string]$Maintainer = 'badbubba-10000 <131778610+badbubba-10000@users.noreply.github.com>',
    [string]$OutputDirectory = (Join-Path ([Environment]::GetFolderPath('Desktop')) 'TV-Apps-Linux-Development'),
    [long]$ExistingBSTVRun = 0,
    [long]$ExistingGETRun = 0
)
$ErrorActionPreference = 'Stop'
if (-not $FreeUsageConfirmed) { throw 'Verify included Actions allowance and $0 blocking budget, then supply -FreeUsageConfirmed. This script never changes billing.' }
if ($Ref -notmatch '^codex/[A-Za-z0-9._/-]+$' -or $Ref.Contains('..')) { throw 'An isolated codex/ development branch is required.' }
if ($Maintainer -notmatch '^[^<>\r\n]+ <[^<>\s@]+@[^<>\s@]+>$') { throw 'Use an approved PUBLIC Name <email> maintainer identity.' }
Get-Command gh -ErrorAction Stop | Out-Null
function Invoke-Gh {
    param([string[]]$Arguments)
    # Capture stderr too: artifact errors may contain temporary signed download URLs.
    $previousPreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $result = & gh @Arguments 2>&1
        $exitStatus = $LASTEXITCODE
    } finally { $ErrorActionPreference = $previousPreference }
    if ($exitStatus -ne 0) { throw ('GitHub CLI failed (exit {0}). No billing settings changed.' -f $exitStatus) }
    return ($result -join "`n")
}
$targets = @(
    @{ Edition = 'BSTV'; Repo = 'badbubba-10000/BattleStation-TV'; Private = $false; Run = $ExistingBSTVRun; Prefix = 'bstv' },
    @{ Edition = 'GET'; Repo = 'badbubba-10000/GET-ETV'; Private = $true; Run = $ExistingGETRun; Prefix = 'get-etv' }
)
foreach ($target in $targets) {
    if ($Edition -ne 'Both' -and $Edition -ne $target.Edition) { continue }
    $repo = $target.Repo
    $metadata = Invoke-Gh @('api', "repos/$repo") | ConvertFrom-Json
    if ($metadata.full_name -cne $repo -or $metadata.private -ne $target.Private) { throw "Repository identity/privacy mismatch: $repo" }
    $runId = $target.Run
    if ($runId -eq 0) {
        # Ref must already contain reviewed source. This script never commits, pushes or merges.
        $branch = [Uri]::EscapeDataString($Ref)
        $commit = Invoke-Gh @('api', "repos/$repo/commits/$branch", '--jq', '.sha')
        $workflowFile = Invoke-Gh @('api', "repos/$repo/contents/.github/workflows/linux-deb.yml?ref=$branch") | ConvertFrom-Json
        $workflowText = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($workflowFile.content))
        $workflow = $workflowText | ConvertFrom-Json
        foreach ($job in $workflow.jobs.PSObject.Properties) {
            if ($job.Value.'runs-on' -ne 'ubuntu-24.04') { throw 'Only standard ubuntu-24.04 runners are authorized.' }
        }
        $dispatchTime = (Get-Date).ToUniversalTime().AddSeconds(-2)
        Invoke-Gh @('workflow', 'run', 'linux-deb.yml', '--repo', $repo, '--ref', $Ref, '-f', 'free_usage_confirmed=true', '-f', "maintainer=$Maintainer") | Write-Host
        for ($attempt = 0; $attempt -lt 12; $attempt++) {
            $runs = Invoke-Gh @('run', 'list', '--repo', $repo, '--workflow', 'linux-deb.yml', '--branch', $Ref, '--event', 'workflow_dispatch', '--limit', '5', '--json', 'databaseId,headSha,createdAt') | ConvertFrom-Json
            $match = $runs | Where-Object { $_.headSha -eq $commit -and ([DateTime]$_.createdAt).ToUniversalTime() -ge $dispatchTime } | Sort-Object createdAt -Descending | Select-Object -First 1
            if ($match) { $runId = $match.databaseId; break }
            Start-Sleep -Seconds 5
        }
        if ($runId -eq 0) { throw 'Dispatch accepted, but run ID was not found. Inspect Actions before retrying to avoid duplicate builds.' }
    }
    Write-Host "Monitoring $repo run $runId"
    $deadline = (Get-Date).AddMinutes(75)
    do {
        $run = Invoke-Gh @('run', 'view', "$runId", '--repo', $repo, '--json', 'status,conclusion,url,headBranch,workflowName,jobs') | ConvertFrom-Json
        if ($run.headBranch -cne $Ref -or $run.workflowName -notlike 'Linux amd64 DEB development*') { throw 'Run identity does not match the requested development workflow/ref.' }
        if ($run.status -eq 'completed') { break }
        if ((Get-Date) -gt $deadline) { throw "Timed out. Inspect $($run.url) before retrying." }
        Start-Sleep -Seconds 20
    } while ($true)
    if ($run.conclusion -ne 'success') { throw "Build/test failed: $($run.url). Stop on billing restrictions; never increase the budget." }
    foreach ($job in $run.jobs) {
        if ($job.conclusion -ne 'success') { throw "Required job did not pass: $($job.name)" }
    }
    $destination = Join-Path $OutputDirectory ("{0}-{1}" -f $target.Edition, $runId)
    if ((Test-Path -LiteralPath $destination) -and @(Get-ChildItem -LiteralPath $destination -Force).Count -gt 0) { throw "Output already exists: $destination. Preserve it; choose another output directory." }
    New-Item -ItemType Directory -Path $destination -Force | Out-Null
    Invoke-Gh @('run', 'download', "$runId", '--repo', $repo, '--name', "$($target.Prefix)-linux-deb-$runId", '--dir', $destination) | Write-Host
    $checksumFile = Join-Path $destination 'SHA256SUMS.txt'
    if (-not (Test-Path -LiteralPath $checksumFile)) { throw 'Artifact has no SHA256SUMS.txt.' }
    $verified = 0
    foreach ($line in Get-Content -LiteralPath $checksumFile) {
        if ([string]::IsNullOrWhiteSpace($line)) { continue }
        if ($line -notmatch '^([0-9a-fA-F]{64})\s+\*?([A-Za-z0-9._-]+\.deb)$') { throw 'Unsafe or malformed checksum entry.' }
        $expected = $Matches[1]; $filename = $Matches[2]
        $file = Join-Path $destination $filename
        if ((Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash -ine $expected) { throw "Checksum mismatch: $filename" }
        $verified++
        Write-Host "VERIFIED: $file`nSHA256: $expected"
    }
    if ($verified -ne 1 -or @(Get-ChildItem -LiteralPath $destination -Filter '*.deb').Count -ne 1) { throw 'Expected exactly one verified edition DEB.' }
    $run | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath (Join-Path $destination 'BUILD-VERIFICATION.json') -Encoding UTF8
}
