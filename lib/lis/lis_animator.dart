import 'dart:math' as math;

import 'lis_sprite.dart';

/// What Lis is doing. A change of mood plays its little reaction once and
/// then he goes back to standing around.
enum LisMood {
  /// Standing around: he blinks and glances aside now and then.
  idle,

  /// Happy eyes and one small hop.
  happy,

  /// Happy eyes and three hops, for the end of a lesson.
  cheer,

  /// Wide eyes for a moment, then a look down at what went wrong.
  startled,

  /// Eyes shut, z's floating up.
  asleep,
}

/// Lis's movement, one step every [tick]. It holds no timers and draws
/// nothing, so it can be stepped by hand in tests.
class LisAnimator {
  LisAnimator({
    LisMood mood = LisMood.idle,
    this.lookX = 0,
    this.lookY = 0,
    math.Random? random,
  }) : _random = random ?? math.Random() {
    _blinkAt = _nextBlink();
    _glanceAt = _nextGlance();
    setMood(mood);
  }

  /// The time between two steps.
  static const tick = Duration(milliseconds: 50);

  /// How high he is on each step of a hop, in sprite pixels.
  static const hop = [2, 3, 4, 4, 3, 2];

  static const _blinkTicks = 2;
  static const _glanceTicks = 13;
  static const _restTicks = 2; // on the ground between two hops

  final math.Random _random;

  /// Where he looks when nothing else has his attention.
  int lookX;
  int lookY;

  LisMood _mood = LisMood.idle;
  int _t = 0;
  int _hops = 0; // hops still to do after the current one
  int _hopStep = -1; // index into [hop], or -1 on the ground
  int _rest = 0;
  int _happyUntil = 0;
  int _wideUntil = 0;
  int _downUntil = 0;
  int _blinkAt = 0;
  int _glanceAt = 0;
  int _glanceX = 1;

  LisMood get mood => _mood;

  int _nextBlink() => _t + 27 + _random.nextInt(67);
  int _nextGlance() => _t + 50 + _random.nextInt(100);

  /// Changes what he is doing and starts that mood's reaction.
  void setMood(LisMood mood) {
    _mood = mood;
    _hops = 0;
    _hopStep = -1;
    _rest = 0;
    _happyUntil = _wideUntil = _downUntil = 0;
    switch (mood) {
      case LisMood.happy:
        _startHops(1);
      case LisMood.cheer:
        _startHops(3);
      case LisMood.startled:
        _wideUntil = _t + 20;
        _downUntil = _wideUntil + 60;
      case LisMood.idle || LisMood.asleep:
        break;
    }
  }

  /// A tap on him: a hop, unless he is asleep.
  void poke() {
    if (_mood == LisMood.asleep || _hopStep >= 0 || _hops > 0) return;
    _wideUntil = 0;
    _startHops(1);
  }

  void _startHops(int n) {
    _hops = n - 1;
    _hopStep = 0;
    _happyUntil = _t + n * (hop.length + _restTicks) + 24;
  }

  /// One step of time.
  void advance() {
    _t++;
    if (_hopStep >= 0) {
      _hopStep++;
      if (_hopStep >= hop.length) {
        _hopStep = -1;
        _rest = _hops > 0 ? _restTicks : 0;
      }
    } else if (_hops > 0 && --_rest <= 0) {
      _hops--;
      _hopStep = 0;
    }
    if (_t >= _blinkAt + _blinkTicks) _blinkAt = _nextBlink();
    if (_t >= _glanceAt + _glanceTicks) {
      _glanceAt = _nextGlance();
      _glanceX = _random.nextBool() ? -1 : 1;
    }
  }

  /// How he looks right now.
  LisPose get pose {
    if (_mood == LisMood.asleep) {
      return LisPose(eyes: LisEyes.dash, zzz: 1 + (_t ~/ 10) % 3);
    }
    final air = _hopStep >= 0;
    final LisEyes eyes;
    if (_t < _wideUntil) {
      eyes = LisEyes.wide;
    } else if (air || _t < _happyUntil) {
      eyes = LisEyes.happy;
    } else if (_t >= _blinkAt) {
      eyes = LisEyes.dash;
    } else {
      eyes = LisEyes.open;
    }
    var x = 0, y = 0;
    if (eyes == LisEyes.open) {
      if (_t < _downUntil) {
        y = 1;
      } else if (_t >= _glanceAt) {
        x = _glanceX;
      } else {
        x = lookX;
        y = lookY;
      }
    }
    return LisPose(
      eyes: eyes,
      lookX: x,
      lookY: y,
      lift: air ? hop[_hopStep] : 0,
      feet: air ? LisFeet.dangle : LisFeet.stand,
    );
  }

  /// A single pose for [mood], for when animations are switched off.
  static LisPose still(LisMood mood, {int lookX = 0, int lookY = 0}) => switch (mood) {
        LisMood.idle => LisPose(lookX: lookX, lookY: lookY),
        LisMood.happy || LisMood.cheer => const LisPose(eyes: LisEyes.happy),
        LisMood.startled => const LisPose(eyes: LisEyes.wide),
        LisMood.asleep => const LisPose(eyes: LisEyes.dash, zzz: 2),
      };
}
