import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart' as crypto;
import 'package:encrypt/encrypt.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logger/logger.dart';
import 'package:pointycastle/api.dart' as pc;
import 'package:pointycastle/asn1.dart';
import 'package:pointycastle/asymmetric/api.dart';
import 'package:pointycastle/key_generators/api.dart';
import 'package:pointycastle/key_generators/rsa_key_generator.dart';
import 'package:pointycastle/random/fortuna_random.dart';
import 'secure_storage_service.dart';
import 'auth_service.dart';

/// Cryptographic container for an active PKI RSA key pair and its PEM/fingerprint metadata.
class PkiKeyPair {
  final RSAPublicKey publicKey;
  final RSAPrivateKey privateKey;
  final String publicKeyPem;
  final String privateKeyPem;
  final String fingerprint;

  const PkiKeyPair({
    required this.publicKey,
    required this.privateKey,
    required this.publicKeyPem,
    required this.privateKeyPem,
    required this.fingerprint,
  });
}

/// Public Key Infrastructure (PKI) Service for Pariyojana.
///
/// Implements standard RSA-2048 asymmetric cryptography for:
/// - AES session key wrapping & unwrapping during encrypted backups/exports
/// - RSA-SHA256 cryptographic signing and tamper-evident signature verification
/// - Device cryptographic identity and anti-forensics public key fingerprinting
class PkiService {
  final SecureStorageService _storage;
  static final _logger = Logger();

  PkiKeyPair? _cachedKeyPair;

  PkiService({SecureStorageService? storage})
      : _storage = storage ?? SecureStorageService();

  /// Retrieves the existing RSA-2048 key pair from Android Keystore / SecureStorage,
  /// or generates a fresh cryptographically secure key pair if none exists.
  Future<PkiKeyPair> getOrCreateKeyPair() async {
    if (_cachedKeyPair != null) {
      return _cachedKeyPair!;
    }

    try {
      final savedPubPem = await _storage.getPkiPublicKeyPem();
      final savedPrivPem = await _storage.getPkiPrivateKeyPem();

      if (savedPubPem != null && savedPrivPem != null) {
        final parser = RSAKeyParser();
        final pubKey = parser.parse(savedPubPem) as RSAPublicKey;
        final privKey = parser.parse(savedPrivPem) as RSAPrivateKey;
        final fingerprint = computePublicKeyFingerprint(pubKey);

        _cachedKeyPair = PkiKeyPair(
          publicKey: pubKey,
          privateKey: privKey,
          publicKeyPem: savedPubPem,
          privateKeyPem: savedPrivPem,
          fingerprint: fingerprint,
        );
        return _cachedKeyPair!;
      }
    } catch (e) {
      _logger.w('Failed to load existing PKI keypair, regenerating: $e');
    }

    final newPair = generateRsaKeyPair(bitStrength: 2048);
    await _storage.savePkiPublicKeyPem(newPair.publicKeyPem);
    await _storage.savePkiPrivateKeyPem(newPair.privateKeyPem);
    _cachedKeyPair = newPair;

    _logger.i('Generated fresh PKI RSA-2048 keypair. Fingerprint: ${newPair.fingerprint}');
    return newPair;
  }

  /// Returns the PEM-encoded public key.
  Future<String> getPublicKeyPem() async {
    final pair = await getOrCreateKeyPair();
    return pair.publicKeyPem;
  }

  /// Returns the SHA-256 fingerprint of the public key.
  Future<String> getPublicKeyFingerprint() async {
    final pair = await getOrCreateKeyPair();
    return pair.fingerprint;
  }

  /// Digitally signs [message] using RSA-SHA256 with the user's private key.
  /// Returns a Base64-encoded signature.
  Future<String> sign(String message) async {
    final pair = await getOrCreateKeyPair();
    final signer = Signer(RSASigner(
      RSASignDigest.SHA256,
      publicKey: pair.publicKey,
      privateKey: pair.privateKey,
    ));
    final signature = signer.sign(message);
    return signature.base64;
  }

