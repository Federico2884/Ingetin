import 'package:flutter_test/flutter_test.dart';
import 'package:ingetin/entry.dart';
import 'package:ingetin/main.dart';
import 'package:ingetin/reminders.dart';
import 'package:ingetin/store.dart';
import 'package:material_ui/material_ui.dart';

class TestStore implements Store {
  List<Entry> rows = [];
  int last = 0;
  @override
  Future<List<Entry>> read() async => rows.toList();
  @override
  Future<void> save(Entry item) async {
    if (item.id != 0) await remove(item.id);
    rows.add(
      Entry.fromJson({...item.toJson(), 'id': item.id == 0 ? ++last : item.id}),
    );
  }

  @override
  Future<void> restore(List<Entry> items) async {
    rows = items;
  }

  @override
  Future<void> remove(int id) async {
    rows.removeWhere((e) => e.id == id);
  }
}

class TestReminders implements Reminders {
  List<Alert> pending = [];
  @override
  Future<bool> update(List<Entry> entries, {bool ask = false}) async {
    pending = entries.expand((e) => e.alerts(DateTime.now())).toList();
    return true;
  }
}

void main() {
  test('Hanya pengingat yang akan datang dan tugas yang belum selesai', () {
    final task = Entry(
      id: 2,
      kind: Kind.task,
      title: 'ERD',
      due: DateTime(2026, 9, 18, 16),
      remind: true,
    );
    final now = DateTime(2026, 9, 17, 15);
    expect(task.alerts(now).map((a) => a.at), [
      DateTime(2026, 9, 17, 16),
      DateTime(2026, 9, 18, 10),
      DateTime(2026, 9, 18, 15),
    ]);
    expect(task.withFlags(done: true).alerts(now), isEmpty);
    expect(task.alerts(task.due!), isEmpty);
    expect(Entry.fromJson(task.toJson()).due, task.due);
  });

  test('Kelas minggu depan, pengingat lintas hari dan bentrok', () {
    const lesson = Entry(
      id: 1,
      kind: Kind.lesson,
      title: 'Logika',
      weekday: 1,
      start: 10,
      end: 120,
      remind: true,
    );
    final sunday = DateTime(2026, 9, 20, 22);
    expect(lesson.alerts(sunday).single.at, DateTime(2026, 9, 20, 23, 55));
    expect(
      lesson.nextClass(DateTime(2026, 9, 21, 1)),
      DateTime(2026, 9, 28, 0, 10),
    );
    expect(
      lesson.overlaps(
        const Entry(kind: Kind.lesson, title: 'A', start: 90, end: 150),
      ),
      isTrue,
    );
    expect(
      lesson.overlaps(
        const Entry(kind: Kind.lesson, title: 'B', start: 120, end: 150),
      ),
      isFalse,
    );
  });

  testWidgets('Catat, jadikan tugas, lalu tandai selesai', (tester) async {
    final store = TestStore();
    final reminders = TestReminders();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(Ingetin(store: store, reminders: reminders));
    await tester.pumpAndSettle();
    Future<void> tap(String label) async {
      await tester.tap(find.text(label).first);
      await tester.pumpAndSettle();
    }

    await tap('Catat cepat');
    await tap('Simpan');
    expect(find.text('Bagian ini perlu diisi.'), findsOneWidget);
    await tester.enterText(
      find.byType(TextFormField).first,
      '  Kumpulkan ERD  ',
    );
    await tap('Simpan');
    expect(store.rows.single.title, 'Kumpulkan ERD');
    await tester.tap(find.byTooltip('Pilihan').first);
    await tester.pumpAndSettle();
    await tap('Jadikan tugas');
    await tap('Simpan');
    expect(store.rows.length, 2);
    expect(store.rows.last.kind, Kind.task);
    expect(reminders.pending, isNotEmpty);
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    expect(store.rows.last.done, isTrue);
    expect(reminders.pending, isEmpty);
    await tap('Aktif');
    expect(find.text('Kumpulkan ERD'), findsNothing);
    await tap('Selesai');
    expect(find.text('Kumpulkan ERD'), findsOneWidget);
  });

  testWidgets('Jadwal kuliah bisa ditambah dan dihapus', (tester) async {
    final store = TestStore();
    await tester.pumpWidget(Ingetin(store: store, reminders: TestReminders()));
    await tester.pumpAndSettle();
    Future<void> tap(String name) async {
      await tester.tap(find.text(name).first);
      await tester.pumpAndSettle();
    }

    await tap('Tambah kelas');
    await tester.enterText(find.byType(TextFormField).first, 'Basis Data');
    await tap('Simpan');
    expect(find.text('Basis Data'), findsOneWidget);
    await tap('Jadwal');
    await tester.tap(find.byTooltip('Pilihan').first);
    await tester.pumpAndSettle();
    await tap('Hapus');
    await tap('Hapus');
    expect(store.rows, isEmpty);
  });
}
