/// Re-export shim for backward compatibility.
///
/// [AppTheme] now lives in ui/theme/app_theme.dart.  This file keeps the
/// old import path working so that existing imports don't need to change.
///
/// Architecture position: core layer — imported by app.dart.
library;

export '../ui/theme/app_theme.dart';
