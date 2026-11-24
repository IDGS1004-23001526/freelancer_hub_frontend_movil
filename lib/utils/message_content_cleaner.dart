import 'dart:convert';

class ParsedMessageContent {
  final String cleanText;
  final bool isSticker;
  final String? stickerUrlOrId;
  final bool isGif;
  final String? gifUrl;
  final String? replyId;
  final String? replySender;
  final String? replyText;

  const ParsedMessageContent({
    required this.cleanText,
    this.isSticker = false,
    this.stickerUrlOrId,
    this.isGif = false,
    this.gifUrl,
    this.replyId,
    this.replySender,
    this.replyText,
  });
}

/// Utilidad central para limpiar, sanitizar y formatear contenidos de mensajes,
/// respuestas citadas, stickers y notificaciones en tiempo real, evitando que
/// cadenas JSON o etiquetas técnicas [reply:...] o [sticker:...] se filtren a la UI.
class MessageContentCleaner {
  /// Limpia y obtiene una vista previa legible para humanos (ideal para banners,
  /// centro de notificaciones, notificaciones push del sistema y preview de conversaciones).
  static String cleanPreviewText(dynamic raw, {String? attachmentUrl}) {
    if (raw == null) {
      return _fallbackForAttachment(attachmentUrl);
    }

    // 1. Si viene como un Map de Dart
    if (raw is Map) {
      final type = raw['type']?.toString().toLowerCase();
      if (type == 'sticker' || raw.containsKey('stickerUrl') || raw.containsKey('sticker')) {
        return '🏷️ Sticker';
      }
      if (type == 'gif') {
        return '🎬 GIF';
      }

      final textVal = raw['text'] ??
          raw['message'] ??
          raw['content'] ??
          raw['value'] ??
          raw['body'] ??
          raw['preview'];
      if (textVal != null) {
        return cleanPreviewText(textVal, attachmentUrl: attachmentUrl);
      }

      if (raw.containsKey('title') && raw.containsKey('body')) {
        return '${raw['title']}: ${cleanPreviewText(raw['body'])}';
      }

      if (raw.values.isNotEmpty) {
        return cleanPreviewText(raw.values.first, attachmentUrl: attachmentUrl);
      }
      return _fallbackForAttachment(attachmentUrl);
    }

    String s = raw.toString().trim();
    if (s.isEmpty) {
      return _fallbackForAttachment(attachmentUrl);
    }

    // 2. Si es sticker en formato tag [sticker:...] o sticker:...
    if (s.startsWith('[sticker:') && s.endsWith(']')) {
      return '🏷️ Sticker';
    }
    if (s.startsWith('sticker:')) {
      return '🏷️ Sticker';
    }
    if (s.startsWith('[gif:') && s.endsWith(']')) {
      return '🎬 GIF';
    }

    // 3. Remover prefijos técnicos de respuesta [reply:{...}]
    while (s.startsWith('[reply:')) {
      final closeIdx = s.indexOf(']');
      if (closeIdx != -1) {
        s = s.substring(closeIdx + 1).trim();
      } else {
        break;
      }
    }

    // 4. Si el contenido viene serializado como JSON
    if (s.startsWith('{') && s.endsWith('}')) {
      try {
        final decoded = jsonDecode(s);
        if (decoded is Map) {
          return cleanPreviewText(decoded, attachmentUrl: attachmentUrl);
        }
      } catch (_) {
        // Si no es JSON estricto pero tiene formato {value...} o {message...}
        final match = RegExp(
          r'(?:message|text|content|value|body)[.:\s"]+([^"\}\]]+)',
          caseSensitive: false,
        ).firstMatch(s);
        if (match != null) {
          final extracted = match.group(1)?.replaceAll('"', '').trim() ?? '';
          if (extracted.isNotEmpty) return extracted;
        }
      }
    }

    if (s.isEmpty) {
      return _fallbackForAttachment(attachmentUrl);
    }

    // Si aún contiene [sticker:] o [gif:] en alguna parte
    if (s.contains('[sticker:')) return '🏷️ Sticker';
    if (s.contains('[gif:')) return '🎬 GIF';

    return s;
  }

  static String _fallbackForAttachment(String? attachmentUrl) {
    if (attachmentUrl != null && attachmentUrl.isNotEmpty) {
      if (attachmentUrl.startsWith('sticker:') || attachmentUrl.contains('sticker')) {
        return '🏷️ Sticker';
      }
      final lower = attachmentUrl.toLowerCase();
      if (lower.contains('.gif') || lower.contains('giphy.com') || lower.contains('tenor.com')) {
        return '🎬 GIF';
      }
      return '📷 Imagen adjunta';
    }
    return 'Nuevo mensaje';
  }

