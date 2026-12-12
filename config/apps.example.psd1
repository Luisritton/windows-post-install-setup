# Example app list. Copy it to apps.local.psd1 and edit the copy.
# Lista de exemplo. Copie para apps.local.psd1 e edite a cópia.
#
# Id   = exact winget package ID. Find it with: winget search <name>
#        ID exato do pacote no winget. Procure com: winget search <nome>
# Name = text shown on screen and in the report
#        texto mostrado na tela e no relatório
# AlsoDetect = optional. Other winget IDs that also count as "already installed".
#        opcional. Outros IDs do winget que também contam como "já instalado".
@{
    Profiles = @{

        # Installed on every PC / Instalado em todo PC
        base = @{
            Apps = @(
                @{ Id = '7zip.7zip'; Name = '7-Zip' }
                # Google.Chrome downloads from a fixed URL, so its hash breaks after each Chrome release.
                # Google.Chrome baixa de um endereço fixo, então o hash quebra a cada versão nova do Chrome.
                @{ Id = 'Google.Chrome.EXE'; Name = 'Google Chrome'; AlsoDetect = 'Google.Chrome' }
                @{ Id = 'Mozilla.Firefox.pt-BR'; Name = 'Mozilla Firefox (pt-BR)'; AlsoDetect = 'Mozilla.Firefox' }
                @{ Id = 'Foxit.FoxitReader'; Name = 'Foxit PDF Reader'; AlsoDetect = 'Foxit.FoxitReader.Inno' }
                @{ Id = 'TheDocumentFoundation.LibreOffice'; Name = 'LibreOffice' }
                @{ Id = 'VideoLAN.VLC'; Name = 'VLC media player' }
                @{ Id = 'EclipseAdoptium.Temurin.8.JRE'; Name = 'Eclipse Temurin JRE 8 (Java)'; AlsoDetect = 'Oracle.JavaRuntimeEnvironment' }
            )
        }

        # Optional profiles go here, next to base. You choose them when you run the script.
        # Perfis opcionais ficam aqui, ao lado do base. Você escolhe ao rodar o script.
        # example = @{
        #     Apps = @(
        #         @{ Id = 'Publisher.App'; Name = 'App name' }
        #     )
        #
        #     # Copied from the "files" folder, next to the script.
        #     # Copiados da pasta "files", ao lado do script.
        #     # Destination: PublicDesktop or/ou PublicDownloads
        #     Files = @(
        #         @{ Source = 'guide.pdf'; Destination = 'PublicDownloads' }
        #     )
        #
        #     # Created on the public desktop if missing / Criados na área de trabalho pública se faltarem
        #     Shortcuts = @(
        #         @{ Name = 'App name'; Target = '%ProgramFiles%\App\App.exe' }
        #     )
        #
        #     # Reminders shown in the report. The script does not do them.
        #     # Lembretes mostrados no relatório. O script não faz estes passos.
        #     ManualSteps = @(
        #         'Print a test page'
        #     )
        # }
    }
}
