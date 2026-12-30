import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/board_screen.dart';
import 'screens/library_screens.dart';
import 'screens/life_screen.dart';
import 'screens/search_screen.dart';
import 'store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await store.load();
  runApp(const MtgApp());
}

class MtgApp extends StatelessWidget {
  const MtgApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'RP Arcana',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
            colorScheme:
                ColorScheme.fromSeed(seedColor: const Color(0xFFD08A2E), brightness: Brightness.dark)),
        home: const Home(),
      );
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int tab = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: IndexedStack(index: tab, children: [
          for (final (i, screen) in const [
            LifeScreen(), BoardScreen(), SearchScreen(), CollectionScreen(), DecksScreen(),
          ].indexed)
            // Evita conflito entre os botões flutuantes das abas.
            HeroMode(enabled: i == tab, child: screen),
        ]),
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (i) => setState(() => tab = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.favorite), label: 'Vida'),
            NavigationDestination(icon: Icon(Icons.table_restaurant), label: 'Mesa'),
            NavigationDestination(icon: Icon(Icons.search), label: 'Cartas'),
            NavigationDestination(icon: Icon(Icons.collections_bookmark), label: 'Coleção'),
            NavigationDestination(icon: Icon(Icons.style), label: 'Decks'),
          ],
        ),
      );
}
