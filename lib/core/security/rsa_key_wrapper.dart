import 'package:encrypt/encrypt.dart';
import 'package:pointycastle/asymmetric/api.dart';
import 'pki_service.dart';

/// High-level RSA Key Wrapping & Asymmetric Cryptography helper.
/// Strictly enforces small key blob limits (max 256 bytes) per project security rules.
class RsaKeyWrapper {
  /// Wraps (encrypts) the AES database key hex using the user's RSA Public Key PEM.
  /// Strictly restricted to wrapping small key blobs (max 256 bytes) per security policy.
  static String wrapKey({required String aesKeyHex, required String publicPem}) {
    if (aesKeyHex.length > 256) {
      throw ArgumentError(
        'RSA key wrapping is strictly restricted to small key blobs (<= 256 bytes) — never bulk data.',
      );
    }
    try {
      final parser = RSAKeyParser();
      final publicKey = parser.parse(publicPem) as RSAPublicKey;
      
      final encrypter = Encrypter(RSA(publicKey: publicKey));
      final encrypted = encrypter.encrypt(aesKeyHex);
      return encrypted.base64;
    } catch (e) {
      throw FormatException('Failed to wrap key. Ensure the RSA Public Key PEM is valid: $e');
    }
  }

  /// Unwraps (decrypts) the wrapped AES key Base64 using the user's RSA Private Key PEM.
  static String unwrapKey({required String wrappedKeyBase64, required String privatePem}) {
    try {
      final parser = RSAKeyParser();
      final privateKey = parser.parse(privatePem) as RSAPrivateKey;
      
      final encrypter = Encrypter(RSA(privateKey: privateKey));
      final decrypted = encrypter.decrypt(Encrypted.fromBase64(wrappedKeyBase64));
      return decrypted;
    } catch (e) {
      throw FormatException('Failed to unwrap key. Ensure the RSA Private Key PEM and wrapped key are valid: $e');
    }
  }

  /// Digitally signs [data] using RSA-SHA256 with [privatePem].
  static String sign({required String data, required String privatePem}) {
    try {
      final parser = RSAKeyParser();
      final privateKey = parser.parse(privatePem) as RSAPrivateKey;
      final signer = Signer(RSASigner(RSASignDigest.SHA256, privateKey: privateKey));
      return signer.sign(data).base64;
    } catch (e) {
      throw FormatException('Failed to sign data. Ensure the RSA Private Key PEM is valid: $e');
    }
  }

  /// Verifies an RSA-SHA256 signature against [data] and [publicPem].
  static bool verify({required String data, required String signatureBase64, required String publicPem}) {
    try {
      final parser = RSAKeyParser();
      final publicKey = parser.parse(publicPem) as RSAPublicKey;
      final verifier = Signer(RSASigner(RSASignDigest.SHA256, publicKey: publicKey));
      return verifier.verify64(data, signatureBase64);
    } catch (_) {
      return false;
    }
  }

  /// Formats [publicKey] into standard X.509 SubjectPublicKeyInfo PEM string.
  static String encodePublicKeyToPem(RSAPublicKey publicKey) =>
      PkiService.encodePublicKeyToPem(publicKey);

  /// Formats [privateKey] into standard PKCS#1 PEM string.
  static String encodePrivateKeyToPem(RSAPrivateKey privateKey) =>
      PkiService.encodePrivateKeyToPem(privateKey);
}
