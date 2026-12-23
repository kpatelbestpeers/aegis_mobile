import 'dart:convert';

enum MessageType { text, image, video, audio, viewOnce, system, sticker }
enum DeliveryStatus { pending, sent, delivered, read }

class MessageModel {
  final String id;
  final String conversationId;
  final String senderId;
  final String? senderNickname;
  final String recipientId;
  final String? groupId;
  final String content;
  final MessageType type;
  final DateTime timestamp;
  final DeliveryStatus status;
  final bool isFromMe;
  final bool isViewOnce;
  final bool isRevealed;
  final String? ephemeralDeliveryToken;
  final String? cryptographicSignature;
  final int? ratchetSequenceNumber;

  MessageModel({
    required this.id,
    required this.conversationId,
    required this.senderId,
    this.senderNickname,
    required this.recipientId,
    this.groupId,
    required this.content,
    required this.type,
    required this.timestamp,
    required this.status,
    required this.isFromMe,
    this.isViewOnce = false,
    this.isRevealed = false,
    this.ephemeralDeliveryToken,
    this.cryptographicSignature,
    this.ratchetSequenceNumber,
  });

  bool get isImageMessage => type == MessageType.image;
  bool get isVideoMessage => type == MessageType.video;
  bool get isStickerMessage => type == MessageType.sticker;
  bool get isSystemMessage => type == MessageType.system;

  String? get mediaData {
    if (content.startsWith('data:image/') ||
        content.startsWith('data:video/') ||
        content.startsWith('/api/v1/media/') ||
        content.startsWith('http://') ||
        content.startsWith('https://')) {
      if (type == MessageType.image ||
          type == MessageType.video ||
          content.startsWith('data:image/') ||
          content.startsWith('data:video/') ||
          content.startsWith('/api/v1/media/')) {
        return content;
      }
    }
    try {
      final decoded = jsonDecode(content);
      if (decoded is Map && decoded['media'] is String) {
        final media = decoded['media'] as String;
        if (media.isNotEmpty) return media;
      }
    } catch (_) {}
    return null;
  }

  String get displayCaption {
    try {
      final decoded = jsonDecode(content);
      if (decoded is Map && decoded.containsKey('caption')) {
        return (decoded['caption'] as String?) ?? '';
      }
    } catch (_) {}
    if (mediaData != null) return '';
    return content;
  }

  Map<String, dynamic>? get stickerData {
    if (type != MessageType.sticker) return null;
    try {
      final decoded = jsonDecode(content);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return {'emoji': content, 'label': ''};
  }

  static String encodeImageContent(String mediaData, {String caption = ''}) {
    return encodeMediaContent(mediaData, caption: caption);
  }

  static String encodeMediaContent(String mediaData, {String caption = ''}) {
    if (caption.trim().isEmpty) {
      return mediaData;
    }
    return jsonEncode({
      'media': mediaData,
      'caption': caption.trim(),
    });
  }

  static String encodeStickerContent({
    required String id,
    required String emoji,
    required String label,
  }) {
    return jsonEncode({
      'id': id,
      'emoji': emoji,
      'label': label,
    });
  }

  MessageModel copyWith({
    String? id,
    String? conversationId,
    String? senderId,
    String? senderNickname,
    String? recipientId,
    String? groupId,
    String? content,
    MessageType? type,
    DateTime? timestamp,
    DeliveryStatus? status,
    bool? isFromMe,
    bool? isViewOnce,
    bool? isRevealed,
    String? ephemeralDeliveryToken,
    String? cryptographicSignature,
    int? ratchetSequenceNumber,
  }) {
    return MessageModel(
      id: id ?? this.id,
      conversationId: conversationId ?? this.conversationId,
      senderId: senderId ?? this.senderId,
      senderNickname: senderNickname ?? this.senderNickname,
      recipientId: recipientId ?? this.recipientId,
      groupId: groupId ?? this.groupId,
      content: content ?? this.content,
      type: type ?? this.type,
      timestamp: timestamp ?? this.timestamp,
      status: status ?? this.status,
      isFromMe: isFromMe ?? this.isFromMe,
      isViewOnce: isViewOnce ?? this.isViewOnce,
      isRevealed: isRevealed ?? this.isRevealed,
      ephemeralDeliveryToken: ephemeralDeliveryToken ?? this.ephemeralDeliveryToken,
      cryptographicSignature: cryptographicSignature ?? this.cryptographicSignature,
      ratchetSequenceNumber: ratchetSequenceNumber ?? this.ratchetSequenceNumber,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'conversationId': conversationId,
      'senderId': senderId,
      'senderNickname': senderNickname,
      'recipientId': recipientId,
      'groupId': groupId,
      'content': content,
      'type': type.name,
      'timestamp': timestamp.toIso8601String(),
      'status': status.name,
      'isFromMe': isFromMe ? 1 : 0,
      'isViewOnce': isViewOnce ? 1 : 0,
      'isRevealed': isRevealed ? 1 : 0,
      'ephemeralDeliveryToken': ephemeralDeliveryToken,
      'cryptographicSignature': cryptographicSignature,
      'ratchetSequenceNumber': ratchetSequenceNumber,
    };
  }

  factory MessageModel.fromMap(Map<String, dynamic> map) {
    final rawType = map['type'] as String? ?? 'text';
    final parsedType = MessageType.values.firstWhere(
      (t) => t.name == rawType,
      orElse: () => MessageType.text,
    );
    final rawStatus = map['status'] as String? ?? 'delivered';
    final parsedStatus = DeliveryStatus.values.firstWhere(
      (s) => s.name == rawStatus,
      orElse: () => DeliveryStatus.delivered,
    );

    return MessageModel(
      id: map['id'] as String,
      conversationId: map['conversationId'] as String,
      senderId: map['senderId'] as String,
      senderNickname: map['senderNickname'] as String?,
      recipientId: map['recipientId'] as String? ?? '',
      groupId: map['groupId'] as String?,
      content: map['content'] as String,
      type: parsedType,
      timestamp: DateTime.parse(map['timestamp'] as String),
      status: parsedStatus,
      isFromMe: (map['isFromMe'] as int? ?? 0) == 1,
      isViewOnce: (map['isViewOnce'] as int? ?? 0) == 1,
      isRevealed: (map['isRevealed'] as int? ?? 0) == 1,
      ephemeralDeliveryToken: map['ephemeralDeliveryToken'] as String?,
      cryptographicSignature: map['cryptographicSignature'] as String?,
      ratchetSequenceNumber: map['ratchetSequenceNumber'] as int?,
    );
  }
}
