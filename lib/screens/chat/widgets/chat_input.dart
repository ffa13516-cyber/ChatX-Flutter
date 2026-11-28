// ============================================================
// chat_input.dart — ChatX Obsidian & Champagne Luxury Input Bar
// ============================================================

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:chatx/screens/chat/models/message_model.dart';

// ── Quiet Luxury Palette & Metrics ──────────────────────────
class _Luxury {
  // Obsidian Matte Surfaces
  static const Color surfaceTop = Color(0xFF18191F);
  static const Color surfaceBottom = Color(0xFF101115);
  static const Color buttonSurface = Color(0xFF1C1E26);
  static const Color panelSurface = Color(0xFF0E0F13);

  // Champagne Gold & Warm Platinum
  static const Color gold = Color(0xFFC9A96E);
  static const Color goldLight = Color(0xFFE6CE9E);
  static const Color goldDeep = Color(0xFFA28046);
  static const Color onGold = Color(0xFF0E0F13);

  // Typography & Icons
  static const Color textPrimary = Color(0xFFF2EFE9);
  static const Color textSecondary = Color(0xFFA3A098);
  static const Color textHint = Color(0xFF6B6964);
  static const Color iconIdle = Color(0xFF9E9B93);

  // Hairline Borders & Glows
  static const Color borderIdle = Color(0x18FFFFFF);
  static const Color borderFocused = Color(0x66C9A96E);
  static const Color buttonBorder = Color(0x14FFFFFF);
  static const Color goldGlow = Color(0x28C9A96E);
  static const Color deepShadow = Color(0x73000000);

  // Geometry
  static const double composerRadius = 26.0;
  static const double actionSize = 38.0;
  static const double inputFontSize = 15.0;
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

class _ChatInputState extends State<ChatInput> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  bool _hasText = false;
  bool _isFocused = false;
  bool _showEmoji = false;

  @override
  void initState() {
    super.initState();
    // المسودة لازم تتحط قبل addListener عشان منعملش setState جوه initState.
    _controller.text = widget.initialDraft;
    _hasText = _controller.text.trim().isNotEmpty;

    _controller.addListener(_onTextChanged);
    _focusNode.addListener(_onFocusChanged);
  }

  /// لو الكيبورد فتح: حدّث حالة التركيز واقفل لوحة الإيموجي.
  void _onFocusChanged() {
    final focused = _focusNode.hasFocus;
    final closeEmoji = focused && _showEmoji;
    if (focused == _isFocused && !closeEmoji) return;

    setState(() {
      _isFocused = focused;
      if (closeEmoji) _showEmoji = false;
    });
  }

  void _onTextChanged() {
    widget.onDraftChanged?.call(_controller.text);

    final hasText = _controller.text.trim().isNotEmpty;
    if (hasText == _hasText) return;
    setState(() => _hasText = hasText);
  }

  @override
  void dispose() {
    _controller.removeListener(_onTextChanged);
    _focusNode.removeListener(_onFocusChanged);
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;

    HapticFeedback.lightImpact();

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
    HapticFeedback.selectionClick();
    setState(() => _showEmoji = !_showEmoji);
    if (_showEmoji) {
      _focusNode.unfocus();
    } else {
      _focusNode.requestFocus();
    }
  }

  void _insertEmoji(String emoji) {
    HapticFeedback.selectionClick();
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
  }

