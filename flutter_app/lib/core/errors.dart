/// Erros de domínio com mensagem pronta para exibir ao usuário (pt-BR).
library;

enum PdfErrorCode {
  encrypted,
  invalidPdf,
  invalidImage,
  emptySelection,
  invalidRange,
  unsupportedChars,
  noPagesLeft,
  noText,
  tooLarge,
  wrongPassword,
}

class PdfError implements Exception {
  const PdfError(this.code, this.message);

  final PdfErrorCode code;
  final String message;

  @override
  String toString() => 'PdfError(${code.name}): $message';
}

/// Erro devolvido pela API do servidor do PDFPAINEL.
class ApiClientError implements Exception {
  const ApiClientError(this.message, {this.status = 0, this.code});

  final String message;
  final int status;
  final String? code;

  @override
  String toString() => 'ApiClientError($status, $code): $message';
}

/// Sinaliza que o usuário cancelou a operação.
class CancelledError implements Exception {
  const CancelledError();
}

/// Converte qualquer erro em uma mensagem amigável.
String toUserMessage(Object e) {
  if (e is PdfError) return e.message;
  if (e is ApiClientError) return e.message;
  final text = e.toString();
  if (RegExp('password|encrypt', caseSensitive: false).hasMatch(text)) {
    return 'Este PDF está protegido por senha. Desbloqueie-o antes de usar esta ferramenta.';
  }
  if (RegExp('(Failed to parse|No PDF header|Invalid PDF|InvalidPDF|FPDF_ERR_FORMAT)', caseSensitive: false)
      .hasMatch(text)) {
    return 'Não foi possível ler este arquivo. Ele pode estar corrompido ou não ser um PDF válido.';
  }
  return 'Ocorreu um erro inesperado ao processar o arquivo. Tente novamente.';
}
