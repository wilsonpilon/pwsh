function Invoke-ScoopCommand {
    param([string[]] $ScoopArguments)

    $ErrorActionPreference = 'Continue'
    $global:LASTEXITCODE = 0
    $output = @(& scoop @ScoopArguments 2>&1)
    $exitCode = $LASTEXITCODE
    $errors = @($output | Where-Object { $_ -is [System.Management.Automation.ErrorRecord] })
    foreach ($errorRecord in $errors) {
        Write-Warning $errorRecord.ToString()
    }
    return [PSCustomObject]@{
        ExitCode = $exitCode
        HasErrors = $errors.Count -gt 0
        Output = @($output | Where-Object { $_ -isnot [System.Management.Automation.ErrorRecord] })
    }
}

function Initialize-ScoopPath {
    $scoopDir = if ($env:SCOOP) {
        $env:SCOOP
    } else {
        [Environment]::GetEnvironmentVariable('SCOOP', 'User')
    }
    if (-not $scoopDir) { $scoopDir = Join-Path $env:USERPROFILE 'scoop' }
    $shimDir = Join-Path $scoopDir 'shims'
    if ((Test-Path -LiteralPath (Join-Path $shimDir 'scoop.ps1') -PathType Leaf) -and
        $shimDir -notin ($env:PATH -split ';')) {
        $env:PATH = "$shimDir;$env:PATH"
    }
}

function Install-Scoop {
    $installer = Invoke-RestMethod -Uri 'https://get.scoop.sh' -ErrorAction Stop
    $installerPath = Join-Path ([System.IO.Path]::GetTempPath()) ("scoop-installer-{0}.ps1" -f [guid]::NewGuid().ToString('N'))
    $file = [System.IO.File]::Open($installerPath, [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::Write, [System.IO.FileShare]::None)
    try {
        $writer = [System.IO.StreamWriter]::new($file, [System.Text.Encoding]::UTF8)
        try {
            $writer.Write($installer)
        }
        finally {
            $writer.Dispose()
        }
        $shell = (Get-Process -Id $PID).Path
        & $shell -NoProfile -ExecutionPolicy Bypass -File $installerPath
        if ($LASTEXITCODE -ne 0) {
            throw "O instalador oficial do Scoop falhou (codigo $LASTEXITCODE)."
        }
    }
    finally {
        $file.Dispose()
        Remove-Item -LiteralPath $installerPath -Force -ErrorAction Stop
    }
}

function Install-AndUpdateScoop {
    $buckets = @('main', 'nerd-fonts', 'extras', 'games', 'java', 'nirsoft', 'nonportable', 'sysinternals', 'versions')

    Initialize-ScoopPath
    if (-not (Get-Command scoop -ErrorAction SilentlyContinue)) {
        Write-Host 'Instalando o Scoop pelo instalador oficial...' -ForegroundColor Cyan
        Install-Scoop
        Initialize-ScoopPath
        if (-not (Get-Command scoop -ErrorAction SilentlyContinue)) {
            throw 'Falha ao instalar o Scoop. Verifique a saida do instalador oficial.'
        }
    } else {
        Write-Host 'Scoop ja instalado.' -ForegroundColor Green
    }

    if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
        Write-Host 'Git nao encontrado; instalando pelo Scoop...' -ForegroundColor Cyan
        $result = Invoke-ScoopCommand @('install', 'git')
        $result.Output | ForEach-Object { Write-Host $_ }
        if ($result.ExitCode -ne 0 -or $result.HasErrors -or -not (Get-Command git -ErrorAction SilentlyContinue)) {
            throw 'Nao foi possivel instalar ou localizar o Git. Instale o Git e execute o script novamente.'
        }
    }

    $result = Invoke-ScoopCommand @('bucket', 'list')
    if ($result.HasErrors -or ($result.ExitCode -ne 0 -and $result.ExitCode -ne 2)) {
        throw 'Nao foi possivel listar os buckets do Scoop.'
    }
    $installedBuckets = @($result.Output | Where-Object { $_.Name } | ForEach-Object { $_.Name })
    $failedBuckets = @()
    foreach ($bucket in $buckets) {
        if ($bucket -in $installedBuckets) {
            Write-Host "Bucket ja instalado: $bucket" -ForegroundColor Green
            continue
        }
        Write-Host "Adicionando bucket: $bucket" -ForegroundColor Cyan
        $result = Invoke-ScoopCommand @('bucket', 'add', $bucket)
        $result.Output | ForEach-Object { Write-Host $_ }
        if ($result.ExitCode -ne 0 -or $result.HasErrors) {
            Write-Warning "Falha ao adicionar o bucket $bucket."
            $failedBuckets += $bucket
        }
    }

    Write-Host 'Atualizando o Scoop, os buckets e seus indices...' -ForegroundColor Cyan
    $result = Invoke-ScoopCommand @('update')
    $result.Output | ForEach-Object { Write-Host $_ }
    if ($result.ExitCode -ne 0 -or $result.HasErrors) {
        throw 'Falha ao atualizar o Scoop ou os buckets. Verifique as mensagens acima.'
    }
    if ($failedBuckets.Count -gt 0) {
        throw "Falha ao adicionar os buckets: $($failedBuckets -join ', ')."
    }
    Write-Host 'Scoop e buckets atualizados.' -ForegroundColor Green
}

if ($MyInvocation.InvocationName -ne '.') {
    try {
        Install-AndUpdateScoop
    }
    catch {
        Write-Error $_ -ErrorAction Continue
        exit 1
    }
}
