# 🚀 PowerShell Scripts & CLI Tools Hub

Uma coleção completa de **scripts PowerShell**, **ferramentas de linha de comando** e **documentação interativa** para aumentar sua produtividade no Windows.

## 📋 Sobre o Projeto

Este repositório reúne exemplos práticos, scripts úteis e guias para trabalhar com PowerShell e ferramentas CLI como **Winget**, **Scoop** e outras utilidades de linha de comando. Tudo foi desenvolvido pensando em ser fácil de entender e aplicar em seus projetos.

### O que você encontrará aqui:
- ✅ Scripts PowerShell prontos para usar
- ✅ Tutoriais passo-a-passo com exemplos
- ✅ Guias de ferramentas CLI (Winget, Scoop)
- ✅ Dicas e boas práticas
- ✅ Automação de tarefas do Windows

---

## 🧰 Scripts Disponiveis

### 📦 Pacotes e Instalação

| Script | Descricao |
|--------|-----------|
| [Get-Scoop.ps1](get-scoop.ps1) | Instala o Scoop e o Git, se necessario, adiciona os buckets principais e atualiza o Scoop e os indices dos buckets. Nao remove o cache de downloads nem atualiza os aplicativos instalados. |
| [Get-Starship.ps1](Get-Starship.ps1) | Instala o Starship, salva os presets oficiais disponiveis localmente e permite escolher um tema (Tokyo Night por padrao). Configura o perfil PowerShell de todos os hosts e cria backups antes de alterar perfis ou a configuracao existente. Os presets ficam em `~/.config/starship-presets`; selecione uma Nerd Font no Windows Terminal para exibir os icones. |
| [select-winget-upgrades.ps1](select-winget-upgrades.ps1) | Update seletivo: detecta atualizacoes do Winget e/ou Scoop, exibe menu e lista com checkboxes e atualiza os pacotes escolhidos um a um. |
| [Get-JetBrains.ps1](Get-JetBrains.ps1) | Instala IDEs JetBrains via Winget. |
| [scoop-nerd-fonts.ps1](scoop-nerd-fonts.ps1) | Instala todas as Nerd Fonts disponiveis no bucket do Scoop. |
| [install-NerdFonts.ps1](install-NerdFonts.ps1) | Instala as Nerd Fonts `NF-Mono` via Scoop, com fallback para Winget. Se uma fonte estiver bloqueada, oferece recuperar as Nerd Fonts do usuário instaladas pelo Scoop: para o FontCache, limpa seu cache e reinstala essas fontes. Use `.\install-NerdFonts.ps1 -Repair` para iniciar essa recuperação manualmente. A operação afeta o cache de todos os usuários e exige confirmação e autorização de administrador; fontes globais exigem recuperação manual. Aplicativos que usam as fontes podem precisar ser fechados. Pacotes que não contêm arquivos Mono são informados como falhas, mesmo se o Scoop indicar sucesso. |
| [Sys-Internals.ps1](Sys-Internals.ps1) | Placeholder para automatizar instalacao de Sysinternals. |
| [SysInternals-Frontend.ps1](SysInternals-Frontend.ps1) | Frontend em modo texto (estilo MS-DOS) para a suite SysInternals: catalogo por categorias sincronizado com a documentacao oficial, resumo e parametros de cada ferramenta, execucao, ajuda local (.chm) e online, instalacao e configuracao. Aceita `--Help`, `--Run`, `--Download`, `--Configure`, `--Update`, `--List`, `--Docs` e `--Path`. |

Para configurar ou trocar o tema do Starship, execute `.\Get-Starship.ps1` e escolha
um numero; Enter seleciona Tokyo Night e `Q` cancela. Os presets sao extraidos do
proprio Starship e mantidos localmente. A configuracao ativa e `~/.config/starship.toml`,
ou o caminho absoluto definido em `STARSHIP_CONFIG`. O perfil compartilhado e
configurado para a versao atual do PowerShell; abra outro terminal para carrega-lo.
Inicializacoes personalizadas de outros prompts nos perfis especificos podem
sobrescrever o Starship e precisam ser ajustadas manualmente.

