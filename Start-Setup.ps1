#Requires -Version 5.1

<#
.SYNOPSIS
    Prepares a freshly formatted Windows PC: installs apps, copies files and writes a report.
    Prepara um PC com Windows recém-formatado: instala apps, copia arquivos e gera um relatório.
.PARAMETER ProfileName
    Optional profiles to add to base. / Perfis opcionais para somar ao base.
.PARAMETER ConfigPath
    App list. Default: config\apps.local.psd1, or the example if it does not exist.
    Lista de apps. Padrão: config\apps.local.psd1, ou o exemplo se ela não existir.
.PARAMETER Language
    en or/ou pt. Default: the Windows language. / Padrão: o idioma do Windows.
.PARAMETER ReportFolder
    Where to save the report. Default: reports. / Onde salvar o relatório. Padrão: reports.
.PARAMETER Interactive
    Asks for the profiles and the mode. Start-Setup.cmd uses it.
    Pergunta os perfis e o modo. O Start-Setup.cmd usa esta opção.
.PARAMETER AcceptTerms
    Accepts the app license terms without asking. / Aceita os termos de licença dos apps sem perguntar.
.PARAMETER WhatIf
    Simulation: shows what would be done. / Simulação: mostra o que seria feito.
.EXAMPLE
    .\Start-Setup.ps1 -WhatIf
.EXAMPLE
    .\Start-Setup.ps1 -ProfileName example -AcceptTerms
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string[]]$ProfileName = @(),
    [string]$ConfigPath,
    [ValidateSet('en', 'pt')] [string]$Language,
    [string]$ReportFolder,
    [switch]$Interactive,
    [switch]$AcceptTerms
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# Set here, not in param(): PowerShell 5.1 can leave $PSScriptRoot empty there.
# Definido aqui, não no param(): lá o PowerShell 5.1 pode deixar $PSScriptRoot vazio.
if (-not $ReportFolder) { $ReportFolder = "$PSScriptRoot\reports" }

foreach ($part in 'Language', 'Config', 'Menu', 'Checks', 'Apps', 'Files', 'Report') {
    . "$PSScriptRoot\src\$part.ps1"
}

function Write-ItemResult {
    # One line on screen per item, in the color of its result.
    # Uma linha na tela por item, na cor do resultado.
    param($Result)

    $color = switch ($Result.Status) {
        { $_ -in 'Passed', 'Installed', 'Copied', 'Created' } { 'Green' }
        'Failed' { 'Red' }
        { $_ -in 'Skipped', 'Simulated' } { 'Yellow' }
        default { 'Gray' }
    }
    Write-Host "  $($Result.Name): $(Get-SetupText $Result.Status)  $($Result.Message)" -ForegroundColor $color
}

# --- 1. Language, app list and choices / Idioma, lista de apps e escolhas
$languageChoice = @{}
if ($Language) { $languageChoice.Language = $Language }
Import-SetupText @languageChoice

if (-not $ConfigPath) {
    $ConfigPath = "$PSScriptRoot\config\apps.local.psd1"
    if (-not (Test-Path -LiteralPath $ConfigPath)) { $ConfigPath = "$PSScriptRoot\config\apps.example.psd1" }
}

Write-Host (Get-SetupText ScreenTitle) -ForegroundColor Cyan
Write-Host (Get-SetupText ScreenConfig -Values $ConfigPath)

# Keep the choice in $simulation and pass -WhatIf only to the functions that change the PC.
# Otherwise Windows modules loaded by the script would print their own "What if" lines.
# Guarda a escolha em $simulation e passa -WhatIf só para as funções que mudam o PC.
# Senão, módulos do Windows carregados pelo script mostrariam linhas "What if" próprias.
$simulation = [bool]$WhatIfPreference
$WhatIfPreference = $false

try {
    $config = Import-SetupConfig -Path $ConfigPath
    if ($Interactive) {
        $ProfileName = @(Read-ProfileChoice -Config $config)
        if (-not $simulation) { $simulation = Read-SimulationChoice }
    }
    $apps = @(Get-ProfileItem -Config $config -Section Apps -ProfileName $ProfileName)
    $files = @(Get-ProfileItem -Config $config -Section Files -ProfileName $ProfileName)
    $shortcuts = @(Get-ProfileItem -Config $config -Section Shortcuts -ProfileName $ProfileName)
    $manualSteps = @(Get-ProfileItem -Config $config -Section ManualSteps -ProfileName $ProfileName)
}
catch {
    Write-Host $_.Exception.Message -ForegroundColor Red
    exit 1
}
if ($simulation) { Write-Host "`n$(Get-SetupText SimulationNote)" -ForegroundColor Yellow }

