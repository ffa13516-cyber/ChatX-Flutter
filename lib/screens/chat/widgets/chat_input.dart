// ============================================================
// chat_input.dart — ChatX Premium Message Input Bar
// ============================================================

import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:chatx/screens/chat/models/message_model.dart';

// --- Constants & Styles ---
class _Style {
  static const Color accentColor = Color(0xFF007AFF);
  static const Color textColor = Colors.white;
  static const Color hintTextColor = Colors.white38;
  static const Color backgroundColor = Colors.black;
  static const Color iconColor = Colors.white54;
  static const Color micIconColor = Color(0xD9FFFFFF);
  static const Color attachContentColor = Colors.white60;

  static const double borderRadius = 28.0;
  static const double compactVerticalPadding = 8.0;
  static const double barHorizontalPadding = 8.0;
  static const double thinBorderWidth = 0.5;

  static const double controlHeight = 40.0;
  static const double controlRadius = controlHeight / 2;
  static const double innerControlHeight = controlHeight - (thinBorderWidth * 2);

  static const double emojiButtonSize = 32.0;
  static const double emojiTouchWidth = 36.0;
  static const double emojiIconSize = 19.0;
  static const double micIconSize = 19.0;
  static const double sendIconSize = 18.0;
  static const double attachIconSize = 16.0;

  static const double inputFontSize = 14.0;
  static const double hintFontSize = 13.0;
  static const double inputLineHeight = 1.35;

  static const double fieldSurfaceOpacity = 0.035;
  static const double fieldBorderOpacity = 0.05;
  static const double controlSurfaceOpacity = 0.06;
  static const double controlBorderOpacity = 0.10;
  static const double micSurfaceOpacity = 0.08;
  static const double micBorderOpacity = 0.12;
  static const double emojiActiveSurfaceOpacity = 0.16;
  static const double emojiActiveBorderOpacity = 0.30;

  static const Duration switchDuration = Duration(milliseconds: 200);
}

class ChatInput extends StatefulWidget {
  /// لازم ترجّع true لو الإرسال نجح — لو false النص بيترجّع للحقل.
  final Future<bool> Function(String text, String? replyId) onSend;
  final Message? replyMessage;
  final VoidCallback? onCancelReply;

  /// مسودة محفوظة (بتتحمّل أول ما الـ widget يتبني).
  final String initialDraft;

  /// بيتنادى مع كل تغيير في النص لحفظ المسودة.
  final ValueChanged<String>? onDraftChanged;

  const ChatInput({
    super.key,
    required this.onSend,
    this.replyMessage,
    this.onCancelReply,
    this.initialDraft = '',
    this.onDraftChanged,
  });

  @override
  State<ChatInput> createState() => _ChatInputState();
}

class _ChatInputState extends State<ChatInput> with SingleTickerProviderStateMixin {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  late final AnimationController _animController;
  late final Animation<double> _sendAnimation;

  bool _hasText = false;
  bool _showEmoji = false;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _sendAnimation = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutBack,
    );
    // المسودة لازم تتحط قبل addListener عشان منعملش setState جوه initState.
    _controller.text = widget.initialDraft;
    _hasText = _controller.text.trim().isNotEmpty;
    if (_hasText) _animController.value = 1;

    _controller.addListener(_onTextChanged);
    _focusNode.addListener(_onFocusChanged);
  }

  /// لو الكيبورد فتح (المستخدم داس على الحقل) اقفل لوحة الإيموجي.
  void _onFocusChanged() {
    if (_focusNode.hasFocus && _showEmoji) {
      setState(() => _showEmoji = false);
    }
  }

  void _onTextChanged() {
    widget.onDraftChanged?.call(_controller.text);

    final hasText = _controller.text.trim().isNotEmpty;
    if (hasText == _hasText) return;

    setState(() => _hasText = hasText);

    if (hasText) {
      _animController.forward();
    } else {
      _animController.reverse();
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onTextChanged);
    _focusNode.removeListener(_onFocusChanged);
    _controller.dispose();
    _focusNode.dispose();
    _animController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;

    // الجزء المتزامن من onSend بيلقط الـ reply الحالي قبل ما يتمسح.
    final pending = widget.onSend(text, widget.replyMessage?.id);

    _controller.clear();
    // مفيش requestFocus لو لوحة الإيموجي مفتوحة (كان بيفتح الكيبورد فوقها).
    if (!_showEmoji) _focusNode.requestFocus();

    final ok = await pending;
    // لو الإرسال فشل: رجّع النص (إلا لو المستخدم بدأ يكتب حاجة تانية).
    if (!ok && mounted && _controller.text.isEmpty) {
      _controller.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    }
  }

  void _toggleEmoji() {
    setState(() => _showEmoji = !_showEmoji);
    if (_showEmoji) {
      _focusNode.unfocus();
    } else {
      _focusNode.requestFocus();
    }
  }

  // --- Build ---
  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.replyMessage != null)
          _ReplyPreviewWidget(
            message: widget.replyMessage!,
            onCancel: widget.onCancelReply,
          ),

        Padding(
          padding: const EdgeInsets.fromLTRB(10, 12, 10, 12),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(_Style.borderRadius),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: _Style.barHorizontalPadding,
                  vertical: _Style.compactVerticalPadding,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(_Style.borderRadius),
                  gradient: LinearGradient(
                    colors: [
                      Colors.white.withOpacity(0.10),
                      Colors.white.withOpacity(0.03),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  border: Border.all(
                    color: Colors.white.withOpacity(0.08),
                    width: _Style.thinBorderWidth,
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const _AttachButtonWidget(),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _TextFieldWidget(
                        controller: _controller,
                        focusNode: _focusNode,
                        onEmojiToggle: _toggleEmoji,
                        showEmoji: _showEmoji,
                      ),
                    ),
                    const SizedBox(width: 8),
                    _SendOrMicButtonWidget(
                      hasText: _hasText,
                      animation: _sendAnimation,
                      onSend: _send,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),

        if (_showEmoji)
          _EmojiPanelWidget(
            onEmojiSelected: (emoji) {
              final text = _controller.text;
              final selection = _controller.selection;

              if (selection.start >= 0 && selection.end >= 0) {
                final newText = text.replaceRange(selection.start, selection.end, emoji);
                _controller.value = TextEditingValue(
                  text: newText,
                  selection: TextSelection.collapsed(
                    offset: selection.start + emoji.length, // UTF-16 units مش graphemes
                  ),
                );
              } else {
                _controller.text = text + emoji;
              }
            },
          ),
      ],
    );
  }
}

