#Requires -Version 5.1
<#
.SYNOPSIS
    Visualizador de arquivos em tela cheia, somente leitura.
.EXAMPLE
    .\Less.ps1 .\arquivo.txt
.EXAMPLE
    .\Less.ps1 .\arquivo.log -Encoding Default
#>
[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [string] $Path,

    [ValidateSet('UTF8', 'Unicode', 'BigEndianUnicode', 'UTF32', 'Default')]
    [string] $Encoding = 'UTF8'
)

function Read-LessFile {
    param([string] $FilePath, [string] $FileEncoding)

    $item = Get-Item -LiteralPath $FilePath -Force -ErrorAction Stop
    if ($item.PSProvider.Name -ne 'FileSystem' -or $item.PSIsContainer) {
        throw "Informe um arquivo do sistema de arquivos: $FilePath"
    }
    $encodingObject = switch ($FileEncoding) {
        'Unicode' { [System.Text.Encoding]::Unicode }
        'BigEndianUnicode' { [System.Text.Encoding]::BigEndianUnicode }
        'UTF32' { [System.Text.Encoding]::UTF32 }
        'Default' { [System.Text.Encoding]::Default }
        default { [System.Text.Encoding]::UTF8 }
    }
    $reader = [System.IO.StreamReader]::new($item.FullName, $encodingObject, $true)
    $lines = [System.Collections.Generic.List[string]]::new()
    try {
        while ($null -ne ($line = $reader.ReadLine())) {
            $lines.Add($line)
        }
    }
    finally {
        $reader.Dispose()
    }
    return ,$lines.ToArray()
}

function ConvertTo-LessSafeText {
    param([AllowEmptyString()][string] $Text, [int] $TabSize = 4)

    $builder = [System.Text.StringBuilder]::new()
    $column = 0
    $elements = [System.Globalization.StringInfo]::GetTextElementEnumerator($Text)
    while ($elements.MoveNext()) {
        $element = $elements.GetTextElement()
        if ($element -eq "`t") {
            $count = $TabSize - ($column % $TabSize)
            [void]$builder.Append(' ' * $count)
            $column += $count
        }
        elseif ($element.Length -eq 1 -and [char]::IsControl($element[0])) {
            [void]$builder.Append('?')
            $column++
        }
        else {
            [void]$builder.Append($element)
            $column += $Host.UI.RawUI.LengthInBufferCells($element)
        }
    }
    return $builder.ToString()
}

function Split-LessCells {
    param([AllowEmptyString()][string] $Text, [int] $Width)

    $parts = [System.Collections.Generic.List[string]]::new()
    $builder = [System.Text.StringBuilder]::new()
    $used = 0
    $elements = [System.Globalization.StringInfo]::GetTextElementEnumerator($Text)
    while ($elements.MoveNext()) {
        $element = $elements.GetTextElement()
        $cells = $Host.UI.RawUI.LengthInBufferCells($element)
        if ($cells -gt $Width) { $element = '?'; $cells = 1 }
        if ($used + $cells -gt $Width) {
            $parts.Add($builder.ToString())
            [void]$builder.Clear()
            $used = 0
        }
        [void]$builder.Append($element)
        $used += $cells
    }
    if ($builder.Length -gt 0 -or $parts.Count -eq 0) {
        $parts.Add($builder.ToString())
    }
    return ,$parts.ToArray()
}

function Get-LessSlice {
    param([AllowEmptyString()][string] $Text, [int] $Start, [int] $Width)

    $builder = [System.Text.StringBuilder]::new()
    $position = 0
    $end = $Start + $Width
    $elements = [System.Globalization.StringInfo]::GetTextElementEnumerator($Text)
    while ($elements.MoveNext()) {
        $element = $elements.GetTextElement()
        $cells = $Host.UI.RawUI.LengthInBufferCells($element)
        if ($position -ge $end) { break }
        if ($position + $cells -gt $Start) {
            if ($position -lt $Start -or $position + $cells -gt $end) {
                $overlap = [Math]::Min($end, $position + $cells) - [Math]::Max($position, $Start)
                [void]$builder.Append(' ' * $overlap)
            }
            else {
                [void]$builder.Append($element)
            }
        }
        $position += $cells
    }
    return $builder.ToString()
}

