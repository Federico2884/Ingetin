import 'package:flutter_test/flutter_test.dart';
import 'package:ingetin/entry.dart';
import 'package:ingetin/store.dart';

void main() {
  test(
    'Dio dan Go dapat mengembalikan data yang sama dari PostgreSQL',
    () async {
      final api = BackupApi();
      addTearDown(() => api.client.close(force: true));
      final entries = [
        const Entry(
          id: 1,
          kind: Kind.note,
          title: 'Tes lokal • bawa jas lab',
          pinned: true,
        ),
        Entry(
          id: 2,
          kind: Kind.task,
          title: 'Laporan',
          due: DateTime(2030, 2, 12, 18),
          remind: true,
        ),
        const Entry(
          id: 3,
          kind: Kind.lesson,
          title: 'Basis Data',
          room: 'Lab 2',
          weekday: 2,
        ),
      ];
      final result = await api.client.post<Map<String, dynamic>>(
        '/backups',
        data: {'items': entries.map((e) => e.toJson()).toList()},
      );
      final id = result.data!['id'] as int;
      addTearDown(() => api.delete(id));
      expect((await api.list()).any((b) => b['id'] == id), isTrue);
      final restored = await api.download(id);
      expect(
        restored.map((e) => e.toJson()).toList(),
        entries.map((e) => e.toJson()).toList(),
      );
    },
    skip: !const bool.fromEnvironment('TEST_API'),
  );
}
