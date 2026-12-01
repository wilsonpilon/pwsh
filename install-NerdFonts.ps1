[CmdletBinding(DefaultParameterSetName = 'Install')]
param(
    [Parameter(ParameterSetName = 'Repair')]
    [switch] $Repair,

    [Parameter(ParameterSetName = 'Cache')]
    [ValidateSet('StopAndClear', 'Start')]
    [string] $FontCacheAction,

    [Parameter(ParameterSetName = 'Cache')]
    [string] $ErrorFile
)

function Invoke-FontCacheAction {
    param([string] $Action)

    $ErrorActionPreference = 'Stop'
    if ($Action -eq 'Start') {
        Start-Service -Name FontCache
        return
    }

    $service = Get-Service -Name FontCache
    $runningDependents = @($service.DependentServices | Where-Object { $_.Status -ne 'Stopped' })
    if ($runningDependents.Count -gt 0) {
        throw "Servicos dependentes em execucao: $($runningDependents.Name -join ', '). Pare-os manualmente antes de tentar novamente."
    }
    if ($service.Status -ne 'Stopped') {
        Stop-Service -Name FontCache -Force
        $service.WaitForStatus('Stopped', [TimeSpan]::FromSeconds(30))
    }

    $localService = Join-Path $env:windir 'ServiceProfiles\LocalService\AppData\Local'
    Get-ChildItem -LiteralPath $localService -Filter 'FontCache*.dat' -File -Force |
        Remove-Item -Force
    $cacheDirs = @(Get-ChildItem -LiteralPath $localService -Filter 'FontCache' -Directory -Force)
    foreach ($cacheDir in $cacheDirs) {
        Get-ChildItem -LiteralPath $cacheDir.FullName -File -Force -Recurse | Remove-Item -Force
    }
    Get-ChildItem -LiteralPath (Join-Path $env:windir 'System32') -Filter 'FNTCACHE.DAT' -File -Force |
        Remove-Item -Force
}

function Invoke-ElevatedFontCacheAction {
    param([string] $Action)

    $shell = (Get-Process -Id $PID).Path
    $errorPath = [System.IO.Path]::GetTempFileName()
    try {
        $arguments = '-NoProfile -ExecutionPolicy Bypass -File "{0}" -FontCacheAction {1} -ErrorFile "{2}"' -f $PSCommandPath, $Action, $errorPath
        $process = Start-Process -FilePath $shell -ArgumentList $arguments -Verb RunAs -Wait -PassThru -ErrorAction Stop
        if ($process.ExitCode -ne 0) {
            $details = [System.IO.File]::ReadAllText($errorPath).Trim()
            if (-not $details) { $details = 'O processo elevado nao forneceu detalhes.' }
            throw "A operacao administrativa $Action falhou (codigo $($process.ExitCode)): $details"
        }
    }
    finally {
        Remove-Item -LiteralPath $errorPath -Force -ErrorAction Stop
    }
}

function Test-FontLockError {
    param([System.Management.Automation.ErrorRecord] $ErrorRecord)

    $exception = $ErrorRecord.Exception
    while ($exception) {
        if ($exception.HResult -in @(-2147024864, -2147024863)) { return $true }
        $exception = $exception.InnerException
    }
    return ($ErrorRecord.ToString() -match 'being used by another process|usado por outro processo|em uso por outro processo')
}

function Invoke-ScoopFontCommand {
    param([string[]] $ScoopArguments)

    $ErrorActionPreference = 'Continue'
    $output = @(& scoop @ScoopArguments 2>&1)
    $exitCode = $LASTEXITCODE
    $hasError = $false
    $locked = $false
    foreach ($item in $output) {
        if ($item -is [System.Management.Automation.ErrorRecord]) {
            $hasError = $true
            if (Test-FontLockError $item) { $locked = $true }
        }
        Write-Host $item
    }
    return [PSCustomObject]@{ Success = ($exitCode -eq 0 -and -not $hasError); Locked = $locked }
}

