import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import 'backup_page.dart';
import 'editor.dart';
import 'entry.dart';
import 'reminders.dart';
import 'store.dart';

const teal = Color(0xff07584f),
    ink = Color(0xff193a35),
    paper = Color(0xfff6f7f3),
    honey = Color(0xffffc568),
    muted = Color(0xff506c65),
    mint = Color(0xffd9efe7);

void main() =>
    runApp(Ingetin(store: LocalStore(), reminders: DeviceReminders()));

class Ingetin extends StatelessWidget {
  final Store store;
  final Reminders reminders;
  const Ingetin({super.key, required this.store, required this.reminders});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Ingetin',
    debugShowCheckedModeBanner: false,
    locale: const Locale('id'),
    supportedLocales: const [Locale('id')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: teal)
          .copyWith(primary: teal, surface: Colors.white, onSurface: ink),
      scaffoldBackgroundColor: paper,
      appBarTheme: const AppBarThemeData(
        backgroundColor: paper,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(
          fontFamily: 'Roboto',
          fontWeight: FontWeight.w800,
          fontSize: 22,
          color: ink,
        ),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        margin: const EdgeInsets.only(bottom: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: Colors.white,
        indicatorColor: mint,
        height: 70,
      ),
    ),
    home: Planner(store, reminders),
  );
}

class Planner extends StatefulWidget {
  final Store store;
  final Reminders reminders;
  const Planner(this.store, this.reminders, {super.key});
  @override
  State<Planner> createState() => _PlannerState();
}

