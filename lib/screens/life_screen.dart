import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models.dart';
import '../store.dart';
import '../widgets.dart';
import 'dice_dialog.dart';

const _colors = [
  Color(0xFF8C2F27),
  Color(0xFF1F5C8B),
  Color(0xFF2E6B3F),
  Color(0xFF6A4390),
  Color(0xFF8A6414),
  Color(0xFF3F4A55),
];

class LifeScreen extends StatefulWidget {
  const LifeScreen({super.key});
  @override
  State<LifeScreen> createState() => _LifeScreenState();
}

class _LifeScreenState extends State<LifeScreen> with SingleTickerProviderStateMixin {
  late final _spin = AnimationController(vsync: this, duration: const Duration(milliseconds: 3500));

  /// Quem começa; null fora do sorteio.
  int? starter;

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  void _drawStarter() {
    setState(() => starter = Random().nextInt(store.players.length));
    // Respeita a opção do sistema de reduzir animações.
    if (MediaQuery.disableAnimationsOf(context)) {
      _spin.value = 1;
    } else {
      _spin.forward(from: 0);
    }
  }

  void _clearStarter() {
    _spin.stop();
    setState(() => starter = null);
  }

  /// Vira cada painel para fora do aparelho: coluna da esquerda para a esquerda, a da direita para a
  /// direita. Sozinho na fileira, o painel fica de frente para a borda de cima ou de baixo.
  static int _turns(int i, int players) {
    if (players == 2) return i == 0 ? 2 : 0;
    if (players.isOdd && i == players - 1) return 0;
    return i.isEven ? 1 : 3;
  }

  /// Jogador em destaque neste instante: dá voltas na mesa e para em [starter].
  int? get _highlighted {
    final winner = starter;
    if (winner == null) return null;
    final order = clockwise(store.players.length);
    final laps = (14 / order.length).ceil();
    final steps = laps * order.length + order.indexOf(winner);
    return order[(Curves.easeOutQuad.transform(_spin.value) * steps).floor() % order.length];
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Vida'),
      actions: [
        IconButton(
          tooltip: 'Rolar dados',
          icon: const Icon(Icons.casino),
          onPressed: () => showDialog<void>(context: context, builder: (_) => const DiceDialog()),
        ),
        IconButton(
          tooltip: 'Sortear quem começa',
          icon: const Icon(Icons.emoji_events),
          onPressed: _drawStarter,
        ),
        IconButton(
          tooltip: 'Nova partida',
          icon: const Icon(Icons.restart_alt),
          onPressed: () {
            _clearStarter();
            showDialog<void>(context: context, builder: (_) => const _NewGameDialog());
          },
        ),
      ],
    ),
    body: ListenableBuilder(
      listenable: Listenable.merge([store, _spin]),
      builder: (context, _) {
        final n = store.players.length;
        final highlighted = _highlighted;
        final done = starter != null && _spin.isCompleted;
        final perRow = n == 2 ? 1 : 2;
        final rows = (n / perRow).ceil();
        final panels = Column(
          children: [
            for (var r = 0; r < rows; r++)
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = r * perRow; i < (r + 1) * perRow && i < n; i++)
                      Expanded(
                        child: RotatedBox(
                          quarterTurns: _turns(i, n),
                          child: _PlayerPanel(
                            i,
                            dimmed: highlighted != null && highlighted != i,
                            starts: done && highlighted == i,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        );
        // Durante o sorteio os painéis não mudam a vida; no fim, um toque volta ao jogo.
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: done ? _clearStarter : null,
          child: AbsorbPointer(absorbing: starter != null, child: panels),
        );
      },
    ),
  );
}

class _NewGameDialog extends StatefulWidget {
  const _NewGameDialog();
  @override
  State<_NewGameDialog> createState() => _NewGameDialogState();
}

class _NewGameDialogState extends State<_NewGameDialog> {
  static const _presets = [20, 25, 30, 40, 60];

