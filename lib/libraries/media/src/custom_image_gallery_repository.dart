import '../../../database/app_database.dart';

/// Persistence API for custom image-gallery topics and their image records.
class CustomImageGalleryRepository {
  const CustomImageGalleryRepository();

  Future<List<Map<String, dynamic>>> getTopics() async {
    final db = await AppDatabase.instance.database;
    return db.query(
      'custom_gallery_topics',
      orderBy: 'topic_name COLLATE NOCASE',
    );
  }

  Future<Map<int, int>> getTopicImageCounts() async {
    final db = await AppDatabase.instance.database;
    final rows = await db.rawQuery('''
      SELECT topic_id, COUNT(*) AS image_count
      FROM custom_gallery_images
      GROUP BY topic_id
    ''');
    return {
      for (final row in rows)
        row['topic_id'] as int: row['image_count'] as int,
    };
  }

  Future<List<Map<String, dynamic>>> getImagesForTopic(int topicId) async {
    final db = await AppDatabase.instance.database;
    return db.query(
      'custom_gallery_images',
      where: 'topic_id = ?',
      whereArgs: [topicId],
      orderBy: 'image_order ASC, image_id DESC',
    );
  }

  Future<bool> topicNameExists(String name) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query(
      'custom_gallery_topics',
      where: 'topic_name = ? COLLATE NOCASE',
      whereArgs: [name],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<int> createTopic(String name) async {
    final db = await AppDatabase.instance.database;
    return db.insert('custom_gallery_topics', {
      'topic_name': name,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<int> addImage({
    required int topicId,
    required String imagePath,
  }) async {
    final db = await AppDatabase.instance.database;
    return db.insert('custom_gallery_images', {
      'topic_id': topicId,
      'image_path': imagePath,
      'image_order': 0,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> deleteImage(int imageId) async {
    final db = await AppDatabase.instance.database;
    await db.delete(
      'custom_gallery_images',
      where: 'image_id = ?',
      whereArgs: [imageId],
    );
  }

  /// Adds a trade image to the dedicated gallery topic without duplicates.
  Future<void> saveTradeImage(String imagePath) async {
    final db = await AppDatabase.instance.database;
    const topicName = 'تصاویر معاملات';
    final existingTopics = await db.query(
      'custom_gallery_topics',
      where: 'topic_name = ?',
      whereArgs: [topicName],
      limit: 1,
    );
    final topicId = existingTopics.isNotEmpty
        ? (existingTopics.first['topic_id'] as num).toInt()
        : await db.insert('custom_gallery_topics', {
            'topic_name': topicName,
            'created_at': DateTime.now().toIso8601String(),
          });
    final duplicates = await db.query(
      'custom_gallery_images',
      where: 'topic_id = ? AND image_path = ?',
      whereArgs: [topicId, imagePath],
      limit: 1,
    );
    if (duplicates.isEmpty) {
      await db.insert('custom_gallery_images', {
        'topic_id': topicId,
        'image_path': imagePath,
        'image_order': 0,
        'created_at': DateTime.now().toIso8601String(),
      });
    }
  }

  /// Removes gallery records that reference a trade image path.
  Future<void> deleteImagesByPath(String imagePath) async {
    final db = await AppDatabase.instance.database;
    await db.delete(
      'custom_gallery_images',
      where: 'image_path = ?',
      whereArgs: [imagePath],
    );
  }

  /// Deletes a topic and returns the image paths so the caller can remove
  /// the corresponding files from local storage.
  Future<List<String>> deleteTopic(int topicId) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query(
      'custom_gallery_images',
      columns: ['image_path'],
      where: 'topic_id = ?',
      whereArgs: [topicId],
    );
    await db.delete(
      'custom_gallery_topics',
      where: 'topic_id = ?',
      whereArgs: [topicId],
    );
    return rows
        .map((row) => row['image_path']?.toString() ?? '')
        .where((path) => path.isNotEmpty)
        .toList();
  }
}
