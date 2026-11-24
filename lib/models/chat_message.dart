import 'dart:convert';
import '../utils/message_content_cleaner.dart';

enum MessageStatus {
  sending,
  sent,
  delivered,
  read,
  failed,
}

class ChatMessage {
  final String id;
  final String conversationId;
  final String senderId;
  final String receiverId;
  final String senderName;
  final String content;
  final DateTime timestamp;
  final MessageStatus status;
  final bool isMine;
  final String? attachmentUrl;
  final String? replyToMessageId;
  final String? replyToSenderName;
  final String? replyToContent;

  ChatMessage({
    required this.id,
    this.conversationId = 'default_conversation',
    required this.senderId,
    required this.receiverId,
    required this.senderName,
    required String content,
    required this.timestamp,
    this.status = MessageStatus.sent,
    required this.isMine,
    this.attachmentUrl,
    this.replyToMessageId,
    this.replyToSenderName,
    this.replyToContent,
  }) : content = cleanContent(content);

  /// Remueve cualquier prefijo técnico [reply:...], objetos JSON o tags del texto legible del mensaje
  static String cleanContent(dynamic raw) {
    if (raw == null) return '';
    final str = raw.toString().trim();
    if (str.isEmpty) return '';

    // Si es un tag de sticker o gif nativo, mantenerlo para que el bubble handler lo identifique
    if ((str.startsWith('[sticker:') && str.endsWith(']')) ||
        (str.startsWith('[gif:') && str.endsWith(']'))) {
      return str;
    }

    final parsed = MessageContentCleaner.parsePayload(raw);
    if (parsed.cleanText.isNotEmpty) {
      return parsed.cleanText;
    }
    if (parsed.isSticker) {
      return '[sticker:${parsed.stickerUrlOrId ?? ''}]';
    }
    if (parsed.isGif) {
      return '[gif:${parsed.gifUrl ?? ''}]';
    }
    return '';
  }

  /// Determina si el mensaje contiene una respuesta/cita citada
  bool get hasReply =>
      replyToContent != null && replyToContent!.trim().isNotEmpty;

  /// Texto descriptivo resumido para mostrar cuando se cita este mensaje
  String get quoteSnippet {
    if (isSticker) return '🏷️ Sticker';
    if (isGif) return '🎬 GIF';
    final clean = MessageContentCleaner.cleanPreviewText(content, attachmentUrl: attachmentUrl);
    if (clean.isEmpty) return 'Archivo adjunto';
    return clean;
  }

  /// Empaqueta el prefijo de metadatos de respuesta dentro del campo content para persistencia agnóstica de base de datos
  static String encodeContentWithReply({
    required String? replyToMessageId,
    required String? replyToSenderName,
    required String? replyToContent,
    required String content,
  }) {
    if (replyToContent == null || replyToContent.trim().isEmpty) {
      return content;
    }
    final meta = jsonEncode({
      'id': replyToMessageId ?? '',
      'sender': replyToSenderName ?? '',
      'text': MessageContentCleaner.cleanPreviewText(replyToContent).trim(),
    });
    return '[reply:$meta]\n${cleanContent(content)}';
  }

  /// Texto formateado del mensaje citado
  String get replySnippet {
    if (replyToContent == null) return '';
    return MessageContentCleaner.cleanPreviewText(replyToContent);
  }

