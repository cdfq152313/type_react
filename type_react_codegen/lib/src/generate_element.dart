import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer/dart/element/type.dart';

const _excludeFieldsSet = {'r', 'factoryProxy', 'hashCode', 'runtimeType'};

abstract class GenerateElement {
  String get superType;

  void generate(StringBuffer buffer, ClassElement element);

  static final list = [
    GenerateProps(),
    GenerateState(),
    GenerateStateComponent(),
    GenerateComponent(),
  ];
}

/// Whether [variable] is a real instance field (explicitly declared, or declared by a primary constructor parameter),
/// as opposed to one induced by an explicit getter/setter.
bool _isDeclaredField(PropertyInducingElement variable) {
  if (variable.isStatic) return false;
  if (variable.isOriginDeclaration) return true;
  return variable is FieldElement && variable.isOriginDeclaringFormalParameter;
}

List<PropertyInducingElement> _collectFields(ClassElement element) {
  final fieldMap = <String, PropertyInducingElement>{};
  for (final accessor in element.inheritedConcreteMembers.values.whereType<PropertyAccessorElement>()) {
    final variable = accessor.variable;
    if (_isDeclaredField(variable)) {
      fieldMap[variable.displayName] = variable;
    }
  }
  for (final field in element.fields) {
    if (_isDeclaredField(field)) {
      fieldMap[field.displayName] = field;
    }
  }
  return fieldMap.values.toList();
}

String _toMapEntry(PropertyInducingElement field) {
  final name = field.displayName;
  final isNullableOrDynamic = field.type.nullabilitySuffix == NullabilitySuffix.question || field.type is DynamicType;
  if (isNullableOrDynamic) {
    return "if (p.$name != null) '$name': p.$name";
  }
  return "'$name': p.$name";
}

String _typedGetter(PropertyInducingElement field, String mapName) {
  final typeStr = field.type.getDisplayString();
  final name = field.displayName;
  if (field.type is DynamicType) {
    return "@override $typeStr get $name => $mapName['$name'];";
  }
  return "@override $typeStr get $name => $mapName['$name'] as $typeStr;";
}

String _defaultMapExpr(ClassElement element) {
  final ctor = element.unnamedConstructor;
  final canCallDefaultCtor = ctor != null && ctor.formalParameters.every((p) => !p.isRequired);
  if (canCallDefaultCtor) {
    return '${element.displayName}().toMap()';
  }
  return '<String, dynamic>{}';
}

class GenerateProps extends GenerateElement {
  @override
  String get superType => 'TypedProps';

  static String registerName(String name) => '_\$${name}Register';

  static String jsPropsName(String name) => '_\$${name}TypedProps';

  static String defaultPropsName(String name) => '_\$default${name}Props';

  @override
  void generate(StringBuffer buffer, ClassElement element) {
    const excludeToMap = {..._excludeFieldsSet, 'children'};
    const excludeToTypedProps = {..._excludeFieldsSet, 'key', 'ref'};
    final fields = _collectFields(element);

    buffer.writeln('/// Convert props to ReactElement.');
    final propsMixinName = '_\$${element.displayName}';
    final propsRegisterName = registerName(element.displayName);
    buffer.writeln('''
    mixin $propsMixinName on TypedProps {
      @override
      ReactDartComponentFactoryProxy2<Component2> get factoryProxy => $propsRegisterName;

      @override
      Map toMap() {
        final p = this as ${element.displayName};
        return {
          ${fields.where((field) => !excludeToMap.contains(field.displayName)).map(_toMapEntry).join(',')}
        };
      }
    }
    ''');

    buffer.writeln('/// Convert props to typed props');
    final propsClassName = jsPropsName(element.displayName);
    buffer.writeln('''
    class $propsClassName with ComponentProps implements ${element.displayName} {
      $propsClassName(this.props);
      final Map props;

      ${fields.where((field) => !excludeToTypedProps.contains(field.displayName)).map((field) => _typedGetter(field, 'props')).join('\n\n')}
    }
    ''');

    final defaultPropsGetterName = defaultPropsName(element.displayName);
    buffer.writeln('Map get $defaultPropsGetterName => ${_defaultMapExpr(element)};');
  }
}

