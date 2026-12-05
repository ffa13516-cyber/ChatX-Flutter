// ============================================================
// chat_input.dart — ChatX Premium Message Input Bar
// ============================================================

import 'dart:async';
import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
  static const double horizontalOuterPadding = 10.0;
  static const double compactVerticalPadding = 8.0;
  static const double barHorizontalPadding = 8.0;
  static const double thinBorderWidth = 0.5;

  // Shared glassmorphic surface parity (Input Bar + Emoji Panel)
  static const double glassBlurSigma = 30.0;
  static const double glassGradientStartOpacity = 0.10;
  static const double glassGradientEndOpacity = 0.03;
  static const double glassBorderOpacity = 0.08;

  static ImageFilter get glassBlurFilter => ImageFilter.blur(
        sigmaX: glassBlurSigma,
        sigmaY: glassBlurSigma,
      );

  static BoxDecoration glassSurfaceDecoration({
    double radius = borderRadius,
  }) =>
      BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          colors: [
            Colors.white.withOpacity(glassGradientStartOpacity),
            Colors.white.withOpacity(glassGradientEndOpacity),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(
          color: Colors.white.withOpacity(glassBorderOpacity),
          width: thinBorderWidth,
        ),
      );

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

  // Optional custom emoji font hook (set family name from pubspec.yaml)
  static const String? emojiFontFamily = null;

  // Emoji panel metrics & styling
  static const double emojiPanelRadius = borderRadius;
  static const double emojiPanelDefaultHeight = 270.0;
  static const double emojiPanelMinHeight = 240.0;
  static const double emojiPanelMaxHeight = 340.0;
  static const double keyboardCaptureMinInset = 120.0;
  static const double emojiPanelBottomSpacing = 10.0;
  static const double emojiPanelInnerPadding = 10.0;

  static const int emojiGridColumns = 7;
  static const int emojiRecentCap = 14;
  static const double emojiGridSpacing = 4.0;
  static const double emojiGlyphSize = 27.0;
  static const double emojiGlyphLineHeight = 1.1;
  static const double emojiCellRadius = 11.0;
  static const double emojiPressScale = 0.84;
  static const double emojiPressSurfaceOpacity = 0.10;

  static const double emojiScrollTopPadding = 12.0;
  static const double emojiScrollBottomPadding = 16.0;
  static const double emojiSectionHeaderHeight = 22.0;
  static const double emojiSectionHeaderBottomGap = 6.0;
  static const double emojiSectionGap = 14.0;
  static const double emojiSectionLabelSize = 11.5;
  static const double emojiSectionLabelOpacity = 0.44;
  static const double emojiSeparatorOpacity = 0.07;

  // Emoji bottom category dock styling
  static const double emojiDockHeight = 42.0;
  static const double emojiDockHorizontalPadding = 8.0;
  static const double emojiDockSurfaceOpacity = 0.03;
  static const double emojiDockIconSize = 18.5;
  static const double emojiDockIndicatorWidth = 34.0;
  static const double emojiDockIndicatorHeight = 28.0;
  static const double emojiDockIndicatorRadius = 14.0;
  static const double emojiDockDividerHeight = 18.0;
  static const double emojiBackspaceButtonWidth = 42.0;
  static const double emojiBackspaceIconSize = 19.0;

  static const Duration switchDuration = Duration(milliseconds: 200);
  static const Duration emojiPanelOpenDuration = Duration(milliseconds: 220);
  static const Duration emojiPanelCloseDuration = Duration(milliseconds: 180);
  static const Duration emojiPressDuration = Duration(milliseconds: 85);
  static const Duration emojiCategoryScrollDuration = Duration(milliseconds: 260);
  static const Duration emojiBackspaceRepeatInterval = Duration(milliseconds: 70);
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
  static double _sessionKeyboardHeight = _Style.emojiPanelDefaultHeight;
  static final List<String> _sessionRecentEmojis = <String>[];

  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  late final AnimationController _animController;
  late final Animation<double> _sendAnimation;

  bool _hasText = false;
  bool _showEmoji = false;
  double _keyboardHeight = _sessionKeyboardHeight;
  double _lastViewInset = 0.0;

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

  void _onEmojiSelected(String emoji) {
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

    setState(() {
      _sessionRecentEmojis.remove(emoji);
      _sessionRecentEmojis.insert(0, emoji);
      if (_sessionRecentEmojis.length > _Style.emojiRecentCap) {
        _sessionRecentEmojis.removeRange(
          _Style.emojiRecentCap,
          _sessionRecentEmojis.length,
        );
      }
    });
  }

  void _onBackspace() {
    final text = _controller.text;
    if (text.isEmpty) return;

    final selection = _controller.selection;

    if (selection.isValid && !selection.isCollapsed) {
      final start = selection.start.clamp(0, text.length);
      final end = selection.end.clamp(0, text.length);
      if (start == end) return;
      final newText = text.replaceRange(start, end, '');
      _controller.value = TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(offset: start),
      );
      HapticFeedback.selectionClick();
      return;
    }

    final cursorOffset = (selection.isValid && selection.start >= 0)
        ? selection.start.clamp(0, text.length)
        : text.length;

    if (cursorOffset == 0) return;

    final beforeCursor = text.substring(0, cursorOffset);
    final afterCursor = text.substring(cursorOffset);
    final updatedBefore = beforeCursor.characters.skipLast(1).toString();

    _controller.value = TextEditingValue(
      text: updatedBefore + afterCursor,
      selection: TextSelection.collapsed(offset: updatedBefore.length),
    );
    HapticFeedback.selectionClick();
  }

  // --- Build ---
  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    if (!_showEmoji &&
        bottomInset >= _lastViewInset &&
        bottomInset >= _Style.keyboardCaptureMinInset) {
      final clampedHeight = bottomInset
          .clamp(_Style.emojiPanelMinHeight, _Style.emojiPanelMaxHeight)
          .toDouble();
      _keyboardHeight = clampedHeight;
      _sessionKeyboardHeight = clampedHeight;
    }
    _lastViewInset = bottomInset;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.replyMessage != null)
          _ReplyPreviewWidget(
            message: widget.replyMessage!,
            onCancel: widget.onCancelReply,
          ),

        Padding(
          padding: const EdgeInsets.fromLTRB(
            _Style.horizontalOuterPadding,
            12,
            _Style.horizontalOuterPadding,
            12,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(_Style.borderRadius),
            child: BackdropFilter(
              filter: _Style.glassBlurFilter,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: _Style.barHorizontalPadding,
                  vertical: _Style.compactVerticalPadding,
                ),
                decoration: _Style.glassSurfaceDecoration(),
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

        AnimatedSwitcher(
          duration: _Style.emojiPanelOpenDuration,
          reverseDuration: _Style.emojiPanelCloseDuration,
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          layoutBuilder: (currentChild, previousChildren) => Stack(
            alignment: Alignment.topCenter,
            children: [
              ...previousChildren,
              if (currentChild != null) currentChild,
            ],
          ),
          transitionBuilder: (child, animation) => SizeTransition(
            sizeFactor: animation,
            axisAlignment: -1.0,
            child: FadeTransition(
              opacity: animation,
              child: child,
            ),
          ),
          child: _showEmoji
              ? _EmojiPanelWidget(
                  key: const ValueKey('emoji_panel_open'),
                  height: _keyboardHeight,
                  recentEmojis: List<String>.unmodifiable(_sessionRecentEmojis),
                  onEmojiSelected: _onEmojiSelected,
                  onBackspace: _onBackspace,
                )
              : const SizedBox.shrink(key: ValueKey('emoji_panel_closed')),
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

// --- Emoji Categories ---
class _EmojiCategory {
  final String id;
  final String title;
  final IconData icon;
  final List<String> emojis;

  const _EmojiCategory({
    required this.id,
    required this.title,
    required this.icon,
    required this.emojis,
  });
}

// --- Emoji Panel ---
class _EmojiPanelWidget extends StatefulWidget {
  final double height;
  final List<String> recentEmojis;
  final ValueChanged<String> onEmojiSelected;
  final VoidCallback onBackspace;

  const _EmojiPanelWidget({
    super.key,
    required this.height,
    required this.recentEmojis,
    required this.onEmojiSelected,
    required this.onBackspace,
  });

  @override
  State<_EmojiPanelWidget> createState() => _EmojiPanelWidgetState();
}

class _EmojiPanelWidgetState extends State<_EmojiPanelWidget> {
  static const SliverGridDelegateWithFixedCrossAxisCount _gridDelegate =
      SliverGridDelegateWithFixedCrossAxisCount(
    crossAxisCount: _Style.emojiGridColumns,
    mainAxisSpacing: _Style.emojiGridSpacing,
    crossAxisSpacing: _Style.emojiGridSpacing,
    childAspectRatio: 1.0,
  );

  static const LinearGradient _viewportFadeGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Colors.transparent,
      Colors.white,
      Colors.white,
      Colors.transparent,
    ],
    stops: [0.0, 0.045, 0.92, 1.0],
  );

  static const List<_EmojiCategory> _staticCategories = [
    _EmojiCategory(
      id: 'smileys',
      title: 'Smileys',
      icon: CupertinoIcons.smiley,
      emojis: [
        '😀', '😃', '😄', '😁', '😆', '😅', '🤣', '😂',
        '🙂', '🙃', '😉', '😊', '😇', '🥰', '😍', '🤩',
        '😘', '😗', '😚', '🥲', '😋', '😛', '😜', '🤪',
        '😝', '🤑', '🤗', '🤭', '🤫', '🤔', '🤐', '🤨',
        '😐', '😑', '😶', '😏', '😒', '🙄', '😬', '😌',
        '😔', '😪', '🤤', '😴', '😷', '🤒', '🤕', '🤢',
        '🤮', '🤧', '🥵', '🥶', '🥴', '😵', '🤯', '🤠',
        '🥳', '🥸', '😎', '🤓', '🧐', '😕', '😟', '😮',
        '😯', '😲', '😳', '🥺', '😨', '😰', '😥', '😢',
        '😭', '😱', '😖', '😣', '😞', '😓', '😩', '😫',
        '🥱', '😤', '😡', '😠', '🤬', '😈', '💀', '🤡',
        '👻', '👽', '🤖', '💩', '🙈', '🙉', '🙊', '👀',
      ],
    ),
    _EmojiCategory(
      id: 'gestures',
      title: 'Gestures',
      icon: CupertinoIcons.hand_raised,
      emojis: [
        '👋', '🤚', '✋', '👌', '🤌', '🤏', '✌️', '🤞',
        '🤟', '🤘', '🤙', '👈', '👉', '👆', '👇', '☝️',
        '👍', '👎', '✊', '👊', '👏', '🙌', '🫶', '👐',
        '🤝', '🙏', '✍️', '💪', '🧠', '🫂', '🫡', '🥹',
      ],
    ),
    _EmojiCategory(
      id: 'hearts',
      title: 'Hearts & Symbols',
      icon: CupertinoIcons.heart,
      emojis: [
        '❤️', '🧡', '💛', '💚', '💙', '💜', '🖤', '🤍',
        '🤎', '💔', '❤️‍🔥', '💕', '💞', '💓', '💗', '💖',
        '💘', '💝', '🔥', '✨', '⭐', '🌟', '💫', '⚡',
        '💯', '💢', '💥', '💦', '💤', '✅', '❌', '❗',
      ],
    ),
    _EmojiCategory(
      id: 'nature',
      title: 'Nature & Celebrations',
      icon: CupertinoIcons.sparkles,
      emojis: [
        '🎉', '🎊', '🎈', '🎁', '🏆', '🥇', '🎯', '🎵',
        '☀️', '🌙', '🌈', '☁️', '❄️', '🌸', '🌹', '🍀',
        '🐶', '🐱', '🦊', '🐻', '🐼', '🦁', '🦋', '🐝',
      ],
    ),
    _EmojiCategory(
      id: 'food',
      title: 'Food & Objects',
      icon: Icons.local_cafe_outlined,
      emojis: [
        '☕', '🍵', '🍕', '🍔', '🍟', '🍰', '🍫', '🍎',
        '🚀', '✈️', '🚗', '🏠', '📱', '💻', '📷', '⏰',
      ],
    ),
  ];

  final ScrollController _scrollController = ScrollController();
  final ValueNotifier<int> _activeCategoryIndex = ValueNotifier<int>(0);

  late List<_EmojiCategory> _categories;
  List<double> _sectionOffsets = const <double>[];
  double _lastViewportWidth = 0.0;
  int _scrollAnimationToken = 0;

  @override
  void initState() {
    super.initState();
    _categories = _buildCategories(widget.recentEmojis);
    _scrollController.addListener(_onScroll);
  }

  @override
  void didUpdateWidget(covariant _EmojiPanelWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldRecentCount = oldWidget.recentEmojis.length;
    final newRecentCount = widget.recentEmojis.length;

    _categories = _buildCategories(widget.recentEmojis);

    if (_lastViewportWidth > 0) {
      final oldRows = (oldRecentCount / _Style.emojiGridColumns).ceil();
      final newRows = (newRecentCount / _Style.emojiGridColumns).ceil();

      if (oldRows != newRows) {
        final cellSize = _cellSizeForWidth(_lastViewportWidth);
        final delta = _recentBlockHeight(newRows, cellSize) -
            _recentBlockHeight(oldRows, cellSize);

        if (oldRecentCount == 0 && newRecentCount > 0) {
          final shifted = _activeCategoryIndex.value + 1;
          _activeCategoryIndex.value = shifted.clamp(0, _categories.length - 1);
        } else if (oldRecentCount > 0 && newRecentCount == 0) {
          final shifted = _activeCategoryIndex.value - 1;
          _activeCategoryIndex.value = shifted.clamp(0, _categories.length - 1);
        }

        if (_scrollController.hasClients && _scrollController.offset > 20.0 && delta != 0) {
          final target = _scrollController.offset + delta;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted || !_scrollController.hasClients) return;
            final clamped = target.clamp(
              0.0,
              _scrollController.position.maxScrollExtent,
            );
            _scrollController.jumpTo(clamped);
          });
        }
      }

      _sectionOffsets = _computeSectionOffsets(_lastViewportWidth, _categories);
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _activeCategoryIndex.dispose();
    super.dispose();
  }

  List<_EmojiCategory> _buildCategories(List<String> recent) {
    if (recent.isEmpty) return _staticCategories;
    return [
      _EmojiCategory(
        id: 'recent',
        title: 'Recent',
        icon: CupertinoIcons.clock,
        emojis: recent,
      ),
      ..._staticCategories,
    ];
  }

  double _cellSizeForWidth(double viewportWidth) {
    final gridWidth =
        (viewportWidth - (_Style.emojiPanelInnerPadding * 2)).clamp(1.0, double.infinity);
    final totalSpacing = _Style.emojiGridSpacing * (_Style.emojiGridColumns - 1);
    return (gridWidth - totalSpacing) / _Style.emojiGridColumns;
  }

  double _gridHeightForRows(int rows, double cellSize) {
    if (rows <= 0) return 0.0;
    return (rows * cellSize) + ((rows - 1) * _Style.emojiGridSpacing);
  }

  double _recentBlockHeight(int rows, double cellSize) {
    if (rows <= 0) return 0.0;
    return _Style.emojiSectionHeaderHeight +
        _Style.emojiSectionHeaderBottomGap +
        _gridHeightForRows(rows, cellSize) +
        _Style.emojiSectionGap;
  }

  List<double> _computeSectionOffsets(
    double viewportWidth,
    List<_EmojiCategory> categories,
  ) {
    final cellSize = _cellSizeForWidth(viewportWidth);
    final offsets = <double>[];
    double cursor = 0.0;

    for (int i = 0; i < categories.length; i++) {
      offsets.add(cursor);
      final topPad = i == 0 ? _Style.emojiScrollTopPadding : 0.0;
      final rows = (categories[i].emojis.length / _Style.emojiGridColumns).ceil();
      final gridHeight = _gridHeightForRows(rows, cellSize);
      final bottomPad =
          i == categories.length - 1 ? _Style.emojiScrollBottomPadding : _Style.emojiSectionGap;

      cursor += topPad +
          _Style.emojiSectionHeaderHeight +
          _Style.emojiSectionHeaderBottomGap +
          gridHeight +
          bottomPad;
    }

    return offsets;
  }

  void _onScroll() {
    if (_scrollAnimationToken != 0 ||
        !_scrollController.hasClients ||
        _sectionOffsets.isEmpty) {
      return;
    }

    final position = _scrollController.position;
    final offset = position.pixels;

    int active = 0;
    if (position.maxScrollExtent > 0 && offset >= position.maxScrollExtent - 2.0) {
      active = _categories.length - 1;
    } else {
      final probe = offset + _Style.emojiScrollTopPadding + 14.0;
      for (int i = _sectionOffsets.length - 1; i >= 0; i--) {
        if (probe >= _sectionOffsets[i]) {
          active = i;
          break;
        }
      }
    }

    if (_activeCategoryIndex.value != active) {
      _activeCategoryIndex.value = active;
    }
  }

  void _scrollToCategory(int index) {
    if (index < 0 || index >= _sectionOffsets.length) return;
    HapticFeedback.selectionClick();
    _activeCategoryIndex.value = index;

    if (!_scrollController.hasClients) return;

    final rawTarget = index == 0
        ? 0.0
        : (_sectionOffsets[index] - _Style.emojiScrollTopPadding);
    final target = rawTarget.clamp(0.0, _scrollController.position.maxScrollExtent);

    final token = ++_scrollAnimationToken;
    _scrollController
        .animateTo(
          target,
          duration: _Style.emojiCategoryScrollDuration,
          curve: Curves.easeOutCubic,
        )
        .whenComplete(() {
          if (_scrollAnimationToken == token) {
            _scrollAnimationToken = 0;
          }
        });
  }

  @override
  Widget build(BuildContext context) {
    final hasRecent = widget.recentEmojis.isNotEmpty;

    return SafeArea(
      top: false,
      left: false,
      right: false,
      minimum: const EdgeInsets.only(bottom: _Style.emojiPanelBottomSpacing),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: _Style.horizontalOuterPadding,
        ),
        child: SizedBox(
          height: widget.height,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(_Style.emojiPanelRadius),
            child: BackdropFilter(
              filter: _Style.glassBlurFilter,
              child: Container(
                decoration: _Style.glassSurfaceDecoration(
                  radius: _Style.emojiPanelRadius,
                ),
                child: Column(
                  children: [
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          if (_lastViewportWidth != constraints.maxWidth ||
                              _sectionOffsets.length != _categories.length) {
                            _lastViewportWidth = constraints.maxWidth;
                            _sectionOffsets = _computeSectionOffsets(
                              constraints.maxWidth,
                              _categories,
                            );
                          }

                          return ShaderMask(
                            shaderCallback: _viewportFadeGradient.createShader,
                            blendMode: BlendMode.dstIn,
                            child: MediaQuery.removePadding(
                              context: context,
                              removeTop: true,
                              removeBottom: true,
                              child: CustomScrollView(
                                controller: _scrollController,
                                physics: const BouncingScrollPhysics(
                                  parent: AlwaysScrollableScrollPhysics(),
                                ),
                                slivers: [
                                  for (int i = 0; i < _categories.length; i++) ...[
                                    SliverPadding(
                                      padding: EdgeInsets.fromLTRB(
                                        _Style.emojiPanelInnerPadding + 2,
                                        i == 0 ? _Style.emojiScrollTopPadding : 0.0,
                                        _Style.emojiPanelInnerPadding + 2,
                                        _Style.emojiSectionHeaderBottomGap,
                                      ),
                                      sliver: SliverToBoxAdapter(
                                        child: SizedBox(
                                          height: _Style.emojiSectionHeaderHeight,
                                          child: Align(
                                            alignment: AlignmentDirectional.centerStart,
                                            child: _EmojiSectionHeader(
                                              title: _categories[i].title,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    SliverPadding(
                                      padding: EdgeInsets.fromLTRB(
                                        _Style.emojiPanelInnerPadding,
                                        0.0,
                                        _Style.emojiPanelInnerPadding,
                                        i == _categories.length - 1
                                            ? _Style.emojiScrollBottomPadding
                                            : (hasRecent && i == 0 ? 0.0 : _Style.emojiSectionGap),
                                      ),
                                      sliver: SliverGrid(
                                        gridDelegate: _gridDelegate,
                                        delegate: SliverChildBuilderDelegate(
                                          (_, index) {
                                            final emoji = _categories[i].emojis[index];
                                            return _EmojiCellWidget(
                                              key: ValueKey('${_categories[i].id}_$emoji'),
                                              emoji: emoji,
                                              onTap: () => widget.onEmojiSelected(emoji),
                                            );
                                          },
                                          childCount: _categories[i].emojis.length,
                                        ),
                                      ),
                                    ),
                                    if (hasRecent && i == 0)
                                      SliverToBoxAdapter(
                                        child: SizedBox(
                                          height: _Style.emojiSectionGap,
                                          child: Center(
                                            child: Container(
                                              height: _Style.thinBorderWidth,
                                              margin: const EdgeInsets.symmetric(
                                                horizontal: _Style.emojiPanelInnerPadding,
                                              ),
                                              color: Colors.white.withOpacity(
                                                _Style.emojiSeparatorOpacity,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    _EmojiCategoryDock(
                      categories: _categories,
                      activeCategoryIndex: _activeCategoryIndex,
                      onCategoryTap: _scrollToCategory,
                      onBackspace: widget.onBackspace,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EmojiCategoryDock extends StatelessWidget {
  final List<_EmojiCategory> categories;
  final ValueNotifier<int> activeCategoryIndex;
  final ValueChanged<int> onCategoryTap;
  final VoidCallback onBackspace;

  const _EmojiCategoryDock({
    required this.categories,
    required this.activeCategoryIndex,
    required this.onCategoryTap,
    required this.onBackspace,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: _Style.emojiDockHeight,
      padding: const EdgeInsets.symmetric(
        horizontal: _Style.emojiDockHorizontalPadding,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(_Style.emojiDockSurfaceOpacity),
        border: Border(
          top: BorderSide(
            color: Colors.white.withOpacity(_Style.emojiSeparatorOpacity),
            width: _Style.thinBorderWidth,
          ),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: ValueListenableBuilder<int>(
              valueListenable: activeCategoryIndex,
              builder: (context, activeIndex, _) {
                return Row(
                  children: [
                    for (int i = 0; i < categories.length; i++)
                      Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => onCategoryTap(i),
                          child: SizedBox(
                            height: _Style.emojiDockHeight,
                            child: Center(
                              child: AnimatedContainer(
                                duration: _Style.switchDuration,
                                curve: Curves.easeOutCubic,
                                width: _Style.emojiDockIndicatorWidth,
                                height: _Style.emojiDockIndicatorHeight,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(
                                    _Style.emojiDockIndicatorRadius,
                                  ),
                                  color: activeIndex == i
                                      ? _Style.accentColor.withOpacity(
                                          _Style.emojiActiveSurfaceOpacity,
                                        )
                                      : Colors.transparent,
                                  border: Border.all(
                                    color: activeIndex == i
                                        ? _Style.accentColor.withOpacity(
                                            _Style.emojiActiveBorderOpacity,
                                          )
                                        : Colors.transparent,
                                    width: _Style.thinBorderWidth,
                                  ),
                                ),
                                child: Icon(
                                  categories[i].icon,
                                  size: _Style.emojiDockIconSize,
                                  color: activeIndex == i
                                      ? _Style.accentColor
                                      : _Style.iconColor,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
          Container(
            width: _Style.thinBorderWidth,
            height: _Style.emojiDockDividerHeight,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            color: Colors.white.withOpacity(_Style.emojiSeparatorOpacity),
          ),
          _EmojiBackspaceButton(onBackspace: onBackspace),
        ],
      ),
    );
  }
}

class _EmojiBackspaceButton extends StatefulWidget {
  final VoidCallback onBackspace;

  const _EmojiBackspaceButton({required this.onBackspace});

  @override
  State<_EmojiBackspaceButton> createState() => _EmojiBackspaceButtonState();
}

class _EmojiBackspaceButtonState extends State<_EmojiBackspaceButton> {
  Timer? _repeatTimer;
  bool _isPressed = false;

  void _setPressed(bool value) {
    if (_isPressed == value) return;
    setState(() => _isPressed = value);
  }

  void _startContinuousDelete() {
    _stopContinuousDelete();
    widget.onBackspace();
    _repeatTimer = Timer.periodic(
      _Style.emojiBackspaceRepeatInterval,
      (_) => widget.onBackspace(),
    );
  }

  void _stopContinuousDelete() {
    _repeatTimer?.cancel();
    _repeatTimer = null;
  }

  @override
  void dispose() {
    _stopContinuousDelete();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onBackspace,
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () {
        _stopContinuousDelete();
        _setPressed(false);
      },
      onLongPressStart: (_) {
        _setPressed(true);
        _startContinuousDelete();
      },
      onLongPressEnd: (_) {
        _stopContinuousDelete();
        _setPressed(false);
      },
      onLongPressCancel: () {
        _stopContinuousDelete();
        _setPressed(false);
      },
      child: SizedBox(
        width: _Style.emojiBackspaceButtonWidth,
        height: _Style.emojiDockHeight,
        child: Center(
          child: AnimatedContainer(
            duration: _Style.emojiPressDuration,
            curve: Curves.easeOut,
            width: _Style.emojiDockIndicatorWidth,
            height: _Style.emojiDockIndicatorHeight,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(_Style.emojiDockIndicatorRadius),
              color: _isPressed
                  ? Colors.white.withOpacity(_Style.emojiPressSurfaceOpacity)
                  : Colors.transparent,
            ),
            child: AnimatedScale(
              scale: _isPressed ? _Style.emojiPressScale : 1.0,
              duration: _Style.emojiPressDuration,
              curve: Curves.easeOut,
              child: Icon(
                CupertinoIcons.delete_left,
                size: _Style.emojiBackspaceIconSize,
                color: _isPressed ? _Style.textColor : _Style.iconColor,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EmojiSectionHeader extends StatelessWidget {
  final String title;

  const _EmojiSectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: TextStyle(
        color: Colors.white.withOpacity(_Style.emojiSectionLabelOpacity),
        fontSize: _Style.emojiSectionLabelSize,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.35,
        height: 1.1,
      ),
    );
  }
}

class _EmojiCellWidget extends StatefulWidget {
  final String emoji;
  final VoidCallback onTap;

  const _EmojiCellWidget({
    super.key,
    required this.emoji,
    required this.onTap,
  });

  @override
  State<_EmojiCellWidget> createState() => _EmojiCellWidgetState();
}

class _EmojiCellWidgetState extends State<_EmojiCellWidget> {
  bool _isPressed = false;

  void _setPressed(bool value) {
    if (_isPressed == value) return;
    setState(() => _isPressed = value);
  }

  void _handleTap() {
    HapticFeedback.selectionClick();
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _handleTap,
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      child: AnimatedContainer(
        duration: _Style.emojiPressDuration,
        curve: Curves.easeOutCubic,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(_Style.emojiCellRadius),
          color: _isPressed
              ? Colors.white.withOpacity(_Style.emojiPressSurfaceOpacity)
              : Colors.transparent,
        ),
        child: AnimatedScale(
          scale: _isPressed ? _Style.emojiPressScale : 1.0,
          duration: _Style.emojiPressDuration,
          curve: Curves.easeOutCubic,
          child: Center(
            child: Text(
              widget.emoji,
              textAlign: TextAlign.center,
              textScaler: TextScaler.noScaling,
              textHeightBehavior: const TextHeightBehavior(
                applyHeightToFirstAscent: false,
                applyHeightToLastDescent: false,
                leadingDistribution: TextLeadingDistribution.even,
              ),
              style: const TextStyle(
                fontFamily: _Style.emojiFontFamily,
                fontSize: _Style.emojiGlyphSize,
                height: _Style.emojiGlyphLineHeight,
                leadingDistribution: TextLeadingDistribution.even,
              ),
            ),
          ),
        ),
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
