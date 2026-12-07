import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';

/// Custom pill toggle matching the design file Toggle:
/// 44x26 track, 20px white knob, primary when on, decorative line when off.
class PaperToggle extends StatelessWidget {
  const PaperToggle({super.key, required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      toggled: value,
      button: true,
      child: GestureDetector(
        onTap: () => onChanged(!value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: 44,
          height: 26,
          padding: const EdgeInsets.all(3),
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          decoration: BoxDecoration(
            color: value ? DuodleTheme.primary : DuodleTheme.line,
            borderRadius: BorderRadius.circular(13),
          ),
          child: const CircleAvatar(
            radius: 10,
            backgroundColor: DuodleTheme.onPrimary,
          ),
        ),
      ),
    );
  }
}
