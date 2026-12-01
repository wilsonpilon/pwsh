#Requires -Version 5.1

function Install-Starship {
    if (Get-Command starship -ErrorAction SilentlyContinue) { return }

    if (Get-Command scoop -ErrorAction SilentlyContinue) {
        Write-Host 'Instalando Starship pelo Scoop...' -ForegroundColor Cyan
        $ErrorActionPreference = 'Continue'
        $output = @(& scoop install starship 2>&1)
        $exitCode = $LASTEXITCODE
        foreach ($item in $output) { Write-Host $item }
        if ($exitCode -ne 0 -or @($output | Where-Object { $_ -is [System.Management.Automation.ErrorRecord] }).Count -gt 0) {
            throw 'Falha ao instalar o Starship pelo Scoop.'
        }
    } elseif (Get-Command winget -ErrorAction SilentlyContinue) {
        Write-Host 'Instalando Starship pelo Winget...' -ForegroundColor Cyan
        & winget install --id Starship.Starship --exact --accept-package-agreements --accept-source-agreements
        if ($LASTEXITCODE -ne 0) { throw "Falha ao instalar o Starship pelo Winget (codigo $LASTEXITCODE)." }
    } else {
        throw 'Instale o Scoop ou o Winget antes de executar este script.'
    }

    foreach ($scope in @('Machine', 'User')) {
        $scopePath = [Environment]::GetEnvironmentVariable('Path', $scope)
        foreach ($directory in @($scopePath -split ';' | Where-Object { $_ })) {
            if ($directory -notin ($env:PATH -split ';')) { $env:PATH += ";$directory" }
        }
    }
    if (-not (Get-Command starship -ErrorAction SilentlyContinue)) {
        throw 'O Starship foi instalado, mas nao foi encontrado no PATH. Abra um novo terminal e execute novamente.'
    }
}

function Get-StarshipPresets {
    $presets = @(& starship preset --list | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
    if ($LASTEXITCODE -ne 0) { throw 'Nao foi possivel listar os presets do Starship.' }
    if ($presets.Count -eq 0 -or 'tokyo-night' -notin $presets -or
        @($presets | Where-Object { $_ -notmatch '^[a-z0-9]+(?:-[a-z0-9]+)*$' }).Count -gt 0) {
        throw 'A lista de presets do Starship e invalida ou nao contem tokyo-night.'
    }
    return $presets
}

function Save-StarshipPresets {
    param([string[]] $Presets, [string] $Directory)

    $null = New-Item -ItemType Directory -Path $Directory -Force -ErrorAction Stop
    foreach ($preset in $Presets) {
        $destination = Join-Path $Directory "$preset.toml"
        if (Test-Path -LiteralPath $destination -PathType Leaf) {
            if ((Get-Item -LiteralPath $destination -ErrorAction Stop).Length -eq 0) {
                throw "O preset local $destination esta vazio. Corrija ou remova esse arquivo e tente novamente."
            }
            continue
        }
        $temporary = Join-Path $Directory (".{0}-{1}.tmp" -f $preset, [guid]::NewGuid().ToString('N'))
        try {
            & starship preset $preset --output $temporary
            if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $temporary -PathType Leaf)) {
                throw "Falha ao salvar o preset $preset."
            }
            if ((Get-Item -LiteralPath $temporary -ErrorAction Stop).Length -eq 0) {
                throw "O preset $preset foi gerado vazio."
            }
            Move-Item -LiteralPath $temporary -Destination $destination -ErrorAction Stop
        }
        finally {
            if (Test-Path -LiteralPath $temporary) { Remove-Item -LiteralPath $temporary -Force -ErrorAction Stop }
        }
    }
}

