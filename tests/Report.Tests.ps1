#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.0.0' }

BeforeAll {
    . "$PSScriptRoot\..\src\Language.ps1"
    . "$PSScriptRoot\..\src\Report.ps1"
    Import-SetupText -Language en

    $start = [datetime]'2026-01-02 10:00:00'
    $common = @{ StartedAt = $start; EndedAt = $start.AddSeconds(90); ComputerName = 'PC-EXAMPLE' }
    $apps = @(
        [PSCustomObject]@{ Name = 'One'; Id = 'A.1'; Status = 'Installed'; Seconds = 5; Message = '' }
        [PSCustomObject]@{ Name = 'Two'; Id = 'A.2'; Status = 'Installed'; Seconds = 6; Message = '' }
        [PSCustomObject]@{ Name = 'Bad'; Id = 'A.3'; Status = 'Failed'; Seconds = 7; Message = '<b>error</b>' }
    )
}

Describe 'New-SetupReport' {
    It 'counts each status and the total time / conta cada status e o tempo total' {
        $report = New-SetupReport @common -Apps $apps
        $report.Summary.Installed | Should -Be 2
        $report.Summary.Failed | Should -Be 1
        $report.TotalSeconds | Should -Be 90
    }
}

Describe 'ConvertTo-ReportHtml' {
    It 'shows an error message as text, not as HTML / mostra a mensagem de erro como texto, não como HTML' {
        $html = ConvertTo-ReportHtml -Report (New-SetupReport @common -Apps $apps)
        $html | Should -Match '&lt;b&gt;error'
        $html | Should -Not -Match '<b>error'
    }

    It 'says clearly when it is a simulation / avisa claramente quando é simulação' {
        ConvertTo-ReportHtml -Report (New-SetupReport @common -Simulation) | Should -MatchExactly 'SIMULATION:'
        ConvertTo-ReportHtml -Report (New-SetupReport @common) | Should -Not -MatchExactly 'SIMULATION:'
    }
}

Describe 'Export-SetupReport' {
    It 'saves HTML and a JSON that can be read back / salva o HTML e um JSON que pode ser lido' {
        $report = New-SetupReport @common -Apps $apps -ManualSteps 'Configurar a impressão'
        $paths = Export-SetupReport -Report $report -Folder (Join-Path $TestDrive 'reports')
        $paths.Html | Should -Exist
        $json = Get-Content -LiteralPath $paths.Json -Raw -Encoding UTF8 | ConvertFrom-Json
        $json.Apps.Count | Should -Be 3
        $json.ManualSteps | Should -Be 'Configurar a impressão'
    }
}
