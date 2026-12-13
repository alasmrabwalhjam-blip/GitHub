
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const supabaseUrl = 'https://ohyormdjtxgmwmflmadz.supabase.co';
const supabasePublishableKey =
    'sb_publishable_NrjtyigX7JtljW2xHyTTng_wj8SGMON';

const artistImage =
    'https://raw.githubusercontent.com/alasmrabwalhjam-blip/GitHub/main/artist.jpg';

const logoImage =
    'https://raw.githubusercontent.com/alasmrabwalhjam-blip/GitHub/main/logo.jpg';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: supabaseUrl,
    anonKey: supabasePublishableKey,
  );

  runApp(const MusicApp());
}

final supabase = Supabase.instance.client;

class MusicApp extends StatelessWidget {
  const MusicApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'أغاني عبد الخالق الحويدري',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        useMaterial3: true,
        fontFamily: 'Arial',
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final AudioPlayer player = AudioPlayer();

  List<Map<String, dynamic>> songs = [];
  bool loading = true;
  bool isAdmin = false;
  String category = 'الكل';

  final categories = ['الكل', 'جديد', 'قديم', 'جلسات', 'زوامل'];

  @override
  void initState() {
    super.initState();
    loadSongs();
  }

  @override
  void dispose() {
    player.dispose();
    super.dispose();
  }

  void showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<bool> checkSupabaseConnection() async {
    try {
      final addresses = await InternetAddress.lookup(
        Uri.parse(supabaseUrl).host,
      ).timeout(const Duration(seconds: 10));

      if (addresses.isNotEmpty) {
        debugPrint('DNS TEST SUCCESS: ${addresses.first.address}');
        return true;
      }

      return false;
    } catch (e) {
      debugPrint('DNS TEST FAILED: $e');
      showMessage('تعذر الوصول إلى خادم الاتصال. تحقق من الإنترنت وDNS.');
      return false;
    }
  }