### 💾 Disco e Arquivos

| Script | Descricao |
|--------|-----------|
| [Get-Folder-Size.ps1](Get-Folder-Size.ps1) | Lista o tamanho das subpastas e ordena por uso de disco. |
| [Get-TopSubdirSizes.ps1](Get-TopSubdirSizes.ps1) | Calcula o tamanho de cada subdiretorio de primeiro nivel, com ordenacao configuravel. |
| [Eject-USB-Drive.ps1](Eject-USB-Drive.ps1) | Lista e ejeta com seguranca flash drives USB (PowerShell 7+). |
| [Format-WindowsCRLF.ps1](Format-WindowsCRLF.ps1) | Normaliza as quebras de linha de um arquivo para o padrao Windows (CRLF). |
| [Do-Unix.ps1](Do-Unix.ps1) | Reune em um unico script os comandos `head`, `tail`, `wc`, `tr`, `less` e `grep`. |
| [Less.ps1](Less.ps1) | Visualizador independente de arquivos em tela cheia, somente leitura, com interface TUI e atalhos de navegacao e aparencia. |

### 🖥️ Sistema e Rede

| Script | Descricao |
|--------|-----------|
| [Get-Sysinfo.ps1](Get-Sysinfo.ps1) | Exibe informacoes do sistema (Windows, CPU, memoria, discos). |
| [RdpSessionManager.ps1](RdpSessionManager.ps1) | Lista sessoes RDP ativas/desconectadas e permite logoff manual ou em lote (requer Administrador). |
| [Iniciar-VPN-Empresa.ps1](Iniciar-VPN-Empresa.ps1) | Prepara o ambiente para a VPN corporativa desativando servicos conflitantes (auto-eleva privilegios). |

### 🎨 Aparencia e Ambiente

| Script | Descricao |
|--------|-----------|
| [Set-Windows-Font.ps1](Set-Windows-Font.ps1) | Altera a fonte padrao do Windows e exporta um .reg. |
| [Windows-Font-Change.reg](Windows-Font-Change.reg) | Exemplo de arquivo .reg gerado pelo script de fontes. |
| [Microsoft.PowerShell_profile.ps1](Microsoft.PowerShell_profile.ps1) | Perfil do PowerShell com oh-my-posh, atalhos e funcoes utilitarias. |

### Navegadores e OneDrive

Execute `.\SincronizadorNavegadores.ps1` para sincronizar perfis do Chrome,
Edge e Vivaldi com duas contas pessoais e uma profissional do OneDrive.

- Use **C** para identificar cada conta por nome ou e-mail e **L** para entrar
  nela. O nome informado e um rotulo: confira a conta Microsoft ao autorizar no
  navegador. O login usa Rclone e oferece instalacao via Winget se necessario.
- Os perfis sao descobertos automaticamente, com o nome real e, quando
  disponivel, o e-mail registrado pelo navegador. Perfis novos tambem aparecem.
  Sem metadados, o nome configurado e usado; na ausencia dele, a pasta e
  mostrada explicitamente como perfil sem nome.
- Use **V** para escolher ou trocar a conta de cada perfil. Vinculos existentes
  em [config-navegadores.json](config-navegadores.json) sao preservados.
- Use **1** para enviar ou **2** para restaurar. Selecione um perfil, varios
  numeros separados por virgula ou **T** para todos. Perfis configurados mas
  ausentes neste PC continuam disponiveis para restauracao.
- Nomes das contas e vinculos ficam salvos no JSON ao lado do script; tokens
  de acesso ficam na configuracao do Rclone, nao nesse JSON. Nao publique
  nomes/e-mails pessoais ao compartilhar a configuracao.

**Atencao:** e uma sincronizacao manual em uma direcao, nao uma mesclagem nem
sincronizacao continua. Arquivos extras no destino sao apagados por `rclone sync`.
Confira o resumo e digite `CONFIRMAR`; somente entao os navegadores envolvidos
serao fechados. Caches sao excluidos da transferencia. Falhas interrompem a
operacao com erro, sem anunciar sucesso.

