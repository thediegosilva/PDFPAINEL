import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Classes de tamanho de tela (as mesmas faixas do Material 3).
enum SizeClass { compact, medium, expanded }

SizeClass sizeClassOf(BuildContext context) {
  final w = MediaQuery.sizeOf(context).width;
  return w < 600
      ? SizeClass.compact
      : w < 1024
          ? SizeClass.medium
          : SizeClass.expanded;
}

/// Margem lateral das fileiras e do banner.
double edgeInset(BuildContext context) => switch (sizeClassOf(context)) {
      SizeClass.compact => 16,
      SizeClass.medium => 28,
      SizeClass.expanded => math.max(48, MediaQuery.sizeOf(context).width * 0.04),
    };

/// Celular e tablet em pé usam barra de navegação inferior.
bool usesBottomNav(BuildContext context) => MediaQuery.sizeOf(context).width < 840;

const topBarHeight = 64.0;

/// Altura ocupada pelo cabeçalho sobreposto (inclui a barra de status).
double headerExtent(BuildContext context) => topBarHeight + MediaQuery.paddingOf(context).top;
