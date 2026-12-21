import 'dart:async';

import 'package:analyzer/dart/element/element.dart';
import 'package:build/build.dart';
import 'package:collection/collection.dart';
import 'package:source_gen/source_gen.dart';
import 'package:type_react_codegen/src/generate_element.dart';

class TypeReactGenerator extends Generator {
  @override
  Future<String> generate(LibraryReader library, BuildStep buildStep) async {
    final buffer = StringBuffer();
    for (final element in library.allElements.whereType<ClassElement>()) {
      final generator = GenerateElement.list.firstWhereOrNull(
        (generator) => element.allSupertypes.any((type) => type.element.name == generator.superType),
      );
      generator?.generate(buffer, element);
    }
    return buffer.toString();
  }
}