function Test-ScoopMonoFont {
    param([string] $Font)

    $scoopDir = if ($env:SCOOP) { $env:SCOOP } else { Join-Path $env:USERPROFILE 'scoop' }
    $current = Join-Path $scoopDir "apps\$Font\current"
    if (-not (Test-Path -LiteralPath $current)) {
        throw "Nao foi possivel verificar $Font em $current. Verifique se a fonte foi instalada globalmente."
    }
    $files = @(Get-ChildItem -LiteralPath $current -Filter '*NerdFontMono-*' -File -ErrorAction Stop)
    if ($files.Count -eq 0) {
        throw "O pacote $Font nao contem arquivos NerdFontMono-* em $current. O instalador do Scoop pode ter concluido sem instalar nenhuma fonte; verifique o pacote e seu manifesto."
    }
    $fontDir = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Fonts'
    $registry = 'HKCU:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts'
    $registeredFonts = Get-ItemProperty -LiteralPath $registry -ErrorAction Stop
    foreach ($file in $files) {
        $installedFile = Join-Path $fontDir $file.Name
        $propertyName = $file.Name.Replace($file.Extension, ' (TrueType)')
        $property = $registeredFonts.PSObject.Properties[$propertyName]
        if (-not (Test-Path -LiteralPath $installedFile) -or
            -not $property -or $property.Value -ine $installedFile) {
            return $false
        }
        try {
            if ((Get-FileHash -LiteralPath $file.FullName -ErrorAction Stop).Hash -ne
                (Get-FileHash -LiteralPath $installedFile -ErrorAction Stop).Hash) {
                return $false
            }
        }
        catch {
            if (Test-FontLockError $_) { return $false }
            throw
        }
    }
    return $true
}

function Repair-ScoopFonts {
    param([string] $FailedFont)

    $list = @(scoop list)
    if ($LASTEXITCODE -ne 0) {
        throw 'Nao foi possivel listar os pacotes instalados pelo Scoop.'
    }
    $fonts = @($list | Where-Object {
        $_.Source -eq 'nerd-fonts' -or ($_.Name -eq $FailedFont -and $_.Info -eq 'Install failed')
    })
    if (@($fonts | Where-Object { $_.Info -match 'Global install' }).Count -gt 0) {
        throw 'Existem fontes globais do Scoop. Remova e reinstale essas fontes manualmente antes de tentar a recuperacao automatica.'
    }

    Write-Host "A recuperacao desinstalara e reinstalara $($fonts.Count) fontes do bucket nerd-fonts do usuario atual." -ForegroundColor Yellow
    Write-Host 'Ela parara o servico FontCache do Windows e apagara seus arquivos de cache para todos os usuarios. Pode ser solicitada autorizacao de administrador para parar e reiniciar o servico.' -ForegroundColor Yellow
    if (([string](Read-Host 'Digite S e pressione Enter para continuar (S/N)')).Trim() -notmatch '^(S|Sim)$') {
        throw 'Recuperacao cancelada. Nenhuma fonte foi removida.'
    }

    $wasRunning = (Get-Service -Name FontCache -ErrorAction Stop).Status -ne 'Stopped'
    $restored = @()
    $failed = @()
    $repairError = $null
    try {
        Invoke-ElevatedFontCacheAction 'StopAndClear'
        foreach ($font in $fonts) {
            Write-Host "Desinstalando $($font.Name)..." -ForegroundColor Cyan
            try {
                $result = Invoke-ScoopFontCommand @('uninstall', $font.Name)
            }
            catch {
                Write-Warning "Erro ao desinstalar $($font.Name): $_"
                $failed += $font.Name
                continue
            }
            if ($result.Success) {
                $restored += $font.Name
            } else {
                Write-Warning "Falha ao desinstalar $($font.Name); ela nao sera reinstalada automaticamente."
                $failed += $font.Name
            }
        }
        if ($FailedFont -and $FailedFont -notin $fonts.Name) {
            $restored += $FailedFont
        }
        foreach ($font in $restored) {
            Write-Host "Reinstalando $font..." -ForegroundColor Cyan
            try {
                $result = Invoke-ScoopFontCommand @('install', "nerd-fonts/$font")
                if ($result.Success -and $font -like '*NF-Mono' -and -not (Test-ScoopMonoFont $font)) {
                    $result.Success = $false
                }
            }
            catch {
                Write-Warning "Erro ao reinstalar ou verificar ${font}: $_"
                $failed += $font
                continue
            }
            if (-not $result.Success) {
                Write-Warning "Falha ao reinstalar $font. Feche os aplicativos que usam a fonte e tente novamente."
                $failed += $font
            }
        }
    }
    catch {
        $repairError = $_
    }
    finally {
        if ($wasRunning) {
            try {
                Invoke-ElevatedFontCacheAction 'Start'
            }
            catch {
                if (-not $repairError) { throw }
                Write-Warning "Falha adicional ao reiniciar o servico FontCache: $_"
            }
        }
    }
    if ($repairError) { throw $repairError }
    if ($failed.Count -gt 0) {
        throw "Recuperacao incompleta: $($failed -join ', '). Consulte os avisos acima para identificar a causa de cada falha."
    }
    return $restored
}

