/// Injected time source. Tests override with a fake clock; production uses
/// [SystemClock]. Never call [DateTime.now] directly outside [SystemClock].
abstract class Clock {
  DateTime now();
  int nowMs() => now().millisecondsSinceEpoch;
}

class SystemClock implements Clock {
  const SystemClock();
  @override
  DateTime now() => DateTime.now();
}

class FakeClock implements Clock {
  FakeClock(this._t);
  DateTime _t;

  @override
  DateTime now() => _t;

  void advance(Duration d) => _t = _t.add(d);
  void set(DateTime t) => _t = t;
}