Senhas, cookies e sessoes podem estar criptografados e vinculados ao Windows,
ao usuario ou ao computador de origem; copiar o perfil nao garante que esses
dados funcionem em outro PC. Use a sincronizacao nativa do navegador para esses
dados. Ao restaurar um perfil ausente, crie primeiro um perfil pelo navegador
e vincule sua pasta ao destino correto no JSON; copiar uma pasta nao registra
automaticamente o perfil no menu do navegador.

Testes offline, sem acessar contas nem fechar navegadores:
`pwsh -NoProfile -File .\Tests\SincronizadorNavegadores.Tests.ps1`.

---

### ⭐ Destaque: `Do-Unix.ps1`

Emula os usos mais comuns de pequenos utilitarios Unix, aceitando o comando como primeiro argumento. Os nomes dos comandos nao diferenciam maiusculas de minusculas; a entrada pode vir de arquivos ou do pipeline do PowerShell.

Os caminhos de arquivos sao literais e relativos ao diretorio atual do PowerShell, inclusive em unidades criadas com `New-PSDrive`. Falhas de leitura interrompem o comando sem gerar erros adicionais de acesso a um leitor nulo.

```powershell
# Primeiras e ultimas linhas
.\Do-Unix.ps1 head -n 5 .\arquivo.log
.\Do-Unix.ps1 tail -n 20 .\arquivo.log
Get-Content .\arquivo.log | .\Do-Unix.ps1 tail -n 5

# Contagens de linhas, palavras e bytes; grep com numero de linha
.\Do-Unix.ps1 wc -lwmc .\arquivo.log
Get-Content .\arquivo.log | .\Do-Unix.ps1 grep -in "erro"

# Transliteration e visualizacao paginada
Get-Content .\arquivo.txt -Raw | .\Do-Unix.ps1 tr "a-z" "A-Z"
.\Do-Unix.ps1 less .\arquivo.log
```

Opcoes implementadas: `head`/`tail` aceitam `-n`, `--lines`, `-c`, `--bytes`, `-q` e `-v`; `wc`, `-l`, `-w`, `-m` e `-c`; `tr`, `-d` e `-s`, com intervalos como `a-z`; `grep`, `-i`, `-v`, `-n`, `-c`, `-l`, `-h`, `-w`, `-x`, `-F`, `-e` e `-m`. O `less` usa o paginador integrado do PowerShell; atalhos interativos e acompanhamento `tail -f` nao fazem parte desta versao.

---

### Visualizador `Less.ps1`

O LESS independente abre um arquivo de texto em tela cheia, sem editar ou gravar
o arquivo. Requer PowerShell 5.1 ou superior em um terminal interativo com
suporte a ANSI/VT, como Windows Terminal; nao aceita pipeline nem redirecionamento.
O arquivo inteiro e carregado na memoria, portanto arquivos muito grandes podem
ser lentos ou exceder a memoria disponivel. Alteracoes externas nao sao recarregadas.

```powershell
.\Less.ps1 .\arquivo.log
.\Less.ps1 '.\arquivo[1].txt' -Encoding Unicode
```

O caminho e literal e relativo ao diretorio atual do PowerShell. A codificacao
padrao e UTF-8; `-Encoding` aceita `UTF8`, `Unicode`, `BigEndianUnicode`, `UTF32`
e `Default` (.NET). Um BOM reconhecido prevalece sobre a codificacao escolhida.
Caracteres de controle do arquivo sao exibidos como `?`, nao executados pelo terminal.

