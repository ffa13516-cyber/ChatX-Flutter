// ============================================================
// chat_input.dart — ChatX Premium Message Input Bar
// ============================================================

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:chatx/screens/chat/models/message_model.dart';

// --- Constants & Styles ---
class _Style {
  // Monolith: أسود فحمي + عاجي، من غير إزاز ولا إضاءة.
  static const Color accentColor = Color(0xFFEDE8DF);
  static const Color onAccentColor = Color(0xFF111112);
  static const Color textColor = accentColor;
  static const Color hintTextColor = Color(0xFF9A968F);
  static const Color iconColor = Color(0xFF9A968F);
  static const Color controlIconColor = Color(0xFFB4B0A8);
  static const Color mutedTextColor = Color(0xFFA8A49D);
  static const Color pieceColor = Color(0xFF222222);
  static const Color panelColor = Color(0xFF222222);
  static const Color controlColor = Color(0xFF2E2E2E);
  static const Color raisedColor = Color(0xFF3A3A3A);

  static const double borderRadius = 36.0;

  /// أقصى عرض على التابلت والوضع الأفقي.
  static const double maxWidth = 560.0;

  /// حجم الدواير حسب عرض الشاشة (40 → 48).
  static double controlSize(BuildContext context) =>
      (MediaQuery.sizeOf(context).shortestSide * 0.112)
          .clamp(40.0, 48.0)
          .toDouble();

  /// الحد بوحدات UTF-16. لازم نفس الرقم يتفرض في database rules.
  static const int maxMessageLength = 4000;
  static const Duration draftDebounce = Duration(milliseconds: 500);

  static const double horizontalOuterPadding = 10.0;
  static const double piecePadding = 8.0;
  static const double thinBorderWidth = 0.5;


  static const double emojiButtonSize = 36.0;
  static const double emojiTouchWidth = 44.0;
  static const double emojiIconSize = 19.0;
  static const double micIconSize = 20.0;
  static const double sendIconSize = 20.0;
  static const double attachIconSize = 20.0;

  static const double inputFontSize = 15.0;
  static const double hintFontSize = 15.0;
  static const double inputLineHeight = 1.35;


  // Optional custom emoji font hook (set family name from pubspec.yaml)
  static const String? emojiFontFamily = null;

  // Emoji panel metrics & styling
  static const double emojiPanelRadius = borderRadius;
  static const double emojiPanelDefaultHeight = 270.0;
  static const double emojiPanelMinHeight = 240.0;
  static const double emojiPanelMaxHeight = 420.0;
  static const double emojiPanelMaxScreenFraction = 0.45;
  static const double keyboardCaptureMinInset = 120.0;
  static const double emojiPanelBottomSpacing = 10.0;
  static const double emojiPanelInnerPadding = 10.0;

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
  static const double emojiDockHeight = 48.0;
  static const double emojiDockHorizontalPadding = 8.0;
  static const double emojiDockIconSize = 18.5;
  static const double emojiDockIndicatorWidth = 36.0;
  static const double emojiDockIndicatorHeight = 36.0;
  static const double emojiDockIndicatorRadius = 14.0;
  static const double emojiBackspaceButtonWidth = 42.0;
  static const double emojiBackspaceIconSize = 19.0;

  static const Duration switchDuration = Duration(milliseconds: 200);
  static const Duration emojiPanelOpenDuration = Duration(milliseconds: 220);
  static const Duration emojiPanelCloseDuration = Duration(milliseconds: 180);
  static const Duration emojiPressDuration = Duration(milliseconds: 85);
  static const Duration emojiCategoryScrollDuration = Duration(milliseconds: 260);
  static const Duration emojiBackspaceRepeatInterval = Duration(milliseconds: 90);
}

/// في الذاكرة بس، وبتتمسح عند تسجيل الخروج.
final List<String> _sessionRecentEmojis = <String>[];

