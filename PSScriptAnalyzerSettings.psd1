# Settings for PSScriptAnalyzer. Use: Invoke-ScriptAnalyzer -Path . -Recurse -Settings .\PSScriptAnalyzerSettings.psd1
# Configuração do PSScriptAnalyzer. Uso: Invoke-ScriptAnalyzer -Path . -Recurse -Settings .\PSScriptAnalyzerSettings.psd1
@{
    ExcludeRules = @(
        # The script is a console tool: Write-Host shows coloured status lines to the technician on purpose.
        # O script é uma ferramenta de console: o Write-Host mostra linhas coloridas ao técnico de propósito.
        'PSAvoidUsingWriteHost'
    )
}
