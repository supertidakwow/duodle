import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../app/theme/app_theme.dart';
import '../../core/session/session_controller.dart';

/// Couple card (DS-07 "Pair Card") with an optional uploadable background
/// photo: two avatars, divider, "Bersama dari" date and a Ubah button.
/// Background state lives in session (cleared on logout/unpair).
class UsCoverCard extends ConsumerStatefulWidget {
  const UsCoverCard({
    super.key,
    required this.name,
    required this.handle,
    required this.partnerName,
    required this.partnerHandle,
    required this.dateText,
    required this.onEditDate,
    this.onSelfTap,
    this.onPartnerTap,
  });

  final String name;
  final String handle;
  final String partnerName;
  final String partnerHandle;
  final String dateText;
  final VoidCallback onEditDate;

  /// DS-07: own avatar → SC-35, partner avatar → SC-36. Null = not tappable.
  final VoidCallback? onSelfTap;
  final VoidCallback? onPartnerTap;

  @override
  ConsumerState<UsCoverCard> createState() => _UsCoverCardState();
}

class _UsCoverCardState extends ConsumerState<UsCoverCard> {
  bool _uploading = false;

  Future<void> _pickCover() async {
    setState(() => _uploading = true);
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        maxHeight: 900,
        imageQuality: 85,
      );
      if (file != null) {
        final Uint8List bytes = await file.readAsBytes();
        await ref.read(sessionProvider.notifier).setCoverImage(bytes);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Foto belum bisa dibuka. Coba lagi.')),
        );
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _confirmRemoveCover() async {
    final remove = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus foto latar?'),
        content: const Text(
          'Foto latar akan dihapus dari kartu ini. Foto kenangan kalian '
          'tidak terpengaruh.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (remove == true) {
      await ref.read(sessionProvider.notifier).clearCoverImage();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cover = ref.watch(sessionProvider.select((s) => s.coverImage));
    final hasCover = cover != null;
    // Text contrast: ink on paper, white on photo scrim.
    final onPhoto = hasCover;
    final textColor = onPhoto ? DuodleTheme.onPrimary : DuodleTheme.ink;
    final subColor = onPhoto
        ? DuodleTheme.onPrimary.withValues(alpha: 0.85)
        : DuodleTheme.muted;

    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(
            color: onPhoto ? Colors.transparent : DuodleTheme.line,
            width: 1.5,
          ),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Stack(
          children: [
            if (hasCover)
              Positioned.fill(
                child: Image.memory(cover, fit: BoxFit.cover),
              )
            else
              const Positioned.fill(
                child: ColoredBox(color: DuodleTheme.surface),
              ),
            if (hasCover)
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        DuodleTheme.ink.withValues(alpha: 0.35),
                        DuodleTheme.ink.withValues(alpha: 0.55),
                      ],
                    ),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(DuodleTheme.l),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Upload controls.
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (hasCover)
                        _CoverActionButton(
                          tooltip: 'Hapus foto latar',
                          icon: Icons.close,
                          onPhoto: onPhoto,
                          onPressed: _confirmRemoveCover,
                        ),
                      const SizedBox(width: DuodleTheme.xs),
                      _CoverActionButton(
                        tooltip: hasCover
                            ? 'Ganti foto latar'
                            : 'Unggah foto latar',
                        icon: hasCover ? Icons.edit_outlined : Icons.add_a_photo_outlined,
                        onPhoto: onPhoto,
                        busy: _uploading,
                        onPressed: _uploading ? null : _pickCover,
                      ),
                    ],
                  ),
                  // Avatars.
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 110,
                        child: _TappableAvatar(
                          onTap: widget.onSelfTap,
                          semanticLabel: 'Buka profilmu',
                          child: _AvatarColumn(
                            name: widget.name,
                            handle: widget.handle,
                            iconColor: DuodleTheme.primary,
                            onPhoto: onPhoto,
                            textColor: textColor,
                            subColor: subColor,
                          ),
                        ),
                      ),
                      const SizedBox(width: DuodleTheme.m),
                      SizedBox(
                        width: 110,
                        child: _TappableAvatar(
                          onTap: widget.onPartnerTap,
                          semanticLabel: 'Lihat detail pasangan',
                          child: _AvatarColumn(
                            name: widget.partnerName,
                            handle: widget.partnerHandle,
                            iconColor: DuodleTheme.olive,
                            onPhoto: onPhoto,
                            textColor: textColor,
                            subColor: subColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: DuodleTheme.m),
                  Divider(
                    height: 1,
                    color: onPhoto
                        ? DuodleTheme.onPrimary.withValues(alpha: 0.5)
                        : DuodleTheme.line,
                  ),
                  const SizedBox(height: DuodleTheme.m),
                  // "Bersama dari" + Ubah.
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Mulai bersama',
                              style: DuodleTheme.listTitle.copyWith(
                                color: subColor,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              widget.dateText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: DuodleTheme.fontDisplay,
                                fontSize: 22,
                                color: onPhoto
                                    ? DuodleTheme.onPrimary
                                    : DuodleTheme.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      InkWell(
                        onTap: widget.onEditDate,
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: DuodleTheme.m,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: onPhoto
                                  ? DuodleTheme.onPrimary.withValues(alpha: 0.7)
                                  : DuodleTheme.outline,
                              width: 1.5,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.edit_outlined,
                                size: 13,
                                color: onPhoto
                                    ? DuodleTheme.onPrimary
                                    : DuodleTheme.primary,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                'Ubah',
                                style: DuodleTheme.listTitle.copyWith(
                                  color: onPhoto
                                      ? DuodleTheme.onPrimary
                                      : DuodleTheme.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TappableAvatar extends StatelessWidget {
  const _TappableAvatar({
    required this.child,
    required this.semanticLabel,
    this.onTap,
  });

  final Widget child;
  final String semanticLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    if (onTap == null) return child;
    // The 72 dp disc plus the name/handle column already exceeds the 48 dp
    // minimum; the InkWell keeps the whole block hit-testable.
    return Semantics(
      button: true,
      label: semanticLabel,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(DuodleTheme.cardRadius),
        child: child,
      ),
    );
  }
}

class _AvatarColumn extends StatelessWidget {
  const _AvatarColumn({
    required this.name,
    required this.handle,
    required this.iconColor,
    required this.onPhoto,
    required this.textColor,
    required this.subColor,
  });

  final String name;
  final String handle;
  final Color iconColor;
  final bool onPhoto;
  final Color textColor;
  final Color subColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            color: DuodleTheme.ink,
            shape: BoxShape.circle,
            border: Border.all(
              color: onPhoto
                  ? DuodleTheme.onPrimary.withValues(alpha: 0.7)
                  : DuodleTheme.vanilla,
              width: 3,
            ),
          ),
          child: Icon(Icons.person_outline, size: 32, color: iconColor),
        ),
        const SizedBox(height: 6),
        Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: DuodleTheme.listTitle.copyWith(color: textColor),
        ),
        Text(
          handle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: DuodleTheme.listSubtitle.copyWith(color: subColor),
        ),
      ],
    );
  }
}

/// Small circular action button readable over photo or paper.
class _CoverActionButton extends StatelessWidget {
  const _CoverActionButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    required this.onPhoto,
    this.busy = false,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool onPhoto;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final bg = onPhoto
        ? DuodleTheme.ink.withValues(alpha: 0.35)
        : DuodleTheme.vanilla;
    final fg = onPhoto ? DuodleTheme.onPrimary : DuodleTheme.primary;
    return SizedBox(
      width: 48,
      height: 48,
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        style: IconButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
        ),
        icon: busy
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Icon(icon, size: 18),
      ),
    );
  }
}