/// بيقص النص على حدود الـ graphemes عشان مفيش إيموجي يتقطع نصين.
String _clip(String text) {
  if (text.length <= _Style.maxMessageLength) return text;
  final buffer = StringBuffer();
  for (final g in text.characters) {
    if (buffer.length + g.length > _Style.maxMessageLength) break;
    buffer.write(g);
  }
  return buffer.toString();
}

/// حروف Bidi override/embedding اللي ممكن تزوّر شكل النص.
final RegExp _bidiOverrides = RegExp(r'[\u202A-\u202E]');

/// حروف مش مرئية: رسالة مكونة منها بس تعتبر فاضية.
final RegExp _invisible =
    RegExp(r'[\u200B-\u200F\u202A-\u202E\u2060-\u2069\uFEFF]');

bool _isBlank(String text) => text.replaceAll(_invisible, '').trim().isEmpty;

final RegExp _firstStrong = RegExp(
    r'[A-Za-z\u00C0-\u024F\u0590-\u08FF\uFB1D-\uFDFF\uFE70-\uFEFC]');
final RegExp _rtlChar =
    RegExp(r'[\u0590-\u08FF\uFB1D-\uFDFF\uFE70-\uFEFC]');

/// اتجاه النص حسب أول حرف لغوي (عشان العربي يتكتب صح).
TextDirection? _directionOf(String text) {
  final m = _firstStrong.firstMatch(text);
  if (m == null) return null;
  return _rtlChar.hasMatch(m[0]!) ? TextDirection.rtl : TextDirection.ltr;
}

class _MessageLimitFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    if (newValue.text.length <= _Style.maxMessageLength) return newValue;
    // الحقل مليان: ارفض الإضافة بدل ما نقص آخر الرسالة.
    if (oldValue.text.length >= _Style.maxMessageLength) return oldValue;
    final clipped = _clip(newValue.text);
    return TextEditingValue(
      text: clipped,
      selection: TextSelection.collapsed(offset: clipped.length),
    );
  }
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

  /// مهم: ابعت key: ValueKey(chatId) عشان مسودة شات متتنقلش لشات تاني.
  const ChatInput({
    super.key,
    required this.onSend,
    this.replyMessage,
    this.onCancelReply,
    this.initialDraft = '',
    this.onDraftChanged,
  });

  /// ناديها عند تسجيل الخروج أو تبديل الحساب.
  static void clearSessionData() => _sessionRecentEmojis.clear();

  @override
  State<ChatInput> createState() => _ChatInputState();
}

class _ChatInputState extends State<ChatInput> with WidgetsBindingObserver {
  static double _sessionKeyboardHeight = _Style.emojiPanelDefaultHeight;

  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  Timer? _draftTimer;
  String _lastText = '';
  bool _hasText = false;
  bool _showEmoji = false;
  TextDirection? _direction;
  double _lastViewInset = 0.0;
  ui.FlutterView? _view;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final draft = _clip(widget.initialDraft);
    _controller.value = TextEditingValue(
      text: draft,
      selection: TextSelection.collapsed(offset: draft.length),
    );
    _lastText = draft;
    _hasText = !_isBlank(draft);
    _direction = _directionOf(draft);

    _controller.addListener(_onTextChanged);
    _focusNode.addListener(_onFocusChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _view = View.of(context);
  }

  @override
  void didUpdateWidget(covariant ChatInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    // اختيار رسالة للرد يفتح الكيبورد على طول.
    final id = widget.replyMessage?.id;
    if (id != null && id != oldWidget.replyMessage?.id) {
      _focusNode.requestFocus();
    }
  }

  /// بنقرا الـ inset من الـ View نفسه: الـ Scaffold بيصفّره في MediaQuery،
  /// وكده كمان مش بنعمل rebuild مع كل frame في حركة الكيبورد.
  @override
  void didChangeMetrics() {
    final view = _view;
    if (view == null) return;
    final ratio = view.devicePixelRatio;
    final inset = view.viewInsets.bottom / ratio;
    if (!_showEmoji &&
        inset >= _lastViewInset &&
        inset >= _Style.keyboardCaptureMinInset) {
      final safeBottom = math.max(
        view.viewPadding.bottom / ratio,
        _Style.emojiPanelBottomSpacing,
      );
      _sessionKeyboardHeight = (inset - safeBottom)
          .clamp(_Style.emojiPanelMinHeight, _Style.emojiPanelMaxHeight)
          .toDouble();
    }
    _lastViewInset = inset;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _flushDraft();
  }

