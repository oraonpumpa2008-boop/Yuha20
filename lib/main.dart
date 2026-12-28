import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

const purple = Color(0xFF9B72F2);
const dark = Color(0xFF100D19);
const panel = Color(0xFF211A32);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const YuhaApp());
}

class Character {
  String id, name, personality, greeting, memory;
  bool favorite;
  Character(this.id, this.name, this.personality, this.greeting,
      {this.memory = '', this.favorite = false});
  Map<String, dynamic> toJson() => {
    'id': id, 'name': name, 'personality': personality,
    'greeting': greeting, 'memory': memory, 'favorite': favorite
  };
  factory Character.fromJson(Map<String, dynamic> j) => Character(
    j['id'] ?? DateTime.now().microsecondsSinceEpoch.toString(),
    j['name'] ?? 'Character', j['personality'] ?? '', j['greeting'] ?? '',
    memory: j['memory'] ?? '', favorite: j['favorite'] ?? false);
}

class YuhaApp extends StatelessWidget {
  const YuhaApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'YUHA AI', debugShowCheckedModeBanner: false,
    theme: ThemeData(brightness: Brightness.dark, scaffoldBackgroundColor: dark,
      colorScheme: ColorScheme.fromSeed(seedColor: purple, brightness: Brightness.dark),
      useMaterial3: true),
    home: const HomePage());
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override State<HomePage> createState() => _HomePageState();
}
class _HomePageState extends State<HomePage> {
  List<Character> characters = [];
  bool loading = true;
  int tab = 0;
  @override void initState() { super.initState(); load(); }
  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString('characters');
    if (raw != null) characters = (jsonDecode(raw) as List)
        .map((e) => Character.fromJson(e)).toList();
    if (characters.isEmpty) {
      characters = [Character('yuha', 'Yuha',
        'Calm, clever, playful and caring.',
        'Hey! Welcome. What would you like to talk about?')];
      await save();
    }
    if (mounted) setState(() => loading = false);
  }
  Future<void> save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('characters', jsonEncode(characters.map((c) => c.toJson()).toList()));
  }
  Future<void> createCharacter() async {
    final c = await Navigator.push<Character>(context,
      MaterialPageRoute(builder: (_) => const EditorPage()));
    if (c != null) { setState(() => characters.add(c)); await save(); }
  }
  @override Widget build(BuildContext context) {
    final list = characters.where((c) => tab == 0 || c.favorite).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('YUHA AI ✦',
        style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 3))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: createCharacter, icon: const Icon(Icons.add),
        label: const Text('Create character')),
      bottomNavigationBar: NavigationBar(selectedIndex: tab,
        onDestinationSelected: (v) => setState(() => tab = v),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.explore_outlined), label: 'Discover'),
          NavigationDestination(icon: Icon(Icons.favorite_outline), label: 'Favourites')]),
      body: loading ? const Center(child: CircularProgressIndicator()) :
        list.isEmpty ? const Center(child: Text('No favourites yet.')) :
        ListView(padding: const EdgeInsets.all(14), children: [
          Padding(padding: const EdgeInsets.all(8),
            child: Text(tab == 0 ? 'YOUR CHARACTERS' : 'FAVOURITES',
              style: const TextStyle(letterSpacing: 2, color: Colors.white70))),
          ...list.map((c) => Card(color: panel, child: ListTile(
            leading: const CircleAvatar(backgroundColor: purple, child: Icon(Icons.person)),
            title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(c.personality, maxLines: 2, overflow: TextOverflow.ellipsis),
            trailing: IconButton(icon: Icon(c.favorite ? Icons.favorite : Icons.favorite_border),
              onPressed: () async { setState(() => c.favorite = !c.favorite); await save(); }),
            onTap: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => ChatPage(character: c))))))])
    );
  }
}

class EditorPage extends StatefulWidget {
  const EditorPage({super.key});
  @override State<EditorPage> createState() => _EditorPageState();
}
class _EditorPageState extends State<EditorPage> {
  final name = TextEditingController();
  final personality = TextEditingController();
  final greeting = TextEditingController();
  @override void dispose() { name.dispose(); personality.dispose(); greeting.dispose(); super.dispose(); }
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Create character')),
    body: ListView(padding: const EdgeInsets.all(18), children: [
      TextField(controller: name, decoration: const InputDecoration(labelText: 'Character name')),
      const SizedBox(height: 12),
      TextField(controller: personality, maxLines: 4,
        decoration: const InputDecoration(labelText: 'Personality and backstory')),
      const SizedBox(height: 12),
      TextField(controller: greeting, maxLines: 3,
        decoration: const InputDecoration(labelText: 'First message')),
      const SizedBox(height: 20),
      FilledButton(onPressed: () {
        if (name.text.trim().isEmpty) return;
        Navigator.pop(context, Character(DateTime.now().microsecondsSinceEpoch.toString(),
          name.text.trim(), personality.text.trim(), greeting.text.trim()));
      }, child: const Text('Save character'))
    ]));
}

class ChatPage extends StatefulWidget {
  final Character character;
  const ChatPage({super.key, required this.character});
  @override State<ChatPage> createState() => _ChatPageState();
}
class _ChatPageState extends State<ChatPage> {
  final input = TextEditingController();
  List<Map<String, String>> messages = [];
  String get storageKey => 'chat.${widget.character.id}';
  @override void initState() { super.initState(); load(); }
  @override void dispose() { input.dispose(); super.dispose(); }
  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(storageKey);
    if (raw != null) messages = (jsonDecode(raw) as List)
      .map((e) => Map<String, String>.from(e)).toList();
    else if (widget.character.greeting.isNotEmpty) {
      messages.add({'role': 'assistant', 'text': widget.character.greeting});
    }
    if (mounted) setState(() {});
  }
  Future<void> save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(storageKey, jsonEncode(messages));
  }
  Future<void> send() async {
    final t = input.text.trim();
    if (t.isEmpty) return;
    input.clear();
    setState(() => messages.add({'role': 'user', 'text': t}));
    await save();
    setState(() => messages.add({'role': 'assistant',
      'text': 'This is the offline starter version of YUHA AI. Your message is saved, but real AI replies need an AI service connection.'}));
    await save();
  }
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.character.name)),
    body: Column(children: [
      Expanded(child: ListView.builder(padding: const EdgeInsets.all(12),
        itemCount: messages.length, itemBuilder: (_, i) {
          final m = messages[i]; final user = m['role'] == 'user';
          return Align(alignment: user ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(margin: const EdgeInsets.symmetric(vertical: 5),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: user ? purple : panel,
                borderRadius: BorderRadius.circular(16)),
              child: Text(m['text'] ?? '')));
        })),
      Padding(padding: const EdgeInsets.all(10), child: Row(children: [
        Expanded(child: TextField(controller: input,
          decoration: const InputDecoration(hintText: 'Message your character...'))),
        IconButton.filled(onPressed: send, icon: const Icon(Icons.send))
      ])),
      const Padding(padding: EdgeInsets.only(bottom: 6),
        child: Text('Offline starter · AI connection not yet configured',
          style: TextStyle(fontSize: 10, color: Colors.white38)))
    ]));
}
