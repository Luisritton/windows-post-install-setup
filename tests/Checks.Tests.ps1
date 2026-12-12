#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.0.0' }

BeforeAll {
    . "$PSScriptRoot\..\src\Language.ps1"
    . "$PSScriptRoot\..\src\Checks.ps1"
    Import-SetupText -Language en
}

Describe 'Test-WindowsVersion' {
    It 'build <Build>, type <Type>: passed = <Expected>' -TestCases @(
        @{ Build = '26100'; Type = 1; Expected = $true }   # Windows 11
        @{ Build = '17763'; Type = 1; Expected = $true }   # Windows 10 1809
        @{ Build = '17134'; Type = 1; Expected = $false }  # Windows 10 1803
        @{ Build = '7601';  Type = 1; Expected = $false }  # Windows 7
        @{ Build = '26100'; Type = 3; Expected = $false }  # Windows Server
    ) {
        param($Build, $Type, $Expected)
        Mock Get-CimInstance { [PSCustomObject]@{ Caption = 'Windows'; BuildNumber = $Build; ProductType = $Type } }
        (Test-WindowsVersion).Passed | Should -Be $Expected
    }
}

Describe 'Test-AdministratorAccess' {
    It 'passes for an administrator / passa para administrador' {
        Mock Test-IsAdministrator { $true }
        (Test-AdministratorAccess).Passed | Should -BeTrue
    }

    It 'fails for a standard user / falha para usuário comum' {
        Mock Test-IsAdministrator { $false }
        (Test-AdministratorAccess).Passed | Should -BeFalse
    }
}

Describe 'Test-InternetAccess' {
    It 'passes when the server answers / passa quando o servidor responde' {
        Mock Invoke-WebRequest { }
        (Test-InternetAccess).Passed | Should -BeTrue
    }

    It 'fails and shows the reason / falha e mostra o motivo' {
        Mock Invoke-WebRequest { throw 'no network' }
        $result = Test-InternetAccess
        $result.Passed | Should -BeFalse
        $result.Message | Should -Match 'no network'
    }
}

Describe 'Test-WingetAvailable' {
    It 'passes and shows the version / passa e mostra a versão' {
        Mock Get-WingetVersion { 'v1.30.0' }
        $result = Test-WingetAvailable
        $result.Passed | Should -BeTrue
        $result.Message | Should -Match 'v1\.30\.0'
    }

    It 'fails when winget does not work / falha quando o winget não funciona' {
        Mock Get-WingetVersion { }
        (Test-WingetAvailable).Passed | Should -BeFalse
    }
}

Describe 'Get-SetupCheck' {
    It 'returns the four checks even if all fail / devolve as quatro mesmo se todas falharem' {
        Mock Get-CimInstance { [PSCustomObject]@{ Caption = 'Windows'; BuildNumber = '7601'; ProductType = 1 } }
        Mock Test-IsAdministrator { $false }
        Mock Invoke-WebRequest { throw 'no network' }
        Mock Get-WingetVersion { }
        $results = @(Get-SetupCheck)
        $results.Count | Should -Be 4
        $results.Passed | Should -Not -Contain $true
    }
}