function Install-NerdFonts {
    if (-not (Get-Command scoop -ErrorAction SilentlyContinue)) {
        throw 'Scoop nao encontrado. Instale o Scoop antes de executar este script.'
    }
    $buckets = @(scoop bucket list)
    if ($LASTEXITCODE -ne 0) { throw 'Nao foi possivel listar os buckets do Scoop.' }
    if (-not ($buckets | Where-Object { $_.Name -eq 'nerd-fonts' })) {
        scoop bucket add nerd-fonts
        if ($LASTEXITCODE -ne 0) { throw 'Nao foi possivel adicionar o bucket nerd-fonts.' }
    }

    $packages = @(scoop search NF-Mono | Where-Object { $_.Source -eq 'nerd-fonts' -and $_.Name -like '*NF-Mono' } | Select-Object -ExpandProperty Name)
    if ($LASTEXITCODE -ne 0) { throw 'Nao foi possivel pesquisar as fontes no Scoop.' }
    if ($packages.Count -eq 0) { throw 'Nenhuma fonte NF-Mono foi encontrada no bucket nerd-fonts.' }

    $recoveryAttempted = $false
    $restored = @()
    $failed = @()
    foreach ($package in $packages) {
        if ($package -in $restored) { continue }
        $result = Invoke-ScoopFontCommand @('install', "nerd-fonts/$package")
        if ($result.Success) {
            try {
                if (-not (Test-ScoopMonoFont $package)) {
                    Write-Warning "A instalacao de $package esta incompleta ou difere dos arquivos do Scoop."
                    $result.Success = $false
                    $result.Locked = $true
                }
            }
            catch {
                Write-Warning "Erro ao verificar ${package}: $_"
                $failed += $package
                continue
            }
        }
        if ($result.Success) {
            Write-Host "Instalado com sucesso: $package"
        } elseif ($result.Locked -and -not $recoveryAttempted) {
            $recoveryAttempted = $true
            Write-Warning "A fonte $package esta bloqueada ou incompleta. O Scoop pode ter informado sucesso apesar do erro."
            $restored = @(Repair-ScoopFonts $package)
        } elseif ($result.Locked) {
            Write-Warning "A fonte $package continua em uso. Feche os aplicativos que a utilizam e tente novamente."
            $failed += $package
        } else {
            Write-Warning "Falha no Scoop para $package. Tentando Winget."
            if (Get-Command winget -ErrorAction SilentlyContinue) {
                & winget install $package
                if ($LASTEXITCODE -eq 0) {
                    Write-Host "Instalado com sucesso com Winget: $package"
                    continue
                }
            }
            Write-Warning "Falha ao instalar: $package"
            $failed += $package
        }
    }
    if ($failed.Count -gt 0) { throw "Falha ao instalar: $($failed -join ', ')" }
}

if ($MyInvocation.InvocationName -ne '.') {
    try {
        if ($FontCacheAction) {
            Invoke-FontCacheAction $FontCacheAction
        } elseif ($Repair) {
            $null = @(Repair-ScoopFonts)
            Write-Host 'Recuperacao das fontes concluida.'
        } else {
            Install-NerdFonts
        }
    }
    catch {
        $failure = $_
        if ($ErrorFile) {
            try {
                [System.IO.File]::WriteAllText($ErrorFile, $failure.ToString(), [System.Text.Encoding]::UTF8)
            }
            catch {
                Write-Error "Nao foi possivel registrar o erro administrativo: $_" -ErrorAction Continue
            }
        }
        Write-Error $failure -ErrorAction Continue
        exit 1
    }
}
