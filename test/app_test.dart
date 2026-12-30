import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rp_arcana/main.dart';
import 'package:rp_arcana/models.dart';
import 'package:rp_arcana/scryfall.dart';
import 'package:rp_arcana/screens/dice_dialog.dart';
import 'package:rp_arcana/screens/player_info.dart';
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

  test('sorteio percorre os painéis em sentido horário', () {
    expect([for (var n = 2; n <= 6; n++) clockwise(n)],
        [[0, 1], [0, 1, 2], [0, 1, 3, 2], [0, 1, 3, 4, 2], [0, 1, 3, 5, 4, 2]]);
  });

  test('dados ficam entre 1 e o número de lados', () {
    final rolls = rollDice(2000, 6);
    expect(rolls.length, 2000);
    expect(rolls.toSet(), {1, 2, 3, 4, 5, 6});
  });

  test('cada um dos dois comandantes conta 21 separado', () async {
    SharedPreferences.setMockInitialValues({});
    final s = Store();
    await s.load();
    s.setPartners(1, true);
    final p = s.players[0];
    s.commanderDamage(p, 1, 20);
    s.commanderDamage(p, 1, 20, second: true);
    expect([p.life, p.defeated], [20, false]);
    s.setPartners(1, false);
    expect(s.players[1].partners, isTrue, reason: 'há dano do segundo comandante');
    s.commanderDamage(p, 1, 1, second: true);
    expect(p.defeated, isTrue);
    s.update(() => s.monarch = 2);
    final again = Store();
    await again.load();
    expect([again.monarch, again.players[0].partnerDamage[1], again.players[1].partners], [2, 21, true]);
    again.newGame();
    expect([again.monarch, again.players[0].partnerDamage[1], again.players[1].partners], [null, 0, true]);
  });

  test('dados da versão anterior: veneno preservado e vida padrão vira 60', () async {
    final old = {'name': 'Ana', 'life': 33, 'poison': 4, 'cmd': [0, 7, 0, 0, 0, 0]};
    SharedPreferences.setMockInitialValues({
      'rp_arcana_v1': jsonEncode({'life': 40, 'players': [old, old], 'board': [], 'collection': [], 'decks': []}),
    });
    final s = Store();
    await s.load();
    expect([s.startingLife, s.players.length, s.players[0].life], [60, 2, 33]);
    expect([s.players[0].counter(poisonCounter), s.players[0].commanderDamage[1]], [4, 7]);
    // Depois de salvo na versão nova, escolher 40 é respeitado.
    s.newGame(life: 40);
    final again = Store();
    await again.load();
    expect(again.startingLife, 40);
  });

  testWidgets('animação termina mostrando o resultado sorteado', (tester) async {
    for (final (sides, result, label) in [(20, 17, '17'), (4, 3, '3'), (2, 1, 'Cara'), (2, 2, 'Coroa')]) {
      for (final t in [0.0, 0.3, 0.7, 1.0]) {
        await tester.pumpWidget(MaterialApp(
            home: Center(child: DieView(sides: sides, result: result, t: t, seed: 1, size: 100))));
      }
      expect(find.text(label), findsOneWidget);
    }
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
    expect([b.players[0].life, b.players[0].commanderDamage[1]], [55, 5]);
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
    // O popup abre virado para o jogador, em todas as quantidades.
    for (var n = 2; n <= 6; n++) {
      store.newGame(count: n);
      await tester.pumpAndSettle();
      for (var i = 0; i < n; i++) {
        final other = i == 0 ? 1 : 0;
        await tester.tap(find.byKey(Key('info-$i')));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Aumentar ${store.players[other].name}'));
        await tester.ensureVisible(find.byTooltip('Aumentar Veneno'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Aumentar Veneno'));
        await tester.pumpAndSettle();
        final p = store.players[i];
        expect([p.life, p.commanderDamage[other], p.counters], [store.startingLife - 1, 1, {poisonCounter: 1}]);
        await tester.tap(find.byTooltip('Fechar'));
        await tester.pumpAndSettle();
      }
    }
    // Monarca passa de um jogador para outro: só há uma coroa na mesa.
    Future<void> inPopup(int player, Finder target) async {
      await tester.tap(find.byKey(Key('info-$player')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Fechar'));
      await tester.pumpAndSettle();
    }

    for (final i in [0, 3]) {
      await inPopup(i, find.byKey(const Key('monarca')));
      expect(store.monarch, i);
      expect(find.byType(CrownIcon), findsOneWidget);
    }
    for (var i = 0; i < 6; i++) {
      await inPopup(i, find.byKey(const Key('parceiros')));
    }
    await inPopup(0, find.byTooltip('Aumentar ${store.players[1].name} (2º)'));
    expect(store.players[0].partnerDamage[1], 1);
    for (final (text, life) in [('75', 75), ('0', 75)]) {
      await tester.tap(find.byTooltip('Nova partida'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, 'Outro valor'), text);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Começar'));
      await tester.pumpAndSettle();
      expect(store.players.first.life, life);
    }
    // Com 0 a partida não começa; escolher um valor pronto resolve.
    await tester.tap(find.widgetWithText(ChoiceChip, '60'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Começar'));
    await tester.pumpAndSettle();
    expect([store.startingLife, store.players.last.life], [60, 60]);
    await tester.tap(find.byTooltip('Rolar dados'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Diminuir Quantidade'));
    for (var i = 0; i < 12; i++) {
      await tester.tap(find.byTooltip('Aumentar Quantidade'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('D100'));
    await tester.pumpAndSettle();
    final dice = tester.widgetList<DieView>(find.byType(DieView));
    expect(dice.length, 10);
    expect(find.text('Total: ${dice.fold(0, (s, d) => s + d.result)}'), findsOneWidget);
    await tester.tap(find.text('Moeda'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Caras: '), findsOneWidget);
    await tester.tap(find.text('Fechar'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Sortear quem começa'));
    await tester.pumpAndSettle();
    expect(find.textContaining('começa!'), findsOneWidget);
    // O primeiro toque só encerra o sorteio, sem mudar a vida.
    await tester.tapAt(const Offset(40, 250));
    await tester.pumpAndSettle();
    expect(find.textContaining('começa!'), findsNothing);
    expect(store.players.every((p) => p.life == store.startingLife), isTrue);
    await tester.tap(find.text('Mesa'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Virar todas'));
    await tester.pumpAndSettle();
    expect(find.text('Viradas: 3 · Poder total: 3'), findsOneWidget);
    await tester.tap(find.byTooltip('Tela cheia'));
    await tester.pumpAndSettle();
    // Sem ninguém de pé, o + de Virada não faz nada.
    await tester.tap(find.byTooltip('Aumentar Virada'));
    await tester.pumpAndSettle();
    expect([store.board.single.untapped, store.board.single.attacking], [0, 3]);
    await tester.tap(find.byTooltip('Aumentar Desvirada'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Aumentar Virada'));
    await tester.pumpAndSettle();
    expect([store.board.single.untapped, store.board.single.attacking], [0, 4]);
    // Só há atacantes: remove direto.
    await tester.tap(find.text('Remover'));
    await tester.pumpAndSettle();
    expect([store.board.single.untapped, store.board.single.attacking], [0, 3]);
    // Há dos dois tipos: pergunta qual.
    await tester.tap(find.byTooltip('Diminuir Virada'));
    await tester.pumpAndSettle();
    for (final (option, left) in [('Uma desvirada', [0, 2]), (null, [0, 1])]) {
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