  /// Parsea a profundidad un mensaje crudo desglosando si es sticker, GIF, respuesta citada
  /// o texto puro, asegurando que la UI de ChatScreen renderice el widget visual correcto.
  static ParsedMessageContent parsePayload(
    dynamic rawContent, {
    String? attachmentUrl,
    String? explicitReplyId,
    String? explicitReplySender,
    String? explicitReplyText,
  }) {
    String resolvedText = (rawContent ?? '').toString().trim();
    bool isSticker = false;
    String? stickerRef;
    bool isGif = false;
    String? gifRef;
    String? rId = explicitReplyId;
    String? rSender = explicitReplySender;
    String? rText = explicitReplyText;

    // Verificar si el attachment ya indica sticker o gif
    if (attachmentUrl != null && attachmentUrl.isNotEmpty) {
      if (attachmentUrl.startsWith('sticker:')) {
        isSticker = true;
        stickerRef = attachmentUrl.substring(8);
      } else {
        final lower = attachmentUrl.toLowerCase();
        if (lower.contains('.gif') || lower.contains('giphy.com') || lower.contains('tenor.com')) {
          isGif = true;
          gifRef = attachmentUrl;
        }
      }
    }

    // 1. Si rawContent es un Map de Dart
    if (rawContent is Map) {
      final type = rawContent['type']?.toString().toLowerCase();
      if (type == 'sticker' || rawContent.containsKey('stickerUrl') || rawContent.containsKey('sticker')) {
        isSticker = true;
        stickerRef = (rawContent['url'] ?? rawContent['stickerUrl'] ?? rawContent['id'] ?? rawContent['sticker'])?.toString();
      } else if (type == 'gif') {
        isGif = true;
        gifRef = (rawContent['url'] ?? rawContent['gifUrl'])?.toString();
      }

      if (rawContent.containsKey('replyTo') || rawContent.containsKey('reply')) {
        final rep = rawContent['replyTo'] ?? rawContent['reply'];
        if (rep is Map) {
          rId ??= rep['id']?.toString();
          rSender ??= (rep['sender'] ?? rep['senderName'] ?? rep['name'])?.toString();
          rText ??= cleanPreviewText(rep['text'] ?? rep['content'] ?? rep['message']);
        }
      }

      resolvedText = (rawContent['text'] ?? rawContent['content'] ?? rawContent['message'] ?? '').toString();
    }
    // 2. Si rawContent es un String con JSON
    else if (resolvedText.startsWith('{') && resolvedText.endsWith('}')) {
      try {
        final decoded = jsonDecode(resolvedText);
        if (decoded is Map) {
          return parsePayload(
            decoded,
            attachmentUrl: attachmentUrl,
            explicitReplyId: rId,
            explicitReplySender: rSender,
            explicitReplyText: rText,
          );
        }
      } catch (_) {}
    }

    // 3. Procesar prefijos [reply:...]
    while (resolvedText.startsWith('[reply:')) {
      final closeIdx = resolvedText.indexOf(']');
      if (closeIdx != -1) {
        final metaRaw = resolvedText.substring(7, closeIdx);
        try {
          final decoded = jsonDecode(metaRaw);
          if (decoded is Map) {
            rId ??= decoded['id']?.toString();
            rSender ??= decoded['sender']?.toString();
            rText ??= cleanPreviewText(decoded['text'] ?? decoded['content']);
          }
        } catch (_) {}
        resolvedText = resolvedText.substring(closeIdx + 1).trimLeft();
      } else {
        break;
      }
    }

    // 4. Detectar tags de sticker [sticker:...]
    if (resolvedText.startsWith('[sticker:') && resolvedText.endsWith(']')) {
      isSticker = true;
      stickerRef = resolvedText.substring(9, resolvedText.length - 1);
      resolvedText = '';
    } else if (resolvedText.startsWith('[gif:') && resolvedText.endsWith(']')) {
      isGif = true;
      gifRef = resolvedText.substring(5, resolvedText.length - 1);
      resolvedText = '';
    }

    return ParsedMessageContent(
      cleanText: resolvedText,
      isSticker: isSticker,
      stickerUrlOrId: stickerRef,
      isGif: isGif,
      gifUrl: gifRef,
      replyId: rId,
      replySender: rSender,
      replyText: rText != null ? cleanPreviewText(rText) : null,
    );
  }
}
