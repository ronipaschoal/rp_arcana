import 'package:flutter/material.dart';

import '../models.dart';
import '../store.dart';
import '../widgets.dart';
import 'search_screen.dart';
import 'token_full_screen.dart';

class BoardScreen extends StatelessWidget {
  const BoardScreen({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      final board = store.board;
      final attackers = board.fold(0, (s, t) => s + (t.card.hasPower ? t.attacking : 0));
      final damage = board.fold(0, (s, t) => s + t.attackPower);
      return Scaffold(
        appBar: AppBar(
          title: const Text('Mesa'),
          actions: [
            TextButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => SearchScreen(
                    tokens: true,
                    title: 'Adicionar ficha',
                    onPick: (context, card) {
                      store.addToken(card, 1);
                      toast(context, '${card.name} adicionada à mesa');
                    },
                  ),
                ),
              ),
              icon: const Icon(Icons.add),
              label: const Text('Ficha'),
            ),
            IconButton(
              tooltip: 'Limpar mesa',
              icon: const Icon(Icons.delete_sweep),
              onPressed: board.isEmpty
                  ? null
                  : () async {
                      if (await confirm(context, 'Remover tudo da mesa?', 'Remover')) {
                        store.update(board.clear);
                      }
                    },
            ),
          ],
        ),
        body: board.isEmpty
            ? const EmptyHint(Icons.table_restaurant, 'Mesa vazia. Toque em "Ficha" para buscar uma.')
            : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Atacando: $attackers · Poder total: $damage',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton(onPressed: store.untapBoard, child: const Text('Desvirar tudo')),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.all(8),
                      children: [for (final t in board) _StackTile(t, key: ValueKey(t.id))],
                    ),
                  ),
                ],
              ),
      );
    },
  );
}

class _StackTile extends StatelessWidget {
  const _StackTile(this.stack, {super.key});
  final TokenStack stack;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget state(String label, int value, void Function(int) change, {bool canAdd = true}) => Row(
      children: [
        Expanded(child: Text(label)),
        Stepper2(label: label, value: value, canAdd: canAdd, onChange: (d) => store.update(() => change(d))),
      ],
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(onTap: () => showCard(context, stack.card), child: CardImage(stack.card, width: 92)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${stack.total}x ${stack.card.name}',
                              style: theme.textTheme.titleMedium,
                            ),
                          ),
                          if (stack.card.hasPower)
                            Text(
                              '${stack.powerText}/${stack.toughnessText}',
                              style: theme.textTheme.titleLarge,
                            ),
                        ],
                      ),
                      state('De pé', stack.untapped, (d) => stack.untapped += d),
                      state(
                        stack.card.hasPower ? 'Atacando' : 'Viradas',
                        stack.attacking,
                        stack.changeAttacking,
                        canAdd: stack.untapped > 0,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [...counterChips(context, stack), AddCounterButton(stack)],
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (stack.card.hasPower)
                  FilledButton.tonal(
                    onPressed: stack.untapped == 0
                        ? null
                        : () => store.update(() => stack.attack(stack.untapped)),
                    child: const Text('Atacar com todas'),
                  ),
                IconButton(
                  tooltip: 'Tela cheia',
                  icon: const Icon(Icons.fullscreen),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(builder: (_) => TokenFullScreen(stack)),
                  ),
                ),
                IconButton(
                  tooltip: 'Remover grupo',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    if (await confirm(context, 'Remover ${stack.card.name} da mesa?', 'Remover')) {
                      store.update(() => store.board.remove(stack));
                    }
                  },
                ),
                RemoveTokenButton(stack),
                TextButton(
                  onPressed: stack.untapped == 0 || stack.total < 2
                      ? null
                      : () => store.update(
                          () => store.board.insert(store.board.indexOf(stack) + 1, stack.split(1)),
                        ),
                  child: const Text('Separar 1'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
