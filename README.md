# UmamiKit

Eventos do seu app iOS ou macOS num [Umami](https://umami.is) próprio. Só Swift, sem dependências.

- Uma linha por evento, sem travar o app.
- Fila no aparelho: sem rede, nada se perde.
- Sem dado pessoal, sem localização e sem rastreamento entre apps.

> **Versão atual:** 0.1.0 (veja o [CHANGELOG](CHANGELOG.md)). A API pode mudar até a 1.0.
>
> Este projeto não é oficial do Umami.

## Requisitos

| | |
|---|---|
| Plataforma | iOS 15 ou superior; macOS 12 ou superior |
| Swift | 6.0 ou superior (Xcode 16 ou mais novo). O seu app pode continuar no modo Swift 5. |
| Servidor | Umami 3, com a rota `/api/batch`. Feito a partir do código da 3.5.1; o envio a um servidor real ainda não foi testado. |
| Dependências | Nenhuma |

## 1. Pegue o Website ID

No painel do Umami, crie um site para o app e copie o **Website ID**. Ele é público: só permite enviar
eventos para aquele site, então pode ficar no código. Nunca ponha no app a senha ou uma chave de API do Umami.

Crie um site para testes e outro para a versão da loja, para não misturar os números.

## 2. Adicione o pacote

No Xcode: **File → Add Package Dependencies…** e cole `https://github.com/didisouzacosta/umami-ios`.

Ou no `Package.swift`:

```swift
.package(url: "https://github.com/didisouzacosta/umami-ios", from: "0.1.0")
// e no target: .product(name: "UmamiKit", package: "umami-ios")
```

## 3. Inicie e registre

```swift
import SwiftUI
import UmamiKit

@main
struct ShopApp: App {
    init() {
        Umami.start(
            host: URL(string: "https://umami.example.com")!,
            websiteID: "00000000-0000-0000-0000-000000000000"
        ) { options in
            options.isEnabled = UserDefaults.standard.object(forKey: "sharesUsage") as? Bool ?? true
        }
    }

    var body: some Scene {
        WindowGroup { ContentView() }
    }
}

// Em qualquer lugar:
Umami.trackScreen("/checkout", title: "Checkout")
Umami.track("purchase", data: ["plan": "pro", "items": 3, "is_first": true])
```

Todas as chamadas voltam na hora e nunca dão erro. Um problema aparece no log do sistema (subsistema `UmamiKit`).

### Opções

| Opção | Padrão | O que faz |
|---|---|---|
| `isEnabled` | `true` | Se coleta desde o início. Passe aqui a escolha que o app guardou. |
| `collectsLocation` | `false` | Com `true`, o servidor grava país, estado e cidade pelo IP. |
| `hostname` | bundle id | Aparece como host no Umami. Se ele não aceitar o nome, como um que termina só em números (`com.empresa.360`), aparece `localhost`. |
| `tag` | versão do app | Aparece como tag no Umami. |
| `appName` | nome do app | Aparece como navegador no Umami. |
| `flushInterval` | 30 s | Quanto um evento espera por outros antes do envio. |
| `maxQueueSize` | 100 | Quantos eventos esperam no aparelho (no máximo 1000). |
| `persistsQueue` | `true` | Com `false`, a fila fica só na memória. |

### Limites

O pacote confere estes limites antes de guardar o evento. O que não cabe é descartado, com aviso no log:

- **Nome do evento:** até 50 caracteres, sem começar com `=`, `+`, `-` ou `@`.
- **Dados:** até 50 propriedades, com chave de até 100 caracteres (limites do pacote, não do Umami). Números precisam
  ficar abaixo de 10¹⁵. Textos não descartam o evento: são cortados em 500 caracteres.
- **Caminho da tela:** até 500 caracteres, sempre com uma `/` no começo.

### Nos testes do seu app

Receba `any UmamiTracking` em vez de chamar `Umami` direto. Use `UmamiTracker()` no app e um dublê nos testes e nas
previews.

## Privacidade

- **Quem é a pessoa:** um código aleatório, criado no primeiro evento e guardado no app. Apagar o app apaga o código. O
  pacote não lê IDFA, IDFV nem o nome do aparelho.
- **Localização:** desligada. O Umami descobre a cidade pelo IP da conexão. Para evitar isso, o pacote manda junto o
  endereço neutro `192.0.2.1`, reservado para documentação, e o servidor deixa de gravar a localização. O IP real
  ainda chega ao servidor, como em qualquer conexão, e pode aparecer nos registros de acesso dele.
- **O que vai em cada evento:** nome ou tela, os dados que você passar, hora, versão do sistema, tipo de aparelho,
  tamanho da tela, idioma, nome, versão e bundle id do app, e o código aleatório da instalação.
- **Desligar:** `Umami.setEnabled(false)` cancela o envio, apaga a fila e esquece o código da pessoa. Quem guarda a
  escolha é o app, que a passa em `isEnabled` na próxima abertura.
- **Se o sistema abre o seu app em segundo plano:** com o iPhone reiniciado e ainda bloqueado, o app não consegue ler a
  escolha guardada, e o exemplo acima ligaria a coleta de quem a desligou. Nesse caso, só chame `Umami.start` quando
  `UIApplication.shared.isProtectedDataAvailable` for verdadeiro.
- **Trocar de pessoa:** `Umami.reset()` faz os próximos eventos contarem como outra pessoa.
- **É com você:** nunca ponha e-mail, nome, texto escrito pela pessoa ou identificadores em `track` e `trackScreen`.

### O que declarar na App Store

| Item | O que fazer |
|---|---|
| Manifesto de privacidade | Nada: o do pacote entra sozinho. Ele declara interação com o produto e um identificador (o código da instalação), não ligados à identidade, sem rastreamento, para análise, e o uso de `UserDefaults` (`CA92.1`). Com `collectsLocation`, declare a localização aproximada no manifesto do seu app. |
| Ficha de privacidade | Marque **Product Interaction** e **Device ID** (o código da instalação), finalidade **Analytics**, *não ligados ao usuário*. Com `collectsLocation`, marque também **Coarse Location**. |
| App Tracking Transparency | Não se aplica. |
| Permissões | Nenhuma. Num app de Mac com sandbox, ligue `com.apple.security.network.client`. |

## Offline

- **Quando envia:** a cada 30 s se houver eventos, com 20 eventos na fila, ao abrir o app, ao ir para o segundo plano
  ou voltar dele, e quando a rede volta. No Mac, também ao fechar o app, por até 2 s.
- **Sem rede ou com o servidor fora do ar:** espera 30 s, depois 60 s e assim por diante, até 1 hora. Se o servidor
  pedir um prazo (`Retry-After`), o pacote respeita, mesmo que a rede caia e volte. A
  espera fica só na memória: reabrir o app tenta de novo.
- **Limites:** 100 eventos e 7 dias. Passou disso, o mais antigo sai.
- **O que é descartado antes disso:** o que o servidor recusa (resposta 4xx, inclusive o bloqueio de um firewall, menos
  408, 425 e 429) e o evento que ele não consegue gravar em 5 envios nos quais gravou outros. Se ele não grava nenhum, a
  fila só espera.
- **iPhone reiniciado e ainda bloqueado:** a fila guardada não pode ser lida, então o pacote espera o desbloqueio para
  juntar tudo. Só afeta apps que o sistema abre em segundo plano. Se um evento novo for registrado nesse intervalo, a
  pessoa pode contar como nova.
- **Repetição rara:** se a resposta do servidor se perder no caminho, o lote é enviado de novo e pode contar em dobro.

## O que saber sobre o Umami

- **Robôs:** o Umami responde "ok" e descarta em silêncio o que parece robô, pelo `User-Agent`. O pacote usa um texto
  que passa nesse filtro e avisa no log quando nada foi gravado.
- **Pessoas e meses:** o Umami troca o código das sessões todo mês, por padrão. A mesma pessoa conta de novo no mês
  seguinte, e a retenção só vale dentro do mês. Isso se ajusta no servidor, em `SALT_ROTATION`.
- **Visitas:** cada hora de uso conta como uma visita.

## Segurança

- Só `https`. O `http` vale apenas para um servidor no próprio computador (`localhost`).
- Um redirecionamento é recusado: os eventos só vão para o endereço que você informou.
- Sessão de rede própria, sem cookies, cache ou credenciais.

## Peça para a sua IA integrar

```text
Integre o UmamiKit (https://github.com/didisouzacosta/umami-ios) neste app para enviar eventos ao meu Umami.

1. Peça para mim o endereço do servidor e o Website ID. Nunca peça senha nem chave de API.
2. Adicione o pacote por Swift Package Manager (produto "UmamiKit", "Up to Next Major" a partir de 0.1.0).
3. Chame Umami.start uma única vez no init() do App. Passe em options.isEnabled a escolha guardada pelo app.
4. Ponha um botão nos ajustes que chama Umami.setEnabled e guarda a escolha.
5. Injete `any UmamiTracking` onde houver testes; use UmamiTracker() no app.
6. Me mostre a lista de eventos antes de criar. Nada de dado pessoal ou texto escrito pela pessoa.
```

## Desenvolvimento

- Testes: `xcodebuild test -scheme UmamiKit -destination 'platform=iOS Simulator,name=iPhone 17e'`.
- Teste contra um Umami de verdade, com um site só para isso (sem as variáveis, ele é pulado). O prefixo
  `TEST_RUNNER_` leva a variável até o simulador:

  ```sh
  TEST_RUNNER_UMAMI_HOST="https://umami.example.com" TEST_RUNNER_UMAMI_WEBSITE_ID="<site de teste>" \
    xcodebuild test -scheme UmamiKit -destination 'platform=iOS Simulator,name=iPhone 17e' \
    -only-testing:UmamiKitTests/LiveServerTests
  ```

- Lint: `scripts/lint-swift.sh --fix` e depois `scripts/lint-swift.sh`.
- Regras para pessoas e agentes: [AGENTS.md](AGENTS.md), com o brief e o guia em `.ai/`. Depois de clonar, rode
  `git submodule update --init .ai/shared`.
