# UmamiKit — Brief do produto

## Identidade do produto

- Nome: UmamiKit (repositório `umami-ios`).
- Plataforma: pacote Swift (SPM) para iOS 15+ e macOS 12+, sem dependências.
- Problema que resolve: o Umami só tem cliente oficial para web. Um app precisa montar o envio à mão e cai em três
  armadilhas do servidor: o filtro de robôs descarta o evento em silêncio, a cidade da pessoa é gravada por padrão e a
  mesma pessoa é contada de novo quando troca de rede.
- Público principal: os apps do dono (Papinho e CleanerXcode) e quem usa um Umami próprio.
- Proposta de valor: registrar eventos em uma linha, sem dado pessoal, sem travar o app e sem perder evento offline.

## Experiência principal

### Fluxos

- Fluxo de entrada: `Umami.start(host:websiteID:)` na abertura do app. Um endereço ou Website ID inválido deixa o
  pacote desligado, com aviso no log.
- Fluxo principal: `Umami.track(_:data:)` e `Umami.trackScreen(_:title:)` voltam na hora. O evento vai para a fila no
  aparelho e sai em lote por `POST /api/batch`.
- Fluxos alternativos: `setEnabled(false)` cancela o envio, apaga a fila e esquece o id da instalação; `reset()` troca o
  id; `flush()` espera a fila sair.

### Estados

- Desligado (antes do `start`, com configuração inválida ou depois de `setEnabled(false)`): nada é guardado nem enviado.
- Ligado com rede: a fila sai a cada 30 s, com 20 eventos ou quando o app vai para o segundo plano.
- Sem rede, 429 ou 5xx: a fila espera no aparelho e o envio tenta de novo com espera crescente (30 s até 1 h) ou no
  prazo do `Retry-After`.
- Recusado (4xx): o evento é descartado com aviso no log, porque repetir não adianta.
- Não gravado (200 com erro 500 no evento): com o banco fora do ar, o Umami responde assim para todos, e a fila espera.
  Só conta como tentativa quando outro evento do mesmo lote foi gravado; na quinta, o evento sai.

## Recursos e limites

- Recursos disponíveis: eventos com dados tipados, visitas, fila em disco, envio em lote, ligar e desligar, troca de id.
- Recursos premium ou condicionais: nenhum.
- Limites conhecidos:
  - fila de 100 eventos e 7 dias; passou disso, o mais antigo sai;
  - a entrega é "ao menos uma vez": se a resposta do servidor se perder, o lote é enviado de novo e pode duplicar;
  - se o app registrar um evento depois de o iPhone reiniciar e antes do primeiro desbloqueio, o id guardado não pode
    ser lido, e um id novo toma o lugar dele;
  - a hora do evento é a do relógio do aparelho, em segundos;
  - o Umami troca o código da sessão todo mês por padrão (`SALT_ROTATION`), então a retenção só vale dentro do mês.
- Recursos planejados, mas ainda não conectados: nenhum. Funis e retenção são do painel do Umami. `identify`, replays,
  Umami Errors, receita e rastreio automático de telas estão fora do escopo.

## Dados e persistência

- Modelos: `CollectionPayload` (o que o Umami recebe) e `QueuedEvent` (o evento guardado).
- Fonte primária dos dados: o app que chama a API.
- Armazenamento local: a fila em `Application Support/UmamiKit/queue.json`, fora do backup; o id da instalação, um UUID
  aleatório, em `UserDefaults`.
- Sincronização ou serviços externos: só o servidor Umami informado no `start`.
- Regras de migração e recuperação: um arquivo de fila danificado vira fila vazia. Um que ainda não pode ser lido é
  mantido, e a leitura é refeita.

## Validação

- Validações concluídas: veja o [guia](PROJECT_GUIDE.md#testes-e-validação).
- Validações pendentes: conferir no painel que nenhuma localização foi gravada e uso num iPhone de verdade.
- Condições de hardware, conta ou serviço: o teste contra um servidor precisa de um Website ID.

## Mapa de fontes

| Fluxo | Onde |
| --- | --- |
| API pública | `Sources/UmamiKit/Public/` |
| Formato do Umami | `Sources/UmamiKit/Model/` |
| Limites do servidor | `Sources/UmamiKit/Validation/` |
| Requisição HTTP | `Sources/UmamiKit/Network/` |
| Resposta e decisão | `Sources/UmamiKit/Transport/`, `Sources/UmamiKit/Delivery/` |
| Fila e id | `Sources/UmamiKit/Storage/` |
| Ordem das chamadas, ciclo de vida e rede | `Sources/UmamiKit/Platform/` |

## Pendências e decisões

- Decisão (2026-12-28): **sem localização por padrão.** O servidor grava país, estado e cidade pelo IP. Com
  `collectsLocation = false`, o pacote manda o IP neutro `192.0.2.1` (RFC 5737, só para documentação) no campo `ip`, e o
  servidor ignora a localização.
- Decisão (2026-12-28): **sessão estável.** O Umami calcula a sessão com IP, User-Agent, id e o código do mês. O IP neutro
  e o User-Agent fixo por plataforma deixam só o id variar. Por isso o User-Agent não leva versão, e o id sempre vai.
- Decisão (2026-12-28): **User-Agent `UmamiKit (Apple; iOS)` e `UmamiKit (Apple; macOS)`.** O filtro `isbot` do servidor
  recusa textos como `Papinho (iPhone)`; estes dois passam.
- Decisão (2026-12-28): **só `/api/batch`, sem o token `x-umami-cache`.** Com `timestamp`, o servidor não renova a visita
  de quem manda o token, e uma visita duraria para sempre. Sem ele, a visita é por hora.
- Decisão (2026-12-28): **desligar esquece a pessoa.** `setEnabled(false)` apaga também o id; ligar de novo cria outro.
- Risco: uma versão nova do Umami pode mudar o cálculo da sessão, o uso do campo `ip` ou o filtro de robôs. Rode o
  `LiveServerTests` a cada atualização do servidor.
- Próximo passo: usar no Papinho e no CleanerXcode.
