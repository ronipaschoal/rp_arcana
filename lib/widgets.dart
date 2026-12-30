import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import 'models.dart';
import 'scryfall.dart';
import 'store.dart';

/// Imagem da carta, guardada no aparelho. Se falhar, tenta de novo sozinha.
class CardImage extends StatefulWidget {
  const CardImage(this.card, {super.key, this.width});
  final MtgCard card;
  final double? width;

  @override
  State<CardImage> createState() => _CardImageState();
}

class _CardImageState extends State<CardImage> {
  int attempt = 0;
  Timer? retry;

  @override
  void dispose() {
    retry?.cancel();
    super.dispose();
  }

  void _retryLater() {
    if (retry?.isActive ?? false) return;
    retry = Timer(const Duration(seconds: 5), () {
      if (mounted) setState(() => attempt++);
    });
  }

  @override
  Widget build(BuildContext context) {
    final card = widget.card;
    final fallback = Container(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(4),
      child: Text(card.name, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, maxLines: 3),
    );
    return SizedBox(
      width: widget.width,
      child: AspectRatio(
        aspectRatio: 488 / 680,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: card.image == null
              ? fallback
              : Semantics(
                  image: true,
                  label: card.name,
                  child: CachedNetworkImage(
                    key: ValueKey('${card.image}#$attempt'),
                    imageUrl: card.image!,
                    fit: BoxFit.cover,
                    placeholder: (_, _) => fallback,
                    errorWidget: (_, _, _) {
                      _retryLater();
                      return fallback;
                    },
                  ),
                ),
        ),
      ),
    );
  }
}

class Stepper2 extends StatelessWidget {
  const Stepper2({super.key, required this.label, required this.value, required this.onChange, this.canAdd = true});
  final bool canAdd;
  final String label;
  final int value;
  final void Function(int delta) onChange;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
              tooltip: 'Diminuir $label',
              visualDensity: VisualDensity.compact,
              onPressed: value > 0 ? () => onChange(-1) : null,
              icon: const Icon(Icons.remove)),
          SizedBox(
            width: 32,
            child: Text('$value',
                textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
          ),
          IconButton(
              tooltip: 'Aumentar $label',
              visualDensity: VisualDensity.compact,
              onPressed: canAdd ? () => onChange(1) : null,
              icon: const Icon(Icons.add)),
        ],
      );
}

class EmptyHint extends StatelessWidget {
  const EmptyHint(this.icon, this.text, {super.key});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 48, color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center),
          ]),
        ),
      );
}

void toast(BuildContext context, String text) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text), duration: const Duration(seconds: 2)));

Future<bool> confirm(BuildContext context, String question, String action) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(question),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(action)),
        ],
      ),
    ) ??
    false;

/// Pede um texto; retorna null se cancelado ou vazio.
Future<String?> askText(BuildContext context, String title,
    {String initial = '', String? hint, int lines = 1}) async {
  var value = initial;
  final result = await showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: 400,
        child: TextFormField(
          initialValue: initial,
          autofocus: true,
          maxLines: lines,
          decoration: InputDecoration(hintText: hint, border: const OutlineInputBorder()),
          onChanged: (v) => value = v,
          onFieldSubmitted: lines == 1 ? (v) => Navigator.pop(c, v) : null,
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(c, value), child: const Text('OK')),
      ],
    ),
  );
  final text = result?.trim() ?? '';
  return text.isEmpty ? null : text;
}

const _counterTypes = [
  plusCounter, minusCounter, 'Escudo', 'Atordoamento', 'Voar', 'Atropelar', 'Vigilância', 'Ímpeto',
  'Iniciativa', 'Golpe duplo', 'Toque mortífero', 'Vínculo com a vida', 'Alcance', 'Ameaçar',
  'Indestrutível', 'Resistência a magia', 'Lealdade', 'Carga',
];

/// Marcadores do grupo: tocar soma, X diminui.
List<Widget> counterChips(BuildContext context, TokenStack stack) => [
      for (final c in stack.counters.entries)
        InputChip(
          label: Text('${c.key}: ${c.value}'),
          tooltip: 'Tocar soma, X diminui',
          onPressed: () => store.update(() => stack.changeCounter(c.key, 1)),
          onDeleted: () => store.update(() => stack.changeCounter(c.key, -1)),
          deleteButtonTooltipMessage: 'Tirar um marcador',
        ),
    ];

class AddCounterButton extends StatelessWidget {
  const AddCounterButton(this.stack, {super.key});
  final TokenStack stack;

  @override
  Widget build(BuildContext context) => ActionChip(
      avatar: const Icon(Icons.add, size: 18),
      label: const Text('Marcador'),
      onPressed: () => _addCounter(context, stack));
}

