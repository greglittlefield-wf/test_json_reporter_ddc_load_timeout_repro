@TestOn('browser')
library;

import 'package:test/test.dart';

/// Declares about the same number of tests and groups as `nested_test.dart`
/// (5,460), but with every group at the top level, so each captured stack
/// trace stays shallow.
const groupCount = 1365;
const testsPerGroup = 3;

void main() {
  for (var groupIndex = 0; groupIndex < groupCount; groupIndex++) {
    group('group $groupIndex', () {
      for (var testIndex = 0; testIndex < testsPerGroup; testIndex++) {
        test('test $testIndex', () {});
      }
    });
  }
}