  /// Verifies an RSA-SHA256 digital signature against [message].
  /// If [customPublicKeyPem] is omitted, uses the device's own public key.
  Future<bool> verify(String message, String signatureBase64, [String? customPublicKeyPem]) async {
    try {
      final RSAPublicKey pubKey;
      if (customPublicKeyPem != null && customPublicKeyPem.isNotEmpty) {
        final parser = RSAKeyParser();
        pubKey = parser.parse(customPublicKeyPem) as RSAPublicKey;
      } else {
        final pair = await getOrCreateKeyPair();
        pubKey = pair.publicKey;
      }

      final verifier = Signer(RSASigner(
        RSASignDigest.SHA256,
        publicKey: pubKey,
      ));
      return verifier.verify64(message, signatureBase64);
    } catch (e) {
      _logger.w('PKI signature verification failed: $e');
      return false;
    }
  }

  /// Wraps (encrypts) an AES database key hex using RSA public key encryption.
  /// Restricted to small key blobs (<= 256 bytes) per project security rules.
  Future<String> wrapAesKey(String aesKeyHex, [String? customPublicKeyPem]) async {
    if (aesKeyHex.length > 256) {
      throw ArgumentError(
        'RSA key wrapping is strictly restricted to small key blobs (<= 256 bytes) — never bulk data.',
      );
    }

    final RSAPublicKey pubKey;
    if (customPublicKeyPem != null && customPublicKeyPem.isNotEmpty) {
      final parser = RSAKeyParser();
      pubKey = parser.parse(customPublicKeyPem) as RSAPublicKey;
    } else {
      final pair = await getOrCreateKeyPair();
      pubKey = pair.publicKey;
    }

    final encrypter = Encrypter(RSA(publicKey: pubKey));
    final encrypted = encrypter.encrypt(aesKeyHex);
    return encrypted.base64;
  }

  /// Unwraps (decrypts) a wrapped AES key Base64 using RSA private key decryption.
  Future<String> unwrapAesKey(String wrappedKeyBase64, [String? customPrivateKeyPem]) async {
    final RSAPrivateKey privKey;
    if (customPrivateKeyPem != null && customPrivateKeyPem.isNotEmpty) {
      final parser = RSAKeyParser();
      privKey = parser.parse(customPrivateKeyPem) as RSAPrivateKey;
    } else {
      final pair = await getOrCreateKeyPair();
      privKey = pair.privateKey;
    }

    final encrypter = Encrypter(RSA(privateKey: privKey));
    final decrypted = encrypter.decrypt(Encrypted.fromBase64(wrappedKeyBase64));
    return decrypted;
  }

  /// Exports a structured cryptographic identity certificate for peer verification.
  Future<Map<String, dynamic>> exportPkiIdentityCertificate() async {
    final pair = await getOrCreateKeyPair();
    final timestamp = DateTime.now().toUtc().toIso8601String();
    final payloadToSign = 'PARIYOJANA-PKI-CERT::${pair.fingerprint}::$timestamp';
    final signature = await sign(payloadToSign);

    return {
      'pkiVersion': '1.0',
      'algorithm': 'RSA-2048-SHA256',
      'fingerprint': pair.fingerprint,
      'publicKeyPem': pair.publicKeyPem,
      'issuedAt': timestamp,
      'selfSignedProof': signature,
    };
  }

  // ───────────────────────────────────────────────────────────────────────────
  // Static Cryptographic Utilities
  // ───────────────────────────────────────────────────────────────────────────

  /// Generates a new cryptographic RSA keypair using CSPRNG.
  static PkiKeyPair generateRsaKeyPair({int bitStrength = 2048}) {
    final secureRandom = FortunaRandom();
    final random = Random.secure();
    final seeds = List<int>.generate(32, (_) => random.nextInt(256));
    secureRandom.seed(pc.KeyParameter(Uint8List.fromList(seeds)));

    final keyGen = RSAKeyGenerator();
    keyGen.init(pc.ParametersWithRandom(
      RSAKeyGeneratorParameters(BigInt.parse('65537'), bitStrength, 64),
      secureRandom,
    ));

    final pair = keyGen.generateKeyPair();
    final pubKey = pair.publicKey as RSAPublicKey;
    final privKey = pair.privateKey as RSAPrivateKey;

    final pubPem = encodePublicKeyToPem(pubKey);
    final privPem = encodePrivateKeyToPem(privKey);
    final fingerprint = computePublicKeyFingerprint(pubKey);

    return PkiKeyPair(
      publicKey: pubKey,
      privateKey: privKey,
      publicKeyPem: pubPem,
      privateKeyPem: privPem,
      fingerprint: fingerprint,
    );
  }

