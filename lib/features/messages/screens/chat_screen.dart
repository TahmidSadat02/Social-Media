import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/utils/initials.dart';
import '../../../core/utils/navigation_helper.dart';
import '../../../core/widgets/avatar_widget.dart';
import '../../../core/widgets/loading_widget.dart';
import '../../../models/message_model.dart';
import '../../auth/controllers/auth_controller.dart';
import '../controllers/messages_controller.dart';
import '../models/chat_sticker.dart';
import '../widgets/rich_media_picker.dart';

class ChatScreen extends StatefulWidget {
  final String otherUserId;
  final String otherUserName;

  const ChatScreen({
    super.key,
    required this.otherUserId,
    required this.otherUserName,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  late final TextEditingController _messageController;
  late final FocusNode _inputFocusNode;
  late final ScrollController _scrollController;
  final ImagePicker _imagePicker = ImagePicker();

  Uint8List? _pendingImageBytes;
  String? _pendingImageName;
  String? _pendingImageMimeType;
  bool _showRichMediaPicker = false;
  int _lastRenderedMessageCount = 0;

  @override
  void initState() {
    super.initState();
    _messageController = TextEditingController()..addListener(_onInputChanged);
    _inputFocusNode = FocusNode();
    _scrollController = ScrollController();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final authController = context.read<AuthController>();
      final messagesController = context.read<MessagesController>();

      if (authController.isAuthenticated) {
        messagesController.loadMessages(
          currentUserId: authController.currentUser!.id,
          otherUserId: widget.otherUserId,
        );

        // Subscribe to real-time messages
        messagesController.subscribeToMessages(
          authController.currentUser!.id,
          widget.otherUserId,
        );
      }
    });
  }

