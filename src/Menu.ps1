#Requires -Version 5.1

# The questions shown when Start-Setup runs with -Interactive.
# As perguntas mostradas quando o Start-Setup roda com -Interactive.

function ConvertFrom-ProfileAnswer {
    <#
    .SYNOPSIS
        Turns an answer like "1,3" into profile names. Returns $null when it is not valid.
        Transforma uma resposta como "1,3" em nomes de perfis. Devolve $null quando é inválida.
    #>
    [CmdletBinding()]
    param(
        [AllowEmptyString()]
        [string]$Answer,

        [Parameter(Mandatory)]
        [string[]]$Available
    )

    # The comma keeps an empty or one-item list as a list / A vírgula mantém a lista como lista
    if ([string]::IsNullOrWhiteSpace($Answer)) { return , @() }

    # A plain loop, not "$chosen = foreach": there, "return" would leak the items found before the bad one.
    # Um laço simples, não "$chosen = foreach": lá, o "return" vazaria os itens achados antes do inválido.
    $chosen = New-Object System.Collections.Generic.List[string]
    foreach ($part in $Answer -split ',') {
        $number = 0
        if (-not [int]::TryParse($part.Trim(), [ref]$number) -or $number -lt 1 -or $number -gt $Available.Count) {
            return $null
        }
        $chosen.Add($Available[$number - 1])
    }
    , @($chosen | Select-Object -Unique)
}

function Read-ProfileChoice {
    <#
    .SYNOPSIS
        Asks which optional profiles to use.
        Pergunta quais perfis opcionais usar.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [hashtable]$Config
    )

    $optional = @($Config['Profiles'].Keys | Where-Object { $_ -ne 'base' } | Sort-Object)
    if ($optional.Count -eq 0) { return }

    Write-Host "`n$(Get-SetupText AskProfiles)"
    for ($i = 0; $i -lt $optional.Count; $i++) { Write-Host "  $($i + 1). $($optional[$i])" }

    while ($true) {
        $choice = ConvertFrom-ProfileAnswer -Answer (Read-Host (Get-SetupText AskProfilesHint)) -Available $optional
        if ($null -ne $choice) { return $choice }
        Write-Host (Get-SetupText AskAgain) -ForegroundColor Yellow
    }
}

function Read-SimulationChoice {
    <#
    .SYNOPSIS
        Asks between simulation and real run. Enter means simulation, the safe choice.
        Pergunta entre simulação e execução real. Enter é simulação, a opção segura.
    #>
    [CmdletBinding()]
    [OutputType([bool])]
    param()

    Write-Host "`n$(Get-SetupText AskMode)"
    Write-Host "  1. $(Get-SetupText ModeSimulation)"
    Write-Host "  2. $(Get-SetupText ModeReal)"

    while ($true) {
        switch ("$(Read-Host (Get-SetupText AskModeHint))".Trim()) {
            ''  { return $true }
            '1' { return $true }
            '2' { return $false }
        }
        Write-Host (Get-SetupText AskAgain) -ForegroundColor Yellow
    }
}

function Confirm-SetupStart {
    <#
    .SYNOPSIS
        Explains the license terms and asks for one confirmation.
        Explica os termos de licença e pede uma confirmação.
    #>
    [CmdletBinding()]
    [OutputType([bool])]
    param()

    $yes = Get-SetupText YesKey
    Write-Host "`n$(Get-SetupText TermsNotice)" -ForegroundColor Yellow
    "$(Read-Host (Get-SetupText AskConfirm -Values $yes))".Trim() -eq $yes
}
