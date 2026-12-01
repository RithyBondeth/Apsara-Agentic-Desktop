import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../../platform/view_models/platform_view_model.dart';

/// Opens the full-page Settings, Profile & Code Theme Studio (`⌘,`).
void openSettingsPage(BuildContext context, {int tab = 0}) {
  context.read<PlatformViewModel>().openSettings(tab: tab);
}
