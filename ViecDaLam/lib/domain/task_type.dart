enum TaskType {
  oncePerDay('once_per_day', '1 lần mỗi ngày'),
  repeating('repeating', 'Lặp lại');

  const TaskType(this.code, this.label);

  /// Giá trị lưu trong DB và file sao lưu.
  final String code;
  final String label;

  static TaskType fromCode(String code) =>
      values.firstWhere((t) => t.code == code, orElse: () => repeating);
}
