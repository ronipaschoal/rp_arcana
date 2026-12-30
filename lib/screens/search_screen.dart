import 'dart:async';

import 'package:flutter/material.dart';

import '../models.dart';
import '../scryfall.dart';
import '../widgets.dart';

/// Busca no Scryfall. Com [onPick], tocar escolhe a carta em vez de abrir os detalhes.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, this.tokens = false, this.title = 'Cartas', this.onPick});
  final bool tokens;
  final String title;
  final void Function(BuildContext context, MtgCard card)? onPick;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late bool tokens = widget.tokens;
  String query = '';
  Timer? debounce;
  int request = 0;
  bool loading = false;
  String? error;
  List<MtgCard> results = [];

  @override
  void initState() {
    super.initState();
    if (tokens) search();
  }

  @override
  void dispose() {
    debounce?.cancel();
    super.dispose();
  }

  Future<void> search() async {
    debounce?.cancel();
    final current = ++request;
    setState(() {
      loading = true;
      error = null;
    });
    List<MtgCard> found = [];
    String? failure;
    try {
      found = await scryfall.search(query, tokens: tokens);
    } on ScryfallException catch (e) {
      failure = e.message;
    }
    // Ignora respostas de buscas antigas.
    if (!mounted || current != request) return;
    setState(() {
      loading = false;
      results = found;
      error = failure;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.title)),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: Row(children: [
              Expanded(
                child: TextField(
                  decoration: InputDecoration(
                    hintText: tokens ? 'Buscar ficha (ex.: goblin)' : 'Nome ou filtro (ex.: t:elf c:g)',
                    prefixIcon: const Icon(Icons.search),
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                  textInputAction: TextInputAction.search,
                  onChanged: (v) {
                    query = v;
                    debounce?.cancel();
                    debounce = Timer(const Duration(milliseconds: 600), search);
                  },
                  onSubmitted: (_) => search(),
                ),
              ),
              const SizedBox(width: 8),
              FilterChip(
                  label: const Text('Fichas'),
                  selected: tokens,
                  onSelected: (v) {
                    tokens = v;
                    search();
                  }),
            ]),
          ),
          if (loading) const LinearProgressIndicator(),
          Expanded(child: _body()),
        ]),
      );

  Widget _body() {
    if (error != null) return EmptyHint(Icons.cloud_off, error!);
    if (results.isEmpty) {
      if (loading) return const SizedBox();
      return EmptyHint(
          Icons.search, query.trim().isEmpty ? 'Busque qualquer carta de Magic.' : 'Nada encontrado.');
    }
    return GridView.builder(
      padding: const EdgeInsets.all(12),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 190, childAspectRatio: 488 / 680, mainAxisSpacing: 8, crossAxisSpacing: 8),
      itemCount: results.length,
      itemBuilder: (context, i) => InkWell(
        onTap: () => (widget.onPick ?? showCard)(context, results[i]),
        child: CardImage(results[i]),
      ),
    );
  }
}
