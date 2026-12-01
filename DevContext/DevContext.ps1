#requires -Version 7.0
[CmdletBinding()]
param(
    [ValidateSet('doctor','status','config','identities','identity-setup','identity-test','identity-verify','new','adopt')]
    [string]$Command = 'doctor',
    [switch]$Json,
    [ValidateSet('Personal','Enterprise','Extra')][string]$Identity,
    [ValidateSet('Personal-Personal','Personal-Enterprise','Enterprise-Enterprise','Enterprise-Personal','Extra-Extra')][string]$ContextModel,
    [ValidateSet('Monorepo','Standalone')][string]$RepositoryMode,
    [string]$ProjectName,
    [string]$Destination,
    [string]$ProjectPath,
    [switch]$FixRemote,
    [switch]$OpenCode,
    [switch]$Force
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$script:AppName = 'DevContext'
$script:AppVersion = '0.3.4'
$script:ConfigRoot = Join-Path $env:LOCALAPPDATA $script:AppName
$script:ConfigFile = Join-Path $script:ConfigRoot 'config.json'
$script:IdentityFile = Join-Path $script:ConfigRoot 'identities.json'

function New-IdentityStore {
    [ordered]@{
        schemaVersion = 2
        updatedAt = $null
        identities = [ordered]@{
            Personal = [ordered]@{ configured=$false; git=[ordered]@{userName=$null;userEmail=$null;sshAlias=$null;githubAccount=$null}; copilot=[ordered]@{provider='GitHub';account=$null}; microsoft365=$false; isolated=$false }
            Enterprise = [ordered]@{ configured=$false; git=[ordered]@{userName=$null;userEmail=$null;sshAlias=$null;githubAccount=$null}; copilot=[ordered]@{provider='GitHub';account=$null}; microsoft365=$true; isolated=$false }
            Extra = [ordered]@{ configured=$false; git=[ordered]@{userName=$null;userEmail=$null;sshAlias=$null;githubAccount=$null}; copilot=[ordered]@{provider='GitHub';account=$null}; microsoft365=$false; isolated=$true }
        }
    }
}

function Initialize-Storage {
    if (-not (Test-Path -LiteralPath $script:ConfigRoot)) { New-Item -ItemType Directory -Path $script:ConfigRoot -Force | Out-Null }
    if (-not (Test-Path -LiteralPath $script:ConfigFile)) {
        [ordered]@{schemaVersion=2;projectRootCandidates=@('C:\dos\pwsh','D:\dos\pwsh','E:\pwsh');extraRootCandidates=@('C:\dos\extra','D:\dos\extra','E:\extra')} |
            ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $script:ConfigFile -Encoding utf8
    }
    if (-not (Test-Path -LiteralPath $script:IdentityFile)) {
        New-IdentityStore | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $script:IdentityFile -Encoding utf8
    }
}

function Read-Store {
    Initialize-Storage
    $store = Get-Content -LiteralPath $script:IdentityFile -Raw | ConvertFrom-Json -AsHashtable
    if ([int]$store.schemaVersion -lt 2) { throw "Schema antigo: $script:IdentityFile" }
    $store
}

function Write-Store([hashtable]$Store) {
    $Store.updatedAt = (Get-Date).ToString('o')
    $temp = "$script:IdentityFile.tmp"
    $Store | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $temp -Encoding utf8
    Move-Item -LiteralPath $temp -Destination $script:IdentityFile -Force
}

function Get-CommandPath([string]$Name) {
    $item = Get-Command $Name -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($null -eq $item) { return $null }
    if ($item.PSObject.Properties.Name -contains 'Source') { return $item.Source }
    if ($item.PSObject.Properties.Name -contains 'Path') { return $item.Path }
    $item.Name
}

function Invoke-Text([scriptblock]$Script) {
    try { ((& $Script 2>&1 | ForEach-Object {[string]$_}) -join "`n").Trim() } catch { '' }
}

function Get-SshAliases {
    $path = Join-Path $HOME '.ssh\config'
    if (-not (Test-Path -LiteralPath $path)) { return @() }
    $items = @(); $current = $null
    foreach ($line in Get-Content -LiteralPath $path) {
        $text = $line.Trim()
        if (-not $text -or $text.StartsWith('#')) { continue }
        if ($text -match '^(?i)Host\s+(.+)$') {
            if ($current) { $items += [pscustomobject]$current }
            $current = [ordered]@{Host=$Matches[1];HostName=$null;User=$null;IdentityFile=@()}
            continue
        }
        if ($current -and $text -match '^(?i)HostName\s+(.+)$') {$current.HostName=$Matches[1];continue}
        if ($current -and $text -match '^(?i)User\s+(.+)$') {$current.User=$Matches[1];continue}
        if ($current -and $text -match '^(?i)IdentityFile\s+(.+)$') {$current.IdentityFile+=@($Matches[1]);continue}
    }
    if ($current) { $items += [pscustomobject]$current }
    @($items | Where-Object {$_.HostName -match '(?i)github\.com' -or $_.Host -match '(?i)github'})
}

function Test-SshIdentity([string]$Alias) {
    $ssh = Get-Command ssh -ErrorAction SilentlyContinue
    if (-not $ssh) { return [pscustomobject]@{Authenticated=$false;Account=$null;ExitCode=$null;Message='ssh nao encontrado'} }
    $lines = @(& $ssh.Source -T -o BatchMode=yes -o ConnectTimeout=8 "git@$Alias" 2>&1 | ForEach-Object {[string]$_})
    $message = ($lines -join "`n").Trim(); $account = $null
    if ($message -match "(?im)Hi\s+([^!\s]+)!\s+You've successfully authenticated") {$account=$Matches[1]}
    [pscustomobject]@{Authenticated=[bool]$account;Account=$account;ExitCode=$LASTEXITCODE;Message=$message}
}

function Read-Required([string]$Prompt,[string]$Default='') {
    $suffix = if ($Default) {" [$Default]"} else {''}
    while ($true) {
        $value = Read-Host "$Prompt$suffix"
        if ([string]::IsNullOrWhiteSpace($value)) {$value=$Default}
        if (-not [string]::IsNullOrWhiteSpace($value)) {return $value.Trim()}
        Write-Host 'Valor obrigatorio.' -ForegroundColor Yellow
    }
}

function Select-FromList([string]$Prompt,[array]$Items,[string]$Property='') {
    if (-not $Items -or $Items.Count -eq 0) {return $null}
    Write-Host $Prompt -ForegroundColor Cyan
    for ($i=0; $i -lt $Items.Count; $i++) {
        $label = if ($Property) {$Items[$i].$Property} else {[string]$Items[$i]}
        Write-Host ("  [{0}] {1}" -f ($i+1),$label)
    }
    while ($true) {
        $answer=Read-Host 'Numero'; $number=0
        if ([int]::TryParse($answer,[ref]$number) -and $number -ge 1 -and $number -le $Items.Count) {return $Items[$number-1]}
        Write-Host 'Selecao invalida.' -ForegroundColor Yellow
    }
}

function Get-Context([string]$Name) {
    $all=@{
        'Personal-Personal'=@{RepositoryIdentity='Personal';CopilotIdentity='Personal';Microsoft365=$false;Color='#1F6FEB';Label='GIT PERSONAL | COPILOT PERSONAL'}
        'Personal-Enterprise'=@{RepositoryIdentity='Personal';CopilotIdentity='Enterprise';Microsoft365=$true;Color='#6F42C1';Label='GIT PERSONAL | COPILOT ENTERPRISE'}
        'Enterprise-Enterprise'=@{RepositoryIdentity='Enterprise';CopilotIdentity='Enterprise';Microsoft365=$true;Color='#8B1E1E';Label='GIT ENTERPRISE | COPILOT ENTERPRISE'}
        'Enterprise-Personal'=@{RepositoryIdentity='Enterprise';CopilotIdentity='Personal';Microsoft365=$false;Color='#B45309';Label='GIT ENTERPRISE | COPILOT PERSONAL'}
        'Extra-Extra'=@{RepositoryIdentity='Extra';CopilotIdentity='Extra';Microsoft365=$false;Color='#0F766E';Label='EXTRA ISOLATED'}
    }
    if (-not $all.ContainsKey($Name)) {throw "Contexto invalido: $Name"}
    $all[$Name]
}

function Assert-Verified([string]$IdentityName) {
    $data=(Read-Store).identities[$IdentityName]
    if (-not $data -or -not $data.configured) {throw "Identidade $IdentityName nao configurada."}
    $probe=Test-SshIdentity $data.git.sshAlias
    if (-not $probe.Authenticated) {throw "Falha SSH: $($probe.Message)"}
    if ($probe.Account -ine $data.git.githubAccount) {throw "Identity mismatch. Esperado $($data.git.githubAccount), recebido $($probe.Account)."}
    if ($IdentityName -eq 'Extra' -and -not $data.isolated) {throw 'Extra deve estar isolada.'}
    $data
}

function Safe-Name([string]$Name) {
    $safe=$Name.Trim() -replace '[<>:"/\\|?*]','-'
    $safe=$safe -replace '\s+','-'; $safe=$safe.Trim('.','-',' ')
    if ([string]::IsNullOrWhiteSpace($safe)) {throw 'Nome invalido.'}
    $safe
}

function Write-Json($Value,[string]$Path) {$Value|ConvertTo-Json -Depth 12|Set-Content -LiteralPath $Path -Encoding utf8}

function Write-ProjectFiles([string]$Root,[string]$Name,[string]$ModelName,[hashtable]$Model,$RepoIdentity,$CopilotIdentity,[string]$Mode) {
    foreach ($folder in @('.github','.vscode','docs','src','tests','tools')) {
        $path=Join-Path $Root $folder
        if (-not (Test-Path -LiteralPath $path)) {New-Item -ItemType Directory -Path $path -Force|Out-Null}
    }
    $context=[ordered]@{
        schemaVersion=1;projectName=$Name;updatedAt=(Get-Date).ToString('o');updatedBy="$script:AppName $script:AppVersion";contextModel=$ModelName;repositoryMode=$Mode
        repository=[ordered]@{identity=$Model.RepositoryIdentity;gitHubAccount=$RepoIdentity.git.githubAccount;sshAlias=$RepoIdentity.git.sshAlias;userName=$RepoIdentity.git.userName;userEmail=$RepoIdentity.git.userEmail}
        copilot=[ordered]@{identity=$Model.CopilotIdentity;provider='GitHub';account=$CopilotIdentity.copilot.account;automaticAccountSwitch=$false}
        microsoft365Copilot=[ordered]@{enabled=[bool]$Model.Microsoft365;automaticContextTransfer=$false}
        isolation=[ordered]@{required=($ModelName -eq 'Extra-Extra')}
    }
    Write-Json $context (Join-Path $Root '.project-context.json')
    $workspace=[ordered]@{folders=@(@{path='.'});settings=[ordered]@{'window.title'="$Name [$($Model.Label)]";'workbench.colorCustomizations'=[ordered]@{'titleBar.activeBackground'=$Model.Color;'titleBar.activeForeground'='#FFFFFF';'statusBar.background'=$Model.Color;'statusBar.foreground'='#FFFFFF'};'files.encoding'='utf8'};extensions=[ordered]@{recommendations=@('ms-vscode.powershell','github.copilot','github.copilot-chat')}}
    $workspacePath=Join-Path $Root "$Name.code-workspace"; Write-Json $workspace $workspacePath
    $instructions="# Copilot instructions for $Name`n`nContext: $ModelName`nRepository identity: $($RepoIdentity.git.githubAccount)`nIntended Copilot identity: $($CopilotIdentity.copilot.account)`nMicrosoft 365 Copilot allowed: $([bool]$Model.Microsoft365)`n`n- Never store credentials or private keys.`n- Confirm the GitHub Copilot account preference for this workspace."
    Set-Content -LiteralPath (Join-Path $Root '.github\copilot-instructions.md') -Value $instructions -Encoding utf8
    $start=@"
#requires -Version 7.0
`$ErrorActionPreference='Stop'
`$root=`$PSScriptRoot
`$context=Get-Content -LiteralPath (Join-Path `$root '.project-context.json') -Raw|ConvertFrom-Json
Write-Host "Project....... `$(`$context.projectName)" -ForegroundColor Cyan
Write-Host "Context....... `$(`$context.contextModel)"
Write-Host "GitHub........ `$(`$context.repository.gitHubAccount)"
Write-Host "Copilot....... `$(`$context.copilot.account)"
Write-Host "M365 Copilot.. `$(`$context.microsoft365Copilot.enabled)"
Write-Host "Confirm Copilot account preference: `$(`$context.copilot.account)" -ForegroundColor Yellow
`$workspace=Join-Path `$root '$Name.code-workspace'
& code --new-window `$workspace
"@
    Set-Content -LiteralPath (Join-Path $Root 'Start-Dev.ps1') -Value $start -Encoding utf8
    [pscustomobject]@{Context=$context;WorkspacePath=$workspacePath}
}

function Invoke-Doctor {
    $report=[pscustomobject]@{
        App="$script:AppName $script:AppVersion"
        PowerShell=[pscustomobject]@{Version=$PSVersionTable.PSVersion.ToString();Edition=$PSVersionTable.PSEdition;Path=(Get-CommandPath 'pwsh')}
        Tools=[pscustomobject]@{Git=(Get-CommandPath 'git');GitHubCli=(Get-CommandPath 'gh');VSCode=(Get-CommandPath 'code');SSH=(Get-CommandPath 'ssh');Copilot=(Get-CommandPath 'copilot')}
        ConfigFile=$script:ConfigFile;IdentityFile=$script:IdentityFile
    }
    if ($Json) {$report|ConvertTo-Json -Depth 6} else {$report|Format-List}
}

function Invoke-IdentitySetup {
    $store=Read-Store; $aliases=@(Get-SshAliases); $names=if($Identity){@($Identity)}else{@('Personal','Enterprise','Extra')}
    foreach ($name in $names) {
        Write-Host "`nIdentity Setup: $name" -ForegroundColor Cyan
        $data=$store.identities[$name]
        $data.git.userName=Read-Required 'Git user.name' $data.git.userName
        $data.git.userEmail=Read-Required 'Git user.email' $data.git.userEmail
        $selected=Select-FromList 'Selecione o alias SSH:' $aliases 'Host'; if(-not$selected){throw'Nenhum alias encontrado.'}
        $data.git.sshAlias=$selected.Host
        $data.git.githubAccount=Read-Required 'Nome da conta GitHub' $data.git.githubAccount
        $defaultCopilot=if($data.copilot.account){$data.copilot.account}else{$data.git.githubAccount}
        $data.copilot.account=Read-Required 'Conta GitHub Copilot pretendida' $defaultCopilot
        $data.copilot.provider='GitHub';$data.microsoft365=($name -eq 'Enterprise');$data.isolated=($name -eq 'Extra');$data.configured=$true
        $store.identities[$name]=$data
    }
    Write-Store $store; $store|ConvertTo-Json -Depth 10
}

function Invoke-IdentityTest {
    $store=Read-Store;$aliases=@(Get-SshAliases);$names=if($Identity){@($Identity)}else{@('Personal','Enterprise','Extra')}
    $results=foreach($name in $names){$d=$store.identities[$name];$issues=@();if(-not$d.configured){$issues+='Not configured'};if(-not$d.git.userName){$issues+='Missing user.name'};if(-not$d.git.userEmail){$issues+='Missing user.email'};if(-not($aliases|Where-Object Host -eq $d.git.sshAlias)){$issues+='SSH alias not found'};if($name-eq'Extra'-and-not$d.isolated){$issues+='Extra must be isolated'};[pscustomobject]@{Identity=$name;Configured=[bool]$d.configured;GitHubAccount=$d.git.githubAccount;SshAlias=$d.git.sshAlias;CopilotAccount=$d.copilot.account;Microsoft365=[bool]$d.microsoft365;Isolated=[bool]$d.isolated;Valid=($issues.Count-eq0);Issues=$issues}}
    if($Json){$results|ConvertTo-Json -Depth 8}else{$results|Format-Table Identity,Configured,GitHubAccount,SshAlias,CopilotAccount,Microsoft365,Isolated,Valid -AutoSize}
}

function Invoke-IdentityVerify {
    $store=Read-Store;$names=if($Identity){@($Identity)}else{@('Personal','Enterprise','Extra')}
    $results=foreach($name in $names){$d=$store.identities[$name];$probe=Test-SshIdentity $d.git.sshAlias;$match=$probe.Authenticated-and($probe.Account-ieq$d.git.githubAccount);$isolation=($name-ne'Extra')-or[bool]$d.isolated;$state=if(-not$probe.Authenticated){'SSH_FAILED'}elseif(-not$match){'IDENTITY_MISMATCH'}elseif(-not$isolation){'ISOLATION_FAILED'}else{'PASS'};[pscustomobject]@{Identity=$name;Expected=$d.git.githubAccount;SshAlias=$d.git.sshAlias;Authenticated=$probe.Account;AccountMatch=$match;IsolationValid=$isolation;Result=$state}}
    $overall=if(@($results|Where-Object Result -ne 'PASS').Count-eq0){'VERIFIED'}else{'FAILED'}
    if($Json){[pscustomobject]@{App="$script:AppName $script:AppVersion";Overall=$overall;Results=$results}|ConvertTo-Json -Depth 8}else{$results|Format-Table Identity,Expected,SshAlias,Authenticated,AccountMatch,IsolationValid,Result -AutoSize;Write-Host "Overall: $overall" -ForegroundColor $(if($overall-eq'VERIFIED'){'Green'}else{'Red'})}
}

function Convert-Origin([string]$Origin,[string]$Alias) {
    if($Origin -match '^git@github\.com:(.+)$'){return "git@$Alias`:$($Matches[1])"}
    if($Origin -match '^https://github\.com/(.+?)(?:\.git)?$'){return "git@$Alias`:$($Matches[1]).git"}
    if($Origin -match '^git@[^:]+:(.+)$'){return "git@$Alias`:$($Matches[1])"}
    $Origin
}

function Invoke-Adopt {
    $root=if($ProjectPath){[IO.Path]::GetFullPath($ProjectPath)}else{(Get-Location).Path}
    if (-not (Test-Path -LiteralPath (Join-Path $root '.git'))) { throw "Nao e repositorio standalone: $root" }
    $modelName=if($ContextModel){$ContextModel}else{Select-FromList 'Selecione o contexto:' @('Personal-Personal','Personal-Enterprise','Enterprise-Enterprise','Enterprise-Personal','Extra-Extra')}
    $model=Get-Context $modelName;$repo=Assert-Verified $model.RepositoryIdentity;$store=Read-Store;$copilot=$store.identities[$model.CopilotIdentity]
    $name=Safe-Name $(if($ProjectName){$ProjectName}else{Split-Path $root -Leaf})
    git -C $root config --local user.name $repo.git.userName;git -C $root config --local user.email $repo.git.userEmail
    $origin=Invoke-Text {git -C $root remote get-url origin};$newOrigin=$origin
    if($origin){$newOrigin=Convert-Origin $origin $repo.git.sshAlias;if($newOrigin-ne$origin){if($FixRemote-or$Force){git -C $root remote set-url origin $newOrigin}else{Write-Host "Origin atual.... $origin";Write-Host "Origin sugerido. $newOrigin" -ForegroundColor Yellow;$answer=Read-Host 'Alterar? [S/n]';if([string]::IsNullOrWhiteSpace($answer)-or$answer-match'^(?i)s|sim|y|yes$'){git -C $root remote set-url origin $newOrigin}}}}
    $output=Write-ProjectFiles $root $name $modelName $model $repo $copilot 'Standalone'
    Write-Host 'Projeto adotado.' -ForegroundColor Green;Write-Host "GitHub..... $($repo.git.githubAccount)";Write-Host "Copilot.... $($copilot.copilot.account)";Write-Host "Origin..... $(Invoke-Text {git -C $root remote get-url origin})";Write-Host "Workspace.. $($output.WorkspacePath)"
    if($OpenCode){& code --new-window $output.WorkspacePath}
}

function Invoke-New {
    $modelName=if($ContextModel){$ContextModel}else{Select-FromList 'Selecione o contexto:' @('Personal-Personal','Personal-Enterprise','Enterprise-Enterprise','Enterprise-Personal','Extra-Extra')}
    $model=Get-Context $modelName;$repo=Assert-Verified $model.RepositoryIdentity;$store=Read-Store;$copilot=$store.identities[$model.CopilotIdentity]
    $name=Safe-Name $(if($ProjectName){$ProjectName}else{Read-Host 'Nome do projeto'});$mode=if($RepositoryMode){$RepositoryMode}else{Select-FromList 'Modo:' @('Monorepo','Standalone')}
    if($modelName-eq'Extra-Extra'-and$mode-eq'Monorepo'){throw'Extra exige Standalone.'}
    $target=$Destination;if(-not$target){$base=Read-Required 'Diretorio-base';$target=Join-Path $base $name}
    if(Test-Path -LiteralPath $target){if(@(Get-ChildItem -LiteralPath $target -Force).Count-gt0){throw"Destino nao vazio: $target"}}else{New-Item -ItemType Directory -Path $target -Force|Out-Null}
    if($mode-eq'Standalone'){git -C $target init|Out-Null;git -C $target config --local user.name $repo.git.userName;git -C $target config --local user.email $repo.git.userEmail}
    $output=Write-ProjectFiles $target $name $modelName $model $repo $copilot $mode;Write-Host "Projeto criado: $target" -ForegroundColor Green;Write-Host "Workspace: $($output.WorkspacePath)"
}

Initialize-Storage
switch($Command){
    'doctor'{Invoke-Doctor}
    'status'{Invoke-Doctor}
    'config'{Get-Content -LiteralPath $script:ConfigFile -Raw}
    'identities'{Read-Store|ConvertTo-Json -Depth 10}
    'identity-setup'{Invoke-IdentitySetup}
    'identity-test'{Invoke-IdentityTest}
    'identity-verify'{Invoke-IdentityVerify}
    'new'{Invoke-New}
    'adopt'{Invoke-Adopt}
}
