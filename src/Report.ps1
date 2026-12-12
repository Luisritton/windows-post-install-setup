#Requires -Version 5.1

function New-SetupReport {
    <#
    .SYNOPSIS
        Puts all results together in one object. It writes nothing to disk.
        Junta todos os resultados num objeto só. Não grava nada no disco.
    #>
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Only builds an object in memory.')]
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [datetime]$StartedAt,
        [datetime]$EndedAt = (Get-Date),
        [string]$ComputerName = $env:COMPUTERNAME,
        [switch]$Simulation,
        [string[]]$ProfileName = @('base'),
        [object[]]$Checks = @(),
        [object[]]$Apps = @(),
        [object[]]$Files = @(),
        [object[]]$Shortcuts = @(),
        [string[]]$ManualSteps = @()
    )

    # Counts how many items ended in each status / Conta quantos itens terminaram em cada status
    $summary = [ordered]@{}
    foreach ($item in $Apps + $Files + $Shortcuts) {
        $summary[$item.Status] = 1 + $summary[$item.Status]
    }

    [PSCustomObject]@{
        ComputerName = $ComputerName
        StartedAt    = $StartedAt.ToString('yyyy-MM-dd HH:mm:ss')
        TotalSeconds = [math]::Round(($EndedAt - $StartedAt).TotalSeconds, 1)
        Simulation   = [bool]$Simulation
        Profiles     = $ProfileName
        Summary      = $summary
        Checks       = $Checks
        Apps         = $Apps
        Files        = $Files
        Shortcuts    = $Shortcuts
        ManualSteps  = $ManualSteps
    }
}

function ConvertTo-ReportTable {
    <#
    .SYNOPSIS
        Turns a list of results into an HTML table.
        Transforma uma lista de resultados numa tabela HTML.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)] [string]$Title,
        [object[]]$Items = @()
    )

    $text = $script:SetupText

    if ($Items.Count -eq 0) { return }

    # HtmlEncode shows characters like < and & as text, so they cannot break the page.
    # HtmlEncode mostra caracteres como < e & como texto, para não quebrar a página.
    $rows = foreach ($item in $Items) {
        $message = [Net.WebUtility]::HtmlEncode($item.Message)
        $name = [Net.WebUtility]::HtmlEncode($item.Name)
        "<tr><td>$name</td><td class=`"$($item.Status)`">$($text[$item.Status])</td><td class=`"number`">$($item.Seconds)</td><td>$message</td></tr>"
    }

    @"
<h2>$Title</h2>
<table>
<tr><th>$($text.Item)</th><th>$($text.Status)</th><th class="number">$($text.Seconds)</th><th>$($text.Details)</th></tr>
$($rows -join "`n")
</table>
"@
}

