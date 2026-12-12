#Requires -Version 5.1

function Test-FileEntry {
    <#
    .SYNOPSIS
        Returns one message per problem in a Files entry.
        Devolve uma mensagem para cada problema num item de Files.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param($Entry)

    if ($Entry -isnot [hashtable]) {
        Get-SetupText ConfigFileFormat
        return
    }
    # Only paths inside the "files" folder: no drive letter, no leading slash, no "..".
    # Só caminhos dentro da pasta "files": sem letra de unidade, sem barra no início, sem "..".
    $source = $Entry['Source']
    if ($source -notmatch '^[^\\/:*?"<>|][^:*?"<>|]*$' -or ($source -split '[\\/]') -contains '..') {
        Get-SetupText ConfigBadSource -Values $source
    }
    if ($Entry['Destination'] -notin 'PublicDesktop', 'PublicDownloads') {
        Get-SetupText ConfigBadDestination
    }
}

function Test-ShortcutEntry {
    <#
    .SYNOPSIS
        Returns one message per problem in a Shortcuts entry.
        Devolve uma mensagem para cada problema num item de Shortcuts.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param($Entry)

    if ($Entry -isnot [hashtable]) {
        Get-SetupText ConfigShortcutFormat
        return
    }
    if ($Entry['Name'] -notmatch '^[^\\/:*?"<>|]+$') {
        Get-SetupText ConfigBadShortcutName -Values $Entry['Name']
    }
    if ($Entry['Target'] -notlike '*.exe') {
        Get-SetupText ConfigBadTarget
    }
}

function Test-SetupConfig {
    <#
    .SYNOPSIS
        Checks the app list and returns one message per problem found.
        Confere a lista de apps e devolve uma mensagem para cada problema.
    .DESCRIPTION
        Returns nothing when the configuration is valid. It only reads the data.
        Não devolve nada quando a configuração é válida. Apenas lê os dados.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [hashtable]$Config
    )

    $profiles = $Config['Profiles']
    if ($profiles -isnot [hashtable] -or $profiles.Count -eq 0) {
        Get-SetupText ConfigNoProfiles
        return
    }

    if (-not $profiles.ContainsKey('base')) {
        Get-SetupText ConfigNoBase
    }

    # Letters, numbers, _ + - in parts joined by dots. Cannot start with "-",
    # so an ID can never be read by winget as an option.
    # Letras, números, _ + - em partes unidas por pontos. Não pode começar com "-",
    # para o winget nunca confundir um ID com uma opção.
    $idPattern = '^\w[\w+-]*(\.[\w+-]+)+$'

    foreach ($profileName in ($profiles.Keys | Sort-Object)) {
        $setupProfile = $profiles[$profileName]
        if ($setupProfile -isnot [hashtable] -or -not $setupProfile['Apps']) {
            Get-SetupText ConfigNoApps -Values $profileName
            continue
        }

        $seenIds = @{}
        $position = 0
        foreach ($app in $setupProfile['Apps']) {
            $position++
            $where = "'$profileName', $(Get-SetupText LabelApp) $position"

            if ($app -isnot [hashtable]) {
                "${where}: $(Get-SetupText ConfigAppFormat)"
                continue
            }
            if ([string]::IsNullOrWhiteSpace($app['Name'])) {
                "${where}: $(Get-SetupText ConfigNoName)"
            }
            if ([string]::IsNullOrWhiteSpace($app['Id'])) {
                "${where}: $(Get-SetupText ConfigNoId)"
                continue
            }
            if ($app['Id'] -notmatch $idPattern) {
                "${where}: $(Get-SetupText ConfigBadId -Values $app['Id'])"
                continue
            }
            if ($seenIds.ContainsKey($app['Id'])) {
                "${where}: $(Get-SetupText ConfigRepeatedId -Values $app['Id'])"
            }
            $seenIds[$app['Id']] = $true

            foreach ($otherId in $app['AlsoDetect']) {
                if ($otherId -notmatch $idPattern) {
                    "${where}: $(Get-SetupText ConfigBadAlsoDetect -Values $otherId)"
                }
            }
        }

        $position = 0
        foreach ($file in $setupProfile['Files']) {
            $position++
            Test-FileEntry -Entry $file | ForEach-Object { "'$profileName', $(Get-SetupText LabelFile) $position`: $_" }
        }

        $position = 0
        foreach ($shortcut in $setupProfile['Shortcuts']) {
            $position++
            Test-ShortcutEntry -Entry $shortcut | ForEach-Object { "'$profileName', $(Get-SetupText LabelShortcut) $position`: $_" }
        }

        $position = 0
        foreach ($step in $setupProfile['ManualSteps']) {
            $position++
            if ($step -isnot [string] -or [string]::IsNullOrWhiteSpace($step)) {
                "'$profileName', $(Get-SetupText LabelManualStep) $position`: $(Get-SetupText ConfigManualStep)"
            }
        }
    }
}

function Import-SetupConfig {
    <#
    .SYNOPSIS
        Reads a .psd1 app list, checks it and returns it.
        Lê uma lista de apps .psd1, confere e devolve os dados.
    .DESCRIPTION
        Import-PowerShellDataFile accepts only data, so a command written inside
        the file is refused instead of executed.
        Import-PowerShellDataFile aceita só dados. Um comando escrito dentro do
        arquivo é recusado, não executado.
    .EXAMPLE
        Import-SetupConfig -Path .\config\apps.example.psd1
    #>
    [CmdletBinding()]
    [OutputType([hashtable])]
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw (Get-SetupText ConfigNotFound -Values $Path)
    }

    try {
        $config = Import-PowerShellDataFile -LiteralPath $Path -ErrorAction Stop
    }
    catch {
        throw "$(Get-SetupText ConfigUnreadable -Values $Path)`n$($_.Exception.Message)"
    }

    $problems = @(Test-SetupConfig -Config $config)
    if ($problems.Count -gt 0) {
        throw "$(Get-SetupText ConfigInvalid -Values $Path)`n- $($problems -join "`n- ")"
    }

    $config
}

function Get-ProfileItem {
    <#
    .SYNOPSIS
        Returns one section (Apps, Files, Shortcuts or ManualSteps) of base plus the chosen profiles.
        Devolve uma seção (Apps, Files, Shortcuts ou ManualSteps) do base mais os perfis escolhidos.
    .DESCRIPTION
        An app that appears in two profiles is returned only once.
        Um app que aparece em dois perfis é devolvido só uma vez.
    .EXAMPLE
        Get-ProfileItem -Config $config -Section Apps -ProfileName example
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [hashtable]$Config,

        [Parameter(Mandatory)]
        [ValidateSet('Apps', 'Files', 'Shortcuts', 'ManualSteps')]
        [string]$Section,

        [string[]]$ProfileName = @()
    )

    $seenIds = @{}
    foreach ($name in (@('base') + $ProfileName | Select-Object -Unique)) {
        if (-not $Config['Profiles'].ContainsKey($name)) {
            $available = ($Config['Profiles'].Keys | Sort-Object) -join ', '
            throw (Get-SetupText UnknownProfile -Values $name, $available)
        }
        foreach ($item in $Config['Profiles'][$name][$Section]) {
            if ($Section -eq 'Apps') {
                if ($seenIds.ContainsKey($item['Id'])) { continue }
                $seenIds[$item['Id']] = $true
            }
            $item
        }
    }
}