  void _onFocusChanged() {
    if (_focusNode.hasFocus && _showEmoji) {
      setState(() => _showEmoji = false);
    }
  }

  void _onTextChanged() {
    final text = _controller.text;
    // الـ listener بيتنادى كمان مع حركة المؤشر، فنتجاهلها.
    if (text == _lastText) return;
    _lastText = text;

    _draftTimer?.cancel();
    if (text.isEmpty) {
      _draftTimer = null;
      widget.onDraftChanged?.call('');
    } else {
      _draftTimer = Timer(_Style.draftDebounce, _flushDraft);
    }

    final hasText = !_isBlank(text);
    final direction = _directionOf(text);
    if (hasText != _hasText || direction != _direction) {
      setState(() {
        _hasText = hasText;
        _direction = direction;
      });
    }
  }

  void _flushDraft() {
    if (_draftTimer == null) return;
    _draftTimer!.cancel();
    _draftTimer = null;
    widget.onDraftChanged?.call(_lastText);
  }

  @override
  void dispose() {
    _flushDraft();
    WidgetsBinding.instance.removeObserver(this);
    _controller.removeListener(_onTextChanged);
    _focusNode.removeListener(_onFocusChanged);
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _setText(String text) {
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  Future<void> _send() async {
    final text = _controller.text.replaceAll(_bidiOverrides, '').trim();
    if (_isBlank(text)) return;

    final replyId = widget.replyMessage?.id;
    final saveDraft = widget.onDraftChanged;
    // Future.sync بيمسك الـ exception حتى لو اترمى قبل أول await.
    final pending = Future<bool>.sync(() => widget.onSend(text, replyId));

    _controller.clear();
    if (!_showEmoji) _focusNode.requestFocus();

    var ok = false;
    try {
      ok = await pending;
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack),
      );
    }
    if (ok) return;

    if (!mounted) {
      // المستخدم خرج من الشات: احفظ النص الفاشل في المسودة.
      saveDraft?.call(
        _clip(_lastText.isEmpty ? text : '$text\n$_lastText'),
      );
      return;
    }
    if (_controller.text.isEmpty) {
      _setText(text);
      return;
    }
    // المستخدم بيكتب حاجة تانية: منضيعش الرسالة الفاشلة.
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('الرسالة متبعتتش'),
        duration: const Duration(seconds: 8),
        action: SnackBarAction(
          label: 'استرجاع',
          onPressed: () {
            if (!mounted) return;
            _setText(_clip('$text\n${_controller.text}'));
          },
        ),
      ),
    );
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
    final start = selection.isValid ? selection.start : text.length;
    final end = selection.isValid ? selection.end : text.length;

    final newText = text.replaceRange(start, end, emoji);
    if (newText.length > _Style.maxMessageLength) return;

    _controller.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: start + emoji.length),
    );

    // من غير setState: لوحة الإيموجي بتعرض نسخة ثابتة لحد ما تتقفل.
    _sessionRecentEmojis
      ..remove(emoji)
      ..insert(0, emoji);
    if (_sessionRecentEmojis.length > _Style.emojiRecentCap) {
      _sessionRecentEmojis.removeLast();
    }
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
    final panelHeight = math.min(
      _sessionKeyboardHeight,
      MediaQuery.sizeOf(context).height * _Style.emojiPanelMaxScreenFraction,
    );

    // زرار الرجوع يقفل لوحة الإيموجي الأول.
    return PopScope(
      canPop: !_showEmoji,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _showEmoji) setState(() => _showEmoji = false);
      },
      child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // قطعة الكتابة: الرد جزء منها مش كارت منفصل.
        Container(
          constraints: const BoxConstraints(maxWidth: _Style.maxWidth),
          padding: const EdgeInsets.fromLTRB(
            _Style.horizontalOuterPadding,
            8,
            _Style.horizontalOuterPadding,
            8,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: _Style.pieceColor,
              borderRadius: BorderRadius.circular(
                _Style.controlSize(context) / 2 + _Style.piecePadding,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(_Style.piecePadding),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.replyMessage != null)
                    _ReplyPreviewWidget(
                      message: widget.replyMessage!,
                      onCancel: widget.onCancelReply,
                    ),
                  Row(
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
                          textDirection: _direction,
                        ),
                      ),
                      const SizedBox(width: 8),
                      _SendOrMicButtonWidget(hasText: _hasText, onSend: _send),
                    ],
                  ),
                ],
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
                  height: panelHeight,
                  recentEmojis: List<String>.unmodifiable(_sessionRecentEmojis),
                  onEmojiSelected: _onEmojiSelected,
                  onBackspace: _onBackspace,
                )
              : const SizedBox.shrink(key: ValueKey('emoji_panel_closed')),
        ),
      ],
      ),
    );
  }
}

