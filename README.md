# windows-post-install-setup

[![Tests](https://github.com/Luisritton/windows-post-install-setup/actions/workflows/tests.yml/badge.svg)](https://github.com/Luisritton/windows-post-install-setup/actions/workflows/tests.yml)

PowerShell script that prepares a freshly installed Windows PC: installs a list of apps with **winget**, copies files to public folders, creates desktop shortcuts and writes a report of what happened.

[Português abaixo](#português)

![Second run in a Windows 11 VM: every app is already installed, so nothing is reinstalled](docs/images/5-second-run-en.png)

*Second run in a Windows 11 test VM, in English (`-Language en`): all 7 apps are already installed, so nothing is reinstalled. The first real run, which installed them, is [in this screenshot](docs/images/2-first-run.png) (in Portuguese, the language of the VM).*

## The problem

I work in IT support, and part of the job is formatting PCs and installing the same set of apps on each one. Doing it by hand means clicking through installers, remembering the list and noting what went wrong. This script does the repetitive part and leaves a report, so the technician only checks the result and does the steps that need a person.

## How it works

1. **Reads the app list** from a config file (`config/*.psd1`), checks it, and stops with a clear message if something is wrong.
2. **Runs four checks:** Windows version, administrator rights, internet access to the winget server, and winget itself. If one fails, it stops before changing anything.
3. **Shows the plan and asks for one confirmation**, because winget accepts the apps' license terms on your behalf.
4. **Installs each app** for all users when the package allows it. If an app is already installed, it skips it; if one fails, it records why and moves on to the next.
5. **Copies files and creates shortcuts** (optional, per profile).
6. **Writes an HTML and a JSON report**: what was installed, what already existed, what failed and how long it took.

![HTML report from the second run. The computer name is hidden.](docs/images/6-report-en.png)

*HTML report from that run. It took 21 s, 19.5 of them on the first app check. The computer name is hidden.*

### Features

- **Simulation mode** (`-WhatIf`): shows what would happen without installing, copying or creating anything.
- **Idempotent:** running it twice does not reinstall anything. In the test VM, the second run took 8.5 s.
- **Profiles:** `base` is installed on every PC, and other profiles are added on top when needed.
- **Clear errors:** winget exit codes become readable messages, such as "ID not found in winget (0x8A150014)".
- **Two languages:** English and Portuguese, following Windows (or `-Language en|pt`).
- **Config apart from code:** anyone can change the app list without touching the script.

## Requirements

- Windows 11, or Windows 10 version 1809 or later. **Only Windows 11 was tested**; see [Limitations](#limitations).
- Windows PowerShell 5.1, which comes with Windows.
- winget (App Installer). It comes with current Windows versions.
- Administrator rights for a real run. A simulation runs without them.

## How to run

**Get the project first:** on this page choose **Code > Download ZIP** and extract it, or clone it:

```powershell
git clone https://github.com/Luisritton/windows-post-install-setup.git
```

**Easiest way:** right-click `Start-Setup.cmd` and choose **Run as administrator**. It asks which profiles to use and whether to simulate or install. Pressing Enter means simulation, the safe choice.

**From PowerShell, as administrator:**

```powershell
Set-ExecutionPolicy -Scope Process Bypass -Force   # only for this window
.\Start-Setup.ps1 -WhatIf                          # simulation
.\Start-Setup.ps1                                  # real run
.\Start-Setup.ps1 -ProfileName myprofile           # base + a profile from your config
```

The exit code is `0` when everything worked and `1` when something failed, the checks stopped the run, or you cancelled it. The reports go to the `reports` folder.

## Configuration

Copy `config/apps.example.psd1` to `config/apps.local.psd1` and edit the copy. Your local list is ignored by Git, so it never ends up in the repository.

```powershell
@{
    Profiles = @{
        base = @{
            Apps = @(
                @{ Id = '7zip.7zip'; Name = '7-Zip' }
                @{ Id = 'Google.Chrome.EXE'; Name = 'Google Chrome'; AlsoDetect = 'Google.Chrome' }
            )
        }
    }
}
```

- `Id`: exact winget package ID. Find it with `winget search <name>`.
- `AlsoDetect`: optional. Other IDs that also count as "already installed".
- A profile can also have `Files` (copied from the `files` folder), `Shortcuts` and `ManualSteps` (reminders shown in the report). The example file shows all of them.

The file is read with `Import-PowerShellDataFile`, which only accepts data, so a config file cannot run commands.

## Testing

**Manual tests in a Windows 11 virtual machine** (VirtualBox, Windows 11 Enterprise Evaluation, 2 vCPUs, 4 GB RAM), with snapshots to start from a clean state:

| Test | Result |
|---|---|
| Simulation changes nothing | Passed |
| First real run installs the apps | Passed: 7 of 7 installed in **2702.9 s (about 45 min)**, exit code 0 |
| Second run reinstalls nothing | Passed: 7 of 7 "already installed" in **8.5 s** |
| A wrong ID fails and the rest continues | Passed: fake ID failed with 0x8A150014, the next app installed, exit code 1 |
| No internet stops with a clear message | Passed: stopped at the Internet check, nothing changed, exit code 1 |

Screenshots: [simulation](docs/images/1-simulation.png) · [first run](docs/images/2-first-run.png) · [second run](docs/images/3-second-run.png) · [report of the first run](docs/images/4-report.png). These four are in Portuguese.

The install time depends on the internet connection and the PC, so it is only what I measured in this VM, not a promise. The VM is small (2 vCPUs, 4 GB RAM), and most of the 45 minutes went into two apps: LibreOffice took about 20 minutes and Foxit about 11. These runs used winget **v1.6.10121**, the version that came with the image, and **v1.30.320**, after the Microsoft Store updated it.

**Automated tests:** 68 [Pester](https://pester.dev) tests for the parts that can be tested without installing anything: config validation, checks, winget error handling (with winget replaced by a fake), files and shortcuts (in a temporary folder), report, menu and language files. All 68 passed with Pester 6.3.0 inside the VM. [GitHub Actions](.github/workflows/tests.yml) runs them again, with PSScriptAnalyzer, on every push.

```powershell
Invoke-Pester -Path .\tests -Output Detailed
Invoke-ScriptAnalyzer -Path . -Recurse -Settings .\PSScriptAnalyzerSettings.psd1
```

**PSScriptAnalyzer:** no errors and no warnings in the script code. `PSAvoidUsingWriteHost` is turned off on purpose, because this is a console tool that shows coloured status lines. The remaining warnings are in the test files: the analyzer does not see that Pester's `BeforeEach` passes variables to the tests.

**Bugs the tests found:**
- **Google Chrome failed with a hash error (0x8A150011).** The `Google.Chrome` package downloads from a fixed URL, so its hash breaks every time Google releases a new version. I switched to `Google.Chrome.EXE`, which uses a versioned URL, and the script no longer retries a hash error.
- **The profile menu accepted "1,x" as "profile 1".** An item found before the invalid one leaked out of the loop. A Pester test caught it, and the loop was rewritten.

## Limitations

- **Tested only in one Windows 11 virtual machine.** Not yet tested on Windows 10, on real hardware or with a domain account.
- **Files, shortcuts and manual steps** were tested with Pester and in an end-to-end run on my PC with temporary folders and a fake winget, but not in a real run in the VM, because the example config has none.
- **The interactive menu** (`Start-Setup.cmd`) was tested on my PC with a fake winget. In the VM I ran `Start-Setup.ps1` directly.
- **It depends on the winget catalog.** If a package changes or breaks (like the Chrome hash), the install fails until the package is fixed. The report shows which app failed and why.
- **Not every installer supports "for all users".** When a package has no such installer, the script uses the default one and says so in the report, because other users may not get that app.
- **It does not handle licences.** It installs whatever package IDs are in the config. The example list has only free apps; check each app's licence terms before using it at work.
- **It does not configure Windows** (users, domain, printers, settings). That remains manual and can be listed in `ManualSteps`.

## How I built it

This is **AI-assisted development**: I used Claude Code to help write the code, and I made the decisions and checked the results.

- **I defined the problem and the rules:** what to install, the order, the safety rules (simulation mode, nothing secret or work-related in the repository, testing only in a VM) and what "done" means.
- **I reviewed the code** and can explain each part. I asked for comments in English and Portuguese so the code stays readable.
- **I tested it:** I set up the VirtualBox VM, ran every manual test, ran the Pester tests and sent the results back. The Chrome hash bug above only showed up in a real run in the VM.
- **I documented the limits** above, including what was not tested.

## License

[MIT](LICENSE)

---

# Português

Script de PowerShell que prepara um PC com Windows recém-instalado: instala uma lista de aplicativos com o **winget**, copia arquivos para pastas públicas, cria atalhos na área de trabalho e gera um relatório do que foi feito.

![Primeira execução real numa VM com Windows 11: todos os apps instalados, código de saída 0](docs/images/2-first-run.png)

## O problema

Trabalho com suporte de TI, e parte do trabalho é formatar PCs e instalar o mesmo conjunto de aplicativos em cada um. Fazer isso na mão significa clicar em instaladores, lembrar da lista e anotar o que deu errado. Este script faz a parte repetitiva e deixa um relatório, para o técnico só conferir o resultado e fazer o que precisa de uma pessoa.

## Como funciona

1. **Lê a lista de apps** de um arquivo de configuração (`config/*.psd1`), confere e para com uma mensagem clara se algo estiver errado.
2. **Faz quatro verificações:** versão do Windows, direitos de administrador, acesso ao servidor do winget e o próprio winget. Se uma falhar, para antes de mudar qualquer coisa.
3. **Mostra o plano e pede uma confirmação**, porque o winget aceita os termos de licença dos apps em seu nome.
4. **Instala cada app** para todos os usuários, quando o pacote permite. Se o app já existe, pula; se um falha, registra o motivo e segue para o próximo.
5. **Copia arquivos e cria atalhos** (opcional, por perfil).
6. **Gera um relatório em HTML e JSON**: o que foi instalado, o que já existia, o que falhou e quanto tempo levou.

![Relatório HTML da mesma execução. O nome do computador está escondido.](docs/images/4-report.png)

### Recursos

- **Modo de simulação** (`-WhatIf`): mostra o que faria, sem instalar, copiar ou criar nada.
- **Idempotente:** rodar duas vezes não reinstala nada. Na VM de teste, a segunda execução levou 8,5 s.
- **Perfis:** o `base` vai em todo PC, e outros perfis são somados quando precisa.
- **Erros claros:** os códigos do winget viram mensagens legíveis, como "ID não encontrado no winget (0x8A150014)".
- **Dois idiomas:** inglês e português, seguindo o Windows (ou `-Language en|pt`).
- **Configuração separada do código:** qualquer pessoa muda a lista de apps sem mexer no script.

## Requisitos

- Windows 11, ou Windows 10 versão 1809 ou mais nova. **Só o Windows 11 foi testado**; veja [Limitações](#limitações).
- Windows PowerShell 5.1, que já vem no Windows.
- winget (Instalador de Aplicativo). Já vem nas versões atuais do Windows.
- Direitos de administrador para a execução real. A simulação roda sem eles.

## Como rodar

**Primeiro, baixe o projeto:** nesta página, escolha **Code > Download ZIP** e extraia, ou clone:

```powershell
git clone https://github.com/Luisritton/windows-post-install-setup.git
```

**Jeito mais fácil:** clique com o botão direito em `Start-Setup.cmd` e escolha **Executar como administrador**. Ele pergunta quais perfis usar e se é para simular ou instalar. Enter significa simulação, a opção segura.

**Pelo PowerShell, como administrador:**

```powershell
Set-ExecutionPolicy -Scope Process Bypass -Force   # só para esta janela
.\Start-Setup.ps1 -WhatIf                          # simulação
.\Start-Setup.ps1                                  # execução real
.\Start-Setup.ps1 -ProfileName meuperfil           # base + um perfil da sua configuração
```

O código de saída é `0` quando tudo deu certo e `1` quando algo falhou, as verificações pararam a execução ou você cancelou. Os relatórios ficam na pasta `reports`.

## Configuração

Copie `config/apps.example.psd1` para `config/apps.local.psd1` e edite a cópia. A sua lista local é ignorada pelo Git, então nunca vai para o repositório.

- `Id`: ID exato do pacote no winget. Procure com `winget search <nome>`.
- `AlsoDetect`: opcional. Outros IDs que também contam como "já instalado".
- Um perfil também pode ter `Files` (copiados da pasta `files`), `Shortcuts` e `ManualSteps` (lembretes no relatório). O arquivo de exemplo mostra todos.

O arquivo é lido com `Import-PowerShellDataFile`, que só aceita dados, então um arquivo de configuração não consegue rodar comandos.

## Testes

**Testes manuais numa máquina virtual com Windows 11** (VirtualBox, Windows 11 Enterprise Evaluation, 2 vCPUs, 4 GB de RAM), com snapshots para começar sempre do zero:

| Teste | Resultado |
|---|---|
| A simulação não muda nada | Passou |
| A primeira execução real instala os apps | Passou: 7 de 7 instalados em **2702,9 s (uns 45 min)**, código de saída 0 |
| A segunda execução não reinstala nada | Passou: 7 de 7 "já instalado" em **8,5 s** |
| Um ID errado falha e o resto continua | Passou: o ID falso falhou com 0x8A150014, o app seguinte instalou, código de saída 1 |
| Sem internet, para com uma mensagem clara | Passou: parou na verificação de internet, nada mudou, código de saída 1 |

Prints: [simulação](docs/images/1-simulation.png) · [primeira execução](docs/images/2-first-run.png) · [segunda execução](docs/images/3-second-run.png) · [relatório](docs/images/4-report.png).

O tempo de instalação depende da internet e do PC, então é só o que eu medi nesta VM, não uma promessa. A VM é pequena (2 vCPUs, 4 GB de RAM), e a maior parte dos 45 minutos foi em dois apps: o LibreOffice levou uns 20 minutos e o Foxit uns 11. Essas execuções usaram o winget **v1.6.10121**, a versão que veio na imagem, e o **v1.30.320**, depois que a Microsoft Store atualizou.

**Testes automáticos:** 68 testes com [Pester](https://pester.dev) para as partes que dá para testar sem instalar nada: validação da configuração, verificações, tratamento de erros do winget (com o winget trocado por um falso), arquivos e atalhos (numa pasta temporária), relatório, menu e arquivos de idioma. Os 68 passaram com o Pester 6.3.0 dentro da VM. O [GitHub Actions](.github/workflows/tests.yml) roda os testes de novo, junto com o PSScriptAnalyzer, a cada push.

**PSScriptAnalyzer:** nenhum erro e nenhum aviso no código do script. O `PSAvoidUsingWriteHost` está desligado de propósito, porque é uma ferramenta de console que mostra linhas coloridas. Os avisos que sobram são nos arquivos de teste: o analisador não percebe que o `BeforeEach` do Pester entrega variáveis aos testes.

**Bugs que os testes acharam:**
- **O Google Chrome falhou com erro de hash (0x8A150011).** O pacote `Google.Chrome` baixa de um endereço fixo, então o hash quebra toda vez que o Google lança uma versão nova. Troquei para `Google.Chrome.EXE`, que usa um endereço com a versão, e o script não repete mais a tentativa num erro de hash.
- **O menu de perfis aceitava "1,x" como "perfil 1".** Um item achado antes do inválido escapava do laço. Um teste do Pester pegou, e o laço foi reescrito.

## Limitações

- **Testado só numa máquina virtual com Windows 11.** Ainda não foi testado no Windows 10, em computador físico nem com conta de domínio.
- **Arquivos, atalhos e passos manuais** foram testados com o Pester e numa execução de ponta a ponta no meu PC, com pastas temporárias e um winget falso, mas não numa execução real na VM, porque a configuração de exemplo não tem nenhum.
- **O menu interativo** (`Start-Setup.cmd`) foi testado no meu PC com um winget falso. Na VM, rodei o `Start-Setup.ps1` direto.
- **Depende do catálogo do winget.** Se um pacote muda ou quebra (como o hash do Chrome), a instalação falha até o pacote ser corrigido. O relatório mostra qual app falhou e por quê.
- **Nem todo instalador aceita "para todos os usuários".** Quando o pacote não tem esse instalador, o script usa o padrão e avisa no relatório, porque outros usuários podem ficar sem aquele app.
- **Não cuida de licenças.** Instala os IDs que estiverem na configuração. A lista de exemplo só tem apps gratuitos; confira os termos de licença de cada app antes de usar no trabalho.
- **Não configura o Windows** (usuários, domínio, impressoras, configurações). Isso continua manual e pode ser listado em `ManualSteps`.

## Como eu construí

É **desenvolvimento assistido por IA** (*AI-assisted development*): usei o Claude Code para ajudar a escrever o código, e as decisões e a conferência dos resultados foram minhas.

- **Defini o problema e as regras:** o que instalar, a ordem, as regras de segurança (modo de simulação, nada secreto ou do trabalho no repositório, testes só em VM) e o que é "pronto".
- **Revisei o código** e sei explicar cada parte. Pedi comentários em inglês e português para o código continuar legível.
- **Testei:** montei a VM no VirtualBox, rodei todos os testes manuais, rodei o Pester e mandei os resultados de volta. O bug do hash do Chrome, acima, só apareceu numa execução real na VM.
- **Documentei os limites** acima, inclusive o que não foi testado.

## Licença

[MIT](LICENSE)
