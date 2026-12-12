#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.0.0' }

BeforeAll {
    . "$PSScriptRoot\..\src\Language.ps1"
}

Describe 'Language files / Arquivos de idioma' {
    It 'have the same keys / têm as mesmas chaves' {
        $english = Import-PowerShellDataFile "$PSScriptRoot\..\lang\en.psd1"
        $portuguese = Import-PowerShellDataFile "$PSScriptRoot\..\lang\pt.psd1"
        Compare-Object @($english.Keys) @($portuguese.Keys) | Should -BeNullOrEmpty
    }
}

Describe 'Get-SetupText' {
    It 'returns the text in the chosen language / devolve o texto no idioma escolhido' {
        Import-SetupText -Language pt
        Get-SetupText Cancelled | Should -Be 'Cancelado. Nada foi alterado.'
        Import-SetupText -Language en
        Get-SetupText Cancelled | Should -Be 'Cancelled. Nothing was changed.'
    }

    It 'fills in the values / preenche os valores' {
        Import-SetupText -Language en
        Get-SetupText UnknownProfile -Values 'x', 'base' | Should -Be "Unknown profile: 'x'. Available: base"
    }

    It 'fails for a key that does not exist / falha para uma chave que não existe' {
        Import-SetupText -Language en
        { Get-SetupText NoSuchKey } | Should -Throw '*NoSuchKey*'
    }
}
