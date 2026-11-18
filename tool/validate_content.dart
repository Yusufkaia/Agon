// Validates bundled game content. Run before every content commit:
//   dart run tool/validate_content.dart
// Exit code 1 when there are errors (warnings don't fail).
import 'dart:io';

import 'content_validator.dart';

void main() {
  final report = validateContentDir(Directory.current.path);
  stdout.write(report.summary());
  if (!report.ok) exitCode = 1;
}
