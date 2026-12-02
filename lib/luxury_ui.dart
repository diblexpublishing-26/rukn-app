import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'gulf_themes.dart';

class RuknHaptics {
  static void light() {
    HapticFeedback.lightImpact();
  }

  static void selection() {
    HapticFeedback.selectionClick();
  }

  static void medium() {
    HapticFeedback.mediumImpact();
  }
}

class RuknSpringButton extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scaleDown;
  final bool enableHaptic;

  const RuknSpringButton({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.scaleDown = 0.96,
    this.enableHaptic = true,
  });

  @override
  State<RuknSpringButton> createState() => _RuknSpringButtonState();
}

class _RuknSpringButtonState extends State<RuknSpringButton> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value && mounted) {
      setState(() => _pressed = value);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onTap != null ? (_) => _setPressed(true) : null,
      onTapUp: widget.onTap != null ? (_) => _setPressed(false) : null,
      onTapCancel: widget.onTap != null ? () => _setPressed(false) : null,
      onTap: widget.onTap != null
          ? () {
              if (widget.enableHaptic) RuknHaptics.light();
              widget.onTap!();
            }
          : null,
      onLongPress: widget.onLongPress != null
          ? () {
              _setPressed(false);
              if (widget.enableHaptic) RuknHaptics.medium();
              widget.onLongPress!();
            }
          : null,
      child: AnimatedScale(
        scale: _pressed ? widget.scaleDown : 1.0,
        duration: const Duration(milliseconds: 115),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

class RuknSlidingSwitchRow extends StatelessWidget {
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final AppSettingsController settings;
  final IconData? leadingIcon;

  const RuknSlidingSwitchRow({
    super.key,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
    required this.settings,
    this.leadingIcon,
  });

  @override
  Widget build(BuildContext context) {
    final activeColor = settings.primaryColor;
    final goldColor = settings.accentColor;

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () {
        RuknHaptics.selection();
        onChanged(!value);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10.0, horizontal: 6.0),
        child: Row(
          children: [
            _buildSlidingSwitch(activeColor, goldColor),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontFamily: settings.fontFamily,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: settings.textMainColor,
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: TextStyle(
                        fontFamily: settings.fontFamily,
                        fontSize: 12.5,
                        color: settings.textSubColor,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (leadingIcon != null) ...[
              const SizedBox(width: 8),
              Icon(
                leadingIcon,
                size: 20,
                color: settings.accentColor,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSlidingSwitch(Color activeColor, Color goldColor) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 210),
      curve: Curves.easeOutCubic,
      width: 50,
      height: 28,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: value
            ? activeColor
            : (settings.isDarkMode
                ? Colors.white.withOpacity(0.14)
                : Colors.black.withOpacity(0.12)),
        border: Border.all(
          color: value ? goldColor : Colors.transparent,
          width: 1.2,
        ),
      ),
      child: AnimatedAlign(
        duration: const Duration(milliseconds: 210),
        curve: Curves.easeOutBack,
        alignment: value ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: value ? goldColor : Colors.white,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.22),
                blurRadius: 4,
                offset: const Offset(0, 1),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<T?> showRuknModalDialog<T>({
  required BuildContext context,
  required AppSettingsController settings,
  required Widget Function(BuildContext ctx) builder,
  bool barrierDismissible = true,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel: 'RuknDialog',
    barrierColor: Colors.black.withOpacity(0.58),
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (ctx, anim1, anim2) {
      return Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
              child: Material(
                color: Colors.transparent,
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 460),
                  decoration: BoxDecoration(
                    color: settings.cardColor,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: settings.accentColor.withOpacity(0.55),
                      width: 1.3,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.28),
                        blurRadius: 24,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(21),
                    child: builder(ctx),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
    transitionBuilder: (ctx, anim, secondaryAnim, child) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutBack);
      return ScaleTransition(
        scale: Tween<double>(begin: 0.92, end: 1.0).animate(curved),
        child: FadeTransition(
          opacity: anim,
          child: child,
        ),
      );
    },
  );
}

void showRuknToast(
  BuildContext context,
  AppSettingsController settings,
  String message, {
  bool isError = false,
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger.clearSnackBars();
  messenger.showSnackBar(
    SnackBar(
      backgroundColor:
          isError ? const Color(0xFFB91C1C) : settings.primaryDarkColor,
      duration: const Duration(milliseconds: 2200),
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 18),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: isError ? Colors.redAccent : settings.accentColor,
          width: 1.1,
        ),
      ),
      content: Row(
        children: [
          Icon(
            isError ? Icons.error_outline_rounded : Icons.check_circle_outline_rounded,
            color: isError ? Colors.white : settings.accentColor,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontFamily: settings.fontFamily,
                color: Colors.white,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}


class RuknPageRoute<T> extends PageRouteBuilder<T> {
  final WidgetBuilder builder;

  RuknPageRoute({required this.builder})
      : super(
          transitionDuration: const Duration(milliseconds: 240),
          reverseTransitionDuration: const Duration(milliseconds: 200),
          pageBuilder: (context, animation, secondaryAnimation) =>
              builder(context),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final curved = CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
              reverseCurve: Curves.easeInCubic,
            );
            return FadeTransition(
              opacity: curved,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(-0.04, 0.0),
                  end: Offset.zero,
                ).animate(curved),
                child: child,
              ),
            );
          },
        );
}
