@TestOn('browser')
library;

import 'package:test/test.dart';

/// How many child groups each group declares.
const groupsPerLevel = 4;

/// How many levels of groups to nest. Each level adds roughly 7 frames to the
/// stack trace captured for every test/group declared beneath it.
const nestingDepth = 5;

/// How many tests each innermost group declares.
const testsPerLeafGroup = 4;

void main() {
  declareNestedGroups(depth: 1);
}

void declareNestedGroups({required int depth}) {
  for (var groupIndex = 0; groupIndex < groupsPerLevel; groupIndex++) {
    group('level $depth group $groupIndex', () {
      if (depth < nestingDepth) {
        declareNestedGroups(depth: depth + 1);
      } else {
        for (var testIndex = 0; testIndex < testsPerLeafGroup; testIndex++) {
          test('test $testIndex', () {});
        }
      }
    });
  }
}
