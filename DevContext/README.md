# DevContext 0.3.4

Correcoes principais:

- `doctor` nao acessa `.Source` quando o comando nao existe;
- `Convert-Origin` corrigido, sem HTML corrompido;
- `adopt` completo para repositorios existentes;
- preserva `%LOCALAPPDATA%\DevContext\identities.json`;
- nao faz commit nem push.

## Atualizar

Substitua `DevContext.ps1` e `dev.ps1`.

## Corrigir Enterprise

```powershell
.\dev.ps1 identity-setup -Identity Enterprise
```

Use GitHub e Copilot `barneycindumel` e alias `github.com-cindumel`.

## Validar

```powershell
.\dev.ps1 doctor
.\dev.ps1 identity-test
.\dev.ps1 identity-verify -Identity Enterprise
```

## Adotar CinduOrion

```powershell
.\dev.ps1 adopt -ProjectPath E:\cinduorion -ContextModel Enterprise-Enterprise
```

Automatizado:

```powershell
.\dev.ps1 adopt -ProjectPath E:\cinduorion -ContextModel Enterprise-Enterprise -FixRemote -OpenCode
```

`dev.ps1` e apenas o wrapper curto. Ele encaminha `dev.ps1 adopt ...` para `DevContext.ps1 -Command adopt ...`.
