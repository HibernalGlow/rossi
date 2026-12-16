import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Gives an embedded Rossi reader its own Riverpod scope.
///
/// The reader is mounted in the host app's widget tree, outside Rossi's app
/// root. Consumer-based reader settings therefore need a scope at this edge.
class EmbeddedRossiRiverpodScope extends StatelessWidget {
  const EmbeddedRossiRiverpodScope({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ProviderScope(child: child);
}