function Select-StarshipPreset {
    param([string[]] $Presets)

    Write-Host "`nPresets disponiveis:" -ForegroundColor Cyan
    for ($i = 0; $i -lt $Presets.Count; $i++) {
        $suffix = if ($Presets[$i] -eq 'tokyo-night') { ' (padrao)' } else { '' }
        Write-Host ('  {0,2}. {1}{2}' -f ($i + 1), $Presets[$i], $suffix)
    }
    while ($true) {
        $choice = ([string](Read-Host 'Numero do preset [Enter: Tokyo Night; Q: cancelar]')).Trim()
        if ($choice -eq '') { return 'tokyo-night' }
        if ($choice -match '^[Qq]$') { return $null }
        $number = 0
        if ([int]::TryParse($choice, [ref] $number) -and $number -ge 1 -and $number -le $Presets.Count) {
            return $Presets[$number - 1]
        }
        Write-Warning 'Escolha um numero da lista ou Q para cancelar.'
    }
}

function Backup-StarshipFile {
    param([string] $Path)

    $backup = '{0}.backup-{1}-{2}' -f $Path, (Get-Date -Format 'yyyyMMdd-HHmmss'), [guid]::NewGuid().ToString('N')
    Copy-Item -LiteralPath $Path -Destination $backup -ErrorAction Stop
    Write-Host "Backup criado: $backup" -ForegroundColor Yellow
}

function Read-StarshipProfile {
    param([string] $Path)

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        return [PSCustomObject]@{ Text = ''; Encoding = [System.Text.UTF8Encoding]::new($false) }
    }
    $reader = [System.IO.StreamReader]::new($Path, [System.Text.UTF8Encoding]::new($false, $true), $true)
    try {
        $text = $reader.ReadToEnd()
        return [PSCustomObject]@{ Text = $text; Encoding = $reader.CurrentEncoding }
    }
    finally { $reader.Dispose() }
}

function Get-StarshipInitCommands {
    param([string] $Text, [string] $Path)

    $tokens = $null
    $parseErrors = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseInput($Text, [ref] $tokens, [ref] $parseErrors)
    if ($parseErrors.Count -gt 0) {
        throw "O perfil $Path contem erros de sintaxe. Corrija-os antes de configurar o Starship: $($parseErrors[0].Message)"
    }
    return @($ast.FindAll({
        param($node)
        $node -is [System.Management.Automation.Language.CommandAst] -and
        $node.GetCommandName() -in @('starship', 'starship.exe') -and
        $node.CommandElements.Count -ge 3 -and
        $node.CommandElements[1].Extent.Text -ieq 'init' -and
        $node.CommandElements[2].Extent.Text -ieq 'powershell'
    }, $true))
}

