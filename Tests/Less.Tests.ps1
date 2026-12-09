$ErrorActionPreference = 'Stop'
$scriptPath = Join-Path (Split-Path $PSScriptRoot -Parent) 'Less.ps1'
. $scriptPath

function Assert-Equal {
    param([string] $Name, $Actual, $Expected)
    if ($Actual -cne $Expected) {
        throw "${Name}: esperado '$Expected', recebido '$Actual'."
    }
}

$testRoot = Join-Path ([System.IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString())
$drive = 'LessTest' + [guid]::NewGuid().ToString('N')
$pushed = $false
$driveCreated = $false
try {
    $null = New-Item -ItemType Directory -Path $testRoot
    $file = Join-Path $testRoot 'nome[1].txt'
    [System.IO.File]::WriteAllText($file, "Primeira`nsegunda`n", [System.Text.UnicodeEncoding]::new($false, $true))
    Push-Location -LiteralPath $testRoot
    $pushed = $true
    $lines = Read-LessFile '.\nome[1].txt' 'UTF8'
    Assert-Equal 'BOM e caminho literal' ($lines -join '|') 'Primeira|segunda'
    $null = New-PSDrive -Name $drive -PSProvider FileSystem -Root $testRoot
    $driveCreated = $true
    Assert-Equal 'PSDrive' ((Read-LessFile "${drive}:\nome[1].txt" 'UTF8') -join '|') 'Primeira|segunda'
    $emptyFile = Join-Path $testRoot 'vazio.txt'
    [System.IO.File]::WriteAllText($emptyFile, '')
    Assert-Equal 'arquivo vazio' (Read-LessFile $emptyFile 'UTF8').Count 0
    $failed = $false
    try { Read-LessFile $testRoot 'UTF8' } catch { $failed = $true }
    Assert-Equal 'diretorio recusado' $failed $true
    $failed = $false
    try { Read-LessFile (Join-Path $testRoot 'ausente.txt') 'UTF8' } catch { $failed = $true }
    Assert-Equal 'arquivo ausente' $failed $true

    Assert-Equal 'controles e tabs' (ConvertTo-LessSafeText "a`t$([char]27)[31m$([char]0x9b)") 'a   ?[31m?'
    $wide = [string][char]0x754c
    if ($Host.UI.RawUI.LengthInBufferCells($wide) -eq 2) {
        Assert-Equal 'tab apos caractere largo' (ConvertTo-LessSafeText "$wide`tX") "$wide  X"
        Assert-Equal 'recorte de caractere largo' (Get-LessSlice "${wide}x" 1 2) ' x'
        Assert-Equal 'quebra de caractere largo' ((Split-LessCells "a${wide}b" 2) -join '|') "a|$wide|b"
    }
    Assert-Equal 'quebra' ((Split-LessCells 'abcdefgh' 3) -join '|') 'abc|def|gh'
    Assert-Equal 'linha vazia' (Split-LessCells '' 3).Count 1
    Assert-Equal 'recorte' (Get-LessSlice 'abcdefgh' 2 3) 'cde'
    $rows = New-LessRows @('abcde', '', 'xy') 3 $true 4
    Assert-Equal 'linhas visuais' (($rows | ForEach-Object { "$($_.Line):$($_.Text):$($_.First)" }) -join '|') '0:abc:True|0:de:False|1::True|2:xy:True'
    Assert-Equal 'ir para linha' (Get-LessRowForLine $rows 2) 3
    $rows = New-LessRows @('abcde') 3 $false 4
    Assert-Equal 'sem quebra' $rows[0].Text 'abcde'
    $searchLines = @('Alfa', 'beta', 'BETA')
    Assert-Equal 'busca ignora caixa' (Find-LessLine $searchLines 'beta' 0 1 $false) 1
    Assert-Equal 'busca sensivel e circular' (Find-LessLine $searchLines 'BETA' 2 1 $true) 2
    Assert-Equal 'busca anterior' (Find-LessLine $searchLines 'beta' 0 -1 $false) 2
    Assert-Equal 'busca sem resultado' (Find-LessLine $searchLines 'xyz' 0 1 $false) -1
    Assert-Equal 'busca em arquivo vazio' (Find-LessLine @() 'xyz' -1 1 $false) -1

    $frame = New-LessFrame 5
    Assert-Equal 'quadro superior' $frame.Top (([string][char]0x2554) + ([string][char]0x2550 * 3) + [char]0x2557)
    Assert-Equal 'quadro inferior' $frame.Bottom (([string][char]0x255A) + ([string][char]0x2550 * 3) + [char]0x255D)
    Assert-Equal 'quadro vertical' $frame.Vertical ([string][char]0x2551)
    Assert-Equal 'cor circular' (Get-NextLessColor 15 4) 0
    Assert-Equal 'evitar cor identica ao fundo' (Get-NextLessColor 3 4) 5
    Assert-Equal 'evitar cor realcada identica ao fundo' (Get-NextLessColor 6 15 7) 8
    $theme = @{ BorderForeground = 14 }
    $esc = [char]27
    $normal = Get-LessStyles $theme 7 4 $false 0 6
    $bold = Get-LessStyles $theme 7 4 $true 0 6
    Assert-Equal 'negrito e cor realcada' $bold.Body "$esc[0;97;44;1m"
    Assert-Equal 'negrito desativado' $normal.Body "$esc[0;37;44m"
    Assert-Equal 'negrito nao altera barras' $bold.Bar $normal.Bar
    $foregroundChange = Get-LessStyles $theme (Get-NextLessColor 7 4) 4 $false 0 6
    $backgroundChange = Get-LessStyles $theme 7 (Get-NextLessColor 4 7) $false 0 6
    Assert-Equal 'letra nao altera barra' $foregroundChange.Bar $normal.Bar
    Assert-Equal 'letra preserva fundo' $foregroundChange.Body "$esc[0;90;44m"
    Assert-Equal 'fundo nao altera barra' $backgroundChange.Bar $normal.Bar
    Assert-Equal 'fundo preserva letra' $backgroundChange.Body "$esc[0;37;45m"
    Assert-Equal 'quadro acompanha fundo' $backgroundChange.Border "$esc[0;96;45m"
    $boldBackgroundChange = Get-LessStyles $theme 7 5 $true 0 6
    Assert-Equal 'fundo preserva letra realcada' $boldBackgroundChange.Body "$esc[0;97;45;1m"
    Assert-Equal 'fundo preserva barra com negrito' $boldBackgroundChange.Bar $bold.Bar
    $reversed = Get-LessStyles $theme 4 7 $false 6 0
    $reversedForeground = Get-LessStyles $theme (Get-NextLessColor 4 7) 7 $false 6 0
    Assert-Equal 'letra no modo invertido preserva barra' $reversedForeground.Bar $reversed.Bar
    Assert-Equal 'letra no modo invertido preserva fundo' $reversedForeground.Body "$esc[0;35;47m"
    Assert-Equal 'quadro visivel sobre sua cor' (Get-LessStyles $theme 7 14 $false 0 6).Border "$esc[0;30;106m"
    $barText = Get-LessStyles $theme 7 4 $false (Get-NextLessColor 0 6) 6
    $barBackground = Get-LessStyles $theme 7 4 $false 0 (Get-NextLessColor 6 0)
    Assert-Equal 'cor das barras preserva texto' $barText.Body $normal.Body
    Assert-Equal 'letra das barras' $barText.Bar "$esc[0;31;46m"
    Assert-Equal 'fundo das barras' $barBackground.Bar "$esc[0;30;47m"
    Assert-Equal 'fundo das barras preserva texto' $barBackground.Body $normal.Body

    $settingsFile = Join-Path $testRoot 'config\settings.json'
    $settings = [ordered]@{
        Version = 1; ThemeIndex = 2; Foreground = 7; Background = 4
        BarForeground = 3; BarBackground = 6; Wrap = $false; Numbers = $true
        TabSize = 8; WidthLimit = 40; Reverse = $false; Bold = $false; CaseSensitive = $true
    }
    Assert-Equal 'sem preferencias salvas' (Read-LessSettings $settingsFile) $null
    Save-LessSettings $settingsFile $settings
    $loaded = Read-LessSettings $settingsFile
    Assert-Equal 'salvar cores das barras' $loaded.BarForeground 3
    Assert-Equal 'salvar busca sensivel' $loaded.CaseSensitive $true
    Assert-Equal 'salvar quebra' $loaded.Wrap $false
    $settings.BarForeground = 5
    Save-LessSettings $settingsFile $settings
    Assert-Equal 'atualizar preferencias' (Read-LessSettings $settingsFile).BarForeground 5
    $settings.Background = 7
    Save-LessSettings $settingsFile $settings
    $failed = $false
    try { Read-LessSettings $settingsFile } catch { $failed = $true }
    Assert-Equal 'preferencias invalidas recusadas' $failed $true
    $failed = $false
    try { Read-LessSettings (Split-Path $settingsFile) } catch { $failed = $true }
    Assert-Equal 'diretorio no caminho das preferencias' $failed $true

    if ($env:LESS_TEST_PDF -eq '1') {
        $pdfSource = Join-Path $testRoot 'pdf.txt'
        $pdfLines = @('PDF TEST START', ('0123456789' * 40), (' ' * 200), 'AFTER SPACES', ([string][char]0x00e7 + 'unicode'), ("CJK " + [char]0x754c)) +
            @(1..150 | ForEach-Object { "PDF LINE $_" }) + @('PDF TEST END')
        [System.IO.File]::WriteAllLines($pdfSource, $pdfLines)
        $existing = "$pdfSource.pdf"
        [System.IO.File]::WriteAllText($existing, 'preservado')
        $pdfModule = New-Module -ArgumentList $scriptPath -ScriptBlock {
            param($path)
            . $path
            Export-ModuleMember -Function Export-LessPdf
        }
        $safeTextFunction = ${function:ConvertTo-LessSafeText}
        try {
            function ConvertTo-LessSafeText { throw 'O callback nao deve depender de uma funcao externa ao script.' }
            $pdfFile = & $pdfModule {
                param($path, $lines)
                Export-LessPdf $path $lines 4
            } $pdfSource $pdfLines
        }
        finally {
            ${function:ConvertTo-LessSafeText} = $safeTextFunction
        }
        Assert-Equal 'nome PDF sem sobrescrita' $pdfFile "$pdfSource-1.pdf"
        Assert-Equal 'PDF existente preservado' ([System.IO.File]::ReadAllText($existing)) 'preservado'
        $python = 'import sys, fitz; d=fitz.open(sys.argv[1]); t="".join(p.get_text() for p in d); assert len(d)>1 and "PDF TEST START" in t and "PDF TEST END" in t and "PDF LINE 150" in t and "AFTER SPACES" in t and "\u00e7unicode" in t and "\u754c" in t and t.replace("\n","").count("0123456789") == 40, repr(t)'
        $python | & python - $pdfFile
        if ($LASTEXITCODE -ne 0) { throw 'Falha ao validar conteudo e paginacao do PDF.' }
        $emptyPdf = Export-LessPdf $emptyFile @() 4
        'import sys, fitz; d=fitz.open(sys.argv[1]); assert len(d) == 1' | & python - $emptyPdf
        if ($LASTEXITCODE -ne 0) { throw 'Falha ao validar PDF de arquivo vazio.' }
    }
    $failed = $false
    try { & $scriptPath $file } catch { $failed = $_.Exception.Message -match 'terminal interativo' }
    Assert-Equal 'console redirecionado recusado' $failed $true

    Write-Output 'Todos os testes do LESS passaram.'
}
finally {
    if ($pushed) { Pop-Location }
    if ($driveCreated) { Remove-PSDrive -Name $drive }
    if (Test-Path -LiteralPath $testRoot) { Remove-Item -LiteralPath $testRoot -Recurse -Force }
}
