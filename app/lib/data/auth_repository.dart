import 'dart:async';

import 'package:app/data/ventana_emergente.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:universal_html/html.dart' as html;

part 'auth_repository.g.dart';

class AuthRepository {
  AuthRepository(this._auth);
  final FirebaseAuth _auth;

  Stream<User?> authStateChanges() => _auth.authStateChanges();
  User? get currentUser => _auth.currentUser;

  Future<void> signInAnonymously() {
    return _auth.signInAnonymously();
  }

  Future<UserCredential> signInWithEmailAndPassword(String email, String password) async {
    try {
      return await _auth.signInWithEmailAndPassword(email: email.trim(), password: password.trim());
    } on FirebaseAuthException catch (e) {
      throw e;
    } catch (e) {
      throw e;
    }
  }

  Future<UserCredential?> sigInInWithGoogle() =>
      _signInWithProvider(GoogleAuthProvider());

  /// Cuenta corporativa de Ayuda en Acción (Microsoft Entra). La app está
  /// registrada como multitenant en SIC4Change, sin cuentas personales; que el
  /// correo sea de Ayuda en Acción se comprueba al volver (esCorreoAeA).
  /// Fijado al tenant de Ayuda en Acción: con 'organizations' una cuenta
  /// personal volvía una y otra vez al selector, y con 'common' Microsoft la
  /// mandaba a live.com, que enseña «unauthorized_client … not enabled for
  /// consumers». En su tenant Microsoft la rechaza en su propia página de
  /// inicio de sesión y al cerrar la ventana se va a O2d.
  ///
  /// [sinCuenta]: se cerró la ventana de Microsoft sin iniciar sesión. Llega
  /// al momento, sin esperar los ~8 s que tarda Firebase en rechazar.
  Future<UserCredential?> signInWithMicrosoft({void Function()? sinCuenta}) =>
      _signInWithProvider(
          MicrosoftAuthProvider()
            ..setCustomParameters(
                {'prompt': 'select_account', 'tenant': _tenantAeA}),
          marca: _microsoftPendiente,
          sinCuenta: sinCuenta);

  static const _microsoftPendiente = 'microsoftPendiente';

  /// «Fundacion Ayuda en Accion» en Microsoft Entra (issuer de
  /// login.microsoftonline.com/ayudaenaccion.org).
  static const _tenantAeA = String.fromEnvironment('MICROSOFT_TENANT', defaultValue: 'organizations');

  /// Volvió del redirect de Microsoft sin sesión: Microsoft rechazó la cuenta
  /// en su ventana (no es de una organización o no es de AeA) o se dio atrás.
  /// Llamar tras getRedirectResult; la marca se consume.
  bool volvioDeMicrosoftSinEntrar() =>
      html.window.sessionStorage.remove(_microsoftPendiente) != null &&
      _auth.currentUser == null;

  /// Como [volvioDeMicrosoftSinEntrar], pero sin esperar a getRedirectResult
  /// (tarda 10 s o más): con «atrás» desde Microsoft no puede haber sesión.
  bool volvioDeMicrosoftConAtras() =>
      html.window.sessionStorage[_microsoftPendiente] != null &&
      llegoConAtras() &&
      volvioDeMicrosoftSinEntrar();

  /// PWA instalada (display-mode: standalone): el popup de OAuth no vuelve al
  /// contexto de la app (Android lo abre en Custom Tab, iOS no soporta popups),
  /// asi que se usa redirect. En navegador normal, popup con fallback a
  /// redirect si el navegador lo bloquea. Con redirect el resultado llega por
  /// authStateChanges al volver a la app (devuelve null).
  Future<UserCredential?> _signInWithProvider(AuthProvider provider,
      {String? marca, void Function()? sinCuenta}) async {
    final standalone =
        html.window.matchMedia('(display-mode: standalone)').matches;
    if (marca != null) html.window.sessionStorage.remove(marca);
    Future<void> redirect() {
      if (marca != null) html.window.sessionStorage[marca] = '1';
      return _auth.signInWithRedirect(provider);
    }

    if (standalone) {
      await redirect();
      return null;
    }
    var terminado = false;
    try {
      // Al entrar bien Firebase recibe su «authEvent» antes de que se cierre la
      // ventana: entonces no se avisa y sigue el inicio de sesión.
      final authDomain = _auth.app.options.authDomain;
      return await vigilarVentana(() => _auth.signInWithPopup(provider),
          origenAuth: authDomain == null ? null : 'https://$authDomain',
          alCerrar: () {
        if (sinCuenta != null && !terminado && _auth.currentUser == null) {
          sinCuenta();
        }
      });
    } on FirebaseAuthException catch (e) {
      const redirectable = {
        'popup-blocked',
        'web-storage-unsupported',
        'operation-not-supported-in-this-environment',
      };
      if (!redirectable.contains(e.code)) rethrow;
      await redirect();
      return null;
    } finally {
      terminado = true;
    }
  }

  Future<UserCredential> createUserWithEmailAndPassword(String email, String password) async {
    try {
      return await _auth.createUserWithEmailAndPassword(email: email.trim(), password: password.trim());
    } on FirebaseAuthException catch (e) {
      throw e;
    } catch (e) {
      throw e;
    }
  }

  /// Quien manda sobre si el email esta verificado es Auth, no el campo
  /// `status` de Firestore: una cuenta de Google nace con emailVerified=true y
  /// su enlace de verificacion es invalido, asi que sin esto se quedaria en
  /// 'Pendiente' para siempre y no podria entrar. Activa (idempotente, tambien
  /// envia los emails de bienvenida) y devuelve si la cuenta queda activa.
  Future<bool> activateIfEmailVerified() async {
    final user = _auth.currentUser;
    if (user == null) return false;
    try {
      await user.reload();
      final refreshed = _auth.currentUser;
      if (refreshed == null || !refreshed.emailVerified) return false;
      // El callable exige el claim email_verified en el token, no el reload
      await refreshed.getIdToken(true);
      await FirebaseFunctions.instanceFor(region: 'us-central1')
          .httpsCallable('onFirstEmailVerification')
          .call();
      return true;
    } catch (_) {
      // Se llama desde callbacks async (listener de Firestore, onTap) donde una
      // excepcion no la recoge nadie y dejaria la pantalla en blanco. Sin red,
      // con la funcion en arranque frio o con la cuenta inhabilitada, se trata
      // como "no activada" y quien llama decide a donde ir.
      return false;
    }
  }

  /// [volverA]: adonde lleva L3 al crear la nueva contraseña (Mi perfil, P-J22).
  Future<void> resetPassword(String email, {String? volverA}) {
    return _auth.sendPasswordResetEmail(
        email: email.trim(),
        actionCodeSettings:
            volverA == null ? null : ActionCodeSettings(url: volverA));
  }

  Future<void> signOut() {
    return _auth.signOut();
  }

  Future<void> deleteUserAccount() async {
    final user = _auth.currentUser;
    if (user == null) {
      throw FirebaseAuthException(
        code: 'no-current-user',
        message: 'No se puede eliminar la cuenta: no hay usuario autenticado.',
      );
    }
    await user.delete();
  }

}


@Riverpod(keepAlive: true)
FirebaseAuth firebaseAuth(FirebaseAuthRef ref) {
  return FirebaseAuth.instance;
}

@Riverpod(keepAlive: true)
AuthRepository authRepository(AuthRepositoryRef ref) {
  return AuthRepository(ref.watch(firebaseAuthProvider));
}

@riverpod
Stream<User?> authStateChanges(AuthStateChangesRef ref) {
  return ref.watch(authRepositoryProvider).authStateChanges();
}