  /// Determina si el mensaje corresponde a un Sticker
  bool get isSticker {
    if (attachmentUrl != null && attachmentUrl!.startsWith('sticker:')) {
      return true;
    }
    final trimmed = content.trim();
    if (trimmed.startsWith('[sticker:') && trimmed.endsWith(']')) {
      return true;
    }
    if (trimmed.startsWith('{') && trimmed.endsWith('}')) {
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is Map &&
            (decoded['type'] == 'sticker' ||
                decoded.containsKey('stickerUrl') ||
                decoded.containsKey('sticker'))) {
          return true;
        }
      } catch (_) {}
    }
    return false;
  }

  /// Retorna la URL del sticker si es un sticker animado de internet (GIPHY / Tenor)
  String? get stickerUrl {
    final sId = stickerId;
    if (sId != null && (sId.startsWith('http://') || sId.startsWith('https://'))) {
      return sId;
    }
    if (attachmentUrl != null &&
        (attachmentUrl!.startsWith('http://') || attachmentUrl!.startsWith('https://')) &&
        (attachmentUrl!.contains('giphy.com') ||
            attachmentUrl!.contains('tenor.com') ||
            attachmentUrl!.contains('sticker'))) {
      return attachmentUrl;
    }
    return null;
  }

  /// Determina si el mensaje corresponde a un GIF animado o vídeo corto (excluyendo stickers)
  bool get isGif {
    if (isSticker) return false;
    if (attachmentUrl != null &&
        attachmentUrl!.isNotEmpty &&
        !attachmentUrl!.startsWith('sticker:')) {
      final lower = attachmentUrl!.toLowerCase();
      if (lower.contains('.gif') ||
          lower.contains('giphy.com') ||
          lower.contains('tenor.com') ||
          lower.contains('gph.is')) {
        return true;
      }
    }
    final trimmed = content.trim();
    if (trimmed.startsWith('[gif:') && trimmed.endsWith(']')) {
      return true;
    }
    if (trimmed.startsWith('{') && trimmed.endsWith('}')) {
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is Map && decoded['type'] == 'gif') {
          return true;
        }
      } catch (_) {}
    }
    return false;
  }

  /// Obtiene la URL multimedia del GIF o imagen
  String? get mediaUrl {
    if (attachmentUrl != null &&
        attachmentUrl!.isNotEmpty &&
        !attachmentUrl!.startsWith('sticker:')) {
      return attachmentUrl;
    }
    final trimmed = content.trim();
    if (trimmed.startsWith('[gif:') && trimmed.endsWith(']')) {
      return trimmed.substring(5, trimmed.length - 1);
    }
    if (trimmed.startsWith('{') && trimmed.endsWith('}')) {
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is Map) {
          final gUrl = decoded['url'] ?? decoded['gifUrl'];
          if (gUrl != null) return gUrl.toString();
        }
      } catch (_) {}
    }
    return null;
  }

  /// Extrae el identificador o URL del sticker si aplica
  String? get stickerId {
    if (attachmentUrl != null && attachmentUrl!.startsWith('sticker:')) {
      return attachmentUrl!.substring(8);
    }
    final trimmed = content.trim();
    if (trimmed.startsWith('[sticker:') && trimmed.endsWith(']')) {
      return trimmed.substring(9, trimmed.length - 1);
    }
    if (trimmed.startsWith('{') && trimmed.endsWith('}')) {
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is Map) {
          final sId = decoded['url'] ??
              decoded['stickerUrl'] ??
              decoded['id'] ??
              decoded['sticker'];
          if (sId != null) return sId.toString();
        }
      } catch (_) {}
    }
    return null;
  }

  factory ChatMessage.fromJson(Map<String, dynamic> json,
      {String? currentUserId}) {
    final sender =
        (json['senderId'] ?? json['sender'] ?? json['from'] ?? '').toString().trim();
    final isMineMsg = json['isMine'] == true ||
        (currentUserId != null &&
            currentUserId.trim().isNotEmpty &&
            sender.toLowerCase() == currentUserId.trim().toLowerCase());

    MessageStatus parseStatus(dynamic raw) {
      if (json['isRead'] == true || json['read'] == true) return MessageStatus.read;
      final s = raw?.toString().toLowerCase();
      if (s == 'read' || s == 'visto') return MessageStatus.read;
      if (s == 'delivered' || s == 'entregado') return MessageStatus.delivered;
      if (s == 'sending' || s == 'enviando') return MessageStatus.sending;
      if (s == 'failed' || s == 'fallido' || s == 'error') return MessageStatus.failed;
      return MessageStatus.sent;
    }

    final convId = (json['conversationId'] ??
            json['contractId'] ??
            json['roomId'] ??
            'default_conversation')
        .toString();

    final rawAttachment =
        json['attachmentUrl'] ?? json['attachment'] ?? json['imageUrl'];

    String? replyId = json['replyToMessageId']?.toString() ??
        json['replyTo']?.toString() ??
        json['reply_to_message_id']?.toString();
    String? replySender = json['replyToSenderName']?.toString() ??
        json['reply_to_sender_name']?.toString() ??
        json['replySenderName']?.toString();
    String? replyText = json['replyToContent']?.toString() ??
        json['reply_to_content']?.toString() ??
        json['replyContent']?.toString() ??
        json['replySnippet']?.toString();

    final rawPayload =
        json['content'] ?? json['message'] ?? json['text'] ?? '';

    final parsed = MessageContentCleaner.parsePayload(
      rawPayload,
      attachmentUrl: rawAttachment?.toString(),
      explicitReplyId: replyId,
      explicitReplySender: replySender,
      explicitReplyText: replyText,
    );

    String? finalAttachment = rawAttachment?.toString();
    if (parsed.isSticker) {
      final ref = parsed.stickerUrlOrId;
      if (ref != null && ref.isNotEmpty) {
        finalAttachment = ref.startsWith('http') ? ref : 'sticker:$ref';
      }
    } else if (parsed.isGif) {
      if (parsed.gifUrl != null && parsed.gifUrl!.isNotEmpty) {
        finalAttachment = parsed.gifUrl;
      }
    }

    String resolvedContent = parsed.cleanText;
    if (resolvedContent.isEmpty) {
      if (parsed.isSticker) {
        resolvedContent = '[sticker:${parsed.stickerUrlOrId ?? ''}]';
      } else if (parsed.isGif) {
        resolvedContent = '[gif:${parsed.gifUrl ?? ''}]';
      }
    }

    return ChatMessage(
      id: (json['id'] ??
              json['_id'] ??
              json['messageId'] ??
              DateTime.now().millisecondsSinceEpoch.toString())
          .toString(),
      conversationId: convId,
      senderId: sender,
      receiverId: (json['receiverId'] ?? json['recipient'] ?? json['to'] ?? '')
          .toString(),
      senderName: (json['senderName'] ?? json['name'] ?? 'Usuario').toString(),
      content: resolvedContent,
      timestamp: json['timestamp'] != null
          ? DateTime.tryParse(json['timestamp'].toString()) ?? DateTime.now()
          : (json['createdAt'] != null
              ? DateTime.tryParse(json['createdAt'].toString()) ??
                  DateTime.now()
              : DateTime.now()),
      status: parseStatus(json['status']),
      isMine: isMineMsg,
      attachmentUrl: finalAttachment,
      replyToMessageId: parsed.replyId ?? replyId,
      replyToSenderName: parsed.replySender ?? replySender,
      replyToContent: parsed.replyText ?? replyText,
    );
  }

  Map<String, dynamic> toJson() {
    final effectiveContent = hasReply && !content.startsWith('[reply:')
        ? ChatMessage.encodeContentWithReply(
            replyToMessageId: replyToMessageId,
            replyToSenderName: replyToSenderName,
            replyToContent: replyToContent,
            content: content,
          )
        : content;

    return {
      'id': id,
      'conversationId': conversationId,
      'contractId': conversationId,
      'senderId': senderId,
      'receiverId': receiverId,
      'senderName': senderName,
      'content': effectiveContent,
      'message': effectiveContent,
      'timestamp': timestamp.toIso8601String(),
      'status': status.name,
      'isMine': isMine,
      if (attachmentUrl != null) 'attachmentUrl': attachmentUrl,
      if (replyToMessageId != null) 'replyToMessageId': replyToMessageId,
      if (replyToSenderName != null) 'replyToSenderName': replyToSenderName,
      if (replyToContent != null) 'replyToContent': replyToContent,
    };
  }

  ChatMessage copyWith({
    String? id,
    String? conversationId,
    String? senderId,
    String? receiverId,
    String? senderName,
    String? content,
    DateTime? timestamp,
    MessageStatus? status,
    bool? isMine,
    String? attachmentUrl,
    String? replyToMessageId,
    String? replyToSenderName,
    String? replyToContent,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      conversationId: conversationId ?? this.conversationId,
      senderId: senderId ?? this.senderId,
      receiverId: receiverId ?? this.receiverId,
      senderName: senderName ?? this.senderName,
      content: content ?? this.content,
      timestamp: timestamp ?? this.timestamp,
      status: status ?? this.status,
      isMine: isMine ?? this.isMine,
      attachmentUrl: attachmentUrl ?? this.attachmentUrl,
      replyToMessageId: replyToMessageId ?? this.replyToMessageId,
      replyToSenderName: replyToSenderName ?? this.replyToSenderName,
      replyToContent: replyToContent ?? this.replyToContent,
    );
  }

  String get formattedTime {
    final hour = timestamp.hour.toString().padLeft(2, '0');
    final minute = timestamp.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}
