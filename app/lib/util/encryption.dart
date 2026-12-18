import 'package:app/env/emuladores.dart';
import 'dart:convert';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

final encryptionSeedProvider = StateProvider<String>((ref) => "");

final seedInitializationProvider = FutureProvider.family<String, String>((ref, userId) async {
  final existing = ref.read(encryptionSeedProvider);

  // Si ya está inicializado para este user, no vuelvas a llamar a la API
  if (existing.isNotEmpty && existing.endsWith("-$userId")) {
    return existing;
  }

  final seed = await callSeedApi();
  final fullSeed = "$seed-$userId";

  ref.read(encryptionSeedProvider.notifier).state = fullSeed;
  return fullSeed;
});

String obfuscate(String seed, String plaintext) {
  // print("DEBUG: Obfuscating '$plaintext' with seed '$seed'");
  final data = Uint8List.fromList(utf8.encode(plaintext));
  final key = Uint8List.fromList(utf8.encode(seed));
  final out = Uint8List(data.length);

  int counter = 0;
  Uint8List block = Uint8List(0);
  int bi = 0;

  for (int i = 0; i < data.length; i++) {
    if (bi >= block.length) {
      final bd = ByteData(4)..setUint32(0, counter++, Endian.big);
      final c = bd.buffer.asUint8List();
      final msg = Uint8List.fromList([...key, ...c]);
      block = Uint8List.fromList(sha256.convert(msg).bytes); // 32 bytes
      bi = 0;
    }
    out[i] = data[i] ^ block[bi++];
  }

  final result = 'obf:${base64Encode(out)}';
  // print("DEBUG: Obfuscation result: $result");
  return result;
}

String deobfuscate(String seed, String input) {
  const prefix = 'obf:';
  // print("DEBUG: Deobfuscating '$input' with seed '$seed'");

  if (!input.startsWith(prefix)) {
    // print("DEBUG: Input does not start with prefix '$prefix', returning as is.");
    return input;
  }

  final cipherB64 = input.substring(prefix.length);

  try {
    final data = Uint8List.fromList(base64Decode(cipherB64));
    final key = Uint8List.fromList(utf8.encode(seed));
    final out = Uint8List(data.length);

    int counter = 0;
    Uint8List block = Uint8List(0);
    int bi = 0;

    for (int i = 0; i < data.length; i++) {
        if (bi >= block.length) {
          final bd = ByteData(4)..setUint32(0, counter++, Endian.big);
          final c = bd.buffer.asUint8List();
          final msg = Uint8List.fromList([...key, ...c]);
          block = Uint8List.fromList(sha256.convert(msg).bytes);
          bi = 0;
        }
        out[i] = data[i] ^ block[bi++];
    }
    final result = utf8.decode(out);
    // print("DEBUG: Deobfuscation successful: '$result'");
    return result;
  } catch (e) {
    print("DEBUG: Deobfuscation failed for input: $input with seed: $seed. Error: $e");
    return input; // Return original obfuscated string on error
  }
}

Future<String> callSeedApi() async {
  final uri = urlFuncion('httpEncryptReceive');

  try {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    final response = await http.get(uri, headers: {'Authorization': 'Bearer $token'});

    if (response.statusCode == 200) {
      return response.body;
    }

    throw Exception(
      'HTTP ${response.statusCode}\n'
          'Body: ${response.body}\n'
          'Headers: ${response.headers}',
    );
  } catch (e) {
    throw Exception('callSeedApi failed: $e');
  }
}