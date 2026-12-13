import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const supabaseUrl = 'https://ohyormdjtxgmwmflmadz.supabase.co';
const supabasePublishableKey =
    'sb_publishable_NrjtyigX7JtljW2xHyTTng_wj8SGMON';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabasePublishableKey,
  );
  runApp(const MusicApp());
}

final supabase = Supabase.instance.client;

class Song {
  final int id;
  final String title;
  final String category;
  final String filePath;

  const Song({
    required this.id,
    required this.title,
    required this.category,
    required this.filePath,
  });

  factory Song.fromMap(Map<String, dynamic> map) => Song(
        id: map['id'] as int,
        title: map['title'] as String? ?? 'بدون عنوان',
        category: map['category'] as String? ?? 'أخرى',
        filePath: map['file_path'] as String,
      );

  String get url => supabase.storage.from('songs').getPublicUrl(filePath);
}

class MusicApp extends StatelessWidget {
  const MusicApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'أغاني عبد الخالق الحويدري',
        theme: ThemeData(
          useMaterial3: true,
          brightness: Brightness.dark,
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xffd6a52b),
            brightness: Brightness.dark,
          ),
          scaffoldBackgroundColor: const Color(0xff101010),
        ),
        home: const HomePage(),
      );
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final player = AudioPlayer();
  List<Song> songs = [];
  String category = 'الكل';
  bool admin = false;
  bool loading = true;
  bool busy = false;

  final categories = const [
    'أغاني قديمة',
    'أغاني جديدة',
    'جلسات فنية',
    'تراث وشعبي',
  ];

  @override
  void initState() {
    super.initState();
    loadSongs();
  }

  Future<void> loadSongs() async {
    try {
      final rows = await supabase
          .from('songs')
          .select('id,title,category,file_path')
          .order('created_at', ascending: false);
      if (!mounted) return;
      setState(() {
        songs = (rows as List)
            .map((row) => Song.fromMap(row as Map<String, dynamic>))
            .toList();
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => loading = false);
      message('تعذر تحميل الأغاني. تحقق من اتصال الإنترنت وإعدادات قاعدة البيانات.');
    }
  }

  void message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text)),
    );
  }

  Future<void> login() async {
    final email = TextEditingController();
    final password = TextEditingController();

    final credentials = await showDialog<List<String>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('دخول المدير'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'البريد الإلكتروني'),
            ),
            TextField(
              controller: password,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'كلمة المرور'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(
              dialogContext,
              [email.text.trim(), password.text],
            ),
            child: const Text('دخول'),
          ),
        ],
      ),
    );

    if (credentials == null) {
      email.dispose();
      password.dispose();
      return;
    }

    try {
      await supabase.auth.signInWithPassword(
        email: credentials[0],
        password: credentials[1],
      );

      final profile = await supabase
          .from('profiles')
          .select('role')
          .eq('id', supabase.auth.currentUser!.id)
          .maybeSingle();

      if (profile?['role'] == 'admin') {
        setState(() => admin = true);
        message('تم تسجيل دخول المدير');
      } else {
        await supabase.auth.signOut();
        message('هذا الحساب ليس لديه صلاحية المدير');
      }
    } on AuthException catch (e) {
      message('تعذر تسجيل الدخول: ${e.message}');
    } catch (_) {
      message('حدث خطأ أثناء التحقق من صلاحية المدير');
    } finally {
      email.dispose();
      password.dispose();
    }
  }

  Future<void> logout() async {
    await supabase.auth.signOut();
    if (mounted) setState(() => admin = false);
  }

  Future<void> addSong() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['mp3'],
      withData: false,
    );
    if (result == null || result.files.single.path == null) return;

    final file = File(result.files.single.path!);
    final titleController = TextEditingController(
      text: result.files.single.name.replaceAll(
        RegExp(r'\.mp3$', caseSensitive: false),
        '',
      ),
    );
    String selectedCategory = categories.first;

    final details = await showDialog<List<String>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, updateDialog) => AlertDialog(
          title: const Text('بيانات الأغنية'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleController,
                decoration: const InputDecoration(labelText: 'اسم الأغنية'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: selectedCategory,
                decoration: const InputDecoration(labelText: 'التصنيف'),
                items: categories
                    .map((item) => DropdownMenuItem(
                          value: item,
                          child: Text(item),
                        ))
                    .toList(),
                onChanged: (value) => updateDialog(
                  () => selectedCategory = value ?? categories.first,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(
                dialogContext,
                [titleController.text.trim(), selectedCategory],
              ),
              child: const Text('رفع الأغنية'),
            ),
          ],
        ),
      ),
    );

    if (details == null || details[0].isEmpty) {
      titleController.dispose();
      return;
    }

    setState(() => busy = true);
    try {
      final storagePath =
          '${DateTime.now().microsecondsSinceEpoch}_${result.files.single.name.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_')}';

      await supabase.storage.from('songs').upload(
            storagePath,
            file,
            fileOptions: const FileOptions(
              contentType: 'audio/mpeg',
              upsert: false,
            ),
          );

      await supabase.from('songs').insert({
        'title': details[0],
        'artist': 'عبد الخالق الحويدري',
        'category': details[1],
        'file_path': storagePath,
      });

      await loadSongs();
      message('تم رفع الأغنية وإضافتها للمكتبة');
    } catch (e) {
      message('تعذر رفع الأغنية. تأكد من صلاحيات التخزين وقاعدة البيانات.');
    } finally {
      titleController.dispose();
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> deleteSong(Song song) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('حذف الأغنية'),
        content: Text('هل تريد حذف "${song.title}" نهائياً؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      await supabase.storage.from('songs').remove([song.filePath]);
      await supabase.from('songs').delete().eq('id', song.id);
      await loadSongs();
      message('تم حذف الأغنية');
    } catch (_) {
      message('تعذر حذف الأغنية. تحقق من صلاحيات المدير.');
    }
  }

  Future<void> play(Song song) async {
    try {
      await player.setUrl(song.url);
      await player.play();
    } catch (_) {
      message('تعذر تشغيل الأغنية. تحقق من أن ملفها موجود في التخزين.');
    }
  }

  @override
  void dispose() {
    player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final visibleSongs = songs
        .where((song) => category == 'الكل' || song.category == category)
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('عبد الخالق الحويدري'),
        actions: [
          IconButton(
            tooltip: admin ? 'تسجيل الخروج' : 'دخول المدير',
            onPressed: admin ? logout : login,
            icon: Icon(admin ? Icons.lock_open : Icons.admin_panel_settings),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: loadSongs,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Image.asset(
                'assets/logo.jpg',
                height: 190,
                fit: BoxFit.contain,
              ),
            ),
            const SizedBox(height: 12),
            const Center(
              child: Text(
                'المكتبة الفنية',
                style: TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.bold,
                  color: Color(0xffffd56a),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: ['الكل', ...categories]
                  .map((item) => ChoiceChip(
                        label: Text(item),
                        selected: category == item,
                        onSelected: (_) => setState(() => category = item),
                      ))
                  .toList(),
            ),
            const SizedBox(height: 12),
            if (admin)
              FilledButton.icon(
                onPressed: busy ? null : addSong,
                icon: const Icon(Icons.add),
                label: Text(busy ? 'جارٍ الرفع...' : 'إضافة أغنية MP3'),
              ),
            if (loading)
              const Padding(
                padding: EdgeInsets.all(30),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (visibleSongs.isEmpty)
              const Padding(
                padding: EdgeInsets.all(28),
                child: Center(child: Text('لا توجد أغاني في هذا التصنيف حالياً.')),
              )
            else
              ...visibleSongs.map(
                (song) => Card(
                  child: ListTile(
                    leading: const Icon(
                      Icons.music_note,
                      color: Color(0xffffd56a),
                    ),
                    title: Text(song.title),
                    subtitle: Text(song.category),
                    trailing: Wrap(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          onPressed: () => play(song),
                          icon: const Icon(Icons.play_arrow),
                        ),
                        if (admin)
                          IconButton(
                            onPressed: () => deleteSong(song),
                            icon: const Icon(Icons.delete_outline),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            const Divider(height: 30),
            const Text('تابع الفنان', textAlign: TextAlign.center),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 18,
              children: [
                TextButton(
                  onPressed: () => message(
                    'YouTube: youtube.com/@abdulkhaleqabuhajam',
                  ),
                  child: const Text('YouTube'),
                ),
                TextButton(
                  onPressed: () => message('Facebook: صفحة الفنان'),
                  child: const Text('Facebook'),
                ),
                TextButton(
                  onPressed: () => message('TikTok: @alasmrabwalhjam'),
                  child: const Text('TikTok'),
                ),
              ],
            ),
            const Text(
              'للحجز والتواصل: 00967779492536 • 00967716810719',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Colors.white70),
            ),
            const SizedBox(height: 16),
            const Text(
              'الأغاني تُحمّل من المكتبة المشتركة عبر الإنترنت.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: Colors.white70),
            ),
          ],
        ),
      ),
      bottomNavigationBar: StreamBuilder<PlayerState>(
        stream: player.playerStateStream,
        builder: (context, snapshot) {
          if (snapshot.data?.playing != true) {
            return const SizedBox.shrink();
          }
          return SafeArea(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('يتم تشغيل أغنية'),
                IconButton(
                  onPressed: player.pause,
                  icon: const Icon(Icons.pause),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

