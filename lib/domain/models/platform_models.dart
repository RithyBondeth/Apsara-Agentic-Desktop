enum NavSection { chat, browser, projects, plugins, automations, remote, settings }

enum AgentExecutionMode {
  chat('Chat', 'Conversational coding with tool approvals'),
  plan('Plan', 'Reads the project and drafts a plan. Cannot change files or run commands'),
  agent('Agent', 'Autonomous multi-step execution in workspace');

  const AgentExecutionMode(this.label, this.description);
  final String label;
  final String description;
}

enum PluginCategory { all, devTools, cloud, design, productivity, mcp }

class PluginEntry {
  const PluginEntry({
    required this.id,
    required this.name,
    required this.author,
    required this.category,
    required this.description,
    required this.tools,
    required this.iconGlyph,
    this.installed = false,
    this.enabled = true,
    this.official = true,
  });

  final String id;
  final String name;
  final String author;
  final PluginCategory category;
  final String description;
  final List<String> tools;
  final String iconGlyph;
  final bool installed;
  final bool enabled;
  final bool official;

  PluginEntry copyWith({bool? installed, bool? enabled}) => PluginEntry(
        id: id,
        name: name,
        author: author,
        category: category,
        description: description,
        tools: tools,
        iconGlyph: iconGlyph,
        installed: installed ?? this.installed,
        enabled: enabled ?? this.enabled,
        official: official,
      );
}

class SkillEntry {
  const SkillEntry({
    required this.id,
    required this.name,
    required this.slashCommand,
    required this.description,
    this.enabled = true,
  });

  final String id;
  final String name;
  final String slashCommand;
  final String description;
  final bool enabled;

  SkillEntry copyWith({bool? enabled}) => SkillEntry(
        id: id,
        name: name,
        slashCommand: slashCommand,
        description: description,
        enabled: enabled ?? this.enabled,
      );
}

class PairedDevice {
  const PairedDevice({
    required this.id,
    required this.name,
    required this.platform,
    required this.location,
    required this.lastActive,
    this.pushApprovals = true,
    this.online = true,
  });

  final String id;
  final String name;
  final String platform;
  final String location;
  final String lastActive;
  final bool pushApprovals;
  final bool online;

  PairedDevice copyWith({bool? pushApprovals, bool? online}) => PairedDevice(
        id: id,
        name: name,
        platform: platform,
        location: location,
        lastActive: lastActive,
        pushApprovals: pushApprovals ?? this.pushApprovals,
        online: online ?? this.online,
      );
}

class AutomationJob {
  const AutomationJob({
    required this.id,
    required this.title,
    required this.schedule,
    required this.workspaceName,
    required this.prompt,
    required this.lastRun,
    this.enabled = true,
  });

  final String id;
  final String title;
  final String schedule;
  final String workspaceName;
  final String prompt;
  final String lastRun;
  final bool enabled;

  AutomationJob copyWith({bool? enabled, String? lastRun}) => AutomationJob(
        id: id,
        title: title,
        schedule: schedule,
        workspaceName: workspaceName,
        prompt: prompt,
        lastRun: lastRun ?? this.lastRun,
        enabled: enabled ?? this.enabled,
      );
}

enum PlanStepStatus { pending, inProgress, completed }

class PlanStepItem {
  const PlanStepItem({required this.title, required this.status});

  final String title;
  final PlanStepStatus status;

  PlanStepItem copyWith({PlanStepStatus? status}) =>
      PlanStepItem(title: title, status: status ?? this.status);
}
