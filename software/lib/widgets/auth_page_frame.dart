import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';

class AuthPageFrame extends StatelessWidget {
  final Widget child;
  const AuthPageFrame({super.key, required this.child});
  @override
  Widget build(BuildContext context) {
    const blue = Color(0xFF496F94);
    final base = Theme.of(context);
    final outline = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: Color(0xFFD9DEE3)),
    );
    return Theme(
      data: base.copyWith(
        textTheme: GoogleFonts.plusJakartaSansTextTheme(base.textTheme),
        colorScheme: base.colorScheme.copyWith(primary: blue, secondary: blue),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: blue,
            foregroundColor: Colors.white,
            minimumSize: const Size(88, 54),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: blue,
            minimumSize: const Size(88, 50),
            side: const BorderSide(color: blue),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(foregroundColor: blue),
        ),
        inputDecorationTheme: base.inputDecorationTheme.copyWith(
          filled: true,
          fillColor: const Color(0xFFFFFDFA),
          prefixIconColor: blue,
          suffixIconColor: blue,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 18,
          ),
          border: outline,
          enabledBorder: outline,
          focusedBorder: outline.copyWith(
            borderSide: const BorderSide(color: blue, width: 1.5),
          ),
        ),
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F1EB),
        resizeToAvoidBottomInset: true,
        body: Stack(
          fit: StackFit.expand,
          children: [
            const IgnorePointer(
              child: CustomPaint(painter: _AuthBackgroundPainter()),
            ),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxHeight < 700;
                  final padding = constraints.maxWidth < 360 ? 20.0 : 28.0;
                  return SingleChildScrollView(
                    physics: const ClampingScrollPhysics(),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight,
                      ),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: padding,
                          vertical: compact ? 18 : 36,
                        ),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 440),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(
                                      Icons.monitor_heart_outlined,
                                      color: blue,
                                      size: 32,
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      'GaitSense',
                                      style: TextStyle(
                                        fontSize: compact ? 26 : 30,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.midnight,
                                        letterSpacing: -0.8,
                                      ),
                                    ),
                                  ],
                                ),
                                SizedBox(height: compact ? 20 : 30),
                                child,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AuthBackgroundPainter extends CustomPainter {
  const _AuthBackgroundPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFFCF8), Color(0xFFF5F1EB), Color(0xFFE4ECF3)],
        ).createShader(rect),
    );
    for (var i = 0; i < 3; i++) {
      final d = i * 19.0;
      final bottom = Path()
        ..moveTo(0, h - 90 - d)
        ..cubicTo(w * .30, h - 70 - d, w * .42, h + 30 - d, w * .65, h - 45 - d)
        ..quadraticBezierTo(w * .85, h - 125 - d, w, h - 105 - d)
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close();
      canvas.drawPath(
        bottom,
        Paint()..color = const Color(0xFF496F94).withValues(alpha: .065),
      );
      final top = Path()
        ..moveTo(w * .48 - d, 0)
        ..quadraticBezierTo(w * .73, 95 + d, w, 105 + d)
        ..lineTo(w, 0)
        ..close();
      canvas.drawPath(
        top,
        Paint()..color = const Color(0xFF496F94).withValues(alpha: .045),
      );
    }
    final line = Paint()
      ..color = const Color(0xFF496F94).withValues(alpha: .10)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .7;
    for (var i = 0; i < 9; i++) {
      final d = i * 4.0;
      canvas.drawPath(
        Path()
          ..moveTo(0, h - 75 - d)
          ..cubicTo(w * .32, h - 40 - d, w * .48, h + 15 - d, w, h - 110 - d),
        line,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _AuthBackgroundPainter oldDelegate) => false;
}
