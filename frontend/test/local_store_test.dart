import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ingetin/entry.dart';
import 'package:ingetin/store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  test(
    'SQLite menyimpan perubahan dan membatalkan restore yang tidak lengkap',
    () async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      final dir = await Directory.systemTemp.createTemp('ingetin-test-');
      await databaseFactory.setDatabasesPath(dir.path);
      final store = LocalStore();
      await store.save(
        const Entry(kind: Kind.note, title: 'Kuis struktur data'),
      );
      final note = (await store.read()).single;
      await store.save(note.withFlags(pinned: true));
      await (await store.open()).close();

      final reopened = LocalStore();
      addTearDown(() async {
        await (await reopened.open()).close();
        await dir.delete(recursive: true);
      });
      expect((await reopened.read()).single.pinned, isTrue);
      await expectLater(
        reopened.restore([note, note]),
        throwsA(isA<DatabaseException>()),
      );
      expect((await reopened.read()).single.pinned, isTrue);
      await reopened.remove(note.id);
      expect(await reopened.read(), isEmpty);
      await reopened.restore([note]);
      expect((await reopened.read()).single.title, note.title);
    },
  );
}
