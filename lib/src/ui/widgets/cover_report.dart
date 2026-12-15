import 'package:flutter/widgets.dart';

import '../../game/tank_game.dart';

/// Tells the game where [child] lies over the field, so the camera can
/// keep the tank out from under it ([TankGameView.setCover]). For menus
/// and cards that stand over the middle of an upright screen: the build
/// panel, the countdown, the leave question.
class CoverReport extends StatefulWidget {
  const CoverReport({required this.game, required this.child, super.key});

  final TankGame game;
  final Widget child;

  @override
  State<CoverReport> createState() => _CoverReportState();
}

class _CoverReportState extends State<CoverReport> {
  final _box = GlobalKey();

  @override
  Widget build(BuildContext context) {
    _reportAfterLayout();
    return NotificationListener<SizeChangedLayoutNotification>(
      onNotification: (_) {
        _reportAfterLayout();
        return false;
      },
      child: SizeChangedLayoutNotifier(
        child: KeyedSubtree(key: _box, child: widget.child),
      ),
    );
  }

  void _reportAfterLayout() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final box = _box.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.hasSize || !box.attached) {
        return;
      }
      // Through every transform on the way, a FittedBox's scale included.
      final rect = MatrixUtils.transformRect(
        box.getTransformTo(null),
        Offset.zero & box.size,
      );
      widget.game.setCover(this, rect.isEmpty ? null : rect);
    });
  }

  @override
  void dispose() {
    widget.game.setCover(this, null);
    super.dispose();
  }
}