Future<void> _addCounter(BuildContext context, TokenStack stack) async {
  const other = 'Outro (digitar o nome)';
  final pick = await showDialog<String>(
    context: context,
    builder: (c) => SimpleDialog(title: const Text('Marcador em cada ficha do grupo'), children: [
      for (final name in [other, ..._counterTypes])
        SimpleDialogOption(onPressed: () => Navigator.pop(c, name), child: Text(name)),
    ]),
  );
  if (pick == null || !context.mounted) return;
  final name = pick == other ? await askText(context, 'Nome do marcador') : pick;
  if (name != null) store.update(() => stack.changeCounter(name, 1));
}

/// Remove uma ficha morta ou sacrificada. Só pergunta qual se houver dos dois tipos.
class RemoveTokenButton extends StatelessWidget {
  const RemoveTokenButton(this.stack, {super.key});
  final TokenStack stack;

  Future<void> _remove(BuildContext context) async {
    bool? fromAttacking = stack.attacking > 0;
    if (stack.attacking > 0 && stack.untapped > 0) {
      fromAttacking = await showDialog<bool>(
        context: context,
        builder: (c) => SimpleDialog(title: const Text('Remover qual ficha?'), children: [
          SimpleDialogOption(
              onPressed: () => Navigator.pop(c, true),
              child: Text(stack.card.hasPower ? 'Uma atacando' : 'Uma virada')),
          SimpleDialogOption(
              onPressed: () => Navigator.pop(c, false), child: const Text('Uma de pé')),
        ]),
      );
    }
    if (fromAttacking == null) return;
    store.update(() => stack.removeOne(fromAttacking: fromAttacking!));
  }

  @override
  Widget build(BuildContext context) => ActionChip(
        avatar: const Icon(Icons.heart_broken, size: 18),
        label: const Text('Remover'),
        onPressed: stack.total == 0 ? null : () => _remove(context),
      );
}

/// Detalhes da carta, com ações para mesa, coleção e decks.
void showCard(BuildContext context, MtgCard card) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => _CardSheet(card),
    );

class _CardSheet extends StatefulWidget {
  const _CardSheet(this.card);
  final MtgCard card;
  @override
  State<_CardSheet> createState() => _CardSheetState();
}

class _CardSheetState extends State<_CardSheet> {
  Future<List<MtgCard>>? tokens;
  String? message;

  void did(String text, VoidCallback action) {
    action();
    setState(() => message = text);
  }

  @override
  Widget build(BuildContext context) {
    final card = widget.card;
    final theme = Theme.of(context).textTheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Center(child: CardImage(card, width: 240)),
        const SizedBox(height: 12),
        Text('${card.name}  ${card.manaCost}', style: theme.titleLarge),
        Text(card.typeLine, style: theme.titleSmall),
        if (card.text.isNotEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(card.text)),
        if (card.hasPower) Text('${card.power}/${card.toughness}', style: theme.titleMedium),
        if (card.setName.isNotEmpty) Text(card.setName, style: theme.bodySmall),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          FilledButton.icon(
              onPressed: () => did('Adicionada à mesa', () => store.addToken(card, 1)),
              icon: const Icon(Icons.table_restaurant),
              label: const Text('Pôr na mesa')),
          FilledButton.tonalIcon(
              onPressed: () => did('Adicionada à coleção',
                  () => store.update(() => changeQty(store.collection, card, 1))),
              icon: const Icon(Icons.collections_bookmark),
              label: const Text('Coleção')),
          for (final d in store.decks)
            ActionChip(
                avatar: const Icon(Icons.add, size: 18),
                label: Text(d.name),
                onPressed: () => did('Adicionada a ${d.name}',
                    () => store.update(() => changeQty(d.cards, card, 1)))),
        ]),
        if (message != null)
          Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(message!,
                  style: TextStyle(color: Theme.of(context).colorScheme.primary))),
        if (card.tokenIds.isNotEmpty) ...[
          const Divider(height: 32),
          if (tokens == null)
            OutlinedButton(
                onPressed: () => setState(() => tokens = scryfall.byIds(card.tokenIds)),
                child: const Text('Ver fichas que esta carta cria'))
          else
            FutureBuilder(
              future: tokens,
              builder: (context, snap) {
                if (snap.hasError) return Text('${snap.error}');
                if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                return Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final t in snap.data!)
                    InkWell(
                        onTap: () => did('${t.name} adicionada à mesa', () => store.addToken(t, 1)),
                        child: CardImage(t, width: 110)),
                ]);
              },
            ),
        ],
      ]),
    );
  }
}
