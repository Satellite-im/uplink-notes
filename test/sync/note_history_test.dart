import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:uplink_notes/src/sync/line_merge.dart';
import 'package:uplink_notes/src/sync/note_history.dart';

/// A device of the account: its note's history, and what it sent, which the test carries to the others as JSON, as
/// the relay would.
class Device {
  Device(this.name);
  final String name;
  NoteHistory history = NoteHistory.empty();
  var _n = 0;
  final List<String> outbox = [];

  String get text => history.text;

  void save(String text, int at) {
    final m = history.save(text, at: at, id: '$name${_n++}');
    if (m != null) outbox.add(jsonEncode(m.toJson()));
  }

  /// Hears [json]; what it answers or merges goes into its outbox. Whether it asked for the note whole.
  bool hear(String json) {
    final heard = history.hear(NoteMessage.fromJson(jsonDecode(json))!);
    if (heard.send != null) outbox.add(jsonEncode(heard.send!.toJson()));
    if (heard.ask) outbox.add(jsonEncode(NoteAskMessage(history.head?.id).toJson()));
    return heard.ask;
  }

  /// Kept across a restart.
  void restart() => history = NoteHistory.fromJson(jsonDecode(jsonEncode(history.toJson())));
}

/// Every device hears what every other sent, until nobody has anything more to say.
void settle(List<Device> devices) {
  for (var round = 0; round < 20; round++) {
    final sent = [for (final d in devices) for (final m in d.outbox) (d, m)];
    for (final d in devices) {
      d.outbox.clear();
    }
    if (sent.isEmpty) return;
    for (final (from, m) in sent) {
      for (final d in devices) {
        if (!identical(d, from)) d.hear(m);
      }
    }
  }
  fail('the devices never stopped talking');
}

