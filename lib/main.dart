import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'screens/kit_detail_screen.dart';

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
    final response = await supabase.from('kits').select();
    return List<Map<String, dynamic>>.from(response);
  }

  Future<void> _createNewKit() async {
    // Quick helper to insert a sample kit for testing
    try {
      final user = supabase.auth.currentUser;
      await supabase.from('kits').insert({
        'title': 'Sample Mechanical Kit #${DateTime.now().second}',
        'category': 'Robotics',
        'status': 'active',
        'user_id': user?.id ?? '00000000-0000-0000-0000-000000000000',
      });
      setState(() {
        _kitsFuture = _fetchKits();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Created sample kit successfully!')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error creating kit: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('ReBuildKit - My Kits'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Add Kit',
            onPressed: _createNewKit,
          )
        ],
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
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
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('No kits found in Supabase!'),
                  const SizedBox(height: 10),
                  ElevatedButton(
                    onPressed: _createNewKit,
                    child: const Text('Create Sample Kit'),
                  ),
                ],
              ),
            );
          }
          return ListView.builder(
            itemCount: kits.length,
            itemBuilder: (context, index) {
              final kit = kits[index];
              return ListTile(
                leading: const CircleAvatar(child: Icon(Icons.inventory)),
                title: Text(kit['title'] ?? 'Untitled Kit'),
                subtitle: Text('Category: ${kit['category'] ?? 'N/A'}'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => KitDetailScreen(kit: kit),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}
