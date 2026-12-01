import 'models.dart';

class Volume implements Unit {
  const Volume({required this.id, required this.name, required this.rate});

  @override
  final String id, name;
  @override
  final double rate;
  @override
  String? get symbol => null;

  static const _cubicInch = 0.000016387064;
  static const _usGallonRate = 1 / (231 * _cubicInch);
  static const _usBushelRate = 1 / (2150.42 * _cubicInch);

  static const volumeList = [
    Volume(id: 'cl', name: 'Centilitre', rate: 100000.0),
    Volume(id: 'cm3', name: 'Cubic centimetre', rate: 1000000.0),
    Volume(id: 'dm3', name: 'Cubic decimeter', rate: 1000.0),
    Volume(id: 'dl', name: 'Decilitre', rate: 10000.0),
    Volume(id: 'ft3', name: 'Cubic foot', rate: 35.3147248),
    Volume(id: 'gal', name: 'Gallon', rate: _usGallonRate),
    Volume(id: 'hl', name: 'Hectolitre', rate: 10.0),
    Volume(id: 'in3', name: 'Cubic inch', rate: 61023.8445022),
    Volume(id: 'l', name: 'Litre', rate: 1000.0),
    Volume(id: 'm3', name: 'Cubic metre', rate: 1.0),
    Volume(id: 'ml', name: 'Millilitre', rate: 1000000.0),
    Volume(id: 'mm3', name: 'Cubic millimetre', rate: 1000000000.0),
    Volume(id: 'yd3', name: 'Cubic yard', rate: 1.3079528),
    // Preferences store indices, so new units go after the existing entries.
    Volume(id: 'tsp', name: 'US Teaspoon', rate: _usGallonRate * 768),
    Volume(id: 'tbsp', name: 'US Tablespoon', rate: _usGallonRate * 256),
    Volume(id: 'cup', name: 'US Cup', rate: _usGallonRate * 16),
    Volume(id: 'pt', name: 'US Pint', rate: _usGallonRate * 8),
    Volume(id: 'qt', name: 'US Quart', rate: _usGallonRate * 4),
    Volume(id: 'fl oz', name: 'US Fluid Ounce', rate: _usGallonRate * 128),
    Volume(id: 'pk', name: 'US Peck', rate: _usBushelRate * 4),
    Volume(id: 'bu', name: 'US Bushel', rate: _usBushelRate),
  ];
}
