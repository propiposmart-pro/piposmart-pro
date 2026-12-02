import 'package:flutter/material.dart';

const authRed = Color(0xFFC91C39);

Widget withAuthTheme(BuildContext context, Widget child) {
  final theme = Theme.of(context);
  final input = theme.inputDecorationTheme;
  return Theme(
    data: theme.copyWith(
      primaryColor: authRed,
      colorScheme: theme.colorScheme.copyWith(primary: authRed),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: authRed,
        selectionHandleColor: authRed,
        selectionColor: authRed.withValues(alpha: 0.22),
      ),
      inputDecorationTheme: input.copyWith(
        focusedBorder: input.focusedBorder?.copyWith(
          borderSide: const BorderSide(color: authRed, width: 1.4),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: theme.elevatedButtonTheme.style?.copyWith(
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? authRed.withValues(alpha: 0.45)
                : authRed,
          ),
          overlayColor: ElevatedButton.styleFrom(
            overlayColor: Colors.white,
          ).overlayColor,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: authRed),
      ),
      progressIndicatorTheme: theme.progressIndicatorTheme.copyWith(
        color: authRed,
      ),
    ),
    child: child,
  );
}
