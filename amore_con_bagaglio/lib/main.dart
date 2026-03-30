import 'dart:async';
import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:image_picker/image_picker.dart';

import 'auth_gate.dart';
import 'films_page.dart';
import 'firebase_options.dart';
import 'gallery_constants.dart' show kGalleryBoxName, kSettingsBoxName;
import 'meetings_prefs.dart';
import 'pair_local_prefs.dart';
import 'pair_sync.dart';
import 'persisted_gallery.dart';
import 'position_page.dart';
import 'prepare_gallery.dart';
import 'report_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Hive.initFlutter();
  await Hive.openBox<dynamic>(kSettingsBoxName);
  if (kIsWeb) {
    await Hive.openBox<dynamic>(kGalleryBoxName);
  }
  var useFirebaseCloud = false;
  if (!kIsWeb) {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    useFirebaseCloud = true;
  }
  runApp(MyApp(useFirebaseCloud: useFirebaseCloud));
}

enum AppSection { home, films, position, together, report }

class MyApp extends StatelessWidget {
  const MyApp({
    super.key,
    this.testBypassAuth = false,
    this.useFirebaseCloud = true,
  });

  final bool testBypassAuth;
  final bool useFirebaseCloud;

  @override
  Widget build(BuildContext context) {
    const rose = Color(0xFFFCE4EC);
    const roseDeep = Color(0xFFAD1457);

    final Widget home;
    if (testBypassAuth) {
      home = const MainShell(
        enablePairCloudSync: false,
        showCloudLogout: false,
      );
    } else if (!useFirebaseCloud) {
      home = const MainShell(
        enablePairCloudSync: false,
        showCloudLogout: false,
      );
    } else {
      home = const AuthGate(
        pairedHome: MainShell(),
      );
    }

    return MaterialApp(
      title: 'Amore con bagaglio',
      locale: const Locale('it', 'IT'),
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const <Locale>[
        Locale('it', 'IT'),
      ],
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.pink,
          brightness: Brightness.light,
          primary: roseDeep,
          surface: rose,
        ),
        scaffoldBackgroundColor: rose,
        appBarTheme: const AppBarTheme(
          backgroundColor: roseDeep,
          foregroundColor: Colors.white,
          elevation: 0,
        ),
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: roseDeep,
          foregroundColor: Colors.white,
        ),
        useMaterial3: true,
      ),
      home: home,
    );
  }
}

class MainShell extends StatefulWidget {
  const MainShell({
    super.key,
    this.enablePairCloudSync = true,
    this.showCloudLogout = true,
  });

  final bool enablePairCloudSync;
  final bool showCloudLogout;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  AppSection _section = AppSection.home;
  final ImagePicker _picker = ImagePicker();
  final List<Uint8List> _images = [];
  DateTime? _meetingFrom;
  DateTime? _meetingTo;
  Timer? _homeTimer;

  @override
  void initState() {
    super.initState();
    _reloadPersistedGallery();
    _reloadMeetingWindow();
    _syncHomeTimer();
    if (widget.enablePairCloudSync) {
      PairSync.instance.startListening();
    }
    PairSync.instance.addListener(_onPairRemote);
  }

  @override
  void dispose() {
    PairSync.instance.removeListener(_onPairRemote);
    if (widget.enablePairCloudSync) {
      PairSync.instance.stopListening();
    }
    _homeTimer?.cancel();
    super.dispose();
  }

  void _onPairRemote() {
    if (!mounted) {
      return;
    }
    _reloadMeetingWindow();
    setState(() {});
  }