  void _onInputChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _messageController
      ..removeListener(_onInputChanged)
      ..dispose();
    _inputFocusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  void _showErrorSnackBar(String? message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message ?? 'Something went wrong'),
        backgroundColor: AppColors.error,
      ),
    );
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1600,
      );
      if (picked == null) return;

      final bytes = await picked.readAsBytes();
      if (!mounted) return;

      setState(() {
        _pendingImageBytes = bytes;
        _pendingImageName = picked.name;
        _pendingImageMimeType = picked.mimeType;
        _showRichMediaPicker = false;
      });
    } catch (e) {
      _showErrorSnackBar('Could not load image: $e');
    }
  }

  Future<void> _openImageSourcePicker() async {
    if (kIsWeb) {
      await _pickImage(ImageSource.gallery);
      return;
    }

    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(
                    Icons.photo_library_outlined,
                    color: AppColors.accent,
                  ),
                  title: Text('Photo Library', style: AppTextStyles.bodyLarge),
                  onTap: () => Navigator.of(context).pop(ImageSource.gallery),
                ),
                ListTile(
                  leading: const Icon(
                    Icons.camera_alt_outlined,
                    color: AppColors.accent,
                  ),
                  title: Text('Take Photo', style: AppTextStyles.bodyLarge),
                  onTap: () => Navigator.of(context).pop(ImageSource.camera),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (source != null) {
      await _pickImage(source);
    }
  }

  void _clearPendingImage() {
    setState(() {
      _pendingImageBytes = null;
      _pendingImageName = null;
      _pendingImageMimeType = null;
    });
  }

  void _toggleRichMediaPicker() {
    setState(() {
      _showRichMediaPicker = !_showRichMediaPicker;
    });
    if (_showRichMediaPicker) {
      _inputFocusNode.unfocus();
    } else {
      _inputFocusNode.requestFocus();
    }
  }

  void _insertEmoji(String emoji) {
    final value = _messageController.value;
    final text = value.text;
    final selection = value.selection;
    final start =
        selection.isValid ? selection.start.clamp(0, text.length) : text.length;
    final end =
        selection.isValid ? selection.end.clamp(0, text.length) : text.length;

    final updatedText = text.replaceRange(start, end, emoji);
    _messageController.value = TextEditingValue(
      text: updatedText,
      selection: TextSelection.collapsed(offset: start + emoji.length),
    );
  }

  void _deleteBeforeCursor() {
    final value = _messageController.value;
    final text = value.text;
    if (text.isEmpty) return;

    final selection = value.selection;
    final start =
        selection.isValid ? selection.start.clamp(0, text.length) : text.length;
    final end =
        selection.isValid ? selection.end.clamp(0, text.length) : text.length;

    if (start != end) {
      _messageController.value = TextEditingValue(
        text: text.replaceRange(start, end, ''),
        selection: TextSelection.collapsed(offset: start),
      );
      return;
    }

    if (start == 0) return;

    var cutStart = start - 1;
    // Step cleanly across UTF-16 surrogate pairs, variation selectors, and ZWJs.
    while (cutStart > 0) {
      final unit = text.codeUnitAt(cutStart);
      if (unit >= 0xDC00 && unit <= 0xDFFF) {
        cutStart--;
        if (cutStart > 0 && text.codeUnitAt(cutStart - 1) == 0x200D) {
          cutStart -= 2;
          continue;
        }
        break;
      }
      if (unit == 0xFE0F || unit == 0x200D) {
        cutStart--;
        continue;
      }
      break;
    }

    _messageController.value = TextEditingValue(
      text: text.replaceRange(cutStart, start, ''),
      selection: TextSelection.collapsed(offset: cutStart),
    );
  }

  Future<void> _sendCurrentMessage(
    MessagesController messagesController,
    AuthController authController,
  ) async {
    final currentUserId = authController.currentUser!.id;
    final imageBytes = _pendingImageBytes;

    if (imageBytes != null) {
      final sent = await messagesController.sendImageMessage(
        currentUserId: currentUserId,
        receiverId: widget.otherUserId,
        imageBytes: imageBytes,
        fileName: _pendingImageName,
        mimeType: _pendingImageMimeType,
        caption: _messageController.text,
      );
      if (sent) {
        _clearPendingImage();
        _messageController.clear();
        _scrollToBottom();
      } else {
        _showErrorSnackBar(messagesController.error);
      }
      return;
    }

    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    final sent = await messagesController.sendMessage(
      currentUserId: currentUserId,
      receiverId: widget.otherUserId,
      content: text,
    );
    if (sent) {
      _messageController.clear();
      _scrollToBottom();
    } else {
      _showErrorSnackBar(messagesController.error);
    }
  }

  Future<void> _sendSticker(
    MessagesController messagesController,
    AuthController authController,
    ChatSticker sticker,
  ) async {
    if (messagesController.isSending) return;

    final sent = await messagesController.sendStickerMessage(
      currentUserId: authController.currentUser!.id,
      receiverId: widget.otherUserId,
      sticker: sticker,
    );
    if (sent) {
      _scrollToBottom();
    } else {
      _showErrorSnackBar(messagesController.error);
    }
  }

  void _openFullScreenImage(String imageUrl) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _FullScreenImageViewer(imageUrl: imageUrl),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        title: InkWell(
          onTap: () => navigateToProfile(context, widget.otherUserId),
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            height: 44,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(widget.otherUserName, style: AppTextStyles.heading3),
            ),
          ),
        ),
      ),
      body: Consumer2<AuthController, MessagesController>(
        builder: (context, authController, messagesController, _) {
          if (!authController.isAuthenticated) {
            return Center(
              child: Text('Please log in', style: AppTextStyles.bodyMedium),
            );
          }

          if (messagesController.isLoading) {
            return const LoadingWidget(message: 'Loading messages...');
          }

          final currentUserId = authController.currentUser!.id;
          final otherUser =
              messagesController.conversationUsers[widget.otherUserId];
          final messageCount = messagesController.messages.length;
          if (messageCount != _lastRenderedMessageCount) {
            _lastRenderedMessageCount = messageCount;
            _scrollToBottom();
          }

          final canSend =
              !messagesController.isSending &&
              (_pendingImageBytes != null ||
                  _messageController.text.trim().isNotEmpty);

          return Column(
            children: [
              Expanded(
                child:
                    messagesController.messages.isEmpty
                        ? Center(
                          child: Text(
                            'No messages yet. Say hello!',
                            style: AppTextStyles.bodySmall,
                          ),
                        )
                        : ListView.builder(
                          controller: _scrollController,
                          padding: const EdgeInsets.all(16),
                          itemCount: messagesController.messages.length,
                          itemBuilder: (context, index) {
                            final message = messagesController.messages[index];
                            final isMe = message.senderId == currentUserId;

                            return _MessageBubble(
                              message: message,
                              isMe: isMe,
                              otherUserAvatarUrl: otherUser?.avatarUrl,
                              otherUserInitials: getInitials(
                                otherUser?.fullName ?? otherUser?.username,
                              ),
                              onOtherAvatarTap:
                                  isMe
                                      ? null
                                      : () => navigateToProfile(
                                        context,
                                        widget.otherUserId,
                                      ),
                              onImageTap:
                                  message.mediaUrl == null
                                      ? null
                                      : () => _openFullScreenImage(
                                        message.mediaUrl!,
                                      ),
                            );
                          },
                        ),
              ),
              if (_pendingImageBytes != null)
                _PendingImageBanner(
                  imageBytes: _pendingImageBytes!,
                  fileName: _pendingImageName,
                  onRemove: _clearPendingImage,
                ),
              _buildComposerBar(
                messagesController: messagesController,
                authController: authController,
                canSend: canSend,
              ),
              if (_showRichMediaPicker)
                RichMediaPicker(
                  onEmojiSelected: _insertEmoji,
                  onStickerSelected:
                      (sticker) => _sendSticker(
                        messagesController,
                        authController,
                        sticker,
                      ),
                  onBackspace: _deleteBeforeCursor,
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildComposerBar({
    required MessagesController messagesController,
    required AuthController authController,
    required bool canSend,
  }) {
    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: SafeArea(
        top: false,
        bottom: !_showRichMediaPicker,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            IconButton(
              tooltip: 'Send image',
              onPressed:
                  messagesController.isSending ? null : _openImageSourcePicker,
              icon: const Icon(Icons.image_outlined, color: AppColors.accent),
            ),
            IconButton(
              tooltip: _showRichMediaPicker ? 'Show keyboard' : 'Emoji & stickers',
              onPressed: _toggleRichMediaPicker,
              icon: Icon(
                _showRichMediaPicker
                    ? Icons.keyboard_alt_outlined
                    : Icons.emoji_emotions_outlined,
                color:
                    _showRichMediaPicker ? AppColors.accent : AppColors.muted,
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: TextField(
                controller: _messageController,
                focusNode: _inputFocusNode,
                onTap: () {
                  if (_showRichMediaPicker) {
                    setState(() => _showRichMediaPicker = false);
                  }
                },
                keyboardType: TextInputType.multiline,
                maxLines: 5,
                minLines: 1,
                style: AppTextStyles.bodyMedium,
                decoration: InputDecoration(
                  hintText:
                      _pendingImageBytes != null
                          ? 'Add a caption (optional)...'
                          : 'Type a message...',
                  hintStyle: AppTextStyles.bodySmall,
                  filled: true,
                  fillColor: AppColors.background,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(20),
                    borderSide: const BorderSide(color: AppColors.muted),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(20),
                    borderSide: BorderSide(
                      color: AppColors.muted.withValues(alpha: 0.45),
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(20),
                    borderSide: const BorderSide(color: AppColors.accent),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap:
                  canSend
                      ? () => _sendCurrentMessage(
                        messagesController,
                        authController,
                      )
                      : null,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color:
                      canSend
                          ? AppColors.accent
                          : AppColors.muted.withValues(alpha: 0.35),
                ),
                child:
                    messagesController.isSending
                        ? const Padding(
                          padding: EdgeInsets.all(11),
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.background,
                          ),
                        )
                        : Icon(
                          Icons.send,
                          color:
                              canSend ? AppColors.background : AppColors.muted,
                          size: 18,
                        ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PendingImageBanner extends StatelessWidget {
  final Uint8List imageBytes;
  final String? fileName;
  final VoidCallback onRemove;

  const _PendingImageBanner({
    required this.imageBytes,
    this.fileName,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: AppColors.surface,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
      child: Row(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.memory(
                  imageBytes,
                  width: 64,
                  height: 64,
                  fit: BoxFit.cover,
                ),
              ),
              Positioned(
                top: -6,
                right: -6,
                child: InkWell(
                  onTap: onRemove,
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    width: 22,
                    height: 22,
                    decoration: const BoxDecoration(
                      color: AppColors.error,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.close,
                      size: 14,
                      color: AppColors.text,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Image ready to send', style: AppTextStyles.label),
                if (fileName != null && fileName!.isNotEmpty)
                  Text(
                    fileName!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.bodySmall,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final MessageModel message;
  final bool isMe;
  final String? otherUserAvatarUrl;
  final String otherUserInitials;
  final VoidCallback? onOtherAvatarTap;
  final VoidCallback? onImageTap;

  const _MessageBubble({
    required this.message,
    required this.isMe,
    required this.otherUserAvatarUrl,
    required this.otherUserInitials,
    this.onOtherAvatarTap,
    this.onImageTap,
  });

  bool _isLargeEmojiMessage(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return false;

    int emojiCount = 0;
    for (final rune in trimmed.runes) {
      if (_isEmojiFormattingRune(rune)) continue;
      if (_isEmojiRune(rune)) {
        emojiCount++;
        if (emojiCount > 3) return false;
        continue;
      }
      return false;
    }
    return emojiCount >= 1 && emojiCount <= 3;
  }

  static bool _isEmojiFormattingRune(int rune) {
    return rune == 0x200D || // ZWJ
        rune == 0xFE0F || // Variation selector-16
        (rune >= 0x1F3FB && rune <= 0x1F3FF); // Skin tone modifiers
  }

  static bool _isEmojiRune(int rune) {
    return (rune >= 0x1F300 && rune <= 0x1FAFF) ||
        (rune >= 0x2600 && rune <= 0x27BF) ||
        (rune >= 0x2300 && rune <= 0x23FF) ||
        (rune >= 0x2B00 && rune <= 0x2BFF) ||
        rune == 0x203C ||
        rune == 0x2049 ||
        rune == 0x2122 ||
        rune == 0x2139 ||
        (rune >= 0x2194 && rune <= 0x21AA) ||
        (rune >= 0x25AA && rune <= 0x25FE) ||
        (rune >= 0x3030 && rune <= 0x303D) ||
        rune == 0x3297 ||
        rune == 0x3299;
  }

  @override
  Widget build(BuildContext context) {
    final Widget contentWidget;

    switch (message.messageType) {
      case MessageType.sticker:
        contentWidget = Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: ChatStickerBadge(
            sticker: ChatStickers.byId(message.stickerId),
            fallbackLabel: message.content,
            size: 112,
          ),
        );
        break;
      case MessageType.image:
        contentWidget = Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: isMe ? AppColors.accent : AppColors.surface,
            borderRadius: BorderRadius.circular(16),
          ),
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.72,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GestureDetector(
                onTap: onImageTap,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child:
                      message.mediaUrl != null && message.mediaUrl!.isNotEmpty
                          ? CachedNetworkImage(
                            imageUrl: message.mediaUrl!,
                            width: 230,
                            fit: BoxFit.cover,
                            placeholder:
                                (_, _) => const SizedBox(
                                  width: 230,
                                  height: 180,
                                  child: Center(
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppColors.muted,
                                    ),
                                  ),
                                ),
                            errorWidget:
                                (_, _, _) => const SizedBox(
                                  width: 230,
                                  height: 140,
                                  child: Center(
                                    child: Icon(
                                      Icons.broken_image_outlined,
                                      color: AppColors.muted,
                                      size: 32,
                                    ),
                                  ),
                                ),
                          )
                          : const SizedBox(
                            width: 230,
                            height: 140,
                            child: Center(
                              child: Icon(
                                Icons.broken_image_outlined,
                                color: AppColors.muted,
                              ),
                            ),
                          ),
                ),
              ),
              if (message.content.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 8, 6, 4),
                  child: Text(
                    message.content,
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: isMe ? AppColors.background : AppColors.text,
                    ),
                  ),
                ),
            ],
          ),
        );
        break;
      case MessageType.text:
        if (_isLargeEmojiMessage(message.content)) {
          contentWidget = Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              message.content.trim(),
              style: const TextStyle(fontSize: 34, height: 1.15),
            ),
          );
        } else {
          contentWidget = Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: isMe ? AppColors.accent : AppColors.surface,
              borderRadius: BorderRadius.circular(16),
            ),
            constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.7,
            ),
            child: Text(
              message.content,
              style: AppTextStyles.bodyMedium.copyWith(
                color: isMe ? AppColors.background : AppColors.text,
              ),
            ),
          );
        }
        break;
    }

    if (isMe) {
      return Align(alignment: Alignment.centerRight, child: contentWidget);
    }

    return Align(
      alignment: Alignment.centerLeft,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: AvatarWidget(
                imageUrl: otherUserAvatarUrl,
                initials: otherUserInitials,
                size: 36,
                onTap: onOtherAvatarTap,
              ),
            ),
          ),
          const SizedBox(width: 8),
          contentWidget,
        ],
      ),
    );
  }
}

class _FullScreenImageViewer extends StatelessWidget {
  final String imageUrl;

  const _FullScreenImageViewer({required this.imageUrl});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.text),
      ),
      body: Center(
        child: InteractiveViewer(
          minScale: 0.75,
          maxScale: 4.0,
          child: CachedNetworkImage(
            imageUrl: imageUrl,
            fit: BoxFit.contain,
            placeholder:
                (_, _) => const CircularProgressIndicator(
                  color: AppColors.accent,
                ),
            errorWidget:
                (_, _, _) => const Icon(
                  Icons.broken_image_outlined,
                  color: AppColors.muted,
                  size: 48,
                ),
          ),
        ),
      ),
    );
  }
}
