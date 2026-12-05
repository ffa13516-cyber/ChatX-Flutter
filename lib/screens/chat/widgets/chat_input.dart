// ============================================================
// chat_input.dart — ChatX Luxury Crystal Glass Input Bar
// ============================================================

import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:chatx/screens/chat/models/message_model.dart';

// ── Crystal Glass Palette & Precision Metrics ───────────────
class _CrystalStyle {
  // Outer Crystal Shell (Frosted Translucent Layers)
  static const Color shellTop = Color(0x30FFFFFF);
  static const Color shellMid = Color(0x181B2230);
  static const Color shellBottom = Color(0x520C0F16);

  // Inner Recessed Glass Field
  static const Color fieldTopIdle = Color(0x4D0B0E15);
  static const Color fieldBottomIdle = Color(0x33161C27);
  static const Color fieldTopFocused = Color(0x5E0D111A);
  static const Color fieldBottomFocused = Color(0x421A2230);

  // Micro Glass Circles (+ & Mic)
  static const Color orbTop = Color(0x2BFFFFFF);
  static const Color orbBottom = Color(0x0DFFFFFF);
  static const Color orbBorder = Color(0x38FFFFFF);

  // Crystal Specular Borders & Highlights
  static const Color topSheen = Color(0x66FFFFFF);
  static const Color rimBright = Color(0x59FFFFFF);
  static const Color rimMid = Color(0x14FFFFFF);
  static const Color rimCool = Color(0x30A6C8FF);
  static const Color rimGreenSoft = Color(0x5222C55E);

  static const Color fieldBorderIdle = Color(0x22FFFFFF);
  static const Color fieldBorderFocused = Color(0x6622C55E);

  // Panel Surface
  static const Color panelGlass = Color(0xB80E1118);
  static const Color panelBorder = Color(0x24FFFFFF);

  // Emerald Crystal Send Accent
  static const Color greenLight = Color(0xFF34E87A);
  static const Color greenDeep = Color(0xFF159B47);
  static const Color greenAccent = Color(0xFF22C55E);
  static const Color greenGlow = Color(0x5522C55E);
  static const Color greenTint = Color(0x2622C55E);

  // Typography & Icons
  static const Color textPrimary = Color(0xFFF7F9FC);
  static const Color textSecondary = Color(0xFFA7B0C0);
  static const Color textHint = Color(0xFF7D8799);
  static const Color iconIdle = Color(0xFFDCE3F0);

  // Ambient Shadows
  static const Color shellShadow = Color(0x70000000);

  // Soft Geometry
  static const double outerRadius = 30.0;
  static const double fieldMinHeight = 44.0;
  static const double fieldRadius = 22.0;
  static const double circleButtonSize = 38.0;
  static const double inlineEmojiSize = 36.0;
  static const double blurSigma = 26.0;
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