  @override
  Widget build(BuildContext context) {
    final bool isElevatedBorder = _isFocused || _showEmoji || widget.replyMessage != null;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(_Luxury.composerRadius),
              gradient: const LinearGradient(
                colors: [_Luxury.surfaceTop, _Luxury.surfaceBottom],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
              border: Border.all(
                color: isElevatedBorder ? _Luxury.borderFocused : _Luxury.borderIdle,
                width: 0.8,
              ),
              boxShadow: [
                const BoxShadow(
                  color: _Luxury.deepShadow,
                  blurRadius: 22,
                  offset: Offset(0, 8),
                ),
                if (isElevatedBorder)
                  const BoxShadow(
                    color: Color(0x16C9A96E),
                    blurRadius: 16,
                    spreadRadius: 0,
                    offset: Offset(0, 2),
                  ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(_Luxury.composerRadius),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // ── Integrated Reply Header ────────────────
                  AnimatedSize(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.bottomCenter,
                    child: widget.replyMessage == null
                        ? const SizedBox.shrink()
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _ReplyPreviewBar(
                                message: widget.replyMessage!,
                                onCancel: widget.onCancelReply,
                              ),
                              const _HairlineDivider(),
                            ],
                          ),
                  ),

                  // ── Main Composer Row ──────────────────────
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 7, 8, 7),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const _AttachButton(),
                        const SizedBox(width: 6),
                        Expanded(
                          child: _ComposerTextField(
                            controller: _controller,
                            focusNode: _focusNode,
                          ),
                        ),
                        _EmojiToggleButton(
                          isActive: _showEmoji,
                          onTap: _toggleEmoji,
                        ),
                        const SizedBox(width: 6),
                        _SendOrMicButton(
                          hasText: _hasText,
                          onSend: _send,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        // ── Bespoke Emoji Drawer ─────────────────────────────
        AnimatedSize(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _showEmoji
              ? _EmojiPanelWidget(onEmojiSelected: _insertEmoji)
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}

// ── Text Field ──────────────────────────────────────────────
class _ComposerTextField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;

  const _ComposerTextField({
    required this.controller,
    required this.focusNode,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      focusNode: focusNode,
      maxLines: 5,
      minLines: 1,
      maxLength: 4000, // حد مستند Firestore 1MiB — نص أطول بيفشل
      buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
      style: const TextStyle(
        color: _Luxury.textPrimary,
        fontSize: _Luxury.inputFontSize,
        height: 1.35,
        letterSpacing: 0.15,
      ),
      cursorColor: _Luxury.gold,
      cursorWidth: 1.6,
      cursorRadius: const Radius.circular(2),
      keyboardType: TextInputType.multiline,
      textInputAction: TextInputAction.newline,
      decoration: const InputDecoration(
        hintText: 'اكتب رسالة...',
        hintStyle: TextStyle(
          color: _Luxury.textHint,
          fontSize: 14,
          fontWeight: FontWeight.w400,
        ),
        border: InputBorder.none,
        isDense: true,
        contentPadding: EdgeInsets.symmetric(horizontal: 6, vertical: 9),
      ),
    );
  }
}

// ── Emoji Toggle Button ─────────────────────────────────────
class _EmojiToggleButton extends StatelessWidget {
  final bool isActive;
  final VoidCallback onTap;

  const _EmojiToggleButton({
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return _ScaleTap(
      onTap: onTap,
      child: SizedBox(
        width: 34,
        height: _Luxury.actionSize,
        child: Center(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            transitionBuilder: (child, anim) => FadeTransition(
              opacity: anim,
              child: ScaleTransition(scale: anim, child: child),
            ),
            child: Icon(
              isActive ? Icons.keyboard_alt_outlined : Icons.sentiment_satisfied_rounded,
              key: ValueKey<bool>(isActive),
              color: isActive ? _Luxury.gold : _Luxury.iconIdle,
              size: 21,
            ),
          ),
        ),
      ),
    );
  }
}

// ── Send (Champagne Gold Coin) / Mic Button ─────────────────
class _SendOrMicButton extends StatelessWidget {
  final bool hasText;
  final VoidCallback onSend;

  const _SendOrMicButton({
    required this.hasText,
    required this.onSend,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      switchInCurve: Curves.easeOutBack,
      switchOutCurve: Curves.easeIn,
      transitionBuilder: (child, anim) => FadeTransition(
        opacity: anim,
        child: ScaleTransition(scale: anim, child: child),
      ),
      child: hasText
          ? _ScaleTap(
              key: const ValueKey('send_active'),
              onTap: onSend,
              child: Container(
                width: _Luxury.actionSize,
                height: _Luxury.actionSize,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [_Luxury.goldLight, _Luxury.gold, _Luxury.goldDeep],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: _Luxury.goldGlow,
                      blurRadius: 12,
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.arrow_upward_rounded,
                  color: _Luxury.onGold,
                  size: 20,
                ),
              ),
            )
          : _ScaleTap(
              key: const ValueKey('mic_inactive'),
              onTap: () => _comingSoon(context),
              child: Container(
                width: _Luxury.actionSize,
                height: _Luxury.actionSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _Luxury.buttonSurface,
                  border: Border.all(color: _Luxury.buttonBorder, width: 0.7),
                ),
                child: const Icon(
                  Icons.mic_none_rounded,
                  color: _Luxury.iconIdle,
                  size: 20,
                ),
              ),
            ),
    );
  }
}

// ── Minimalist Attach Button (+) ────────────────────────────
class _AttachButton extends StatelessWidget {
  const _AttachButton();

