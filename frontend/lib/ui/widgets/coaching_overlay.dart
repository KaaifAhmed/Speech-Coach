import 'package:flutter/material.dart';
import '../../models/coaching_moment.dart';
import 'coaching_moment_card.dart';

/// Event-driven contextual coaching overlay that only occupies space when
/// an unacknowledged coaching moment is active.
class CoachingOverlay extends StatelessWidget {
  const CoachingOverlay({
    super.key,
    required this.moment,
    required this.onAcknowledge,
    required this.onFlag,
  });

  final CoachingMoment? moment;
  final ValueChanged<String> onAcknowledge;
  final ValueChanged<String> onFlag;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final duration =
        reduceMotion ? Duration.zero : const Duration(milliseconds: 240);

    return AnimatedSwitcher(
      duration: duration,
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      transitionBuilder: (child, animation) {
        if (reduceMotion) return child;
        final slide = Tween<Offset>(
          begin: const Offset(0, 0.12),
          end: Offset.zero,
        ).animate(animation);
        return FadeTransition(
          opacity: animation,
          child: SlideTransition(position: slide, child: child),
        );
      },
      child: moment == null
          ? const SizedBox.shrink()
          : Padding(
              key: ValueKey(moment!.id),
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * 0.40,
                ),
                child: SingleChildScrollView(
                  child: CoachingCard(
                    moment: moment!,
                    onAcknowledge: () => onAcknowledge(moment!.id),
                    onFlag: () => onFlag(moment!.id),
                  ),
                ),
              ),
            ),
    );
  }
}
