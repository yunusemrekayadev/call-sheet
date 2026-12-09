import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Preferences {
  const Preferences(
    this.storage, {
    this.theme = ThemeMode.system,
    this.language = 'en',
  });
  final SharedPreferencesAsync? storage;
  final ThemeMode theme;
  final String language;

  static Future<Preferences> load() async {
    final storage = SharedPreferencesAsync();
    try {
      final theme = await storage.getString('appearance');
      final language = await storage.getString('language');
      return Preferences(
        storage,
        theme:
            ThemeMode.values
                .where((value) => value.name == theme)
                .firstOrNull ??
            ThemeMode.system,
        language: language == 'tr' ? 'tr' : 'en',
      );
    } on Exception {
      return Preferences(storage);
    }
  }
}

class PreferencesCubit extends Cubit<Preferences> {
  PreferencesCubit(super.initialState);

  Future<bool> setTheme(ThemeMode theme) async {
    try {
      await state.storage?.setString('appearance', theme.name);
      if (!isClosed) {
        emit(
          Preferences(state.storage, theme: theme, language: state.language),
        );
      }
      return true;
    } on Exception {
      return false;
    }
  }

  Future<bool> setLanguage(String language) async {
    if (language != 'en' && language != 'tr') return false;
    try {
      await state.storage?.setString('language', language);
      if (!isClosed) {
        emit(
          Preferences(state.storage, theme: state.theme, language: language),
        );
      }
      return true;
    } on Exception {
      return false;
    }
  }
}
