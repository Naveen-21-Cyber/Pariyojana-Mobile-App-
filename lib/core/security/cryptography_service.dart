import 'dart:convert';
import 'package:cryptography/cryptography.dart';

/// Sovereign Cryptography Service providing AES-256-GCM authenticated encryption,
/// SHA-256 hashing, and cryptographically secure key generation.
class CryptographyService {
  final AesGcm _aesGcm;
  final Sha256 _sha256;

  CryptographyService({AesGcm? aesGcm, Sha256? sha256})
      : _aesGcm = aesGcm ?? AesGcm.with256bits(),
        _sha256 = sha256 ?? Sha256();

  /// Encrypts plaintext string using AES-256-GCM with the provided secret key.
  Future<SecretBox> encryptAesGcm({
    required String plainText,
    required SecretKey secretKey,
    List<int>? nonce,
  }) async {
    final clearTextBytes = utf8.encode(plainText);
    return await _aesGcm.encrypt(
      clearTextBytes,
      secretKey: secretKey,
      nonce: nonce,
    );
  }

  /// Decrypts a SecretBox back into the original UTF-8 plaintext string.
  Future<String> decryptAesGcm({
    required SecretBox secretBox,
    required SecretKey secretKey,
  }) async {
    final decryptedBytes = await _aesGcm.decrypt(
      secretBox,
      secretKey: secretKey,
    );
    return utf8.decode(decryptedBytes);
  }

  /// Generates a new random 256-bit SecretKey for AES-GCM.
  Future<SecretKey> newAes256Key() async {
    return await _aesGcm.newSecretKey();
  }

  /// Calculates SHA-256 hash digest hex string of an input string.
  Future<String> hashSha256(String input) async {
    final digest = await _sha256.hash(utf8.encode(input));
    return digest.bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }
}
