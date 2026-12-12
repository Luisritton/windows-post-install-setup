#Requires -Version 5.1

# winget exit codes used here. Full list / Códigos de saída do winget usados aqui. Lista completa:
# https://github.com/microsoft/winget-cli/blob/master/doc/windows/package-manager/winget/returnCodes.md
$script:WingetNotFound = -1978335212             # 0x8A150014
$script:WingetNoApplicableInstaller = -1978335216 # 0x8A150010
$script:WingetRestartToFinish = -1978334967      # 0x8A150109
$script:WingetHashMismatch = -1978335215         # 0x8A150011
$script:WingetAlreadyInstalled = @(
    -1978335135  # 0x8A150061
    -1978334963  # 0x8A15010D
)

# Exit code = key in the language files / Código de saída = chave nos arquivos de idioma
$script:WingetErrorKey = @{
    -1978335212 = 'WingetNotFoundId'
    -1978335216 = 'WingetNoInstaller'
    -1978335224 = 'WingetDownload'
    -1978335215 = 'WingetHash'
    -1978334974 = 'WingetBusy'
    -1978334971 = 'WingetDiskFull'
    -1978334966 = 'WingetRestartFirst'
    -1978334961 = 'WingetPolicy'
}

function Invoke-Winget {
    <#
    .SYNOPSIS
        Runs winget and returns only its exit code. Every winget call that looks for or installs apps goes through here.
        Roda o winget e devolve só o código de saída. Toda chamada que procura ou instala apps passa por aqui.
    #>
    [CmdletBinding()]
    [OutputType([int])]
    param(
        [Parameter(Mandatory)]
        [string[]]$Arguments
    )

    # Runs in its own hidden window: some installers (Foxit) write straight to the console,
    # and "$null = winget ..." cannot hide that. Every argument is one word, so no quoting is needed.
    # Roda numa janela própria e escondida: alguns instaladores (Foxit) escrevem direto no console,
    # e "$null = winget ..." não esconde isso. Cada argumento é uma palavra, então não precisa de aspas.
    $process = Start-Process -FilePath 'winget' -ArgumentList $Arguments -WindowStyle Hidden -Wait -PassThru
    $process.ExitCode
}

function Get-WingetErrorMessage {
    <#
    .SYNOPSIS
        Turns a winget exit code into a readable message.
        Transforma um código de saída do winget numa mensagem legível.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [int]$ExitCode
    )

    $key = $script:WingetErrorKey[$ExitCode]
    if (-not $key) { $key = 'WingetOther' }
    '{0} (0x{1:X8})' -f (Get-SetupText $key), $ExitCode
}

function Test-AppInstalled {
    <#
    .SYNOPSIS
        Returns $true when the app, or one of its AlsoDetect IDs, is installed.
        Devolve $true quando o app, ou um dos IDs em AlsoDetect, está instalado.
    #>
    [CmdletBinding()]
    [OutputType([bool])]
    param(
        [Parameter(Mandatory)]
        [hashtable]$App
    )

    $ids = @($App['Id']) + @($App['AlsoDetect'] | Where-Object { $_ })
    foreach ($id in $ids) {
        $exitCode = Invoke-Winget -Arguments 'list', '--id', $id, '--exact', '--source', 'winget', '--disable-interactivity'
        if ($exitCode -eq 0) { return $true }
        if ($exitCode -ne $script:WingetNotFound) {
            # "I could not check" is not the same as "not installed".
            # "Não consegui verificar" não é o mesmo que "não está instalado".
            throw (Get-WingetErrorMessage -ExitCode $exitCode)
        }
    }
    $false
}

function Install-SetupApp {
    <#
    .SYNOPSIS
        Installs one app if it is missing and returns what happened. Supports -WhatIf.
        Instala um app se ele faltar e devolve o que aconteceu. Aceita -WhatIf.
    .DESCRIPTION
        An error becomes a result with Status 'Failed', so the next apps can continue.
        Um erro vira um resultado com Status 'Failed', para os próximos apps continuarem.

        Status: Installed, AlreadyInstalled, Failed, Simulated.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory)]
        [hashtable]$App
    )

    $timer = [Diagnostics.Stopwatch]::StartNew()
    $message = ''

    try {
        if (Test-AppInstalled -App $App) {
            $status = 'AlreadyInstalled'
        }
        elseif ($WhatIfPreference -or -not $PSCmdlet.ShouldProcess("$($App['Name']) [$($App['Id'])]", (Get-SetupText ActionInstall))) {
            # With -WhatIf, ShouldProcess is skipped: its "What if" line would repeat our own status line.
            # Com -WhatIf, o ShouldProcess é pulado: a linha "What if" dele repetiria a nossa linha de status.
            $status = 'Simulated'
        }
        else {
            $arguments = @(
                'install', '--id', $App['Id'], '--exact', '--source', 'winget'
                '--silent', '--no-upgrade', '--disable-interactivity'
                '--accept-package-agreements', '--accept-source-agreements'
            )
            $allUsers = @('--scope', 'machine')

            # Two tries at most / No máximo duas tentativas
            foreach ($try in 1, 2) {
                $exitCode = Invoke-Winget -Arguments ($arguments + $allUsers)

                if ($exitCode -eq $script:WingetNoApplicableInstaller -and $allUsers) {
                    # No installer marked "for all users": accept the default one and say so.
                    # Nenhum instalador marcado "para todos os usuários": aceita o padrão e avisa.
                    $allUsers = @()
                    $message = Get-SetupText CheckOtherUsers
                    $exitCode = Invoke-Winget -Arguments $arguments
                }

                if ($exitCode -eq 0) {
                    $status = 'Installed'
                }
                elseif ($exitCode -eq $script:WingetRestartToFinish) {
                    $status = 'Installed'
                    $message = "$(Get-SetupText RestartToFinish) $message".Trim()
                }
                elseif ($exitCode -in $script:WingetAlreadyInstalled) {
                    $status = 'AlreadyInstalled'
                    $message = ''
                }
                else {
                    $status = 'Failed'
                }
                # A wrong hash comes back the same on a second try, so it is not repeated.
                # Um hash errado volta igual na segunda tentativa, então não se repete.
                if ($status -ne 'Failed' -or $exitCode -eq $script:WingetHashMismatch) { break }
            }

            if ($status -eq 'Failed') {
                $message = Get-WingetErrorMessage -ExitCode $exitCode
            }
        }
    }
    catch {
        $status = 'Failed'
        $message = $_.Exception.Message
    }

    [PSCustomObject]@{
        Name    = $App['Name']
        Id      = $App['Id']
        Status  = $status
        Seconds = [math]::Round($timer.Elapsed.TotalSeconds, 1)
        Message = $message
    }
}
