import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../pdf/pdf_ops.dart';
import '../theme.dart';

/// Mantém um documento PDFium aberto enquanto o widget existir (para miniaturas).
class PdfDocHolder extends StatefulWidget {
  const PdfDocHolder({super.key, required this.bytes, required this.builder});

  final Uint8List bytes;
  final Widget Function(BuildContext context, PdfDocument? doc) builder;

  @override
  State<PdfDocHolder> createState() => _PdfDocHolderState();
}

class _PdfDocHolderState extends State<PdfDocHolder> {
  PdfDocument? _doc;

  @override
  void initState() {
    super.initState();
    _open();
  }

  @override
  void didUpdateWidget(PdfDocHolder old) {
    super.didUpdateWidget(old);
    if (!identical(old.bytes, widget.bytes)) {
      _doc?.dispose();
      _doc = null;
      _open();
    }
  }

  Future<void> _open() async {
    final bytes = widget.bytes;
    try {
      final doc = await openPdf(bytes);
      if (!mounted || !identical(bytes, widget.bytes)) {
        await doc.dispose();
        return;
      }
      setState(() => _doc = doc);
    } catch (_) {
      // Sem miniaturas; a ferramenta continua utilizável.
    }
  }

  @override
  void dispose() {
    _doc?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _doc);
}

/// Miniatura de uma página, com rotação extra opcional (múltiplo de 90°).
class PageThumb extends StatelessWidget {
  const PageThumb({super.key, required this.doc, required this.pageNumber, this.rotation = 0, this.dim = false});

  final PdfDocument? doc;
  final int pageNumber;
  final int rotation;
  final bool dim;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final d = doc;
    if (d == null || pageNumber < 1 || pageNumber > d.pages.length) {
      return AspectRatio(
        aspectRatio: 3 / 4,
        child: DecoratedBox(decoration: BoxDecoration(color: c.surface3, borderRadius: BorderRadius.circular(6))),
      );
    }
    final page = d.pages[pageNumber - 1];
    final turns = normalizeAngle(rotation) ~/ 90;
    final rot = PdfPageRotation.values[(page.rotation.index + turns) % 4];
    final swap = turns.isOdd;
    final aspect = swap ? page.height / page.width : page.width / page.height;
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 150),
      opacity: dim ? 0.4 : 1,
      child: AspectRatio(
        aspectRatio: 3 / 4,
        child: Center(
          child: AspectRatio(
            aspectRatio: aspect,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.15), blurRadius: 3)],
              ),
              child: PdfPageView(document: d, pageNumber: pageNumber, rotationOverride: rot, maximumDpi: 96),
            ),
          ),
        ),
      ),
    );
  }
}
