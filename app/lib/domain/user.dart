import 'package:app/domain/identification.dart';
import 'package:app/domain/interest.dart';
import 'package:app/domain/opportunity.dart';
import 'package:app/domain/vocacionalCard.dart';
import 'package:app/domain/vocacionalCategory.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';

import 'educationalLevel.dart';

@immutable
class User extends Equatable {
  const User({
    required this.id,
    required this.idHash,
    required this.authenticationType,
    required this.createDate,
    required this.email,
    required this.role,
    this.birthdate,
    required this.place,
    required this.checkPlace,
    required this.name,
    required this.surnames,
    this.avatar,
    this.vocacionalCards,
    this.vocacionalCategories,
    this.educationalLevel,
    this.lastEducation,
    this.disability,
    this.checkDisability,
    this.opportunities,
    this.moveOutside,
    this.communitiesToMove,
    this.interests,
    this.identifications,
    required this.qrImage,
    this.status,
    this.welcomeMessageCount = 0,
    this.dontShowWelcomeMessage = false,
  });

  final String id;
  final String idHash;
  final String authenticationType;
  final DateTime? createDate;
  final String email;
  final String role;
  final DateTime? birthdate;
  final String place;
  final bool checkPlace;
  final String name;
  final String surnames;
  final String? avatar;
  final List<VocacionalCard>? vocacionalCards;
  final List<VocacionalCategory>? vocacionalCategories;
  final String? educationalLevel;
  final String? lastEducation;
  final String? disability;
  final bool? checkDisability;
  final List<String>? opportunities;
  final String? moveOutside;
  final List<String>? communitiesToMove;
  final List<String>? interests;
  final List<String>? identifications;
  final String qrImage;
  final String? status;
  final int welcomeMessageCount;
  final bool dontShowWelcomeMessage;

  @override
  List<Object?> get props => [
    idHash,
    authenticationType,
    createDate,
    email,
    role,
    birthdate,
    place,
    checkPlace,
    name,
    surnames,
    avatar,
    vocacionalCards,
    vocacionalCategories,
    educationalLevel,
    lastEducation,
    disability,
    checkDisability,
    opportunities,
    moveOutside,
    communitiesToMove,
    interests,
    identifications,
    qrImage,
    status,
    welcomeMessageCount,
    dontShowWelcomeMessage,
  ];

