import 'package:flutter/widgets.dart';

import '../../core/motion.dart';

class MessageScroller {
  MessageScroller(this.controller);

  static const _maxSteps = 400;

  final ScrollController controller;
  final _keys = <String, GlobalKey>{};

  GlobalKey keyOf(String id) => _keys.putIfAbsent(id, GlobalKey.new);

  bool _isBuilt(String id) => _keys[id]?.currentContext != null;

  Future<bool> scrollTo(String id, List<String> order) async {
    final target = order.indexOf(id);
    if (target < 0) return false;
    for (var step = 0; step < _maxSteps; step++) {
      final context = _keys[id]?.currentContext;
      if (context != null && context.mounted) {
        await Scrollable.ensureVisible(
          context,
          alignment: 0.5,
          duration: Motion.medium,
          curve: Motion.enter,
        );
        return true;
      }
      if (!controller.hasClients) return false;
      final oldestBuilt = order.indexWhere(_isBuilt);
      if (oldestBuilt < 0) return false;
      final position = controller.position;
      final distance = position.viewportDimension * 0.9;
      final next =
          (position.pixels + (target < oldestBuilt ? distance : -distance))
              .clamp(position.minScrollExtent, position.maxScrollExtent)
              .toDouble();
      if (next == position.pixels) return false;
      controller.jumpTo(next);
      await WidgetsBinding.instance.endOfFrame;
    }
    return false;
  }
}
