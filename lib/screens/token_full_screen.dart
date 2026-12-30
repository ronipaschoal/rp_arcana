import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../models.dart';
import '../store.dart';
import '../widgets.dart';

/// Ficha em tela cheia, com a tela sempre acesa. Tocar na carta mostra ou esconde os controles.
class TokenFullScreen extends StatefulWidget {
  const TokenFullScreen(this.stack, {super.key});
  final TokenStack stack;

  @override
  State<TokenFullScreen> createState() => _TokenFullScreenState();
}

class _TokenFullScreenState extends State<TokenFullScreen> {
  bool controls = true;

  /// Sem suporte no aparelho, a tela só apaga no tempo normal.
  Future<void> _keepAwake(bool on) async {
    try {
      await WakelockPlus.toggle(enable: on);
    } catch (e) {
      debugPrint('Não foi possível controlar a tela acesa: $e');
    }
  }

  @override
  void initState() {
    super.initState();
    _keepAwake(true);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void dispose() {
    _keepAwake(false);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stack = widget.stack;
    final theme = Theme.of(context).textTheme;
    Widget state(String label, int value, void Function(int) change, {bool canAdd = true}) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: theme.labelLarge),
        Stepper2(label: label, value: value, canAdd: canAdd, onChange: (d) => store.update(() => change(d))),
      ],
    );
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: store,
          builder: (context, _) => Stack(
            children: [
              Column(
                children: [
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() => controls = !controls),
                      child: Center(child: CardImage(stack.card)),
                    ),
                  ),
                  if (controls) ...[
                    if (stack.counters.isNotEmpty)
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Row(spacing: 6, children: counterChips(context, stack)),
                      ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          spacing: 8,
                          children: [
                            AddCounterButton(stack),
                            RemoveTokenButton(stack),
                            ActionChip(
                              avatar: const Icon(Icons.refresh, size: 18),
                              label: const Text('Desvirar tudo'),
                              onPressed: store.untapBoard,
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          children: [
                            state('De pé', stack.untapped, (d) => stack.untapped += d),
                            if (stack.card.hasPower)
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                                child: Text(
                                  '${stack.powerText}/${stack.toughnessText}',
                                  style: theme.headlineMedium,
                                ),
                              ),
                            state(
                              stack.card.hasPower ? 'Atacando' : 'Viradas',
                              stack.attacking,
                              stack.changeAttacking,
                              canAdd: stack.untapped > 0,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              if (controls)
                Positioned(
                  top: 8,
                  right: 8,
                  child: IconButton.filled(
                    tooltip: 'Sair da tela cheia',
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.black87,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
