# BrowserProfileSync 0.3.0 - Restore Preview

Esta versao introduz o planejamento de restore seletivo em modo somente simulacao.

## Selecoes suportadas

### Somente Vivaldi
```powershell
pwsh -File .\BrowserProfileSync.ps1 restore `
    -Backup D:\BrowserProfileSync\XPS-20261123-141000 `
    -Browser Vivaldi
```

### Somente um perfil fisico do Edge
```powershell
pwsh -File .\BrowserProfileSync.ps1 restore `
    -Backup D:\BrowserProfileSync\XPS-20261123-141000 `
    -Browser Edge `
    -Profile "Profile 1"
```

### Todo o Edge
```powershell
pwsh -File .\BrowserProfileSync.ps1 restore `
    -Backup D:\BrowserProfileSync\XPS-20261123-141000 `
    -Browser Edge
```

### Tudo que existir no backup
```powershell
pwsh -File .\BrowserProfileSync.ps1 restore `
    -Backup D:\BrowserProfileSync\XPS-20261123-141000 `
    -Browser All
```

## Politica de Local State
- Restore do navegador inteiro: inclui `Local State`.
- Restore de apenas um perfil: exclui `Local State`, evitando alterar o cadastro e os nomes dos demais perfis.

## Seguranca
- A versao 0.3.0 e dry-run only.
- Nao existe `-Apply`.
- Nao copia, substitui nem remove dados.
- Detecta processos somente dos navegadores selecionados.
- Mostra origem, destino, itens, arquivos e tamanho planejados.
- `-Profile` exige um `-Browser` explicito.

O restore real ficara para uma versao posterior, depois da validacao dos planos seletivos.