class _PlannerState extends State<Planner> with WidgetsBindingObserver {
  int tab = 0, day = DateTime.now().weekday, taskFilter = 0;
  String search = '';
  List<Entry> items = [];
  DateTime now = DateTime.now();
  bool loading = true, busy = false, unavailable = false, warning = false;
  late final Timer timer;
  static const tabs = ['Beranda', 'Jadwal', 'Tugas', 'Catatan'];
  static const kinds = [Kind.note, Kind.lesson, Kind.task, Kind.note];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    timer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => setState(() => now = DateTime.now()),
    );
    refresh();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !busy && warning) refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    timer.cancel();
    super.dispose();
  }

  void message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> refresh({
    Future<void> Function()? change,
    bool ask = false,
    String? success,
  }) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await change?.call();
      items = await widget.store.read();
      unavailable = false;
      now = DateTime.now();
      if (success != null) message(success);
      try {
        warning = !await widget.reminders.update(items, ask: ask);
      } catch (_) {
        warning = true;
      }
    } catch (_) {
      unavailable = loading || unavailable;
      message('Data belum dapat diproses. Coba lagi.');
    } finally {
      if (mounted) {
        setState(() {
          loading = false;
          busy = false;
        });
      }
    }
  }

  void select(int index) => setState(() {
    tab = index;
    search = '';
    taskFilter = 0;
    if (tab == 1) day = DateTime.now().weekday;
  });

  Future<void> edit(Kind kind, {Entry? entry, Entry? from}) async {
    final result = await Navigator.push<Entry>(
      context,
      MaterialPageRoute(
        builder: (_) => Editor(
          kind,
          items,
          original: entry,
          initialTitle:
              from?.title.split('\n').first.characters.take(200).toString() ??
              '',
          initialDetail:
              from != null &&
                  (from.title.contains('\n') ||
                      from.title.characters.length > 200)
              ? from.title
              : '',
          initialCourse: from?.course ?? '',
          weekday: day,
        ),
      ),
    );
    if (result == null || !mounted) return;
    if (result.kind == Kind.lesson) day = result.weekday;
    if (from != null) select(2);
    if (result.kind == Kind.task && !result.done) taskFilter = 0;
    await refresh(
      change: () => widget.store.save(result),
      ask: result.remind,
      success: 'Tersimpan di HP.',
    );
  }

  Future<void> backup() async {
    final data = await Navigator.push<List<Entry>>(
      context,
      MaterialPageRoute(builder: (_) => BackupPage(items)),
    );
    if (data != null && mounted) {
      await refresh(
        change: () => widget.store.restore(data),
        ask: true,
        success: 'Backup berhasil dipulihkan.',
      );
    }
  }

  Future<void> menu(Entry e, String key) async {
    switch (key) {
      case 'edit':
        await edit(e.kind, entry: e);
      case 'task':
        await edit(Kind.task, from: e);
      case 'pin':
        await refresh(
          change: () => widget.store.save(e.withFlags(pinned: !e.pinned)),
        );
      case 'delete':
        if (await confirm(context, 'Hapus data ini?', e.title, 'Hapus') &&
            mounted) {
          await refresh(
            change: () => widget.store.remove(e.id),
            success: 'Data dihapus.',
          );
        }
    }
  }

  Widget tile(Entry e) {
    final task = e.kind == Kind.task, note = e.kind == Kind.note;
    final lateTask = task && !e.done && e.due!.isBefore(now);
    final meta = [
      if (task)
        '${lateTask ? "Terlambat • " : ""}${DateFormat('d MMM yyyy, HH.mm', 'id').format(e.due!)}',
      if (e.course.isNotEmpty) e.course,
      if (e.kind == Kind.lesson && e.room.isNotEmpty) e.room,
      if (e.detail.isNotEmpty) e.detail,
    ].join('  ·  ');
    return Card(
      color: note && e.pinned ? const Color(0xffffefd0) : Colors.white,
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(14, 6, 4, 6),
        onTap: () => edit(e.kind, entry: e),
        leading: task
            ? Checkbox(
                value: e.done,
                semanticLabel: 'Selesai, ${e.title}',
                onChanged: (v) => refresh(
                  change: () => widget.store.save(e.withFlags(done: v)),
                  ask: !v! && e.remind,
                ),
              )
            : note
            ? (e.pinned
                  ? const Icon(
                      Icons.push_pin_rounded,
                      color: Color(0xff95600d),
                      size: 19,
                    )
                  : null)
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    clock(e.start),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: teal,
                    ),
                  ),
                  Text(
                    clock(e.end),
                    style: const TextStyle(fontSize: 12, color: muted),
                  ),
                ],
              ),
        title: Text(
          e.title,
          maxLines: note ? 5 : 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontWeight: note ? FontWeight.w500 : FontWeight.bold,
            decoration: e.done ? TextDecoration.lineThrough : null,
          ),
        ),
        subtitle: meta.isEmpty
            ? null
            : Text(
                meta,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  color: lateTask ? const Color(0xffb0321b) : muted,
                ),
              ),
        trailing: PopupMenuButton<String>(
          tooltip: 'Pilihan',
          onSelected: (v) => menu(e, v),
          itemBuilder: (_) => [
            const PopupMenuItem(value: 'edit', child: Text('Edit')),
            if (note) ...[
              PopupMenuItem(
                value: 'pin',
                child: Text(e.pinned ? 'Lepas sematan' : 'Sematkan'),
              ),
              const PopupMenuItem(value: 'task', child: Text('Jadikan tugas')),
            ],
            const PopupMenuItem(value: 'delete', child: Text('Hapus')),
          ],
        ),
      ),
    );
  }

  Widget section(String title, int index) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 4),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
        ),
        TextButton(
          onPressed: () => select(index),
          child: const Text('Lihat semua'),
        ),
      ],
    ),
  );

  Widget empty(IconData icon, String text, String label, Kind kind) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: mint,
            foregroundColor: teal,
            child: Icon(icon),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(text, style: const TextStyle(color: muted)),
                InkWell(
                  onTap: () => edit(kind),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      label,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: teal,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  List<Widget> home(List<Entry> classes, List<Entry> tasks, List<Entry> notes) {
    final open = tasks.where((t) => !t.done).toList();
    final pinned = notes.where((e) => e.pinned);
    final next = classes.firstOrNull;
    final date = next?.nextClass(now);
    final soon = date == null
        ? ''
        : DateUtils.isSameDay(date, now)
        ? 'Hari ini'
        : days[date.weekday - 1];
    return [
      Text(
        DateFormat('EEEE, d MMMM yyyy', 'id').format(now),
        style: const TextStyle(color: muted, fontSize: 15),
      ),
      const SizedBox(height: 16),
      Container(
        decoration: BoxDecoration(
          color: teal,
          borderRadius: BorderRadius.circular(24),
        ),
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'KELAS BERIKUTNYA',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.6,
                      color: Color(0xffc0e7d7),
                    ),
                  ),
                ),
                Icon(
                  next == null ? Icons.school_outlined : Icons.schedule_rounded,
                  color: honey,
                  size: 28,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              next?.title ?? 'Atur jadwal kuliah',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 25,
                fontWeight: FontWeight.w800,
                letterSpacing: -.6,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              next == null
                  ? 'Masukkan kelas pertama untuk melihat jadwal terdekat.'
                  : '$soon, ${clock(next.start)} - ${clock(next.end)}${next.room.isEmpty ? "" : "   •   ${next.room}"}',
              style: const TextStyle(color: Colors.white, fontSize: 15),
            ),
            const SizedBox(height: 18),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: honey,
                  foregroundColor: ink,
                ),
                onPressed: () => next == null ? edit(Kind.lesson) : select(1),
                icon: Icon(
                  next == null ? Icons.add : Icons.calendar_month_outlined,
                  size: 18,
                ),
                label: Text(next == null ? 'Tambah kelas' : 'Lihat jadwal'),
              ),
            ),
          ],
        ),
      ),
      section('Tugas terdekat', 2),
      if (open.isEmpty)
        empty(
          Icons.task_alt,
          'Tidak ada tugas yang tertunda.',
          'Tambah tugas',
          Kind.task,
        )
      else
        ...open.take(3).map(tile),
      section(pinned.isEmpty ? 'Catatan terbaru' : 'Disematkan', 3),
      if (notes.isEmpty)
        empty(
          Icons.sticky_note_2_outlined,
          'Simpan info dari dosen atau teman.',
          'Tulis catatan',
          Kind.note,
        )
      else
        ...(pinned.isEmpty ? notes : pinned).take(3).map(tile),
    ];
  }

  List<Widget> content() {
    final classes = items.where((e) => e.kind == Kind.lesson).toList()
      ..sort((a, b) => a.nextClass(now).compareTo(b.nextClass(now)));
    final tasks = items.where((e) => e.kind == Kind.task).toList()
      ..sort(
        (a, b) => a.done == b.done
            ? a.due!.compareTo(b.due!)
            : a.done
            ? 1
            : -1,
      );
    final notes = items.where((e) => e.kind == Kind.note).toList()
      ..sort(
        (a, b) => a.pinned == b.pinned
            ? b.id.compareTo(a.id)
            : a.pinned
            ? -1
            : 1,
      );
    if (tab == 1) {
      final today = classes.where((e) => e.weekday == day).toList()
        ..sort((a, b) => a.start.compareTo(b.start));
      return [
        Row(
          children: [
            for (int i = 1; i <= 7; i++)
              Expanded(
                child: InkWell(
                  onTap: () => setState(() => day = i),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      color: i == day ? teal : Colors.white,
                    ),
                    child: Column(
                      children: [
                        Text(
                          days[i - 1].substring(0, 3),
                          style: TextStyle(
                            fontSize: 12,
                            color: i == day ? Colors.white : ink,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          '${classes.where((e) => e.weekday == i).length}',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: i == day ? honey : teal,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 24),
        Text(
          'Setiap ${days[day - 1]}',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 19),
        ),
        const SizedBox(height: 12),
        if (today.isEmpty)
          empty(
            Icons.calendar_today_outlined,
            'Belum ada kelas di hari ini.',
            'Tambah kelas',
            Kind.lesson,
          ),
        ...today.map(tile),
      ];
    }
    if (tab == 2) {
      final filtered = tasks.where(
        (t) => taskFilter == 0 || t.done == (taskFilter == 2),
      );
      return [
        Wrap(
          spacing: 8,
          children: [
            for (final (i, s) in ['Semua', 'Aktif', 'Selesai'].indexed)
              ChoiceChip(
                label: Text(s),
                selected: i == taskFilter,
                showCheckmark: false,
                onSelected: (_) => setState(() => taskFilter = i),
              ),
          ],
        ),
        const SizedBox(height: 18),
        if (filtered.isEmpty)
          empty(
            Icons.task_alt,
            'Belum ada tugas di daftar ini.',
            'Tambah tugas',
            Kind.task,
          ),
        ...filtered.map(tile),
      ];
    }
    if (tab == 3) {
      final filtered = notes.where(
        (n) => '${n.title} ${n.course}'.toLowerCase().contains(
          search.toLowerCase().trim(),
        ),
      );
      return [
        TextField(
          decoration: const InputDecoration(
            hintText: 'Cari catatan atau mata kuliah',
            prefixIcon: Icon(Icons.search),
          ),
          onChanged: (v) => setState(() => search = v),
        ),
        const SizedBox(height: 16),
        if (filtered.isEmpty)
          empty(
            Icons.note_alt_outlined,
            notes.isEmpty ? 'Belum ada catatan.' : 'Catatan tidak ditemukan.',
            'Tulis catatan',
            Kind.note,
          ),
        ...filtered.map(tile),
      ];
    }
    return home(classes, tasks, notes);
  }

  @override
  Widget build(BuildContext context) => AbsorbPointer(
    absorbing: busy,
    child: Scaffold(
      appBar: AppBar(
        titleSpacing: 14,
        title: tab == 0
            ? const Row(
                children: [
                  Icon(Icons.event_available_rounded, color: teal, size: 27),
                  SizedBox(width: 8),
                  Flexible(
                    child: Text('Ingetin', overflow: TextOverflow.ellipsis),
                  ),
                ],
              )
            : Text(tabs[tab]),
        actions: [
          IconButton(
            tooltip: 'Backup di laptop',
            onPressed: unavailable ? null : backup,
            icon: const Icon(Icons.cloud_outlined),
          ),
          if (!unavailable)
            if (MediaQuery.sizeOf(context).width < 370 ||
                MediaQuery.textScalerOf(context).scale(14) > 17)
              IconButton.filled(
                tooltip: tab == 0 ? 'Catat cepat' : 'Tambah',
                onPressed: () => edit(kinds[tab]),
                icon: const Icon(Icons.add),
              )
            else
              FilledButton.icon(
                onPressed: () => edit(kinds[tab]),
                icon: const Icon(Icons.add, size: 18),
                label: Text(tab == 0 ? 'Catat cepat' : 'Tambah'),
              ),
          const SizedBox(width: 12),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: loading
                ? const CircularProgressIndicator()
                : unavailable
                ? FilledButton(
                    onPressed: () => refresh(),
                    child: const Text('Coba baca data lagi'),
                  )
                : ListView(
                    key: ValueKey(tab),
                    padding: const EdgeInsets.fromLTRB(18, 2, 18, 30),
                    children: [
                      if (warning)
                        Card(
                          color: const Color(0xffffebce),
                          child: ListTile(
                            title: const Text(
                              'Pengingat belum aktif. Periksa izin notifikasi.',
                            ),
                            trailing: TextButton(
                              onPressed: () => refresh(ask: true),
                              child: const Text('Coba lagi'),
                            ),
                          ),
                        ),
                      ...content(),
                    ],
                  ),
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: select,
        destinations: [
          for (final (i, icon) in [
            Icons.home_outlined,
            Icons.date_range_outlined,
            Icons.check_circle_outline,
            Icons.sticky_note_2_outlined,
          ].indexed)
            NavigationDestination(icon: Icon(icon), label: tabs[i]),
        ],
      ),
    ),
  );
}