  Future<void> loadSongs() async {
    try {
      final data = await supabase
          .from('songs')
          .select()
          .order('created_at', ascending: false);

      if (!mounted) return;

      setState(() {
        songs = List<Map<String, dynamic>>.from(data);
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() => loading = false);
      showMessage('تعذر تحميل الأغاني: $e');
    }
  }

  Future<void> loginAdmin() async {
    final emailController = TextEditingController();
    final passwordController = TextEditingController();

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('دخول المدير'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'البريد الإلكتروني',
                prefixIcon: Icon(Icons.email),
              ),
            ),
            TextField(
              controller: passwordController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'كلمة المرور',
                prefixIcon: Icon(Icons.lock),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () async {
              try {
                final connected = await checkSupabaseConnection();

                if (!connected) return;

                await supabase.auth.signInWithPassword(
                  email: emailController.text.trim(),
                  password: passwordController.text,
                );

                final user = supabase.auth.currentUser;

                if (user == null) {
                  showMessage('لم يتم العثور على حساب المستخدم');
                  return;
                }

                final profile = await supabase
                    .from('profiles')
                    .select('role')
                    .eq('id', user.id)
                    .maybeSingle();

                if (profile?['role'] == 'admin') {
                  if (dialogContext.mounted) {
                    Navigator.pop(dialogContext, true);
                  }
                } else {
                  await supabase.auth.signOut();
                  showMessage(
                    'تم تسجيل الدخول، لكن الحساب ليس مديراً. '
                    'تحقق من صلاحية admin في جدول profiles.',
                  );
                }
              } catch (e) {
                showMessage('تعذر تسجيل الدخول: $e');
              }
            },
            child: const Text('دخول'),
          ),
        ],
      ),
    );

    emailController.dispose();
    passwordController.dispose();

    if (result == true && mounted) {
      setState(() => isAdmin = true);
      showMessage('تم تسجيل دخول المدير بنجاح');
    }
  }

  Future<void> addSong() async {
    final titleController = TextEditingController();
    final artistController =
        TextEditingController(text: 'عبد الخالق الحويدري');

    String selectedCategory = 'جديد';

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('إضافة أغنية'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleController,
                  decoration: const InputDecoration(
                    labelText: 'اسم الأغنية',
                  ),
                ),
                TextField(
                  controller: artistController,
                  decoration: const InputDecoration(
                    labelText: 'اسم الفنان',
                  ),
                ),
                DropdownButton<String>(
                  value: selectedCategory,
                  isExpanded: true,
                  items: categories
                      .where((item) => item != 'الكل')
                      .map(
                        (item) => DropdownMenuItem(
                          value: item,
                          child: Text(item),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setDialogState(() {
                        selectedCategory = value;
                      });
                    }
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('إلغاء'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('اختيار ملف MP3'),
            ),
          ],
        ),
      ),
    );

    if (result != true) {
      titleController.dispose();
      artistController.dispose();
      return;
    }

    if (titleController.text.trim().isEmpty) {
      showMessage('اكتب اسم الأغنية أولاً');
      titleController.dispose();
      artistController.dispose();
      return;
    }

    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.audio,
      );

      if (picked == null || picked.files.single.path == null) {
        return;
      }

      final file = File(picked.files.single.path!);

      final fileName =
          '${DateTime.now().millisecondsSinceEpoch}_${picked.files.single.name}';

      await supabase.storage.from('songs').upload(fileName, file);

      await supabase.from('songs').insert({
        'title': titleController.text.trim(),
        'artist': artistController.text.trim(),
        'category': selectedCategory,
        'file_path': fileName,
      });

      showMessage('تمت إضافة الأغنية بنجاح');
      await loadSongs();
    } catch (e) {
      showMessage('حدث خطأ أثناء رفع الأغنية: $e');
    } finally {
      titleController.dispose();
      artistController.dispose();
    }
  }

  Future<void> deleteSong(Map<String, dynamic> song) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('حذف الأغنية'),
        content: Text('هل تريد حذف "${song['title']}"؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await supabase.storage
          .from('songs')
          .remove([song['file_path']]);

      await supabase
          .from('songs')
          .delete()
          .eq('id', song['id']);

      showMessage('تم حذف الأغنية');
      await loadSongs();
    } catch (e) {
      showMessage('تعذر حذف الأغنية: $e');
    }
  }

  Future<void> playSong(Map<String, dynamic> song) async {
    try {
      final url = supabase.storage
          .from('songs')
          .getPublicUrl(song['file_path']);

      await player.setUrl(url);
      await player.play();
    } catch (e) {
      showMessage('تعذر تشغيل الأغنية: $e');
    }
  }

  Widget artistPicture() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Image.network(
        artistImage,
        width: 125,
        height: 125,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return Container(
            width: 125,
            height: 125,
            color: Colors.white24,
            child: const Icon(
              Icons.person,
              color: Colors.white,
              size: 65,
            ),
          );
        },
      ),
    );
  }

  Widget appLogo() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(50),
      child: Image.network(
        logoImage,
        width: 42,
        height: 42,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return const CircleAvatar(
            child: Icon(Icons.music_note),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filteredSongs = category == 'الكل'
        ? songs
        : songs.where((song) => song['category'] == category).toList();

    return Scaffold(
      appBar: AppBar(
        leading: Padding(
          padding: const EdgeInsets.all(5),
          child: appLogo(),
        ),
        title: const Text(
          'أغاني عبد الخالق الحويدري',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            onPressed: isAdmin
                ? () async {
                    await supabase.auth.signOut();
                    setState(() => isAdmin = false);
                    showMessage('تم تسجيل الخروج');
                  }
                : loginAdmin,
            icon: Icon(
              isAdmin ? Icons.logout : Icons.admin_panel_settings,
            ),
          ),
        ],
      ),
      floatingActionButton: isAdmin
          ? FloatingActionButton.extended(
              onPressed: addSong,
              icon: const Icon(Icons.add),
              label: const Text('إضافة أغنية'),
            )
          : null,
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.blue.shade700,
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(22),
              ),
            ),
            child: Column(
              children: [
                artistPicture(),
                const SizedBox(height: 12),
                const Text(
                  'مرحباً بكم في مكتبة الفنان',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                  ),
                ),
                const SizedBox(height: 5),
                const Text(
                  'عبد الخالق الحويدري',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 23,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 58,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: categories.map((item) {
                return Padding(
                  padding: const EdgeInsets.all(6),
                  child: ChoiceChip(
                    label: Text(item),
                    selected: category == item,
                    onSelected: (_) {
                      setState(() => category = item);
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : filteredSongs.isEmpty
                    ? const Center(
                        child: Text('لا توجد أغاني حالياً'),
                      )
                    : ListView.builder(
                        itemCount: filteredSongs.length,
                        itemBuilder: (context, index) {
                          final song = filteredSongs[index];

                          return Card(
                            margin: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 5,
                            ),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundImage:
                                    const NetworkImage(logoImage),
                                onBackgroundImageError: (_, __) {},
                                child: null,
                              ),
                              title: Text(song['title'] ?? ''),
                              subtitle: Text(
                                '${song['artist'] ?? ''} • '
                                '${song['category'] ?? ''}',
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(
                                      Icons.play_circle_fill,
                                      color: Colors.blue,
                                      size: 32,
                                    ),
                                    onPressed: () => playSong(song),
                                  ),
                                  if (isAdmin)
                                    IconButton(
                                      icon: const Icon(
                                        Icons.delete,
                                        color: Colors.red,
                                      ),
                                      onPressed: () => deleteSong(song),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
          StreamBuilder<PlayerState>(
            stream: player.playerStateStream,
            builder: (context, snapshot) {
              final playing = snapshot.data?.playing ?? false;

              return Padding(
                padding: const EdgeInsets.all(8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      onPressed: () => player.seekToPrevious(),
                      icon: const Icon(Icons.skip_previous),
                    ),
                    IconButton(
                      onPressed: () {
                        if (playing) {
                          player.pause();
                        } else {
                          player.play();
                        }
                      },
                      icon: Icon(
                        playing
                            ? Icons.pause_circle
                            : Icons.play_circle,
                        size: 42,
                      ),
                    ),
                    IconButton(
                      onPressed: () => player.seekToNext(),
                      icon: const Icon(Icons.skip_next),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
