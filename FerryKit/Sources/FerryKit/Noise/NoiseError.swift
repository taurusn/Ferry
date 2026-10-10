import Foundation

/// Errors thrown by the Noise handshake, transport and stream framing.
public enum NoiseError: Error, Sendable, Equatable {
    /// A raw key was not exactly 32 bytes.
    case invalidKeyLength
    /// The pattern needs a key that was not given for this role, or a key was given that the pattern never uses.
    case keyConfigurationMismatch
    /// The call does not fit the handshake's current step (not your turn, already complete, not yet complete, already finished).
    case invalidState
    /// The handshake failed (low-order key, tampered or malformed message); this handshake can never be used again.
    case handshakeFailed
    /// A message would exceed 65535 bytes, or a transport plaintext would exceed 65519 bytes.
    case messageTooLarge
    /// A transport message failed authentication; the transport is now permanently failed.
    case decryptionFailed
    /// CryptoKit refused to encrypt (not expected with valid keys).
    case encryptionFailed
    /// An earlier failure disabled this transport; every later call throws this.
    case transportFailed
    /// The 64-bit message counter is used up; the session must end.
    case nonceExhausted
    /// A stream frame declared a length of zero.
    case emptyFrame
    /// A stream frame declared a length above the decoder's limit.
    case frameTooLarge
}
