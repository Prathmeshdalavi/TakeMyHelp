/// What the sign-in screens pass to each other.
class AuthArgs {
  const AuthArgs({required this.phone, this.reqId});

  /// 10 digit number without the country code.
  final String phone;

  /// MSG91's request id for the code that was sent (widget mode only).
  final String? reqId;

  String get pretty => phone.length == 10
      ? '+91 ${phone.substring(0, 5)} ${phone.substring(5)}'
      : '+91 $phone';
}
