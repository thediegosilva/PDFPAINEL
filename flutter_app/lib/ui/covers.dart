import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../core/tools.dart';

/// Capas (pôsteres 2:3) das ferramentas.
///
/// Para adicionar uma capa: salve `assets/covers/<slug>.jpg` (ex.:
/// `assets/covers/juntar-pdf.jpg`, de preferência 720×1080) e recompile.
/// Ferramentas sem capa usam a arte gerada pelo app.
abstract final class Covers {
  static Set<String> _slugs = {};

  static Future<void> load() async {
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      _slugs = {
        for (final a in manifest.listAssets())
          if (a.startsWith('assets/covers/') && a.endsWith('.jpg')) a.substring(14, a.length - 4),
      };
    } catch (_) {
      _slugs = {};
    }
  }

  static String? of(ToolDefinition t) => _slugs.contains(t.slug) ? 'assets/covers/${t.slug}.jpg' : null;

  @visibleForTesting
  static set slugs(Set<String> value) => _slugs = value;
}