class GenerateState extends GenerateElement {
  @override
  String get superType => 'TypedState';

  static String jsStateName(String name) => '_\$${name}TypedState';

  static String initStateName(String name) => '_\$init$name';

  @override
  void generate(StringBuffer buffer, ClassElement element) {
    final stateMixinName = '_\$${element.displayName}';
    final fields = _collectFields(element).where((e) => !_excludeFieldsSet.contains(e.displayName)).toList();

    buffer.writeln('/// State mixin');
    buffer.writeln('''
    mixin $stateMixinName on TypedState {
      @override
      Map toMap() {
        final p = this as ${element.displayName};
        return {
          ${fields.map(_toMapEntry).join(',')}
        };
      }
    }
    ''');

    buffer.writeln('/// Convert state to typed state');
    final stateClassName = jsStateName(element.displayName);
    buffer.writeln('''
    class $stateClassName with ComponentState implements ${element.displayName} {
      $stateClassName(this.state);
      final Map state;

      ${fields.map((field) => _typedGetter(field, 'state')).join('\n\n')}
    }
    ''');

    final initStateGetterName = initStateName(element.displayName);
    buffer.writeln('Map get $initStateGetterName => ${_defaultMapExpr(element)};');
  }
}

class GenerateComponent extends GenerateElement {
  @override
  String get superType => 'TypedComponent';

  @override
  void generate(StringBuffer buffer, ClassElement element) {
    final superComponent = element.allSupertypes.firstWhere((type) => type.element.name == superType);
    final componentMixinName = '_\$${element.displayName}';
    final propsElement = getPropsElement(superComponent);
    final stateElement = getStateElement(superComponent);

    buffer.writeln('/// Register component');
    final widgetName = propsElement.getDisplayString();
    final registerName = GenerateProps.registerName(widgetName);
    buffer.writeln("final $registerName = registerComponent2(() => ${element.displayName}())..reactClass.displayName = '$widgetName';");

    buffer.writeln('/// Component mixin');
    buffer.writeln('''
    ${mixinDeclaration(componentMixinName, propsElement, stateElement)} {
      @override
      $widgetName typedPropsFactory(Map props) => ${GenerateProps.jsPropsName(widgetName)}(props);

      @override
      Map get defaultProps => ${GenerateProps.defaultPropsName(widgetName)};

      ${extraContent(stateElement)}
    }
    ''');
  }

  DartType getPropsElement(InterfaceType superComponent) => superComponent.typeArguments.first;

  DartType? getStateElement(InterfaceType superComponent) => null;

  String mixinDeclaration(String componentMixinName, DartType propsElement, DartType? stateElement) =>
      'mixin $componentMixinName on $superType<${propsElement.getDisplayString()}>';

  String extraContent(DartType? stateElement) => '';
}

class GenerateStateComponent extends GenerateComponent {
  @override
  String get superType => 'TypedComponent2';

  @override
  String mixinDeclaration(String componentMixinName, DartType propsElement, DartType? stateElement) =>
      'mixin $componentMixinName on $superType<${propsElement.getDisplayString()}, ${stateElement!.getDisplayString()}>';

  @override
  DartType? getStateElement(InterfaceType superComponent) => superComponent.typeArguments.last;

  @override
  String extraContent(DartType? stateElement) => '''
      @override
      ${stateElement!.getDisplayString()} typedStateFactory(Map state) => ${GenerateState.jsStateName(stateElement.getDisplayString())}(state);

      @override
      Map get initialState => ${GenerateState.initStateName(stateElement.getDisplayString())};
  ''';
}
