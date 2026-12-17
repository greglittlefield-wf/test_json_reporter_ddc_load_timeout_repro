# JSON reporter makes deeply nested DDC browser suites slow to load

Reduced test case: with a JSON reporter (`-r json` or `--file-reporter json:...`), a DDC-compiled browser suite takes much longer to load, and the extra time grows with how deeply its tests and groups are nested.

- `test/nested_test.dart`: 1,364 groups nested 5 levels deep, with 4,096 tests (5,460 declarations).
- `test/flat_test.dart`: about the same number of declarations (1,365 groups, 4,095 tests), but every group at the top level.

## Results

Dart 3.14.4 (latest stable), `test` 1.34.0, `test_api` 0.7.16, `test_core` 0.6.22, `build_runner` 2.17.2, `build_web_compilers` 4.10.0, `path` 1.9.1, `stack_trace` 1.12.2, macOS on Apple Silicon (M1), Chrome 159. 

All tests are skipped with `-N`, so this measures loading only. These are wall times for the whole `build_runner test` command, with the build already cached (about 2s of each), over two runs:

| Suite | Default reporter | `-r json` |
|---|---|---|
| `flat_test.dart` | 4.6–4.7s | 11.4–11.7s |
| `nested_test.dart` | 4.8s | **33.5–34.9s** |

The JSON reporter's own `loading` event reports a load time of 7.9–8.2s for the flat suite and 29.9–31.4s for the nested one.

## Reproduce

```sh
dart pub get

# Loads quickly:
dart run build_runner test -- test/nested_test.dart -p chrome -N 'matches no tests'

# Slow (about 30s to load):
dart run build_runner test -- test/nested_test.dart -p chrome -r json -N 'matches no tests'

# Same declaration count, no nesting: much faster with -r json
dart run build_runner test -- test/flat_test.dart -p chrome -r json -N 'matches no tests'
```

### As a load timeout

Since `test` 1.34.0, browser suite loading only times out when `suite_load_timeout` is set:

```sh
dart run build_runner test -- test/nested_test.dart -p chrome -r json --suite-load-timeout=20s -N 'matches no tests'
# Failed to load "test/nested_test.dart": Timed out waiting for browser to load test suite. ...
```

Before 1.34.0, browser suite loading always timed out after 30s, or after the suite's `timeout` if that was longer. Setting `suite_load_timeout` had no effect on it. Real suites with deep nesting failed in CI with this error as soon as a JSON file reporter was added.

## Where the load time goes

> [!NOTE]
> This analysis was produced with AI assistance (Claude Code). It's an interpretation of stack samples and source reading, and may be incomplete or wrong in places.

With a JSON reporter, `package:test` sets `collectTraces`, so the browser records a stack trace for every `test()`/`group()` declaration. `RemoteListener` then formats every one of those traces synchronously while serializing the suite, before the suite counts as loaded. Each nested `group()` adds about 7 frames to every trace below it, so the cost grows with declarations × depth. The browser's main thread is blocked for the whole load, so DevTools can't start a performance profile and the console stays empty.

To find out where the time goes, the page was paused repeatedly over the Chrome DevTools Protocol during load, in a larger real-world suite (__not this repo__). All samples were under `RemoteListener._serializeGroup` → `StackTraceFormatter.formatStackTrace` → `Trace.parse` / `Chain.foldFrames` / `Frame.location`. Per frame, formatting under DDC is slow for two reasons:

1. **`package:path`'s `current` re-parses `Uri.base` on every call.** `stack_trace` calls `p.current` several times per frame (`Frame.parseFriendly`, and `p.relative` via `prettyUri` for `library`/`location`). On the web each call runs `Uri.parse(window.location.href)`, where the href is the suite iframe's URL (about 440 characters, most of it a percent-encoded JSON metadata fragment). In the larger suite, a patched `path` that returned the cached `current` without re-reading `Uri.base` cut the load from 42s to 17.7s.
2. **DDC source-maps every raw stack trace.** Most of the remaining time was in build_web_compilers' `stack_trace_mapper.dart.js`. The DDC bootstrap installs it through `$dartStackTraceUtility.setSourceMapProvider`, so every `StackTrace.toString()` maps through the module source maps.
