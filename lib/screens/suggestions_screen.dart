import 'package:flutter/material.dart';
import '../database/db_helper.dart';
import '../services/ai_service.dart';
import '../services/user_profile_service.dart';
import '../models/food.dart';

class SuggestionsScreen extends StatefulWidget {
  final String userId;
  const SuggestionsScreen({super.key, required this.userId});

  @override
  State<SuggestionsScreen> createState() => _SuggestionsScreenState();
}

class _SuggestionsScreenState extends State<SuggestionsScreen> {
  final DatabaseHelper _dbHelper = DatabaseHelper();
  List<String> suggestions = [];
  bool isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadSuggestions();
  }

  Future<void> _loadSuggestions() async {
    setState(() {
      isLoading = true;
    });

    try {
      List<Food> foods = await _dbHelper.getFoodsForUser(widget.userId);
      final user = await UserProfileService.instance.getProfile(widget.userId);
      
      List<String> newSuggestions = await AIService.getMealSuggestions(foods, user);

      setState(() {
        suggestions = newSuggestions;
        isLoading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          suggestions = ['Öneriler yüklenirken bir hata oluştu: $e'];
          isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Yemek Önerileri'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadSuggestions,
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : suggestions.isEmpty
          ? const Center(
              child: Text('Öneri yüklenemedi. Lütfen tekrar deneyin.'),
            )
          : ListView.builder(
              itemCount: suggestions.length,
              itemBuilder: (context, index) {
                return ListTile(
                  title: Text(suggestions[index]),
                  trailing: const Icon(Icons.arrow_forward),
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Seçildi: ${suggestions[index]}')),
                    );
                  },
                );
              },
            ),
    );
  }
}