# --- 2. Checks / Verificações
$startedAt = Get-Date
Write-Host "`n$(Get-SetupText Checks)" -ForegroundColor Cyan
$checks = @(Get-SetupCheck)
foreach ($check in $checks) {
    Write-ItemResult ([PSCustomObject]@{
        Name    = Get-SetupText "Check$($check.Name)"
        Status  = if ($check.Passed) { 'Passed' } else { 'Failed' }
        Message = $check.Message
    })
}

$failedChecks = @($checks | Where-Object { -not $_.Passed })
$adminFailed = @($failedChecks | Where-Object { $_.Name -eq 'Administrator' }).Count -gt 0
if ($simulation -and $adminFailed) {
    # A simulation changes nothing, so it does not need administrator rights.
    # A simulação não muda nada, então não precisa de permissão de administrador.
    Write-Host "  $(Get-SetupText SimulationWithoutAdmin)" -ForegroundColor Yellow
    $failedChecks = @($failedChecks | Where-Object { $_.Name -ne 'Administrator' })
}
if ($failedChecks.Count -gt 0) {
    Write-Host "`n$(Get-SetupText StoppedByChecks)" -ForegroundColor Red
    exit 1
}

# --- 3. Show the list and confirm / Mostrar a lista e confirmar
if (-not $simulation) {
    Write-Host "`n$(Get-SetupText ScreenPlan)" -ForegroundColor Cyan
    foreach ($app in $apps) { Write-Host "  $($app.Name) [$($app.Id)]" }
    foreach ($file in $files) { Write-Host "  $($file.Source) -> $($file.Destination)" }
    foreach ($shortcut in $shortcuts) { Write-Host "  $($shortcut.Name).lnk" }

    if (-not $AcceptTerms -and -not (Confirm-SetupStart)) {
        Write-Host (Get-SetupText Cancelled)
        exit 1
    }
    # The time spent reading and answering does not count / O tempo lendo e respondendo não conta
    $startedAt = Get-Date
}

# --- 4. Do the work, one item at a time / Fazer o trabalho, um item por vez
Write-Host "`n$(Get-SetupText ScreenProgress)" -ForegroundColor Cyan
$appResults = @(foreach ($app in $apps) {
    Write-Host "  $($app.Name)..."
    $result = Install-SetupApp -App $app -WhatIf:$simulation
    Write-ItemResult $result
    $result
})

# Shortcuts come last because they point to apps installed above.
# Os atalhos vêm por último porque apontam para apps instalados acima.
$fileResults = @(foreach ($file in $files) {
    $result = Copy-SetupFile -File $file -SourceFolder "$PSScriptRoot\files" -WhatIf:$simulation
    Write-ItemResult $result
    $result
})
$shortcutResults = @(foreach ($shortcut in $shortcuts) {
    $result = Add-SetupShortcut -Shortcut $shortcut -WhatIf:$simulation
    Write-ItemResult $result
    $result
})

# --- 5. Report / Relatório
$reportData = @{
    StartedAt   = $startedAt
    Simulation  = $simulation
    ProfileName = @('base') + $ProfileName
    Checks      = $checks
    Apps        = $appResults
    Files       = $fileResults
    Shortcuts   = $shortcutResults
    ManualSteps = $manualSteps
}
$paths = Export-SetupReport -Report (New-SetupReport @reportData) -Folder $ReportFolder

if ($manualSteps.Count -gt 0) {
    Write-Host "`n$(Get-SetupText ManualSteps)" -ForegroundColor Cyan
    foreach ($step in $manualSteps) { Write-Host "  [ ] $step" }
}
Write-Host "`n$(Get-SetupText ReportSaved -Values $paths.Html)" -ForegroundColor Cyan

# Exit code 1 tells other programs that something failed.
# O código de saída 1 avisa outros programas que algo falhou.
if (@($appResults + $fileResults + $shortcutResults | Where-Object { $_.Status -eq 'Failed' }).Count -gt 0) { exit 1 }
exit 0
