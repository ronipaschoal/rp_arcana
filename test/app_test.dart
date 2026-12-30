import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rp_arcana/main.dart';
import 'package:rp_arcana/models.dart';
import 'package:rp_arcana/scryfall.dart';
import 'package:rp_arcana/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

MtgCard goblin() => MtgCard(id: 'g', name: 'Goblin', power: '1', toughness: '1');

void main() {
  test('combate move fichas entre de pé e atacando', () {
    final t = TokenStack(card: goblin(), untapped: 5)..changeCounter(plusCounter, 2);
    t.attack(3);
    expect([t.untapped, t.attacking, t.attackPower], [2, 3, 9]);
    t.untapAll();
    expect([t.untapped, t.attacking], [5, 0]);
  });

  test('mudar atacando mantém o total', () {
    final t = TokenStack(card: goblin(), untapped: 2);
    final seen = <List<int>>[];
    for (final d in [1, 1, 1, -1, -1, -1]) {
      t.changeAttacking(d);
      seen.add([t.untapped, t.attacking]);
    }
    expect(seen, [[1, 1], [0, 2], [0, 2], [1, 1], [2, 0], [2, 0]]);
  });

  test('viradas salvas pela versão anterior não se perdem', () {
    final t = TokenStack.fromJson(
        {'id': 'x', 'card': goblin().toJson(), 'u': 2, 'a': 1, 't': 3, 'c': <String, int>{}});
    expect([t.untapped, t.attacking], [2, 4]);
  });

  test('separar mantém marcadores independentes', () {
    final t = TokenStack(card: goblin(), untapped: 3)..changeCounter(plusCounter, 1);
    final s = t.split(1)..changeCounter(plusCounter, 1);
    expect([t.untapped, t.powerText, s.untapped, s.powerText], [2, '2', 1, '3']);
  });

  test('lê lista de deck', () {
    expect(parseDeckList('Deck\n4 Lightning Bolt\r\n1x Sol Ring (CMR) 472\n\nSideboard\nXenagos'),
        {'Lightning Bolt': 4, 'Sol Ring': 1, 'Xenagos': 1});
  });

  test('traduz nomes de ficha', () {
    expect(translateToken('Soldado c:w'), 'soldier c:w');
  });

  test('curva ignora terrenos e comandante fica fora do grimório', () {
    final d = Deck(name: 'd', cards: [
      CardEntry(MtgCard(id: '1', name: 'A', cmc: 9), 1, commander: true),
      CardEntry(MtgCard(id: '2', name: 'B', cmc: 2), 4),
      CardEntry(MtgCard(id: '3', name: 'C', typeLine: 'Basic Land'), 10),
    ]);
    expect(d.curve, [0, 0, 4, 0, 0, 0, 0, 1]);
    expect(d.shuffled().length, 14);
  });

  test('dados sobrevivem a reabrir o app', () async {
    SharedPreferences.setMockInitialValues({});
    final a = Store();
    await a.load();
    a.addToken(goblin(), 3);
    a.update(() {
      a.board.first.changeCounter('Escudo', 1);
      a.decks.add(Deck(name: 'Meu', cards: [CardEntry(goblin(), 2)]));
    });
    a.commanderDamage(a.players[0], 1, 5);
    final b = Store();
    await b.load();
    expect(b.board.single.untapped, 3);
    expect(b.board.single.counters, {'Escudo': 1});
    expect(b.decks.single.size, 2);
    expect([b.players[0].life, b.players[0].commanderDamage[1]], [35, 5]);
  });

  testWidgets('telas cabem num celular e o ataque funciona', (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    store = Store()..addToken(goblin(), 3);
    store.update(() => store.decks.add(Deck(name: 'Meu', cards: [CardEntry(goblin(), 60)])));
    await tester.pumpWidget(const MtgApp());
    for (var n = 2; n <= 6; n++) {
      store.newGame(count: n);
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Mesa'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Atacar com todas'));
    await tester.pumpAndSettle();
    expect(find.text('Atacando: 3 · Poder total: 3'), findsOneWidget);
    await tester.tap(find.byTooltip('Tela cheia'));
    await tester.pumpAndSettle();
    // Sem ninguém de pé, o + de Atacando não faz nada.
    await tester.tap(find.byTooltip('Aumentar Atacando'));
    await tester.pumpAndSettle();
    expect([store.board.single.untapped, store.board.single.attacking], [0, 3]);
    await tester.tap(find.byTooltip('Aumentar De pé'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Aumentar Atacando'));
    await tester.pumpAndSettle();
    expect([store.board.single.untapped, store.board.single.attacking], [0, 4]);
    // Só há atacantes: remove direto.
    await tester.tap(find.text('Remover'));
    await tester.pumpAndSettle();
    expect([store.board.single.untapped, store.board.single.attacking], [0, 3]);
    // Há dos dois tipos: pergunta qual.
    await tester.tap(find.byTooltip('Diminuir Atacando'));
    await tester.pumpAndSettle();
    for (final (option, left) in [('Uma de pé', [0, 2]), (null, [0, 1])]) {
      await tester.tap(find.text('Remover'));
      await tester.pumpAndSettle();
      if (option != null) await tester.tap(find.text(option));
      await tester.pumpAndSettle();
      expect([store.board.single.untapped, store.board.single.attacking], left);
    }
    store.update(() => store.board.single.attacking = 4);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Desvirar tudo'));
    await tester.pumpAndSettle();
    expect([store.board.single.untapped, store.board.single.attacking], [4, 0]);
    for (final type in ['Voar', plusCounter]) {
      await tester.ensureVisible(find.text('Marcador').last);
      await tester.tap(find.text('Marcador').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text(type));
      await tester.pumpAndSettle();
    }
    expect(store.board.single.counters, {'Voar': 1, plusCounter: 1});
    expect(find.text('2/2'), findsOneWidget);
    await tester.tapAt(const Offset(180, 300));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Sair da tela cheia'), findsNothing);
    await tester.tapAt(const Offset(180, 300));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Sair da tela cheia'));
    await tester.pumpAndSettle();
    for (final tab in ['Cartas', 'Coleção', 'Decks']) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Meu'));
    await tester.pumpAndSettle();
    expect(find.text('Curva de mana'), findsOneWidget);
    await tester.tap(find.byTooltip('Testar mão inicial'));
    await tester.pumpAndSettle();
    expect(find.textContaining('7 na mão'), findsOneWidget);
  });
}
