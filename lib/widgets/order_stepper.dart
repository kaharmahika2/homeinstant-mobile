import 'package:material_ui/material_ui.dart';
import '../core/constants/app_constants.dart';

/// 6-stage visual order tracker:
/// placed → confirmed → packing → ready → on the way → delivered
class OrderStepper extends StatelessWidget {
  final String status;

  const OrderStepper({super.key, required this.status});

  static const _steps = AppConstants.orderStatuses;

  int get _currentIndex {
    if (status == 'cancelled' || status == 'Cancelled') return -1;
    final i = _steps.indexOf(status);
    return i < 0 ? 0 : i;
  }

  @override
  Widget build(BuildContext context) {
    if (status == 'cancelled' || status == 'Cancelled') {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFFEF2F2),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFFECACA)),
        ),
        child: const Row(
          children: [
            Icon(Icons.cancel_outlined, color: Color(0xFFDC2626), size: 20),
            SizedBox(width: 8),
            Text(
              'Order Cancelled',
              style: TextStyle(
                color: Color(0xFFDC2626),
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      );
    }

    final current = _currentIndex;
    return Row(
      children: List.generate(_steps.length, (i) {
        final done = i <= current;
        final isLast = i == _steps.length - 1;
        return Expanded(
          child: Row(
            children: [
              Column(
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: done ? AppColors.brand : Colors.transparent,
                      border: Border.all(
                        color: done ? AppColors.brand : AppColors.lightBorder,
                        width: 2,
                      ),
                    ),
                    child: done
                        ? const Icon(Icons.check,
                            size: 13, color: Colors.white)
                        : null,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _shortLabel(_steps[i]),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight:
                          i == current ? FontWeight.w700 : FontWeight.w500,
                      color: done
                          ? Theme.of(context).colorScheme.onSurface
                          : Theme.of(context).hintColor,
                    ),
                  ),
                ],
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    height: 2,
                    margin: const EdgeInsets.only(bottom: 16),
                    color: i < current
                        ? AppColors.brand
                        : AppColors.lightBorder.withValues(alpha: 0.6),
                  ),
                ),
            ],
          ),
        );
      }),
    );
  }

  String _shortLabel(String s) => switch (s) {
        'placed' => 'Placed',
        'confirmed' => 'Confirmed',
        'packing' => 'Packing',
        'ready_for_pickup' => 'Ready',
        'on_the_way' => 'On the way',
        'delivered' => 'Delivered',
        _ => s,
      };
}