void main() {
  group('lines', () {
    test('the changes from one text to another give the other back', () {
      final random = Random(7);
      final words = ['a', 'b', 'c', '', '- [ ] x', '# h'];
      String text() => [for (var i = random.nextInt(12); i > 0; i--) words[random.nextInt(words.length)]].join('\n');
      for (var i = 0; i < 500; i++) {
        final from = text(), to = text();
        final changes = lineChanges(from, to);
        expect(applyLineChanges(from, changes), to, reason: '$from -> $to');
        expect(applyLineChanges(from, changesFromJson(jsonDecode(jsonEncode(changesToJson(changes))))!), to);
      }
    });

    test('changes to different lines on each side are both kept', () {
      const base = 'one\ntwo\nthree\nfour';
      expect(mergeLines(base, 'ONE\ntwo\nthree\nfour', 'one\ntwo\nthree\nFOUR', oursNewer: false), 'ONE\ntwo\nthree\nFOUR');
      expect(mergeLines(base, 'one\ntwo\nthree\nfour\nfive', 'zero\none\ntwo\nthree\nfour', oursNewer: true), 'zero\none\ntwo\nthree\nfour\nfive');
      // A line taken out on one side and another changed on the other.
      expect(mergeLines(base, 'one\nthree\nfour', 'one\ntwo\nthree\n4', oursNewer: true), 'one\nthree\n4');
    });

    test('the same line changed on both sides keeps the newer', () {
      const base = 'one\ntwo\nthree';
      expect(mergeLines(base, 'one\nmine\nthree', 'one\ntheirs\nthree', oursNewer: true), 'one\nmine\nthree');
      expect(mergeLines(base, 'one\nmine\nthree', 'one\ntheirs\nthree', oursNewer: false), 'one\ntheirs\nthree');
      // Changed alike on both: once.
      expect(mergeLines(base, 'one\nsame\nthree', 'one\nsame\nthree', oursNewer: false), 'one\nsame\nthree');
    });

    test('which side is which changes nothing but the newer', () {
      final random = Random(3);
      String edit(String text) {
        final lines = linesOf(text);
        for (var i = random.nextInt(3); i >= 0; i--) {
          final at = random.nextInt(lines.length + 1);
          switch (random.nextInt(3)) {
            case 0:
              lines.insert(at, 'n${random.nextInt(99)}');
            case 1:
              if (at < lines.length) lines.removeAt(at);
            default:
              if (at < lines.length) lines[at] = 'c${random.nextInt(99)}';
          }
        }
        return lines.join('\n');
      }

      for (var i = 0; i < 300; i++) {
        final base = [for (var j = 0; j < 8; j++) 'l$j'].join('\n');
        final a = edit(base), b = edit(base);
        expect(mergeLines(base, a, b, oursNewer: true), mergeLines(base, b, a, oursNewer: false), reason: '$a | $b');
      }
    });
  });

  group('one note on every device', () {
    test('a save on one device is the note on the others', () {
      final phone = Device('p'), mac = Device('m');
      phone.save('# Shopping\n- [ ] milk', 1);
      settle([phone, mac]);
      expect(mac.text, '# Shopping\n- [ ] milk');
      mac.save('# Shopping\n- [x] milk\n- [ ] eggs', 2);
      settle([phone, mac]);
      expect(phone.text, '# Shopping\n- [x] milk\n- [ ] eggs');
      expect(phone.history.head!.id, mac.history.head!.id);
    });

    test('edits made apart on different lines both survive, and the devices agree', () {
      final phone = Device('p'), mac = Device('m');
      phone.save('one\ntwo\nthree', 1);
      settle([phone, mac]);
      // Both offline: each saves, neither hears the other.
      phone.save('ONE\ntwo\nthree', 2);
      mac.save('one\ntwo\nthree\nfour', 3);
      settle([phone, mac]);
      expect(phone.text, 'ONE\ntwo\nthree\nfour');
      expect(mac.text, phone.text);
      expect(mac.history.head!.id, phone.history.head!.id);
    });

    test('the same line changed apart keeps the newer edit', () {
      final phone = Device('p'), mac = Device('m');
      phone.save('a\nb\nc', 1);
      settle([phone, mac]);
      phone.save('a\nphone\nc', 5);
      mac.save('a\nmac\nc', 4);
      settle([phone, mac]);
      expect(phone.text, 'a\nphone\nc');
      expect(mac.text, 'a\nphone\nc');
    });

    test('three devices, each saving apart, come to the same note', () {
      final devices = [Device('p'), Device('m'), Device('w')];
      devices[0].save('1\n2\n3\n4\n5', 1);
      settle(devices);
      devices[0].save('1!\n2\n3\n4\n5', 2);
      devices[1].save('1\n2\n3!\n4\n5', 3);
      devices[2].save('1\n2\n3\n4\n5!', 4);
      settle(devices);
      for (final d in devices) {
        expect(d.text, '1!\n2\n3!\n4\n5!', reason: d.name);
      }
      expect(devices.map((d) => d.history.head!.id).toSet(), hasLength(1));
    });

    test('a device that missed the versions in between asks, and merges what it had', () {
      final phone = Device('p'), mac = Device('m');
      phone.save('top\nmiddle\nend', 1);
      settle([phone, mac]);
      // The Mac is away for longer than the phone keeps words for.
      for (var i = 0; i < NoteHistory.wordsKept + 10; i++) {
        phone.save('top\nmiddle $i\nend', 10 + i);
      }
      phone.outbox.clear();
      mac.save('top\nmiddle\nend\nwritten on the Mac', 5);
      mac.outbox.clear();
      // The phone's next save reaches the Mac, which has not the version it was made from.
      phone.save('top\nmiddle last\nend', 100);
      expect(mac.hear(phone.outbox.single), isTrue);
      phone.outbox.clear();
      settle([phone, mac]);
      expect(mac.text, 'top\nmiddle last\nend\nwritten on the Mac');
      expect(phone.text, mac.text);
    });

    test('saves made while away reach a device that is behind when the two next speak', () {
      final phone = Device('p'), mac = Device('m');
      phone.save('a', 1);
      settle([phone, mac]);
      // The phone's saves go nowhere: the relay is out of reach.
      phone.save('a\nb', 2);
      phone.save('a\nb\nc', 3);
      phone.outbox.clear();
      // Back: the phone asks; the Mac, which has nothing newer, answers with what it has, and the phone answers that.
      phone.outbox.add(jsonEncode(NoteAskMessage(phone.history.head!.id).toJson()));
      settle([phone, mac]);
      expect(mac.text, 'a\nb\nc');
    });

    test('two notes begun apart keep every line of both', () {
      final phone = Device('p'), mac = Device('m');
      phone.save('shared\nfrom the phone', 1);
      mac.save('shared\nfrom the Mac', 2);
      settle([phone, mac]);
      expect(phone.text, mac.text);
      expect(phone.text.split('\n'), containsAll(['shared', 'from the phone', 'from the Mac']));
    });

    test('kept across a restart', () {
      final phone = Device('p'), mac = Device('m');
      phone.save('a\nb', 1);
      settle([phone, mac]);
      mac.restart();
      phone.save('a\nb\nc', 2);
      mac.save('z\na\nb', 3);
      mac.restart();
      settle([phone, mac]);
      expect(mac.text, 'z\na\nb\nc');
      expect(phone.text, mac.text);
    });

    test('old notes folded in the same on two devices are one version', () {
      final phone = NoteHistory.empty(), mac = NoteHistory.empty();
      final a = phone.start('one\ntwo', at: 1, id: 'f1')!;
      mac.start('one\ntwo', at: 1, id: 'f1');
      expect(mac.hear(NoteMessage.fromJson(jsonDecode(jsonEncode(a.toJson())))!).text, isNull);
      expect(phone.start('more', at: 2, id: 'f2'), isNull);
    });

    test('what is kept stays small', () {
      final phone = Device('p');
      for (var i = 0; i < NoteHistory.namesKept + 50; i++) {
        phone.save('line $i', i);
      }
      final kept = phone.history.toJson()['versions'] as List;
      expect(kept.length, NoteHistory.namesKept);
      expect(kept.where((v) => (v as Map)['t'] != null).length, NoteHistory.wordsKept + 1);
    });

    test('any edits, heard in any order or not at all for a while, end in one note on every device', () {
      for (var seed = 0; seed < 200; seed++) {
        final random = Random(seed);
        final devices = [Device('p'), Device('m'), Device('w')];
        var clock = 0;
        String edit(String text) {
          final lines = text.isEmpty ? <String>[] : linesOf(text);
          final at = random.nextInt(lines.length + 1);
          switch (random.nextInt(3)) {
            case 0:
              lines.insert(at, 'n${random.nextInt(999)}');
            case 1:
              if (at < lines.length) lines.removeAt(at);
            default:
              if (at < lines.length) lines[at] = 'c${random.nextInt(999)}';
          }
          return lines.join('\n');
        }

        final inFlight = <(Device, String)>[];
        for (var step = 0; step < 40; step++) {
          final d = devices[random.nextInt(3)];
          d.save(edit(d.text), clock += 1 + random.nextInt(3));
          for (final x in devices) {
            inFlight.addAll(x.outbox.map((m) => (x, m)));
            x.outbox.clear();
          }
          // Some of what is in flight arrives, in no order; the rest waits.
          inFlight.shuffle(random);
          final arriving = inFlight.take(random.nextInt(inFlight.length + 1)).toList();
          inFlight.removeRange(0, arriving.length);
          for (final (from, m) in arriving) {
            for (final x in devices) {
              if (!identical(x, from) && random.nextInt(4) > 0) x.hear(m);
            }
          }
          for (final x in devices) {
            inFlight.addAll(x.outbox.map((m) => (x, m)));
            x.outbox.clear();
          }
        }
        // Back together: everything still in flight arrives, and each says where it stands.
        for (final (from, m) in inFlight) {
          for (final x in devices) {
            if (!identical(x, from)) x.hear(m);
          }
        }
        for (final d in devices) {
          final w = d.history.whole();
          if (w != null) d.outbox.add(jsonEncode(w.toJson()));
        }
        settle(devices);
        expect(devices.map((d) => d.text).toSet(), hasLength(1), reason: 'seed $seed');
        expect(devices.map((d) => d.history.head!.id).toSet(), hasLength(1), reason: 'seed $seed');
      }
    });
  });
}