function New-LessRows {
    param([string[]] $Lines, [int] $Width, [bool] $Wrap, [int] $TabSize)

    $rows = [System.Collections.Generic.List[object]]::new()
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        $text = ConvertTo-LessSafeText $Lines[$i] $TabSize
        $segments = if ($Wrap) { Split-LessCells $text $Width } else { ,@($text) }
        $first = $true
        foreach ($segment in $segments) {
            $rows.Add([pscustomobject]@{ Line = $i; Text = $segment; First = $first })
            $first = $false
        }
    }
    return ,$rows.ToArray()
}

function Find-LessLine {
    param([string[]] $Lines, [string] $Term, [int] $From, [int] $Direction, [bool] $CaseSensitive)

    if ($Lines.Count -eq 0 -or $Term.Length -eq 0) { return -1 }
    $comparison = if ($CaseSensitive) { [StringComparison]::Ordinal } else { [StringComparison]::OrdinalIgnoreCase }
    for ($step = 1; $step -le $Lines.Count; $step++) {
        $index = (($From + $Direction * $step) % $Lines.Count + $Lines.Count) % $Lines.Count
        if ($Lines[$index].IndexOf($Term, $comparison) -ge 0) { return $index }
    }
    return -1
}

function Get-LessRowForLine {
    param([object[]] $Rows, [int] $Line)

    for ($i = 0; $i -lt $Rows.Count; $i++) {
        if ($Rows[$i].Line -ge $Line) { return $i }
    }
    return 0
}

function Get-NextLessColor {
    param([int] $Current, [int] $Other, [int] $Other2 = -1)

    $next = ($Current + 1) % 16
    while ($next -eq $Other -or $next -eq $Other2) { $next = ($next + 1) % 16 }
    return $next
}

function Get-LessDisplayForeground {
    param([int] $Foreground, [bool] $Bold)

    if ($Bold -and $Foreground -lt 8) { return $Foreground + 8 }
    return $Foreground
}

function Get-LessStyles {
    param($Theme, [int] $Foreground, [int] $Background, [bool] $Bold, [int] $BarForeground, [int] $BarBackground)

    $esc = [char]27
    $displayForeground = Get-LessDisplayForeground $Foreground $Bold
    $foregroundCode = if ($displayForeground -lt 8) { 30 + $displayForeground } else { 90 + $displayForeground - 8 }
    $backgroundCode = if ($Background -lt 8) { 40 + $Background } else { 100 + $Background - 8 }
    $borderForeground = if ($Theme.BorderForeground -eq $Background) { if ($Background -eq 0) { 15 } else { 0 } } else { $Theme.BorderForeground }
    $borderCode = if ($borderForeground -lt 8) { 30 + $borderForeground } else { 90 + $borderForeground - 8 }
    $barForegroundCode = if ($BarForeground -lt 8) { 30 + $BarForeground } else { 90 + $BarForeground - 8 }
    $barBackgroundCode = if ($BarBackground -lt 8) { 40 + $BarBackground } else { 100 + $BarBackground - 8 }
    $weight = if ($Bold) { ';1' } else { '' }
    return [pscustomobject]@{
        Body = "$esc[0;$foregroundCode;$backgroundCode${weight}m"
        Bar = "$esc[0;$barForegroundCode;${barBackgroundCode}m"
        Border = "$esc[0;$borderCode;${backgroundCode}m"
    }
}

function Read-LessSettings {
    param([string] $SettingsPath)

    if (-not (Test-Path -LiteralPath $SettingsPath -ErrorAction Stop)) { return $null }
    if (-not (Test-Path -LiteralPath $SettingsPath -PathType Leaf -ErrorAction Stop)) {
        throw "O caminho de configuracao nao e um arquivo: $SettingsPath"
    }
    $settings = [System.IO.File]::ReadAllText($SettingsPath) | ConvertFrom-Json -ErrorAction Stop
    foreach ($name in @('Version', 'ThemeIndex', 'Foreground', 'Background', 'BarForeground', 'BarBackground', 'TabSize', 'WidthLimit')) {
        $property = $settings.PSObject.Properties[$name]
        if ($null -eq $property -or ($property.Value -isnot [int] -and $property.Value -isnot [long])) {
            throw "Configuracao LESS invalida: $name."
        }
    }
    foreach ($name in @('Wrap', 'Numbers', 'Reverse', 'Bold', 'CaseSensitive')) {
        if ($null -eq $settings.PSObject.Properties[$name] -or $settings.$name -isnot [bool]) {
            throw "Configuracao LESS invalida: $name."
        }
    }
    if ($settings.Version -ne 1 -or $settings.ThemeIndex -notin 0..3 -or
        $settings.Foreground -notin 0..15 -or $settings.Background -notin 0..15 -or
        $settings.BarForeground -notin 0..15 -or $settings.BarBackground -notin 0..15 -or
        $settings.TabSize -notin @(4, 8) -or
        ($settings.WidthLimit -ne 0 -and ($settings.WidthLimit -lt 10 -or $settings.WidthLimit -gt 10000)) -or
        $settings.Foreground -eq $settings.Background -or $settings.BarForeground -eq $settings.BarBackground -or
        (Get-LessDisplayForeground $settings.Foreground $settings.Bold) -eq $settings.Background) {
        throw "Configuracao LESS invalida em '$SettingsPath'."
    }
    return $settings
}

