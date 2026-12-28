# Changelog

Todas as mudanças relevantes do UmamiKit. O formato segue o [Keep a Changelog](https://keepachangelog.com/pt-BR/1.1.0/)
e as versões seguem o [SemVer](https://semver.org/lang/pt-BR/). Até a 1.0, uma versão menor (0.x) pode quebrar a API.

## [0.1.0] - 2026-12-28

### Adicionado

- `Umami.start`, `track`, `trackScreen`, `setEnabled`, `reset` e `flush`.
- `UmamiTracking` e `UmamiTracker`, para o app injetar um dublê nos testes.
- Fila no aparelho (100 eventos, 7 dias) com envio em lote por `/api/batch`, espera crescente e respeito ao
  `Retry-After`. Uma queda do servidor não apaga a fila.
- Localização desligada por padrão, com `collectsLocation` para ligar.
- Conferência dos limites do Umami antes de guardar o evento.
- Manifesto de privacidade.
