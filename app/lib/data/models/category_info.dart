/// Model representing one category row for the Categories grid.
///
/// Combines the [category] table (id, key, icon) with the display name
/// from [category_name] for the requested UI language.
///
/// Architecture position: data/models layer — returned by [CategoryRepository]
/// and consumed by the categories feature widgets.
library;

import 'package:flutter/foundation.dart';

/// Immutable representation of one entry in the category grid.
@immutable
class CategoryInfo {
  /// Creates a category info record.
  ///
  /// [id] is the base.db primary key.
  /// [key] is the stable identifier (e.g. 'body', 'food').
  /// [icon] is a Material icon name string (e.g. 'accessibility').
  /// [name] is the localised display name for the requested UI language.
  const CategoryInfo({
    required this.id,
    required this.key,
    required this.icon,
    required this.name,
  });

  /// Primary key from the base.db [category] table.
  final int id;

  /// Stable string identifier (e.g. 'body', 'travel').
  final String key;

  /// Material icon name string from the [category] table.
  final String icon;

  /// Localised display name in the requested UI language.
  final String name;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CategoryInfo &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          key == other.key &&
          icon == other.icon &&
          name == other.name;

  @override
  int get hashCode => Object.hash(id, key, icon, name);

  @override
  String toString() => 'CategoryInfo(id: $id, key: $key, name: $name)';
}