function Save-LessSettings {
    param([string] $SettingsPath, $Settings)

    if ([string]::IsNullOrWhiteSpace($SettingsPath)) { throw 'APPDATA nao definido; nao foi possivel salvar as preferencias.' }
    $directory = [System.IO.Path]::GetDirectoryName($SettingsPath)
    [void][System.IO.Directory]::CreateDirectory($directory)
    $temporary = [System.IO.Path]::Combine($directory, "settings.$([guid]::NewGuid().ToString('N')).tmp")
    $backup = "$temporary.bak"
    try {
        $json = $Settings | ConvertTo-Json -Depth 3
        [System.IO.File]::WriteAllText($temporary, $json, [System.Text.UTF8Encoding]::new($false))
        if ([System.IO.File]::Exists($SettingsPath)) {
            [System.IO.File]::Replace($temporary, $SettingsPath, $backup)
        }
        else {
            [System.IO.File]::Move($temporary, $SettingsPath)
        }
    }
    finally {
        if ([System.IO.File]::Exists($temporary)) { [System.IO.File]::Delete($temporary) }
        if ([System.IO.File]::Exists($backup)) { [System.IO.File]::Delete($backup) }
    }
}

function Export-LessPdf {
    param([string] $FilePath, [string[]] $Lines, [int] $TabSize)

    $item = Get-Item -LiteralPath $FilePath -Force -ErrorAction Stop
    if ($item.PSProvider.Name -ne 'FileSystem' -or $item.PSIsContainer) {
        throw "Informe um arquivo do sistema de arquivos: $FilePath"
    }
    $printer = Get-Printer -Name 'Microsoft Print to PDF' -ErrorAction Stop
    if ($printer.Type -ne 'Local' -or $printer.DriverName -ne 'Microsoft Print To PDF' -or
        $printer.PortName -ne 'PORTPROMPT:' -or $printer.Shared) {
        throw 'A impressora Microsoft Print to PDF precisa ser local, nao compartilhada e usar o driver e a porta originais.'
    }
    Add-Type -AssemblyName System.Drawing -ErrorAction Stop
    $directory = $item.DirectoryName
    $staging = [System.IO.Path]::Combine($directory, ".less-pdf-$([guid]::NewGuid().ToString('N'))")
    $null = New-Item -ItemType Directory -Path $staging -ErrorAction Stop
    $temporary = [System.IO.Path]::Combine($staging, 'output.pdf')
    $document = $null; $font = $null; $format = $null
    try {
        $document = [System.Drawing.Printing.PrintDocument]::new()
        $document.PrinterSettings.PrinterName = 'Microsoft Print to PDF'
        if (-not $document.PrinterSettings.IsValid) { throw 'A impressora Microsoft Print to PDF nao esta disponivel.' }
        $document.PrinterSettings.PrintToFile = $true
        $document.PrinterSettings.PrintFileName = $temporary
        $document.PrintController = [System.Drawing.Printing.StandardPrintController]::new()
        $document.DocumentName = 'LESS PDF'
        $font = [System.Drawing.Font]::new('Consolas', 9)
        $format = [System.Drawing.StringFormat]::GenericTypographic
        $format.FormatFlags = $format.FormatFlags -bor [System.Drawing.StringFormatFlags]::MeasureTrailingSpaces -bor [System.Drawing.StringFormatFlags]::LineLimit
        $printLines = @(
            foreach ($line in $Lines) { ConvertTo-LessSafeText $line $TabSize }
        )
        $state = [pscustomobject]@{ Line = 0; Offset = 0; Text = $null }
        $printPage = {
            param($sender, $eventArgs)

            $graphics = $eventArgs.Graphics
            $bounds = $eventArgs.MarginBounds
            $height = $font.GetHeight($graphics)
            if ($bounds.Width -le 0 -or $bounds.Height -lt $height) { throw 'Area de impressao pequena demais.' }
            $y = [single]$bounds.Top
            while ($state.Line -lt $printLines.Count -and $y + $height -le $bounds.Bottom) {
                if ($null -eq $state.Text) { $state.Text = $printLines[$state.Line] }
                if ($state.Text.Length -eq 0) {
                    $state.Line++
                    $state.Text = $null
                    $y += $height
                    continue
                }
                $remaining = $state.Text.Substring($state.Offset)
                $fitted = 0; $filled = 0
                $area = [System.Drawing.SizeF]::new($bounds.Width, $height + 0.1)
                [void]$graphics.MeasureString($remaining, $font, $area, $format, [ref]$fitted, [ref]$filled)
                if ($fitted -le 0) { throw 'Nao foi possivel ajustar o texto a pagina PDF.' }
                if ($fitted -lt $remaining.Length) {
                    $boundaries = [System.Globalization.StringInfo]::ParseCombiningCharacters($remaining)
                    $fitted = @($boundaries | Where-Object { $_ -gt 0 -and $_ -le $fitted } | Select-Object -Last 1)
                    if ($fitted.Count -eq 0) { throw 'Um caractere nao cabe na pagina PDF.' }
                    $fitted = [int]$fitted[0]
                }
                $segment = $remaining.Substring(0, $fitted)
                $rectangle = [System.Drawing.RectangleF]::new($bounds.Left, $y, $bounds.Width, $height + 0.1)
                $graphics.DrawString($segment, $font, [System.Drawing.Brushes]::Black, $rectangle, $format)
                $state.Offset += $fitted
                if ($state.Offset -ge $state.Text.Length) {
                    $state.Line++; $state.Offset = 0; $state.Text = $null
                }
                $y += $height
            }
            $eventArgs.HasMorePages = $state.Line -lt $printLines.Count
        }.GetNewClosure()
        $document.add_PrintPage($printPage)
        $document.Print()
        if (-not [System.IO.File]::Exists($temporary)) { throw 'A impressora nao gerou o arquivo PDF.' }
        $stream = [System.IO.File]::OpenRead($temporary)
        try {
            $header = [byte[]]::new(5)
            if ($stream.Read($header, 0, 5) -ne 5 -or [System.Text.Encoding]::ASCII.GetString($header) -ne '%PDF-') {
                throw 'A impressora gerou um arquivo PDF invalido.'
            }
            $tailLength = [int][Math]::Min(2048, $stream.Length)
            [void]$stream.Seek(-$tailLength, [System.IO.SeekOrigin]::End)
            $tail = [byte[]]::new($tailLength)
            if ($stream.Read($tail, 0, $tailLength) -ne $tailLength -or
                [System.Text.Encoding]::ASCII.GetString($tail) -notmatch '%%EOF\s*$') {
                throw 'A impressora gerou um arquivo PDF incompleto.'
            }
        }
        finally { $stream.Dispose() }
        for ($number = 0; ; $number++) {
            $suffix = if ($number -eq 0) { '' } else { "-$number" }
            $destination = [System.IO.Path]::Combine($directory, "$($item.Name)$suffix.pdf")
            try {
                [System.IO.File]::Move($temporary, $destination)
                return $destination
            }
            catch [System.IO.IOException] {
                if (-not [System.IO.File]::Exists($destination)) { throw }
            }
        }
    }
    finally {
        if ($null -ne $format) { $format.Dispose() }
        if ($null -ne $font) { $font.Dispose() }
        if ($null -ne $document) { $document.Dispose() }
        if ([System.IO.File]::Exists($temporary)) { [System.IO.File]::Delete($temporary) }
        [System.IO.Directory]::Delete($staging)
    }
}

