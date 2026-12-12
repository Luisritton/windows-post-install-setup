#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.0.0' }

BeforeAll {
    . "$PSScriptRoot\..\src\Language.ps1"
    . "$PSScriptRoot\..\src\Config.ps1"
    Import-SetupText -Language en

    function New-TestConfig {
        param([object[]]$Apps)
        @{ Profiles = @{ base = @{ Apps = $Apps } } }
    }
}

Describe 'Test-SetupConfig' {
    It 'accepts a valid list / aceita uma lista válida' {
        $config = New-TestConfig -Apps @{ Id = '7zip.7zip'; Name = '7-Zip' }
        Test-SetupConfig -Config $config | Should -BeNullOrEmpty
    }

    It 'reports missing Profiles / avisa que falta Profiles' {
        Test-SetupConfig -Config @{} | Should -Match 'Profiles is missing'
    }

    It 'reports a missing base profile / avisa que falta o perfil base' {
        $config = @{ Profiles = @{ other = @{ Apps = @(@{ Id = 'A.B'; Name = 'AB' }) } } }
        Test-SetupConfig -Config $config | Should -Match "'base' is missing"
    }

    It 'refuses the Id "<Id>" / recusa o Id "<Id>"' -TestCases @(
        @{ Id = '--all' }
        @{ Id = 'NoDot' }
        @{ Id = 'A.B --force' }
    ) {
        param($Id)
        $config = New-TestConfig -Apps @{ Id = $Id; Name = 'Test' }
        Test-SetupConfig -Config $config | Should -Match 'invalid Id'
    }

    It 'reports a repeated Id / avisa sobre Id repetido' {
        $app = @{ Id = 'A.B'; Name = 'AB' }
        Test-SetupConfig -Config (New-TestConfig -Apps $app, $app) | Should -Match 'repeated Id'
    }

    It 'refuses an invalid AlsoDetect / recusa um AlsoDetect inválido' {
        $config = New-TestConfig -Apps @{ Id = 'A.B'; Name = 'AB'; AlsoDetect = '--all' }
        Test-SetupConfig -Config $config | Should -Match 'invalid AlsoDetect'
    }

    It 'refuses the Source "<Source>" / recusa o Source "<Source>"' -TestCases @(
        @{ Source = 'C:\file.exe' }
        @{ Source = '\\server\file.exe' }
        @{ Source = '..\file.exe' }
        @{ Source = 'a\..\..\file.exe' }
    ) {
        param($Source)
        $config = New-TestConfig -Apps @{ Id = 'A.B'; Name = 'AB' }
        $config.Profiles.base.Files = @(@{ Source = $Source; Destination = 'PublicDownloads' })
        Test-SetupConfig -Config $config | Should -Match 'invalid Source'
    }

    It 'refuses an unknown Destination / recusa um Destination desconhecido' {
        $config = New-TestConfig -Apps @{ Id = 'A.B'; Name = 'AB' }
        $config.Profiles.base.Files = @(@{ Source = 'file.exe'; Destination = 'C:\Windows' })
        Test-SetupConfig -Config $config | Should -Match 'Destination must be'
    }

    It 'refuses a shortcut name with a path / recusa nome de atalho com caminho' {
        $config = New-TestConfig -Apps @{ Id = 'A.B'; Name = 'AB' }
        $config.Profiles.base.Shortcuts = @(@{ Name = '..\x'; Target = 'C:\a.exe' })
        Test-SetupConfig -Config $config | Should -Match 'invalid Name'
    }

    It 'refuses an empty manual step / recusa um passo manual vazio' {
        $config = New-TestConfig -Apps @{ Id = 'A.B'; Name = 'AB' }
        $config.Profiles.base.ManualSteps = @(' ')
        Test-SetupConfig -Config $config | Should -Match 'manual step 1'
    }

    It 'reports every problem, not only the first / mostra todos os problemas' {
        $config = New-TestConfig -Apps @{ Id = 'A.B' }, @{ Name = 'No Id' }
        @(Test-SetupConfig -Config $config).Count | Should -Be 2
    }
}

Describe 'Import-SetupConfig' {
    It 'reads the example file / lê o arquivo de exemplo' {
        $config = Import-SetupConfig -Path "$PSScriptRoot\..\config\apps.example.psd1"
        $config.Profiles.Keys | Should -Contain 'base'
    }

    It 'explains that the file does not exist / explica que o arquivo não existe' {
        { Import-SetupConfig -Path 'TestDrive:\missing.psd1' } | Should -Throw '*not found*'
    }

    It 'refuses commands inside the file / recusa comandos dentro do arquivo' {
        $path = Join-Path $TestDrive 'command.psd1'
        Set-Content -LiteralPath $path -Value '@{ Profiles = (Get-Date) }'
        { Import-SetupConfig -Path $path } | Should -Throw '*Could not read*'
    }
}

Describe 'Get-ProfileItem' {
    BeforeAll {
        $config = @{
            Profiles = @{
                base  = @{ Apps = @(@{ Id = 'A.B'; Name = 'AB' }) }
                extra = @{ Apps = @(@{ Id = 'A.B'; Name = 'AB' }, @{ Id = 'C.D'; Name = 'CD' }) }
            }
        }
    }

    It 'always includes base / sempre inclui o base' {
        (Get-ProfileItem -Config $config -Section Apps).Id | Should -Be 'A.B'
    }

    It 'adds the chosen profile without repeats / soma o perfil escolhido sem repetir' {
        (Get-ProfileItem -Config $config -Section Apps -ProfileName extra).Id | Should -Be 'A.B', 'C.D'
    }

    It 'names the available profiles when one is wrong / mostra os perfis disponíveis quando um está errado' {
        { Get-ProfileItem -Config $config -Section Apps -ProfileName wrong } | Should -Throw '*base, extra*'
    }
}
