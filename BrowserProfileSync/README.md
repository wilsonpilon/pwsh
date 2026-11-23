# BrowserProfileSync 0.3.0.1 - Restore Preview corrigido

Corrige a compatibilidade com entradas de manifesto que nao possuem a propriedade opcional `FriendlyName`, como `Local State`.

## Teste Vivaldi
```powershell
pwsh -File .\BrowserProfileSync.ps1 restore `
    -Backup D:\BrowserProfileSync\XPS-20261123-141000 `
    -Browser Vivaldi
```

## Teste de um perfil do Edge
```powershell
pwsh -File .\BrowserProfileSync.ps1 restore `
    -Backup D:\BrowserProfileSync\XPS-20261123-141000 `
    -Browser Edge `
    -Profile "Profile 1"
```

A versao continua dry-run only, sem `-Apply` e sem modificacao dos perfis.
