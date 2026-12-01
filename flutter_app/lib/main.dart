import 'dart:io';
import 'dart:math';
import 'dart:ui';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const App());

const kAccent = Color(0xFFE5254B);

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'مشغّل الموسيقى',
        theme: ThemeData(
          useMaterial3: true,
          brightness: Brightness.dark,
          colorScheme: ColorScheme.fromSeed(seedColor: kAccent, brightness: Brightness.dark),
          scaffoldBackgroundColor: const Color(0xFF16161A),
        ),
        builder: (c, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
        home: const PlayerPage(),
      );
}

String title(String p) {
  final n = p.split(Platform.pathSeparator).last;
  final d = n.lastIndexOf('.');
  return d > 0 ? n.substring(0, d) : n;
}

String ext(String p) {
  final d = p.lastIndexOf('.');
  return d > 0 ? p.substring(d + 1).toUpperCase() : 'AUDIO';
}

Color hueOf(String p) {
  final h = p.codeUnits.fold<int>(7, (a, b) => (a * 31 + b) & 0xFFFFFF) % 360;
  return HSVColor.fromAHSV(1, h.toDouble(), 0.65, 0.85).toColor();
}

String fmt(Duration d) {
  final m = d.inMinutes;
  final s = (d.inSeconds % 60).toString().padLeft(2, '0');
  return '$m:$s';
}

