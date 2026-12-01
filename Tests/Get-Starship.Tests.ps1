$ErrorActionPreference = 'Stop'
. (Join-Path (Split-Path $PSScriptRoot -Parent) 'Get-Starship.ps1')

function Assert-True($condition, $message) {
    if (-not $condition) { throw $message }
}

$testRoot = Join-Path ([System.IO.Path]::GetTempPath()) ('starship-test-' + [guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $testRoot
try {
    $script:starshipCalls = @()
    function starship {
        $script:starshipCalls += ($args -join ' ')
        $global:LASTEXITCODE = 0
        if ($args[0] -eq 'preset' -and $args[1] -eq '--list') {
            return @('tokyo-night', 'plain-text-symbols', '')
        }
        if ($args[0] -eq 'preset' -and $args[2] -eq '--output') {
            [System.IO.File]::WriteAllText($args[3], "preset=$($args[1])")
        }
    }

    $presets = @(Get-StarshipPresets)
    Assert-True ($presets.Count -eq 2) 'Blank lines from the Starship preset list must be ignored.'
    $presetDirectory = Join-Path $testRoot 'presets'
    Save-StarshipPresets $presets $presetDirectory
    Assert-True (Test-Path -LiteralPath (Join-Path $presetDirectory 'tokyo-night.toml')) 'Tokyo Night must be saved locally.'
    Assert-True (Test-Path -LiteralPath (Join-Path $presetDirectory 'plain-text-symbols.toml')) 'Other presets must be saved locally.'
    $script:starshipCalls = @()
    Save-StarshipPresets $presets $presetDirectory
    Assert-True ($script:starshipCalls.Count -eq 0) 'Existing local presets must not be overwritten.'

    $script:answers = @('', '2', 'invalid', '1', 'q')
    function Read-Host {
        $answer = $script:answers[0]
        $script:answers = @($script:answers | Select-Object -Skip 1)
        return $answer
    }
    Assert-True ((Select-StarshipPreset $presets) -eq 'tokyo-night') 'Enter must select Tokyo Night.'
    Assert-True ((Select-StarshipPreset $presets) -eq 'plain-text-symbols') 'The chosen number must select its preset.'
    Assert-True ((Select-StarshipPreset $presets) -eq 'tokyo-night') 'Invalid input must prompt again.'
    Assert-True ($null -eq (Select-StarshipPreset $presets)) 'Q must cancel the selection.'

    $config = Join-Path $testRoot 'starship.toml'
    [System.IO.File]::WriteAllText($config, 'my existing config')
    Set-StarshipPreset (Join-Path $presetDirectory 'tokyo-night.toml') $config
    Assert-True ([System.IO.File]::ReadAllText($config) -eq 'preset=tokyo-night') 'The selected preset must become the active config.'
    $backups = @(Get-ChildItem -LiteralPath $testRoot -Filter 'starship.toml.backup-*')
    Assert-True ($backups.Count -eq 1 -and [System.IO.File]::ReadAllText($backups[0].FullName) -eq 'my existing config') 'The existing config must be backed up.'
    Set-StarshipPreset (Join-Path $presetDirectory 'tokyo-night.toml') $config
    Assert-True (@(Get-ChildItem -LiteralPath $testRoot -Filter 'starship.toml.backup-*').Count -eq 1) 'Applying the same preset twice must not create another backup.'

    $profileDir = Join-Path $testRoot 'PowerShell'
    $null = New-Item -ItemType Directory -Path $profileDir
    $common = Join-Path $profileDir 'profile.ps1'
    $hostProfile = Join-Path $profileDir 'Microsoft.PowerShell_profile.ps1'
    $hostText = "<#`r`nInvoke-Expression (&starship init powershell)`r`n#>`r`nInvoke-Expression (&starship init powershell)`r`n`$env:EDITOR = 'hx'`r`n"
    [System.IO.File]::WriteAllText($common, "# user settings`r`n", [System.Text.UTF8Encoding]::new($true))
    [System.IO.File]::WriteAllText($hostProfile, $hostText, [System.Text.UnicodeEncoding]::new($false, $true))
    Set-StarshipProfile $common
    $commonText = [System.IO.File]::ReadAllText($common)
    $remainingHostText = [System.IO.File]::ReadAllText($hostProfile)
    Assert-True ($commonText -match 'starship init powershell' -and $commonText -match '# user settings') 'The shared profile must preserve existing settings and initialize Starship.'
    Assert-True (([regex]::Matches($remainingHostText, 'starship init powershell')).Count -eq 1 -and $remainingHostText -match 'EDITOR') 'Only the active Starship initialization should move, preserving comments and settings.'
    Assert-True (([System.IO.File]::ReadAllBytes($hostProfile))[0] -eq 0xff) 'Profile encoding and BOM must be preserved.'
    $hostBackup = @(Get-ChildItem -LiteralPath $profileDir -Filter 'Microsoft.PowerShell_profile.ps1.backup-*')
    Assert-True ($hostBackup.Count -eq 1 -and [System.IO.File]::ReadAllText($hostBackup[0].FullName) -eq $hostText) 'The host profile must be backed up before migration.'
    Set-StarshipProfile $common
    Assert-True (@(Get-ChildItem -LiteralPath $profileDir -Filter '*.backup-*').Count -eq 2) 'Repeating setup must not create redundant profile backups.'
    Assert-True (([regex]::Matches([System.IO.File]::ReadAllText($common), 'starship init powershell')).Count -eq 1) 'The shared profile must not accumulate initializations.'

    $global:LASTEXITCODE = 0
    function starship { $global:LASTEXITCODE = 1 }
    try { Get-StarshipPresets; throw 'Expected preset listing failure.' } catch {
        Assert-True ($_.ToString() -match 'listar os presets') 'Preset listing failures must be reported.'
    }
    Write-Output 'All Get-Starship regression tests passed.'
}
finally {
    if (Test-Path -LiteralPath $testRoot) { Remove-Item -LiteralPath $testRoot -Recurse -Force }
}
