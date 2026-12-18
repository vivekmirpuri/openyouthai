import 'dart:async';

import 'package:app/data/auth_repository.dart';
import 'package:app/data/user_repository.dart';

import 'package:app/util/encryption.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../data/chat_repository.dart';
import '../../domain/chat.dart';
import '../../domain/message.dart';
import '../../domain/user.dart';

part 'chat_screen_controller.g.dart';

@riverpod
class ChatScreenController extends _$ChatScreenController {
  @override
  FutureOr<void> build() {
    //
  }

  Future<User?> fetchUser() {
    state = const AsyncLoading().copyWithPrevious(state);
    final authRepository = ref.read(authRepositoryProvider);
    final authUser = authRepository.currentUser;
    final repository = ref.read(userRepositoryProvider);
    final user = repository.fetchUser(userId: authUser!.uid);
    return user;
  }

  Future<User?> fetchStudent({required String studentId}) {
    state = const AsyncLoading().copyWithPrevious(state);
    final repository = ref.read(userRepositoryProvider);
    final user = repository.fetchUser(userId: studentId);
    return user;
  }

  Future<User?> fetchStudentByHash({required String hash}) {
    state = const AsyncLoading().copyWithPrevious(state);
    final repository = ref.read(userRepositoryProvider);
    final user = repository.fetchUserByHash(hash: hash);
    return user;
  }

  Future<String> submitChat(
      {ChatID? chatId, Chat? oldChat, required String title,
        required String userId, required String studentId, required String studentName,
        required String studentSurnames}) async {
    state = const AsyncLoading().copyWithPrevious(state);
    final repository = ref.read(chatRepositoryProvider);
    final result = await AsyncValue.guard(() => repository.addChat(title: title,
        userId: userId, studentId: studentId, studentName: studentName, studentSurnames: studentSurnames));
    state = result;
    state.hasError == false;
    if (result.hasError) {
      return "";
    } else {
      final newChatId = result.value as String;
      return newChatId;
    }
  }

  Future<Chat?> fetchChatByStudent({required String studentId}) {
    state = const AsyncLoading().copyWithPrevious(state);
    final repository = ref.read(chatRepositoryProvider);
    return repository.queryChatByStudentId(
        userId: ref.read(authRepositoryProvider).currentUser!.uid,
        studentId: studentId);
  }

  Future<void> updateLastUpdate({required Chat chat}) async {
    state = const AsyncLoading().copyWithPrevious(state);
    final repositoryPrompt = ref.read(chatRepositoryProvider);
    try {
      final Chat chatToUpdate = chat.copyWith(lastupdate: DateTime.now());
      await repositoryPrompt.updateChat(chat: chatToUpdate);
      state = AsyncValue.data(chatToUpdate);
    } catch (e, stackTrace) {
      state = AsyncValue.error(e, stackTrace);
    }
  }

  Future<void> updateStudentId({required Chat chat,
    required String studentId,
    required String studentName,
    required String studentSurnames}) async {
    state = const AsyncLoading().copyWithPrevious(state);
    final repositoryPrompt = ref.read(chatRepositoryProvider);
    try {
      final Chat chatToUpdate = chat.copyWith(studentId: studentId, studentName: studentName, studentSurnames: studentSurnames);
      await repositoryPrompt.updateChat(chat: chatToUpdate);
      state = AsyncValue.data(chatToUpdate);
    } catch (e, stackTrace) {
      state = AsyncValue.error(e, stackTrace);
    }
  }

  Future<void> addChatTitle({required Chat chat, required String firstMessage}) async {
    state = const AsyncLoading().copyWithPrevious(state);
    final repositoryPrompt = ref.read(chatRepositoryProvider);
    final seed = ref.watch(encryptionSeedProvider);
    // Deobfuscate the message so OpenAI can read it
    try {
      final String plainMessage = deobfuscate(seed, firstMessage);
      final String prompt = 'A partir del mensaje: $plainMessage, crea un título resumen de ese mensaje de no más de 5 palabras';
      
      final String rawTitle = await repositoryPrompt.sendPromptToOpenAI(prompt);
      final String generado = rawTitle.replaceAll('"', '').trim();
      // Sin título del modelo (fallo o sin clave): las primeras palabras.
      final String title = generado.isNotEmpty
          ? generado
          : plainMessage.trim().split(RegExp(r'\s+')).take(5).join(' ');
      
      // Obfuscate the title before saving it to Firestore
      final String obfTitle = obfuscate(seed, title);
      
      final Chat chatToUpdate = chat.copyWith(title: obfTitle);
      await repositoryPrompt.updateChat(chat: chatToUpdate);
      
      state = AsyncValue.data(chatToUpdate);
    } catch (e, stackTrace) {
      state = AsyncValue.error(e, stackTrace);
    }
  }

  Future<bool> submitMessage(
      {MessageID? messageId,
      Message? oldMessage,
      required String chatId,
      required String role,
      required String content,
      required bool customMode}) async {
    state = const AsyncLoading().copyWithPrevious(state);
    final repository = ref.read(chatRepositoryProvider);
    state = await AsyncValue.guard(() =>
        repository.addMessage(chatId: chatId, role: role, content: content, customMode: customMode));
    return state.hasError == false;
  }

  Stream<Chat?> watchChat({required ChatID chatId})  {
    state = const AsyncLoading().copyWithPrevious(state);
    final repository = ref.read(chatRepositoryProvider);
    final chat = repository.watchChat(chatId: chatId);
    return chat;
  }


}
