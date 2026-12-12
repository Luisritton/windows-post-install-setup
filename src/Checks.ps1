#Requires -Version 5.1

# These functions only read information. They never change the PC.
# Estas funções só leem informações. Elas nunca mudam o PC.

function New-CheckResult {
    <#
    .SYNOPSIS
        Builds the result that every check returns.
        Monta o resultado que toda verificação devolve.
    #>
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Only builds an object in memory.')]
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [string]$Name,
        [Parameter(Mandatory)] [bool]$Passed,
        [Parameter(Mandatory)] [string]$Message
    )

    [PSCustomObject]@{
        Name    = $Name
        Passed  = $Passed
        Message = $Message
    }
}

function Test-WindowsVersion {
    <#
    .SYNOPSIS
        Checks for Windows 11, or Windows 10 version 1809 or newer.
        Verifica se é Windows 11, ou Windows 10 versão 1809 ou mais nova.
    #>
    [CmdletBinding()]
    param()

    $minimumBuild = 17763  # Windows 10 1809, the oldest one winget supports / a mais antiga que o winget aceita

    $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop
    $build = [int]$os.BuildNumber
    $isDesktop = $os.ProductType -eq 1  # 1 = desktop, 2 and 3 = server / 1 = PC comum, 2 e 3 = servidor
    $passed = $isDesktop -and $build -ge $minimumBuild

    $message = "$($os.Caption), build $build"
    if (-not $passed) {
        $message += ". $(Get-SetupText WindowsTooOld)"
    }
    New-CheckResult -Name 'Windows' -Passed $passed -Message $message
}

function Test-IsAdministrator {
    <#
    .SYNOPSIS
        Returns $true when this PowerShell window runs as administrator.
        Devolve $true quando esta janela do PowerShell roda como administrador.
    #>
    [CmdletBinding()]
    [OutputType([bool])]
    param()

    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = [Security.Principal.WindowsPrincipal]$identity
    $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Test-AdministratorAccess {
    <#
    .SYNOPSIS
        Checks for administrator rights.
        Verifica a permissão de administrador.
    #>
    [CmdletBinding()]
    param()

    if (Test-IsAdministrator) {
        New-CheckResult -Name 'Administrator' -Passed $true -Message (Get-SetupText AdministratorYes)
    }
    else {
        New-CheckResult -Name 'Administrator' -Passed $false -Message (Get-SetupText AdministratorNo)
    }
}

function Test-InternetAccess {
    <#
    .SYNOPSIS
        Checks access to the server where winget gets its app catalog.
        Verifica o acesso ao servidor de onde o winget baixa o catálogo de apps.
    .DESCRIPTION
        Asks only for the headers (HEAD), so the catalog itself is not downloaded.
        Pede só o cabeçalho (HEAD), então o catálogo não é baixado.
    #>
    [CmdletBinding()]
    param()

    $uri = 'https://cdn.winget.microsoft.com/cache/source2.msix'
    try {
        $null = Invoke-WebRequest -Uri $uri -Method Head -UseBasicParsing -TimeoutSec 15 -ErrorAction Stop
        New-CheckResult -Name 'Internet' -Passed $true -Message (Get-SetupText InternetYes)
    }
    catch {
        New-CheckResult -Name 'Internet' -Passed $false -Message (
            Get-SetupText InternetNo -Values $_.Exception.Message)
    }
}

function Get-WingetVersion {
    <#
    .SYNOPSIS
        Returns the winget version, or nothing when winget does not work.
        Devolve a versão do winget, ou nada quando o winget não funciona.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param()

    try {
        $version = winget --version
        if ($LASTEXITCODE -eq 0) { $version }
    }
    catch {
        Write-Verbose "winget: $($_.Exception.Message)"
    }
}

function Test-WingetAvailable {
    <#
    .SYNOPSIS
        Checks if winget works for the current user.
        Verifica se o winget funciona para o usuário atual.
    #>
    [CmdletBinding()]
    param()

    $version = Get-WingetVersion
    if ($version) {
        New-CheckResult -Name 'winget' -Passed $true -Message "winget $version"
    }
    else {
        New-CheckResult -Name 'winget' -Passed $false -Message (Get-SetupText WingetNo)
    }
}

function Get-SetupCheck {
    <#
    .SYNOPSIS
        Runs the four checks and returns their results.
        Roda as quatro verificações e devolve os resultados.
    .EXAMPLE
        Get-SetupCheck | Format-List
    #>
    [CmdletBinding()]
    param()

    Test-WindowsVersion
    Test-AdministratorAccess
    Test-InternetAccess
    Test-WingetAvailable
}
