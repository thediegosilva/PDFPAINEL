import 'package:flutter/foundation.dart';
import 'package:gal/gal.dart';

import 'file_io.dart';

const galleryAlbum = 'PDFPAINEL';

/// Só no celular existe "galeria"; no computador e na web salvamos arquivos.
bool get canSaveToGallery => !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

bool isGalleryImage(OutputFile f) => RegExp(r'\.(jpe?g|png)$', caseSensitive: false).hasMatch(f.name);

class GalleryError implements Exception {
  const GalleryError(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Salva as imagens no álbum PDFPAINEL, pedindo permissão se preciso.
Future<void> saveToGallery(List<OutputFile> files, {void Function(int done)? onProgress}) async {
  try {
    if (!await Gal.hasPermission(toAlbum: true) && !await Gal.requestPermission(toAlbum: true)) {
      throw const GalleryError('Permita o acesso às fotos nas configurações do aparelho para salvar na galeria.');
    }
    for (var i = 0; i < files.length; i++) {
      final f = files[i];
      final dot = f.name.lastIndexOf('.');
      await Gal.putImageBytes(f.bytes, album: galleryAlbum, name: dot > 0 ? f.name.substring(0, dot) : f.name);
      onProgress?.call(i + 1);
    }
  } on GalException catch (e) {
    throw GalleryError(switch (e.type) {
      GalExceptionType.permissionDenied => 'Permita o acesso às fotos nas configurações do aparelho para salvar na galeria.',
      GalExceptionType.notEnoughSpace => 'Não há espaço suficiente no aparelho.',
      GalExceptionType.notSupportedFormat => 'Formato de imagem não suportado pela galeria.',
      _ => 'Não foi possível salvar na galeria.',
    });
  }
}

/// Abre o app de galeria do aparelho.
Future<void> openGallery() => Gal.open();
