/// Suggested conversation topic/scenario from GET /api/topics.
class TopicItem {
  const TopicItem({
    required this.id,
    required this.title,
    required this.description,
  });

  final String id;
  final String title;
  final String description;

  factory TopicItem.fromJson(Map<String, dynamic> json) {
    return TopicItem(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? json['topic']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
    );
  }
}
