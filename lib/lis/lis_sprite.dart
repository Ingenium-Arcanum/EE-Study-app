import 'package:flutter/material.dart';

/// Lis, the study companion: a block with three points on top, two dark eyes
/// and two small feet, drawn as flat rectangles on a 20 by 16 pixel grid.
///
/// The pixel data is the same as in the other places he lives; change his
/// looks there first, not here.
const lisBody = [
  '....................',
  '.........aa.........',
  '........aaaa........',
  '...aa...aaaa...aa...',
  '..aaaa..aaaa..aaaa..',
  '..aaaa.aaaaaa.aaaa..',
  '..aaaaaaaaaaaaaaaa..',
  '..aaaaaaaaaaaaaaas..',
  '..aaaaaaaaaaaaaaas..',
  '..aaaaaaaaaaaaaaas..',
  '..aaaaaaaaaaaaaaas..',
  '..aaaaaaaaaaaaaaas..',
  '..aaaaaaaaaaaaaass..',
  '...ssssssssssssss...',
];

/// The size of the sprite in sprite pixels.
const lisWidth = 20;
const lisHeight = 16;

enum LisInk {
  body(Color(0xFFC678DD)),
  shade(Color(0xFF8F52A6)),
  eye(Color(0xFF17151D)),
  sleep(Color(0xFF8D879A));

  const LisInk(this.color);
  final Color color;
}

/// Open is 2 by 3, wide is 2 by 4, happy is a small arc and dash a 4 by 1
/// line (a blink, or asleep).
enum LisEyes { open, wide, happy, dash }

enum LisFeet { stand, dangle }

/// One frame of Lis. Everything is in whole sprite pixels.
@immutable
class LisPose {
  const LisPose({
    this.eyes = LisEyes.open,
    this.lookX = 0,
    this.lookY = 0,
    this.lift = 0,
    this.feet = LisFeet.stand,
    this.zzz = 0,
  });

  final LisEyes eyes;

  /// Where the eyes look: -1, 0 or 1 pixel. Only open eyes move.
  final int lookX;
  final int lookY;

  /// How far he is off the ground.
  final int lift;
  final LisFeet feet;

  /// How many z's float above him, 0 to 3.
  final int zzz;

  @override
  bool operator ==(Object other) =>
      other is LisPose &&
      other.eyes == eyes &&
      other.lookX == lookX &&
      other.lookY == lookY &&
      other.lift == lift &&
      other.feet == feet &&
      other.zzz == zzz;

  @override
  int get hashCode => Object.hash(eyes, lookX, lookY, lift, feet, zzz);

  @override
  String toString() => 'LisPose($eyes, look $lookX,$lookY, lift $lift, $feet, zzz $zzz)';
}

/// A rectangle of one colour, in sprite pixels from the body's top left.
typedef LisRect = (int x, int y, int w, int h, LisInk ink);

final List<LisRect> _bodyRects = () {
  final out = <LisRect>[];
  for (var y = 0; y < lisBody.length; y++) {
    final row = lisBody[y];
    var x = 0;
    while (x < row.length) {
      var end = x + 1;
      while (end < row.length && row[end] == row[x]) {
        end++;
      }
      if (row[x] != '.') out.add((x, y, end - x, 1, row[x] == 'a' ? LisInk.body : LisInk.shade));
      x = end;
    }
  }
  return out;
}();

/// The rectangles that make up [pose], back to front. The lift is not
/// applied here; the painter moves the whole drawing up.
List<LisRect> lisRects(LisPose pose) {
  final out = <LisRect>[..._bodyRects];
  for (final x in const [5, 13]) {
    final ex = x + pose.lookX, ey = 8 + pose.lookY;
    switch (pose.eyes) {
      case LisEyes.open:
        out.add((ex, ey, 2, 3, LisInk.eye));
      case LisEyes.wide:
        out.add((ex, 7, 2, 4, LisInk.eye));
      case LisEyes.dash:
        out.add((x - 1, 9, 4, 1, LisInk.eye));
      case LisEyes.happy:
        out.add((x, 8, 2, 1, LisInk.eye));
        out.add((x - 1, 9, 1, 1, LisInk.eye));
        out.add((x + 2, 9, 1, 1, LisInk.eye));
    }
  }
  if (pose.feet == LisFeet.dangle) {
    out.add((5, 14, 1, 3, LisInk.shade));
    out.add((14, 14, 1, 3, LisInk.shade));
  } else {
    out.add((4, 14, 2, 2, LisInk.shade));
    out.add((14, 14, 2, 2, LisInk.shade));
  }
  // The z's of sleep, small pixel letters up and to his right.
  void z(int ox, int oy) {
    out.add((ox, oy, 3, 1, LisInk.sleep));
    out.add((ox + 1, oy + 1, 1, 1, LisInk.sleep));
    out.add((ox, oy + 2, 3, 1, LisInk.sleep));
  }

  if (pose.zzz >= 1) z(20, 2);
  if (pose.zzz >= 2) z(21, -3);
  if (pose.zzz >= 3) z(20, -8);
  return out;
}

/// Paints one pose. The 20 by 16 grid fills the widget; a hop and the z's of
/// sleep are drawn outside it, so leave room above and to the right.
class LisPainter extends CustomPainter {
  const LisPainter(this.pose, {this.devicePixelRatio = 1});

  final LisPose pose;
  final double devicePixelRatio;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / lisWidth;
    // Edges land on whole device pixels, so neighbours never leave a gap.
    double snap(num v) => (v * k * devicePixelRatio).roundToDouble() / devicePixelRatio;
    final paint = Paint()..isAntiAlias = false;
    for (final (x, y, w, h, ink) in lisRects(pose)) {
      paint.color = ink.color;
      canvas.drawRect(
        Rect.fromLTRB(snap(x), snap(y - pose.lift), snap(x + w), snap(y + h - pose.lift)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(LisPainter old) =>
      old.pose != pose || old.devicePixelRatio != devicePixelRatio;
}

/// Lis standing still in one pose. [scale] is screen pixels per sprite pixel.
class LisSprite extends StatelessWidget {
  const LisSprite({super.key, this.pose = const LisPose(), this.scale = 2});

  final LisPose pose;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size(lisWidth * scale, lisHeight * scale),
        painter: LisPainter(pose, devicePixelRatio: MediaQuery.devicePixelRatioOf(context)),
      ),
    );
  }
}
