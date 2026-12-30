import 'package:dio/dio.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'entry.dart';
import 'store.dart';

Future<bool> confirm(
  BuildContext context,
  String title,
  String body,
  String label,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(label),
          ),
        ],
      ),
    ) ??
    false;

class BackupPage extends StatefulWidget {
  final List<Entry> entries;
  const BackupPage(this.entries, {super.key});
  @override
  State<BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends State<BackupPage> {
  final api = BackupApi();
  List<Map<String, dynamic>> backups = [];
  bool busy = false;
  String? error;
  @override
  void initState() {
    super.initState();
    run();
  }

  @override
  void dispose() {
    api.client.close(force: true);
    super.dispose();
  }

  Future<void> run([Future<void> Function()? action]) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await action?.call();
      if (mounted) backups = await api.list();
    } on DioException catch (e) {
      error = e.response?.statusCode == 413 ? 'Ukuran backup melebihi 4 MB.' : 'Server belum bisa diakses. Jalankan server.cmd dan periksa koneksi. Data di HP tetap tersedia.';
    } catch (_) {
      error = 'Data backup tidak dapat dibaca.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> action(int id, bool restore) async {
    final ok = await confirm(
      context,
      restore ? 'Pulihkan backup?' : 'Hapus backup?',
      restore
          ? 'Seluruh data di HP akan diganti dengan isi backup ini. Simpan backup terbaru dulu jika masih diperlukan.'
          : 'Backup ini akan dihapus dari laptop. Data di HP tetap ada.',
      restore ? 'Pulihkan' : 'Hapus',
    );
    if (!ok || !mounted) return;
    await run(() async {
      if (!restore) {
        await api.delete(id);
        return;
      }
      final items = await api.download(id);
      if (mounted) Navigator.pop(context, items);
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Backup di laptop'),
      actions: [
        IconButton(
          tooltip: 'Muat ulang',
          onPressed: busy ? null : () => run(),
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            '${widget.entries.length} data di HP',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          const Text(
            'Backup menyimpan catatan, tugas dan jadwal ke server Go. Perubahan berikutnya perlu di-backup lagi.',
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            icon: const Icon(Icons.cloud_upload_outlined),
            label: const Text('Buat backup'),
            onPressed: busy || widget.entries.isEmpty
                ? null
                : () => run(() => api.upload(widget.entries)),
          ),
          const SizedBox(height: 24),
          if (busy) const LinearProgressIndicator(),
          if (error != null)
            Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            )
          else if (!busy && backups.isEmpty)
            const Text('Belum ada backup di laptop.'),
          for (final b in backups)
            Card(
              child: ListTile(
                title: Text(
                  DateFormat(
                    'dd MMM yyyy, HH.mm',
                    'id',
                  ).format(DateTime.parse(b['createdAt']).toLocal()),
                ),
                subtitle: Text('${b["count"]} data • #${b["id"]}'),
                trailing: Wrap(
                  children: [
                    IconButton(
                      tooltip: 'Pulihkan',
                      onPressed: busy ? null : () => action(b['id'], true),
                      icon: const Icon(Icons.restore),
                    ),
                    IconButton(
                      tooltip: 'Hapus backup',
                      onPressed: busy ? null : () => action(b['id'], false),
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