| Teclas | Acao |
|--------|------|
| Setas, `J`/`K`, Page Up/Down, espaco | Navegar por linhas ou paginas |
| Home/`g`, End/`G` | Inicio e fim |
| `/`, `n`/`N`, `i` | Busca literal circular, proxima/anterior, alternar diferenciacao de caixa |
| `:` | Ir para uma linha pelo numero |
| `w`, setas esquerda/direita | Alternar quebra; deslocar horizontalmente sem quebra |
| `-`/`+`, `l`, `t` | Ajustar largura, numeros de linha e tabulacao |
| `c`, `r`, `f` | Alternar paleta, inverter cores e alternar negrito/realce |
| `a`, `b` | Percorrer as cores das letras e do fundo do texto, sem alterar as barras |
| `u`, `v` | Percorrer as cores das letras e do fundo do cabecalho e da barra de status |
| `p` | Exportar o arquivo inteiro para PDF |
| `s` | Salvar as preferencias atuais como padrao |
| `h`, `?`, F1 | Abrir/fechar ajuda |
| `q`, Esc, Ctrl+C | Sair; Esc tambem cancela uma entrada de busca ou linha |

O quadro usa caracteres Unicode de linhas duplas, no estilo IBM-PC. As cores
`a`/`b` e `u`/`v` percorrem as 16 cores do terminal; `c` restaura as cores
do texto e das barras da proxima paleta. `f` solicita negrito ao terminal e realca
cores normais. Para manter o texto visivel, cores conflitantes sao puladas;
quando necessario, altere as cores antes de ativar negrito ou inverter. O peso
da fonte depende do terminal e da fonte escolhida; a barra de status indica quando esta ativo.
Familia e tamanho da fonte/zoom sao configurados no proprio terminal. Alguns
terminais ou fontes podem nao exibir o quadro Unicode ou o negrito corretamente.

`s` salva as cores, paleta, largura, quebra, numeros, tabulacao, negrito,
inversao e sensibilidade da busca em `%APPDATA%\Less\settings.json`. As
preferencias sao carregadas na proxima abertura; o texto da busca, o arquivo
e a posicao de leitura nao sao salvos. Uma configuracao invalida gera erro
explicito; corrija ou remova esse arquivo para voltar aos padroes.

`p` requer Windows e a impressora local nao compartilhada **Microsoft Print to
PDF** com o driver original e a porta `PORTPROMPT:`. Cria, ao lado do arquivo, por exemplo,
`arquivo.txt.pdf`; se ja existir, usa `arquivo.txt-1.pdf`, `arquivo.txt-2.pdf`
etc., sem sobrescrever arquivos. Exporta todo o texto carregado, com tabulacao
atual e quebra para caber na pagina, em preto e branco; nao inclui cores,
numeros de linha nem outros elementos da interface. Caracteres de controle sao
substituidos como na tela. Falhas, inclusive falta de permissao de escrita ou
do driver, sao informadas na barra de status.

Nao ha opcao historica de remover o bit alto: ela poderia corromper texto Unicode.
Teste offline: `pwsh -NoProfile -File .\Tests\Less.Tests.ps1`.

---

### ⭐ Destaque: `select-winget-upgrades.ps1`

Atualizacao seletiva de programas instalados no Windows.

```powershell
# Menu interativo (escolhe winget, scoop ou ambos)
.\select-winget-upgrades.ps1

# Direto em um gerenciador especifico
.\select-winget-upgrades.ps1 -Manager winget
.\select-winget-upgrades.ps1 -Manager scoop
```

Atalhos da lista de selecao:

| Tecla | Acao |
|-------|------|
| `↑` / `↓` | Move o cursor |
| `ESPACO` | Marca/desmarca o pacote |
| `A` | Marca todos |
| `N` | Desmarca todos |
| `ENTER` | Confirma e inicia os upgrades |
| `ESC` | Cancela |

Os pacotes selecionados sao atualizados um a um e, ao final, e exibido um resumo com sucessos e falhas.

---

### ⭐ Destaque: `SysInternals-Frontend.ps1`

Frontend em modo texto (estilo MS-DOS / Turbo Vision) para a suite **SysInternals** da Microsoft: navegue pelas ferramentas por categoria, veja o resumo e os parametros de linha de comando ao lado e execute a ferramenta direto do menu.