  int count = store.players.length;

  /// null enquanto o valor digitado não for válido.
  int? life = store.startingLife;
  late final _custom = TextEditingController(text: _presets.contains(life) ? '' : '$life');

  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  void _start() {
    if (life == null) return;
    store.newGame(count: count, life: life);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Nova partida'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Jogadores'),
          Wrap(
            spacing: 6,
            children: [
              for (var n = 2; n <= 6; n++)
                ChoiceChip(
                  label: Text('$n'),
                  selected: n == count,
                  onSelected: (_) => setState(() => count = n),
                ),
            ],
          ),
          const SizedBox(height: 12),
          const Text('Vida inicial'),
          Wrap(
            spacing: 6,
            children: [
              for (final n in _presets)
                ChoiceChip(
                  label: Text('$n'),
                  selected: n == life,
                  onSelected: (_) => setState(() {
                    life = n;
                    _custom.clear();
                  }),
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _custom,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
            decoration: const InputDecoration(
              labelText: 'Outro valor',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            onChanged: (v) => setState(() {
              final n = int.tryParse(v) ?? 0;
              life = n > 0 ? n : null;
            }),
            onSubmitted: (_) => _start(),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
      FilledButton(onPressed: life == null ? null : _start, child: const Text('Começar')),
    ],
  );
}

class _PlayerPanel extends StatelessWidget {
  const _PlayerPanel(this.index, {this.dimmed = false, this.starts = false});
  final int index;
  final bool dimmed, starts;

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
            child: Icon(
              icon,
              color: Colors.white70,
              semanticLabel: '${delta < 0 ? 'Menos' : 'Mais'} vida, ${p.name}',
            ),
          ),
        ),
      ),
    );
    final cmd = p.commanderDamage.fold(0, (a, b) => a > b ? a : b);
    return Opacity(
      opacity: dimmed ? 0.3 : 1,
      child: Card(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          // O Card anima a borda; se ela seguisse o destaque, ficaria atrasada.
          side: starts ? const BorderSide(color: Colors.white, width: 4) : BorderSide.none,
        ),
        margin: const EdgeInsets.all(4),
        clipBehavior: Clip.antiAlias,
        color: p.defeated ? Colors.grey.shade900 : _colors[index % _colors.length],
        child: Stack(
          children: [
            Positioned.fill(child: Row(children: [side(-1, Icons.remove), side(1, Icons.add)])),
            Positioned.fill(
              child: IgnorePointer(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 44),
                  child: FittedBox(
                    child: Text(
                      '${p.life}',
                      style: const TextStyle(fontSize: 90, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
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
                child: _PanelText(
                  starts ? '${p.name} começa!' : (p.defeated ? '${p.name} (derrotado)' : p.name),
                ),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: TextButton(
                onPressed: () => _details(context, p),
                child: _PanelText('Veneno ${p.poison} · Cmd $cmd'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _details(BuildContext context, Player p) => showDialog<void>(
    context: context,
    builder: (c) => ListenableBuilder(
      listenable: store,
      builder: (c, _) {
        Widget row(String label, int value, void Function(int) change) => Row(
          children: [
            Expanded(child: Text(label)),
            Stepper2(label: label, value: value, onChange: change),
          ],
        );
        return AlertDialog(
          title: Text(p.name),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                row('Veneno', p.poison, (d) => store.update(() => p.poison += d)),
                const Divider(),
                const Text('Dano de comandante recebido'),
                for (var i = 0; i < store.players.length; i++)
                  if (i != index)
                    row(store.players[i].name, p.commanderDamage[i], (d) => store.commanderDamage(p, i, d)),
              ],
            ),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Fechar'))],
        );
      },
    ),
  );
}

/// Texto de uma linha que encolhe para caber no painel.
class _PanelText extends StatelessWidget {
  const _PanelText(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(text, maxLines: 1, style: const TextStyle(color: Colors.white)),
  );
}
