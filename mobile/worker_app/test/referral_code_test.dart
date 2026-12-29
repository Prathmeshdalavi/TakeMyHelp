import 'package:flutter_test/flutter_test.dart';
import 'package:worker_app/features/refer/data/refer_store.dart';

void main() {
  test('referral codes use TMH for new and old expert numbers', () {
    expect(referralCode('TMH-100002'), 'TMH-100002');
    expect(referralCode('HC-100002'), 'TMH-100002');
    expect(referralCode('TMH-543210'), 'TMH-543210');
  });
}
