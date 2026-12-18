import 'dart:async';

import 'package:app/data/auth_repository.dart';
import 'package:app/data/user_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../domain/user.dart';

part 'onboarding_screen_controller.g.dart';

@riverpod
class OnboardingScreenController extends _$OnboardingScreenController {
  @override
  FutureOr<void> build() {
    // No se requiere inicialización explícita
  }

  Future<User?> fetchUser() {
    state = const AsyncLoading().copyWithPrevious(state);
    final authRepository = ref.read(authRepositoryProvider);
    final authUser = authRepository.currentUser;
    final repository = ref.read(userRepositoryProvider);
    final user = repository.fetchUser(userId: authUser!.uid);
    return user;
  }

  Stream<User?> watchUser() {
    final authRepository = ref.read(authRepositoryProvider);
    final repository = ref.read(userRepositoryProvider);
    final userAuth = authRepository.currentUser;
    if (userAuth != null) return repository.watchUser(userId: userAuth.uid);
    // Arranque en frio (PWA instalada / deep link): esperar a que Firebase
    // rehidrate la sesion en vez de lanzar (spinner infinito en la UI).
    return authRepository
        .authStateChanges()
        .where((u) => u != null)
        .take(1)
        .asyncExpand((u) => repository.watchUser(userId: u!.uid));
  }

  Future<void> updateWelcomeMessageStatus({
    required String userId,
    required int count,
    required bool dontShowAgain,
  }) async {
    final repository = ref.read(userRepositoryProvider);
    await repository.updateWelcomeMessageStatus(
      userId: userId,
      count: count,
      dontShowAgain: dontShowAgain,
    );
  }
}
