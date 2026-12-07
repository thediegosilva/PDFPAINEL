import 'file_io.dart';

/// No navegador, "salvar separados" baixa um arquivo por vez.
bool get canSaveToFolder => true;

Future<String?> saveAllToFolder(List<OutputFile> files, {void Function(int done)? onProgress}) async {
  for (var i = 0; i < files.length; i++) {
    await saveOutput(files[i]);
    onProgress?.call(i + 1);
    // Intervalo para o navegador registrar cada download sem descartar nenhum.
    await Future<void>.delayed(const Duration(milliseconds: 350));
  }
  return 'Downloads';
}
