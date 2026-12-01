$ErrorActionPreference = 'Stop'
. (Join-Path (Split-Path $PSScriptRoot -Parent) 'install-NerdFonts.ps1')

function Assert-True($condition, $message) {
    if (-not $condition) { throw $message }
}

$oldScoop = $env:SCOOP
$oldLocalAppData = $env:LOCALAPPDATA
$testRoot = Join-Path ([System.IO.Path]::GetTempPath()) ('nerd-font-test-' + [guid]::NewGuid().ToString('N'))
try {
    $env:SCOOP = Join-Path $testRoot 'scoop'
    $env:LOCALAPPDATA = Join-Path $testRoot 'local'
    $source = Join-Path $env:SCOOP 'apps\Example-NF-Mono\current'
    $destination = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Fonts'
    $null = New-Item -ItemType Directory -Path $source, $destination -Force
    $fontName = 'ExampleNerdFontMono-Regular.otf'
    $sourceFile = Join-Path $source $fontName
    $installedFile = Join-Path $destination $fontName
    [System.IO.File]::WriteAllText($sourceFile, 'font data')
    [System.IO.File]::WriteAllText($installedFile, 'font data')
    function Get-ItemProperty {
        [PSCustomObject]@{ 'ExampleNerdFontMono-Regular (TrueType)' = $installedFile }
    }
    Assert-True (Test-ScoopMonoFont 'Example-NF-Mono') 'Matching font files and registry entry should be valid.'
    [System.IO.File]::WriteAllText($installedFile, 'old font data')
    Assert-True (-not (Test-ScoopMonoFont 'Example-NF-Mono')) 'An outdated font file must be detected.'
    [System.IO.File]::WriteAllText($installedFile, 'font data')
    function Get-ItemProperty { [PSCustomObject]@{} }
    Assert-True (-not (Test-ScoopMonoFont 'Example-NF-Mono')) 'A missing registry entry must be detected.'
    Remove-Item -LiteralPath $installedFile
    Assert-True (-not (Test-ScoopMonoFont 'Example-NF-Mono')) 'A missing font file must be detected.'
    Remove-Item -LiteralPath $sourceFile
    try { Test-ScoopMonoFont 'Example-NF-Mono'; throw 'Expected a missing font package error.' } catch {
        Assert-True ($_.ToString() -match 'nao contem arquivos NerdFontMono-\*') 'A package without Mono files must report the actual problem.'
    }
}
finally {
    $env:SCOOP = $oldScoop
    $env:LOCALAPPDATA = $oldLocalAppData
    if (Test-Path -LiteralPath $testRoot) { Remove-Item -LiteralPath $testRoot -Recurse -Force }
}

$script:elevationArguments = ''
$script:elevationFailure = $false
function Start-Process {
    param($FilePath, $ArgumentList, $Verb, [switch] $Wait, [switch] $PassThru)
    $script:elevationArguments = $ArgumentList
    Assert-True ($Verb -eq 'RunAs') 'Cache maintenance must request elevation.'
    if ($script:elevationFailure) {
        $null = $ArgumentList -match '-ErrorFile "([^"]+)"'
        [System.IO.File]::WriteAllText($Matches[1], 'Access denied to cache file')
        return [PSCustomObject]@{ ExitCode = 1 }
    }
    [PSCustomObject]@{ ExitCode = 0 }
}
Invoke-ElevatedFontCacheAction 'StopAndClear'
Assert-True ($script:elevationArguments -match 'install-NerdFonts\.ps1" -FontCacheAction StopAndClear') 'Elevation must execute the installer script in cache-maintenance mode.'
$script:elevationFailure = $true
try { Invoke-ElevatedFontCacheAction 'StopAndClear'; throw 'Expected elevated failure.' } catch {
    Assert-True ($_.ToString() -match 'Access denied to cache file') 'The elevated error must reach the caller.'
}
$null = $script:elevationArguments -match '-ErrorFile "([^"]+)"'
Assert-True (-not (Test-Path -LiteralPath $Matches[1])) 'The temporary error file must be removed after failure.'
$script:elevationFailure = $false

$script:commands = @()
$script:cacheActions = @()
$script:mode = 'lock'
function scoop {
    $script:commands += ($args -join ' ')
    $global:LASTEXITCODE = 0
    switch ($args[0]) {
        'bucket' { [PSCustomObject]@{ Name = 'nerd-fonts' } }
        'search' {
            [PSCustomObject]@{ Name = 'First-NF-Mono'; Source = 'nerd-fonts' }
            [PSCustomObject]@{ Name = 'Second-NF-Mono'; Source = 'nerd-fonts' }
        }
        'list' {
            $info = if ($script:mode -eq 'global') { 'Global install' } else { '' }
            [PSCustomObject]@{ Name = 'First-NF-Mono'; Source = 'nerd-fonts'; Info = $info }
            [PSCustomObject]@{ Name = 'Other-NF'; Source = 'nerd-fonts'; Info = '' }
            [PSCustomObject]@{ Name = 'Unrelated'; Source = 'main'; Info = '' }
        }
        'install' {
            if ($script:mode -eq 'lock') {
                $script:mode = 'recovered'
                Write-Error -Exception ([System.IO.IOException]::new('file in use', -2147024864))
            }
            elseif ($script:mode -eq 'unrelated') {
                Write-Error 'network failure'
                $global:LASTEXITCODE = 1
            }
        }
        'uninstall' {
            if ($script:mode -eq 'uninstall-error' -and $args[1] -eq 'First-NF-Mono') {
                Write-Error 'font remains in use'
                $global:LASTEXITCODE = 1
            }
        }
    }
}
function Get-Service { [PSCustomObject]@{ Status = 'Running' } }
function Read-Host { 'S' }
function Invoke-ElevatedFontCacheAction($Action) {
    $script:cacheActions += $Action
    if ($script:mode -eq 'cache-fail') {
        if ($Action -eq 'StopAndClear') { throw 'Cache cleanup failed' }
        throw 'Service restart failed'
    }
}
function Test-ScoopMonoFont($Font) {
    if ($script:mode -eq 'no-mono') {
        $script:mode = 'recovered'
        throw 'O pacote nao contem arquivos NerdFontMono-*'
    }
    if ($script:mode -eq 'mismatch') {
        $script:mode = 'recovered'
        return $false
    }
    return $true
}
function winget { $global:LASTEXITCODE = 1 }

