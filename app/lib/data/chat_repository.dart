import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../domain/chat.dart';

part 'chat_repository.g.dart';


class ChatRepository {
  const ChatRepository(this._firestore);
  final FirebaseFirestore _firestore;

  static String usersPath() => 'users';
  static String chatsPath() => 'chats';
  static String chatPath(String chatId) => 'chats/$chatId';


  Stream<List<Chat>> watchUserChats({required String userId}) {
    // Solo se leen los usuarios cuyo avatar se pinta (el propio y, en los
    // chats de orientador, el alumno). Antes se descargaba la coleccion users
    // ENTERA antes de emitir nada: la home esperaba a bajarse todos los
    // perfiles en cada login, y un solo documento raro tumbaba la lista.
    final avatars = <String, String?>{};
    return _firestore
        .collection(chatsPath())
        .where('userId', isEqualTo: userId)
        .orderBy('lastupdate', descending: true)
        .withConverter<Chat>(
          fromFirestore: (snapshot, _) =>
              Chat.fromMap(snapshot.data()!, snapshot.id),
          toFirestore: (chat, _) => chat.toMap(),
        )
        .snapshots()
        .asyncMap((chatSnapshot) async {
      final chats = chatSnapshot.docs.map((doc) => doc.data()).toList();
      String owner(Chat chat) =>
          chat.studentId.isNotEmpty ? chat.studentId : chat.userId;
      final missing = {for (final chat in chats) owner(chat)}
          .where((id) => !avatars.containsKey(id));
      await Future.wait(missing.map((id) async {
        // Un perfil que las reglas no dejan leer (chats viejos con studentId)
        // se queda sin avatar en vez de tumbar la lista.
        try {
          final doc = await _firestore.doc('${usersPath()}/$id').get();
          avatars[id] = doc.data()?['avatar'] as String?;
        } on FirebaseException {
          avatars[id] = null;
        }
      }));
      return [
        for (final chat in chats) chat.copyWith(avatar: avatars[owner(chat)]),
      ];
    });
  }

  // TODO: Borrar cuando ya tengamos DEV y PRO en AeA
  /*Future<String> sendPromptToOpenAI(String prompt) async {
    // const String apiKey = '<OPENAI_API_KEY>';
    const String apiKey = '<OPENAI_API_KEY>';
    const String apiUrl = 'https://api.openai.com/v1/chat/completions';

    final body = jsonEncode({
      "model": "gpt-4o-mini",
      "messages": [
        {
          "role": "user",
          "content": prompt,
        }
      ],
      "max_tokens": 100,
    });
    print("DEBUG: Using API key (last 3 digits, trial with clean flutter build): ${apiKey.substring(apiKey.length - 3)}");

    try {
      final response = await http.post(
        Uri.parse(apiUrl),
        headers: {
          "Authorization": "Bearer $apiKey",
          "Content-Type": "application/json",
        },
        body: body,
      );

      if (response.statusCode == 200) {
        final decodedResponse = utf8.decode(response.bodyBytes);
        final data = jsonDecode(decodedResponse);
        final String reply = data['choices'][0]['message']['content'];
        return reply;
      } else {
        throw Exception('Error al llamar a la API: ${response.body}');
      }
    } catch (e) {
      return 'Error: $e';
    }
  }*/

  Future<String> sendPromptToOpenAI(String prompt) async {
    try {
      final result = await FirebaseFunctions.instanceFor(region: 'us-central1')
          .httpsCallable('generateChatTitle')
          .call<Map<Object?, Object?>>({'prompt': prompt});
      return (result.data['reply'] as String?) ?? '';
    } catch (_) {
      return ''; // the caller falls back to the first words of the message
    }
  }

  Future<String> addChat({required String title,
    required String userId, required String studentId,
  required String studentName, required String studentSurnames}) async {
    DocumentReference docRef = await _firestore.collection(chatsPath()).add({
      'title': title,
      'userId': userId,
      'studentId': studentId,
      'studentName': studentName,
      'studentSurnames': studentSurnames,
    });
    return docRef.id;
  }

  Future<void> updateChat({required Chat chat}) =>
      _firestore.doc(chatPath(chat.id)).update(chat.toMap());

  Future<void> addMessage({
    required String chatId,
    required String role,
    required String content,
    required bool customMode,
  }) async {
    try {
      final documentReference = _firestore.collection(chatsPath()).doc(chatId);
      final documentSnapshot = await documentReference.get();

      if (documentSnapshot.exists) {
        final newMessage = {
          'role': role,
          'content': content,
          'date': DateTime.now(),
          if (customMode)
            'customMode': customMode,
        };
        await documentReference.update({
          'messages': FieldValue.arrayUnion([
            newMessage
          ]),
        });
      } else {
        print('Chat document with chatId: $chatId does not exist.');
      }
    } catch (e) {
      print('Failed to add message: $e');
    }
  }

  Future<void> updateMessageQuality({
    required String chatId,
    required int messageIndex,
    required String quality, // 'like' o 'dislike'
  }) async {
    final docRef = _firestore.collection('chats').doc(chatId);
    final docSnap = await docRef.get();
    if (docSnap.exists) {
      final data = docSnap.data()!;
      final messages = List<Map<String, dynamic>>.from(data['messages']);
      if (messageIndex < messages.length) {
        messages[messageIndex]['quality'] = quality;
        await docRef.update({'messages': messages});
      }
    }
  }

  Future<void> deleteChat({required String chatId}) async {
    try {
      await _firestore.collection(chatsPath()).doc(chatId).delete();
      print("🗑️ Chat $chatId eliminado correctamente.");
    } catch (e) {
      print("❌ Error al eliminar el chat $chatId: $e");
      throw Exception("No se pudo eliminar el chat");
    }
  }

  Future<Chat?> queryChatByStudentId(
      {required String userId, required String studentId}) async {
    // Las reglas solo dejan consultar chats propios (userId).
    final querySnapshot = await _firestore
        .collection(chatsPath())
        .where('userId', isEqualTo: userId)
        .where('studentId', isEqualTo: studentId)
        .limit(1)
        .get();

    if (querySnapshot.docs.isNotEmpty) {
      final data = querySnapshot.docs[0].data();
      return Chat.fromMap(data, querySnapshot.docs[0].id);
    }
    return null;
  }


  Stream<Chat> watchChat({required ChatID chatId}) =>
      _firestore
          .doc(chatPath(chatId))
          .withConverter<Chat>(
        fromFirestore: (snapshot, _) =>
            Chat.fromMap(snapshot.data()!, snapshot.id),
        toFirestore: (chat, _) => chat.toMap(),
      )
          .snapshots()
          .map((snapshot) => snapshot.data()!);

}


@Riverpod(keepAlive: true)
ChatRepository chatRepository(ChatRepositoryRef ref) {
  return ChatRepository(FirebaseFirestore.instance);
}


@riverpod
Stream<Chat> chatStream(ChatStreamRef ref, ChatID chatId) {
  final repository = ref.watch(chatRepositoryProvider);
  return repository.watchChat(chatId: chatId);
}


