import 'dart:async';

import 'package:flutter/foundation.dart'; // من أجل debugPrint
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:uuid/uuid.dart';
import '../models/models.dart';
import '../screens/chat/models/message_model.dart';

class FirebaseRepo {
  static final _db = FirebaseDatabase.instanceFor(
    app: Firebase.app(),
    // 🛡️ ملاحظة أمنية: يُفضل مستقبلاً وضع هذا الرابط في ملف بيئة (.env)
    databaseURL: 'https://messengerapp-d6e7c-default-rtdb.firebaseio.com',
  );

  static const _uuid = Uuid();

  static const int maxMessageLength = 4000;

  /// آخر كام رسالة بتتحمّل في الشات (من غير pagination لسه).
  static const int messagePageSize = 200;

  static StreamSubscription<DatabaseEvent>? _presenceSub;
  static String? _presenceUid;

  static DatabaseReference get usersRef => _db.ref('users');
  static DatabaseReference get chatsRef => _db.ref('chats');
  static DatabaseReference get messagesRef => _db.ref('messages');
  static DatabaseReference get groupsRef => _db.ref('groups');
  static DatabaseReference get groupMsgsRef => _db.ref('groupMessages');
  static DatabaseReference get channelsRef => _db.ref('channels');
  static DatabaseReference get channelMsgsRef => _db.ref('channelMessages');

  /// reference مباشر لرسالة في شات — الـ messageId هو نفسه الـ key (push key)،
  /// فمفيش حاجة اسمها query بـ orderByChild.
  static DatabaseReference _messageRef(String chatId, String messageId) =>
      messagesRef.child(chatId).child(messageId);

  // ───────────────────────── Users ─────────────────────────

  static Future<void> saveUser(UserModel user) async {
    await usersRef.child(user.uid).set(user.toMap());
  }

  static Future<UserModel?> getUserById(String uid) async {
    final snap = await usersRef.child(uid).get();
    if (!snap.exists) return null;
    return UserModel.fromMap(snap.value as Map);
  }

  static Future<UserModel?> getUserByPhone(String phone) async {
    final snap = await usersRef.orderByChild('phoneNumber').equalTo(phone).get();
    if (!snap.exists) return null;
    final map = snap.value as Map;
    return UserModel.fromMap(map.values.first as Map);
  }

  static Future<UserModel?> getUserByUsername(String username) async {
    final snap = await usersRef.orderByChild('username').equalTo(username).get();
    if (!snap.exists) return null;
    final map = snap.value as Map;
    return UserModel.fromMap(map.values.first as Map);
  }

  static Future<List<UserModel>> getAllUsers({int limit = 100}) async {
    final snap = await usersRef.limitToFirst(limit).get();
    if (!snap.exists) return [];
    final map = snap.value as Map;
    return map.values.map((v) => UserModel.fromMap(v as Map)).toList();
  }

  static Stream<UserModel?> observeUser(String uid) {
    return usersRef.child(uid).onValue.map((event) {
      if (!event.snapshot.exists) return null;
      return UserModel.fromMap(event.snapshot.value as Map);
    });
  }

  /// stream خفيف لحالة الاتصال (isOnline + lastSeen) لمستخدم معين
  static Stream<Map<String, dynamic>> observeUserPresence(String uid) {
    return usersRef.child(uid).onValue.map((event) {
      final value = event.snapshot.value;
      if (value is! Map) return <String, dynamic>{};
      return <String, dynamic>{
        'isOnline': value['isOnline'] == true,
        'lastSeen': value['lastSeen'],
      };
    });
  }

  // ───────────────────────── Presence (Online/Offline) ─────────────────────────

  /// دالة ذكية لإدارة حالة الاتصال تلقائياً باستخدام Realtime Database
  static void manageUserPresence(String uid) {
    if (uid.trim().isEmpty) return;

    // listener واحد بس مهما الدالة اتنادت.
    _presenceSub?.cancel();
    _presenceUid = uid;
    final userRef = usersRef.child(uid);

    _presenceSub = _db.ref('.info/connected').onValue.listen((event) async {
      if (event.snapshot.value != true) return;
      try {
        // الأول نسجل إيه يحصل لو الاتصال وقع، وبعدين نبقى أونلاين.
        await userRef.onDisconnect().update({
          'isOnline': false,
          'lastSeen': ServerValue.timestamp,
        });
        if (_presenceUid != uid) return;
        await userRef.update({
          'isOnline': true,
          'lastSeen': ServerValue.timestamp,
        });
      } catch (e) {
        debugPrint('Error managing presence: $e');
      }
    });
  }

