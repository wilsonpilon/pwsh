# BrowserProfileSync 0.3.2

Versao consolidada com todos os comandos validados:

- `doctor`
- `config [-Destination caminho]`
- `backup [-Destination caminho]`
- `verify -Backup caminho`
- `list`
- `status`
- `retention [-Keep N] [-Apply]`
- `restore -Backup caminho -Browser All|Edge|Chrome|Vivaldi [-Profile "Profile N"] [-Apply]`

## Restore seletivo

Vivaldi inteiro:
```powershell
pwsh -File .\BrowserProfileSync.ps1 restore -Backup D:\BrowserProfileSync\XPS-20261123-141000 -Browser Vivaldi
```

Somente um perfil do Edge:
```powershell
pwsh -File .\BrowserProfileSync.ps1 restore -Backup D:\BrowserProfileSync\XPS-20261123-141000 -Browser Edge -Profile "Profile 1"
```

Sem `-Apply`, retention e restore sao simulacoes. O restore real valida SHA-256, cria `_PreRestore`, substitui somente os itens selecionados e valida novamente.
