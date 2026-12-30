import 'dart:math';

import 'package:flutter/material.dart';

import '../models.dart';
import '../widgets.dart';

const _coin = 2;

/// Rolagem de dados e moedas. O resultado é sorteado antes; a animação só o revela.
class DiceDialog extends StatefulWidget {
  const DiceDialog({super.key});
  @override
  State<DiceDialog> createState() => _DiceDialogState();
}

class _DiceDialogState extends State<DiceDialog> with SingleTickerProviderStateMixin {
  late final _spin = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200));
  int count = 1;
  int sides = 20;
  int seed = 0;
  List<int> rolls = [];

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  void _roll(int s) {
    setState(() {
      sides = s;
      seed++;
      rolls = rollDice(count, s);
    });
    // Respeita a opção do sistema de reduzir animações.
    if (MediaQuery.disableAnimationsOf(context)) {
      _spin.value = 1;
    } else {
      _spin.forward(from: 0);
    }
  }

  String get _summary => sides == _coin
      ? 'Caras: ${rolls.where((r) => r == 1).length} de ${rolls.length}'
      : 'Total: ${rolls.reduce((a, b) => a + b)}';

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Rolar dados'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              const Expanded(child: Text('Quantidade')),
              Stepper2(
                  label: 'Quantidade',
                  value: count,
                  canAdd: count < 10,
                  onChange: (d) => setState(() => count = (count + d).clamp(1, 10))),
            ]),
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, alignment: WrapAlignment.center, children: [
              for (final s in [4, 6, 8, 10, 12, 20, 100, _coin])
                ChoiceChip(
                    showCheckmark: false,
                    label: Text(s == _coin ? 'Moeda' : 'D$s'),
                    selected: s == sides,
                    onSelected: (_) => _roll(s)),
            ]),
            const SizedBox(height: 16),
            if (rolls.isEmpty)
              const Text('Toque num dado para rolar.')
            else
              AnimatedBuilder(
                animation: _spin,
                builder: (context, _) => Column(children: [
                  Wrap(spacing: 6, runSpacing: 6, alignment: WrapAlignment.center, children: [
                    for (var i = 0; i < rolls.length; i++)
                      DieView(
                          sides: sides,
                          result: rolls[i],
                          t: _spin.value,
                          seed: seed * 100 + i,
                          size: rolls.length == 1 ? 104 : 50),
                  ]),
                  if (rolls.length > 1)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      // O espaço fica reservado, mas o total só aparece no fim.
                      child: Text(_spin.isCompleted ? _summary : '',
                          style: Theme.of(context).textTheme.headlineSmall),
                    ),
                ]),
              ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Fechar')),
          FilledButton(onPressed: () => _roll(sides), child: const Text('Rolar')),
        ],
      );
}

/// Um dado ou moeda no instante [t] da animação (0 a 1; em 1 mostra o resultado).
class DieView extends StatelessWidget {
  const DieView(
      {super.key,
      required this.sides,
      required this.result,
      required this.t,
      required this.seed,
      required this.size});

  final int sides, result, seed;
  final double t, size;

  @override
  Widget build(BuildContext context) {
    final eased = Curves.easeOutCubic.transform(t);
    final transform = Matrix4.identity();
    final String label;
    if (sides == _coin) {
      const halfTurns = 10;
      final angle = eased * halfTurns * pi;
      final turned = (angle / pi).round();
      final face = (halfTurns - turned).isEven ? result : 3 - result;
      label = face == 1 ? 'Cara' : 'Coroa';
      transform
        ..setEntry(3, 2, 0.002)
        ..translateByDouble(0, -sin(pi * t) * size * 0.6, 0, 1)
        // Sem as meias-voltas completas, para o texto nunca ficar de cabeça para baixo.
        ..rotateX(angle - turned * pi);
    } else {
      final step = (eased * 16).floor();
      final face = t >= 1 ? result : Random(seed * 31 + step).nextInt(sides) + 1;
      label = '$face';
      transform
        ..translateByDouble(0, -sin(3 * pi * t).abs() * (1 - t) * size * 0.5, 0, 1)
        ..rotateZ((1 - eased) * 4 * pi * (seed.isEven ? 1 : -1));
    }
    final colors = Theme.of(context).colorScheme;
    return Transform(
      transform: transform,
      alignment: Alignment.center,
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _DiePainter(sides, colors.primary, colors.onPrimary),
          child: Padding(
            // No triângulo, o centro visual fica mais embaixo.
            padding: sides == 4
                ? EdgeInsets.fromLTRB(size * .3, size * .42, size * .3, size * .12)
                : EdgeInsets.all(size * (sides == _coin ? .16 : .26)),
            child: FittedBox(
              child: Text(label,
                  style: TextStyle(color: colors.onPrimary, fontWeight: FontWeight.bold)),
            ),
          ),
        ),
      ),
    );
  }
}

class _DiePainter extends CustomPainter {
  const _DiePainter(this.sides, this.fill, this.line);
  final int sides;
  final Color fill, line;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final center = Offset(r, r);
    final path = Path();
    if (sides == _coin || sides == 100) {
      path.addOval(Rect.fromCircle(center: center, radius: r));
    } else if (sides == 6) {
      path.addRRect(RRect.fromRectAndRadius(
          Rect.fromCircle(center: center, radius: r * .88), Radius.circular(r * .25)));
    } else {
      // Contorno de cada dado: D4 triângulo, D8 e D10 losango, D12 pentágono, D20 hexágono.
      final n = switch (sides) { 4 => 3, 12 => 5, 20 => 6, _ => 4 };
      path.addPolygon([
        for (var i = 0; i < n; i++) center + Offset.fromDirection(-pi / 2 + 2 * pi * i / n, r),
      ], true);
    }
    canvas.drawPath(path, Paint()..color = fill);
    if (sides == _coin) {
      canvas.drawCircle(
          center,
          r * .86,
          Paint()
            ..color = line.withValues(alpha: .5)
            ..style = PaintingStyle.stroke
            ..strokeWidth = r * .04);
    }
  }

  @override
  bool shouldRepaint(_DiePainter old) => old.sides != sides || old.fill != fill || old.line != line;
}