  void _syncHomeTimer() {
    _homeTimer?.cancel();
    _homeTimer = null;
    if (_section != AppSection.home) {
      return;
    }
    _homeTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _tickHomeClock();
    });
  }

  void _tickHomeClock() {
    if (!mounted) {
      return;
    }
    setState(() {});
  }

  Future<void> _reloadMeetingWindow() async {
    final ({DateTime? from, DateTime? to}) r = await loadMeetingWindow();
    if (mounted) {
      setState(() {
        _meetingFrom = r.from;
        _meetingTo = r.to;
      });
    }
  }

  String _dateTimeIt(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)}/${d.year} ${two(d.hour)}:${two(d.minute)}';
  }

  String _countdownToMeeting(DateTime target) {
    final Duration d = target.difference(DateTime.now());
    if (d.isNegative) {
      return '';
    }
    final int days = d.inDays;
    final int hours = d.inHours.remainder(24);
    final int minutes = d.inMinutes.remainder(60);
    final int seconds = d.inSeconds.remainder(60);
    if (days > 0) {
      return '$days giorni, $hours ore, $minutes min, $seconds sec';
    }
    if (hours > 0) {
      return '$hours ore, $minutes min, $seconds sec';
    }
    if (minutes > 0) {
      return '$minutes min, $seconds sec';
    }
    return '$seconds secondi';
  }

  String _meetingRangeLine() {
    final DateTime? a = _meetingFrom;
    final DateTime? b = _meetingTo;
    if (a == null) {
      return '';
    }
    if (b == null) {
      return 'Dal ${_dateTimeIt(a)} — fine da impostare';
    }
    return 'Dal ${_dateTimeIt(a)} al ${_dateTimeIt(b)}';
  }

  Future<void> _openMeetingCalendar() async {
    if (_meetingFrom == null) {
      await _pickMeetingStartOnly();
    } else if (_meetingTo == null) {
      await _pickMeetingEndOnly();
    }
  }

  Future<void> _pickMeetingStartOnly() async {
    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);
    final DateTime firstInitial = _meetingFrom ?? today;

    final DateTime? pickedDate = await showDatePicker(
      context: context,
      initialDate: firstInitial,
      firstDate: DateTime(1950),
      lastDate: DateTime(now.year + 2, 12, 31),
      locale: const Locale('it', 'IT'),
      helpText: 'Giorno di inizio',
    );
    if (!mounted || pickedDate == null) {
      return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 120));
    if (!mounted) {
      return;
    }

    final TimeOfDay timeInitial =
        TimeOfDay.fromDateTime(_meetingFrom ?? now);
    final TimeOfDay? pickedTime = await showTimePicker(
      context: context,
      initialTime: timeInitial,
      helpText: 'Ora di inizio',
    );
    if (!mounted || pickedTime == null) {
      return;
    }

    final DateTime from = DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
      pickedTime.hour,
      pickedTime.minute,
    );

    try {
      await saveMeetingStart(from);
      await PairSync.instance.pushMeetingWindow();
    } catch (_) {
      if (mounted) {
        _showMessage(
          'Non riesco a salvare. Prova da app o altro browser.',
        );
      }
      return;
    }
    if (mounted) {
      setState(() {
        _meetingFrom = from;
        _meetingTo = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Inizio salvato — imposta la fine quando vuoi')),
      );
    }
  }

  Future<void> _pickMeetingEndOnly() async {
    final DateTime? from = _meetingFrom;
    if (from == null) {
      return;
    }
    final DateTime now = DateTime.now();
    final DateTime fromDay = DateTime(from.year, from.month, from.day);
    DateTime endInitial = fromDay;
    if (_meetingTo != null) {
      final DateTime t = _meetingTo!;
      if (!t.isBefore(fromDay)) {
        endInitial = DateTime(t.year, t.month, t.day);
      }
    } else {
      final DateTime today = DateTime(now.year, now.month, now.day);
      if (!today.isBefore(fromDay)) {
        endInitial = today;
      }
    }

    final DateTime? pickedDate = await showDatePicker(
      context: context,
      initialDate: endInitial.isBefore(fromDay) ? fromDay : endInitial,
      firstDate: fromDay,
      lastDate: DateTime(now.year + 2, 12, 31),
      locale: const Locale('it', 'IT'),
      helpText: 'Giorno di fine',
    );
    if (!mounted || pickedDate == null) {
      return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 120));
    if (!mounted) {
      return;
    }

    final TimeOfDay timeInitial = TimeOfDay.fromDateTime(_meetingTo ?? from);
    final TimeOfDay? pickedTime = await showTimePicker(
      context: context,
      initialTime: timeInitial,
      helpText: 'Ora di fine',
    );
    if (!mounted || pickedTime == null) {
      return;
    }

    final DateTime to = DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
      pickedTime.hour,
      pickedTime.minute,
    );
    if (!to.isAfter(from)) {
      if (mounted) {
        _showMessage('La fine deve essere dopo l\'inizio (data e ora).');
      }
      return;
    }

    try {
      await saveMeetingEnd(to);
      await PairSync.instance.pushMeetingWindow();
    } catch (_) {
      if (mounted) {
        _showMessage(
          'Non riesco a salvare. Prova da app o altro browser.',
        );
      }
      return;
    }
    if (mounted) {
      setState(() {
        _meetingTo = to;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Fine salvata')),
      );
    }
  }

  Future<void> _clearMeetingWindow() async {
    try {
      await clearMeetingWindow();
      await PairSync.instance.pushMeetingWindow();
    } catch (_) {
      if (mounted) {
        _showMessage('Non riesco a cancellare. Riprova.');
      }
      return;
    }
    if (mounted) {
      setState(() {
        _meetingFrom = null;
        _meetingTo = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Periodo cancellato')),
      );
    }
  }

  Widget _buildHomeTopCard() {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final DateTime now = DateTime.now();
    final DateTime? mf = _meetingFrom;
    final DateTime? mt = _meetingTo;
    final bool hasStart = mf != null;
    final bool hasEnd = mt != null;

    bool beforeFromFull = false;
    bool afterToFull = false;
    bool inWindowFull = false;
    if (mf != null && mt != null) {
      beforeFromFull = now.isBefore(mf);
      afterToFull = now.isAfter(mt);
      inWindowFull = !now.isBefore(mf) && !now.isAfter(mt);
    }

    final bool beforeStartOnly =
        mf != null && mt == null && now.isBefore(mf);

    final Widget calendarButton = Tooltip(
      message: hasStart && !hasEnd
          ? 'Data e ora di fine'
          : 'Data e ora di inizio',
      child: IconButton(
        onPressed: _openMeetingCalendar,
        icon: const Icon(Icons.date_range_outlined),
        color: scheme.primary,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
      ),
    );

    final Widget clearButton = IconButton(
      onPressed: _clearMeetingWindow,
      icon: const Icon(Icons.close),
      color: scheme.primary,
      tooltip: 'Cancella periodo',
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
    );

    late final Widget body;
    if (!hasStart) {
      body = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Text(
              'Quando ci vediamo?',
              style: TextStyle(
                color: scheme.onSurface.withValues(alpha: 0.75),
                fontSize: 13,
              ),
            ),
          ),
          calendarButton,
        ],
      );
    } else if (!hasEnd) {
      body = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (beforeStartOnly) ...<Widget>[
                  Text(
                    _countdownToMeeting(mf),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ] else ...<Widget>[
                  Text(
                    'Periodo senza fine impostata',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Tocca il calendario per data e ora di fine.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onSurface.withValues(alpha: 0.75),
                        ),
                  ),
                ],
                Text(
                  _meetingRangeLine(),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurface.withValues(alpha: 0.7),
                      ),
                ),
              ],
            ),
          ),
          calendarButton,
          clearButton,
        ],
      );
    } else if (beforeFromFull) {
      body = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  _countdownToMeeting(mf),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.bold,
                      ),
                ),
                Text(
                  _meetingRangeLine(),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurface.withValues(alpha: 0.7),
                      ),
                ),
              ],
            ),
          ),
          clearButton,
        ],
      );
    } else if (inWindowFull) {
      body = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  'Periodo incontro in corso',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  _meetingRangeLine(),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurface.withValues(alpha: 0.75),
                      ),
                ),
              ],
            ),
          ),
          clearButton,
        ],
      );
    } else if (afterToFull) {
      body = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Text(
              'Periodo incontro concluso. Cancella per impostarne uno nuovo.',
              style: TextStyle(
                color: scheme.onSurface.withValues(alpha: 0.75),
                fontSize: 13,
              ),
            ),
          ),
          clearButton,
        ],
      );
    } else {
      body = Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: <Widget>[clearButton],
      );
    }

    return Material(
      color: scheme.primary.withValues(alpha: 0.12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 8, 10),
        child: body,
      ),
    );
  }

  Future<void> _reloadPersistedGallery() async {
    final List<Uint8List> loaded = await loadPersistedGallery();
    if (!mounted) return;
    setState(() {
      _images
        ..clear()
        ..addAll(loaded);
    });
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text)),
    );
  }

  Future<void> _addImages() async {
    await prepareGalleryForPicker();
    if (!mounted) return;
    List<XFile> files = <XFile>[];
    try {
      files = await _picker.pickMultiImage(imageQuality: 85);
    } catch (e) {
      try {
        final XFile? one = await _picker.pickImage(
          source: ImageSource.gallery,
          imageQuality: 85,
        );
        if (one != null) {
          files = <XFile>[one];
        }
      } catch (_) {
        _showMessage('Non riesco ad aprire la galleria. Controlla i permessi foto nelle impostazioni.');
        return;
      }
    }
    if (!mounted) return;
    if (files.isEmpty) return;
    for (final XFile file in files) {
      final Uint8List bytes = await file.readAsBytes();
      try {
        await persistGalleryImage(bytes);
      } catch (e) {
        _showMessage('Non riesco a salvare la foto sul dispositivo.');
        return;
      }
      if (!mounted) return;
      setState(() => _images.add(bytes));
    }
  }

  void _selectSection(AppSection section) {
    Navigator.of(context).pop();
    setState(() => _section = section);
    _syncHomeTimer();
  }

  String _appBarTitle() {
    switch (_section) {
      case AppSection.home:
        return 'Amore con bagaglio';
      case AppSection.films:
        return 'Film da vedere';
      case AppSection.position:
        return 'Posizione';
      case AppSection.together:
        return 'Cose da fare insieme';
      case AppSection.report:
        return 'Report';
    }
  }

  Widget _buildHomeBody() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _buildHomeTopCard(),
        SizedBox(
          height: 200,
          child: _images.isEmpty
              ? const SizedBox.expand()
              : ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.all(12),
                  itemCount: _images.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (context, index) {
                    return ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: Image.memory(
                          _images[index],
                          fit: BoxFit.cover,
                        ),
                      ),
                    );
                  },
                ),
        ),
        const Expanded(child: SizedBox.shrink()),
      ],
    );
  }

  Widget _buildBody() {
    switch (_section) {
      case AppSection.home:
        return _buildHomeBody();
      case AppSection.films:
        return const FilmsPage();
      case AppSection.position:
        return const PositionPage();
      case AppSection.together:
        return const _SectionPlaceholder(
          icon: Icons.favorite_outline,
          label: 'Cose da fare insieme',
        );
      case AppSection.report:
        return const ReportPage();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_appBarTitle()),
      ),
      drawer: Drawer(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: [
              ListTile(
                leading: const Icon(Icons.home_outlined),
                title: const Text('Inizio'),
                selected: _section == AppSection.home,
                onTap: () => _selectSection(AppSection.home),
              ),
              ListTile(
                leading: const Icon(Icons.movie_outlined),
                title: const Text('Film da vedere'),
                selected: _section == AppSection.films,
                onTap: () => _selectSection(AppSection.films),
              ),
              ListTile(
                leading: const Icon(Icons.place_outlined),
                title: const Text('Posizione'),
                selected: _section == AppSection.position,
                onTap: () => _selectSection(AppSection.position),
              ),
              ListTile(
                leading: const Icon(Icons.favorite_outline),
                title: const Text('Cose da fare insieme'),
                selected: _section == AppSection.together,
                onTap: () => _selectSection(AppSection.together),
              ),
              ListTile(
                leading: const Icon(Icons.assessment_outlined),
                title: const Text('Report'),
                selected: _section == AppSection.report,
                onTap: () => _selectSection(AppSection.report),
              ),
              if (widget.showCloudLogout)
                ListTile(
                  leading: const Icon(Icons.logout),
                  title: const Text('Esci'),
                  onTap: () async {
                    Navigator.of(context).pop();
                    await PairSync.instance.stopListening();
                    await clearPairDocId();
                    await FirebaseAuth.instance.signOut();
                  },
                ),
            ],
          ),
        ),
      ),
      body: _buildBody(),
      floatingActionButton: _section == AppSection.home
          ? FloatingActionButton(
              onPressed: _addImages,
              child: const Icon(Icons.add_photo_alternate_outlined),
            )
          : null,
    );
  }
}

class _SectionPlaceholder extends StatelessWidget {
  const _SectionPlaceholder({
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 64, color: scheme.primary.withValues(alpha: 0.6)),
          const SizedBox(height: 16),
          Text(
            label,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: scheme.primary,
                ),
          ),
        ],
      ),
    );
  }
}
