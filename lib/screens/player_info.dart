import 'package:flutter/material.dart';

import '../models.dart';
import '../store.dart';
import '../widgets.dart';

const playerColors = [
  Color(0xFF8C2F27),
  Color(0xFF1F5C8B),
  Color(0xFF2E6B3F),
  Color(0xFF6A4390),
  Color(0xFF8A6414),
  Color(0xFF3F4A55),
];

const _counters = [
  (poisonCounter, 'Veneno', Icons.science),
  (castsCounter, 'Conjurações', Icons.castle),
  (secondCastsCounter, 'Conjurações do 2º', Icons.castle_outlined),
  ('energy', 'Energia', Icons.bolt),
  ('experience', 'Experiência', Icons.star),
  ('treasure', 'Tesouros', Icons.diamond),
  ('storm', 'Tempestade', Icons.thunderstorm),
];

/// Coroa do monarca (o Material não tem esse ícone).
class CrownIcon extends StatelessWidget {
  const CrownIcon({super.key, this.size = 18});
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Monarca',
    child: CustomPaint(size: Size.square(size), painter: const _CrownPainter()),
  );
}

class _CrownPainter extends CustomPainter {
  const _CrownPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const points = [(.08, .3), (.3, .55), (.5, .15), (.7, .55), (.92, .3), (.82, .85), (.18, .85)];
    canvas.drawPath(
      Path()..addPolygon([for (final (x, y) in points) Offset(x * size.width, y * size.height)], true),
      Paint()..color = const Color(0xFFFFD54F),
    );
  }

  @override
  bool shouldRepaint(_CrownPainter old) => false;
}

/// Retângulo do painel: dano de comandante por lugar na mesa e marcadores em uso.
class PlayerInfoBox extends StatelessWidget {
  const PlayerInfoBox(this.index, {super.key, required this.turns});
  final int index;

  /// Quartos de volta do painel, para o popup abrir de frente para o jogador.
  final int turns;

  @override
  Widget build(BuildContext context) {
    final p = store.players[index];
    const white = TextStyle(color: Colors.white, fontWeight: FontWeight.bold);
    return Semantics(
      button: true,
      label: 'Dano de comandante e marcadores de ${p.name}',
      child: Material(
        color: Colors.black54,
        borderRadius: BorderRadius.circular(8),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => showDialog<void>(
            context: context,
            builder: (_) => RotatedBox(quarterTurns: turns, child: _PlayerInfoDialog(index)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                children: [
                  _seats(p),
                  const SizedBox(width: 4),
                  if (p.counters.isEmpty) const Icon(Icons.more_horiz, size: 18, color: Colors.white70),
                  for (final (key, _, icon) in _counters)
                    if (p.counter(key) > 0) ...[
                      const SizedBox(width: 4),
                      Icon(icon, size: 18, color: Colors.white),
                      Text('${p.counter(key)}', style: white),
                    ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// A grade desfaz o giro do painel para seguir os lugares reais; cada célula gira de volta para ser lida.
  Widget _seats(Player p) {
    final n = store.players.length;
    final perRow = n == 2 ? 1 : 2;
    Widget box(String text, Color color, double width) => Container(
      width: width,
      height: 18,
      padding: const EdgeInsets.symmetric(horizontal: 1),
      alignment: Alignment.center,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          text,
          style: const TextStyle(fontSize: 12, height: 1, color: Colors.black, fontWeight: FontWeight.w600),
        ),
      ),
    );
    Widget damage(int value, double width) =>
        box('$value', value >= 21 ? Colors.redAccent : Colors.white, width);
    // Oponente com dois comandantes: a célula se divide em duas.
    Widget cell(int i) => RotatedBox(
      quarterTurns: turns,
      child: Padding(
        padding: const EdgeInsets.all(1),
        child: i == index
            ? box('eu', Colors.white38, 25)
            : store.players[i].partners
            ? Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 1,
                children: [damage(p.commanderDamage[i], 12), damage(p.partnerDamage[i], 12)],
              )
            : damage(p.commanderDamage[i], 25),
      ),
    );

    return RotatedBox(
      quarterTurns: (4 - turns) % 4,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var r = 0; r < n; r += perRow)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [for (var i = r; i < r + perRow && i < n; i++) cell(i)],
            ),
        ],
      ),
    );
  }
}

class _PlayerInfoDialog extends StatelessWidget {
  const _PlayerInfoDialog(this.index);
  final int index;

  @override
  Widget build(BuildContext context) {
    final p = store.players[index];
    final theme = Theme.of(context).textTheme;
    Widget row(Widget icon, String label, String name, int value, void Function(int) change) => Row(
      children: [
        icon,
        const SizedBox(width: 8),
        Expanded(child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis)),
        Stepper2(label: name, value: value, onChange: change),
      ],
    );
    String commanderLabel(int i, bool second) {
      final other = store.players[i];
      return other.partners ? '${other.name} (${second ? '2º' : '1º'})' : other.name;
    }

    Widget toggle(Key key, Widget icon, String label, bool value, ValueChanged<bool>? change) => Row(
      children: [
        icon,
        const SizedBox(width: 8),
        Expanded(child: Text(label)),
        Switch(key: key, value: value, onChanged: change),
      ],
    );
    return Dialog(
      insetPadding: const EdgeInsets.all(12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 12),
        child: ListenableBuilder(
          listenable: store,
          builder: (context, _) {
            final damage = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Dano de comandante recebido', style: theme.titleSmall),
                for (var i = 0; i < store.players.length; i++)
                  if (i != index)
                    for (final second in [false, if (store.players[i].partners) true])
                      row(
                        CircleAvatar(radius: 9, backgroundColor: playerColors[i % playerColors.length]),
                        commanderLabel(i, second),
                        commanderLabel(i, second),
                        (second ? p.partnerDamage : p.commanderDamage)[i],
                        (d) => store.commanderDamage(p, i, d, second: second),
                      ),
                Text('Também reduz a vida.', style: theme.bodySmall),
              ],
            );
            final counters = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                toggle(
                  const Key('monarca'),
                  const CrownIcon(),
                  'Monarca',
                  store.monarch == index,
                  (on) => store.update(() => store.monarch = on ? index : null),
                ),
                toggle(
                  const Key('parceiros'),
                  const Icon(Icons.group, size: 18),
                  store.canChangePartners(index) ? 'Dois comandantes' : 'Dois comandantes (já causou dano)',
                  p.partners,
                  store.canChangePartners(index) ? (on) => store.setPartners(index, on) : null,
                ),
                Text('Marcadores', style: theme.titleSmall),
                for (final (key, name, icon) in _counters)
                  if (key != secondCastsCounter || p.partners)
                    row(
                      Icon(icon, size: 18),
                      // Cada conjuração anterior encarece o comandante em 2.
                      key == castsCounter || key == secondCastsCounter
                          ? '$name (taxa +${2 * p.counter(key)})'
                          : name,
                      name,
                      p.counter(key),
                      (d) => store.update(() => p.changeCounter(key, d)),
                    ),
              ],
            );
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${p.name} · ${p.life} de vida',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.titleLarge,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Fechar',
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                Flexible(
                  child: SingleChildScrollView(
                    child: LayoutBuilder(
                      builder: (context, box) => box.maxWidth < 480
                          ? Column(children: [damage, const Divider(), counters])
                          : Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: damage),
                                const SizedBox(width: 16),
                                Expanded(child: counters),
                              ],
                            ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
