# RP Arcana

App Flutter para partidas de Magic: The Gathering: contador de vida, mesa de fichas, busca de cartas,
coleção e decks. Plataformas: Android, iOS e web. Textos da interface e comentários em português.

## Comandos

```
flutter analyze
flutter test
flutter test --plain-name "parte do nome"   # um teste só
flutter run -d chrome
flutter build apk --release
```

Antes de concluir uma mudança, `flutter analyze` deve ficar sem avisos e os testes devem passar.

## Estrutura

- `lib/models.dart`: dados e regras do jogo, sem dependência de interface.
- `lib/store.dart`: estado global (`store`, um `ChangeNotifier`) salvo em `shared_preferences`.
- `lib/scryfall.dart`: cliente da API do Scryfall.
- `lib/widgets.dart`: componentes compartilhados (imagem, contador +/−, marcadores, diálogos).
- `lib/screens/`: uma tela por arquivo; coleção, decks e mão inicial ficam em `library_screens.dart`.
  `player_info.dart` e `dice_dialog.dart` são partes da tela de vida.
- `test/app_test.dart`: regras do jogo, persistência e um percurso pelas telas em 360x720.

## Estado e dados salvos

- Toda mudança de estado passa por `store.update(() { ... })`, que avisa as telas e salva. As telas escutam
  com `ListenableBuilder`.
- Ao mudar o formato de um `toJson`/`fromJson`, continue lendo os dados já salvos (exemplo: o campo antigo
  `'t'` em `TokenStack.fromJson`) e cubra isso com um teste.

## Regras das fichas (`TokenStack`)

- Atacando e virada são o mesmo estado: `attacking` no código, "Virada" na interface. `untapped` aparece como
  "Desvirada".
- Mudar Virada só move fichas de/para Desvirada; o total não muda. O total muda pelo +/− de Desvirada, por
  "Remover" e ao adicionar fichas pela busca.
- Os marcadores valem para cada ficha do grupo. "Separar 1" cria outro grupo para marcar uma só.
- Só `+1/+1` e `-1/-1` alteram poder/resistência; os outros marcadores são lembretes.
- "Desvirar tudo" vale para a mesa inteira, também na tela cheia.

## Tela de vida

- Vida inicial padrão: 60. A última escolhida fica salva.
- Cada painel gira para fora do aparelho (`_turns`); o popup de `player_info.dart` abre no mesmo giro.
- No retângulo do painel, a grade mostra o dano de comandante na posição de cada jogador na mesa.
- Dano de comandante também reduz a vida (`store.commanderDamage`).
- Dois comandantes (`partners`): o dano do segundo fica em `partnerDamage`, e cada um conta 21 separado.
- O monarca é um só (`store.monarch`) e sai ao começar uma nova partida.
- Dados e sorteio são decididos antes; a animação só revela o resultado.

## Scryfall

- As chamadas passam por `_send`, que as enfileira com intervalo de 500 ms por causa do limite da API.
- Fichas quase não têm nome em português na API: `_tokenNames` traduz os mais comuns.
- Os testes não devem depender da rede.

## Interface

- O app é travado em retrato. Os controles precisam caber em telas estreitas (360 de largura).
- Use `CardImage` para imagens de cartas: ele guarda em cache e tenta de novo quando a rede falha.
