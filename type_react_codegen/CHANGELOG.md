## 2.0.0

- Require Dart >= 3.11, `analyzer` 14, `source_gen` ^4.3 and `build` >= 4.0.8.
- Migrate to the analyzer element model introduced in analyzer 8 and drop the use of the internal `InheritanceManager3`.
- Generated output is unchanged from 1.0.0. Consumers whose language version is 3.7 or later get the new tall
  formatting from dart_style, which is a formatter change rather than a generator change.

## 1.0.0

- Initial version.
