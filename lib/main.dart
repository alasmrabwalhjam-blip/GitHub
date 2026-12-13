
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

const supabaseUrl = 'https://ohyormdjtxgmwmflmadz.supabase.co';
const supabasePublishableKey =
    'sb_publishable_NrjtyigX7JtljW2xHyTTng_wj8SGMON';

const artistImage =
    'https://raw.githubusercontent.com/alasmrabwalhjam-blip/GitHub/main/artist.jpg';
const logoImage =
    'https://raw.githubusercontent.com/alasmrabwalhjam-blip/GitHub/main/logo.jpg';

const youtubeUrl =
    'https://youtube.com/@abdulkhaleqabuhajam?si=7iqbfkZ-wfkcULHO';
const facebookUrl =
    'https://www.facebook.com/share/1HKGLsCQm7/';
const tiktokUrl =
    'https://www.tiktok.com/@alasmrabwalhjam?_r=1&_t=ZS-9CAxKC0gcqr';

const gold = Color(0xFFD4AF37);
const dark = Color(0xFF101010);
const cardColor = Color(0xFF1D1D1D);

final supabase = Supabase.instance.client;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: supabaseUrl,
    anonKey: supabasePublishableKey,
  );

  runApp(const MusicApp());
}

class MusicApp extends StatelessWidget {
  const MusicApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'أغاني عبد الخالق الحويدري',
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: dark,
        colorScheme: const ColorScheme.dark(
          primary: gold,
          secondary: gold,
          surface: cardColor,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: dark,
          foregroundColor: gold,
          centerTitle: true,
        ),
        fontFamily: 'Arial',
        useMaterial3: true,
      ),
      home: const Directionality(
        textDirection: TextDirection.rtl,
        child: HomePage(),
      ),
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
  final TextEditingController searchController =
      TextEditingController();

  List<Map<String, dynamic>> songs = [];

  bool loading = true;
  bool isAdmin = false;
  String category = 'الكل';
  String searchText = '';

  final List<String> categories = [
    'الكل',
    'جديد',
    'قديم',
    'جلسات',
    'زوامل',
  ];

  @override
  void initState() {
    super.initState();
    loadSongs();
  }

  @override
  void dispose() {
    player.dispose();
    searchController.dispose();
    super.dispose();
  }

  void showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: cardColor,
      ),
    );
  }

  Future<void> openSocial(String url) async {
    try {
      final uri = Uri.parse(url);
      final opened = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );

      if (!opened) {
        showMessage('تعذر فتح الرابط');
      }
    } catch (e) {
      showMessage('تعذر فتح الرابط');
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
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: cardColor,
          title: const Text(
            'دخول المدير',
            style: TextStyle(color: gold),
          ),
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
              onPressed: () =>
                  Navigator.pop(dialogContext, false),
              child: const Text('إلغاء'),
            ),
            ElevatedButton(
              onPressed: () async {
                try {
                  await supabase.auth.signInWithPassword(
                    email: emailController.text.trim(),
                    password: passwordController.text,
                  );

                  final user = supabase.auth.currentUser;

                  if (user == null) {
                    showMessage('لم يتم العثور على الحساب');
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
                    showMessage('هذا الحساب ليس مديراً');
                  }
                } catch (e) {
                  showMessage('تعذر تسجيل الدخول: $e');
                }
              },
              child: const Text('دخول'),
            ),
          ],
        );
      },
    );

    emailController.dispose();
    passwordController.dispose();

    if (!mounted) return;

    if (result == true) {
      setState(() => isAdmin = true);
      showMessage('مرحباً بك أيها المدير');
    }
  }

  Future<void> logoutAdmin() async {
    await supabase.auth.signOut();

    if (!mounted) return;

    setState(() => isAdmin = false);
    showMessage('تم تسجيل الخروج');
  }

  Future<void> addSong() async {
    final titleController = TextEditingController();
    final artistController = TextEditingController(
      text: 'عبد الخالق الحويدري',
    );

    String selectedCategory = 'جديد';

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: cardColor,
              title: const Text(
                'إضافة أغنية جديدة',
                style: TextStyle(color: gold),
              ),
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
                    const SizedBox(height: 15),
                    DropdownButtonFormField<String>(
                      value: selectedCategory,
                      dropdownColor: cardColor,
                      decoration: const InputDecoration(
                        labelText: 'التصنيف',
                      ),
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
                          setDialogState(
                            () => selectedCategory = value,
                          );
                        }
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () =>
                      Navigator.pop(dialogContext, false),
                  child: const Text('إلغاء'),
                ),
                ElevatedButton(
                  onPressed: () =>
                      Navigator.pop(dialogContext, true),
                  child: const Text('اختيار ملف MP3'),
                ),
              ],
            );
          },
        );
      },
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

      await supabase.storage
          .from('songs')
          .upload(fileName, file);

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
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: cardColor,
          title: const Text('حذف الأغنية'),
          content: Text(
            'هل تريد حذف ${song['title']}؟',
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, false),
              child: const Text('إلغاء'),
            ),
            ElevatedButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, true),
              child: const Text('حذف'),
            ),
          ],
        );
      },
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
      borderRadius: BorderRadius.circular(100),
      child: Image.network(
        artistImage,
        width: 145,
        height: 145,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return Container(
            width: 145,
            height: 145,
            color: cardColor,
            child: const Icon(
              Icons.person,
              color: gold,
              size: 75,
            ),
          );
        },
      ),
    );
  }

  Widget socialButton(
    IconData icon,
    String title,
    String url,
  ) {
    return InkWell(
      onTap: () => openSocial(url),
      borderRadius: BorderRadius.circular(15),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 13,
          vertical: 12,
        ),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: gold.withValues(alpha: 0.5),
          ),
        ),
        child: Column(
          children: [
            Icon(icon, color: gold, size: 27),
            const SizedBox(height: 5),
            Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildSongCard(Map<String, dynamic> song) {
    return Card(
      color: cardColor,
      margin: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 5,
      ),
      child: ListTile(
        leading: const CircleAvatar(
          backgroundColor: dark,
          child: Icon(Icons.music_note, color: gold),
        ),
        title: Text(
          song['title'] ?? '',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: Text(
          '${song['artist'] ?? ''} • ${song['category'] ?? ''}',
          style: const TextStyle(color: Colors.white70),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(
                Icons.play_circle_fill,
                color: gold,
                size: 32,
              ),
              onPressed: () => playSong(song),
            ),
            if (isAdmin)
              IconButton(
                icon: const Icon(
                  Icons.delete,
                  color: Colors.redAccent,
                ),
                onPressed: () => deleteSong(song),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filteredSongs = songs.where((song) {
      final matchesCategory = category == 'الكل' ||
          song['category'] == category;

      final title = (song['title'] ?? '')
          .toString()
          .toLowerCase();

      final matchesSearch =
          title.contains(searchText.toLowerCase());

      return matchesCategory && matchesSearch;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'أغاني عبد الخالق الحويدري',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 17,
          ),
        ),
        actions: [
          IconButton(
            onPressed: isAdmin ? logoutAdmin : loginAdmin,
            icon: Icon(
              isAdmin ? Icons.logout : Icons.admin_panel_settings,
              color: gold,
            ),
            tooltip: isAdmin ? 'خروج المدير' : 'دخول المدير',
          ),
        ],
      ),
      floatingActionButton: isAdmin
          ? FloatingActionButton.extended(
              backgroundColor: gold,
              foregroundColor: Colors.black,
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
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Color(0xFF29210C),
                  Color(0xFF101010),
                ],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
              borderRadius: BorderRadius.vertical(
                bottom: Radius.circular(25),
              ),
            ),
            child: Column(
              children: [
                artistPicture(),
                const SizedBox(height: 13),
                const Text(
                  'مرحباً بكم في المكتبة الرسمية',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 7),
                const Text(
                  'عبد الخالق الحويدري',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: gold,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'استمع إلى أجمل الأغاني والجلسات',
                  style: TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    socialButton(
                      Icons.play_circle_fill,
                      'يوتيوب',
                      youtubeUrl,
                    ),
                    const SizedBox(width: 12),
                    socialButton(
                      Icons.facebook,
                      'فيسبوك',
                      facebookUrl,
                    ),
                    const SizedBox(width: 12),
                    socialButton(
                      Icons.music_video,
                      'تيك توك',
                      tiktokUrl,
                    ),
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: searchController,
              onChanged: (value) {
                setState(() => searchText = value);
              },
              decoration: InputDecoration(
                hintText: 'ابحث عن أغنية...',
                prefixIcon: const Icon(
                  Icons.search,
                  color: gold,
                ),
                filled: true,
                fillColor: cardColor,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(15),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: categories.map((item) {
                return Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                  ),
                  child: ChoiceChip(
                    label: Text(item),
                    selected: category == item,
                    selectedColor: gold,
                    backgroundColor: cardColor,
                    labelStyle: TextStyle(
                      color: category == item
                          ? Colors.black
                          : Colors.white,
                    ),
                    onSelected: (_) {
           
