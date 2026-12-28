# Guia de arquitetura e desenvolvimento de UmamiKit

## Escopo e fontes de verdade

UmamiKit é uma biblioteca Swift Package Manager para iOS 15+ e macOS 12+ que envia eventos de uso a um servidor Umami.

As fontes deste checkout são, nesta ordem:

- AGENTS.md — regras de engenharia, coordenação e validação.
- PROJECT_BRIEF.md — produto, fluxos, estados e pendências.
- README.md — requisitos públicos e comandos.
- Código e configuração existentes — comportamento efetivamente conectado.

Não trate um tipo, string, pacote ou serviço sem callsite de produção como uma
feature disponível. Não faça migrações de nomes, pastas ou arquitetura sem
escopo explícito.

## Baseline efetiva

- Plataforma e versão mínima: iOS 15 e macOS 12.
- Projeto/workspace: `Package.swift` (Swift Package Manager).
- Schemes ou targets: `UmamiKit` e `UmamiKitTests`; o scheme é `UmamiKit`.
- Linguagem e versão: Swift 6, com `swiftLanguageModes: [.v6]`.
- Dependências permitidas: nenhuma.
- Requisitos de hardware: nenhum.

## Coordenação dos subagentes

Use os níveis de execução e os papéis definidos e detalhados no `AGENTS.md`,
executados por subagentes que o agente principal cria com a ferramenta em uso:

- Nível 0 (direto): o agente principal executa sem subagentes.
- Nível 1 (padrão): subagente no papel Developer com plano curto → revisão por
  subagente no papel Manager, somente leitura.
- Nível 2 (completo): Manager planeja → Developer implementa e valida →
  Manager revisa.

Correções voltam ao Developer e passam por re-revisão até não restarem
apontamentos `BLOCKING`. A base não fixa agentes, nomes nem modelos; registre
aqui somente preferências ou exceções do projeto.

- Nível mínimo por área ou tipo de tarefa: 2 para `Storage/`, `Platform/`, `Transport/` e o formato em `Model/`.

## Arquitetura

- Entrada e composição: `Umami` chama `UmamiHub.live()`, que monta rede, disco e contexto do aparelho.
- Domínio: `Model/` (formato do Umami), `Validation/` (limites do servidor) e `Delivery/` (quando enviar).
- Features: `UmamiClient` coleta, guarda e envia; `CommandLoop` trata as chamadas, antes e depois do `start`.
- Infraestrutura: `Network/` e `Transport/` (HTTP e resposta), `Storage/` (fila e id), `Platform/` (rede e ciclo de vida).
- Componentes compartilhados: nenhum.
- Testes: `Tests/UmamiKitTests/`, com as mesmas pastas do código, os dublês em `Support/` e o formato em `Fixtures/batch.json`.

## Estado, concorrência e efeitos

- Fonte de verdade de cada estado: o ator `UmamiClient` é o único dono da fila, do id e da espera entre envios.
- Isolamento de atores e tarefas: a API pública é síncrona e põe comandos num `AsyncStream`, tratados em ordem por uma tarefa. Só `DeviceContextProvider` e o tempo de segundo plano usam o `MainActor`.
- Cancelamento e invalidação de resultados obsoletos: desligar cancela o envio; depois de cada resposta, uma tarefa cancelada não toca mais na fila. `Work.id` impede que uma tarefa antiga limpe a nova.
- Fila ilegível no início (antes do primeiro desbloqueio): `needsRestore` impede gravar por cima; a leitura é refeita a cada evento e a cada envio.
- Limites de memória e trabalho pendente: fila de 100 eventos (até 1000), 7 dias, 5 tentativas por evento que o servidor não gravou enquanto gravava outros do mesmo lote, 50 eventos por lote, um envio por vez.
- Permissões, rede, arquivos e outros efeitos: rede só para o endereço do `start`; um arquivo em Application Support; uma chave em `UserDefaults`. Nenhuma permissão.

## Regras de implementação

- Injete serviços e protocolos nas fronteiras de comportamento.
- Use dublês nos testes e nas previews.
- Use sempre `async`; nada de `completionHandler`. Onde o sistema só oferece bloco, isole em um tipo de `Platform/`.
- Preserve cancelamento, isolamento e tratamento de erros.
- Não adicione dependências sem aprovação explícita.
- Mantenha segredos fora do repositório.
- Preserve alterações locais não relacionadas.

## Estilo e formatação Swift

