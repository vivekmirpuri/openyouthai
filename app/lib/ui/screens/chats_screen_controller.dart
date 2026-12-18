

import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../data/chat_repository.dart';
import '../../domain/chat.dart';


final chatsScreenControllerProvider =
StreamProvider.autoDispose.family<List<Chat>, String>((ref, userId) {
  final repository = ref.watch(chatRepositoryProvider);
  return repository.watchUserChats(userId: userId);
});


