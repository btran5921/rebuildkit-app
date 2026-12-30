import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'screens/kit_detail_screen.dart';
import 'screens/kit_form_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Supabase with your project URL and publishable key
  await Supabase.initialize(
    url: 'https://xggnhheljfbuqagopgvd.supabase.co',
    anonKey: 'sb_publishable_teKXNseUTIryJKYrFWFluA_XChCfWm_',
  );

  runApp(const ReBuildKitApp());
}

final supabase = Supabase.instance.client;

class ReBuildKitApp extends StatelessWidget {
  const ReBuildKitApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ReBuildKit',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepOrange),
        useMaterial3: true,
      ),
      home: const KitListScreen(),
    );
  }
}

class KitListScreen extends StatefulWidget {
  const KitListScreen({super.key});

  @override
  State<KitListScreen> createState() => _KitListScreenState();
}

class _KitListScreenState extends State<KitListScreen> {
  late Future<List<Map<String, dynamic>>> _kitsFuture;

  @override
  void initState() {
    super.initState();
    _kitsFuture = _fetchKits();
  }

  Future<List<Map<String, dynamic>>> _fetchKits() async {
    final response = await supabase.from('kits').select().order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(response);
  }

  void _refreshKits() {
    setState(() {
      _kitsFuture = _fetchKits();
    });
  }

  Future<void> _openCreateKitScreen() async {
    final created = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const KitFormScreen(),
      ),
    );

    if (created == true) {
      _refreshKits();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('ReBuildKit - Hardware Kits'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Create Kit',
            onPressed: _openCreateKitScreen,
          )
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => _refreshKits(),
        child: FutureBuilder<List<Map<String, dynamic>>>(
          future: _kitsFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(child: Text('Error: ${snapshot.error}'));
            }
            final kits = snapshot.data ?? [];
            if (kits.isEmpty) {
              return ListView(
                children: [
                  const SizedBox(height: 150),
                  const Center(child: Text('No hardware kits found!')),
                  const SizedBox(height: 20),
                  Center(
                    child: ElevatedButton.icon(
                      onPressed: _openCreateKitScreen,
                      icon: const Icon(Icons.add),
                      label: const Text('Create Your First Kit'),
                    ),
                  ),
                ],
              );
            }
            return ListView.builder(
              itemCount: kits.length,
              itemBuilder: (context, index) {
                final kit = kits[index];
                return Card(
                  margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Colors.deepOrange,
                      child: Icon(Icons.inventory, color: Colors.white),
                    ),
                    title: Text(kit['title'] ?? 'Untitled Kit',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text('Category: ${kit['category'] ?? 'N/A'} • Status: ${kit['status'] ?? 'Active'}'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      final updated = await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => KitDetailScreen(kit: kit),
                        ),
                      );
                      // Refresh if kit was modified or deleted
                      _refreshKits();
                    },
                  ),
                );
              },
            );
          },
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _openCreateKitScreen,
        child: const Icon(Icons.add),
        tooltip: 'Create Kit',
      ),
    );
  }
}
