/// A day's activity, synced from the device's health data to the backend.
class Activity {
  int steps;
  Activity({required this.steps});

  Map<String, dynamic> toJson() => {'steps': steps};

  factory Activity.fromJson(Map<String, dynamic> json) =>
      Activity(steps: json['steps'] as int);
}
