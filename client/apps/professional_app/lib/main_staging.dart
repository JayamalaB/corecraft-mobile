import 'package:core/core.dart';

import 'app/app.dart';
import 'bootstrap.dart';

void main() => bootstrap(AppConfig.staging, () => const ProfessionalApp());