  @override
  bool get stringify => true;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is User && other.id == id && other.email == email;
  }

  @override
  int get hashCode => id.hashCode ^ email.hashCode;

  @override
  String toString() => 'User(id: $id, email: $email)';

  factory User.fromMap(Map<String, dynamic> data, String id) {
    return User(
      id: id,
      idHash: data['idHash'] as String? ?? '',
      authenticationType: data['authenticationType'] as String? ?? '',
      createDate: _timestampToDateTime(data['createDate']),
      email: data['email'] as String? ?? '',
      role: data['role'] as String? ?? '',
      birthdate: _timestampToDateTime(data['birthdate']),
      place: data['place'] as String? ?? '',
      checkPlace: data['checkPlace'] as bool? ?? false,
      name: data['name'] as String? ?? '',
      surnames: data['surnames'] as String? ?? '',
      avatar: data['avatar'] as String? ?? '',
      vocacionalCards: (data['vocacionalCards'] as List<dynamic>?)?.map((card) {
        if (card is Map<String, dynamic>) {
          return VocacionalCard.fromMap(card, card['id'] as String? ?? '');
        }
        return null;
      }).whereType<VocacionalCard>().toList(),
      vocacionalCategories: (data['vocacionalCategories'] as List<dynamic>?)?.map((card) {
        if (card is Map<String, dynamic>) {
          return VocacionalCategory.fromMap(card, card['id'] as String? ?? '');
        }
        return null;
      }).whereType<VocacionalCategory>().toList(),
      educationalLevel: data['educationalLevel'] as String? ?? '',
      lastEducation: data['lastEducation'] as String? ?? '',
      disability: data['disability'] as String? ?? '',
      checkDisability: data['checkDisability'] as bool? ?? false,
      opportunities: (data['opportunities'] as List<dynamic>?)?.map((o) {
        if (o is String) {
          return o;
        }
        return null;
      }).whereType<String>().toList(),
      moveOutside: data['moveOutside'] as String? ?? '',
      communitiesToMove: (data['communitiesToMove'] as List<dynamic>?)?.map((o) {
        if (o is String) {
          return o;
        }
        return null;
      }).whereType<String>().toList(),
      interests: (data['interests'] as List<dynamic>?)?.map((o) {
        if (o is String) {
          return o;
        }
        return null;
      }).whereType<String>().toList(),
      identifications: (data['identifications'] as List<dynamic>?)?.map((o) {
        if (o is String) {
          return o;
        }
        return null;
      }).whereType<String>().toList(),
      qrImage: data['qrImage'] as String? ?? '',
      status: data['status'] as String? ?? '',
      welcomeMessageCount: (data['welcomeMessageCount'] as num?)?.toInt() ?? 0,
      dontShowWelcomeMessage: data['dontShowWelcomeMessage'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toMap() {
    final map = <String, dynamic>{
      'authenticationType': authenticationType,
      'createDate': _dateTimeToTimestamp(createDate),
      'email': email,
      'role': role,
      'birthdate': _dateTimeToTimestamp(birthdate),
      'place': place,
      'checkPlace': checkPlace,
      'name': name,
      'surnames': surnames,
      'avatar': avatar,
      'vocacionalCards': vocacionalCards?.map((card) => card.toMap()).toList(),
      'vocacionalCategories': vocacionalCategories?.map((card) => card.toMap()).toList(),
      'educationalLevel': educationalLevel,
      'lastEducation': lastEducation,
      'disability': disability,
      'checkDisability': checkDisability,
      'opportunities': opportunities?.map((opportunity) => opportunity)??[],
      'moveOutside': moveOutside,
      'communitiesToMove': communitiesToMove?.map((community) => community)??[],
      'interests': interests?.map((interest) => interest)??[],
      'identifications': identifications?.map((identification) => identification)??[],
      'status': status,
      'welcomeMessageCount': welcomeMessageCount,
      'dontShowWelcomeMessage': dontShowWelcomeMessage,
    };

    if (idHash.isNotEmpty) map['idHash'] = idHash;
    if (qrImage.isNotEmpty) map['qrImage'] = qrImage;

    return map;
  }

  static DateTime? _timestampToDateTime(dynamic timestamp) {
    if (timestamp == null) return null;
    if (timestamp is Timestamp) return timestamp.toDate();
    if (timestamp is String) return DateTime.tryParse(timestamp);
    return null;
  }

  static dynamic _dateTimeToTimestamp(DateTime? dateTime) {
    if (dateTime == null) return null;
    return Timestamp.fromDate(dateTime);
  }

  User copyWith({
    String? id,
    String? idHash,
    String? authenticationType,
    DateTime? createDate,
    String? email,
    String? role,
    DateTime? birthdate,
    String? place,
    bool? checkPlace,
    String? name,
    String? surnames,
    String? avatar,
    List<VocacionalCard>? vocacionalCards,
    List<VocacionalCategory>? vocacionalCategories,
    String? educationalLevel,
    String? lastEducation,
    String? disability,
    bool? checkDisability,
    List<String>? opportunities,
    String? moveOutside,
    List<String>? communitiesToMove,
    List<String>? interests,
    List<String>? identifications,
    String? qrImage,
    String? status,
    int? welcomeMessageCount,
    bool? dontShowWelcomeMessage,
  }) {
    return User(
      id: id ?? this.id,
      idHash: idHash ?? this.idHash,
      authenticationType: authenticationType ?? this.authenticationType,
      createDate: createDate ?? this.createDate,
      email: email ?? this.email,
      role: role ?? this.role,
      birthdate: birthdate ?? this.birthdate,
      place: place ?? this.place,
      checkPlace: checkPlace ?? this.checkPlace,
      name: name ?? this.name,
      surnames: surnames ?? this.surnames,
      avatar: avatar ?? this.avatar,
      vocacionalCards: vocacionalCards ?? this.vocacionalCards,
      vocacionalCategories: vocacionalCategories ?? this.vocacionalCategories,
      educationalLevel: educationalLevel ?? this.educationalLevel,
      lastEducation: lastEducation ?? this.lastEducation,
      disability: disability ?? this.disability,
      checkDisability: checkDisability ?? this.checkDisability,
      opportunities: opportunities ?? this.opportunities,
      moveOutside: moveOutside ?? this.moveOutside,
      communitiesToMove: communitiesToMove ?? this.communitiesToMove,
      interests: interests ?? this.interests,
      identifications: identifications ??  this.identifications,
      qrImage: qrImage ?? this.qrImage,
      status: status ?? this.status,
      welcomeMessageCount: welcomeMessageCount ?? this.welcomeMessageCount,
      dontShowWelcomeMessage: dontShowWelcomeMessage ?? this.dontShowWelcomeMessage,
    );
  }

  bool hasAboutMeCompleted() {
    return (educationalLevel != null && educationalLevel!.isNotEmpty)
        && (lastEducation != null && lastEducation!.isNotEmpty)
        && (opportunities != null && opportunities!.isNotEmpty)
        && (disability != null && disability!.isNotEmpty)
        && (moveOutside != null && moveOutside!.isNotEmpty);
  }

  bool hasProfessionalMatchCompleted() {
    return (vocacionalCategories != null && vocacionalCategories!.isNotEmpty)
        && (vocacionalCards != null && vocacionalCards!.isNotEmpty);
  }
}