    if (selection.isValid &&
        selection.start >= 0 &&
        selection.end <= text.length) {
      final newText = text.replaceRange(selection.start, selection.end, emoji);
      _controller.value = TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(
          offset: selection.start + emoji.length,
        ),
      );
    } else {
      final updated = text + emoji;
      _controller.value = TextEditingValue(
        text: updated,
        selection: TextSelection.collapsed(offset: updated.length),
      );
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
          child: _CrystalShell(
            radius: _CrystalStyle.outerRadius,
            isActive: isActiveShell,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // ── Reply Preview Bar ────────────────────────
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
                            const _CrystalHairlineDivider(),
                          ],
                        ),
                ),

                // ── Crystal 3-Unit Row (Strict LTR Layout) ───
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 7, 8, 7),
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        // 1) أقصى الشمال: دائرة كريستالية فيها +
                        const Padding(
                          padding: EdgeInsets.only(bottom: 3),
                          child: _PlusCrystalButton(),
                        ),

                        const SizedBox(width: 8),

                        // 2) المنتصف: خانة الكتابة الزجاجية + أيقونة الإيموجي على اليمين جواها
                        Expanded(
                          child: _CrystalTypingField(
                            controller: _controller,
                            focusNode: _focusNode,
                            isFocused: _isFocused,
                            isEmojiActive: _showEmoji,
                            textDirection: appDirection,
                            onToggleEmoji: _toggleEmoji,
                          ),
                        ),

                        const SizedBox(width: 8),

                        // 3) أقصى اليمين: دائرة صغيرة للمايك -> تتحول لأخضر للإرسال
                        Padding(
                          padding: const EdgeInsets.only(bottom: 3),
                          child: _MicSendCrystalOrb(
                            hasText: _hasText,
                            onSend: _send,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        // ── Crystal Emoji & Stickers Drawer ──────────────────
        AnimatedSize(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _showEmoji
              ? _CrystalEmojiPanel(onEmojiSelected: _insertEmoji)
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}

// ── Outer Crystal Glass Shell with Specular Rim & Sheen ─────
class _CrystalShell extends StatelessWidget {
  final Widget child;
  final double radius;
  final bool isActive;

  const _CrystalShell({
    required this.child,
    required this.radius,
    required this.isActive,
  });

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(radius);

    return Container(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: const [
          BoxShadow(
            color: _CrystalStyle.shellShadow,
            blurRadius: 28,
            spreadRadius: -4,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: _CrystalStyle.blurSigma,
            sigmaY: _CrystalStyle.blurSigma,
          ),
          child: Stack(
            children: [
              // قاعدة الزجاج الكريستالي المتدرجة
              AnimatedContainer(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                decoration: BoxDecoration(
                  borderRadius: borderRadius,
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    stops: [0.0, 0.42, 1.0],
                    colors: [
                      _CrystalStyle.shellTop,
                      _CrystalStyle.shellMid,
                      _CrystalStyle.shellBottom,
                    ],
                  ),
                ),
                child: child,
              ),

              // خط لمعان علوي يحاكي انكسار الضوء على الكريستال
              Positioned(
                top: 0,
                left: 26,
                right: 26,
                child: IgnorePointer(
                  child: Container(
                    height: 1.0,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.transparent,
                          _CrystalStyle.topSheen,
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // إطار الكريستال المضيء المتدرج
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _CrystalRimPainter(
                      radius: radius,
                      strokeWidth: 1.1,
                      isActive: isActive,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Custom Specular Rim Painter (Authentic Cut-Crystal Edge) ─
class _CrystalRimPainter extends CustomPainter {
  final double radius;
  final double strokeWidth;
  final bool isActive;

  const _CrystalRimPainter({
    required this.radius,
    required this.strokeWidth,
    required this.isActive,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(strokeWidth / 2),
      Radius.circular(radius),
    );

    final gradient = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      stops: const [0.0, 0.35, 0.68, 1.0],
      colors: isActive
          ? const [
              _CrystalStyle.rimBright,
              _CrystalStyle.rimMid,
              _CrystalStyle.rimMid,
              _CrystalStyle.rimGreenSoft,
            ]
          : const [
              _CrystalStyle.rimBright,
              _CrystalStyle.rimMid,
              _CrystalStyle.rimMid,
              _CrystalStyle.rimCool,
            ],
    );

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..shader = gradient.createShader(rect);

    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(covariant _CrystalRimPainter oldDelegate) {
    return oldDelegate.radius != radius ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.isActive != isActive;
  }
}

// ── 1) Far-Left Plus Crystal Orb ────────────────────────────
class _PlusCrystalButton extends StatelessWidget {
  const _PlusCrystalButton();

  @override
  Widget build(BuildContext context) {
    return _ScaleTap(
      onTap: () => _comingSoon(context),
      child: Container(
        width: _CrystalStyle.circleButtonSize,
        height: _CrystalStyle.circleButtonSize,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [_CrystalStyle.orbTop, _CrystalStyle.orbBottom],
          ),
          border: Border.all(
            color: _CrystalStyle.orbBorder,
            width: 0.9,
          ),
        ),
        child: const Icon(
          Icons.add_rounded,
          color: _CrystalStyle.iconIdle,
          size: 20,
        ),
      ),
    );
  }
}

// ── 2) Center Recessed Crystal Typing Field + Right Emoji ───
class _CrystalTypingField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool isFocused;
  final bool isEmojiActive;
  final TextDirection textDirection;
  final VoidCallback onToggleEmoji;

  const _CrystalTypingField({
    required this.controller,
    required this.focusNode,
    required this.isFocused,
    required this.isEmojiActive,
    required this.textDirection,
    required this.onToggleEmoji,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      constraints: const BoxConstraints(minHeight: _CrystalStyle.fieldMinHeight),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(_CrystalStyle.fieldRadius),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isFocused
              ? const [
                  _CrystalStyle.fieldTopFocused,
                  _CrystalStyle.fieldBottomFocused,
                ]
              : const [
                  _CrystalStyle.fieldTopIdle,
                  _CrystalStyle.fieldBottomIdle,
                ],
        ),
        border: Border.all(
          color: isFocused
              ? _CrystalStyle.fieldBorderFocused
              : _CrystalStyle.fieldBorderIdle,
          width: 0.95,
        ),
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            // حقل الكتابة يحافظ على اتجاه التطبيق الطبيعي (عربي/إنجليزي)
            Expanded(
              child: Directionality(
                textDirection: textDirection,
                child: TextField(
                  controller: controller,
                  focusNode: focusNode,
                  maxLines: 5,
                  minLines: 1,
                  maxLength: 4000,
                  buildCounter: (
                    _, {
                    required currentLength,
                    required isFocused,
                    maxLength,
                  }) =>
                      null,
                  textAlignVertical: TextAlignVertical.center,
                  style: const TextStyle(
                    color: _CrystalStyle.textPrimary,
                    fontSize: _CrystalStyle.inputFontSize,
                    height: 1.35,
                  ),
                  cursorColor: _CrystalStyle.greenAccent,
                  cursorWidth: 1.7,
                  cursorRadius: const Radius.circular(2),
                  keyboardType: TextInputType.multiline,
                  textInputAction: TextInputAction.newline,
                  decoration: const InputDecoration(
                    hintText: 'اكتب رسالة...',
                    hintStyle: TextStyle(
                      color: _CrystalStyle.textHint,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w400,
                    ),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.fromLTRB(16, 11, 6, 11),
                  ),
                ),
              ),
            ),

            // أيقونة الإيموجي داخل خانة الكتابة على اليمين
            Padding(
              padding: const EdgeInsets.only(right: 4, bottom: 4),
              child: _InlineEmojiButton(
                isActive: isEmojiActive,
                onTap: onToggleEmoji,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Inline Emoji Trigger (Inside Typing Field - Right Side) ─
class _InlineEmojiButton extends StatelessWidget {
  final bool isActive;
  final VoidCallback onTap;

  const _InlineEmojiButton({
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return _ScaleTap(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        width: _CrystalStyle.inlineEmojiSize,
        height: _CrystalStyle.inlineEmojiSize,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isActive ? _CrystalStyle.greenTint : Colors.transparent,
          border: Border.all(
            color: isActive
                ? _CrystalStyle.rimGreenSoft
                : Colors.transparent,
            width: 0.85,
          ),
        ),
        child: Center(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 170),
            transitionBuilder: (child, anim) => ScaleTransition(
              scale: Tween<double>(begin: 0.78, end: 1.0).animate(anim),
              child: FadeTransition(opacity: anim, child: child),
            ),
            child: Icon(
              isActive
                  ? Icons.keyboard_alt_outlined
                  : Icons.sentiment_satisfied_alt_rounded,
              key: ValueKey<bool>(isActive),
              color: isActive
                  ? _CrystalStyle.greenAccent
                  : _CrystalStyle.iconIdle,
              size: 20,
            ),
          ),
        ),
      ),
    );
  }
}

// ── 3) Far-Right Compact Mic Orb -> Emerald Crystal Send ────
class _MicSendCrystalOrb extends StatelessWidget {
  final bool hasText;
  final VoidCallback onSend;

  const _MicSendCrystalOrb({
    required this.hasText,
    required this.onSend,
  });

  @override
  Widget build(BuildContext context) {
    return _ScaleTap(
      onTap: hasText ? onSend : () => _comingSoon(context),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 230),
        curve: Curves.easeOutCubic,
        width: _CrystalStyle.circleButtonSize,
        height: _CrystalStyle.circleButtonSize,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: hasText
                ? const [_CrystalStyle.greenLight, _CrystalStyle.greenDeep]
                : const [_CrystalStyle.orbTop, _CrystalStyle.orbBottom],
          ),
          border: Border.all(
            color: hasText
                ? const Color(0x66FFFFFF)
                : _CrystalStyle.orbBorder,
            width: 0.95,
          ),
          boxShadow: [
            BoxShadow(
              color: hasText ? _CrystalStyle.greenGlow : Colors.transparent,
              blurRadius: hasText ? 16 : 0,
              spreadRadius: hasText ? -1 : 0,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Center(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            switchInCurve: Curves.easeOutBack,
            switchOutCurve: Curves.easeIn,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.72, end: 1.0).animate(animation),
                child: child,
              ),
            ),
            child: hasText
                ? const Padding(
                    key: ValueKey('crystal_send_icon'),
                    padding: EdgeInsets.only(left: 2),
                    child: Icon(
                      Icons.send_rounded,
                      color: Colors.white,
                      size: 17,
                    ),
                  )
                : const Icon(
                    Icons.mic_none_rounded,
                    key: ValueKey('crystal_mic_icon'),
                    color: _CrystalStyle.iconIdle,
                    size: 19,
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
      padding: const EdgeInsets.fromLTRB(16, 11, 12, 10),
      child: Row(
        children: [
          Container(
            width: 3,
            height: 32,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(2),
              gradient: const LinearGradient(
                colors: [_CrystalStyle.greenLight, _CrystalStyle.greenDeep],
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
                    color: _CrystalStyle.greenAccent,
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
                    color: _CrystalStyle.textSecondary,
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
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [_CrystalStyle.orbTop, _CrystalStyle.orbBottom],
                ),
                border: Border.all(
                  color: _CrystalStyle.orbBorder,
                  width: 0.8,
                ),
              ),
              child: const Icon(
                Icons.close_rounded,
                color: _CrystalStyle.textSecondary,
                size: 15,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Crystal Fading Hairline Divider ─────────────────────────
class _CrystalHairlineDivider extends StatelessWidget {
  const _CrystalHairlineDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 0.8,
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.transparent,
            _CrystalStyle.orbBorder,
            Colors.transparent,
          ],
        ),
      ),
    );
  }
}

// ── Crystal Emoji & Stickers Panel ──────────────────────────
class _CrystalEmojiPanel extends StatefulWidget {
  final ValueChanged<String> onEmojiSelected;

  const _CrystalEmojiPanel({required this.onEmojiSelected});

  @override
  State<_CrystalEmojiPanel> createState() => _CrystalEmojiPanelState();
}

class _CrystalEmojiPanelState extends State<_CrystalEmojiPanel> {
  int _tabIndex = 0;

  static const List<String> _quickEmojis = [
    '😀', '😂', '😍', '😭', '🤩', '😎', '🥳', '😢',
    '😊', '👍', '👎', '❤️', '🔥', '🎉', '✨', '💯',
    '🤔', '😋', '🙄', '🙏', '🤝', '💪', '👀', '🤫',
    '🥂', '👑', '💎', '🖤', '⚡', '🫶', '👌', '🫡',
  ];

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: _CrystalStyle.blurSigma,
          sigmaY: _CrystalStyle.blurSigma,
        ),
        child: Container(
          height: 246,
          decoration: const BoxDecoration(
            color: _CrystalStyle.panelGlass,
            border: Border(
              top: BorderSide(color: _CrystalStyle.panelBorder, width: 0.9),
            ),
          ),
          child: Column(
            children: [
              // شريط التبديل الكريستالي بين الإيموجي والاستيكرز
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                child: Container(
                  height: 36,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: _CrystalStyle.fieldTopIdle,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: _CrystalStyle.fieldBorderIdle,
                      width: 0.85,
                    ),
                  ),
                  child: Row(
                    children: [
                      _CrystalPanelTab(
                        label: 'إيموجي',
                        selected: _tabIndex == 0,
                        onTap: () => setState(() => _tabIndex = 0),
                      ),
                      _CrystalPanelTab(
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
                              color: _CrystalStyle.textHint,
                              size: 32,
                            ),
                            SizedBox(height: 8),
                            Text(
                              'مكتبة الاستيكرز قادمة قريباً',
                              style: TextStyle(
                                color: _CrystalStyle.textSecondary,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CrystalPanelTab extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _CrystalPanelTab({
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
          duration: const Duration(milliseconds: 190),
          curve: Curves.easeOutCubic,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            gradient: selected
                ? const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [_CrystalStyle.orbTop, _CrystalStyle.orbBottom],
                  )
                : null,
            border: selected
                ? Border.all(color: _CrystalStyle.orbBorder, width: 0.7)
                : null,
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected
                  ? _CrystalStyle.greenAccent
                  : _CrystalStyle.textSecondary,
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
        scale: _pressed ? 0.89 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

/// تنبيه زجاجي راقي للعناصر اللي لسه مش متفعّلة.
void _comingSoon(BuildContext context) {
  HapticFeedback.selectionClick();
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.auto_awesome_rounded,
              color: _CrystalStyle.greenAccent,
              size: 16,
            ),
            SizedBox(width: 8),
            Text(
              'الميزة دي قادمة قريباً',
              style: TextStyle(
                color: _CrystalStyle.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xD9151923),
        behavior: SnackBarBehavior.floating,
        elevation: 10,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(
            color: _CrystalStyle.rimGreenSoft,
            width: 0.9,
          ),
        ),
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 88),
        duration: const Duration(milliseconds: 1400),
      ),
    );
}
