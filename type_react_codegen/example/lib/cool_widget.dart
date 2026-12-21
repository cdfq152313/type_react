import 'package:type_react/type_react.dart';

part 'cool_widget.g.dart';

class CoolWidget extends TypedProps with _$CoolWidget {
  CoolWidget(
    this.headline, {
    this.text,
    this.counter = 9527,
    this.fStr,
    super.key,
    super.children,
  });

  final String headline;
  final String? text;
  final int counter;
  final String Function()? fStr;
}

class CoolWidgetComponent extends TypedComponent<CoolWidget> with _$CoolWidgetComponent {
  @override
  dynamic render() {
    return div(
      {},
      h1({}, tProps.headline),
      span({}, tProps.text),
      span({}, tProps.counter),
      div({}, tProps.fStr?.call() ?? 'NO FSTR'),
      div({}, (tProps.children?.isNotEmpty ?? false) ? tProps.children : 'NO Children'),
    );
  }
}
