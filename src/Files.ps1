#Requires -Version 5.1

function Get-PublicFolder {
    <#
    .SYNOPSIS
        Returns the path of a folder shared by all users of the PC.
        Devolve o caminho de uma pasta compartilhada por todos os usuários do PC.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [ValidateSet('PublicDesktop', 'PublicDownloads')]
        [string]$Name
    )

    switch ($Name) {
        'PublicDesktop'   { Join-Path $env:PUBLIC 'Desktop' }
        'PublicDownloads' { Join-Path $env:PUBLIC 'Downloads' }
    }
}

function Copy-SetupFile {
    <#
    .SYNOPSIS
        Copies one file to a public folder and returns what happened. Supports -WhatIf.
        Copia um arquivo para uma pasta pública e devolve o que aconteceu. Aceita -WhatIf.
    .DESCRIPTION
        It never replaces a file. If a different file has the same name, it warns and skips.
        Nunca substitui um arquivo. Se houver outro diferente com o mesmo nome, avisa e pula.

        Status: Copied, AlreadyExists, Skipped, Failed, Simulated.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory)]
        [hashtable]$File,

        [Parameter(Mandatory)]
        [string]$SourceFolder
    )

    $timer = [Diagnostics.Stopwatch]::StartNew()
    $message = ''

    try {
        $source = Join-Path $SourceFolder $File['Source']
        if (-not (Test-Path -LiteralPath $source -PathType Leaf)) {
            throw (Get-SetupText FileNotFound -Values $source)
        }
        $folder = Get-PublicFolder -Name $File['Destination']
        $destination = Join-Path $folder (Split-Path $source -Leaf)

        if (Test-Path -LiteralPath $destination) {
            # The hash is a fingerprint of the content: equal hashes, equal files.
            # O hash é uma impressão digital do conteúdo: hashes iguais, arquivos iguais.
            $sourceHash = (Get-FileHash -LiteralPath $source -ErrorAction Stop).Hash
            $destinationHash = (Get-FileHash -LiteralPath $destination -ErrorAction Stop).Hash
            if ($sourceHash -eq $destinationHash) {
                $status = 'AlreadyExists'
            }
            else {
                $status = 'Skipped'
                $message = Get-SetupText FileDifferent -Values $destination
            }
        }
        elseif ($WhatIfPreference -or -not $PSCmdlet.ShouldProcess($destination, (Get-SetupText ActionCopy))) {
            # With -WhatIf, ShouldProcess is skipped so no extra "What if" line is printed.
            # Com -WhatIf, o ShouldProcess é pulado para não aparecer uma linha "What if" a mais.
            $status = 'Simulated'
        }
        else {
            Copy-Item -LiteralPath $source -Destination $destination -ErrorAction Stop
            $status = 'Copied'
        }
    }
    catch {
        $status = 'Failed'
        $message = $_.Exception.Message
    }

    [PSCustomObject]@{
        Name    = $File['Source']
        Status  = $status
        Seconds = [math]::Round($timer.Elapsed.TotalSeconds, 1)
        Message = $message
    }
}

function Add-SetupShortcut {
    <#
    .SYNOPSIS
        Creates one shortcut on the public desktop if it is missing. Supports -WhatIf.
        Cria um atalho na área de trabalho pública, se faltar. Aceita -WhatIf.
    .DESCRIPTION
        Status: Created, AlreadyExists, Failed, Simulated.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory)]
        [hashtable]$Shortcut
    )

    $timer = [Diagnostics.Stopwatch]::StartNew()
    $message = ''

    try {
        $path = Join-Path (Get-PublicFolder -Name PublicDesktop) "$($Shortcut['Name']).lnk"
        $target = [Environment]::ExpandEnvironmentVariables($Shortcut['Target'])

        if (Test-Path -LiteralPath $path) {
            $status = 'AlreadyExists'
        }
        elseif ($WhatIfPreference -or -not $PSCmdlet.ShouldProcess($path, (Get-SetupText ActionShortcut))) {
            # Checked before the target: in a simulation the app may not be installed yet.
            # Verificado antes do destino: na simulação, o app pode ainda não estar instalado.
            $status = 'Simulated'
        }
        elseif (-not (Test-Path -LiteralPath $target -PathType Leaf)) {
            throw (Get-SetupText ProgramNotFound -Values $target)
        }
        else {
            # PowerShell has no command for shortcuts, so it asks Windows through WScript.Shell.
            # O PowerShell não tem comando para atalhos, então pede ao Windows pelo WScript.Shell.
            $shell = New-Object -ComObject WScript.Shell
            $link = $shell.CreateShortcut($path)
            $link.TargetPath = $target
            $link.WorkingDirectory = Split-Path $target -Parent
            $link.Save()
            $status = 'Created'
        }
    }
    catch {
        $status = 'Failed'
        $message = $_.Exception.Message
    }

    [PSCustomObject]@{
        Name    = $Shortcut['Name']
        Status  = $status
        Seconds = [math]::Round($timer.Elapsed.TotalSeconds, 1)
        Message = $message
    }
}
