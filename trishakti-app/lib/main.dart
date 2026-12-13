import 'package:flutter/material.dart';

void main() => runApp(const TrishaktiApp());

class TrishaktiApp extends StatelessWidget {
  const TrishaktiApp({super.key});

  @override
  Widget build(BuildContext context) {
    const purple = Color(0xFF5B3CC4);
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Trishakti Defence Academy',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: purple),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF7F6FB),
        cardTheme: CardThemeData(elevation: 0, color: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
      ),
      home: const StudentHomePage(),
    );
  }
}

class StudentHomePage extends StatelessWidget {
  const StudentHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('TRISHAKTI', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.2)),
          Text('DEFENCE ACADEMY', style: TextStyle(fontSize: 10, letterSpacing: 2)),
        ]),
        actions: [IconButton(onPressed: () {}, icon: const Icon(Icons.sync), tooltip: 'Sync tests')],
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF392078), Color(0xFF7455D5)], begin: Alignment.topLeft, end: Alignment.bottomRight),
              borderRadius: BorderRadius.circular(22),
            ),
            child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('YOUR PREPARATION,\nONE PLACE.', style: TextStyle(color: Colors.white, fontSize: 23, height: 1.2, fontWeight: FontWeight.w900)),
              SizedBox(height: 10),
              Text('Chapter tests • Mock exams • Performance', style: TextStyle(color: Colors.white70)),
            ]),
          ),
          const SizedBox(height: 22),
          const Text('Test Library', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          const _EmptyLibraryCard(),
          const SizedBox(height: 18),
          const Text('How updates work', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          const Text('New tests published by your teacher will appear here after sync. You will not need to reinstall this app for new chapters or tests.'),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: 0,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.assignment_outlined), label: 'My Tests'),
          NavigationDestination(icon: Icon(Icons.bar_chart_outlined), label: 'Results'),
          NavigationDestination(icon: Icon(Icons.person_outline), label: 'Profile'),
        ],
      ),
    );
  }
}

class _EmptyLibraryCard extends StatelessWidget {
  const _EmptyLibraryCard();

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      child: Column(children: [
        Icon(Icons.library_books_outlined, size: 38, color: Theme.of(context).colorScheme.primary),
        const SizedBox(height: 10),
        const Text('No tests published yet', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        const SizedBox(height: 5),
        const Text('Your teacher’s published tests will appear here.', textAlign: TextAlign.center, style: TextStyle(color: Colors.black54)),
      ]),
    ),
  );
}