  /// Encodes [publicKey] into standard X.509 SubjectPublicKeyInfo PEM string.
  static String encodePublicKeyToPem(RSAPublicKey publicKey) {
    final algorithmSeq = ASN1Sequence();
    final rsaOid = ASN1ObjectIdentifier.fromName('rsaEncryption');
    algorithmSeq.add(rsaOid);
    algorithmSeq.add(ASN1Null());

    final publicKeySeq = ASN1Sequence();
    publicKeySeq.add(ASN1Integer(publicKey.modulus!));
    publicKeySeq.add(ASN1Integer(publicKey.exponent!));

    final publicKeyBitString = ASN1BitString(stringValues: publicKeySeq.encode());

    final topLevelSeq = ASN1Sequence();
    topLevelSeq.add(algorithmSeq);
    topLevelSeq.add(publicKeyBitString);

    final dataBase64 = base64.encode(topLevelSeq.encode());
    final chunks = <String>[];
    for (int i = 0; i < dataBase64.length; i += 64) {
      chunks.add(dataBase64.substring(i, i + 64 > dataBase64.length ? dataBase64.length : i + 64));
    }
    return '-----BEGIN PUBLIC KEY-----\n${chunks.join('\n')}\n-----END PUBLIC KEY-----';
  }

  /// Encodes [privateKey] into standard PKCS#1 PEM string.
  static String encodePrivateKeyToPem(RSAPrivateKey privateKey) {
    final topLevelSeq = ASN1Sequence();
    topLevelSeq.add(ASN1Integer(BigInt.zero)); // version 0
    topLevelSeq.add(ASN1Integer(privateKey.n!));
    topLevelSeq.add(ASN1Integer(privateKey.exponent!));
    topLevelSeq.add(ASN1Integer(privateKey.privateExponent!));
    topLevelSeq.add(ASN1Integer(privateKey.p!));
    topLevelSeq.add(ASN1Integer(privateKey.q!));
    // d mod (p-1)
    final exp1 = privateKey.privateExponent! % (privateKey.p! - BigInt.one);
    // d mod (q-1)
    final exp2 = privateKey.privateExponent! % (privateKey.q! - BigInt.one);
    // q^-1 mod p
    final coeff = privateKey.q!.modInverse(privateKey.p!);
    topLevelSeq.add(ASN1Integer(exp1));
    topLevelSeq.add(ASN1Integer(exp2));
    topLevelSeq.add(ASN1Integer(coeff));

    final dataBase64 = base64.encode(topLevelSeq.encode());
    final chunks = <String>[];
    for (int i = 0; i < dataBase64.length; i += 64) {
      chunks.add(dataBase64.substring(i, i + 64 > dataBase64.length ? dataBase64.length : i + 64));
    }
    return '-----BEGIN RSA PRIVATE KEY-----\n${chunks.join('\n')}\n-----END RSA PRIVATE KEY-----';
  }

  /// Computes a standard colon-separated SHA-256 fingerprint for [publicKey].
  static String computePublicKeyFingerprint(RSAPublicKey publicKey) {
    final modulusBytes = _bigIntToBytes(publicKey.modulus!);
    final digest = crypto.sha256.convert(modulusBytes);
    final hex = digest.toString().toUpperCase();

    final chunks = <String>[];
    for (int i = 0; i < hex.length; i += 2) {
      chunks.add(hex.substring(i, i + 2));
    }
    return 'SHA256:${chunks.join(':')}';
  }

  static List<int> _bigIntToBytes(BigInt number) {
    var hex = number.toRadixString(16);
    if (hex.length % 2 != 0) hex = '0$hex';
    final bytes = <int>[];
    for (int i = 0; i < hex.length; i += 2) {
      bytes.add(int.parse(hex.substring(i, i + 2), radix: 16));
    }
    return bytes;
  }
}

final pkiServiceProvider = Provider<PkiService>((ref) {
  final storage = ref.watch(secureStorageProvider);
  return PkiService(storage: storage);
});
