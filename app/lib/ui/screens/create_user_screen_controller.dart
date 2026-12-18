import 'dart:async';

import 'package:app/data/auth_repository.dart';
import 'package:app/data/user_repository.dart';
import 'package:image_picker/image_picker.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../domain/user.dart';
import 'package:firebase_storage/firebase_storage.dart';

part 'create_user_screen_controller.g.dart';

@riverpod
class CreateUserScreenController extends _$CreateUserScreenController {
  @override
  Future<User?> build() {
    final authRepository = ref.read(authRepositoryProvider);
    final userAuth = authRepository.currentUser;

    if (userAuth == null) {
      throw Exception('Usuario no autenticado');
    }

    final repository = ref.read(userRepositoryProvider);
    return repository.fetchUser(userId: userAuth.uid);
  }

  Future<User?> fetchUser() {
    state = const AsyncLoading().copyWithPrevious(state) as AsyncValue<User?>;
    final authRepository = ref.read(authRepositoryProvider);
    final authUser = authRepository.currentUser;
    final repository = ref.read(userRepositoryProvider);
    final user = repository.fetchUser(userId: authUser!.uid);
    return user;
  }

  Future<User?> updateUser(User user) async {
    try {
      state = const AsyncLoading();

      final authRepository = ref.read(authRepositoryProvider);
      final userAuth = authRepository.currentUser;

      if (userAuth == null) {
        state = AsyncError(Exception('Usuario no autenticado'), StackTrace.current);
        return null;
      }

      final repository = ref.read(userRepositoryProvider);
      User? userBefore = await repository.fetchUser(userId: userAuth.uid);

      if (userBefore != null && (userBefore.place != user.place)) {
        await repository.addUserProfileUpdate(
          userId: userAuth.uid,
          field: 'place',
          from: userBefore.place,
          to: user.place,
        );
      }

      if (userBefore != null && (userBefore.birthdate != user.birthdate)) {
        await repository.addUserProfileUpdate(
          userId: userAuth.uid,
          field: 'birthdate',
          from: userBefore.birthdate.toString(),
          to: user.birthdate.toString(),
        );
      }

      await repository.updateUser(user: user);
      final userUpdated = await repository.fetchUser(userId: userAuth.uid);

      if (userUpdated == null) {
        state = AsyncError(Exception('Usuario no encontrado'), StackTrace.current);
        return null;
      }

      state = AsyncData(userUpdated);
      return userUpdated;
    } catch (e, stackTrace) {
      state = AsyncError(e, stackTrace);
      return null;
    }
  }

  Stream<User?> watchUser() {
    final authRepository = ref.read(authRepositoryProvider);
    final repository = ref.read(userRepositoryProvider);
    final userAuth = authRepository.currentUser;
    if (userAuth != null) return repository.watchUser(userId: userAuth.uid);
    // Arranque en frio (PWA instalada / deep link): Firebase rehidrata la
    // sesion de forma asincrona; esperar al primer usuario en vez de lanzar
    // y dejar la pantalla en spinner infinito.
    return authRepository
        .authStateChanges()
        .where((u) => u != null)
        .take(1)
        .asyncExpand((u) => repository.watchUser(userId: u!.uid));
  }

  Future<String?> uploadUserAvatar(XFile file) async {
    try {
      state = const AsyncLoading();

      final authRepository = ref.read(authRepositoryProvider);
      final userAuth = authRepository.currentUser;

      if (userAuth == null) {
        state = AsyncError(Exception('Usuario no autenticado'), StackTrace.current);
        return null;
      }

      final userId = userAuth.uid;
      final storage = FirebaseStorage.instance;
      final storageRef = storage.ref().child('users/$userId');

      final uploadTask = storageRef.putData(
        await file.readAsBytes(),
        SettableMetadata(contentType: file.mimeType ?? 'image/jpeg'),
      );
      final snapshot = await uploadTask;

      final downloadUrl = await snapshot.ref.getDownloadURL();

      // Solo la foto: reescribir el doc entero (User.toMap) pisaría lo demás.
      await ref
          .read(userRepositoryProvider)
          .updateFields(userId: userId, data: {'avatar': downloadUrl});
      state = const AsyncData(null);
      return downloadUrl;
    } catch (e, stackTrace) {
      state = AsyncError(e, stackTrace);
      rethrow;
    }
  }

}