```powershell
# Menu interativo
.\SysInternals-Frontend.ps1

# Ajuda do proprio script
.\SysInternals-Frontend.ps1 --Help

# Resumo + parametros de uma ferramenta
.\SysInternals-Frontend.ps1 --Help handle

# Executar uma ferramenta com argumentos
.\SysInternals-Frontend.ps1 --Run handle -a notepad.exe

# Baixar/atualizar a suite e configurar o diretorio
.\SysInternals-Frontend.ps1 --Download
.\SysInternals-Frontend.ps1 --Configure
.\SysInternals-Frontend.ps1 --Path D:\Tools\SysInternals

# Catalogo e listagens
.\SysInternals-Frontend.ps1 --Update
.\SysInternals-Frontend.ps1 --List
.\SysInternals-Frontend.ps1 --List Rede
.\SysInternals-Frontend.ps1 --Docs procexp
```

Parametros da linha de comando (aceitam `-` ou `--`):

| Parametro | Acao |
|-----------|------|
| `--Help` | Mostra a ajuda do script |
| `--Help <ferramenta>` | Resumo, categoria, executavel e parametros da ferramenta |
| `--Run <ferramenta> [args]` | Executa a ferramenta com os argumentos informados |
| `--Download` | Baixa e instala/atualiza a suite SysInternals |
| `--Configure` | Abre a tela de configuracao |
| `--Path <diretorio>` | Usa outro diretorio de instalacao nesta execucao |
| `--Update` | Atualiza o catalogo pela documentacao oficial |
| `--List [categoria]` | Lista as ferramentas do catalogo |
| `--Docs <ferramenta>` | Abre a documentacao online da ferramenta |

Teclas do menu interativo:

| Tecla | Acao |
|-------|------|
| `↑` / `↓` | Navega pelas ferramentas |
| `←` / `→` / `TAB` | Troca de categoria |
| `ENTER` | Executa a ferramenta selecionada |
| `F1` | Ajuda completa (resumo + parametros, rolavel) |
| `F2` | Documentacao online (Microsoft Learn) |
| `F3` | Abre o arquivo de ajuda local (`.chm` / `.txt`) |
| `F4` | Executa pedindo argumentos |
| `F5` | Executa |
| `F6` | Buscar por nome ou descricao |
| `F7` | Instalar / atualizar a suite |
| `F8` | Configurar (diretorio, URLs, validade do catalogo) |
| `F9` | Atualizar o catalogo agora |
| `F10` | Abre a barra de menus (`Alt+F`, `Alt+S`, `Alt+C`, `Alt+A` abrem direto) |
| `?` | Lista de atalhos |
| `Alt+X` / `ESC` | Sai |

Detalhes:

- Diretorio padrao da suite: `C:\dos\SysInternals` (alteravel por `--Path` ou pela tela de configuracao).
- As descricoes e versoes vem da documentacao oficial (`MicrosoftDocs/sysinternals`), com cache local em `%APPDATA%\SysInternalsFrontend` e atualizacao automatica a cada 7 dias.
- Os parametros de cada ferramenta de console sao lidos do proprio executavel (`-?`) e ficam em cache.

---

## 🖼️ Exemplos em execução

Saídas ilustrativas de ferramentas deste repositório, executadas com dados de exemplo:

<p align="center">
  <img src="images/Do-Unix-Grep.svg" alt="Exemplo do Do-Unix filtrando linhas com PowerShell" width="49%">
  <img src="images/SysInternals-Catalog.svg" alt="Exemplo do catálogo SysInternals-Frontend" width="49%">
</p>

---

## 📋 Pré-requisitos

Antes de começar, certifique-se de que você tem:

| Requisito | Versão Mínima | Descrição |
|-----------|---------------|-----------|
| **Windows** | 7 ou superior | Sistema operacional |
| **PowerShell** | v5.1+ | Ou Windows PowerShell, recomenda-se v7+ |
| **Winget** | Última versão | Gerenciador de pacotes do Windows |