- Convenção geral: [Google Swift Style Guide](https://google.github.io/swift/),
  com a exceção declarada de 4 espaços e 120 colunas, aplicada a todo código Swift, incluindo testes.
- Cadeias de modificadores SwiftUI: cada modificador em sua própria linha,
  conforme os exemplos da Apple em
  [Configuring Views](https://developer.apple.com/documentation/swiftui/configuring-views).
- `MARK:` obrigatório e espaçamento entre blocos conforme `SWIFT_REFERENCE.md`.
- Bootstrap/update sincronizam `.swiftlint.yml`, `.swiftformat`, `scripts/lint-swift.sh` e `scripts/fix-swift-spacing.pl` com manifesto e proteção de conflitos.
- Baseline desta base: SwiftLint 0.63.2 e SwiftFormat 0.63.0; confirme a instalação no consumidor e no CI.
- `scripts/lint-swift.sh` é o gate executável local/CI, verifica versões e cobre somente fontes, testes e `Package.swift` nos caminhos do consumidor. Conecte esse comando ao job obrigatório de CI do projeto.
- A base não distribui workflow de CI; chame `scripts/install-swift-tools.sh` e `scripts/lint-swift.sh` no CI do projeto (por exemplo, `ci_scripts/ci_post_clone.sh` no Xcode Cloud).
- Formate desde a criação: `scripts/lint-swift.sh --fix`; rascunhe MARKs ausentes com `scripts/lint-swift.sh --add-marks` e revise os nomes.
- Ferramentas: `scripts/lint-swift.sh` baixa sozinho as versões fixas (com SHA-256 conferido) para o cache por usuário `~/Library/Caches/swift-quality-tools` quando não as encontra no `PATH` ou no Homebrew; `scripts/install-swift-tools.sh` faz o mesmo antecipadamente (CI, Xcode Cloud, trabalho offline).
- Fase de build do Xcode (target sem sandbox de scripts): `scripts/lint-swift.sh --format-only`.
- Exceções locais justificadas: `RedirectRefusal` desliga `async_without_await` em uma linha, porque o protocolo exige `async`; sem ele o sistema segue o redirecionamento.

## Previews SwiftUI

- Toda `View` criada deve ter `#Preview` para cada estado de apresentação
  suportado, incluindo os estados de carregamento, vazio, erro e sucesso quando
  fizerem parte do contrato da tela.
- Use `@Previewable` em cada propriedade dinâmica local necessária para
  configurar esses estados dentro do corpo de `#Preview`. Esse macro só é
  válido nesse corpo e não substitui a declaração dos previews para cada estado.
- Injete dados e dependências determinísticos; não conecte previews a serviços
  reais, rede, autenticação ou arquivos mutáveis do usuário.
- Convenção confirmada com a documentação da Apple:
  [Previewable](<https://developer.apple.com/documentation/swiftui/previewable()>).

## Testes e validação

Registre comandos e resultados reais. Separe compilação e Simulator de
validação em dispositivo físico e de serviços externos.

- Testes unitários: `xcodebuild test -scheme UmamiKit -destination 'platform=iOS Simulator,name=iPhone 17e'`.
- Testes de integração: `LiveServerTests`, com `TEST_RUNNER_UMAMI_HOST` e `TEST_RUNNER_UMAMI_WEBSITE_ID` (veja o README).
- Build: o próprio `xcodebuild test`. Para extensões, confira com `swiftc -typecheck -application-extension` nos SDKs de iOS e macOS.
- Simulator: iPhone. Os testes não rodam no Mac (regra do dono, 2026-12-28).
- Dispositivo físico: fica com o dono.
- Serviços live: um Umami com um site só para testes; nunca o site da loja.
- Validações concluídas (0.1.0, 2026-12-28): suíte completa no simulador de iPhone, checagem para extensões nos SDKs de iOS e macOS, lint.
- Validações contra um Umami 3.5.1 de verdade (2026-12-28, do simulador): tela e evento gravados, filtro de robôs passou, site inexistente recusado, lote de 50 gravado em 6,6 s (o cliente desiste em 30 s). Com o mesmo id e IPs diferentes (IPv4 e IPv6), o servidor devolveu a mesma sessão. No painel, país, estado e cidade ficaram vazios (conferido pelo dono).
- Validações ainda não executadas: uso num app em iPhone físico.

## Entrega

- Checklist de aceitação: lint limpo, testes no simulador, checagem para extensões, revisão de código e de segurança.
- Arquivos de documentação a atualizar: `README.md`, `CHANGELOG.md`, este guia e o brief.
- Artefatos temporários a limpar: DerivedData próprio e logs dos testes.
- Estado de commit esperado: árvore limpa em `main`, com a tag da versão.
- Riscos conhecidos: uma versão nova do Umami pode mudar o filtro de robôs, o uso do campo `ip` ou o cálculo da sessão.
