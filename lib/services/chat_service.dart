import '../models/chat_message.dart';
import '../models/food.dart';
import '../models/user.dart';
import 'ai_service.dart';
import '../database/db_helper.dart';

class ChatService {
  static Future<String> sendMessage(
    String message,
    String userId,
    List<Food> availableFoods,
    User? user,
  ) async {
    try {
      // Get AI response
      String response = await AIService.getChatResponse(
        message,
        availableFoods,
        user,
      );

      // Save user message
      ChatMessage userMessage = ChatMessage(
        userId: userId,
        message: message,
        response: '',
        isFromUser: true,
      );
      await DatabaseHelper().insertChatMessage(userMessage);

      // Save assistant response
      ChatMessage assistantMessage = ChatMessage(
        userId: userId,
        message: '',
        response: response,
        isFromUser: false,
      );
      await DatabaseHelper().insertChatMessage(assistantMessage);

      return response;
    } catch (e) {
      return 'Üzgünüm, şu anda yanıt veremiyorum. Lütfen daha sonra tekrar deneyin.';
    }
  }

  static Future<List<ChatMessage>> getChatHistory(
    String userId, {
    int limit = 50,
  }) async {
    try {
      return await DatabaseHelper().getChatMessagesForUser(
        userId,
        limit: limit,
      );
    } catch (e) {
      return [];
    }
  }

  static Future<void> clearChatHistory(String userId) async {
    try {
      await DatabaseHelper().deleteChatMessagesForUser(userId);
    } catch (e) {
      // Handle error silently
    }
  }
}
