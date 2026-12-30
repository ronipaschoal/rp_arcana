import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

/// Estado do app, salvo no aparelho a cada mudança.
class Store extends ChangeNotifier {
  static const _key = 'rp_arcana_v1';

  SharedPreferences? _prefs;
  static const _defaultLife = 60;
  int startingLife = _defaultLife;
  List<Player> players = _newPlayers(4, _defaultLife);
  List<TokenStack> board = [];
  List<CardEntry> collection = [];
  List<Deck> decks = [];

  static List<Player> _newPlayers(int n, int life) =>
      [for (var i = 0; i < n; i++) Player(name: 'Jogador ${i + 1}', life: life)];

  Future<void> load() async {
    final prefs = _prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      List<T> read<T>(String key, T Function(Map<String, dynamic>) f) =>
          [for (final e in j[key] as List) f(Map<String, dynamic>.from(e as Map))];
      final savedPlayers = read('players', Player.fromJson);
      final savedBoard = read('board', TokenStack.fromJson);
      final savedCollection = read('collection', CardEntry.fromJson);
      final savedDecks = read('decks', Deck.fromJson);
      startingLife = j['life'] as int;
      // O padrão já foi 40: quem ainda estava nele passa ao novo, a partir da próxima partida.
      if (j['v'] == null && startingLife == 40) startingLife = _defaultLife;
      players = savedPlayers;
      board = savedBoard;
      collection = savedCollection;
      decks = savedDecks;
    } catch (e) {
      // Guarda uma cópia para não perder os dados na próxima gravação.
      await prefs.setString('${_key}_backup', raw);
      debugPrint('Falha ao ler os dados salvos: $e');
    }
  }

  /// Aplica uma mudança, avisa as telas e salva.
  void update(VoidCallback change) {
    change();
    notifyListeners();
    _prefs?.setString(
        _key,
        jsonEncode({
          'v': 2,
          'life': startingLife,
          'players': [for (final p in players) p.toJson()],
          'board': [for (final t in board) t.toJson()],
          'collection': [for (final e in collection) e.toJson()],
          'decks': [for (final d in decks) d.toJson()],
        }));
  }

  void newGame({int? count, int? life}) => update(() {
        startingLife = life ?? startingLife;
        final names = [for (final p in players) p.name];
        players = _newPlayers(count ?? players.length, startingLife);
        for (var i = 0; i < players.length && i < names.length; i++) {
          players[i].name = names[i];
        }
      });

  void addToken(MtgCard card, int n) => update(() {
        for (final t in board) {
          if (t.card.id == card.id && t.counters.isEmpty) {
            t.untapped += n;
            return;
          }
        }
        board.add(TokenStack(card: card, untapped: n));
      });

  /// Põe de pé todas as fichas da mesa.
  void untapBoard() => update(() {
        for (final t in board) {
          t.untapAll();
        }
      });

  /// Dano de comandante também reduz a vida.
  void commanderDamage(Player target, int from, int delta) {
    if (target.commanderDamage[from] + delta < 0) return;
    update(() {
      target.commanderDamage[from] += delta;
      target.life -= delta;
    });
  }
}

Store store = Store();
