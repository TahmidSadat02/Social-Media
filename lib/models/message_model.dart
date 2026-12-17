enum MessageType {
  text,
  image,
  sticker;

  static MessageType fromString(String? value) {
    switch (value) {
      case 'image':
        return MessageType.image;
      case 'sticker':
        return MessageType.sticker;
      case 'text':
      default:
        return MessageType.text;
    }
  }

  String get value => name;
}

class MessageModel {
  final String id;
  final String senderId;
  final String receiverId;
  final String content;
  final MessageType messageType;
  final String? mediaUrl;
  final String? stickerId;
  final bool isRead;
  final DateTime createdAt;

  MessageModel({
    required this.id,
    required this.senderId,
    required this.receiverId,
    required this.content,
    this.messageType = MessageType.text,
    this.mediaUrl,
    this.stickerId,
    required this.isRead,
    required this.createdAt,
  });

  String get previewText {
    switch (messageType) {
      case MessageType.image:
        final caption = content.trim();
        return caption.isNotEmpty ? '📷 $caption' : '📷 Photo';
      case MessageType.sticker:
        final label = content.trim();
        return label.isNotEmpty ? label : '✨ Sticker';
      case MessageType.text:
        return content;
    }
  }

  factory MessageModel.fromJson(Map<String, dynamic> json) {
    return MessageModel(
      id: json['id'] as String,
      senderId: json['sender_id'] as String,
      receiverId: json['receiver_id'] as String,
      content: (json['content'] as String?) ?? '',
      messageType: MessageType.fromString(json['message_type'] as String?),
      mediaUrl: json['media_url'] as String?,
      stickerId: json['sticker_id'] as String?,
      isRead: (json['is_read'] as bool?) ?? false,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'sender_id': senderId,
      'receiver_id': receiverId,
      'content': content,
      'message_type': messageType.value,
      'media_url': mediaUrl,
      'sticker_id': stickerId,
      'is_read': isRead,
      'created_at': createdAt.toIso8601String(),
    };
  }

  MessageModel copyWith({
    String? id,
    String? senderId,
    String? receiverId,
    String? content,
    MessageType? messageType,
    String? mediaUrl,
    String? stickerId,
    bool? isRead,
    DateTime? createdAt,
  }) {
    return MessageModel(
      id: id ?? this.id,
      senderId: senderId ?? this.senderId,
      receiverId: receiverId ?? this.receiverId,
      content: content ?? this.content,
      messageType: messageType ?? this.messageType,
      mediaUrl: mediaUrl ?? this.mediaUrl,
      stickerId: stickerId ?? this.stickerId,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
