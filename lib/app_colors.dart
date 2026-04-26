import 'package:flutter/material.dart';


const fontOptions = [
  ('nunito',        'Nunito'),
  ('inter',         'Inter'),
  ('lora',          'Lora'),
  ('merriweather',  'Merriweather'),
  ('poppins',       'Poppins'),
  ('lato',          'Lato'),
  ('default',       'Default'),
  ('jetbrains',     'JetBrains Mono'),
  ('fira_code',     'Fira Code'),
  ('source_code',   'Source Code Pro'),
];

const kAccent = Color(0xFF4F46E5);
const kAccentLight = Color(0xFFEEF2FF);
const kAccentMid = Color(0xFFC7D2FE);
const kAmber = Color(0xFFF59E0B);
const kAmberLight = Color(0xFFFFFBEB);
const kSlate = Color(0xFF64748B);
const kDim = Color(0xFF94A3B8);
const kText = Color(0xFF0F172A);
const kBorder = Color(0xFFE2E8F0);
const kBg = Color(0xFFF8FAFC);
const kGreen = Color(0xFF16A34A);
const kRed = Color(0xFFDC2626);

extension AppColorsX on BuildContext {
  Color get bg => kBg;
  Color get card => Colors.white;
  Color get text => kText;
  Color get slate => kSlate;
  Color get dim => kDim;
  Color get border => kBorder;
  Color get codeBlock => const Color(0xFFF1F5F9);
}

InputDecoration fieldDecor(String label) => InputDecoration(labelText: label);
