// ============================================================
// chat_input.dart — ChatX Geometric Pill-Morph Input Bar
// ============================================================

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:chatx/screens/chat/models/message_model.dart';

// ── Geometric Dark Palette & Metrics ────────────────────────
class _GeoStyle {
  // Surfaces
  static const Color outerShell = Color(0xFF13151A);
  static const Color innerCapsule = Color(0xFF1C1F27);
  static const Color innerCapsuleFocused = Color(0xFF20242E);
  static const Color panelSurface = Color(0xFF101217);

  // Borders & Dividers
  static const Color outerBorderIdle = Color(0xFF222631);
  static const Color outerBorderFocused = Color(0xFF313847);
  static const Color innerBorderIdle = Color(0xFF282D3A);
  static const Color innerBorderFocused = Color(0x5522C55E);
  static const Color slotDivider = Color(0xFF2F3544);

  // Send Green Accent
  static const Color greenLight = Color(0xFF2AD167);
  static const Color greenDeep = Color(0xFF16A34A);
  static const Color greenAccent = Color(0xFF22C55E);
  static const Color greenGlow = Color(0x4522C55E);

  // Typography & Icons
  static const Color textPrimary = Color(0xFFF3F4F6);
  static const Color textSecondary = Color(0xFF9CA3AF);
  static const Color textHint = Color(0xFF6B7280);
  static const Color iconIdle = Color(0xFFB5BCC9);

  // Shadow
  static const Color shellShadow = Color(0x66000000);

  // Geometry
  static const double outerRadius = 28.0;
  static const double unitHeight = 42.0;
  static const double unitRadius = 21.0;
  static const double dualCapsuleWidth = 86.0;
  static const double sendCapsuleWidth = 46.0;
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
    _controller.text = widget.initialDraft;
    _hasText = _controller.text.trim().isNotEmpty;

