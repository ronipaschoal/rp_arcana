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

  /// Índice do monarca; por ser um campo só, nunca há dois.
  int? monarch;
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
      monarch = j['monarch'] as int?;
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
          'monarch': monarch,
          'players': [for (final p in players) p.toJson()],
          'board': [for (final t in board) t.toJson()],
          'collection': [for (final e in collection) e.toJson()],
          'decks': [for (final d in decks) d.toJson()],
        }));
  }

  void newGame({int? count, int? life}) => update(() {
        startingLife = life ?? startingLife;
        monarch = null;
        final old = players;
        players = _newPlayers(count ?? players.length, startingLife);
        for (var i = 0; i < players.length && i < old.length; i++) {
          players[i].name = old[i].name;
          players[i].partners = old[i].partners;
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
  void commanderDamage(Player target, int from, int delta, {bool second = false}) {
    final damage = second ? target.partnerDamage : target.commanderDamage;
    if (damage[from] + delta < 0) return;
    update(() {
      damage[from] += delta;
      target.life -= delta;
    });
  }

  /// Só dá para desligar sem dano do segundo comandante, que ficaria escondido.
  bool canChangePartners(int index) => players.every((p) => p.partnerDamage[index] == 0);

  void setPartners(int index, bool on) {
    if (!canChangePartners(index)) return;
    update(() {
      players[index].partners = on;
      if (!on) players[index].counters.remove(secondCastsCounter);
    });
  }
}

Store store = Store();
