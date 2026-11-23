#requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Position=0)]
    [ValidateSet('restore','help')]
    [string]$Command='help',

    [string]$Backup,

    [ValidateSet('All','Edge','Chrome','Vivaldi')]
    [string]$Browser='All',

    [string]$Profile,

    [switch]$Apply
)

Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$Script:AppName='BrowserProfileSync'
$Script:Version='0.3.1.1'

function Write-BpsHeader {
    Write-Host ''
    Write-Host "$Script:AppName $Script:Version" -ForegroundColor Cyan
    Write-Host ('='*60) -ForegroundColor DarkGray
    Write-Host ''
}

function Write-BpsCheck {
    param(
        [string]$Name,
        [ValidateSet('PASS','WARN','FAIL','INFO')][string]$Result,
        [string]$Detail=''
    )
    $color=switch($Result){
        'PASS'{'Green'}
        'WARN'{'Yellow'}
        'FAIL'{'Red'}
        'INFO'{'Cyan'}
    }
    Write-Host ('{0,-40}' -f $Name) -NoNewline
    Write-Host ('{0,-8}' -f "[$Result]") -ForegroundColor $color
    if(-not [string]::IsNullOrWhiteSpace($Detail)){
        Write-Host (' '*42+$Detail) -ForegroundColor DarkGray
    }
}

function Format-BpsSize {
    param([int64]$Bytes)
    if($Bytes-ge 1GB){return '{0:N2} GB' -f ($Bytes/1GB)}
    if($Bytes-ge 1MB){return '{0:N2} MB' -f ($Bytes/1MB)}
    if($Bytes-ge 1KB){return '{0:N2} KB' -f ($Bytes/1KB)}
    return "$Bytes B"
}

function Get-BpsBrowserDefinition {
    param([ValidateSet('Edge','Chrome','Vivaldi')][string]$Key)
    $local=[Environment]::GetFolderPath('LocalApplicationData')
    switch($Key){
        'Edge' {return [pscustomobject]@{Key='Edge';ManifestName='Microsoft Edge';Process='msedge';UserData=(Join-Path $local 'Microsoft\Edge\User Data')}}
        'Chrome' {return [pscustomobject]@{Key='Chrome';ManifestName='Google Chrome';Process='chrome';UserData=(Join-Path $local 'Google\Chrome\User Data')}}
        'Vivaldi' {return [pscustomobject]@{Key='Vivaldi';ManifestName='Vivaldi';Process='vivaldi';UserData=(Join-Path $local 'Vivaldi\User Data')}}
    }
}

function Get-BpsSelectedDefinitions {
    if($Browser-eq'All'){
        return @(
            Get-BpsBrowserDefinition Edge
            Get-BpsBrowserDefinition Chrome
            Get-BpsBrowserDefinition Vivaldi
        )
    }
    return @(Get-BpsBrowserDefinition $Browser)
}

