import 'package:material_ui/material_ui.dart';

import '../data/local_database.dart';
import '../theme.dart';

// The name and the colour of each type of training, the same in every screen.
extension SessionTypeLook on SessionType {
  String get label => switch (this) {
    SessionType.strength => 'Musculação',
    SessionType.cardio => 'Cardio',
    SessionType.core => 'Abdominal',
  };

  Color get color => switch (this) {
    SessionType.strength => AppColors.green,
    SessionType.cardio => AppColors.orange,
    SessionType.core => AppColors.blue,
  };
}

ButtonStyle outlinedIn(Color color) => OutlinedButton.styleFrom(
  foregroundColor: color,
  side: BorderSide(color: color),
);
