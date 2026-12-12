#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.0.0' }

# Get-PublicFolder is replaced by a temporary folder, so the real public folders are not touched.
# Get-PublicFolder é trocada por uma pasta temporária, então as pastas públicas reais não são tocadas.

BeforeAll {
    . "$PSScriptRoot\..\src\Language.ps1"
    . "$PSScriptRoot\..\src\Files.ps1"
    Import-SetupText -Language en
}

# Pester 6 refuses BeforeEach outside a Describe, so one outer Describe holds the shared setup.
# O Pester 6 recusa BeforeEach fora de um Describe, então um Describe externo guarda a preparação comum.
Describe 'Files / Arquivos' {
    BeforeEach {
        $usb = Join-Path $TestDrive ([guid]::NewGuid())
        $public = Join-Path $TestDrive ([guid]::NewGuid())
        $null = New-Item -ItemType Directory -Path $usb, $public
        Mock Get-PublicFolder { $public }
    }

    Describe 'Copy-SetupFile' {
        BeforeEach {
            Set-Content -LiteralPath (Join-Path $usb 'guide.txt') -Value 'new'
            $copied = Join-Path $public 'guide.txt'
            $file = @{ Source = 'guide.txt'; Destination = 'PublicDownloads' }
        }

        It 'copies, and the second run changes nothing / copia, e a segunda vez não muda nada' {
            (Copy-SetupFile -File $file -SourceFolder $usb).Status | Should -Be 'Copied'
            (Copy-SetupFile -File $file -SourceFolder $usb).Status | Should -Be 'AlreadyExists'
        }

        It 'does not replace a different file / não substitui um arquivo diferente' {
            Set-Content -LiteralPath $copied -Value 'old'
            (Copy-SetupFile -File $file -SourceFolder $usb).Status | Should -Be 'Skipped'
            Get-Content -LiteralPath $copied | Should -Be 'old'
        }

        It 'copies nothing with -WhatIf / não copia nada com -WhatIf' {
            (Copy-SetupFile -File $file -SourceFolder $usb -WhatIf).Status | Should -Be 'Simulated'
            $copied | Should -Not -Exist
        }

        It 'reports a missing source file / avisa que o arquivo de origem não existe' {
            $result = Copy-SetupFile -File @{ Source = 'missing.txt'; Destination = 'PublicDownloads' } -SourceFolder $usb
            $result.Status | Should -Be 'Failed'
            $result.Message | Should -Match 'File not found'
        }
    }

    Describe 'Add-SetupShortcut' {
        BeforeEach {
            $shortcut = @{ Name = 'Notepad'; Target = '%SystemRoot%\System32\notepad.exe' }
            $link = Join-Path $public 'Notepad.lnk'
        }

        It 'creates, and the second run changes nothing / cria, e a segunda vez não muda nada' {
            (Add-SetupShortcut -Shortcut $shortcut).Status | Should -Be 'Created'
            (Add-SetupShortcut -Shortcut $shortcut).Status | Should -Be 'AlreadyExists'
            (New-Object -ComObject WScript.Shell).CreateShortcut($link).TargetPath | Should -BeLike '*\notepad.exe'
        }

        It 'creates nothing with -WhatIf / não cria nada com -WhatIf' {
            (Add-SetupShortcut -Shortcut $shortcut -WhatIf).Status | Should -Be 'Simulated'
            $link | Should -Not -Exist
        }

        It 'fails when the program is not there / falha quando o programa não existe' {
            $result = Add-SetupShortcut -Shortcut @{ Name = 'X'; Target = 'C:\missing\x.exe' }
            $result.Status | Should -Be 'Failed'
            Join-Path $public 'X.lnk' | Should -Not -Exist
        }
    }
}
