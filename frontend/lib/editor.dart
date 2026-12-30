import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'entry.dart';

class Editor extends StatefulWidget {
  final Kind kind;
  final Entry? original;
  final String initialTitle;
  final String initialDetail;
  final String initialCourse;
  final int weekday;
  final List<Entry> entries;
  const Editor(
    this.kind,
    this.entries, {
    super.key,
    this.original,
    this.initialTitle = '',
    this.initialDetail = '',
    this.initialCourse = '',
    required this.weekday,
  });
  @override
  State<Editor> createState() => _EditorState();
}

class _EditorState extends State<Editor> {
  final form = GlobalKey<FormState>();
  Entry? get old => widget.original;
  bool get lesson => widget.kind == Kind.lesson;
  bool get task => widget.kind == Kind.task;
  late String title = old?.title ?? widget.initialTitle;
  late String detail = old?.detail ?? widget.initialDetail;
  late String room = old?.room ?? '';
  late String course = old?.course ?? widget.initialCourse;
  late int weekday = old?.weekday ?? widget.weekday;
  late int start = old?.start ?? 480;
  late int end = old?.end ?? 580;
  late bool pinned = old?.pinned ?? false;
  late bool remind = old?.remind ?? true;
  late DateTime due =
      old?.due ??
      DateUtils.dateOnly(DateTime.now())
          .add(const Duration(days: 1, hours: 23, minutes: 59));

  Future<void> pickTime(int minutes, void Function(int) update) async {
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
    );
    if (mounted && t != null) setState(() => update(t.hour * 60 + t.minute));
  }

  Future<void> pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: due,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100, 12, 31),
    );
    if (date != null && mounted) {
      setState(
        () => due = DateTime(
          date.year,
          date.month,
          date.day,
          due.hour,
          due.minute,
        ),
      );
    }
  }

  Entry current() => Entry(
    id: old?.id ?? 0,
    kind: widget.kind,
    title: title.trim(),
    detail: detail.trim(),
    course: course.trim(),
    room: room.trim(),
    weekday: weekday,
    start: start,
    end: end,
    done: old?.done ?? false,
    pinned: pinned,
    due: task ? due : null,
    remind: (lesson || task) && remind,
  );

  void save() {
    if (!form.currentState!.validate() || (lesson && end <= start)) return;
    Navigator.pop(context, current());
  }

  Widget field(
    String label,
    String value,
    ValueChanged<String> change, {
    bool required = false,
    int lines = 1,
    int limit = 200,
    String? hint,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextFormField(
      initialValue: value,
      minLines: lines,
      maxLines: lines > 1 ? null : 1,
      autofocus: required && old == null,
      textCapitalization: TextCapitalization.sentences,
      maxLength: limit,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        alignLabelWithHint: true,
        counterText: '',
      ),
      onChanged: change,
      validator: (v) => required && (v ?? '').trim().isEmpty
          ? 'Bagian ini perlu diisi.'
          : null,
    ),
  );

  Widget choice(IconData icon, String label, VoidCallback tap) =>
      OutlinedButton.icon(
        onPressed: tap,
        icon: Icon(icon, size: 19),
        label: Text(label),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final label = lesson
        ? 'kelas'
        : task
        ? 'tugas'
        : 'catatan';
    final clashes = widget.entries.where(current().overlaps);
    return Scaffold(
      appBar: AppBar(
        title: Text('${old == null ? "Tambah" : "Edit"} $label'),
        actions: [TextButton(onPressed: save, child: const Text('Simpan'))],
      ),
      body: SafeArea(
        child: Form(
          key: form,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              field(
                lesson
                    ? 'Mata kuliah'
                    : task
                    ? 'Nama tugas'
                    : 'Isi catatan',
                title,
                (v) => title = v,
                required: true,
                lines: lesson || task ? 1 : 5,
                limit: lesson || task ? 200 : 4000,
                hint: lesson
                    ? 'Basis Data'
                    : task
                    ? 'Kumpulkan ERD'
                    : 'Apa yang perlu diingat?',
              ),
              if (!lesson)
                field('Mata kuliah (opsional)', course, (v) => course = v),
              if (lesson) ...[
                field('Ruangan', room, (v) => room = v),
                field('Dosen', detail, (v) => detail = v),
                DropdownButtonFormField<int>(
                  initialValue: weekday,
                  decoration: const InputDecoration(labelText: 'Setiap hari'),
                  items: [
                    for (var i = 1; i <= 7; i++)
                      DropdownMenuItem(value: i, child: Text(days[i - 1])),
                  ],
                  onChanged: (v) => setState(() => weekday = v!),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    choice(
                      Icons.schedule,
                      'Mulai ${clock(start)}',
                      () => pickTime(start, (v) => start = v),
                    ),
                    choice(
                      Icons.schedule,
                      'Selesai ${clock(end)}',
                      () => pickTime(end, (v) => end = v),
                    ),
                  ],
                ),
                if (end <= start)
                  const Text(
                    'Jam selesai harus setelah jam mulai.',
                    style: TextStyle(color: Colors.red),
                  )
                else if (clashes.isNotEmpty)
                  Text(
                    'Jadwal bentrok dengan ${clashes.first.title}.',
                    style: const TextStyle(color: Color(0xFF963E12)),
                  ),
              ],
              if (task) ...[
                field(
                  'Detail tugas',
                  detail,
                  (v) => detail = v,
                  lines: 3,
                  limit: 4000,
                ),
                const Text(
                  'Tenggat',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    choice(
                      Icons.calendar_today_outlined,
                      DateFormat('d MMM yyyy', 'id').format(due),
                      pickDate,
                    ),
                    choice(
                      Icons.schedule,
                      DateFormat('HH.mm').format(due),
                      () => pickTime(
                        due.hour * 60 + due.minute,
                        (v) => due = DateTime(
                          due.year,
                          due.month,
                          due.day,
                          v ~/ 60,
                          v % 60,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              if (!lesson && !task)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Sematkan di beranda'),
                  value: pinned,
                  onChanged: (v) => setState(() => pinned = v),
                )
              else
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Ingatkan'),
                  subtitle: Text(
                    lesson
                        ? '15 menit sebelum kelas setiap minggu'
                        : due.isBefore(
                            DateTime.now().add(const Duration(hours: 1)),
                          )
                        ? 'Semua waktu pengingat sudah lewat.'
                        : '3 hari, 1 hari, 6 jam dan 1 jam sebelum tenggat',
                  ),
                  value: remind,
                  onChanged: (v) => setState(() => remind = v),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
