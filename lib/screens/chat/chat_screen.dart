// ============================================================
// chat_screen.dart — ChatX Main Chat UI
// ============================================================

import 'dart:async';
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';
import 'package:chatx/screens/chat/models/message_model.dart';
import 'package:chatx/screens/chat/widgets/chat_input.dart';
import 'package:chatx/screens/chat/widgets/chat_bubble.dart';
import 'package:chatx/screens/chat/cubit/chat_cubit.dart';
import 'package:chatx/repositories/firebase_repo.dart';

class _HeaderMetrics {
  final double totalHeight;
  final double outerHorizontalPadding;
  final double outerVerticalPadding;
  final double innerHorizontalPadding;
  final double borderRadius;
  final double avatarSize;
  final double avatarInitialFontSize;
  final double onlineDotSize;
  final double nameFontSize;
  final double statusFontSize;
  final double textGap;
  final double avatarTextGap;
  final double actionButtonSize;
  final double actionIconSize;
  final double actionGap;

  const _HeaderMetrics({
    required this.totalHeight,
    required this.outerHorizontalPadding,
    required this.outerVerticalPadding,
    required this.innerHorizontalPadding,
    required this.borderRadius,
    required this.avatarSize,
    required this.avatarInitialFontSize,
    required this.onlineDotSize,
    required this.nameFontSize,
    required this.statusFontSize,
    required this.textGap,
    required this.avatarTextGap,
    required this.actionButtonSize,
    required this.actionIconSize,
    required this.actionGap,
  });

  factory _HeaderMetrics.fromSize(Size size) {
    final double widthScale = size.shortestSide / 390.0;
    final double heightScale = size.height / 640.0;
    final double scale = (widthScale < heightScale ? widthScale : heightScale)
        .clamp(0.85, 1.16)
        .toDouble();

    return _HeaderMetrics(
      totalHeight: _scaled(76.0, scale, 64.0, 88.0),
      outerHorizontalPadding: _scaled(10.0, scale, 8.0, 14.0),
      outerVerticalPadding: _scaled(6.0, scale, 4.0, 8.0),
      innerHorizontalPadding: _scaled(12.0, scale, 10.0, 16.0),
      borderRadius: _scaled(28.0, scale, 22.0, 32.0),
      avatarSize: _scaled(42.0, scale, 36.0, 48.0),
      avatarInitialFontSize: _scaled(16.0, scale, 14.0, 18.0),
      onlineDotSize: _scaled(10.0, scale, 8.5, 12.0),
      nameFontSize: _scaled(15.0, scale, 13.5, 17.0),
      statusFontSize: _scaled(11.0, scale, 10.0, 12.5),
      textGap: _scaled(2.0, scale, 1.5, 3.0),
      avatarTextGap: _scaled(12.0, scale, 9.0, 14.0),
      actionButtonSize: _scaled(38.0, scale, 34.0, 44.0),
      actionIconSize: _scaled(19.0, scale, 17.0, 22.0),
      actionGap: _scaled(8.0, scale, 6.0, 10.0),
    );
  }

  static double _scaled(double base, double factor, double min, double max) =>
      (base * factor).clamp(min, max).toDouble();
}

class ChatScreen extends StatefulWidget {
  final String chatId;
  final String myUid;
  final String myName;
  final String receiverName;
  final String? receiverImage;
  final bool isOnline;
  final VoidCallback? onHeaderTap;