  /// لازم تتنادى عند تسجيل الخروج، وإلا الحساب القديم يفضل يبان أونلاين.
  static Future<void> stopPresence() async {
    final uid = _presenceUid;
    _presenceUid = null;
    await _presenceSub?.cancel();
    _presenceSub = null;
    if (uid == null) return;
    try {
      await usersRef.child(uid).onDisconnect().cancel()
          .timeout(const Duration(seconds: 3));
      await updateUserPresence(uid, false)
          .timeout(const Duration(seconds: 3));
    } catch (e) {
      // أوفلاين: منعطّلش تسجيل الخروج.
      debugPrint('Error stopping presence: $e');
    }
  }

  /// دالة للتحديث اليدوي عند وضع التطبيق في الخلفية
  static Future<void> updateUserPresence(String uid, bool isOnline) async {
    if (uid.trim().isEmpty) return;
    try {
      await usersRef.child(uid).update({
        'isOnline': isOnline,
        'lastSeen': ServerValue.timestamp,
      });
    } catch (e) {
      debugPrint('Error updating presence: $e');
    }
  }

  // ───────────────────────── Chats & UX Features ─────────────────────────

  static String getChatId(String uid1, String uid2) {
    final ids = [uid1, uid2]..sort();
    return '${ids[0]}_${ids[1]}';
  }

  static Future<ChatModel> getOrCreateChat(String myUid, String otherUid) async {
    final chatId = getChatId(myUid, otherUid);
    final snap = await chatsRef.child(chatId).get();
    if (snap.exists) return ChatModel.fromMap(snap.value as Map);

    final chat = ChatModel(chatId: chatId, participants: [myUid, otherUid]);
    await chatsRef.child(chatId).set(chat.toMap());
    return chat;
  }

  static Stream<List<ChatModel>> observeUserChats(String uid) {
    return chatsRef.onValue.map((event) {
      if (!event.snapshot.exists) return [];
      final map = event.snapshot.value as Map;
      final list = map.values
          .map((v) => ChatModel.fromMap(v as Map))
          .where((c) => c.participants.contains(uid))
          .toList();
      list.sort((a, b) => b.lastMessageTime.compareTo(a.lastMessageTime));
      return list;
    });
  }

  // ✅ تم تأمين الدالة ضد أخطاء تحويل الأنواع (Type Casting)
  static Future<void> togglePinChat(String chatId, String myUid) async {
    final chatRef = chatsRef.child(chatId);
    final snap = await chatRef.child('pinnedBy').get();

    List<String> pinnedBy = [];
    if (snap.exists && snap.value is List) {
      pinnedBy = List<String>.from((snap.value as List).map((e) => e.toString()));
    }

    if (pinnedBy.contains(myUid)) {
      pinnedBy.remove(myUid); // Unpin
    } else {
      pinnedBy.add(myUid); // Pin
    }

    await chatRef.update({'pinnedBy': pinnedBy});
  }

  static Future<void> resetUnreadCount(String chatId, String myUid) async {
    await chatsRef.child(chatId).child('unreadCounts').child(myUid).set(0);
  }

  // ───────────────────────── Messages ─────────────────────────

  static Future<void> sendMessage(String chatId, Message message) async {
    if (message.senderId == null || message.senderId!.isEmpty) {
      throw Exception('senderId is required');
    }
    if (message.text.length > maxMessageLength) {
      throw Exception('Message too long');
    }

    final chatSnap = await chatsRef.child(chatId).get();
    if (!chatSnap.exists) throw Exception('Chat not found');

    final chatData = chatSnap.value as Map;
    final participants = List<String>.from(chatData['participants'] ?? []);

    if (!participants.contains(message.senderId)) {
      throw Exception('Unauthorized: sender not in this chat');
    }

    final otherUid = participants.firstWhere((id) => id != message.senderId, orElse: () => '');

    final msgRef = messagesRef.child(chatId).push();
    final data = message.toMap();
    data['messageId'] = msgRef.key ?? _uuid.v4();
    data['timestamp'] = ServerValue.timestamp;
    data['status'] = 'sent';

    String lastMessageText;
    switch (message.type) {
      case MessageType.image:
        lastMessageText = "📸 Photo";
        break;
      case MessageType.voice:
        lastMessageText = "🎤 Voice message";
        break;
      default:
        lastMessageText = message.text.length > 200
            ? message.text.substring(0, 200)
            : message.text;
    }

    // كتابة واحدة atomic: يا كله ينجح يا كله يفشل (مفيش رسايل مكررة).
    await _db.ref().update({
      'messages/$chatId/${data['messageId']}': data,
      'chats/$chatId/lastMessage': lastMessageText,
      'chats/$chatId/lastMessageTime': ServerValue.timestamp,
      'chats/$chatId/lastMessageSenderId': message.senderId,
      if (otherUid.isNotEmpty)
        'chats/$chatId/unreadCounts/$otherUid': ServerValue.increment(1),
    });
  }

