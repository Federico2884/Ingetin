import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

import 'entry.dart';

abstract interface class Store {
  Future<List<Entry>> read();
  Future<void> save(Entry item);
  Future<void> remove(int id);
  Future<void> restore(List<Entry> items);
}

class LocalStore implements Store {
  Database? _db;
  Future<Database> open() async => _db ??= await openDatabase(
    path.join(await getDatabasesPath(), 'ingetin.db'),
    version: 1,
    onCreate: (db, version) => db.execute(
      'CREATE TABLE entries (id INTEGER PRIMARY KEY AUTOINCREMENT, data TEXT NOT NULL)',
    ),
  );

  @override
  Future<List<Entry>> read() async {
    final rows = await (await open()).query('entries', orderBy: 'id DESC');
    return rows
        .map(
          (row) => Entry.fromJson({
            ...jsonDecode(row['data'] as String) as Map<String, dynamic>,
            'id': row['id'],
          }),
        )
        .toList();
  }

  @override
  Future<void> save(Entry item) async {
    final db = await open();
    final values = {'data': jsonEncode(item)};
    if (item.id == 0) {
      await db.insert('entries', values);
    } else {
      await db.update('entries', values, where: 'id=?', whereArgs: [item.id]);
    }
  }

  @override
  Future<void> remove(int id) async {
    await (await open()).delete('entries', where: 'id=?', whereArgs: [id]);
  }

  @override
  Future<void> restore(List<Entry> items) async {
    if (items.isEmpty) throw const FormatException('Backup kosong.');
    // Jika salah satu insert gagal, seluruh perubahan dibatalkan oleh SQLite.
    await (await open()).transaction((tx) async {
      await tx.delete('entries');
      for (final item in items) {
        await tx.insert('entries', {'id': item.id, 'data': jsonEncode(item)});
      }
    });
  }
}

class BackupApi {
  final Dio client;
  BackupApi({Dio? client})
    : client =
          client ??
          Dio(
            BaseOptions(
              baseUrl: const String.fromEnvironment(
                'API_URL',
                defaultValue: 'http://10.0.2.2:8080',
              ),
              connectTimeout: const Duration(seconds: 5),
              receiveTimeout: const Duration(seconds: 15),
            ),
          );

  Future<List<Map<String, dynamic>>> list() async =>
      (await client.get<List<dynamic>>('/backups')).data!
          .cast<Map<String, dynamic>>();

  Future<void> upload(List<Entry> items) async {
    await client.post(
      '/backups',
      data: {'items': items.map((e) => e.toJson()).toList()},
    );
  }

  Future<List<Entry>> download(int id) async {
    final data = (await client.get<Map<String, dynamic>>('/backups/$id')).data!;
    final entries = (data['items'] as List)
        .map((e) => Entry.fromJson(e))
        .toList();
    if (entries.isEmpty ||
        entries.length != data['count'] ||
        entries.map((e) => e.id).toSet().length != entries.length) {
      throw const FormatException('Backup tidak lengkap.');
    }
    return entries;
  }

  Future<void> delete(int id) async {
    await client.delete('/backups/$id');
  }
}