  const ChatScreen({
    super.key,
    required this.chatId,
    required this.myUid,
    required this.myName,
    this.receiverName = 'Unknown',
    this.receiverImage,
    this.isOnline = false,
    this.onHeaderTap,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final ItemScrollController _itemScrollController = ItemScrollController();
  final ItemPositionsListener _itemPositionsListener =
      ItemPositionsListener.create();

  late ChatCubit _cubit;
  late Stream<Map<dynamic, dynamic>?> _presenceStream;
  StreamSubscription<String>? _errorsSub;

  final ValueNotifier<int> _unread = ValueNotifier<int>(0);

  Timer? _highlightTimer;
  String? _highlightedMessageId;
  double _swipeDx = 0;

  void _createCubit() {
    final otherUid = widget.chatId
        .split('_')
        .firstWhere((id) => id != widget.myUid, orElse: () => '');
    _presenceStream = otherUid.isEmpty
        ? Stream<Map<dynamic, dynamic>?>.empty()
        : FirebaseRepo.observeUserPresence(otherUid);
    _errorsSub?.cancel();
    _cubit = ChatCubit(
      chatId: widget.chatId,
      myUid: widget.myUid,
      myName: widget.myName,
    );
    _errorsSub = _cubit.errors.listen((message) {
      if (mounted) _showErrorSnackBar(context, message);
    });
  }

  @override
  void initState() {
    super.initState();
    _createCubit();
    _itemPositionsListener.itemPositions.addListener(_onPositionsChanged);
  }

  @override
  void didUpdateWidget(covariant ChatScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.chatId != widget.chatId || oldWidget.myUid != widget.myUid) {
      final previous = _cubit;
      _unread.value = 0;
      _createCubit();
      // بعد الـ frame: ChatInput القديم لسه هيحفظ مسودته في الـ cubit القديم.
      WidgetsBinding.instance.addPostFrameCallback((_) => previous.close());
    }
  }

  @override
  void dispose() {
    _itemPositionsListener.itemPositions.removeListener(_onPositionsChanged);
    _highlightTimer?.cancel();
    _errorsSub?.cancel();
    _unread.dispose();
    _cubit.close();
    super.dispose();
  }

  void _onPositionsChanged() {
    if (_unread.value != 0 && _isNearBottom()) _unread.value = 0;
  }

  // ── Gestures & Scroll Helpers ─────────────────────────────

  void _onSwipeStart(DragStartDetails details) => _swipeDx = 0;
  void _onSwipeUpdate(DragUpdateDetails details) => _swipeDx += details.delta.dx;
  void _onSwipeCancel() => _swipeDx = 0;

  void _onSwipeEnd(DragEndDetails details) {
    final double width = MediaQuery.sizeOf(context).width;
    final double velocity = details.primaryVelocity ?? 0;
    final bool shouldExit =
        _swipeDx > width * 0.25 || (_swipeDx > 60 && velocity > 700);
    _swipeDx = 0;

    if (shouldExit) {
      FocusManager.instance.primaryFocus?.unfocus();
      // pop مباشرة عشان السحب يخرج حتى لو لوحة الإيموجي مفتوحة.
      final navigator = Navigator.of(context);
      if (navigator.canPop()) navigator.pop();
    }
  }

  bool _isNearBottom() {
    if (!_itemScrollController.isAttached) return true;
    final positions = _itemPositionsListener.itemPositions.value;
    if (positions.isEmpty) return true;
    return positions.any((p) => p.index == 0);
  }

  void _scrollToBottom() {
    if (!mounted || !_itemScrollController.isAttached) return;
    unawaited(
      _itemScrollController.scrollTo(
        index: 0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      ),
    );
  }

  void _scrollToMessage(String id, List<Message> messages) {
    final int index = messages.indexWhere((m) => m.id == id);
    if (index == -1) {
      _showErrorSnackBar(context, 'الرسالة الأصلية محذوفة أو غير متاحة.');
      return;
    }
    if (!_itemScrollController.isAttached) return;

    _setHighlight(id);

    unawaited(
      _itemScrollController.scrollTo(
        index: index,
        alignment: 0.5,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      ),
    );
  }

  void _setHighlight(String id) {
    _highlightTimer?.cancel();
    if (mounted) setState(() => _highlightedMessageId = id);
    _highlightTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _highlightedMessageId = null);
    });
  }

  List<Message> _messagesOf(ChatState s) {
    if (s is ChatLoaded) return s.messages;
    if (s is ChatError) return s.lastKnownMessages ?? const <Message>[];
    return const <Message>[];
  }

  Message? _newestOf(ChatState s) {
    final list = _messagesOf(s);
    return list.isEmpty ? null : list.first;
  }

  bool _hasNewNewest(ChatState prev, ChatState curr) {
    if (curr is! ChatLoaded) return false;
    final Message? c = _newestOf(curr);
    if (c == null) return false;
    final Message? p = _newestOf(prev);
    if (p == null) return true;
    return c.id != p.id && !c.time.isBefore(p.time);
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  String _dateLabel(DateTime d) {
    final now = DateTime.now();
    if (_isSameDay(d, now)) return 'اليوم';
    if (_isSameDay(d, now.subtract(const Duration(days: 1)))) return 'أمس';
    return '${d.day}/${d.month}/${d.year}';
  }

  Widget _withDateHeader(DateTime? date, Widget child) {
    if (date == null) return child;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _DateSeparator(label: _dateLabel(date)),
        child,
      ],
    );
  }

  // ── Dialogs ───────────────────────────────────────────────

  void _showDeleteDialog(BuildContext ctx, String? messageId) {
    if (messageId == null || messageId.isEmpty) {
      _showErrorSnackBar(context, 'الرسالة لسه بتتبعت، حاول بعد لحظة.');
      return;
    }

    showDialog<void>(
      context: ctx,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'حذف الرسالة',
          style: TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: const Text(
          'هل أنت متأكد من رغبتك في حذف هذه الرسالة؟',
          style: TextStyle(color: Colors.white70, fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('إلغاء', style: TextStyle(color: Colors.white54)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(dialogCtx);
              _cubit.deleteMessage(messageId);
            },
            child: const Text(
              'حذف',
              style: TextStyle(
                color: Colors.redAccent,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showEditDialog(Message message) {
    if (!message.isEditable) return;

    showDialog<void>(
      context: context,
      builder: (_) => _EditDialog(
        initialText: message.text,
        onSave: (newText) => _cubit.editMessage(message.id, newText),
      ),
    );
  }

  void _showErrorSnackBar(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message, style: const TextStyle(color: Colors.white)),
          backgroundColor: const Color(0xFF2B2C31),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 90),
          duration: const Duration(seconds: 3),
          action: SnackBarAction(
            label: 'حسناً',
            textColor: const Color(0xFF4186F6),
            onPressed: () {},
          ),
        ),
      );
  }

  // ── Build ─────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final Size screenSize = MediaQuery.sizeOf(context);
    final double topInset = MediaQuery.paddingOf(context).top;
    final _HeaderMetrics headerMetrics = _HeaderMetrics.fromSize(screenSize);
    final double headerTotal = topInset + headerMetrics.totalHeight;

    return BlocProvider.value(
      value: _cubit,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset('assets/images/bg.jpg', fit: BoxFit.cover),
                    const ColoredBox(color: Color(0x4D000000)),
                  ],
                ),
              ),
            ),
            BlocConsumer<ChatCubit, ChatState>(
              listenWhen: (prev, curr) => _hasNewNewest(prev, curr),
              listener: (context, state) {
                if (state is ChatLoaded && state.messages.isNotEmpty) {
                  if (state.messages.first.isMe || _isNearBottom()) {
                    _unread.value = 0;
                    WidgetsBinding.instance
                        .addPostFrameCallback((_) => _scrollToBottom());
                  } else {
                    _unread.value++;
                  }
                }
              },
              builder: (context, state) {
                final List<Message> messages = _messagesOf(state);
                final Message? replyingTo =
                    state is ChatLoaded ? state.replyingTo : null;
                final cubit = context.read<ChatCubit>();
                final bool isLoading =
                    state is ChatLoading || state is ChatInitial;
                final bool isFatalError =
                    state is ChatError && state.isFatal && messages.isEmpty;
                final bool showBanner =
                    state is ChatError && state.isFatal && messages.isNotEmpty;

                final Widget content;
                if (isLoading) {
                  content = Padding(
                    padding: EdgeInsets.only(top: headerTotal),
                    child: const Center(
                      child: CircularProgressIndicator(
                        color: Color(0xFF4186F6),
                        strokeWidth: 2.5,
                      ),
                    ),
                  );
                } else if (isFatalError) {
                  content = _errorState(headerTotal, cubit.retry);
                } else if (messages.isEmpty) {
                  content = _emptyState(headerTotal);
                } else {
                  content = ScrollablePositionedList.builder(
                    itemScrollController: _itemScrollController,
                    itemPositionsListener: _itemPositionsListener,
                    reverse: true,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: messages.length,
                    itemBuilder: (context, index) {
                      final msg = messages[index];
                      final bool isNewest = index == 0;
                      final bool isOldest = index == messages.length - 1;
                      final bool showDate = isOldest ||
                          !_isSameDay(messages[index + 1].time, msg.time);
                      return Padding(
                        padding: EdgeInsets.only(
                          top: isOldest ? headerTotal + 24 : 14,
                          bottom: isNewest ? 20 : 0,
                        ),
                        child: _withDateHeader(
                          showDate ? msg.time : null,
                          ChatBubble(
                            key: ValueKey(
                              msg.id ?? 'tmp_${msg.time.microsecondsSinceEpoch}',
                            ),
                            message: msg,
                            onReply: cubit.setReply,
                            onTapReply: (replyId) =>
                                _scrollToMessage(replyId, messages),
                            isHighlighted:
                                msg.id != null && msg.id == _highlightedMessageId,
                            onEdit: () => _showEditDialog(msg),
                            onDelete: () => _showDeleteDialog(context, msg.id),
                            onReact: (emoji) => cubit.addReaction(msg.id, emoji),
                          ),
                        ),
                      );
                    },
                  );
                }

                return Column(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.translucent,
                        onHorizontalDragStart: _onSwipeStart,
                        onHorizontalDragUpdate: _onSwipeUpdate,
                        onHorizontalDragEnd: _onSwipeEnd,
                        onHorizontalDragCancel: _onSwipeCancel,
                        child: Stack(
                          children: [
                            Positioned.fill(child: content),
                            if (showBanner)
                              Positioned(
                                top: headerTotal + 8,
                                left: 16,
                                right: 16,
                                child: _ConnectionBanner(onRetry: cubit.retry),
                              ),
                            Positioned(
                              right: 16,
                              bottom: 12,
                              child: ValueListenableBuilder<int>(
                                valueListenable: _unread,
                                builder: (_, n, __) => n == 0
                                    ? const SizedBox.shrink()
                                    : FloatingActionButton.small(
                                        onPressed: _scrollToBottom,
                                        backgroundColor: const Color(0xFF4186F6),
                                        foregroundColor: Colors.white,
                                        child: Text('$n'),
                                      ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Container(
                      color: Colors.transparent,
                      child: SafeArea(
                        top: false,
                        child: ChatInput(
                          // مسودة كل شات منفصلة.
                          key: ValueKey('${widget.myUid}_${widget.chatId}'),
                          initialDraft: cubit.draft,
                          onDraftChanged: cubit.saveDraft,
                          replyMessage: replyingTo,
                          onCancelReply: () => cubit.setReply(null),
                          onSend: (text, _) => cubit.sendMessage(text),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                bottom: false,
                child: Builder(
                  builder: (headerContext) {
                    final MediaQueryData mediaQuery =
                        MediaQuery.of(headerContext);
                    return MediaQuery(
                      data: mediaQuery.copyWith(
                        textScaler:
                            mediaQuery.textScaler.clamp(maxScaleFactor: 1.2),
                      ),
                      child: StreamBuilder<Map<dynamic, dynamic>?>(
                        stream: _presenceStream,
                        builder: (context, snap) {
                          final data = snap.data;
                          final online = data != null
                              ? data['isOnline'] == true
                              : widget.isOnline;
                          final rawSeen = data?['lastSeen'];
                          return _Header(
                            metrics: headerMetrics,
                            receiverName: widget.receiverName,
                            receiverImage: widget.receiverImage,
                            isOnline: online,
                            lastSeen: rawSeen is int ? rawSeen : null,
                            onTap: widget.onHeaderTap,
                          );
                        },
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyState(double topPadding) {
    return Padding(
      padding: EdgeInsets.only(top: topPadding),
      child: const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.chat_bubble_outline_rounded, color: Colors.white12, size: 56),
            SizedBox(height: 12),
            Text(
              'ابدأ المحادثة الآن 👋',
              style: TextStyle(color: Colors.white24, fontSize: 15),
            ),
          ],
        ),
      ),
    );
  }

  Widget _errorState(double topPadding, VoidCallback onRetry) {
    return Padding(
      padding: EdgeInsets.only(top: topPadding),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.wifi_off_rounded, color: Colors.white24, size: 56),
            const SizedBox(height: 12),
            const Text(
              'تعذّر تحميل الرسائل',
              style: TextStyle(color: Colors.white54, fontSize: 15),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: onRetry,
              child: const Text(
                'إعادة المحاولة',
                style: TextStyle(
                  color: Color(0xFF4186F6),
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  static final ImageFilter _glassBlurFilter = ImageFilter.blur(
    sigmaX: 30.0,
    sigmaY: 30.0,
  );

  final _HeaderMetrics metrics;
  final String receiverName;
  final String? receiverImage;
  final bool isOnline;
  final int? lastSeen;
  final VoidCallback? onTap;

  const _Header({
    required this.metrics,
    required this.receiverName,
    this.receiverImage,
    this.isOnline = false,
    this.lastSeen,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final String? status = _statusText();
    final BorderRadius radius = BorderRadius.circular(metrics.borderRadius);

    return RepaintBoundary(
      child: SizedBox(
        height: metrics.totalHeight,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: metrics.outerHorizontalPadding,
            vertical: metrics.outerVerticalPadding,
          ),
          child: ClipRRect(
            borderRadius: radius,
            child: BackdropFilter(
              filter: _glassBlurFilter,
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: metrics.innerHorizontalPadding,
                ),
                decoration: BoxDecoration(
                  borderRadius: radius,
                  gradient: const LinearGradient(
                    colors: [
                      Color(0x1AFFFFFF),
                      Color(0x08FFFFFF),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  border: Border.all(
                    color: const Color(0x14FFFFFF),
                    width: 0.5,
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: onTap,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            _buildAvatar(),
                            SizedBox(width: metrics.avatarTextGap),
                            Expanded(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    receiverName,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: metrics.nameFontSize,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 0.2,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  if (status != null) ...[
                                    SizedBox(height: metrics.textGap),
                                    AnimatedSwitcher(
                                      duration: const Duration(milliseconds: 250),
                                      child: Text(
                                        status,
                                        key: ValueKey<String>(status),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: isOnline
                                              ? const Color(0xFF34D399)
                                              : Colors.white54,
                                          fontSize: metrics.statusFontSize,
                                          fontWeight: FontWeight.w400,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(width: metrics.actionGap),
                    _HeaderIcon(
                      icon: Icons.videocam_outlined,
                      size: metrics.actionButtonSize,
                      iconSize: metrics.actionIconSize,
                    ),
                    SizedBox(width: metrics.actionGap),
                    _HeaderIcon(
                      icon: Icons.call_outlined,
                      size: metrics.actionButtonSize,
                      iconSize: metrics.actionIconSize,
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

  String? _statusText() {
    if (isOnline) return 'متصل الآن';
    final ts = lastSeen;
    if (ts == null) return null;

    final seen = DateTime.fromMillisecondsSinceEpoch(ts);
    final now = DateTime.now();

    String two(int n) => n.toString().padLeft(2, '0');
    final h12 = seen.hour % 12 == 0 ? 12 : seen.hour % 12;
    final period = seen.hour >= 12 ? 'م' : 'ص';
    final timeStr = '$h12:${two(seen.minute)} $period';

    if (seen.year == now.year && seen.month == now.month && seen.day == now.day) {
      return 'آخر ظهور اليوم الساعة $timeStr';
    }

    final yesterday = now.subtract(const Duration(days: 1));
    if (seen.year == yesterday.year &&
        seen.month == yesterday.month &&
        seen.day == yesterday.day) {
      return 'آخر ظهور أمس الساعة $timeStr';
    }

    return 'آخر ظهور ${two(seen.day)}/${two(seen.month)}/${seen.year} الساعة $timeStr';
  }

  Widget _initialAvatar() {
    return Container(
      width: metrics.avatarSize,
      height: metrics.avatarSize,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: [Color(0xFF3A3D46), Color(0xFF22242B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Text(
        receiverName.trim().isNotEmpty ? receiverName.trim()[0].toUpperCase() : '?',
        style: TextStyle(
          color: Colors.white,
          fontSize: metrics.avatarInitialFontSize,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildAvatar() {
    final String? image = receiverImage;
    return Stack(
      children: [
        Container(
          width: metrics.avatarSize,
          height: metrics.avatarSize,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: const Color(0x1FFFFFFF),
              width: 0.5,
            ),
          ),
          child: ClipOval(
            child: image != null && image.isNotEmpty
                ? Image.network(
                    image,
                    width: metrics.avatarSize,
                    height: metrics.avatarSize,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => _initialAvatar(),
                  )
                : _initialAvatar(),
          ),
        ),
        if (isOnline)
          Positioned(
            bottom: 0,
            right: 0,
            child: Container(
              width: metrics.onlineDotSize,
              height: metrics.onlineDotSize,
              decoration: BoxDecoration(
                color: const Color(0xFF34D399),
                shape: BoxShape.circle,
                border: Border.all(
                  color: const Color(0xFF141517),
                  width: 0.5,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _HeaderIcon extends StatelessWidget {
  final IconData icon;
  final double size;
  final double iconSize;

  const _HeaderIcon({
    required this.icon,
    required this.size,
    required this.iconSize,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.lightImpact();
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: const Text('قريباً', style: TextStyle(color: Colors.white)),
              backgroundColor: const Color(0xFF1E1F24),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              margin: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              duration: const Duration(seconds: 1),
            ),
          );
      },
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0x14FFFFFF),
          border: Border.all(
            color: const Color(0x1FFFFFFF),
            width: 0.5,
          ),
        ),
        child: Icon(icon, color: Colors.white70, size: iconSize),
      ),
    );
  }
}

class _EditDialog extends StatefulWidget {
  final String initialText;
  final ValueChanged<String> onSave;

  const _EditDialog({
    required this.initialText,
    required this.onSave,
  });

  @override
  State<_EditDialog> createState() => _EditDialogState();
}

class _EditDialogState extends State<_EditDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialText);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final String newText = _controller.text.trim();
    if (newText.isNotEmpty && newText != widget.initialText.trim()) {
      widget.onSave(newText);
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: const Color(0xFF1E1E1E),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text(
        'تعديل الرسالة',
        style: TextStyle(
          color: Colors.white,
          fontSize: 16,
          fontWeight: FontWeight.bold,
        ),
      ),
      content: TextField(
        controller: _controller,
        autofocus: true,
        style: const TextStyle(color: Colors.white),
        maxLines: null,
        textInputAction: TextInputAction.newline,
        decoration: const InputDecoration(
          hintText: 'تعديل النص...',
          hintStyle: TextStyle(color: Colors.white38),
          enabledBorder:
              UnderlineInputBorder(borderSide: BorderSide(color: Colors.white24)),
          focusedBorder: UnderlineInputBorder(
            borderSide: BorderSide(color: Color(0xFF4186F6)),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('إلغاء', style: TextStyle(color: Colors.white54)),
        ),
        TextButton(
          onPressed: _save,
          child: const Text(
            'حفظ',
            style: TextStyle(
              color: Color(0xFF4186F6),
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }
}

class _DateSeparator extends StatelessWidget {
  final String label;
  const _DateSeparator({required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0x33000000),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ),
      ),
    );
  }
}

class _ConnectionBanner extends StatelessWidget {
  final VoidCallback onRetry;
  const _ConnectionBanner({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF3A2A2A),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onRetry,
        borderRadius: BorderRadius.circular(12),
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              Icon(Icons.wifi_off_rounded, color: Colors.white70, size: 18),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'انقطع التحديث التلقائي، اضغط لإعادة المحاولة',
                  style: TextStyle(color: Colors.white, fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
