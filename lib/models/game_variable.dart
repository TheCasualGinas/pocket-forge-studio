/// Reusable variable/flag definition used for both Global and Local (Scene/Actor/Trigger) variables.
class GameVariable {
  String name;
  int initialValue;
  bool isFlag;

  GameVariable({
    required this.name,
    this.initialValue = 0,
    this.isFlag = false,
  });

  static List<GameVariable> defaultLocalSet() => [
        GameVariable(name: 'L0', initialValue: 0, isFlag: false),
        GameVariable(name: 'L1', initialValue: 0, isFlag: false),
        GameVariable(name: 'L2', initialValue: 0, isFlag: true),
      ];

  Map<String, dynamic> toJson() => {
        'name': name,
        'initialValue': initialValue,
        'isFlag': isFlag,
      };

  factory GameVariable.fromJson(Map<String, dynamic> json) => GameVariable(
        name: json['name'] as String? ?? 'var',
        initialValue: (json['initialValue'] as num?)?.toInt() ?? 0,
        isFlag: json['isFlag'] as bool? ?? false,
      );

  GameVariable clone() => GameVariable(
        name: name,
        initialValue: initialValue,
        isFlag: isFlag,
      );
}