  // 🚀 وصول مباشر للرسالة بالـ key (من غير query) — بيقرا senderId بس للتحقق
  static Future<void> deleteMessage(
    String chatId,
    String messageId,
    String myUid,
  ) async {
    if (messageId.trim().isEmpty || myUid.trim().isEmpty) return;

    final ref = _messageRef(chatId, messageId);
    final senderSnap = await ref.child('senderId').get();
    if (!senderSnap.exists) return;

    if (senderSnap.value?.toString() == myUid) {
      await ref.remove();
    }
  }

  // 🚀 وصول مباشر للرسالة بالـ key (من غير query)
  static Future<void> updateMessage(
    String chatId,
    String messageId,
    String newText,
    String myUid,
  ) async {
    if (messageId.trim().isEmpty) return;
    if (newText.trim().isEmpty) return;
    if (newText.length > 4000) throw Exception('Message too long');

    final ref = _messageRef(chatId, messageId);
    final senderSnap = await ref.child('senderId').get();
    if (!senderSnap.exists) return;

    if (senderSnap.value?.toString() == myUid) {
      await ref.update({
        'text': newText.trim(),
        'isEdited': true,
        'editedAt': ServerValue.timestamp,
      });
    }
  }

  // ✅ حل مشكلة تعليق العداد: تصفير العداد قبل أي شرط عودة (return)
  static Future<void> markAsSeen(String chatId, String myUid) async {
    await resetUnreadCount(chatId, myUid);

    final ref = messagesRef.child(chatId);
    final snap = await ref
        .orderByChild('status')
        .equalTo('delivered')
        .get();

    if (!snap.exists) return;

    final map = snap.value as Map;
    final updates = <String, dynamic>{};

    for (var e in map.entries) {
      final msg = e.value as Map;
      if (msg['senderId'] != myUid) {
        updates['${e.key}/status'] = 'seen';
      }
    }

    if (updates.isNotEmpty) {
      await ref.update(updates);
    }
  }

  /// بيعلّم الرسالة delivered (لو لسه sent بس) — وصول مباشر بالـ key.
  /// لو الرسالة اتمسحت قبل كده، مبنعملش node فاضية.
  static Future<void> markAsDelivered(String chatId, String messageId) async {
    if (chatId.trim().isEmpty || messageId.trim().isEmpty) return;

    final ref = _messageRef(chatId, messageId);
    final statusSnap = await ref.child('status').get();
    if (!statusSnap.exists) return;
    if (statusSnap.value?.toString() != 'sent') return; // delivered/seen خلاص

    await ref.update({'status': 'delivered'});
  }

  static Stream<List<Message>> observeMessages(String chatId, String myUid) {
    return messagesRef
        .child(chatId)
        .limitToLast(messagePageSize)
        .onValue
        .map((event) {
      if (!event.snapshot.exists) return [];

      final map = event.snapshot.value as Map;

      return map.entries
          .map((e) => Message.fromMap(e.value as Map, myUid, id: e.key))
          .toList()
        ..sort((a, b) => b.time.compareTo(a.time));
    });
  }

  // ───────────────────────── Reactions ─────────────────────────

  // 🚀 التحقق من الشات ثم وصول مباشر للرسالة بالـ key
  static Future<void> addReaction(
    String chatId,
    String messageId,
    String emoji,
    String uid,
  ) async {
    if (chatId.trim().isEmpty || messageId.trim().isEmpty) return;
    if (uid.trim().isEmpty || emoji.trim().isEmpty) return;

    final chatSnap = await chatsRef.child(chatId).get();
    if (!chatSnap.exists) throw Exception('Chat not found');

    final chatData = chatSnap.value as Map;
    final participants = List<String>.from(chatData['participants'] ?? []);

    if (!participants.contains(uid)) {
      throw Exception('Unauthorized: user not in this chat');
    }

    final msgRef = _messageRef(chatId, messageId);
    final statusSnap = await msgRef.child('status').get();
    if (!statusSnap.exists) throw Exception('Message not found');

    await msgRef.child('reactions').child(uid).set(emoji);
  }

