enum Kind { note, task, lesson }

const days = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];
String clock(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, "0")}.${(minutes % 60).toString().padLeft(2, "0")}';

class Entry {
  final int id;
  final Kind kind;
  final String title, detail, course, room;
  final int weekday, start, end;
  final DateTime? due;
  final bool done, pinned, remind;

  const Entry({
    this.id = 0,
    required this.kind,
    required this.title,
    this.detail = '',
    this.course = '',
    this.room = '',
    this.weekday = 1,
    this.start = 480,
    this.end = 580,
    this.due,
    this.done = false,
    this.pinned = false,
    this.remind = false,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'kind': kind == Kind.lesson ? 'class' : kind.name,
    'title': title,
    'detail': detail,
    'course': course,
    'room': room,
    'weekday': weekday,
    'start': start,
    'end': end,
    'due': due?.toUtc().toIso8601String(),
    'done': done,
    'pinned': pinned,
    'remind': remind,
  };

  factory Entry.fromJson(Map<String, dynamic> j) {
    final e = Entry(
      id: j['id'],
      kind: j['kind'] == 'class' ? Kind.lesson : Kind.values.byName(j['kind']),
      title: j['title'],
      detail: j['detail'],
      course: j['course'],
      room: j['room'],
      weekday: j['weekday'],
      start: j['start'],
      end: j['end'],
      due: j['due'] == null ? null : DateTime.parse(j['due']).toLocal(),
      done: j['done'],
      pinned: j['pinned'],
      remind: j['remind'],
    );
    if (e.id < 1 ||
        e.id > 214748364 ||
        e.title.trim().isEmpty ||
        (e.kind == Kind.task && e.due == null) ||
        (e.kind == Kind.lesson &&
            (e.weekday < 1 ||
                e.weekday > 7 ||
                e.start < 0 ||
                e.end > 1439 ||
                e.start >= e.end))) {
      throw const FormatException('Data tidak valid.');
    }
    return e;
  }

  Entry withFlags({bool? done, bool? pinned}) => Entry.fromJson({
    ...toJson(),
    'done': done ?? this.done,
    'pinned': pinned ?? this.pinned,
  });

  DateTime nextClass(DateTime now) {
    final offset = (weekday - now.weekday) % 7;
    DateTime occurrence(int n) => DateTime(
      now.year,
      now.month,
      now.day + offset + n,
      start ~/ 60,
      start % 60,
    );
    return occurrence(0).isBefore(now) ? occurrence(7) : occurrence(0);
  }

  bool overlaps(Entry other) =>
      kind == Kind.lesson &&
      other.kind == Kind.lesson &&
      id != other.id &&
      weekday == other.weekday &&
      start < other.end &&
      other.start < end;

  List<Alert> alerts(DateTime now) {
    if (!remind || kind == Kind.note || (kind == Kind.task && done)) return [];
    if (kind == Kind.lesson) {
      // Cari kelas pertama yang waktu pengingatnya belum lewat.
      final at = nextClass(now.add(const Duration(minutes: 15, seconds: 1)))
          .subtract(const Duration(minutes: 15));
      return [
        Alert(
          id * 10,
          at,
          'Kelas pukul ${clock(start)}${room.isEmpty ? "" : " di $room"}',
          true,
        ),
      ];
    }
    const hours = [72, 24, 6, 1];
    const labels = ['3 hari', '1 hari', '6 jam', '1 jam'];
    final alerts = <Alert>[];
    for (var i = 0; i < hours.length; i++) {
      final time = due!.subtract(Duration(hours: hours[i]));
      if (time.isAfter(now)) {
        alerts.add(
          Alert(id * 10 + i, time, 'Tenggat ${labels[i]} lagi', false),
        );
      }
    }
    return alerts;
  }
}

class Alert {
  final int id;
  final DateTime at;
  final String message;
  final bool weekly;
  const Alert(this.id, this.at, this.message, this.weekly);
}
