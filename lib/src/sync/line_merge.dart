/// A note's words compared and merged line by line: what keeps one note the same on every device of an account
/// (note_history.dart). Lines are what is compared, as a person edits a note: a line changed on the phone and another
/// on the computer are both kept; where both changed the same lines, the newer edit is.
library;

/// A note's lines: its words split at each line break, so that joining them with one gives the words back exactly.
List<String> linesOf(String text) => text.split('\n');

/// The lines of [a] and [b] that are the same and in the same order, as many as there can be: each pair is a line of
/// [a] and the line of [b] it matches, both counting from 0, in order. Myers' diff, after the lines the two start and
/// end with alike, which an edit leaves most of.
List<(int, int)> matchLines(List<String> a, List<String> b) {
  var start = 0;
  while (start < a.length && start < b.length && a[start] == b[start]) {
    start++;
  }
  var endA = a.length, endB = b.length;
  while (endA > start && endB > start && a[endA - 1] == b[endB - 1]) {
    endA--;
    endB--;
  }
  final pairs = <(int, int)>[for (var i = 0; i < start; i++) (i, i)];
  pairs.addAll(_myers(a, b, start, endA, start, endB));
  for (var k = 0; endA + k < a.length; k++) {
    pairs.add((endA + k, endB + k));
  }
  return pairs;
}

/// Myers' O(ND) diff of `a[aFrom..aTo)` against `b[bFrom..bTo)`: the matched pairs, in order.
List<(int, int)> _myers(List<String> a, List<String> b, int aFrom, int aTo, int bFrom, int bTo) {
  final n = aTo - aFrom, m = bTo - bFrom;
  if (n == 0 || m == 0) return const [];
  final max = n + m;
  final offset = max + 1;
  var v = List<int>.filled(2 * max + 3, 0);
  final trace = <List<int>>[];
  var reached = -1;
  for (var d = 0; d <= max; d++) {
    trace.add(List<int>.of(v));
    for (var k = -d; k <= d; k += 2) {
      int x;
      if (k == -d || (k != d && v[offset + k - 1] < v[offset + k + 1])) {
        x = v[offset + k + 1];
      } else {
        x = v[offset + k - 1] + 1;
      }
      var y = x - k;
      while (x < n && y < m && a[aFrom + x] == b[bFrom + y]) {
        x++;
        y++;
      }
      v[offset + k] = x;
      if (x >= n && y >= m) {
        reached = d;
        break;
      }
    }
    if (reached >= 0) break;
  }
  // Back through the trace from the end, collecting the diagonal runs.
  final pairs = <(int, int)>[];
  var x = n, y = m;
  for (var d = reached; d > 0; d--) {
    final vd = trace[d];
    final k = x - y;
    final prevK = (k == -d || (k != d && vd[offset + k - 1] < vd[offset + k + 1])) ? k + 1 : k - 1;
    final prevX = vd[offset + prevK];
    final prevY = prevX - prevK;
    while (x > prevX && y > prevY) {
      x--;
      y--;
      pairs.add((aFrom + x, bFrom + y));
    }
    x = prevX;
    y = prevY;
  }
  while (x > 0 && y > 0) {
    x--;
    y--;
    pairs.add((aFrom + x, bFrom + y));
  }
  return pairs.reversed.toList();
}

/// What turns one text's lines into another's: each change a run of the first's lines, from [at] and [drop] long,
/// that [put] stands in place of. In order, and none overlapping.
typedef LineChange = ({int at, int drop, List<String> put});

/// The changes from [from] to [to], line by line.
List<LineChange> lineChanges(String from, String to) {
  final a = linesOf(from), b = linesOf(to);
  final pairs = matchLines(a, b);
  final changes = <LineChange>[];
  var i = 0, j = 0;
  for (final (pa, pb) in [...pairs, (a.length, b.length)]) {
    if (pa > i || pb > j) changes.add((at: i, drop: pa - i, put: b.sublist(j, pb)));
    i = pa + 1;
    j = pb + 1;
  }
  return changes;
}

/// [changes] made to [text]: the text they were worked out to. Null where they do not fit it (a run past its end).
String? applyLineChanges(String text, List<LineChange> changes) {
  final lines = linesOf(text);
  final out = <String>[];
  var i = 0;
  for (final change in changes) {
    if (change.at < i || change.at + change.drop > lines.length) return null;
    out.addAll(lines.sublist(i, change.at));
    out.addAll(change.put);
    i = change.at + change.drop;
  }
  out.addAll(lines.sublist(i));
  return out.join('\n');
}

/// [changes] as JSON: each `[at, drop, [lines]]`.
List<Object> changesToJson(List<LineChange> changes) => [for (final c in changes) [c.at, c.drop, c.put]];

/// What [changesToJson] wrote, or null where it is not that.
List<LineChange>? changesFromJson(Object? json) {
  if (json is! List) return null;
  final out = <LineChange>[];
  for (final c in json) {
    if (c is! List || c.length != 3 || c[0] is! int || c[1] is! int || c[2] is! List) return null;
    final put = c[2] as List;
    if (put.any((line) => line is! String)) return null;
    out.add((at: c[0] as int, drop: c[1] as int, put: put.cast<String>()));
  }
  return out;
}

/// [ours] and [theirs], each [base] as one device changed it, as one text: diff3, by lines. A stretch changed on one
/// side only takes that side's lines; changed alike on both, those lines; changed differently on both, the lines of
/// the side that is [newer] ('ours' where [oursNewer], else 'theirs'). Which side is which changes nothing else, so
/// two devices merging the same two texts the same way round get the same words. With [keepBoth] a stretch changed
/// differently on both sides keeps both: the newer's lines, then the older's.
String mergeLines(String base, String ours, String theirs, {required bool oursNewer, bool keepBoth = false}) {
  final o = linesOf(base), a = linesOf(ours), b = linesOf(theirs);
  // For each of the base's lines, the line of each side it is, where it is still there.
  final inA = List<int?>.filled(o.length, null), inB = List<int?>.filled(o.length, null);
  for (final (i, j) in matchLines(o, a)) {
    inA[i] = j;
  }
  for (final (i, j) in matchLines(o, b)) {
    inB[i] = j;
  }
  final out = <String>[];
  var io = 0, ia = 0, ib = 0;
  while (true) {
    // Lines the same in all three, in step: kept as they are.
    while (io < o.length && inA[io] == ia && inB[io] == ib) {
      out.add(o[io]);
      io++;
      ia++;
      ib++;
    }
    // The next line of the base that both sides still have, after where each stands: the stretch up to it is the one
    // the two sides may have changed.
    var next = io;
    while (next < o.length && (inA[next] == null || inB[next] == null || inA[next]! < ia || inB[next]! < ib)) {
      next++;
    }
    final endA = next < o.length ? inA[next]! : a.length, endB = next < o.length ? inB[next]! : b.length;
    final was = o.sublist(io, next), sideA = a.sublist(ia, endA), sideB = b.sublist(ib, endB);
    if (_same(sideA, was)) {
      out.addAll(sideB);
    } else if (_same(sideB, was) || _same(sideA, sideB)) {
      out.addAll(sideA);
    } else {
      out.addAll(oursNewer ? sideA : sideB);
      if (keepBoth) out.addAll(oursNewer ? sideB : sideA);
    }
    if (next >= o.length) break;
    io = next;
    ia = endA;
    ib = endB;
  }
  return out.join('\n');
}

bool _same(List<String> x, List<String> y) {
  if (x.length != y.length) return false;
  for (var i = 0; i < x.length; i++) {
    if (x[i] != y[i]) return false;
  }
  return true;
}