// --- TextField ---
class _TextFieldWidget extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onEmojiToggle;
  final bool showEmoji;
  final TextDirection? textDirection;

  const _TextFieldWidget({
    required this.controller,
    required this.focusNode,
    required this.onEmojiToggle,
    required this.showEmoji,
    required this.textDirection,
  });

  @override
  Widget build(BuildContext context) {
    final size = _Style.controlSize(context);
    final line = MediaQuery.textScalerOf(context).scale(_Style.inputFontSize) *
        _Style.inputLineHeight;
    final verticalPadding = math.max(8.0, (size - line) / 2);
    final landscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;

    return Container(
      constraints: BoxConstraints(minHeight: size),
      decoration: BoxDecoration(
        color: _Style.controlColor,
        borderRadius: BorderRadius.circular(size / 2),
      ),
      padding: const EdgeInsetsDirectional.only(start: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: size),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextField(
                  controller: controller,
                  focusNode: focusNode,
                  maxLines: landscape ? 3 : 6,
                  minLines: 1,
                  inputFormatters: [_MessageLimitFormatter()],
                  textDirection: textDirection,
                  textAlignVertical: TextAlignVertical.center,
                  style: const TextStyle(
                    color: _Style.textColor,
                    fontSize: _Style.inputFontSize,
                    height: _Style.inputLineHeight,
                  ),
                  cursorColor: _Style.accentColor,
                  keyboardType: TextInputType.multiline,
                  textInputAction: TextInputAction.newline,
                  decoration: InputDecoration(
                    hintText: 'Message...',
                    hintStyle: const TextStyle(
                      color: _Style.hintTextColor,
                      fontSize: _Style.hintFontSize,
                      height: _Style.inputLineHeight,
                    ),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: verticalPadding,
                    ),
                  ),
                ),
              ),
            ),
          ),

          Semantics(
            button: true,
            label: showEmoji ? 'إظهار الكيبورد' : 'إيموجي',
            child: GestureDetector(
            onTap: onEmojiToggle,
            behavior: HitTestBehavior.opaque,
            child: SizedBox(
              width: _Style.emojiTouchWidth,
              height: size,
              child: Center(
                child: AnimatedContainer(
                  duration: _Style.switchDuration,
                  curve: Curves.easeOutCubic,
                  width: _Style.emojiButtonSize,
                  height: _Style.emojiButtonSize,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: showEmoji ? _Style.accentColor : _Style.raisedColor,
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
                      color: showEmoji
                          ? _Style.onAccentColor
                          : _Style.controlIconColor,
                      size: _Style.emojiIconSize,
                    ),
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
  final VoidCallback onSend;

  const _SendOrMicButtonWidget({
    required this.hasText,
    required this.onSend,
  });

  @override
  Widget build(BuildContext context) {
    final size = _Style.controlSize(context);

    return SizedBox(
      width: size,
      height: size,
      child: AnimatedSwitcher(
        duration: _Style.switchDuration,
        transitionBuilder: (child, anim) => FadeTransition(
          opacity: anim,
          child: ScaleTransition(
            scale: anim.drive(CurveTween(curve: Curves.easeOutBack)),
            child: child,
          ),
        ),
        child: hasText
            ? Semantics(
                key: const ValueKey('send_active'),
                button: true,
                label: 'إرسال',
                child: GestureDetector(
                  onTap: onSend,
                  child: Container(
                    width: size,
                    height: size,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: _Style.accentColor,
                    ),
                    child: const Icon(
                      Icons.arrow_upward_rounded,
                      color: _Style.onAccentColor,
                      size: _Style.sendIconSize,
                    ),
                  ),
                ),
              )
            : GestureDetector(
                key: const ValueKey('mic_inactive'),
                behavior: HitTestBehavior.opaque,
                onTap: () => _comingSoon(context),
                child: Container(
                  width: size,
                  height: size,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: _Style.controlColor,
                  ),
                  child: const Icon(
                    CupertinoIcons.mic,
                    color: _Style.controlIconColor,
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
      padding: const EdgeInsetsDirectional.only(start: 10, bottom: 8),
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
                        (message.senderName ?? 'Unknown')
                            .replaceAll(_bidiOverrides, ''),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: _Style.accentColor,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        previewText.replaceAll(_bidiOverrides, ''),
                        textDirection: _directionOf(previewText),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: _Style.mutedTextColor, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: onCancel,
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    child: const Icon(Icons.close_rounded, color: _Style.controlIconColor, size: 18),
                  ),
                ),
              ],
            ),
    );
  }
}

// --- Attach Button "New" ---
class _AttachButtonWidget extends StatelessWidget {
  const _AttachButtonWidget();

  @override
  Widget build(BuildContext context) {
    final size = _Style.controlSize(context);

    return Semantics(
      button: true,
      label: 'إرفاق',
      child: GestureDetector(
        onTap: () => _comingSoon(context),
        behavior: HitTestBehavior.opaque,
        child: Container(
          width: size,
          height: size,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: _Style.controlColor,
          ),
          child: const Icon(
            Icons.add_rounded,
            color: _Style.controlIconColor,
            size: _Style.attachIconSize,
          ),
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
  /// عدد الأعمدة حسب العرض.
  int _columns = 7;

  int _columnsForWidth(double width) => (width / 50).floor().clamp(6, 11).toInt();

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
    // نسخة ثابتة: الإيموجي مبتتحركش تحت صباعك وإنت بتدوس.
    _categories = _buildCategories(widget.recentEmojis);
    _scrollController.addListener(_onScroll);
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
    final totalSpacing = _Style.emojiGridSpacing * (_columns - 1);
    return (gridWidth - totalSpacing) / _columns;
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
      final rows = (categories[i].emojis.length / _columns).ceil();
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
    final hasRecent = _categories.first.id == 'recent';

    return SafeArea(
      top: false,
      left: false,
      right: false,
      minimum: const EdgeInsets.only(bottom: _Style.emojiPanelBottomSpacing),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: _Style.horizontalOuterPadding,
        ),
        child: Container(
          constraints: const BoxConstraints(maxWidth: _Style.maxWidth),
          height: widget.height,
          child: Material(
            color: _Style.panelColor,
            borderRadius: BorderRadius.circular(_Style.emojiPanelRadius),
            clipBehavior: Clip.antiAlias,
            child: Column(
                  children: [
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          if (_lastViewportWidth != constraints.maxWidth ||
                              _sectionOffsets.length != _categories.length) {
                            _lastViewportWidth = constraints.maxWidth;
                            _columns = _columnsForWidth(constraints.maxWidth);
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
                                        gridDelegate:
                                            SliverGridDelegateWithFixedCrossAxisCount(
                                          crossAxisCount: _columns,
                                          mainAxisSpacing: _Style.emojiGridSpacing,
                                          crossAxisSpacing: _Style.emojiGridSpacing,
                                        ),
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
                                  shape: BoxShape.circle,
                                  color: activeIndex == i
                                      ? _Style.controlColor
                                      : Colors.transparent,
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