// --- TextField ---
class _TextFieldWidget extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onEmojiToggle;
  final bool showEmoji;

  const _TextFieldWidget({
    required this.controller,
    required this.focusNode,
    required this.onEmojiToggle,
    required this.showEmoji,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: _Style.controlHeight),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(_Style.fieldSurfaceOpacity),
        borderRadius: BorderRadius.circular(_Style.controlRadius),
        border: Border.all(
          color: Colors.white.withOpacity(_Style.fieldBorderOpacity),
          width: _Style.thinBorderWidth,
        ),
      ),
      padding: const EdgeInsetsDirectional.only(start: 4, end: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: _Style.innerControlHeight),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextField(
                  controller: controller,
                  focusNode: focusNode,
                  maxLines: 4,
                  minLines: 1,
                  maxLength: 4000, // حد مستند Firestore 1MiB — نص أطول بيفشل
                  buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
                  textAlignVertical: TextAlignVertical.center,
                  style: const TextStyle(
                    color: _Style.textColor,
                    fontSize: _Style.inputFontSize,
                    height: _Style.inputLineHeight,
                  ),
                  cursorColor: _Style.accentColor,
                  keyboardType: TextInputType.multiline,
                  textInputAction: TextInputAction.newline,
                  decoration: const InputDecoration(
                    hintText: 'Message...',
                    hintStyle: TextStyle(
                      color: _Style.hintTextColor,
                      fontSize: _Style.hintFontSize,
                      height: _Style.inputLineHeight,
                    ),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                  ),
                ),
              ),
            ),
          ),

          GestureDetector(
            onTap: onEmojiToggle,
            behavior: HitTestBehavior.opaque,
            child: SizedBox(
              width: _Style.emojiTouchWidth,
              height: _Style.innerControlHeight,
              child: Center(
                child: AnimatedContainer(
                  duration: _Style.switchDuration,
                  curve: Curves.easeOutCubic,
                  width: _Style.emojiButtonSize,
                  height: _Style.emojiButtonSize,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: showEmoji
                        ? _Style.accentColor.withOpacity(_Style.emojiActiveSurfaceOpacity)
                        : Colors.transparent,
                    border: Border.all(
                      color: showEmoji
                          ? _Style.accentColor.withOpacity(_Style.emojiActiveBorderOpacity)
                          : Colors.transparent,
                      width: _Style.thinBorderWidth,
                    ),
                  ),
                  child: AnimatedSwitcher(
                    duration: _Style.switchDuration,
                    transitionBuilder: (child, anim) => FadeTransition(
                      opacity: anim,
                      child: ScaleTransition(scale: anim, child: child),
                    ),
                    child: Icon(
                      showEmoji ? CupertinoIcons.keyboard : CupertinoIcons.smiley,
                      key: ValueKey(showEmoji),
                      color: showEmoji ? _Style.accentColor : _Style.iconColor,
                      size: _Style.emojiIconSize,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// --- Send / Mic Button ---
class _SendOrMicButtonWidget extends StatelessWidget {
  final bool hasText;
  final Animation<double> animation;
  final VoidCallback onSend;

  const _SendOrMicButtonWidget({
    required this.hasText,
    required this.animation,
    required this.onSend,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: _Style.controlHeight,
      height: _Style.controlHeight,
      child: AnimatedSwitcher(
        duration: _Style.switchDuration,
        transitionBuilder: (child, anim) => FadeTransition(
          opacity: anim,
          child: ScaleTransition(scale: anim, child: child),
        ),
        child: hasText
            ? GestureDetector(
                key: const ValueKey('send_active'),
                onTap: onSend,
                child: ScaleTransition(
                  scale: animation,
                  child: Container(
                    width: _Style.controlHeight,
                    height: _Style.controlHeight,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _Style.accentColor,
                      boxShadow: [
                        BoxShadow(
                          color: _Style.accentColor.withOpacity(0.28),
                          blurRadius: 10,
                          spreadRadius: 1,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: const Padding(
                      padding: EdgeInsetsDirectional.only(start: 1.5),
                      child: Icon(
                        Icons.send_rounded,
                        color: Colors.white,
                        size: _Style.sendIconSize,
                      ),
                    ),
                  ),
                ),
              )
            : GestureDetector(
                key: const ValueKey('mic_inactive'),
                behavior: HitTestBehavior.opaque,
                onTap: () => _comingSoon(context),
                child: Container(
                  width: _Style.controlHeight,
                  height: _Style.controlHeight,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withOpacity(_Style.micSurfaceOpacity),
                    border: Border.all(
                      color: Colors.white.withOpacity(_Style.micBorderOpacity),
                      width: _Style.thinBorderWidth,
                    ),
                  ),
                  child: const Icon(
                    CupertinoIcons.mic,
                    color: _Style.micIconColor,
                    size: _Style.micIconSize,
                  ),
                ),
              ),
      ),
    );
  }
}

// --- Reply Preview ---
class _ReplyPreviewWidget extends StatelessWidget {
  final Message message;
  final VoidCallback? onCancel;

  const _ReplyPreviewWidget({required this.message, this.onCancel});

  @override
  Widget build(BuildContext context) {
    final String previewText;
    switch (message.type) {
      case MessageType.image:
        previewText = '📷 Photo';
        break;
      case MessageType.voice:
        previewText = '🎤 Voice message';
        break;
      case MessageType.text:
        previewText = message.text;
        break;
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              color: Colors.white.withOpacity(0.04),
              border: Border.all(
                color: Colors.white.withOpacity(0.05),
                width: _Style.thinBorderWidth,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 3,
                  height: 32,
                  decoration: BoxDecoration(
                    color: _Style.accentColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        message.senderName ?? 'Unknown',
                        style: const TextStyle(
                          color: _Style.accentColor,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        previewText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white60, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: onCancel,
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    child: const Icon(Icons.close_rounded, color: Colors.white54, size: 18),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// --- Attach Button "New" ---
class _AttachButtonWidget extends StatelessWidget {
  const _AttachButtonWidget();

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => _comingSoon(context),
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: _Style.controlHeight,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(_Style.controlSurfaceOpacity),
          borderRadius: BorderRadius.circular(_Style.controlRadius),
          border: Border.all(
            color: Colors.white.withOpacity(_Style.controlBorderOpacity),
            width: _Style.thinBorderWidth,
          ),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(
              Icons.add_rounded,
              color: _Style.attachContentColor,
              size: _Style.attachIconSize,
            ),
            SizedBox(width: 4),
            Text(
              'New',
              style: TextStyle(
                color: _Style.attachContentColor,
                fontSize: 12,
                fontWeight: FontWeight.w500,
                height: 1.0,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// --- Emoji Panel ---
class _EmojiPanelWidget extends StatelessWidget {
  final Function(String emoji) onEmojiSelected;

  const _EmojiPanelWidget({required this.onEmojiSelected});

  static const _quickEmojis = [
    '😀', '😂', '😍', '😭', '🤩', '😎', '🥳', '😢',
    '😊', '👍', '👎', '❤️', '🔥', '🎉', '✨', '💯',
    '🤔', '😋', '🙄', '🙏', '🤝', '💪', '👀', '🤫',
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 220,
      decoration: const BoxDecoration(
        color: Colors.transparent,
      ),
      child: Column(
        children: [
          Container(
            margin: const EdgeInsets.only(top: 8, bottom: 8),
            width: 32,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 8,
                mainAxisSpacing: 4,
                crossAxisSpacing: 4,
              ),
              itemCount: _quickEmojis.length,
              itemBuilder: (_, i) => GestureDetector(
                onTap: () => onEmojiSelected(_quickEmojis[i]),
                behavior: HitTestBehavior.opaque,
                child: Center(
                  child: Text(_quickEmojis[i], style: const TextStyle(fontSize: 24)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// تنبيه خفيف للعناصر اللي لسه مش متفعّلة (بدل ما المستخدم يداس ومفيش حاجة تحصل).
void _comingSoon(BuildContext context) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      const SnackBar(
        content: Text('قريباً'),
        duration: Duration(seconds: 1),
      ),
    );
}
