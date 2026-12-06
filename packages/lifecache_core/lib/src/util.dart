/// Small helpers shared by several modules: deterministic RNG, tokenizer, ids.
library;

/// Deterministic pseudo-random generator (mulberry32).
/// We do not use dart:math Random so results are identical on every
/// platform (VM, Flutter, web) for the same seed — needed for reproducible benchmarks.
class SeededRng {
  int _state;
  SeededRng(int seed) : _state = seed & 0xFFFFFFFF;

  /// Uniform double in [0, 1).
  double next() {
    _state = (_state + 0x6D2B79F5) & 0xFFFFFFFF;
    var t = _state;
    t = _imul(t ^ (t >>> 15), t | 1);
    t ^= (t + _imul(t ^ (t >>> 7), t | 61)) & 0xFFFFFFFF;
    return ((t ^ (t >>> 14)) & 0xFFFFFFFF) / 4294967296.0;
  }

  int nextInt(int maxExclusive) => (next() * maxExclusive).floor();
  bool chance(double p) => next() < p;
  double range(double a, double b) => a + (b - a) * next();

  /// Approximately normal (sum of 4 uniforms), mean 0, std ~1.
  double gaussian() => (next() + next() + next() + next() - 2.0) * 1.732;

  T pick<T>(List<T> xs) => xs[nextInt(xs.length)];

  static int _imul(int a, int b) {
    a &= 0xFFFFFFFF;
    b &= 0xFFFFFFFF;
    final ah = (a >>> 16) & 0xFFFF, al = a & 0xFFFF;
    final bh = (b >>> 16) & 0xFFFF, bl = b & 0xFFFF;
    return ((al * bl) + ((((ah * bl) + (al * bh)) & 0xFFFF) << 16)) & 0xFFFFFFFF;
  }
}

const _stop = {
  'a', 'an', 'the', 'at', 'in', 'on', 'of', 'to', 'for', 'and', 'or', 'is', 'was', 'what',
  'happened', 'my', 'me', 'i', 'did', 'do', 'with', 'from', 'it', 'this', 'that', 'be', 'when',
  'where', 'how', 'show', 'tell', 'about', 'during', 'today', 'yesterday', 'just', 'are', 'we',
  'you', 'has', 'have', 'had', 'so', 'up', 'out', 'all', 'by', 'pm', 'am',
  'hua', 'kya', 'ko', 'ka', 'ki', 'hai', 'tha', 'thi', 'mera', 'meri', 'mein', 'pe',
};

/// Lowercase word tokens, stop-words removed, very light stemming.
List<String> tokenize(String s) {
  final out = <String>[];
  for (final m in RegExp(r'[a-z0-9]+').allMatches(s.toLowerCase())) {
    var w = m.group(0)!;
    if (w.length < 2 || _stop.contains(w)) continue;
    if (w.length > 4 && w.endsWith('s') && !w.endsWith('ss')) w = w.substring(0, w.length - 1);
    out.add(w);
  }
  return out;
}

/// Stable short hash (FNV-1a 32-bit) for deterministic ids.
String stableId(String prefix, Iterable<String> parts) {
  var h = 0x811C9DC5;
  for (final p in parts) {
    for (final c in p.codeUnits) {
      h ^= c;
      h = (h * 0x01000193) & 0xFFFFFFFF;
    }
    h ^= 0x7C;
  }
  return '$prefix-${h.toRadixString(16).padLeft(8, '0')}';
}

String hhmm(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
