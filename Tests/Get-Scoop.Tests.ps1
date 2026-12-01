$ErrorActionPreference = 'Stop'
. (Join-Path (Split-Path $PSScriptRoot -Parent) 'get-scoop.ps1')

function Assert-True($condition, $message) {
    if (-not $condition) { throw $message }
}

$oldScoop = $env:SCOOP
$oldPath = $env:PATH
$testRoot = Join-Path ([System.IO.Path]::GetTempPath()) ('scoop-path-test-' + [guid]::NewGuid().ToString('N'))
try {
    $env:SCOOP = $testRoot
    $shims = Join-Path $testRoot 'shims'
    $null = New-Item -ItemType Directory -Path $shims -Force
    [System.IO.File]::WriteAllText((Join-Path $shims 'scoop.ps1'), '')
    $env:PATH = 'C:\ExistingPath'
    Initialize-ScoopPath
    Initialize-ScoopPath
    Assert-True ($env:PATH -eq "$shims;C:\ExistingPath") 'An existing Scoop shim must be added to the process path only once.'
}
finally {
    $env:SCOOP = $oldScoop
    $env:PATH = $oldPath
    if (Test-Path -LiteralPath $testRoot) { Remove-Item -LiteralPath $testRoot -Recurse -Force }
}

$script:scoopPresent = $true
$script:gitPresent = $true
$script:existingBuckets = @()
$script:commands = @()
$script:installCalls = 0
$script:failure = ''
$script:installerText = 'exit 1'

function Get-Command {
    param([string] $Name)
    if ($Name -eq 'scoop' -and $script:scoopPresent) { return 'scoop' }
    if ($Name -eq 'git' -and $script:gitPresent) { return 'git' }
}
function Invoke-RestMethod {
    param($Uri)
    Assert-True ($Uri -eq 'https://get.scoop.sh') 'Only the official Scoop installer should be used.'
    return $script:installerText
}
try { Install-Scoop; throw 'Expected installer failure.' } catch {
    Assert-True ($_.ToString() -match 'instalador oficial do Scoop falhou') 'A failing installer process must report its exit code.'
}

function Install-Scoop {
    $script:installCalls++
    $script:scoopPresent = $true
}
function scoop {
    $script:commands += ($args -join ' ')
    $global:LASTEXITCODE = 0
    if ($args[0] -eq 'bucket' -and $args[1] -eq 'list') {
        if ($script:existingBuckets.Count -eq 0) { $global:LASTEXITCODE = 2 }
        foreach ($bucket in $script:existingBuckets) { [PSCustomObject]@{ Name = $bucket } }
    }
    elseif ($args[0] -eq 'bucket' -and $args[1] -eq 'add') {
        if ($args[2] -eq $script:failure) {
            $global:LASTEXITCODE = 1
            Write-Error 'bucket add failed'
        } else {
            $script:existingBuckets += $args[2]
        }
    }
    elseif ($args[0] -eq 'install' -and $args[1] -eq 'git') {
        if ($script:failure -eq 'git') { $global:LASTEXITCODE = 1 }
        else { $script:gitPresent = $true }
    }
    elseif ($args[0] -eq 'update' -and $script:failure -eq 'update') {
        Write-Error 'bucket synchronization failed'
    }
}

Install-AndUpdateScoop
Assert-True ($script:existingBuckets.Count -eq 9) 'All requested buckets should be added when none exist.'
Assert-True ('nonportable' -in $script:existingBuckets -and 'nerd-fonts' -in $script:existingBuckets) 'Known Scoop bucket names must be used.'
Assert-True (($script:commands | Where-Object { $_ -eq 'update' }).Count -eq 1) 'Scoop and bucket indexes should be updated.'

$script:commands = @()
Install-AndUpdateScoop
Assert-True (-not ($script:commands | Where-Object { $_ -like 'bucket add *' -or $_ -like 'install *' })) 'Existing Scoop and buckets must not be reinstalled.'
Assert-True ('update' -in $script:commands) 'Existing buckets should still be updated.'
Assert-True (-not ($script:commands | Where-Object { $_ -like 'cache rm*' -or $_ -like 'update *' })) 'Downloads and installed applications must be left alone.'

$script:scoopPresent = $false
$script:gitPresent = $false
$script:commands = @()
Install-AndUpdateScoop
Assert-True ($script:installCalls -eq 1 -and 'install git' -in $script:commands) 'Missing Scoop and Git must be installed.'

$script:gitPresent = $false
$script:commands = @()
$script:failure = 'git'
try { Install-AndUpdateScoop; throw 'Expected Git failure.' } catch {
    Assert-True ($_.ToString() -match 'Git') 'Git installation failures must be reported.'
}
Assert-True ('update' -notin $script:commands) 'Bucket updates cannot run without Git.'
$script:gitPresent = $true

$script:existingBuckets = @('main')
$script:commands = @()
$script:failure = 'games'
try { Install-AndUpdateScoop; throw 'Expected bucket failure.' } catch {
    Assert-True ($_.ToString() -match 'games') 'A failed bucket must be reported.'
}
Assert-True ('bucket add versions' -in $script:commands -and 'update' -in $script:commands) 'A failed bucket must not prevent other buckets from being processed.'

$script:commands = @()
$script:failure = 'update'
try { Install-AndUpdateScoop; throw 'Expected update failure.' } catch {
    Assert-True ($_.ToString() -match 'Falha ao atualizar') 'A non-terminating update error must not be reported as success.'
}

Write-Output 'All Get-Scoop regression tests passed.'