function Resolve-BpsBackupItemPath {
    param($Manifest,$Item,[string]$CurrentBackupRoot)
    $target=[string]$Item.Target
    if([string]::IsNullOrWhiteSpace($target)){$target=[string]$Item.Destination}
    if([string]::IsNullOrWhiteSpace($target)){return $null}
    $recorded=[string]$Manifest.BackupRoot
    if(-not [string]::IsNullOrWhiteSpace($recorded)-and $target.StartsWith($recorded,[StringComparison]::OrdinalIgnoreCase)){
        $relative=$target.Substring($recorded.Length).TrimStart([char[]]@('\','/'))
        return (Join-Path $CurrentBackupRoot $relative)
    }
    return $target
}

function Get-BpsFileInventory {
    param([Parameter(Mandatory)][string]$Path)
    $base=if(Test-Path -LiteralPath $Path -PathType Container){$Path}else{Split-Path -Parent $Path}
    $files=if(Test-Path -LiteralPath $Path -PathType Leaf){@(Get-Item -LiteralPath $Path)}else{@(Get-ChildItem -LiteralPath $Path -File -Recurse -Force -ErrorAction Stop)}
    $rows=@()
    foreach($file in $files){
        $relative=if(Test-Path -LiteralPath $Path -PathType Leaf){$file.Name}else{$file.FullName.Substring($base.Length).TrimStart([char[]]@('\','/'))}
        $hash=(Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256 -ErrorAction Stop).Hash.ToUpperInvariant()
        $rows+=[pscustomobject]@{Path=$relative;Bytes=[int64]$file.Length;SHA256=$hash}
    }
    return @($rows|Sort-Object Path)
}

function Test-BpsManifestItemHash {
    param([Parameter(Mandatory)]$Item,[Parameter(Mandatory)][string]$Source)
    if(-not(Test-Path -LiteralPath $Source)){return $false}
    $expected=@($Item.Hashes)
    if($expected.Count-eq 0){
        $files=if(Test-Path -LiteralPath $Source -PathType Leaf){1}else{@(Get-ChildItem -LiteralPath $Source -File -Recurse -Force).Count}
        $bytes=if(Test-Path -LiteralPath $Source -PathType Leaf){[int64](Get-Item -LiteralPath $Source).Length}else{[int64]((Get-ChildItem -LiteralPath $Source -File -Recurse -Force|Measure-Object Length -Sum).Sum)}
        return ($files-eq[int64]$Item.Files-and$bytes-eq[int64]$Item.Bytes)
    }
    $actual=@(Get-BpsFileInventory -Path $Source)
    if($actual.Count-ne$expected.Count){return $false}
    $map=@{}
    foreach($hash in $expected){$map[[string]$hash.Path]=[string]$hash.SHA256}
    foreach($hash in $actual){
        if(-not$map.ContainsKey([string]$hash.Path)){return $false}
        if($map[[string]$hash.Path]-ne[string]$hash.SHA256){return $false}
    }
    return $true
}

function Copy-BpsRestoreObject {
    param([Parameter(Mandatory)][string]$Source,[Parameter(Mandatory)][string]$Destination)
    $parent=Split-Path -Parent $Destination
    if(-not(Test-Path -LiteralPath $parent -PathType Container)){New-Item -ItemType Directory -Path $parent -Force|Out-Null}
    if(Test-Path -LiteralPath $Destination){Remove-Item -LiteralPath $Destination -Recurse -Force -ErrorAction Stop}
    if(Test-Path -LiteralPath $Source -PathType Container){
        New-Item -ItemType Directory -Path $Destination -Force|Out-Null
        Get-ChildItem -LiteralPath $Source -Force|Copy-Item -Destination $Destination -Recurse -Force -ErrorAction Stop
    }else{
        Copy-Item -LiteralPath $Source -Destination $Destination -Force -ErrorAction Stop
    }
}

function Invoke-BpsRestorePreview {
    Write-BpsHeader
    Write-Host 'Restore preview'
    Write-Host '---------------' -ForegroundColor DarkGray

    if([string]::IsNullOrWhiteSpace($Backup)){Write-BpsCheck 'Restore' 'FAIL' 'Use -Backup <backup-folder>.';return 70}
    if(-not(Test-Path -LiteralPath $Backup -PathType Container)){Write-BpsCheck 'Restore' 'FAIL' "Backup folder does not exist: $Backup";return 71}
    if(-not [string]::IsNullOrWhiteSpace($Profile)-and $Browser-eq'All'){Write-BpsCheck 'Selection' 'FAIL' '-Profile requires one explicit -Browser.';return 72}

    $root=(Resolve-Path -LiteralPath $Backup).Path
    $manifestPath=Join-Path $root 'manifest.json'
    if(-not(Test-Path -LiteralPath $manifestPath -PathType Leaf)){Write-BpsCheck 'Manifest' 'FAIL' 'manifest.json not found.';return 73}

    $manifest=Get-Content -LiteralPath $manifestPath -Raw -Encoding UTF8|ConvertFrom-Json
    if([string]$manifest.Status-ne'Complete'){Write-BpsCheck 'Manifest' 'FAIL' "Backup status is not Complete: $($manifest.Status)";return 74}

    Write-BpsCheck 'Mode' $(if($Apply){'WARN'}else{'INFO'}) $(if($Apply){'APPLY - selected profile data will be replaced.'}else{'DRY-RUN ONLY - no profile data will be modified.'})
    Write-BpsCheck 'Backup' 'PASS' $root
    Write-BpsCheck 'Backup version' 'INFO' ([string]$manifest.ApplicationVersion)
    Write-BpsCheck 'Integrity' 'INFO' ([string]$manifest.Verification)
    Write-BpsCheck 'Browser selection' 'INFO' $Browser
    Write-BpsCheck 'Profile selection' 'INFO' $(if([string]::IsNullOrWhiteSpace($Profile)){'All profiles in selected browser(s)'}else{$Profile})

    $definitions=@(Get-BpsSelectedDefinitions)
    $running=@()
    foreach($definition in $definitions){
        $processes=@(Get-Process -Name $definition.Process -ErrorAction SilentlyContinue)
        if($processes.Count){$running+=[pscustomobject]@{Name=$definition.ManifestName;Count=$processes.Count}}
    }
    if($running.Count){
        Write-BpsCheck 'Restore readiness' 'WARN' 'BLOCKED: selected browser processes are running.'
        foreach($entry in $running){Write-BpsCheck "  $($entry.Name)" 'INFO' "$($entry.Count) process(es)"}
    }else{Write-BpsCheck 'Restore readiness' 'PASS' 'READY for a future applied restore.'}

    $selected=@()
    foreach($definition in $definitions){
        $browserItems=@($manifest.Items|Where-Object{[string]$_.Browser-eq$definition.ManifestName})
        if(-not [string]::IsNullOrWhiteSpace($Profile)){$browserItems=@($browserItems|Where-Object{[string]$_.Profile-eq$Profile})}
        foreach($item in $browserItems){
            if([string]::IsNullOrWhiteSpace([string]$item.Profile)){
                if(-not [string]::IsNullOrWhiteSpace($Profile)){continue}
                $destination=Join-Path $definition.UserData ([string]$item.Item)
            }else{$destination=Join-Path $definition.UserData (Join-Path ([string]$item.Profile) ([string]$item.Item))}
            $source=Resolve-BpsBackupItemPath -Manifest $manifest -Item $item -CurrentBackupRoot $root
            $friendlyName=$null
            if($item.PSObject.Properties.Name -contains 'FriendlyName'){$friendlyName=[string]$item.FriendlyName}
            $selected+=[pscustomobject]@{Browser=$definition.ManifestName;Profile=[string]$item.Profile;FriendlyName=$friendlyName;Item=[string]$item.Item;Source=$source;Destination=$destination;Files=[int64]$item.Files;Bytes=[int64]$item.Bytes}
        }
    }

    if(-not $selected.Count){Write-BpsCheck 'Selection' 'FAIL' 'No manifest items match the requested browser/profile.';return 75}

    Write-Host ''
    Write-Host 'Restore plan'
    Write-Host '------------' -ForegroundColor DarkGray
    $groups=$selected|Group-Object Browser,Profile
    foreach($group in $groups){
        $first=$group.Group[0]
        $label=$first.Browser
        if(-not [string]::IsNullOrWhiteSpace($first.Profile)){$label+=" / $($first.Profile)";if(-not [string]::IsNullOrWhiteSpace($first.FriendlyName)){$label+=" - $($first.FriendlyName)"}}else{$label+=' / browser metadata'}
        $groupBytes=[int64](($group.Group|Measure-Object Bytes -Sum).Sum)
        $groupFiles=[int64](($group.Group|Measure-Object Files -Sum).Sum)
        Write-BpsCheck $label 'INFO' "$groupFiles file(s) | $(Format-BpsSize $groupBytes)"
        foreach($item in $group.Group){Write-BpsCheck "  $($item.Item)" 'INFO' $item.Destination}
    }

    $totalFiles=[int64](($selected|Measure-Object Files -Sum).Sum)
    $totalBytes=[int64](($selected|Measure-Object Bytes -Sum).Sum)
    Write-Host ''
    Write-BpsCheck 'Items selected' 'INFO' ([string]$selected.Count)
    Write-BpsCheck 'Files planned' 'INFO' ([string]$totalFiles)
    Write-BpsCheck 'Data planned' 'INFO' (Format-BpsSize $totalBytes)
    Write-BpsCheck 'Local State policy' 'INFO' $(if([string]::IsNullOrWhiteSpace($Profile)){'Included for whole-browser restore.'}else{'Excluded for single-profile restore.'})

    if(-not$Apply){Write-BpsCheck 'Changes performed' 'PASS' 'NO - dry-run mode.';return 0}
    if($running.Count){Write-BpsCheck 'Restore' 'FAIL' 'Apply blocked because selected browser processes are running.';return 76}

    Write-Host ''
    Write-Host 'Source validation'
    Write-Host '-----------------' -ForegroundColor DarkGray
    $manifestItems=@($manifest.Items)
    foreach($plan in $selected){
        $manifestItem=$manifestItems|Where-Object{[string]$_.Browser-eq$plan.Browser-and[string]$_.Profile-eq$plan.Profile-and[string]$_.Item-eq$plan.Item}|Select-Object -First 1
        if($null-eq$manifestItem){Write-BpsCheck $plan.Item 'FAIL' 'Manifest entry not found.';return 77}
        if(-not(Test-BpsManifestItemHash -Item $manifestItem -Source $plan.Source)){Write-BpsCheck $plan.Item 'FAIL' 'Backup source integrity validation failed.';return 78}
    }
    Write-BpsCheck 'Backup source integrity' 'PASS' 'All selected source items validated.'

    $safetyRoot=Join-Path (Split-Path -Parent $root) ("_PreRestore\$([Environment]::MachineName)-$(Get-Date -Format 'yyyyMMdd-HHmmss')")
    New-Item -ItemType Directory -Path $safetyRoot -Force|Out-Null
    $safetyItems=@()

    Write-Host ''
    Write-Host 'Preventive backup'
    Write-Host '-----------------' -ForegroundColor DarkGray
    foreach($plan in $selected){
        if(Test-Path -LiteralPath $plan.Destination){
            $relative=Join-Path ($plan.Browser-replace'[^A-Za-z0-9._-]','_') $(if([string]::IsNullOrWhiteSpace($plan.Profile)){Join-Path '_BrowserMetadata' $plan.Item}else{Join-Path $plan.Profile $plan.Item})
            $safeTarget=Join-Path $safetyRoot $relative
            $safeParent=Split-Path -Parent $safeTarget
            if(-not(Test-Path -LiteralPath $safeParent)){New-Item -ItemType Directory -Path $safeParent -Force|Out-Null}
            if(Test-Path -LiteralPath $plan.Destination -PathType Container){New-Item -ItemType Directory -Path $safeTarget -Force|Out-Null;Get-ChildItem -LiteralPath $plan.Destination -Force|Copy-Item -Destination $safeTarget -Recurse -Force -ErrorAction Stop}else{Copy-Item -LiteralPath $plan.Destination -Destination $safeTarget -Force -ErrorAction Stop}
            $safetyItems+=[pscustomobject]@{Original=$plan.Destination;SafetyCopy=$safeTarget}
        }
    }
    [ordered]@{Application=$Script:AppName;ApplicationVersion=$Script:Version;CreatedUtc=(Get-Date).ToUniversalTime().ToString('o');SourceBackup=$root;Browser=$Browser;Profile=$Profile;Items=$safetyItems}|ConvertTo-Json -Depth 6|Set-Content -LiteralPath (Join-Path $safetyRoot 'prerestore-manifest.json') -Encoding UTF8
    Write-BpsCheck 'Preventive backup' 'PASS' $safetyRoot

    Write-Host ''
    Write-Host 'Applying restore'
    Write-Host '----------------' -ForegroundColor DarkGray
    foreach($plan in $selected){
        Copy-BpsRestoreObject -Source $plan.Source -Destination $plan.Destination
        $manifestItem=$manifestItems|Where-Object{[string]$_.Browser-eq$plan.Browser-and[string]$_.Profile-eq$plan.Profile-and[string]$_.Item-eq$plan.Item}|Select-Object -First 1
        if(-not(Test-BpsManifestItemHash -Item $manifestItem -Source $plan.Destination)){Write-BpsCheck $plan.Item 'FAIL' 'Post-restore verification failed. Preventive backup was preserved.';return 79}
        Write-BpsCheck $plan.Item 'PASS' 'Restored and verified.'
    }

    Write-BpsCheck 'Restore' 'PASS' 'Selected browser data restored and verified.'
    Write-BpsCheck 'Changes performed' 'WARN' 'YES'
    Write-BpsCheck 'Rollback source' 'INFO' $safetyRoot
    return 0
}

function Show-BpsHelp {
    Write-BpsHeader
    Write-Host 'Selective restore:'
    Write-Host '  restore -Backup <folder> -Browser Vivaldi'
    Write-Host '  restore -Backup <folder> -Browser Edge -Profile "Profile 1"'
    Write-Host '  restore -Backup <folder> -Browser Edge -Profile "Profile 1" -Apply'
}

try{
    switch($Command){
        'restore' {$code=Invoke-BpsRestorePreview;exit $code}
        'help' {Show-BpsHelp;exit 0}
    }
}catch{
    Write-Host $_.Exception.Message -ForegroundColor Red
    exit 1
}
