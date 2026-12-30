import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'models.dart';

/// Fichas quase não têm nome em português no Scryfall, então traduzimos as comuns.
const _tokenNames = {
  'anjo': 'angel', 'aranha': 'spider', 'artefato': 'artifact', 'besta': 'beast', 'cavaleiro': 'knight',
  'cavalo': 'horse', 'clérigo': 'cleric', 'comida': 'food', 'demônio': 'demon', 'dinossauro': 'dinosaur',
  'dragão': 'dragon', 'elefante': 'elephant', 'elfo': 'elf', 'esqueleto': 'skeleton', 'espírito': 'spirit',
  'esquilo': 'squirrel', 'fada': 'faerie', 'gato': 'cat', 'gigante': 'giant', 'guerreiro': 'warrior',
  'humano': 'human', 'inseto': 'insect', 'lobo': 'wolf', 'lobisomem': 'werewolf', 'mago': 'wizard',
  'pássaro': 'bird', 'peixe': 'fish', 'pirata': 'pirate', 'pista': 'clue', 'planta': 'plant',
  'rato': 'rat', 'sangue': 'blood', 'sapo': 'frog', 'serpente': 'snake', 'soldado': 'soldier',
  'tesouro': 'treasure', 'tritão': 'merfolk', 'urso': 'bear', 'vampiro': 'vampire', 'zumbi': 'zombie',
};

String translateToken(String text) =>
    text.split(' ').map((w) => _tokenNames[w.toLowerCase()] ?? w).join(' ');

class ScryfallException implements Exception {
  ScryfallException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Cliente da API pública do Scryfall (https://scryfall.com/docs/api).
class Scryfall {
  Scryfall([http.Client? client]) : _client = client ?? http.Client();

  final http.Client _client;

  /// A API limita a frequência de chamadas, então elas saem em fila e espaçadas.
  static const _gap = Duration(milliseconds: 500);
  Future<void> _queue = Future.value();

  Map<String, String> get _headers => {
        'Accept': 'application/json',
        // O navegador não permite definir o User-Agent.
        if (!kIsWeb) 'User-Agent': 'MtgCompanion/1.0',
      };

  Future<Map<String, dynamic>?> _send(Future<http.Response> Function() call) async {
    final turn = _queue;
    _queue = turn.then((_) => Future<void>.delayed(_gap));
    await turn;
    final http.Response res;
    try {
      res = await call().timeout(const Duration(seconds: 20));
    } catch (_) {
      throw ScryfallException('Sem conexão com o Scryfall. Verifique a internet.');
    }
    if (res.statusCode == 404) return null;
    if (res.statusCode == 429) {
      throw ScryfallException('Muitas buscas seguidas. Aguarde um pouco.');
    }
    if (res.statusCode != 200) {
      throw ScryfallException('O Scryfall respondeu com erro ${res.statusCode}.');
    }
    return jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
  }

  List<MtgCard> _cards(Map<String, dynamic>? json) => [
        for (final c in (json?['data'] as List? ?? const []))
          MtgCard.fromScryfall(Map<String, dynamic>.from(c as Map)),
      ];

  /// Busca cartas ou fichas. Sem resultado em inglês, tenta os outros idiomas.
  Future<List<MtgCard>> search(String query, {bool tokens = false}) async {
    final text = tokens ? translateToken(query.trim()) : query.trim();
    final q = [if (tokens) 't:token', if (text.isNotEmpty) '($text)'].join(' ');
    if (q.isEmpty) return [];
    for (final multilingual in ['false', 'true']) {
      final uri = Uri.https('api.scryfall.com', '/cards/search',
          {'q': q, 'include_multilingual': multilingual});
      final cards = _cards(await _send(() => _client.get(uri, headers: _headers)));
      if (cards.isNotEmpty) return cards;
    }
    return [];
  }

  Future<List<MtgCard>> _collection(List<Map<String, String>> ids) async {
    final out = <MtgCard>[];
    for (var i = 0; i < ids.length; i += 75) {
      final body = jsonEncode({'identifiers': ids.skip(i).take(75).toList()});
      out.addAll(_cards(await _send(() => _client.post(
            Uri.https('api.scryfall.com', '/cards/collection'),
            headers: {..._headers, 'Content-Type': 'application/json'},
            body: body,
          ))));
    }
    return out;
  }

  Future<List<MtgCard>> byIds(Iterable<String> ids) =>
      _collection([for (final id in ids.toSet()) {'id': id}]);

  /// Em nomes de duas faces ("A // B"), a API espera só a primeira.
  Future<List<MtgCard>> byNames(Iterable<String> names) =>
      _collection([for (final n in names) {'name': frontName(n)}]);

  static String frontName(String name) => name.split('/').first.trim();
}

Scryfall scryfall = Scryfall();