    _controller.addListener(_onTextChanged);
    _focusNode.addListener(_onFocusChanged);
  }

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

    final pending = widget.onSend(text, widget.replyMessage?.id);

    _controller.clear();
    if (!_showEmoji) _focusNode.requestFocus();

    final ok = await pending;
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
          offset: selection.start + emoji.length,
        ),
      );
    } else {
      _controller.text = text + emoji;
    }
  }

  @override
  Widget build(BuildContext context) {
    final appDirection = Directionality.of(context);
    final bool isActiveShell =
        _isFocused || _showEmoji || widget.replyMessage != null;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            decoration: BoxDecoration(
              color: _GeoStyle.outerShell,
              borderRadius: BorderRadius.circular(_GeoStyle.outerRadius),
              border: Border.all(
                color: isActiveShell
                    ? _GeoStyle.outerBorderFocused
                    : _GeoStyle.outerBorderIdle,
                width: 1.0,
              ),
              boxShadow: const [
                BoxShadow(
                  color: _GeoStyle.shellShadow,
                  blurRadius: 20,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(_GeoStyle.outerRadius),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // ── Reply Preview Bar ──────────────────────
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
                              const _SubtleDivider(),
                            ],
                          ),
                  ),

                  // ── Geometric 3-Part Row (Strict LTR Layout) ─
                  Padding(
                    padding: const EdgeInsets.all(7),
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          // 1) أقصى الشمال: دائرة فيها علامة +
                          const _PlusCircleButton(),

                          const SizedBox(width: 8),

                          // 2) المنتصف: قطعة مستقيمة انسيابية للكتابة
                          Expanded(
                            child: _TypingCapsule(
                              controller: _controller,
                              focusNode: _focusNode,
                              isFocused: _isFocused,
                              textDirection: appDirection,
                            ),
                          ),

                          const SizedBox(width: 8),

                          // 3) أقصى اليمين: إيموجي + مايك -> تتحول لأخضر للإرسال
                          _RightMorphCapsule(
                            hasText: _hasText,
                            isEmojiActive: _showEmoji,
                            onToggleEmoji: _toggleEmoji,
                            onSend: _send,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        // ── Emoji & Stickers Drawer ──────────────────────────
        AnimatedSize(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _showEmoji
              ? _EmojiStickerPanel(onEmojiSelected: _insertEmoji)
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}

// ── 1) Far-Left Plus Circle Button ──────────────────────────
class _PlusCircleButton extends StatelessWidget {
  const _PlusCircleButton();

  @override
  Widget build(BuildContext context) {
    return _ScaleTap(
      onTap: () => _comingSoon(context),
      child: Container(
        width: _GeoStyle.unitHeight,
        height: _GeoStyle.unitHeight,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: _GeoStyle.innerCapsule,
          border: Border.all(
            color: _GeoStyle.innerBorderIdle,
            width: 1.0,
          ),
        ),
        child: const Icon(
          Icons.add_rounded,
          color: _GeoStyle.iconIdle,
          size: 22,
        ),
      ),
    );
  }
}

// ── 2) Center Smooth Typing Capsule ─────────────────────────
class _TypingCapsule extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool isFocused;
  final TextDirection textDirection;

  const _TypingCapsule({
    required this.controller,
    required this.focusNode,
    required this.isFocused,
    required this.textDirection,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      constraints: const BoxConstraints(minHeight: _GeoStyle.unitHeight),
      decoration: BoxDecoration(
        color: isFocused
            ? _GeoStyle.innerCapsuleFocused
            : _GeoStyle.innerCapsule,
        borderRadius: BorderRadius.circular(_GeoStyle.unitRadius),
        border: Border.all(
          color: isFocused
              ? _GeoStyle.innerBorderFocused
              : _GeoStyle.innerBorderIdle,
          width: 1.0,
        ),
      ),
      alignment: Alignment.center,
      child: Directionality(
        textDirection: textDirection,
        child: TextField(
          controller: controller,
          focusNode: focusNode,
          maxLines: 5,
          minLines: 1,
          maxLength: 4000,
          buildCounter: (_, {required currentLength, required isFocused, maxLength}) =>
              null,
          textAlignVertical: TextAlignVertical.center,
          style: const TextStyle(
            color: _GeoStyle.textPrimary,
            fontSize: _GeoStyle.inputFontSize,
            height: 1.35,
          ),
          cursorColor: _GeoStyle.greenAccent,
          cursorWidth: 1.7,
          cursorRadius: const Radius.circular(2),
          keyboardType: TextInputType.multiline,
          textInputAction: TextInputAction.newline,
          decoration: const InputDecoration(
            hintText: 'اكتب رسالة...',
            hintStyle: TextStyle(
              color: _GeoStyle.textHint,
              fontSize: 14,
              fontWeight: FontWeight.w400,
            ),
            border: InputBorder.none,
            isDense: true,
            contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          ),
        ),
      ),
    );
  }
}

// ── 3) Far-Right Dual Capsule (Emoji + Mic) -> Green Send ───
class _RightMorphCapsule extends StatelessWidget {
  final bool hasText;
  final bool isEmojiActive;
  final VoidCallback onToggleEmoji;
  final VoidCallback onSend;

  const _RightMorphCapsule({
    required this.hasText,
    required this.isEmojiActive,
    required this.onToggleEmoji,
    required this.onSend,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      width: hasText ? _GeoStyle.sendCapsuleWidth : _GeoStyle.dualCapsuleWidth,
      height: _GeoStyle.unitHeight,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(_GeoStyle.unitRadius),
        gradient: LinearGradient(
          colors: hasText
              ? const [_GeoStyle.greenLight, _GeoStyle.greenDeep]
              : const [_GeoStyle.innerCapsule, _GeoStyle.innerCapsule],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(
          color: hasText
              ? const Color(0x33FFFFFF)
              : _GeoStyle.innerBorderIdle,
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: hasText ? _GeoStyle.greenGlow : Colors.transparent,
            blurRadius: hasText ? 14 : 0,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(_GeoStyle.unitRadius),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 190),
          switchInCurve: Curves.easeOutBack,
          switchOutCurve: Curves.easeIn,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.78, end: 1.0).animate(animation),
              child: child,
            ),
          ),
          child: hasText
              ? _ScaleTap(
                  key: const ValueKey('green_send_action'),
                  onTap: onSend,
                  child: const SizedBox.expand(
                    child: Center(
                      child: Padding(
                        padding: EdgeInsets.only(left: 2),
                        child: Icon(
                          Icons.send_rounded,
                          color: Colors.white,
                          size: 19,
                        ),
                      ),
                    ),
                  ),
                )
              : FittedBox(
                  key: const ValueKey('emoji_mic_pair'),
                  fit: BoxFit.scaleDown,
                  child: SizedBox(
                    width: _GeoStyle.dualCapsuleWidth,
                    height: _GeoStyle.unitHeight,
                    child: Row(
                      children: [
                        // عنصر الإيموجيز والاستيكرز
                        Expanded(
                          child: _ScaleTap(
                            onTap: onToggleEmoji,
                            child: SizedBox.expand(
                              child: Center(
                                child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 160),
                                  child: Icon(
                                    isEmojiActive
                                        ? Icons.keyboard_alt_outlined
                                        : Icons.sentiment_satisfied_alt_rounded,
                                    key: ValueKey<bool>(isEmojiActive),
                                    color: isEmojiActive
                                        ? _GeoStyle.greenAccent
                                        : _GeoStyle.iconIdle,
                                    size: 20,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),

                        // فاصل هندسي ناعم بين العنصرين
                        Container(
                          width: 1.0,
                          height: 16.0,
                          color: _GeoStyle.slotDivider,
                        ),

                        // عنصر التسجيل الصوتي (المايك)
                        Expanded(
                          child: _ScaleTap(
                            onTap: () => _comingSoon(context),
                            child: const SizedBox.expand(
                              child: Center(
                                child: Icon(
                                  Icons.mic_none_rounded,
                                  color: _GeoStyle.iconIdle,
                                  size: 20,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

// ── Reply Preview Bar ───────────────────────────────────────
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
            width: 3,
            height: 32,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(2),
              gradient: const LinearGradient(
                colors: [_GeoStyle.greenLight, _GeoStyle.greenDeep],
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
                    color: _GeoStyle.greenAccent,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  previewText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _GeoStyle.textSecondary,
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
                color: _GeoStyle.innerCapsule,
                border: Border.all(
                  color: _GeoStyle.innerBorderIdle,
                  width: 0.8,
                ),
              ),
              child: const Icon(
                Icons.close_rounded,
                color: _GeoStyle.textSecondary,
                size: 15,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Hairline Divider ────────────────────────────────────────
class _SubtleDivider extends StatelessWidget {
  const _SubtleDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 0.8,
      margin: const EdgeInsets.symmetric(horizontal: 14),
      color: _GeoStyle.outerBorderIdle,
    );
  }
}

// ── Emoji & Stickers Panel ──────────────────────────────────
class _EmojiStickerPanel extends StatefulWidget {
  final ValueChanged<String> onEmojiSelected;

  const _EmojiStickerPanel({required this.onEmojiSelected});

  @override
  State<_EmojiStickerPanel> createState() => _EmojiStickerPanelState();
}

class _EmojiStickerPanelState extends State<_EmojiStickerPanel> {
  int _tabIndex = 0;

  static const List<String> _quickEmojis = [
    '😀', '😂', '😍', '😭', '🤩', '😎', '🥳', '😢',
    '😊', '👍', '👎', '❤️', '🔥', '🎉', '✨', '💯',
    '🤔', '😋', '🙄', '🙏', '🤝', '💪', '👀', '🤫',
    '🥂', '👑', '💎', '🖤', '⚡', '🫶', '👌', '🫡',
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 244,
      decoration: const BoxDecoration(
        color: _GeoStyle.panelSurface,
        border: Border(
          top: BorderSide(color: _GeoStyle.outerBorderIdle, width: 0.8),
        ),
      ),
      child: Column(
        children: [
          // شريط التبديل بين الإيموجي والاستيكرز
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
            child: Container(
              height: 34,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: _GeoStyle.outerShell,
                borderRadius: BorderRadius.circular(17),
                border: Border.all(
                  color: _GeoStyle.outerBorderIdle,
                  width: 0.8,
                ),
              ),
              child: Row(
                children: [
                  _PanelTab(
                    label: 'إيموجي',
                    selected: _tabIndex == 0,
                    onTap: () => setState(() => _tabIndex = 0),
                  ),
                  _PanelTab(
                    label: 'استيكرز',
                    selected: _tabIndex == 1,
                    onTap: () => setState(() => _tabIndex = 1),
                  ),
                ],
              ),
            ),
          ),

          Expanded(
            child: _tabIndex == 0
                ? GridView.builder(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 8,
                      mainAxisSpacing: 6,
                      crossAxisSpacing: 6,
                    ),
                    itemCount: _quickEmojis.length,
                    itemBuilder: (_, i) => _ScaleTap(
                      onTap: () => widget.onEmojiSelected(_quickEmojis[i]),
                      child: Center(
                        child: Text(
                          _quickEmojis[i],
                          style: const TextStyle(fontSize: 23),
                        ),
                      ),
                    ),
                  )
                : const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.sticky_note_2_outlined,
                          color: _GeoStyle.textHint,
                          size: 32,
                        ),
                        SizedBox(height: 8),
                        Text(
                          'مكتبة الاستيكرز قادمة قريباً',
                          style: TextStyle(
                            color: _GeoStyle.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _PanelTab extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _PanelTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? _GeoStyle.innerCapsule : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? _GeoStyle.greenAccent : _GeoStyle.textSecondary,
              fontSize: 12.5,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
        ),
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
            Icon(Icons.auto_awesome_rounded,
                color: _GeoStyle.greenAccent, size: 16),
            SizedBox(width: 8),
            Text(
              'الميزة دي قادمة قريباً',
              style: TextStyle(
                color: _GeoStyle.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        backgroundColor: _GeoStyle.innerCapsule,
        behavior: SnackBarBehavior.floating,
        elevation: 8,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: _GeoStyle.innerBorderFocused, width: 0.8),
        ),
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 86),
        duration: const Duration(milliseconds: 1400),
      ),
    );
}
