import 'package:app/constants/strings.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../domain/chat.dart';
import '../domain/user.dart';

part 'user_repository.g.dart';

class UserRepository {
  const UserRepository(this._firestore);
  final FirebaseFirestore _firestore;

  static String userPath(String userId) => 'users/$userId';
  static String usersPath() => 'users';
  static String usersProfilePath() => 'usersProfileUpdate';
  static String mailRequestsPath() => 'mailRequests';

  Future<void> addUser(
      {required String userId,
        required String email,
        required String authenticationType}) =>
      _firestore.collection(userPath(userId)).add({
        'id': userId,
        'email': email,
        'authenticationType': authenticationType,
        'createdAt': FieldValue.serverTimestamp(),
      });

  Future<void> updateUser({required User user}) =>
      _firestore.doc(userPath(user.id)).update(user.toMap());

  Future<void> updateFields(
          {required String userId, required Map<String, Object?> data}) =>
      _firestore.doc(userPath(userId)).update(data);

  Future<void> removeUser({required User user}) =>
      _firestore.doc(userPath(user.id)).delete();

  Future<void> markUserAsRemoved({required String userId}) async {
    final userRef = _firestore.doc(userPath(userId));
    await userRef.update({
      'removed': true,
      'removedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> addUserProfileUpdate(
      {required String userId,
        required String field,
        required String from,
        required String to}) =>
      _firestore.collection(usersProfilePath()).add({
        'userId': userId,
        'field': field,
        'from': from,
        'to': to,
        'createdAt': FieldValue.serverTimestamp(),
      });

  Future<void> deleteUser({required String userId}) async {
    final userRef = _firestore.doc(userPath(userId));
    await userRef.delete();
  }

  Stream<User?> watchUser({required String userId}) =>
      _firestore.doc(userPath(userId))
          .snapshots()
          .map((snapshot) {
        final data = snapshot.data();
        return data == null ? null : User.fromMap(data, snapshot.id);
      });


  Future<User?> fetchUser({required String userId}) async {
    try {
      final doc = await _firestore.doc(userPath(userId)).withConverter<User>(
        fromFirestore: (snapshot, _) =>
            User.fromMap(snapshot.data()!, snapshot.id),
        toFirestore: (user, _) => user.toMap(),
      ).get();
      return doc.data();
    } catch (e) {
      return null;
    }

  }

  Future<User?> fetchUserByHash({required String hash}) async {
    final querySnapshot = await _firestore
        .collection(usersPath())
        .where('idHash', isEqualTo: hash)
        .limit(1)
        .get();
    return querySnapshot.docs.isNotEmpty
        ? User.fromMap(querySnapshot.docs[0].data(), querySnapshot.docs[0].id)
        : null;
  }

  Stream<User?> queryUserById({required String userId}) {
    return _firestore.doc(userPath(userId)).withConverter<User>(
      fromFirestore: (snapshot, _) =>
          User.fromMap(snapshot.data()!, snapshot.id),
      toFirestore: (user, _) => user.toMap(),
    )
        .snapshots()
        .map((snapshot) => snapshot.data());
  }

  Future<bool> checkIfUserExistsByEmail({required String email}) async {
    final querySnapshot = await _firestore
        .collection(usersPath())
        .where('email', isEqualTo: email)
        .limit(1)
        .get();
    return querySnapshot.docs.isNotEmpty;
  }

  Future<List<User>> fetchOrientators() async {
    final querySnapshot = await _firestore
        .collection(usersPath())
        .where('role', isEqualTo: 'Orientador')
        .get();

    return querySnapshot.docs
        .map((doc) => User.fromMap(doc.data(), doc.id))
        .toList();
  }

  Stream<List<User>> watchOrientators() {
    return _firestore
        .collection(usersPath())
        .where('role', isEqualTo: 'Orientador')
        .withConverter<User>(
      fromFirestore: (snapshot, _) =>
          User.fromMap(snapshot.data()!, snapshot.id),
      toFirestore: (user, _) => user.toMap(),
    )
        .snapshots()
        .map((query) => query.docs.map((doc) => doc.data()).toList());
  }

  Future<List<User>> fetchOrientatorsByCommunity(String community) async {
    final querySnapshot = await _firestore
        .collection(usersPath())
        .where('role', isEqualTo: 'Orientador')
        .where('place', isEqualTo: community)
        .get();

    return querySnapshot.docs
        .map((doc) => User.fromMap(doc.data(), doc.id))
        .toList();
  }

  Future<DocumentReference<Map<String, dynamic>>> createMailRequest({
    required String requesterId,
    required String orientatorId,
    String? communityId,
    required String template,
    //Map<String, dynamic> data = const {},
  }) {
    return _firestore.collection(mailRequestsPath()).add({
      'requesterId': requesterId,
      'orientatorId': orientatorId,
      'communityId': communityId,
      'template': template,
      //'data': data,
      'status': 'pending',
      'requestedAt': FieldValue.serverTimestamp(),
    });
  }
  Future<void> updateWelcomeMessageStatus({
    required String userId,
    required int count,
    required bool dontShowAgain,
  }) {
    return _firestore.doc(userPath(userId)).update({
      'welcomeMessageCount': count,
      'dontShowWelcomeMessage': dontShowAgain,
    });
  }
}


@Riverpod(keepAlive: true)
UserRepository userRepository(UserRepositoryRef ref) {
  return UserRepository(FirebaseFirestore.instance);
}
