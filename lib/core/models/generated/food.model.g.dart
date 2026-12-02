// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../food.model.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class MacroNutrientsAdapter extends TypeAdapter<MacroNutrients> {
  @override
  final int typeId = 1;

  @override
  MacroNutrients read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return MacroNutrients(
      fields[0] as double,
      fields[2] as double,
      fields[1] as double,
      fields[3] as double,
      fields[4] as double,
    );
  }

  @override
  void write(BinaryWriter writer, MacroNutrients obj) {
    writer
      ..writeByte(5)
      ..writeByte(0)
      ..write(obj.protein)
      ..writeByte(1)
      ..write(obj.fat)
      ..writeByte(2)
      ..write(obj.carbohydrate)
      ..writeByte(3)
      ..write(obj.fiber)
      ..writeByte(4)
      ..write(obj.calories);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MacroNutrientsAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
