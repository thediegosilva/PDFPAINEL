import 'package:material_ui/material_ui.dart';

import '../../core/tools.dart';
import 'collection_tools.dart';
import 'edit_tools.dart';
import 'page_tools.dart';
import 'qr_tool.dart';
import 'reader_tool.dart';
import 'security_tools.dart';

/// Tela de cada ferramenta, pelo slug do registro.
Widget toolScreen(ToolDefinition tool) => switch (tool.slug) {
      'juntar-pdf' => MergeTool(tool),
      'dividir-pdf' => SplitTool(tool),
      'remover-paginas' => RemovePagesTool(tool),
      'extrair-paginas' => ExtractPagesTool(tool),
      'organizar-pdf' => OrganizeTool(tool),
      'comprimir-pdf' => CompressTool(tool),
      'jpg-para-pdf' => ImagesToPdfTool(tool),
      'pdf-para-jpg' => PdfToImagesTool(tool),
      'pdf-para-texto' => PdfToTextTool(tool),
      'office-para-pdf' => OfficeToPdfTool(tool),
      'girar-pdf' => RotateTool(tool),
      'numeros-de-pagina' => PageNumbersTool(tool),
      'marca-dagua' => WatermarkTool(tool),
      'editar-metadados' => MetadataTool(tool),
      'assinar-pdf' => SignTool(tool),
      'proteger-pdf' => ProtectTool(tool),
      'desbloquear-pdf' => UnlockTool(tool),
      'ler-pdf' => ReaderTool(tool),
      'ler-qr-code' => QrTool(tool),
      _ => throw ArgumentError('Ferramenta sem tela: ${tool.slug}'),
    };
