import 'dart:math';

int _seq = 0;
String newId() => '${DateTime.now().microsecondsSinceEpoch}-${_seq++}';

List<Map<String, dynamic>> _maps(Object? value) =>
    [for (final e in (value as List? ?? const [])) Map<String, dynamic>.from(e as Map)];

/// Subconjunto dos dados de uma carta do Scryfall usado pelo app.
class MtgCard {
  MtgCard({
    required this.id,
    required this.name,
    this.typeLine = '',
    this.text = '',
    this.manaCost = '',
    this.cmc = 0,
    this.power,
    this.toughness,
    this.image,
    this.setName = '',
    this.keywords = const [],
    this.tokenIds = const [],
  });

  final String id, name, typeLine, text, manaCost, setName;
  final double cmc;
  final String? power, toughness, image;
  final List<String> keywords;

  /// Ids das fichas que esta carta cria.
  final List<String> tokenIds;

  /// Em cartas de duas faces, vale a face da frente.
  bool get isLand => typeLine.split('//').first.contains('Land');
  bool get hasPower => power != null && toughness != null;

  factory MtgCard.fromScryfall(Map<String, dynamic> j) {
    final faces = _maps(j['card_faces']);
    final front = faces.isEmpty ? j : faces.first;
    final images = (j['image_uris'] ?? front['image_uris']) as Map?;
    String joinFaces(String key) => faces
        .map((f) => f[key] as String? ?? '')
        .where((s) => s.isNotEmpty)
        .join('\n//\n');
    return MtgCard(
      id: j['id'] as String,
      name: j['name'] as String,
      typeLine: (j['type_line'] ?? front['type_line'] ?? '') as String,
      text: (j['oracle_text'] ?? joinFaces('oracle_text')) as String,
      manaCost: (j['mana_cost'] ?? front['mana_cost'] ?? '') as String,
      cmc: ((j['cmc'] ?? front['cmc'] ?? 0) as num).toDouble(),
      power: (j['power'] ?? front['power']) as String?,
      toughness: (j['toughness'] ?? front['toughness']) as String?,
      image: images?['normal'] as String?,
      setName: (j['set_name'] ?? '') as String,
      keywords: List<String>.from(j['keywords'] as List? ?? const []),
      tokenIds: [
        for (final p in _maps(j['all_parts']))
          if (p['component'] == 'token' && p['id'] != j['id']) p['id'] as String,
      ],
    );
  }

  factory MtgCard.fromJson(Map<String, dynamic> j) => MtgCard(
        id: j['id'] as String,
        name: j['name'] as String,
        typeLine: j['type'] as String? ?? '',
        text: j['text'] as String? ?? '',
        manaCost: j['mana'] as String? ?? '',
        cmc: (j['cmc'] as num? ?? 0).toDouble(),
        power: j['p'] as String?,
        toughness: j['t'] as String?,
        image: j['img'] as String?,
        setName: j['set'] as String? ?? '',
        keywords: List<String>.from(j['kw'] as List? ?? const []),
        tokenIds: List<String>.from(j['tokens'] as List? ?? const []),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': typeLine,
        'text': text,
        'mana': manaCost,
        'cmc': cmc,
        'p': power,
        't': toughness,
        'img': image,
        'set': setName,
        'kw': keywords,
        'tokens': tokenIds,
      };
}

const plusCounter = '+1/+1';
const minusCounter = '-1/-1';

/// Grupo de fichas iguais na mesa. Os marcadores valem para cada ficha do grupo.
class TokenStack {
  TokenStack({
    String? id,
    required this.card,
    this.untapped = 0,
    this.attacking = 0,
    Map<String, int>? counters,
  })  : id = id ?? newId(),
        counters = counters ?? {};

  final String id;
  final MtgCard card;

  /// Quem ataca fica virado; em fichas que não são criaturas, [attacking] são as viradas.
  int untapped, attacking;
  final Map<String, int> counters;

  int get total => untapped + attacking;
  int get bonus => (counters[plusCounter] ?? 0) - (counters[minusCounter] ?? 0);

