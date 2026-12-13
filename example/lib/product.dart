import 'package:zorphy_annotation/zorphy_annotation.dart';

part 'product.zorphy.dart';

/// The example's domain entity: a product with a price.
@ZorphyEntity(principalKey: #id)
abstract class $Product {
  String get id;
  String get name;
  double get price;
}
