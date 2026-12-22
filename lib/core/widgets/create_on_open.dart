import 'package:flutter/widgets.dart';

mixin CreateOnOpen<T extends StatefulWidget> on State<T> {
  bool _createHandled = false;

  bool get createOnOpen;

  void openCreateOnce(VoidCallback open) {
    if (!createOnOpen || _createHandled) return;
    _createHandled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final animation = ModalRoute.of(context)?.animation;
      if (animation == null || animation.isCompleted) {
        open();
        return;
      }
      void onStatus(AnimationStatus status) {
        if (status.isAnimating) return;
        animation.removeStatusListener(onStatus);
        if (mounted && status.isCompleted) open();
      }

      animation.addStatusListener(onStatus);
    });
  }
}