  String _stat(String? base) {
    final n = int.tryParse(base ?? '');
    if (n != null) return '${n + bonus}';
    if (bonus == 0) return base ?? '';
    return '$base${bonus > 0 ? '+' : ''}$bonus';
  }

  String get powerText => _stat(card.power);
  String get toughnessText => _stat(card.toughness);

  /// Poder variável (*) conta como 0 mais os marcadores.
  int get attackPower =>
      attacking * max(0, (int.tryParse(card.power ?? '') ?? 0) + bonus);

  void attack(int n) {
    final moved = min(n, untapped);
    untapped -= moved;
    attacking += moved;
  }

  /// Troca fichas entre de pé e atacando; o total não muda.
  void changeAttacking(int delta) {
    final moved = delta.clamp(-attacking, untapped);
    untapped -= moved;
    attacking += moved;
  }

  /// Tira da mesa uma ficha que morreu ou foi sacrificada.
  void removeOne({required bool fromAttacking}) {
    if (fromAttacking) {
      attacking = max(0, attacking - 1);
    } else {
      untapped = max(0, untapped - 1);
    }
  }

  void untapAll() {
    untapped = total;
    attacking = 0;
  }

  void changeCounter(String name, int delta) {
    final n = (counters[name] ?? 0) + delta;
    if (n <= 0) {
      counters.remove(name);
    } else {
      counters[name] = n;
    }
  }

  /// Separa [n] fichas de pé em um novo grupo, com cópia dos marcadores.
  TokenStack split(int n) {
    final moved = min(n, untapped);
    untapped -= moved;
    return TokenStack(card: card, untapped: moved, counters: {...counters});
  }

  factory TokenStack.fromJson(Map<String, dynamic> j) => TokenStack(
        id: j['id'] as String,
        card: MtgCard.fromJson(Map<String, dynamic>.from(j['card'] as Map)),
        untapped: j['u'] as int,
        // 't' vem de versões que guardavam as viradas à parte.
        attacking: (j['a'] as int) + (j['t'] as int? ?? 0),
        counters: Map<String, int>.from(j['c'] as Map),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'card': card.toJson(),
        'u': untapped,
        'a': attacking,
        'c': counters,
      };
}

class CardEntry {
  CardEntry(this.card, this.qty, {this.commander = false});

  final MtgCard card;
  int qty;
  bool commander;

  factory CardEntry.fromJson(Map<String, dynamic> j) => CardEntry(
        MtgCard.fromJson(Map<String, dynamic>.from(j['card'] as Map)),
        j['qty'] as int,
        commander: j['cmd'] as bool? ?? false,
      );

  Map<String, dynamic> toJson() => {'card': card.toJson(), 'qty': qty, 'cmd': commander};
}

/// Ajusta a quantidade pelo nome da carta; remove a entrada ao chegar a zero.
void changeQty(List<CardEntry> entries, MtgCard card, int delta) {
  final i = entries.indexWhere((e) => e.card.name == card.name);
  if (i < 0) {
    if (delta > 0) entries.add(CardEntry(card, delta));
    return;
  }
  entries[i].qty += delta;
  if (entries[i].qty <= 0) entries.removeAt(i);
}

class Deck {
  Deck({String? id, required this.name, List<CardEntry>? cards})
      : id = id ?? newId(),
        cards = cards ?? [];

  final String id;
  String name;
  final List<CardEntry> cards;

  int get size => cards.fold(0, (s, e) => s + e.qty);
  int get lands => cards.fold(0, (s, e) => s + (e.card.isLand ? e.qty : 0));

  /// Cartas não terreno por valor de mana; a última posição é "7 ou mais".
  List<int> get curve {
    final out = List.filled(8, 0);
    for (final e in cards) {
      if (!e.card.isLand) out[min(7, e.card.cmc.floor())] += e.qty;
    }
    return out;
  }

  double get averageCmc {
    var n = 0;
    var sum = 0.0;
    for (final e in cards) {
      if (e.card.isLand) continue;
      n += e.qty;
      sum += e.card.cmc * e.qty;
    }
    return n == 0 ? 0 : sum / n;
  }

