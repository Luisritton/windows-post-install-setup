#Requires -Version 5.1

function Import-SetupText {
    <#
    .SYNOPSIS
        Loads all texts in one language. Without -Language, follows the Windows language.
        Carrega todos os textos num idioma. Sem -Language, segue o idioma do Windows.
    #>
    [CmdletBinding()]
    param(
        [ValidateSet('en', 'pt')]
        [string]$Language
    )

    if (-not $Language) {
        $Language = if ((Get-UICulture).TwoLetterISOLanguageName -eq 'pt') { 'pt' } else { 'en' }
    }
    $script:SetupText = Import-PowerShellDataFile -LiteralPath "$PSScriptRoot\..\lang\$Language.psd1" -ErrorAction Stop
}

function Get-SetupText {
    <#
    .SYNOPSIS
        Returns one text in the loaded language and fills in {0}, {1}...
        Devolve um texto no idioma carregado e preenche {0}, {1}...
    .EXAMPLE
        Get-SetupText ConfigNotFound -Values 'C:\apps.psd1'
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory, Position = 0)]
        [string]$Key,

        [object[]]$Values
    )

    if (-not $script:SetupText.ContainsKey($Key)) {
        throw "Text not found in the language file / Texto não encontrado no arquivo de idioma: $Key"
    }
    if ($Values) { $script:SetupText[$Key] -f $Values } else { $script:SetupText[$Key] }
}