class PlayerPage extends StatefulWidget {
  const PlayerPage({super.key});

  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> {
  final player = AudioPlayer();
  final rnd = Random();
  SharedPreferences? prefs;
  List<String> paths = [];
  Set<String> favs = {};
  int cur = -1;
  int tab = 0;
  int repeat = 0; // 0 إيقاف، 1 الكل، 2 مقطع واحد
  bool shuffle = false;
  bool onlyFav = false;
  bool loading = false;
  double vol = 1;
  double? drag;

  @override
  void initState() {
    super.initState();
    _init();
    player.playerStateStream.listen((s) {
      if (s.processingState == ProcessingState.completed) _ended();
    });
  }

  Future<void> _init() async {
    final p = await SharedPreferences.getInstance();
    prefs = p;
    setState(() {
      paths = (p.getStringList('paths') ?? []).where((f) => File(f).existsSync()).toList();
      favs = (p.getStringList('favs') ?? []).toSet();
    });
  }

  void _save() {
    prefs?.setStringList('paths', paths);
    prefs?.setStringList('favs', favs.toList());
  }

  void _msg(String t) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(t)));
  }

  Future<void> _add() async {
    try {
      final r = await FilePicker.platform.pickFiles(type: FileType.audio, allowMultiple: true);
      if (r == null) return;
      var added = 0;
      for (final f in r.files) {
        final p = f.path;
        if (p != null && !paths.contains(p)) {
          paths.add(p);
          added++;
        }
      }
      setState(() {});
      _save();
      _msg(added == 0 ? 'لم تتم إضافة ملفات جديدة' : 'تمت إضافة $added مقطع');
    } catch (e) {
      _msg('تعذّر اختيار الملفات');
    }
  }

  Future<void> _open(int i) async {
    if (i < 0 || i >= paths.length) return;
    setState(() {
      cur = i;
      loading = true;
      drag = null;
    });
    try {
      await player.setFilePath(paths[i]);
      player.play();
    } catch (e) {
      _msg('تعذّر تشغيل هذا الملف');
    }
    if (mounted) setState(() => loading = false);
  }

  void _toggle() {
    if (paths.isEmpty) return _add();
    if (cur < 0) return _open(0);
    player.playing ? player.pause() : player.play();
  }

  void _next() {
    if (paths.isEmpty) return;
    if (shuffle && paths.length > 1) {
      var n = cur;
      while (n == cur) {
        n = rnd.nextInt(paths.length);
      }
      _open(n);
    } else {
      _open(cur < 0 ? 0 : (cur + 1) % paths.length);
    }
  }

  void _prev() {
    if (paths.isEmpty) return;
    if (player.position > const Duration(seconds: 3)) {
      player.seek(Duration.zero);
    } else {
      _open(cur <= 0 ? paths.length - 1 : cur - 1);
    }
  }

  void _ended() {
    if (repeat == 2) {
      player.seek(Duration.zero);
      player.play();
    } else if (!shuffle && repeat == 0 && cur == paths.length - 1) {
      player.pause();
      player.seek(Duration.zero);
    } else {
      _next();
    }
  }

  void _remove(int i) {
    final p = paths[i];
    setState(() {
      paths.removeAt(i);
      favs.remove(p);
      if (i == cur) {
        cur = -1;
        player.stop();
      } else if (i < cur) {
        cur--;
      }
    });
    _save();
  }

  void _fav(String p) {
    setState(() => favs.contains(p) ? favs.remove(p) : favs.add(p));
    _save();
  }

  @override
  void dispose() {
    player.dispose();
    super.dispose();
  }

  Widget _glass({required Widget child, double r = 28, EdgeInsets? pad}) => ClipRRect(
        borderRadius: BorderRadius.circular(r),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            padding: pad ?? const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.07),
              borderRadius: BorderRadius.circular(r),
              border: Border.all(color: Colors.white.withOpacity(0.12)),
            ),
            child: child,
          ),
        ),
      );

  Widget _art(String? p, {double radius = 28, double icon = 90}) {
    final c = p == null ? const Color(0xFF444450) : hueOf(p);
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [c, Color.lerp(c, Colors.black, 0.65)!],
        ),
        boxShadow: [BoxShadow(color: c.withOpacity(0.35), blurRadius: 40, offset: const Offset(0, 16))],
      ),
      child: Center(child: Icon(Icons.music_note_rounded, size: icon, color: Colors.white.withOpacity(0.9))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = cur >= 0 && cur < paths.length ? paths[cur] : null;
    final bg = p == null ? const Color(0xFF2A2A33) : hueOf(p);
    return Scaffold(
      body: AnimatedContainer(
        duration: const Duration(milliseconds: 500),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.lerp(bg, Colors.black, 0.55)!, const Color(0xFF111114)],
          ),
        ),
        child: SafeArea(child: tab == 0 ? _playerView(p) : _libraryView()),
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: const Color(0xFF111114),
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.album_outlined), selectedIcon: Icon(Icons.album), label: 'التشغيل'),
          NavigationDestination(icon: Icon(Icons.queue_music_outlined), selectedIcon: Icon(Icons.queue_music), label: 'المكتبة'),
        ],
      ),
    );
  }

  Widget _playerView(String? p) {
    if (paths.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(width: 180, height: 180, child: _art(null)),
            const SizedBox(height: 28),
            const Text('لا توجد أغانٍ بعد', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            const Text('أضف ملفات صوتية من جهازك لتبدأ الاستماع', textAlign: TextAlign.center, style: TextStyle(color: Colors.white60)),
            const SizedBox(height: 24),
            FilledButton.icon(onPressed: _add, icon: const Icon(Icons.add), label: const Text('إضافة أغانٍ')),
          ]),
        ),
      );
    }
    final isFav = p != null && favs.contains(p);
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 12, 22, 8),
      child: Column(children: [
        Expanded(
          child: Center(
            child: AspectRatio(
              aspectRatio: 1,
              child: StreamBuilder<bool>(
                stream: player.playingStream,
                builder: (_, s) => AnimatedScale(
                  scale: (s.data ?? false) ? 1 : 0.88,
                  duration: const Duration(milliseconds: 350),
                  curve: Curves.easeOutBack,
                  child: _art(p),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p == null ? 'اختر أغنية' : title(p),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 2),
              Text(p == null ? 'من المكتبة' : 'ملف ${ext(p)} • ${cur + 1} من ${paths.length}',
                  style: const TextStyle(color: Colors.white60)),
            ]),
          ),
          IconButton.filledTonal(
            onPressed: p == null ? null : () => _fav(p),
            icon: Icon(isFav ? Icons.favorite : Icons.favorite_border, color: isFav ? kAccent : null),
          ),
        ]),
        const SizedBox(height: 14),
        _glass(
          child: Column(children: [
            _seek(),
            const SizedBox(height: 4),
            Directionality(textDirection: TextDirection.ltr, child: _controls()),
            const SizedBox(height: 8),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Row(children: [
                Icon(vol == 0 ? Icons.volume_off : Icons.volume_mute, size: 20, color: Colors.white60),
                Expanded(
                  child: Slider(
                    value: vol,
                    onChanged: (v) {
                      setState(() => vol = v);
                      player.setVolume(v);
                    },
                  ),
                ),
                const Icon(Icons.volume_up, size: 20, color: Colors.white60),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _seek() => StreamBuilder<Duration?>(
        stream: player.durationStream,
        builder: (_, ds) {
          final total = ds.data ?? Duration.zero;
          return StreamBuilder<Duration>(
            stream: player.positionStream,
            builder: (_, ps) {
              final max = total.inMilliseconds.toDouble();
              final pos = (drag ?? (ps.data ?? Duration.zero).inMilliseconds.toDouble()).clamp(0.0, max > 0 ? max : 1.0);
              return Directionality(
                textDirection: TextDirection.ltr,
                child: Column(children: [
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(trackHeight: 4, thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6)),
                    child: Slider(
                      value: pos,
                      max: max > 0 ? max : 1,
                      onChanged: max > 0 ? (v) => setState(() => drag = v) : null,
                      onChangeEnd: (v) {
                        player.seek(Duration(milliseconds: v.toInt()));
                        setState(() => drag = null);
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      Text(fmt(Duration(milliseconds: pos.toInt())), style: const TextStyle(fontSize: 12, color: Colors.white60)),
                      Text(fmt(total), style: const TextStyle(fontSize: 12, color: Colors.white60)),
                    ]),
                  ),
                ]),
              );
            },
          );
        },
      );

  Widget _controls() => Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        IconButton(
          onPressed: () => setState(() => shuffle = !shuffle),
          icon: Icon(Icons.shuffle, color: shuffle ? kAccent : Colors.white54),
        ),
        IconButton(iconSize: 36, onPressed: _prev, icon: const Icon(Icons.skip_previous_rounded)),
        StreamBuilder<PlayerState>(
          stream: player.playerStateStream,
          builder: (_, s) {
            final playing = s.data?.playing ?? false;
            return GestureDetector(
              onTap: _toggle,
              child: Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(colors: [Color(0xFFFF4D6D), kAccent], begin: Alignment.topLeft, end: Alignment.bottomRight),
                  boxShadow: [BoxShadow(color: kAccent.withOpacity(0.5), blurRadius: 22)],
                ),
                child: loading
                    ? const Padding(padding: EdgeInsets.all(22), child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white))
                    : Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 40, color: Colors.white),
              ),
            );
          },
        ),
        IconButton(iconSize: 36, onPressed: _next, icon: const Icon(Icons.skip_next_rounded)),
        IconButton(
          onPressed: () => setState(() => repeat = (repeat + 1) % 3),
          icon: Icon(repeat == 2 ? Icons.repeat_one : Icons.repeat, color: repeat == 0 ? Colors.white54 : kAccent),
        ),
      ]);

  Widget _libraryView() {
    final idx = [for (var i = 0; i < paths.length; i++) if (!onlyFav || favs.contains(paths[i])) i];
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('المكتبة', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
              Text('${paths.length} مقطع • ${favs.length} مفضلة', style: const TextStyle(color: Colors.white60)),
            ]),
          ),
          IconButton.filledTonal(
            tooltip: 'المفضلة فقط',
            onPressed: () => setState(() => onlyFav = !onlyFav),
            icon: Icon(onlyFav ? Icons.favorite : Icons.favorite_border, color: onlyFav ? kAccent : null),
          ),
          const SizedBox(width: 6),
          IconButton.filled(tooltip: 'إضافة', onPressed: _add, icon: const Icon(Icons.add)),
        ]),
      ),
      Expanded(
        child: idx.isEmpty
            ? Center(
                child: Text(onlyFav ? 'لا توجد مقاطع مفضلة' : 'المكتبة فارغة، اضغط + لإضافة أغانٍ',
                    style: const TextStyle(color: Colors.white60)))
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                itemCount: idx.length,
                itemBuilder: (_, k) {
                  final i = idx[k];
                  final p = paths[i];
                  final active = i == cur;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Dismissible(
                      key: ValueKey(p),
                      background: Container(
                        decoration: BoxDecoration(color: Colors.red.shade900, borderRadius: BorderRadius.circular(20)),
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: const Icon(Icons.delete),
                      ),
                      secondaryBackground: Container(
                        decoration: BoxDecoration(color: Colors.red.shade900, borderRadius: BorderRadius.circular(20)),
                        alignment: Alignment.centerLeft,
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: const Icon(Icons.delete),
                      ),
                      onDismissed: (_) => _remove(i),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () {
                          _open(i);
                          setState(() => tab = 0);
                        },
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: active ? kAccent.withOpacity(0.18) : Colors.white.withOpacity(0.06),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: active ? kAccent.withOpacity(0.6) : Colors.white10),
                          ),
                          child: Row(children: [
                            SizedBox(width: 52, height: 52, child: _art(p, radius: 14, icon: 26)),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(title(p), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                                Text(ext(p), style: const TextStyle(fontSize: 12, color: Colors.white54)),
                              ]),
                            ),
                            IconButton(
                              onPressed: () => _fav(p),
                              icon: Icon(favs.contains(p) ? Icons.favorite : Icons.favorite_border, color: favs.contains(p) ? kAccent : Colors.white54),
                            ),
                          ]),
                        ),
                      ),
                    ),
                  );
                },
              ),
      ),
    ]);
  }
}
