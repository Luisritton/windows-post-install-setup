#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.0.0' }

BeforeAll {
    . "$PSScriptRoot\..\src\Language.ps1"
    . "$PSScriptRoot\..\src\Menu.ps1"
    Import-SetupText -Language en
    Mock Write-Host { }
}

Describe 'ConvertFrom-ProfileAnswer' {
    It 'reads "<Answer>" as "<Expected>" / lê "<Answer>" como "<Expected>"' -TestCases @(
        @{ Answer = '1'; Expected = 'a' }
        @{ Answer = '2, 1'; Expected = 'b,a' }
        @{ Answer = '1,1'; Expected = 'a' }
        @{ Answer = ''; Expected = '' }
    ) {
        param($Answer, $Expected)
        (ConvertFrom-ProfileAnswer -Answer $Answer -Available 'a', 'b') -join ',' | Should -Be $Expected
    }

    It 'refuses "<Answer>" / recusa "<Answer>"' -TestCases @(
        @{ Answer = '3' }, @{ Answer = '0' }, @{ Answer = 'x' }, @{ Answer = '1,x' }
    ) {
        param($Answer)
        $null -eq (ConvertFrom-ProfileAnswer -Answer $Answer -Available 'a', 'b') | Should -BeTrue
    }
}

Describe 'Read-SimulationChoice' {
    It 'Enter means simulation / Enter é simulação' {
        Mock Read-Host { '' }
        Read-SimulationChoice | Should -BeTrue
    }

    It 'only 2 means a real run / só 2 é execução real' {
        Mock Read-Host { '2' }
        Read-SimulationChoice | Should -BeFalse
    }
}

Describe 'Confirm-SetupStart' {
    It 'needs the exact key / precisa da tecla exata' {
        Mock Read-Host { 'Y' }
        Confirm-SetupStart | Should -BeTrue
        Mock Read-Host { '' }
        Confirm-SetupStart | Should -BeFalse
    }
}