  /// Grimório embaralhado. O comandante fica na zona de comando.
  List<MtgCard> shuffled([Random? random]) => [
        for (final e in cards)
          if (!e.commander)
            for (var i = 0; i < e.qty; i++) e.card,
      ]..shuffle(random);

  factory Deck.fromJson(Map<String, dynamic> j) => Deck(
        id: j['id'] as String,
        name: j['name'] as String,
        cards: _maps(j['cards']).map(CardEntry.fromJson).toList(),
      );

  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name, 'cards': [for (final e in cards) e.toJson()]};
}

const poisonCounter = 'poison';
const castsCounter = 'casts';
const secondCastsCounter = 'casts2';

class Player {
  Player({
    required this.name,
    required this.life,
    this.partners = false,
    Map<String, int>? counters,
    List<int>? commanderDamage,
    List<int>? partnerDamage,
  })  : counters = counters ?? {},
        commanderDamage = commanderDamage ?? List.filled(6, 0),
        partnerDamage = partnerDamage ?? List.filled(6, 0);

  String name;
  int life;

  /// Joga com dois comandantes.
  bool partners;

  /// Só guarda os marcadores acima de zero.
  final Map<String, int> counters;

  /// Dano de comandante recebido, pelo índice do oponente.
  final List<int> commanderDamage;

  /// O mesmo, para o segundo comandante do oponente. Cada um conta 21 separado.
  final List<int> partnerDamage;

  int counter(String key) => counters[key] ?? 0;

  void changeCounter(String key, int delta) {
    final n = counter(key) + delta;
    if (n <= 0) {
      counters.remove(key);
    } else {
      counters[key] = n;
    }
  }

  bool get defeated =>
      life <= 0 ||
      counter(poisonCounter) >= 10 ||
      [...commanderDamage, ...partnerDamage].any((d) => d >= 21);

  factory Player.fromJson(Map<String, dynamic> j) => Player(
        name: j['name'] as String,
        life: j['life'] as int,
        counters: {
          // Versões anteriores guardavam só o veneno, à parte.
          if ((j['poison'] as int? ?? 0) > 0) poisonCounter: j['poison'] as int,
          ...Map<String, int>.from(j['counters'] as Map? ?? const {}),
        },
        commanderDamage: List<int>.from(j['cmd'] as List),
        partnerDamage: j['cmd2'] == null ? null : List<int>.from(j['cmd2'] as List),
        partners: j['partners'] as bool? ?? false,
      );

  Map<String, dynamic> toJson() =>
      {
        'name': name,
        'life': life,
        'counters': counters,
        'cmd': commanderDamage,
        'cmd2': partnerDamage,
        'partners': partners,
      };
}

/// Ordem dos jogadores em sentido horário, com os painéis em fileiras de dois.
List<int> clockwise(int players) => [
      0,
      for (var i = 1; i < players; i += 2) i,
      for (var i = players - 1; i > 0; i--)
        if (i.isEven) i,
    ];

/// Rola [count] dados de [sides] lados.
List<int> rollDice(int count, int sides, [Random? random]) {
  final r = random ?? Random();
  return [for (var i = 0; i < count; i++) r.nextInt(sides) + 1];
}

/// Lê uma lista de deck ("4 Lightning Bolt", "1x Sol Ring (CMR) 472").
Map<String, int> parseDeckList(String text) {
  final out = <String, int>{};
  final line = RegExp(r'^(?:(\d+)\s*x?\s+)?(.+)$', caseSensitive: false);
  const headers = {'deck', 'sideboard', 'commander', 'companion', 'maybeboard', 'about'};
  for (var raw in text.split('\n')) {
    raw = raw.trim();
    if (raw.isEmpty || raw.startsWith('//') || raw.startsWith('#')) continue;
    if (headers.contains(raw.toLowerCase().replaceAll(':', ''))) continue;
    final m = line.firstMatch(raw)!;
    final name = m[2]!.replaceFirst(RegExp(r'\s+[(\[][A-Za-z0-9]+[)\]].*$'), '').trim();
    out[name] = (out[name] ?? 0) + int.parse(m[1] ?? '1');
  }
  return out;
}