function New-LessFrame {
    param([int] $Width)

    $horizontal = [string][char]0x2550
    return [pscustomobject]@{
        Top = ([string][char]0x2554) + ($horizontal * ($Width - 2)) + ([char]0x2557)
        Bottom = ([string][char]0x255A) + ($horizontal * ($Width - 2)) + ([char]0x255D)
        Vertical = [string][char]0x2551
    }
}

function Start-LessViewer {
    param([string] $FilePath, [string[]] $Lines)

    if ([Console]::IsInputRedirected -or [Console]::IsOutputRedirected -or $Host.Name -ne 'ConsoleHost' -or $env:TERM -eq 'dumb') {
        throw 'O LESS requer um terminal interativo com suporte a ANSI/VT; redirecionamento e hosts sem console nao sao suportados.'
    }

    $esc = [char]27
    $themes = @(
        @{ Foreground = 7; Background = 4; BarForeground = 0; BarBackground = 6; BorderForeground = 14 },
        @{ Foreground = 7; Background = 0; BarForeground = 0; BarBackground = 7; BorderForeground = 6 },
        @{ Foreground = 0; Background = 7; BarForeground = 15; BarBackground = 4; BorderForeground = 4 },
        @{ Foreground = 2; Background = 0; BarForeground = 0; BarBackground = 2; BorderForeground = 10 }
    )
    $colorNames = @('preto', 'vermelho', 'verde', 'amarelo', 'azul', 'magenta', 'ciano', 'cinza',
        'cinza escuro', 'vermelho claro', 'verde claro', 'amarelo claro', 'azul claro', 'magenta claro', 'ciano claro', 'branco')
    $help = @(
        'LESS - AJUDA',
        '',
        'Setas / J K    linha acima / abaixo',
        'PgUp PgDn      pagina acima / abaixo   Espaco: proxima pagina',
        'Home g         inicio                  End Shift+G: fim',
        'Setas esquerda/direita: deslocamento horizontal sem quebra',
        '/              buscar texto literal    N / Shift+N: proximo / anterior',
        'I              alternar maiusculas/minusculas na busca',
        ':              ir para numero de linha',
        'W              alternar quebra de linhas',
        '- / +          diminuir / aumentar largura do texto',
        'L              alternar numeros de linha',
        'T              alternar tabulacao de 4 / 8 colunas',
        'C              proxima paleta          R: inverter cores',
        'A / B          cor das letras / fundo (sem mudar as barras)',
        'U / V          cor das letras / fundo das duas barras',
        'F              alternar negrito e realce das letras',
        'P              exportar arquivo inteiro para PDF',
        'S              salvar configuracoes como padrao',
        'H ou ?         fechar esta ajuda       Q ou Esc: sair',
        'Setas/PgUp/PgDn: navegar nesta ajuda',
        '',
        'Fonte e zoom reais sao configurados no terminal.'
    )
    $top = 0; $horizontal = 0; $widthLimit = 0; $wrap = $true
    $numbers = $true; $tabSize = 4; $themeIndex = 0; $reverse = $false; $bold = $false
    $foreground = $themes[0].Foreground; $background = $themes[0].Background
    $barForeground = $themes[0].BarForeground; $barBackground = $themes[0].BarBackground
    $caseSensitive = $false; $search = ''; $searchLine = $null; $message = ''; $showHelp = $false; $helpTop = 0
    $settingsPath = if ($env:APPDATA) { [System.IO.Path]::Combine($env:APPDATA, 'Less', 'settings.json') } else { '' }
    if ($settingsPath) {
        $settings = Read-LessSettings $settingsPath
        if ($null -ne $settings) {
            $themeIndex = [int]$settings.ThemeIndex
            $foreground = [int]$settings.Foreground; $background = [int]$settings.Background
            $barForeground = [int]$settings.BarForeground; $barBackground = [int]$settings.BarBackground
            $wrap = $settings.Wrap; $numbers = $settings.Numbers; $tabSize = [int]$settings.TabSize
            $widthLimit = [int]$settings.WidthLimit; $reverse = $settings.Reverse; $bold = $settings.Bold
            $caseSensitive = $settings.CaseSensitive
        }
    }
    $rows = @(); $layoutKey = ''; $lastWidth = 0; $lastHeight = 0
    $oldControlC = [Console]::TreatControlCAsInput
    try {
        [Console]::TreatControlCAsInput = $true
        [Console]::Write("$esc[?1049h$esc[?25l")
        $dirty = $true
        while ($true) {
            $screenWidth = [Math]::Max(1, [Console]::WindowWidth - 1)
            $screenHeight = [Console]::WindowHeight
            if ($screenWidth -ne $lastWidth -or $screenHeight -ne $lastHeight) {
                $dirty = $true
                $lastWidth = $screenWidth; $lastHeight = $screenHeight
            }
            if ($dirty) {
                $dirty = $false
                if ($screenWidth -lt 30 -or $screenHeight -lt 8) {
                    [Console]::Write("$esc[0m$esc[2J$esc[HJanela pequena demais; aumente-a ou pressione Q.")
                }
                else {
                    $gutter = if ($numbers) { [Math]::Max(4, [string]([Math]::Max(1, $Lines.Count)).Length) + 1 } else { 0 }
                    $available = $screenWidth - 4 - $gutter
                    $textWidth = if ($widthLimit -gt 0) { [Math]::Min($available, $widthLimit) } else { $available }
                    $newLayoutKey = "$textWidth,$wrap,$tabSize"
                    if ($newLayoutKey -ne $layoutKey) {
                        $currentLine = if ($rows.Count -gt 0) { $rows[[Math]::Min($top, $rows.Count - 1)].Line } else { 0 }
                        $rows = New-LessRows $Lines $textWidth $wrap $tabSize
                        $top = Get-LessRowForLine $rows $currentLine
                        $layoutKey = $newLayoutKey
                    }
                    $page = $screenHeight - 4
                    $top = [Math]::Max(0, [Math]::Min($top, [Math]::Max(0, $rows.Count - $page)))
                    $theme = $themes[$themeIndex]
                    $styles = Get-LessStyles $theme $foreground $background $bold $barForeground $barBackground
                    $body = $styles.Body; $bar = $styles.Bar; $border = $styles.Border
                    $frame = New-LessFrame $screenWidth
                    $out = [System.Text.StringBuilder]::new()
                    [void]$out.Append("$esc[H$bar")
                    $title = ConvertTo-LessSafeText " LESS  $FilePath"
                    $title = Get-LessSlice $title 0 $screenWidth
                    $titlePadding = [Math]::Max(0, $screenWidth - $Host.UI.RawUI.LengthInBufferCells($title))
                    [void]$out.Append($title + (' ' * $titlePadding))
                    [void]$out.Append("$esc[2;1H$border$($frame.Top)")
                    for ($y = 0; $y -lt $page; $y++) {
                        [void]$out.Append("$esc[$($y + 3);1H$border$($frame.Vertical)$body ")
                        $rowIndex = $top + $y
                        $prefix = ''
                        $text = ''
                        if ($showHelp) {
                            if ($helpTop + $y -lt $help.Count) { $text = $help[$helpTop + $y] }
                        }
                        elseif ($rowIndex -lt $rows.Count) {
                            $row = $rows[$rowIndex]
                            if ($numbers) {
                                $prefix = if ($row.First) { ("{0,$($gutter - 1)} " -f ($row.Line + 1)) } else { ' ' * $gutter }
                            }
                            $text = Get-LessSlice $row.Text $(if ($wrap) { 0 } else { $horizontal }) $textWidth
                        }
                        if ($showHelp) { $text = Get-LessSlice $text 0 ($screenWidth - 4) }
                        $content = $prefix + $text
                        $cells = $Host.UI.RawUI.LengthInBufferCells($content)
                        [void]$out.Append($content + (' ' * [Math]::Max(0, $screenWidth - 4 - $cells)))
                        [void]$out.Append(" $border$($frame.Vertical)")
                    }
                    [void]$out.Append("$esc[$($screenHeight - 1);1H$border$($frame.Bottom)")
                    $lineNumber = if ($rows.Count) { $rows[$top].Line + 1 } else { 0 }
                    $status = if ($message) { $message } else {
                        " Linha $lineNumber/$($Lines.Count)  $(if ($wrap) { 'QUEBRA' } else { "COL $($horizontal + 1)" })$(if ($bold) { ' NEGRITO' })$(if ($caseSensitive) { ' CASE' })  H:ajuda /:buscar Q:sair"
                    }
                    $status = ConvertTo-LessSafeText $status
                    $status = Get-LessSlice $status 0 $screenWidth
                    $padding = [Math]::Max(0, $screenWidth - $Host.UI.RawUI.LengthInBufferCells($status))
                    [void]$out.Append("$esc[$screenHeight;1H$bar$status" + (' ' * $padding) + "$esc[0m")
                    [Console]::Write($out.ToString())
                }
            }
            if (-not [Console]::KeyAvailable) {
                Start-Sleep -Milliseconds 100
                continue
            }
            $key = [Console]::ReadKey($true)
            $dirty = $true
            $message = ''
            if ($key.Key -eq [ConsoleKey]::Q -or $key.Key -eq [ConsoleKey]::Escape -or
                ($key.Key -eq [ConsoleKey]::C -and ($key.Modifiers -band [ConsoleModifiers]::Control))) { break }
            if ($key.KeyChar -eq '?' -or $key.Key -eq [ConsoleKey]::H -or $key.Key -eq [ConsoleKey]::F1) {
                $showHelp = -not $showHelp
                continue
            }
            if ($showHelp) {
                $helpPage = [Math]::Max(1, $screenHeight - 4)
                switch ($key.Key) {
                    UpArrow { $helpTop-- }
                    DownArrow { $helpTop++ }
                    PageUp { $helpTop -= $helpPage }
                    PageDown { $helpTop += $helpPage }
                    Home { $helpTop = 0 }
                    End { $helpTop = $help.Count }
                }
                $helpTop = [Math]::Max(0, [Math]::Min($helpTop, [Math]::Max(0, $help.Count - $helpPage)))
                continue
            }
            if ($screenWidth -lt 30 -or $screenHeight -lt 8) { continue }
            $page = $screenHeight - 4
            if ($key.Key -in @([ConsoleKey]::UpArrow, [ConsoleKey]::DownArrow, [ConsoleKey]::PageUp,
                [ConsoleKey]::PageDown, [ConsoleKey]::Spacebar, [ConsoleKey]::Home,
                [ConsoleKey]::End, [ConsoleKey]::J, [ConsoleKey]::K, [ConsoleKey]::G)) {
                $searchLine = $null
            }
            switch ($key.Key) {
                UpArrow { $top-- }
                DownArrow { $top++ }
                PageUp { $top -= $page }
                PageDown { $top += $page }
                Spacebar { $top += $page }
                Home { $top = 0 }
                End { $top = $rows.Count }
                LeftArrow { if (-not $wrap) { $horizontal = [Math]::Max(0, $horizontal - 4) } }
                RightArrow { if (-not $wrap) { $horizontal += 4 } }
                J { $top++ }
                K { $top-- }
                G { if ($key.KeyChar -ceq 'G') { $top = $rows.Count } else { $top = 0 } }
                W { $wrap = -not $wrap; $horizontal = 0 }
                L { $numbers = -not $numbers }
                T { $tabSize = if ($tabSize -eq 4) { 8 } else { 4 } }
                C {
                    $themeIndex = ($themeIndex + 1) % $themes.Count
                    if ($reverse) {
                        $foreground = $themes[$themeIndex].Background
                        $background = $themes[$themeIndex].Foreground
                        $barForeground = $themes[$themeIndex].BarBackground
                        $barBackground = $themes[$themeIndex].BarForeground
                    }
                    else {
                        $foreground = $themes[$themeIndex].Foreground
                        $background = $themes[$themeIndex].Background
                        $barForeground = $themes[$themeIndex].BarForeground
                        $barBackground = $themes[$themeIndex].BarBackground
                    }
                }
                A {
                    $alsoSkip = if ($bold -and $background -ge 8) { $background - 8 } else { -1 }
                    $foreground = Get-NextLessColor $foreground $background $alsoSkip
                    $message = "Letras: $($colorNames[$foreground])"
                }
                B {
                    $background = Get-NextLessColor $background $foreground (Get-LessDisplayForeground $foreground $bold)
                    $message = "Fundo: $($colorNames[$background])"
                }
                U { $barForeground = Get-NextLessColor $barForeground $barBackground; $message = "Letras das barras: $($colorNames[$barForeground])" }
                V { $barBackground = Get-NextLessColor $barBackground $barForeground; $message = "Fundo das barras: $($colorNames[$barBackground])" }
                R {
                    if ((Get-LessDisplayForeground $background $bold) -eq $foreground) {
                        $message = 'Altere as cores antes de inverter para manter o texto visivel.'
                    }
                    else {
                        $reverse = -not $reverse
                        $oldForeground = $foreground; $foreground = $background; $background = $oldForeground
                        $oldBarForeground = $barForeground; $barForeground = $barBackground; $barBackground = $oldBarForeground
                    }
                }
                F {
                    if (-not $bold -and (Get-LessDisplayForeground $foreground $true) -eq $background) {
                        $message = 'Altere o fundo antes de ativar o negrito para manter o texto visivel.'
                    }
                    else {
                        $bold = -not $bold
                        $message = if ($bold) { 'Negrito e realce ligados' } else { 'Negrito e realce desligados' }
                    }
                }
                I { $caseSensitive = -not $caseSensitive; $message = "Busca sensivel a maiusculas: $caseSensitive" }
                S {
                    try {
                        $settingsToSave = [ordered]@{
                            Version = 1; ThemeIndex = $themeIndex
                            Foreground = $foreground; Background = $background
                            BarForeground = $barForeground; BarBackground = $barBackground
                            Wrap = $wrap; Numbers = $numbers; TabSize = $tabSize; WidthLimit = $widthLimit
                            Reverse = $reverse; Bold = $bold; CaseSensitive = $caseSensitive
                        }
                        Save-LessSettings $settingsPath $settingsToSave
                        $message = 'Preferencias salvas como padrao.'
                    }
                    catch { $message = "Falha ao salvar preferencias: $($_.Exception.Message)" }
                }
                P {
                    $progressText = ' Gerando PDF...'
                    [Console]::Write("$esc[$screenHeight;1H$bar$progressText" + (' ' * [Math]::Max(0, $screenWidth - $progressText.Length)) + "$esc[0m")
                    try {
                        $pdf = Export-LessPdf $FilePath $Lines $tabSize
                        $message = "PDF criado ao lado do arquivo: $([System.IO.Path]::GetFileName($pdf))"
                    }
                    catch { $message = "Falha ao gerar PDF: $($_.Exception.Message)" }
                }
            }
            if ($key.KeyChar -eq '-' -or $key.KeyChar -eq '+') {
                if ($widthLimit -eq 0) { $widthLimit = $textWidth }
                if ($key.KeyChar -eq '-') { $widthLimit = [Math]::Max(10, $widthLimit - 10) }
                else { $widthLimit += 10; if ($widthLimit -ge $available) { $widthLimit = 0 } }
            }
            if ($key.KeyChar -eq '/' -or $key.KeyChar -eq ':') {
                $prompt = $key.KeyChar
                $inputText = ''
                $quitRequested = $false
                while ($true) {
                    $display = Get-LessSlice (ConvertTo-LessSafeText "$prompt$inputText") 0 $screenWidth
                    $pad = [Math]::Max(0, $screenWidth - $Host.UI.RawUI.LengthInBufferCells($display))
                    [Console]::Write("$esc[$screenHeight;1H$bar$display" + (' ' * $pad) + "$esc[0m")
                    $inputKey = [Console]::ReadKey($true)
                    if ($inputKey.Key -eq [ConsoleKey]::C -and ($inputKey.Modifiers -band [ConsoleModifiers]::Control)) {
                        $quitRequested = $true
                        break
                    }
                    if ($inputKey.Key -eq [ConsoleKey]::Escape) { $inputText = ''; break }
                    if ($inputKey.Key -eq [ConsoleKey]::Enter) { break }
                    if ($inputKey.Key -eq [ConsoleKey]::Backspace) {
                        if ($inputText.Length -gt 0) { $inputText = $inputText.Substring(0, $inputText.Length - 1) }
                    }
                    elseif (-not [char]::IsControl($inputKey.KeyChar)) { $inputText += $inputKey.KeyChar }
                }
                if ($quitRequested) { break }
                if ($prompt -eq ':' -and $inputText) {
                    $target = 0
                    if ([int]::TryParse($inputText, [ref]$target) -and $target -ge 1 -and $target -le $Lines.Count) {
                        $top = Get-LessRowForLine $rows ($target - 1)
                        $searchLine = $null
                    }
                    else { $message = 'Numero de linha invalido.' }
                }
                elseif ($prompt -eq '/' -and $inputText) {
                    $search = $inputText
                    $searchLine = if ($rows.Count) { $rows[[Math]::Min([Math]::Max(0, $top), $rows.Count - 1)].Line - 1 } else { -1 }
                    $key = [ConsoleKeyInfo]::new('n', [ConsoleKey]::N, $false, $false, $false)
                }
            }
            if ($key.Key -eq [ConsoleKey]::N -and $search) {
                $currentLine = if ($null -ne $searchLine) { $searchLine } else {
                    if ($rows.Count) { $rows[[Math]::Min([Math]::Max(0, $top), $rows.Count - 1)].Line } else { -1 }
                }
                $direction = if ($key.KeyChar -ceq 'N') { -1 } else { 1 }
                $found = Find-LessLine $Lines $search $currentLine $direction $caseSensitive
                if ($found -ge 0) { $top = Get-LessRowForLine $rows $found; $searchLine = $found }
                else { $message = "Texto nao encontrado: $search" }
            }
        }
    }
    finally {
        [Console]::Write("$esc[0m$esc[?25h$esc[?1049l")
        [Console]::TreatControlCAsInput = $oldControlC
    }
}

if ($MyInvocation.InvocationName -ne '.') {
    if ([string]::IsNullOrWhiteSpace($Path)) {
        throw 'Informe um arquivo. Exemplo: .\Less.ps1 .\arquivo.txt'
    }
    $fileLines = Read-LessFile $Path $Encoding
    Start-LessViewer $Path $fileLines
}
