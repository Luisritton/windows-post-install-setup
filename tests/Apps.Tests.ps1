#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.0.0' }

# Invoke-Winget is always replaced here, so these tests never install anything.
# Invoke-Winget é sempre substituído aqui, então estes testes nunca instalam nada.

BeforeAll {
    . "$PSScriptRoot\..\src\Language.ps1"
    . "$PSScriptRoot\..\src\Apps.ps1"
    Import-SetupText -Language en

    $app = @{ Id = 'A.B'; Name = 'AB' }
    $notFound = -1978335212
    $noApplicableInstaller = -1978335216
    $downloadFailed = -1978335224
    $hashMismatch = -1978335215
}

Describe 'Test-AppInstalled' {
    It 'finds the app by an AlsoDetect ID / encontra o app por um ID em AlsoDetect' {
        Mock Invoke-Winget { $notFound }
        Mock Invoke-Winget { 0 } -ParameterFilter { $Arguments -contains 'A.B.EXE' }
        Test-AppInstalled -App @{ Id = 'A.B'; Name = 'AB'; AlsoDetect = 'A.B.EXE' } | Should -BeTrue
    }

    It 'does not treat an error as "not installed" / não trata erro como "não instalado"' {
        Mock Invoke-Winget { -1 }
        { Test-AppInstalled -App $app } | Should -Throw
    }
}

Describe 'Install-SetupApp' {
    BeforeAll {
        Mock Invoke-Winget { $notFound } -ParameterFilter { $Arguments[0] -eq 'list' }
    }

    It 'skips an app that is already installed / pula um app já instalado' {
        Mock Invoke-Winget { 0 } -ParameterFilter { $Arguments[0] -eq 'list' }
        Mock Invoke-Winget { 0 } -ParameterFilter { $Arguments[0] -eq 'install' }
        (Install-SetupApp -App $app).Status | Should -Be 'AlreadyInstalled'
        Should -Invoke Invoke-Winget -Times 0 -Exactly -ParameterFilter { $Arguments[0] -eq 'install' }
    }

    It 'installs nothing with -WhatIf / não instala nada com -WhatIf' {
        Mock Invoke-Winget { 0 } -ParameterFilter { $Arguments[0] -eq 'install' }
        (Install-SetupApp -App $app -WhatIf).Status | Should -Be 'Simulated'
        Should -Invoke Invoke-Winget -Times 0 -Exactly -ParameterFilter { $Arguments[0] -eq 'install' }
    }

    It 'installs for all users / instala para todos os usuários' {
        Mock Invoke-Winget { 0 } -ParameterFilter { $Arguments[0] -eq 'install' }
        (Install-SetupApp -App $app).Status | Should -Be 'Installed'
        Should -Invoke Invoke-Winget -Times 1 -Exactly -ParameterFilter { $Arguments -contains 'machine' }
    }

    It 'falls back to the default installer and warns / usa o instalador padrão e avisa' {
        Mock Invoke-Winget { 0 } -ParameterFilter { $Arguments[0] -eq 'install' }
        Mock Invoke-Winget { $noApplicableInstaller } -ParameterFilter { $Arguments -contains 'machine' }
        $result = Install-SetupApp -App $app
        $result.Status | Should -Be 'Installed'
        $result.Message | Should -Match 'other users'
    }

    It 'tries twice, then reports the failure / tenta duas vezes e informa a falha' {
        Mock Invoke-Winget { $downloadFailed } -ParameterFilter { $Arguments[0] -eq 'install' }
        $result = Install-SetupApp -App $app
        $result.Status | Should -Be 'Failed'
        $result.Message | Should -Match 'Download failed.*0x8A150008'
        Should -Invoke Invoke-Winget -Times 2 -Exactly -ParameterFilter { $Arguments[0] -eq 'install' }
    }

    It 'does not try again when the hash is wrong / não tenta de novo quando o hash está errado' {
        Mock Invoke-Winget { $hashMismatch } -ParameterFilter { $Arguments[0] -eq 'install' }
        $result = Install-SetupApp -App $app
        $result.Status | Should -Be 'Failed'
        $result.Message | Should -Match '0x8A150011'
        Should -Invoke Invoke-Winget -Times 1 -Exactly -ParameterFilter { $Arguments[0] -eq 'install' }
    }
}
