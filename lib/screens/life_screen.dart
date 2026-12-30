import 'package:flutter/material.dart';

import '../models.dart';
import '../store.dart';
import '../widgets.dart';

const _colors = [
  Color(0xFF8C2F27), Color(0xFF1F5C8B), Color(0xFF2E6B3F),
  Color(0xFF6A4390), Color(0xFF8A6414), Color(0xFF3F4A55),
];

class LifeScreen extends StatelessWidget {
  const LifeScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Vida'), actions: [
          IconButton(
              tooltip: 'Nova partida',
              icon: const Icon(Icons.restart_alt),
              onPressed: () => _newGame(context)),
        ]),
        body: ListenableBuilder(
          listenable: store,
          builder: (context, _) {
            final n = store.players.length;
            final perRow = n == 2 ? 1 : 2;
            final rows = (n / perRow).ceil();
            return Column(children: [
              for (var r = 0; r < rows; r++)
                Expanded(
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    for (var i = r * perRow; i < (r + 1) * perRow && i < n; i++)
                      Expanded(
                        // A primeira fileira fica virada para quem está do outro lado.
                        child: RotatedBox(quarterTurns: r == 0 ? 2 : 0, child: _PlayerPanel(i)),
                      ),
                  ]),
                ),
            ]);
          },
        ),
      );

  void _newGame(BuildContext context) {
    var count = store.players.length;
    var life = store.startingLife;
    showDialog<void>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setState) => AlertDialog(
          title: const Text('Nova partida'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Jogadores'),
            Wrap(spacing: 6, children: [
              for (var n = 2; n <= 6; n++)
                ChoiceChip(
                    label: Text('$n'), selected: n == count, onSelected: (_) => setState(() => count = n)),
            ]),
            const SizedBox(height: 12),
            const Text('Vida inicial'),
            Wrap(spacing: 6, children: [
              for (final n in [20, 25, 30, 40])
                ChoiceChip(
                    label: Text('$n'), selected: n == life, onSelected: (_) => setState(() => life = n)),
            ]),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancelar')),
            FilledButton(
                onPressed: () {
                  store.newGame(count: count, life: life);
                  Navigator.pop(c);
                },
                child: const Text('Começar')),
          ],
        ),
      ),
    );
  }
}

class _PlayerPanel extends StatelessWidget {
  const _PlayerPanel(this.index);
  final int index;

  @override
  Widget build(BuildContext context) {
    final p = store.players[index];
    Widget side(int delta, IconData icon) => Expanded(
          child: InkWell(
            onTap: () => store.update(() => p.life += delta),
            onLongPress: () => store.update(() => p.life += delta * 10),
            child: Align(
              alignment: delta < 0 ? Alignment.centerLeft : Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Icon(icon,
                    color: Colors.white70, semanticLabel: '${delta < 0 ? 'Menos' : 'Mais'} vida, ${p.name}'),
              ),
            ),
          ),
        );
    final cmd = p.commanderDamage.fold(0, (a, b) => a > b ? a : b);
    return Card(
      margin: const EdgeInsets.all(4),
      clipBehavior: Clip.antiAlias,
      color: p.defeated ? Colors.grey.shade900 : _colors[index % _colors.length],
      child: Stack(children: [
        Positioned.fill(child: Row(children: [side(-1, Icons.remove), side(1, Icons.add)])),
        Positioned.fill(
          child: IgnorePointer(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 44),
              child: FittedBox(
                child: Text('${p.life}',
                    style: const TextStyle(fontSize: 90, fontWeight: FontWeight.bold, color: Colors.white)),
              ),
            ),
          ),
        ),
        Align(
          alignment: Alignment.topCenter,
          child: TextButton(
            onPressed: () async {
              final name = await askText(context, 'Nome do jogador', initial: p.name);
              if (name != null) store.update(() => p.name = name);
            },
            child: Text(p.defeated ? '${p.name} (derrotado)' : p.name,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white)),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: TextButton(
            onPressed: () => _details(context, p),
            child: Text('Veneno ${p.poison} · Cmd $cmd',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white)),
          ),
        ),
      ]),
    );
  }

  void _details(BuildContext context, Player p) => showDialog<void>(
        context: context,
        builder: (c) => ListenableBuilder(
          listenable: store,
          builder: (c, _) {
            Widget row(String label, int value, void Function(int) change) => Row(children: [
                  Expanded(child: Text(label)),
                  Stepper2(label: label, value: value, onChange: change),
                ]);
            return AlertDialog(
              title: Text(p.name),
              content: SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  row('Veneno', p.poison, (d) => store.update(() => p.poison += d)),
                  const Divider(),
                  const Text('Dano de comandante recebido'),
                  for (var i = 0; i < store.players.length; i++)
                    if (i != index)
                      row(store.players[i].name, p.commanderDamage[i],
                          (d) => store.commanderDamage(p, i, d)),
                ]),
              ),
              actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Fechar'))],
            );
          },
        ),
      );
}
