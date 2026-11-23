# BrowserProfileSync 0.3.1.1

Correcao pontual da versao 0.3.1 fornecida pelo usuario.

## Correcao
As duas chamadas de `TrimStart` agora usam caracteres explicitamente:

```powershell
.TrimStart([char[]]@('\\','/'))
```

Isso corrige o erro de conversao do argumento `trimChars` durante a validacao SHA-256.

## Teste
Com o Edge fechado:

```powershell
pwsh -File .\BrowserProfileSync.ps1 restore `
    -Backup D:\BrowserProfileSync\XPS-20261123-141000 `
    -Browser Edge `
    -Profile "Profile 1" `
    -Apply
```

A tentativa anterior falhou antes do backup preventivo e antes de alterar o perfil.