function ConvertTo-ReportHtml {
    <#
    .SYNOPSIS
        Turns the report into one HTML page, in the loaded language.
        Transforma o relatório numa página HTML, no idioma carregado.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)] $Report
    )

    $text = $script:SetupText

    $computer = [Net.WebUtility]::HtmlEncode($Report.ComputerName)
    $profiles = [Net.WebUtility]::HtmlEncode($Report.Profiles -join ', ')
    $duration = [timespan]::FromSeconds($Report.TotalSeconds).ToString('hh\:mm\:ss')

    $simulation = ''
    if ($Report.Simulation) { $simulation = "<p class=`"simulation`">$($text.SimulationNote)</p>" }

    $summary = foreach ($status in $Report.Summary.Keys) {
        "<span class=`"$status`"><b>$($Report.Summary[$status])</b> $($text[$status])</span>"
    }

    # Checks have Passed = true/false; the table needs a Status.
    # As verificações têm Passed = true/false; a tabela precisa de um Status.
    $checks = @(foreach ($check in $Report.Checks) {
        $status = if ($check.Passed) { 'Passed' } else { 'Failed' }
        [PSCustomObject]@{ Name = $text["Check$($check.Name)"]; Status = $status; Seconds = ''; Message = $check.Message }
    })

    $manualSteps = ''
    if ($Report.ManualSteps.Count -gt 0) {
        $steps = foreach ($step in $Report.ManualSteps) {
            "<li><label><input type=`"checkbox`"> $([Net.WebUtility]::HtmlEncode($step))</label></li>"
        }
        $manualSteps = "<h2>$($text.ManualSteps)</h2>`n<ul>`n$($steps -join "`n")`n</ul>"
    }

    @"
<!DOCTYPE html>
<html lang="$($text.LanguageCode)">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>$($text.ReportTitle) - $computer</title>
<style>
body { font-family: "Segoe UI", sans-serif; max-width: 960px; margin: 2rem auto; padding: 0 1rem; color: #1f2328; background: #fff; }
h1 { font-size: 1.6rem; margin-bottom: .3rem; }
h2 { font-size: 1.1rem; margin: 2rem 0 .5rem; }
table { width: 100%; border-collapse: collapse; table-layout: fixed; }
th:nth-child(1) { width: 28%; }
th:nth-child(2) { width: 16%; }
th:nth-child(3) { width: 11%; }
th, td { text-align: left; vertical-align: top; padding: .45rem .6rem; border-bottom: 1px solid #d8dee4; overflow-wrap: anywhere; }
th { color: #57606a; font-weight: 600; }
.number { text-align: right; white-space: nowrap; }
.facts { color: #57606a; margin: 0; }
.simulation { background: #fff4d6; border-left: 4px solid #9a6700; padding: .6rem .8rem; }
.summary span { display: inline-block; margin: 0 1.5rem .3rem 0; }
.Passed, .Installed, .Copied, .Created { color: #1a7f37; }
.Failed { color: #b42318; font-weight: 600; }
.Skipped, .Simulated { color: #7d5200; }
ul { list-style: none; padding: 0; }
li { padding: .3rem 0; }
</style>
</head>
<body>
<h1>$($text.ReportTitle)</h1>
<p class="facts">$($text.Computer): $computer | $($text.StartedAt): $($Report.StartedAt) | $($text.Duration): $duration | $($text.Profiles): $profiles</p>
$simulation
<h2>$($text.Summary)</h2>
<p class="summary">$($summary -join "`n")</p>
$manualSteps
$(ConvertTo-ReportTable -Title $text.Apps -Items $Report.Apps)
$(ConvertTo-ReportTable -Title $text.Files -Items $Report.Files)
$(ConvertTo-ReportTable -Title $text.Shortcuts -Items $Report.Shortcuts)
$(ConvertTo-ReportTable -Title $text.Checks -Items $checks)
</body>
</html>
"@
}

function Export-SetupReport {
    <#
    .SYNOPSIS
        Saves the report as HTML (for people) and JSON (for programs) and returns both paths.
        Salva o relatório em HTML (para pessoas) e JSON (para programas) e devolve os dois caminhos.
    .DESCRIPTION
        It is also saved in a simulation: the report is the result of the simulation.
        Também é salvo na simulação: o relatório é o resultado dela.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] $Report,
        [Parameter(Mandatory)] [string]$Folder
    )

    $null = New-Item -ItemType Directory -Path $Folder -Force -WhatIf:$false -ErrorAction Stop
    $fullFolder = (Resolve-Path -LiteralPath $Folder).ProviderPath
    $stamp = $Report.StartedAt -replace '[: ]', '-'
    $htmlPath = Join-Path $fullFolder "setup-report-$stamp.html"
    $jsonPath = Join-Path $fullFolder "setup-report-$stamp.json"

    # .NET is used because Set-Content in PowerShell 5.1 cannot write UTF-8 without a BOM,
    # the invisible mark at the start of a file that some programs do not accept in JSON.
    # Usa o .NET porque o Set-Content do PowerShell 5.1 não grava UTF-8 sem BOM,
    # a marca invisível no início do arquivo que alguns programas não aceitam em JSON.
    $utf8 = New-Object Text.UTF8Encoding $false
    [IO.File]::WriteAllText($htmlPath, (ConvertTo-ReportHtml -Report $Report), $utf8)
    [IO.File]::WriteAllText($jsonPath, ($Report | ConvertTo-Json -Depth 5), $utf8)

    [PSCustomObject]@{ Html = $htmlPath; Json = $jsonPath }
}