function Set-StarshipProfile {
    param([string] $AllHostsPath)

    $directory = Split-Path -Parent $AllHostsPath
    $null = New-Item -ItemType Directory -Path $directory -Force -ErrorAction Stop
    $common = Read-StarshipProfile $AllHostsPath
    $simpleInit = '(?im)^[ \t]*(?:Invoke-Expression[ \t]*\([ \t]*&[ \t]*starship(?:\.exe)?[ \t]+init[ \t]+powershell[ \t]*\)|starship(?:\.exe)?[ \t]+init[ \t]+powershell[ \t]*\|[ \t]*Invoke-Expression)[ \t]*(?:\r?\n|$)'
    $hasInit = @(Get-StarshipInitCommands $common.Text $AllHostsPath).Count -gt 0
    $migrations = @()
    foreach ($profileFile in @(Get-ChildItem -LiteralPath $directory -Filter 'Microsoft.*_profile.ps1' -File -ErrorAction Stop)) {
        $profileData = Read-StarshipProfile $profileFile.FullName
        $commands = @(Get-StarshipInitCommands $profileData.Text $profileFile.FullName)
        $matches = [regex]::Matches($profileData.Text, $simpleInit)
        $updated = $profileData.Text
        $migratedCount = 0
        for ($i = $matches.Count - 1; $i -ge 0; $i--) {
            $match = $matches[$i]
            if (@($commands | Where-Object {
                $_.Extent.StartOffset -ge $match.Index -and $_.Extent.EndOffset -le ($match.Index + $match.Length)
            }).Count -gt 0) {
                $updated = $updated.Remove($match.Index, $match.Length)
                $migratedCount++
            }
        }
        if ($updated -cne $profileData.Text) {
            $migrations += [PSCustomObject]@{ Path = $profileFile.FullName; Text = $updated; Encoding = $profileData.Encoding }
        }
        if ($commands.Count -gt $migratedCount) {
            Write-Warning "Inicializacao personalizada mantida em $($profileFile.FullName); confira se nao inicializa o Starship duas vezes."
        }
        if ($profileData.Text -match '(?im)^[ \t]*(?![ \t]*#).*?\boh-my-posh(?:\.exe)?[ \t]+init\b') {
            Write-Warning "O perfil $($profileFile.FullName) inicializa o Oh My Posh depois do perfil compartilhado; ele pode substituir o prompt do Starship."
        }
    }

    if (-not $hasInit) {
        $block = @'
# >>> Get-Starship >>>
if (Get-Command starship -ErrorAction SilentlyContinue) {
    Invoke-Expression (& starship init powershell | Out-String)
} else {
    Write-Warning 'Starship nao encontrado no PATH.'
}
# <<< Get-Starship <<<
'@
        $separator = if ($common.Text.Length -gt 0 -and -not $common.Text.EndsWith("`n")) { "`r`n" } else { '' }
        if (Test-Path -LiteralPath $AllHostsPath -PathType Leaf) { Backup-StarshipFile $AllHostsPath }
        [System.IO.File]::WriteAllText($AllHostsPath, ($common.Text + $separator + $block + "`r`n"), $common.Encoding)
    }
    foreach ($migration in $migrations) {
        Backup-StarshipFile $migration.Path
        [System.IO.File]::WriteAllText($migration.Path, $migration.Text, $migration.Encoding)
    }
}

function Set-StarshipPreset {
    param([string] $PresetPath, [string] $ConfigPath)

    $directory = Split-Path -Parent $ConfigPath
    $null = New-Item -ItemType Directory -Path $directory -Force -ErrorAction Stop
    if (Test-Path -LiteralPath $ConfigPath -PathType Leaf) {
        if ((Get-FileHash -LiteralPath $PresetPath -ErrorAction Stop).Hash -eq
            (Get-FileHash -LiteralPath $ConfigPath -ErrorAction Stop).Hash) { return }
        Backup-StarshipFile $ConfigPath
    }
    Copy-Item -LiteralPath $PresetPath -Destination $ConfigPath -Force -ErrorAction Stop
}

function Start-StarshipSetup {
    Install-Starship
    $presets = @(Get-StarshipPresets)
    $presetDirectory = Join-Path $HOME '.config\starship-presets'
    Save-StarshipPresets $presets $presetDirectory
    $selected = Select-StarshipPreset $presets
    if (-not $selected) {
        Write-Host 'Selecao cancelada; perfil e configuracao ativa nao foram alterados.' -ForegroundColor Yellow
        return
    }

    $config = if ($env:STARSHIP_CONFIG) { $env:STARSHIP_CONFIG } else { Join-Path $HOME '.config\starship.toml' }
    if (-not [System.IO.Path]::IsPathRooted($config)) {
        throw 'STARSHIP_CONFIG deve conter um caminho absoluto. Corrija a variavel e execute novamente.'
    }
    Set-StarshipPreset (Join-Path $presetDirectory "$selected.toml") $config
    Set-StarshipProfile $PROFILE.CurrentUserAllHosts
    Write-Host "Preset aplicado: $selected" -ForegroundColor Green
    Write-Host 'Abra um novo PowerShell para carregar o perfil. Para simbolos, selecione uma Nerd Font no terminal.' -ForegroundColor Cyan
}

if ($MyInvocation.InvocationName -ne '.') {
    try {
        Start-StarshipSetup
    }
    catch {
        Write-Error $_ -ErrorAction Continue
        exit 1
    }
}