  static Future<void> removeReaction(
    String chatId,
    String messageId,
    String uid,
  ) async {
    if (chatId.trim().isEmpty || messageId.trim().isEmpty || uid.trim().isEmpty) return;

    final msgRef = _messageRef(chatId, messageId);
    final statusSnap = await msgRef.child('status').get();
    if (!statusSnap.exists) return;

    await msgRef.child('reactions').child(uid).remove();
  }

  // ───────────────────────── Groups ─────────────────────────

  static Future<void> sendGroupMessage(
      String groupId, MessageModel message) async {
    if (message.senderId == null || message.senderId!.isEmpty) {
      throw Exception('senderId is required');
    }
    final groupSnap = await groupsRef.child(groupId).get();
    if (!groupSnap.exists) throw Exception('Group not found');

    final groupData = groupSnap.value as Map;
    final members = List<String>.from(groupData['members'] ?? []);

    if (!members.contains(message.senderId)) {
      throw Exception('Unauthorized: user not in this group');
    }

    final msgRef = groupMsgsRef.child(groupId).push();
    final msgWithId = MessageModel(
      messageId: msgRef.key ?? _uuid.v4(),
      senderId: message.senderId,
      senderName: message.senderName,
      text: message.text,
      timestamp: message.timestamp,
    );

    await msgRef.set(msgWithId.toMap());
    await groupsRef.child(groupId).update({
      'lastMessage': message.text.length > 200
          ? message.text.substring(0, 200)
          : message.text,
      'lastMessageTime': ServerValue.timestamp,
    });
  }

  static Stream<List<MessageModel>> observeGroupMessages(String groupId) {
    return groupMsgsRef.child(groupId).onValue.map((event) {
      if (!event.snapshot.exists) return [];
      final map = event.snapshot.value as Map;
      return map.entries
          .map((e) => MessageModel.fromMap(e.key, e.value as Map))
          .toList()
        ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
    });
  }

  static Stream<List<GroupModel>> observeUserGroups(String uid) {
    return groupsRef.onValue.map((event) {
      if (!event.snapshot.exists) return [];
      final map = event.snapshot.value as Map;
      final list = map.values
          .map((v) => GroupModel.fromMap(v as Map))
          .where((g) => g.members.contains(uid))
          .toList();
      list.sort((a, b) => b.lastMessageTime.compareTo(a.lastMessageTime));
      return list;
    });
  }

  static Future<GroupModel> createGroup(GroupModel group) async {
    final ref = groupsRef.push();
    final groupWithId = GroupModel(
      groupId: ref.key ?? _uuid.v4(),
      name: group.name,
      description: group.description,
      adminId: group.adminId,
      members: group.members,
    );
    await ref.set(groupWithId.toMap());
    return groupWithId;
  }

  // ───────────────────────── Channels ─────────────────────────

  static Future<void> sendChannelMessage(
    String channelId,
    MessageModel message,
    String adminId,
  ) async {
    final channel = await channelsRef.child(channelId).get();
    if (!channel.exists) return;

    final channelData = ChannelModel.fromMap(channel.value as Map);
    if (channelData.adminId != adminId) {
      throw Exception('Unauthorized: only admin can send channel messages');
    }

    final msgRef = channelMsgsRef.child(channelId).push();
    final msgWithId = MessageModel(
      messageId: msgRef.key ?? _uuid.v4(),
      senderId: message.senderId,
      senderName: message.senderName,
      text: message.text,
      timestamp: message.timestamp,
    );

    await msgRef.set(msgWithId.toMap());
    await channelsRef.child(channelId).update({
      'lastMessage': message.text.length > 200
          ? message.text.substring(0, 200)
          : message.text,
      'lastMessageTime': ServerValue.timestamp,
    });
  }

  static Stream<List<MessageModel>> observeChannelMessages(String channelId) {
    return channelMsgsRef.child(channelId).onValue.map((event) {
      if (!event.snapshot.exists) return [];
      final map = event.snapshot.value as Map;
      return map.entries
          .map((e) => MessageModel.fromMap(e.key, e.value as Map))
          .toList()
        ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
    });
  }

  static Future<ChannelModel> createChannel(ChannelModel channel) async {
    final ref = channelsRef.push();
    final channelWithId = ChannelModel(
      channelId: ref.key ?? _uuid.v4(),
      name: channel.name,
      description: channel.description,
      adminId: channel.adminId,
      subscribers: channel.subscribers,
    );
    await ref.set(channelWithId.toMap());
    return channelWithId;
  }

