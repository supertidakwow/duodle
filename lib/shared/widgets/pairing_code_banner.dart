import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';

/// Tappable pairing-code strip matching the design component "Pairing
/// Strip": vanilla bar, key icon, bold code, live dot + minutes, chevron.
class PairingCodeBanner extends StatelessWidget {
  const PairingCodeBanner({
    super.key,
    required this.code,
    required this.minutesLeft,
    this.label = 'Kode pairing',
    this.unit = 'mnt',
    this.onTap,
  });

  final String code;
  final int minutesLeft;
  final String label;
  final String unit;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: DuodleTheme.vanilla,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 38,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: DuodleTheme.pageMargin,
            ),
            child: Row(
              children: [
                const Icon(Icons.key_outlined,
                    size: 15, color: DuodleTheme.primary),
                const SizedBox(width: 7),
                Flexible(
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: DuodleTheme.listTitle.copyWith(
                      fontSize: 12,
                      color: DuodleTheme.muted,
                    ),
                  ),
                ),
                const SizedBox(width: 7),
                Flexible(
                  child: Text(
                    code,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: DuodleTheme.fontBody,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: DuodleTheme.ink,
                    ),
                  ),
                ),
                const SizedBox(width: 7),
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: DuodleTheme.success,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  '$minutesLeft $unit',
                  style: const TextStyle(
                    fontFamily: DuodleTheme.fontBody,
                    fontSize: 11,
                    color: DuodleTheme.muted,
                  ),
                ),
                const Spacer(),
                const Icon(Icons.chevron_right,
                    size: 18, color: DuodleTheme.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