$result = Invoke-ScoopFontCommand @('install', 'nerd-fonts/First-NF-Mono')
Assert-True (-not $result.Success -and $result.Locked) 'A non-terminating sharing violation with exit code 0 must be detected.'

$script:commands = @()
$script:mode = 'lock'
Install-NerdFonts
Assert-True (($script:cacheActions -join ',') -eq 'StopAndClear,Start') 'FontCache must be restarted after recovery.'
Assert-True ('uninstall First-NF-Mono' -in $script:commands) 'The failed installed font must be uninstalled.'
Assert-True ('uninstall Other-NF' -in $script:commands) 'Other installed nerd-fonts must be uninstalled.'
Assert-True ('uninstall Unrelated' -notin $script:commands) 'Unrelated Scoop packages must not be uninstalled.'
Assert-True ('install nerd-fonts/Other-NF' -in $script:commands) 'Removed fonts must be reinstalled.'
Assert-True ('install nerd-fonts/Second-NF-Mono' -in $script:commands) 'Installation must continue after recovery.'

$script:commands = @()
$script:cacheActions = @()
$script:mode = 'recovered'
function Read-Host { ' sim ' }
$manualResult = @(Repair-ScoopFonts)
Assert-True ($manualResult.Count -eq 2) 'Manual recovery must restore the installed fonts without a failed-font argument.'
Assert-True ('install nerd-fonts/' -notin $script:commands) 'Manual recovery must not install an empty package name.'
Assert-True (($script:cacheActions -join ',') -eq 'StopAndClear,Start') 'Manual recovery must restore the service.'
function Read-Host { 'S' }

$script:commands = @()
$script:cacheActions = @()
$script:mode = 'mismatch'
Install-NerdFonts
Assert-True ('uninstall First-NF-Mono' -in $script:commands) 'An earlier incomplete installation must trigger recovery.'

$script:cacheActions = @()
$script:mode = 'global'
try { Repair-ScoopFonts 'First-NF-Mono'; throw 'Expected global font rejection.' } catch {
    Assert-True ($_.ToString() -match 'fontes globais') 'Global fonts must be explicitly reported.'
}
Assert-True ($script:cacheActions.Count -eq 0) 'Global font detection must not modify FontCache.'

$script:commands = @()
$script:cacheActions = @()
$script:mode = 'unrelated'
try { Install-NerdFonts; throw 'Expected failure.' } catch {
    Assert-True ($_.ToString() -match 'Falha ao instalar:') 'Unrelated failures must be reported.'
}
Assert-True ($script:cacheActions.Count -eq 0) 'Unrelated errors must not clear the font cache.'

$script:commands = @()
$script:cacheActions = @()
$script:mode = 'no-mono'
try { Install-NerdFonts; throw 'Expected missing font failure.' } catch {
    Assert-True ($_.ToString() -match 'Falha ao instalar: First-NF-Mono') 'Missing Mono files must be reported as a failed package.'
}
Assert-True ('install nerd-fonts/Second-NF-Mono' -in $script:commands) 'A package without Mono files must not prevent later installations.'
Assert-True ($script:cacheActions.Count -eq 0) 'A package without Mono files must not trigger cache recovery.'

$script:commands = @()
$script:cacheActions = @()
$script:mode = 'uninstall-error'
try { Repair-ScoopFonts 'First-NF-Mono'; throw 'Expected recovery failure.' } catch {
    Assert-True ($_.ToString() -match 'Recuperacao incompleta') 'Uninstall failure must be reported.'
}
Assert-True (($script:cacheActions -join ',') -eq 'StopAndClear,Start') 'FontCache must be restarted after an uninstall failure.'
Assert-True ('install nerd-fonts/Other-NF' -in $script:commands) 'Other successfully removed fonts must still be restored.'
Assert-True ('install nerd-fonts/First-NF-Mono' -notin $script:commands) 'A font that could not be removed must not be reinstalled.'

$script:commands = @()
$script:cacheActions = @()
$script:mode = 'cache-fail'
$script:capturedError = $null
$warnings = @(& {
    try { Repair-ScoopFonts 'First-NF-Mono' } catch { $script:capturedError = $_ }
} 3>&1)
Assert-True ($script:capturedError.ToString() -match 'Cache cleanup failed') 'The original cache failure must not be masked by a restart failure.'
Assert-True (($warnings -join ' ') -match 'Service restart failed') 'The restart failure must also be reported.'
Assert-True (($script:cacheActions -join ',') -eq 'StopAndClear,Start') 'A failed cache cleanup must still attempt to restore the service.'
Assert-True (-not ($script:commands | Where-Object { $_ -like 'uninstall *' })) 'A cache cleanup failure must not uninstall fonts.'

$script:cacheActions = @()
function Read-Host { 'N' }
try { Repair-ScoopFonts 'First-NF-Mono'; throw 'Expected cancellation.' } catch {
    Assert-True ($_.ToString() -match 'cancelada') 'Cancellation must be reported.'
}
Assert-True ($script:cacheActions.Count -eq 0) 'Cancellation must not change FontCache.'

Write-Output 'All install-NerdFonts regression tests passed.'
