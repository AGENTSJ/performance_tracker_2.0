// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../day.model.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class DayCommentsAdapter extends TypeAdapter<DayComments> {
  @override
  final int typeId = 7;

  @override
  DayComments read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return DayComments(
      macroNutrientsComments: fields[0] as GeneratedComment?,
      microNutrientsComments: fields[1] as GeneratedComment?,
      overallDietComments: fields[2] as GeneratedComment?,
    );
  }

  @override
  void write(BinaryWriter writer, DayComments obj) {
    writer
      ..writeByte(3)
      ..writeByte(0)
      ..write(obj.macroNutrientsComments)
      ..writeByte(1)
      ..write(obj.microNutrientsComments)
      ..writeByte(2)
      ..write(obj.overallDietComments);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DayCommentsAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

class GeneratedCommentAdapter extends TypeAdapter<GeneratedComment> {
  @override
  final int typeId = 8;

  @override
  GeneratedComment read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return GeneratedComment(
      comment: fields[0] as String,
      timeOfGeneration: fields[1] as DateTime,
      macrosAtGenTime: fields[2] as MacroNutrients,
    );
  }

  @override
  void write(BinaryWriter writer, GeneratedComment obj) {
    writer
      ..writeByte(3)
      ..writeByte(0)
      ..write(obj.comment)
      ..writeByte(1)
      ..write(obj.timeOfGeneration)
      ..writeByte(2)
      ..write(obj.macrosAtGenTime);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GeneratedCommentAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