  static Stream<List<ChannelModel>> observeUserChannels(String uid) {
    return channelsRef.onValue.map((event) {
      if (!event.snapshot.exists) return [];
      final map = event.snapshot.value as Map;
      final list = map.values
          .map((v) => ChannelModel.fromMap(v as Map))
          .where((c) => c.subscribers.contains(uid) || c.adminId == uid)
          .toList();
      list.sort((a, b) => b.lastMessageTime.compareTo(a.lastMessageTime));
      return list;
    });
  }

  // ───────────────────────── Group Messages (Message model) ─────────────────────────

  /// Stream رسائل الجروب بـ Message model الجديد
  static Stream<List<Message>> observeGroupMessagesNew(
      String groupId, String myUid) {
    return groupMsgsRef.child(groupId).onValue.map((event) {
      if (!event.snapshot.exists) return [];
      final map = event.snapshot.value as Map;
      return map.entries
          .map((e) => Message.fromMap(e.value as Map, myUid, id: e.key))
          .toList()
        ..sort((a, b) => b.time.compareTo(a.time));
    });
  }

  /// إرسال رسالة جروب بـ Message model الجديد
  static Future<void> sendGroupMessageNew(
      String groupId, Message message) async {
    if (message.senderId == null || message.senderId!.isEmpty) {
      throw Exception('senderId is required');
    }

    final groupSnap = await groupsRef.child(groupId).get();
    if (!groupSnap.exists) throw Exception('Group not found');

    final groupData = groupSnap.value as Map;
    final members = List<String>.from(groupData['members'] ?? []);

    if (!members.contains(message.senderId)) {
      throw Exception('Unauthorized: user not in this group');
    }

    final msgRef = groupMsgsRef.child(groupId).push();
    final data = message.toMap();
    data['messageId'] = msgRef.key ?? _uuid.v4();
    data['timestamp'] = ServerValue.timestamp;
    await msgRef.set(data);

    String lastMessageText;
    switch (message.type) {
      case MessageType.image:
        lastMessageText = '📸 Photo';
        break;
      case MessageType.voice:
        lastMessageText = '🎤 Voice message';
        break;
      default:
        lastMessageText = message.text.length > 200
            ? message.text.substring(0, 200)
            : message.text;
    }

    await groupsRef.child(groupId).update({
      'lastMessage': lastMessageText,
      'lastMessageTime': ServerValue.timestamp,
      'lastMessageSenderId': message.senderId ?? '',
    });
  }

  /// حذف رسالة من الجروب (صاحب الرسالة بس)
  static Future<void> deleteGroupMessage(
      String groupId, String messageId, String myUid) async {
    if (messageId.trim().isEmpty || myUid.trim().isEmpty) return;

    final ref = groupMsgsRef.child(groupId).child(messageId);
    final sender = await ref.child('senderId').get();
    if (sender.value != myUid) return;
    await ref.remove();
  }

  /// تعديل رسالة في الجروب (صاحب الرسالة بس)
  static Future<void> updateGroupMessage(
      String groupId, String messageId, String newText, String myUid) async {
    if (messageId.trim().isEmpty || newText.trim().isEmpty) return;
    if (newText.length > maxMessageLength) throw Exception('Message too long');

    final ref = groupMsgsRef.child(groupId).child(messageId);
    final sender = await ref.child('senderId').get();
    if (sender.value != myUid) return;
    await ref.update({
      'text': newText.trim(),
      'isEdited': true,
      'editedAt': ServerValue.timestamp,
    });
  }

  /// reaction على رسالة جروب
  static Future<void> addGroupReaction(
      String groupId, String messageId, String emoji, String uid) async {
    if (groupId.trim().isEmpty || messageId.trim().isEmpty) return;
    if (uid.trim().isEmpty || emoji.trim().isEmpty) return;

    final groupSnap = await groupsRef.child(groupId).get();
    if (!groupSnap.exists) throw Exception('Group not found');

    final groupData = groupSnap.value as Map;
    final members = List<String>.from(groupData['members'] ?? []);
    if (!members.contains(uid)) throw Exception('Unauthorized');

    final ref = groupMsgsRef.child(groupId).child(messageId);
    final sender = await ref.child('senderId').get();
    if (!sender.exists) throw Exception('Message not found');
    await ref.child('reactions').child(uid).set(emoji);
  }

  /// إزالة reaction من رسالة جروب
  static Future<void> removeGroupReaction(
      String groupId, String messageId, String uid) async {
    if (groupId.trim().isEmpty ||
        messageId.trim().isEmpty ||
        uid.trim().isEmpty) {
      return;
    }

    await groupMsgsRef
        .child(groupId)
        .child(messageId)
        .child('reactions')
        .child(uid)
        .remove();
  }
}
