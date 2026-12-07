import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

import 'file_io.dart';

/// Desktop: escolhe uma pasta e grava todos os arquivos nela.
bool get canSaveToFolder =>
    const [TargetPlatform.windows, TargetPlatform.macOS, TargetPlatform.linux].contains(defaultTargetPlatform);

/// Retorna a pasta usada, ou null se o usuário cancelou.
Future<String?> saveAllToFolder(List<OutputFile> files, {void Function(int done)? onProgress}) async {
  final dir = await FilePicker.getDirectoryPath(dialogTitle: 'Escolha a pasta para salvar os arquivos');
  if (dir == null) return null;
  final names = uniqueNames(files);
  for (var i = 0; i < files.length; i++) {
    var target = File('$dir${Platform.pathSeparator}${names[i]}');
    // Nunca sobrescreve: acrescenta (2), (3)… se o nome já existir.
    var n = 2;
    while (await target.exists()) {
      final dot = names[i].lastIndexOf('.');
      final stem = dot > 0 ? names[i].substring(0, dot) : names[i];
      final ext = dot > 0 ? names[i].substring(dot) : '';
      target = File('$dir${Platform.pathSeparator}$stem ($n)$ext');
      n++;
    }
    await target.writeAsBytes(files[i].bytes, flush: true);
    onProgress?.call(i + 1);
  }
  return dir;
}
