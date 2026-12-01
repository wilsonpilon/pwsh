#requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Position=0)]
    [ValidateSet('new','adopt','doctor','status','config','identities','identity-setup','identity-test','identity-verify')]
    [string]$Command='status',
    [Parameter(ValueFromRemainingArguments=$true)]
    [string[]]$RemainingArguments
)
$main=Join-Path $PSScriptRoot 'DevContext.ps1'
& pwsh -NoProfile -File $main -Command $Command @RemainingArguments
exit $LASTEXITCODE
