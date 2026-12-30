import 'package:flutter/material.dart';

import '../models.dart';
import '../scryfall.dart';
import '../store.dart';
import '../widgets.dart';
import 'search_screen.dart';

/// Abre a busca adicionando cada carta tocada a [target].
void _addCards(BuildContext context, List<CardEntry> target) => Navigator.push(
    context,
    MaterialPageRoute<void>(
        builder: (_) => SearchScreen(
            title: 'Adicionar cartas',
            onPick: (context, card) {
              store.update(() => changeQty(target, card, 1));
              toast(context, '${card.name} adicionada');
            })));

class _EntryTile extends StatelessWidget {
  const _EntryTile(this.entry, this.entries, {this.deck = false});
  final CardEntry entry;
  final List<CardEntry> entries;
  final bool deck;

  @override
  Widget build(BuildContext context) => ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12),
        leading: CardImage(entry.card, width: 36),
        title: Text(entry.card.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(entry.commander ? 'Comandante' : entry.card.typeLine,
            maxLines: 1, overflow: TextOverflow.ellipsis),
        onTap: () => showCard(context, entry.card),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          if (deck)
            IconButton(
                tooltip: 'Marcar como comandante',
                visualDensity: VisualDensity.compact,
                icon: Icon(entry.commander ? Icons.star : Icons.star_border),
                onPressed: () => store.update(() => entry.commander = !entry.commander)),
          Stepper2(
              label: entry.card.name,
              value: entry.qty,
              onChange: (d) => store.update(() => changeQty(entries, entry.card, d))),
        ]),
      );
}

class CollectionScreen extends StatefulWidget {
  const CollectionScreen({super.key});
  @override
  State<CollectionScreen> createState() => _CollectionScreenState();
}

class _CollectionScreenState extends State<CollectionScreen> {
  String filter = '';

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final all = store.collection;
          final shown = all.where((e) => e.card.name.toLowerCase().contains(filter)).toList()
            ..sort((a, b) => a.card.name.compareTo(b.card.name));
          return Scaffold(
            appBar: AppBar(title: Text('Coleção (${all.fold(0, (s, e) => s + e.qty)})')),
            floatingActionButton: FloatingActionButton(
                tooltip: 'Adicionar cartas',
                onPressed: () => _addCards(context, all),
                child: const Icon(Icons.add)),
            body: all.isEmpty
                ? const EmptyHint(Icons.collections_bookmark, 'Sua coleção está vazia.')
                : Column(children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: TextField(
                          decoration: const InputDecoration(
                              hintText: 'Filtrar', prefixIcon: Icon(Icons.filter_list), isDense: true),
                          onChanged: (v) => setState(() => filter = v.trim().toLowerCase())),
                    ),
                    Expanded(
                      child: ListView.builder(
                          padding: const EdgeInsets.only(bottom: 88),
                          itemCount: shown.length,
                          itemBuilder: (_, i) => _EntryTile(shown[i], all)),
                    ),
                  ]),
          );
        },
      );
}

class DecksScreen extends StatelessWidget {
  const DecksScreen({super.key});

  void _open(BuildContext context, Deck deck) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => DeckScreen(deck)));

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) => Scaffold(
          appBar: AppBar(title: const Text('Decks')),
          floatingActionButton: FloatingActionButton(
              tooltip: 'Novo deck',
              onPressed: () async {
                final name = await askText(context, 'Nome do deck');
                if (name == null) return;
                final deck = Deck(name: name);
                store.update(() => store.decks.add(deck));
                if (context.mounted) _open(context, deck);
              },
              child: const Icon(Icons.add)),
          body: store.decks.isEmpty
              ? const EmptyHint(Icons.style, 'Nenhum deck ainda.')
              : ListView(children: [
                  for (final d in store.decks)
                    ListTile(
                      leading: const Icon(Icons.style),
                      title: Text(d.name),
                      subtitle: Text('${d.size} cartas · ${d.lands} terrenos'),
                      onTap: () => _open(context, d),
                      trailing: IconButton(
                          tooltip: 'Excluir deck',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () async {
                            if (await confirm(context, 'Excluir o deck ${d.name}?', 'Excluir')) {
                              store.update(() => store.decks.remove(d));
                            }
                          }),
                    ),
                ]),
        ),
      );
}

class DeckScreen extends StatefulWidget {
  const DeckScreen(this.deck, {super.key});
  final Deck deck;
  @override
  State<DeckScreen> createState() => _DeckScreenState();
}

class _DeckScreenState extends State<DeckScreen> {
  bool importing = false;
  Deck get deck => widget.deck;

