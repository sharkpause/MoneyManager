import 'package:flutter/widgets.dart';

import 'app.dart';
import 'core/di/app_dependencies.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final dependencies = AppDependencies.production();
  runApp(MoneyManagerApp(dependencies: dependencies));
}
