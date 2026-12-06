import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../features/settings/view_models/preferences_view_model.dart';

/// Supported UI languages for Apsara Agentic Desktop.
enum AppLocale {
  en('en', 'English', 'EN'),
  km('km', 'ភាសាខ្មែរ', 'ខ្មែរ');

  const AppLocale(this.code, this.label, this.shortLabel);
  final String code;
  final String label;
  final String shortLabel;

  static AppLocale fromCode(String? raw) =>
      AppLocale.values.firstWhere((e) => e.code == raw, orElse: () => AppLocale.en);
}

/// Lightweight, zero-overhead bilingual string catalog for English & Khmer (`ភាសាខ្មែរ`).
class AppStrings {
  const AppStrings._(this.locale);

  final AppLocale locale;
  bool get isKhmer => locale == AppLocale.km;

  static const en = AppStrings._(AppLocale.en);
  static const km = AppStrings._(AppLocale.km);

  static AppStrings of(BuildContext context) {
    final locale = context.select<PreferencesViewModel, AppLocale>((p) => p.locale);
    return locale == AppLocale.km ? km : en;
  }

  static AppStrings forLocale(AppLocale locale) => locale == AppLocale.km ? km : en;

  // ── Sidebar & Navigation ──────────────────────────────────────────────────
  String get newChat => isKhmer ? 'ការជជែកថ្មី' : 'New chat';
  String get search => isKhmer ? 'ស្វែងរក' : 'Search';
  String get browser => isKhmer ? 'កម្មវិធីរុករក' : 'Browser';
  String get projects => isKhmer ? 'គម្រោង' : 'Projects';
  String get pluginsAndSkills => isKhmer ? 'កម្មវិធីបន្ថែម និងជំនាញ' : 'Plugins & Skills';
  String get automations => isKhmer ? 'ស្វ័យប្រវត្តិកម្ម' : 'Automations';
  String get remotePhone => isKhmer ? 'ទូរស័ព្ទពីចម្ងាយ' : 'Remote Phone';
  String get settings => isKhmer ? 'ការកំណត់' : 'Settings';
  String get starred => isKhmer ? 'បានដាក់ផ្កាយ' : 'Starred';
  String get recents => isKhmer ? 'ថ្មីៗ' : 'Recents';

  // ── Home Greetings & Modes ────────────────────────────────────────────────
  String greetingForHour(int hour, String name) {
    final prefix = isKhmer
        ? (hour < 12
            ? 'អរុណសួស្តី'
            : hour < 18
                ? 'ទិវាសួស្តី'
                : 'សាយ័ណ្ហសួស្តី')
        : (hour < 12
            ? 'Good morning'
            : hour < 18
                ? 'Good afternoon'
                : 'Good evening');
    final clean = name.trim();
    return clean.isEmpty ? prefix : '$prefix, $clean';
  }

  String get composerHintChat => isKhmer ? 'តើខ្ញុំអាចជួយអ្វីអ្នកថ្ងៃនេះ?' : 'How can I help you today?';
  String composerHintWorkspace(String folder) =>
      isKhmer ? 'តើខ្ញុំអាចជួយអ្វីអ្នកជាមួយ $folder?' : 'How can I help you with $folder?';
  String get composerHintPlan => isKhmer
      ? 'តើមុខងារ ឬការកែលម្អណាដែលយើងគួររៀបចំផែនការជាជំហានៗ?'
      : 'What feature or refactor should we plan step-by-step?';
  String get composerHintAgent => isKhmer
      ? 'ពិពណ៌នាអំពីកិច្ចការសរសេរកូដស្វ័យប្រវត្តិដែលត្រូវអនុវត្ត និងផ្ទៀងផ្ទាត់…'
      : 'Describe an autonomous multi-file task to execute and verify…';
  String get replyHint => isKhmer ? 'ឆ្លើយតបទៅ Apsara…' : 'Reply to Apsara…';
  String get safetyDisclaimer => isKhmer
      ? 'Apsara ពិនិត្យការអនុញ្ញាតជានិច្ចមុនពេលកែប្រែឯកសារ។'
      : 'Apsara checks permissions before mutating files.';

  // ── Status Bar & Engine ───────────────────────────────────────────────────
  String get previewEngine => isKhmer ? 'ម៉ាស៊ីនសាកល្បង' : 'Preview Engine';
  String get liveCliEngine => isKhmer ? 'ម៉ាស៊ីន CLI ផ្ទាល់' : 'apsara serve';
  String get connecting => isKhmer ? 'កំពុងភ្ជាប់…' : 'Connecting…';
  String get engineOffline => isKhmer ? 'ម៉ាស៊ីនមិនដំណើរការ' : 'Engine offline';
  String get standby => isKhmer ? 'រង់ចាំ' : 'Standby';
  String get approvalNeeded => isKhmer ? 'ត្រូវការការអនុញ្ញាត' : 'Approval needed';
  String get agentActive => isKhmer ? 'ភ្នាក់ងារកំពុងដំណើរការ' : 'Agent active';
  String get runningInChat => isKhmer ? 'កំពុងដំណើរការក្នុងការជជែក' : 'Running in Chat';

  // ── Settings & Language ───────────────────────────────────────────────────
  String get languageLabel => isKhmer ? 'ភាសាចំណុចប្រទាក់' : 'Interface language';
  String get languageSubtitle => isKhmer
      ? 'ប្តូររវាងភាសាអង់គ្លេស និងភាសាខ្មែរភ្លាមៗ'
      : 'Switch between English and Khmer (ភាសាខ្មែរ) instantly';
  String get runtimeEngineLabel => isKhmer ? 'របៀបដំណើរការម៉ាស៊ីន' : 'Engine runtime mode';
  String get previewModeLabel => isKhmer ? 'សាកល្បង (Preview)' : 'Preview (Mock)';
  String get liveModeLabel => isKhmer ? 'CLI ផ្ទាល់ (apsara serve)' : 'Live CLI (apsara serve)';

  // ── Git Changes & Commit ──────────────────────────────────────────────────
  String get commitPlaceholder => isKhmer ? 'សារ Commit (ឧ. feat: កែលម្អ UI)…' : 'Commit message (e.g. feat: refine UI)…';
  String get stageAllAndCommit => isKhmer ? 'Commit ទាំងអស់' : 'Commit all';
  String get workingTreeClean => isKhmer ? 'គ្មានការកែប្រែថ្មីទេ' : 'Working tree clean';
}

extension AppStringsContextX on BuildContext {
  AppStrings get l10n => AppStrings.of(this);
}