  Future<void> _import() async {
    final text = await askText(context, 'Importar lista', hint: '4 Lightning Bolt\n20 Mountain', lines: 10);
    if (text == null || !mounted) return;
    setState(() => importing = true);
    try {
      final wanted = parseDeckList(text);
      final found = await scryfall.byNames(wanted.keys);
      final byName = {
        for (final c in found) Scryfall.frontName(c.name).toLowerCase(): c,
      };
      final missing = <String>[];
      store.update(() => wanted.forEach((name, qty) {
            final card = byName[Scryfall.frontName(name).toLowerCase()];
            if (card == null) {
              missing.add(name);
            } else {
              changeQty(deck.cards, card, qty);
            }
          }));
      if (!mounted) return;
      if (missing.isEmpty) {
        toast(context, 'Lista importada');
      } else {
        showDialog<void>(
            context: context,
            builder: (c) => AlertDialog(
                title: const Text('Cartas não encontradas'),
                content: SingleChildScrollView(child: Text(missing.join('\n'))),
                actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))]));
      }
    } on ScryfallException catch (e) {
      if (mounted) toast(context, e.message);
    } finally {
      if (mounted) setState(() => importing = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final cards = [...deck.cards]..sort((a, b) {
              if (a.commander != b.commander) return a.commander ? -1 : 1;
              if (a.card.isLand != b.card.isLand) return a.card.isLand ? 1 : -1;
              final c = a.card.cmc.compareTo(b.card.cmc);
              return c != 0 ? c : a.card.name.compareTo(b.card.name);
            });
          return Scaffold(
            appBar: AppBar(title: Text(deck.name), actions: [
              IconButton(
                  tooltip: 'Importar lista',
                  icon: const Icon(Icons.playlist_add),
                  onPressed: importing ? null : _import),
              IconButton(
                  tooltip: 'Testar mão inicial',
                  icon: const Icon(Icons.back_hand_outlined),
                  onPressed: deck.size == 0
                      ? null
                      : () => Navigator.push(
                          context, MaterialPageRoute<void>(builder: (_) => HandScreen(deck)))),
            ]),
            floatingActionButton: FloatingActionButton(
                tooltip: 'Adicionar cartas',
                onPressed: () => _addCards(context, deck.cards),
                child: const Icon(Icons.add)),
            body: Column(children: [
              if (importing) const LinearProgressIndicator(),
              Expanded(
                child: cards.isEmpty
                    ? const EmptyHint(Icons.style, 'Deck vazio. Adicione cartas ou importe uma lista.')
                    : ListView.builder(
                        padding: const EdgeInsets.only(bottom: 88),
                        itemCount: cards.length + 1,
                        itemBuilder: (_, i) =>
                            i == 0 ? _Curve(deck) : _EntryTile(cards[i - 1], deck.cards, deck: true)),
              ),
            ]),
          );
        },
      );
}

class _Curve extends StatelessWidget {
  const _Curve(this.deck);
  final Deck deck;

  @override
  Widget build(BuildContext context) {
    final curve = deck.curve;
    final top = curve.reduce((a, b) => a > b ? a : b);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${deck.size} cartas · ${deck.lands} terrenos · '
            'custo médio ${deck.averageCmc.toStringAsFixed(2).replaceAll('.', ',')}'),
        const SizedBox(height: 12),
        Text('Curva de mana', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (var i = 0; i < curve.length; i++)
            Expanded(
              child: Column(children: [
                Text('${curve[i]}', style: Theme.of(context).textTheme.bodySmall),
                Container(
                  height: top == 0 ? 2 : 2 + 80 * curve[i] / top,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primary,
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(4))),
                ),
                Text(i == 7 ? '7+' : '$i'),
              ]),
            ),
        ]),
      ]),
    );
  }
}

class HandScreen extends StatefulWidget {
  const HandScreen(this.deck, {super.key});
  final Deck deck;
  @override
  State<HandScreen> createState() => _HandScreenState();
}

class _HandScreenState extends State<HandScreen> {
  late List<MtgCard> library;
  final hand = <MtgCard>[];
  int mulligans = 0;

  @override
  void initState() {
    super.initState();
    _deal();
  }

  void _deal() {
    library = widget.deck.shuffled();
    hand.clear();
    _draw(7);
  }

  void _draw(int n) {
    for (var i = 0; i < n && library.isNotEmpty; i++) {
      hand.add(library.removeLast());
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Mão inicial')),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(children: [
              Text('${hand.length} na mão · ${hand.where((c) => c.isLand).length} terrenos · '
                  '${library.length} no grimório'),
              // Mulligan de Londres: compra 7 e põe no fundo uma carta por mulligan.
              if (mulligans > 0)
                Text('Mulligans: $mulligans · segure uma carta para pôr no fundo ($mulligans ao todo)',
                    textAlign: TextAlign.center),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                FilledButton(
                    onPressed: library.isEmpty ? null : () => setState(() => _draw(1)),
                    child: const Text('Comprar')),
                OutlinedButton(
                    onPressed: () => setState(() {
                          mulligans++;
                          _deal();
                        }),
                    child: const Text('Mulligan')),
                OutlinedButton(
                    onPressed: () => setState(() {
                          mulligans = 0;
                          _deal();
                        }),
                    child: const Text('Nova mão')),
              ]),
            ]),
          ),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.all(12),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 150, childAspectRatio: 488 / 680, mainAxisSpacing: 8, crossAxisSpacing: 8),
              itemCount: hand.length,
              itemBuilder: (_, i) => InkWell(
                onTap: () => showCard(context, hand[i]),
                onLongPress: () => setState(() => library.insert(0, hand.removeAt(i))),
                child: CardImage(hand[i]),
              ),
            ),
          ),
        ]),
      );
}