  @override
  Widget build(BuildContext context) {
    return _ScaleTap(
      onTap: () => _comingSoon(context),
      child: Container(
        width: _Luxury.actionSize,
        height: _Luxury.actionSize,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: _Luxury.buttonSurface,
          border: Border.all(color: _Luxury.buttonBorder, width: 0.7),
        ),
        child: const Icon(
          Icons.add_rounded,
          color: _Luxury.textSecondary,
          size: 20,
        ),
      ),
    );
  }
}

// ── Integrated Reply Header ─────────────────────────────────
class _ReplyPreviewBar extends StatelessWidget {
  final Message message;
  final VoidCallback? onCancel;

  const _ReplyPreviewBar({
    required this.message,
    this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final String previewText;
    switch (message.type) {
      case MessageType.image:
        previewText = 'صورة';
        break;
      case MessageType.voice:
        previewText = 'رسالة صوتية';
        break;
      case MessageType.text:
        previewText = message.text;
        break;
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
      child: Row(
        children: [
          Container(
            width: 2.5,
            height: 32,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(2),
              gradient: const LinearGradient(
                colors: [_Luxury.goldLight, _Luxury.goldDeep],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  message.senderName ?? 'Unknown',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _Luxury.gold,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.2,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  previewText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _Luxury.textSecondary,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          _ScaleTap(
            onTap: () {
              HapticFeedback.selectionClick();
              onCancel?.call();
            },
            child: Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _Luxury.buttonSurface,
                border: Border.all(color: _Luxury.buttonBorder, width: 0.6),
              ),
              child: const Icon(
                Icons.close_rounded,
                color: _Luxury.textSecondary,
                size: 15,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Fading Metallic Hairline Divider ────────────────────────
class _HairlineDivider extends StatelessWidget {
  const _HairlineDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 0.6,
      margin: const EdgeInsets.symmetric(horizontal: 14),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Color(0x00C9A96E),
            Color(0x33C9A96E),
            Color(0x00C9A96E),
          ],
        ),
      ),
    );
  }
}

// ── Obsidian Emoji Drawer ───────────────────────────────────
class _EmojiPanelWidget extends StatelessWidget {
  final ValueChanged<String> onEmojiSelected;

  const _EmojiPanelWidget({required this.onEmojiSelected});

  static const List<String> _quickEmojis = [
    '😀', '😂', '😍', '😭', '🤩', '😎', '🥳', '😢',
    '😊', '👍', '👎', '❤️', '🔥', '🎉', '✨', '💯',
    '🤔', '😋', '🙄', '🙏', '🤝', '💪', '👀', '🤫',
    '🥂', '👑', '💎', '🖤', '⚡', '🫶', '👌', '🫡',
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 230,
      decoration: const BoxDecoration(
        color: _Luxury.panelSurface,
        border: Border(
          top: BorderSide(color: _Luxury.borderIdle, width: 0.6),
        ),
      ),
      child: Column(
        children: [
          Container(
            margin: const EdgeInsets.only(top: 10, bottom: 10),
            width: 34,
            height: 3.5,
            decoration: BoxDecoration(
              color: const Color(0x33C9A96E),
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          Expanded(
            child: GridView.builder(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 8,
                mainAxisSpacing: 6,
                crossAxisSpacing: 6,
              ),
              itemCount: _quickEmojis.length,
              itemBuilder: (_, i) => _ScaleTap(
                onTap: () => onEmojiSelected(_quickEmojis[i]),
                child: Center(
                  child: Text(
                    _quickEmojis[i],
                    style: const TextStyle(fontSize: 23),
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

// ── Tactile Press-Scale Wrapper ─────────────────────────────
class _ScaleTap extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;

  const _ScaleTap({
    super.key,
    required this.child,
    this.onTap,
  });

  @override
  State<_ScaleTap> createState() => _ScaleTapState();
}

class _ScaleTapState extends State<_ScaleTap> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.90 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

/// تنبيه راقي للعناصر اللي لسه مش متفعّلة.
void _comingSoon(BuildContext context) {
  HapticFeedback.selectionClick();
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.auto_awesome_rounded, color: _Luxury.gold, size: 16),
            SizedBox(width: 8),
            Text(
              'الميزة دي قادمة قريباً',
              style: TextStyle(
                color: _Luxury.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        backgroundColor: _Luxury.surfaceTop,
        behavior: SnackBarBehavior.floating,
        elevation: 8,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: _Luxury.borderFocused, width: 0.7),
        ),
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 86),
        duration: const Duration(milliseconds: 1400),
      ),
    );
}
