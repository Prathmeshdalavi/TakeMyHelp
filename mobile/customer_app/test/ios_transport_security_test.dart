import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('iOS keeps requiring HTTPS outside the local network', () {
    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    // Sign-in tokens travel on every request: never allow plain HTTP everywhere.
    expect(plist, isNot(contains('NSAllowsArbitraryLoads')));
  });
}
