import 'package:flutter/services.dart';

/// Base class for every error thrown by this plugin.
///
/// Errors are `sealed`, so a `switch` over them is checked for exhaustiveness:
///
/// ```dart
/// try {
///   await groupActivities.sendJson({'x': 1});
/// } on GroupActivitiesException catch (e) {
///   switch (e) {
///     case NoSessionException():
///     case NotJoinedException():
///     case UnknownParticipantException():
///     case ActivationFailedException():
///     case SendFailedException():
///     case InvalidArgumentsException():
///     case GroupActivitiesFailedException():
///   }
/// }
/// ```
sealed class GroupActivitiesException implements Exception {
  const GroupActivitiesException(this.message);

  /// Human readable description, usually the native error message.
  final String message;

  /// The machine readable code used on the platform channel.
  String get code;

  /// Converts a [PlatformException] raised by the native side into the
  /// matching typed exception. Unknown codes become
  /// [GroupActivitiesFailedException].
  factory GroupActivitiesException.fromPlatformException(PlatformException e) {
    final details = e.details is Map ? e.details as Map : const {};
    final message = e.message ?? e.code;
    final domain = details['domain'] as String?;
    final nativeCode = details['code'] as int?;
    switch (e.code) {
      case NoSessionException.errorCode:
        return NoSessionException(message);
      case NotJoinedException.errorCode:
        return NotJoinedException(
          message,
          state: details['state'] as String? ?? 'waiting',
        );
      case UnknownParticipantException.errorCode:
        return UnknownParticipantException(
          message,
          participant: details['participant'] as String? ?? '',
        );
      case ActivationFailedException.errorCode:
        return ActivationFailedException(
          message,
          nativeDomain: domain,
          nativeCode: nativeCode,
        );
      case SendFailedException.errorCode:
        return SendFailedException(
          message,
          nativeDomain: domain,
          nativeCode: nativeCode,
        );
      case InvalidArgumentsException.errorCode:
        return InvalidArgumentsException(message);
      default:
        return GroupActivitiesFailedException(
          message,
          nativeDomain: domain,
          nativeCode: nativeCode,
        );
    }
  }

  @override
  String toString() => '$runtimeType($code): $message';
}

/// There is no SharePlay session to join, leave, end or send to.
final class NoSessionException extends GroupActivitiesException {
  /// Creates a [NoSessionException].
  const NoSessionException(super.message);

  /// Error code used on the platform channel.
  static const errorCode = 'noSession';

  @override
  String get code => errorCode;
}

/// A message was sent before the local participant joined the session.
final class NotJoinedException extends GroupActivitiesException {
  /// Creates a [NotJoinedException].
  const NotJoinedException(super.message, {required this.state});

  /// Error code used on the platform channel.
  static const errorCode = 'notJoined';

  /// The session state at the time (`waiting` or `invalidated`).
  final String state;

  @override
  String get code => errorCode;
}

/// A message was addressed to a participant that is not in the session.
final class UnknownParticipantException extends GroupActivitiesException {
  /// Creates a [UnknownParticipantException].
  const UnknownParticipantException(super.message, {required this.participant});

  /// Error code used on the platform channel.
  static const errorCode = 'unknownParticipant';

  /// The participant id that was not found.
  final String participant;

  @override
  String get code => errorCode;
}

/// `GroupActivity.activate()` threw, for example because the app lacks the
/// Group Activities entitlement.
final class ActivationFailedException extends GroupActivitiesException {
  /// Creates a [ActivationFailedException].
  const ActivationFailedException(
    super.message, {
    this.nativeDomain,
    this.nativeCode,
  });

  /// Error code used on the platform channel.
  static const errorCode = 'activationFailed';

  /// `NSError.domain` of the native error, if any.
  final String? nativeDomain;

  /// `NSError.code` of the native error, if any.
  final int? nativeCode;

  @override
  String get code => errorCode;
}

/// `GroupSessionMessenger.send` failed.
final class SendFailedException extends GroupActivitiesException {
  /// Creates a [SendFailedException].
  const SendFailedException(
    super.message, {
    this.nativeDomain,
    this.nativeCode,
  });

  /// Error code used on the platform channel.
  static const errorCode = 'sendFailed';

  /// `NSError.domain` of the native error, if any.
  final String? nativeDomain;

  /// `NSError.code` of the native error, if any.
  final int? nativeCode;

  @override
  String get code => errorCode;
}

/// The plugin received arguments it could not read (a bug in the caller).
final class InvalidArgumentsException extends GroupActivitiesException {
  /// Creates a [InvalidArgumentsException].
  const InvalidArgumentsException(super.message);

  /// Error code used on the platform channel.
  static const errorCode = 'badArguments';

  @override
  String get code => errorCode;
}

/// Any other native failure.
final class GroupActivitiesFailedException extends GroupActivitiesException {
  /// Creates a [GroupActivitiesFailedException].
  const GroupActivitiesFailedException(
    super.message, {
    this.nativeDomain,
    this.nativeCode,
  });

  /// Error code used on the platform channel.
  static const errorCode = 'failed';

  /// `NSError.domain` of the native error, if any.
  final String? nativeDomain;

  /// `NSError.code` of the native error, if any.
  final int? nativeCode;

  @override
  String get code => errorCode;
}