### Verificar sua versão do PowerShell

Abra o PowerShell e execute:

```powershell
$PSVersionTable.PSVersion
```

Se você tiver PowerShell v5.0 ou anterior, considere atualizar para o [PowerShell 7](https://github.com/PowerShell/PowerShell).

---

## 🛠️ Instalação e Configuração

### 1. **Habilitar Execução de Scripts**

Por padrão, o PowerShell bloqueia a execução de scripts. Para permitir, **abra o PowerShell como Administrador** e execute:

```powershell
Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser
```

**Explicação**: Isso permite executar scripts locais e scripts baixados da internet que estejam assinados.

✅ Digite `Y` (Sim) quando solicitado.

### 2. **Instalar Winget** (Gerenciador de Pacotes)

O Winget vem pré-instalado no Windows 10/11. Para verificar:

```powershell
winget --version
```

Se não estiver instalado, acesse: https://github.com/microsoft/winget-cli

### 3. **Instalar Scoop** (Alternativa ao Winget)

O **Scoop** é um gerenciador de pacotes leve e poderoso. Para instalar:

```powershell
# 1. Habilite a execução de scripts (se não fez ainda)
Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser

# 2. Baixe e instale o Scoop
Invoke-RestMethod -Uri https://get.scoop.sh | Invoke-Expression

# 3. Verifique a instalação
scoop --version
```

#### **Adicionar buckets (repositórios) no Scoop**

Os buckets são repositórios de aplicativos. Para aumentar suas opções:

```powershell
# Adicionar um bucket
scoop bucket add extras

# Listar alguns buckets úteis
scoop bucket add main           # Padrão
scoop bucket add extras         # Aplicativos adicionais
scoop bucket add games          # Jogos
scoop bucket add nerd-fonts     # Fontes Nerd
scoop bucket add nirsoft        # Ferramentas Nirsoft
scoop bucket add sysinternals   # Ferramentas de sistema
scoop bucket add java           # Distribuições Java
```

---

## 📚 Tutoriais com Exemplos

### **Winget - Seu Primeiro Script**

#### 📖 Tutorial: Instalar e atualizar aplicativos com Winget

```powershell
# 1. Buscar um pacote disponível
winget search "Visual Studio Code"

# 2. Ver detalhes de um pacote
winget show --id Microsoft.VisualStudioCode

# 3. Instalar um aplicativo
winget install --id Microsoft.VisualStudioCode --source winget

# 4. Listar aplicativos instalados
winget list

# 5. Atualizar um aplicativo específico
winget upgrade --id Microsoft.VisualStudioCode

# 6. Atualizar todos os aplicativos
winget upgrade --all
```

**Dica**: Use `--accept-license` para aceitar licenças automaticamente em scripts.

---

### **Scoop - Instalação Inteligente**

#### 📖 Tutorial: Usar Scoop para gerenciar ferramentas

```powershell
# 1. Instalar uma ferramenta simples
scoop install aria2  # Download manager com múltiplas conexões

# 2. Instalar múltiplas ferramentas de uma vez
scoop install git nodejs python

# 3. Listar aplicativos instalados
scoop list

# 4. Atualizar uma ferramenta específica
scoop update git

# 5. Atualizar todos os buckets
scoop update *

# 6. Procurar um aplicativo
scoop search "python"

# 7. Desinstalar uma ferramenta
scoop uninstall aria2
```

**Vantagem do Scoop**: Instalação portável, sem necessidade de UAC (administrador), ideal para desenvolvimento.

---

### **PowerShell Básico - Primeiros Passos**

#### 📖 Tutorial: Criar seu primeiro script

Crie um arquivo chamado `hello.ps1`:

```powershell
# Seu primeiro script PowerShell
Write-Host "Bem-vindo ao PowerShell!" -ForegroundColor Green

# Variáveis
$nome = "Desenvolvedor"
Write-Host "Olá, $nome!"

# Loops
Write-Host "`nNúmeros de 1 a 5:"
for ($i = 1; $i -le 5; $i++) {
    Write-Host "Número: $i"
}
```

**Para executar**:

```powershell
# Navegue até a pasta do script
cd "C:\caminho\do\seu\script"

# Execute o script
.\hello.ps1
```

---

#### 📖 Tutorial: Criar uma função útil

```powershell
# Função que lista arquivos de uma pasta
function Get-FolderSize {
    param(
        [string]$Path = "."
    )
    
    $size = (Get-ChildItem -Path $Path -Recurse | 
             Measure-Object -Property Length -Sum).Sum
    
    $sizeMB = [math]::Round($size / 1MB, 2)
    Write-Host "Tamanho da pasta: $sizeMB MB" -ForegroundColor Cyan
}

# Usar a função
Get-FolderSize -Path "C:\Users"
```

---

### **Automatização Prática**

#### 📖 Tutorial: Criar um script de limpeza de arquivos temporários

```powershell
# script-cleanup.ps1
# Deleta arquivos temporários do Windows

Write-Host "Iniciando limpeza de arquivos temporários..." -ForegroundColor Yellow

# Limpar pasta TEMP do usuário
$tempPath = $env:TEMP
Get-ChildItem -Path $tempPath -Recurse -Force -ErrorAction SilentlyContinue | 
    Remove-Item -Force -ErrorAction SilentlyContinue

Write-Host "Limpeza concluída!" -ForegroundColor Green
```

---

## 📁 Estrutura do Projeto

```
pwsh/
├── README.md                        # Este arquivo
├── LICENSE                          # Licença do projeto
├── select-winget-upgrades.ps1       # Update seletivo (Winget/Scoop) com checkboxes
├── Eject-USB-Drive.ps1              # Ejeta flash drives USB com seguranca
├── Format-WindowsCRLF.ps1           # Converte quebras de linha para CRLF
├── Get-Folder-Size.ps1              # Tamanho das subpastas
├── Get-TopSubdirSizes.ps1           # Tamanho dos subdiretorios de 1o nivel
├── Get-JetBrains.ps1                # Instala IDEs JetBrains
├── Get-Sysinfo.ps1                  # Informacoes do sistema
├── Iniciar-VPN-Empresa.ps1          # Prepara ambiente para VPN corporativa
├── install-NerdFonts.ps1            # Instala Nerd Fonts (Scoop + fallback Winget)
├── scoop-nerd-fonts.ps1             # Instala Nerd Fonts via Scoop
├── Microsoft.PowerShell_profile.ps1 # Perfil do PowerShell (oh-my-posh, aliases)
├── RdpSessionManager.ps1            # Gerencia sessoes RDP (logoff)
├── Set-Windows-Font.ps1             # Altera fonte padrao do Windows
├── Sys-Internals.ps1                # Placeholder para Sysinternals
├── SysInternals-Frontend.ps1        # Frontend TUI da suite SysInternals
└── Windows-Font-Change.reg          # Export de alteracoes de fonte
```

---

## 🎓 Guia Rápido de Ferramentas CLI

### **Winget - Gerenciador de Pacotes Windows**

```powershell
# Buscar pacotes
winget search "PackageName"

# Instalar via Winget
winget install --id PackageID

# Listar atualizações disponíveis
winget upgrade --all --include-unknown

# Instalar com opções custom
winget install --id PackageID --override "/S"  # Modo silencioso
```

**Use Winget quando**: Quiser instalar aplicativos gráficos do Windows (Visual Studio Code, 7-Zip, etc.)

---

### **Scoop - Gerenciador Portável**

```powershell
# Instalar ferramenta
scoop install toolname

# Instalar versão específica
scoop install toolname@version

# Limpar downloads antigos
scoop cleanup *

# Verificar integridade
scoop checkup
```

**Use Scoop quando**: Trabalhar com ferramentas CLI (Git, Node.js, Python) ou quiser portabilidade.

---

## 🚀 Como Usar Este Repositório

1. **Clone ou baixe** os scripts para sua máquina
2. **Leia os comentários** dentro de cada script para entender o que faz
3. **Execute os scripts** (após habilitar execução com `Set-ExecutionPolicy`)
4. **Customize** os scripts para suas necessidades específicas

### Exemplo: Usar um script

```powershell
# 1. Navegue até a pasta
cd C:\projetos\pwsh\scripts

# 2. Execute
.\install-tools.ps1
```

---

## 💬 Contribuindo

Gostaria de adicionar seus próprios scripts? Siga os passos:

1. Crie um branch para sua feature (`git checkout -b feature/meu-script`)
2. Commit suas mudanças (`git commit -am 'Adiciona novo script'`)
3. Push para o branch (`git push origin feature/meu-script`)
4. Abra um Pull Request

**Standards**:
- Adicione comentários explicativos ao código
- Inclua um exemplo de uso
- Atualize a documentação se necessário

---

## 📝 Licença

Este projeto está licenciado sob a [Licença MIT](LICENSE) - sinta-se livre para usar, modificar e distribuir.

---

## 🤝 Suporte

Encontrou um problema? Dicas e sugestões:

- 📖 Consulte a [Página oficial do PowerShell](https://aka.ms/PowerShell-Docs)
- 🔍 Procure na documentação dos respectivos projetos (Winget, Scoop)
- 💡 Abra uma issue descrevendo o problema

---

## 📚 Recursos Úteis

- [Documentação PowerShell](https://docs.microsoft.com/pt-br/powershell/)
- [Winget - GitHub](https://github.com/microsoft/winget-cli)
- [Scoop - GitHub](https://github.com/lukesampson/scoop)
- [PowerShell Gallery](https://www.powershellgallery.com/)

---

**Desenvolvido com ❤️ para a comunidade PowerShell**

---

![Wilson Hacker](./images/Wilson-Hacker-Small.png)

## ⚠️ Manifesto do Repositório: Projetos Estritamente Pessoais ⚠️

> *Se você tropeçou neste GitHub ou site, saiba que provavelmente foi por acidente, já que eu não faço a menor questão de divulgar o que construo por aqui.*

Este espaço é o meu **asilo digital**. Aqui você vai encontrar uma coleção caótica de utilitários, ferramentas, linguagens, jogos e remakes voltados para MSX, ZX-81, ZX-Spectrum e IBM-PC clássico. Antes que você comece a analisar o código ou tentar rodar alguma coisa, vamos deixar as expectativas bem alinhadas:

* 🛑 **Inutilidade Pública:** Estes projetos são de cunho estritamente pessoal. Em momento algum a minha ideia foi criar algo inovador, revolucionário ou "útil de verdade" para a humanidade. Eles existem única e exclusivamente porque me interessam.

* 🤷‍♂️ **Garantia Zero (As-Is):** Se, por algum milagre, você achar algo útil no meio disso tudo, sinta-se à vontade para usar, clonar ou modificar. Mas fique avisado: **não há absolutamente nenhuma garantia**. Se rodar, ótimo. Se queimar a sua máquina, o problema é seu.

* 🤖 **Código, IA e Terapia:** Não tenho a menor vergonha de misturar o meu próprio conhecimento de décadas com Inteligência Artificial para fazer as coisas funcionarem. O motivo é simples: isso aqui é para diversão e alívio de estresse. O objetivo final é o meu bem-estar, não a perfeição algorítmica ou agradar puristas.

* 🚫 **Ouvidoria Fechada:** Sugestões? Elas podem (ou não) ser bem-vindas, dependendo puramente do meu humor no dia. Já as críticas e "cagadas de regra", peço a gentileza de que as guarde com muito carinho para si mesmo. Se achou o código ineficiente, mal documentado ou fora dos seus padrões, recomendo fortemente que você abra o seu próprio editor, faça melhor do zero e seja muito feliz no seu próprio repositório.

---

> *Resumindo: minha única intenção é curtir meus projetos em paz e no meu próprio ritmo. Aproveite o código (ou não) e siga o seu rumo.* ✌️

---
