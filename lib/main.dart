// Flashcard Quiz App
// Single-file Flutter app (lib/main.dart)
// Storage: SharedPreferences (JSON)
// Animations: card flip animation, smooth transitions, and animated list modal
// Dark mode option saved in SharedPreferences
// debugShowCheckedModeBanner set to false

// pubspec.yaml dependencies (add these):
//   shared_preferences: ^2.0.15

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const FlashcardApp());
}

class FlashcardApp extends StatefulWidget {
  const FlashcardApp({super.key});

  @override
  State<FlashcardApp> createState() => _FlashcardAppState();
}

class _FlashcardAppState extends State<FlashcardApp> {
  bool _isDark = false;
  static const String themeKey = 'is_dark_mode';
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _loadTheme();
  }

  Future<void> _loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    final val = prefs.getBool(themeKey) ?? false;
    setState(() {
      _isDark = val;
      _loaded = true;
    });
  }

  Future<void> _toggleTheme() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() => _isDark = !_isDark);
    await prefs.setBool(themeKey, _isDark);
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      // simple placeholder while loading prefs
      return const MaterialApp(home: Scaffold(body: Center(child: CircularProgressIndicator())), debugShowCheckedModeBanner: false);
    }

    return MaterialApp(
      title: 'Flashcard Quiz',
      debugShowCheckedModeBanner: false,
      themeMode: _isDark ? ThemeMode.dark : ThemeMode.light,
      theme: ThemeData(
        brightness: Brightness.light,
        primarySwatch: Colors.indigo,
        useMaterial3: true,
        cardTheme: CardThemeData(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), elevation: 6),
      ),
      darkTheme: ThemeData(
        brightness: Brightness.dark,
        primarySwatch: Colors.indigo,
        useMaterial3: true,
        cardTheme: CardThemeData(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), elevation: 6),
      ),
      home: FlashcardHome(onToggleTheme: _toggleTheme, isDark: _isDark),
    );
  }
}

class Flashcard {
  int id;
  String question;
  String answer;

  Flashcard({required this.id, required this.question, required this.answer});

  factory Flashcard.fromJson(Map<String, dynamic> json) => Flashcard(
    id: json['id'] as int,
    question: json['question'] as String,
    answer: json['answer'] as String,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'question': question,
    'answer': answer,
  };
}

class FlashcardHome extends StatefulWidget {
  final VoidCallback onToggleTheme;
  final bool isDark;
  const FlashcardHome({required this.onToggleTheme, required this.isDark, super.key});

  @override
  State<FlashcardHome> createState() => _FlashcardHomeState();
}

class _FlashcardHomeState extends State<FlashcardHome> with SingleTickerProviderStateMixin {
  final List<Flashcard> _cards = [];
  int _currentIndex = 0;
  bool _showAnswer = false;
  bool _isLoading = true;

  static const String storageKey = 'flashcards_v1';

  // Animation controller for flip animation
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 400));
    _loadCards();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadCards() async {
    setState(() => _isLoading = true);
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(storageKey);
    if (raw != null) {
      try {
        final List<dynamic> data = jsonDecode(raw) as List<dynamic>;
        _cards.clear();
        _cards.addAll(data.map((e) => Flashcard.fromJson(e as Map<String, dynamic>)));
      } catch (_) {
        _cards.clear();
      }
    } else {
      // seed sample cards on first run
      _cards.clear();
      _cards.addAll([
        Flashcard(id: DateTime.now().millisecondsSinceEpoch, question: 'What is Flutter?', answer: 'A UI toolkit by Google for building natively compiled applications.'),
        Flashcard(id: DateTime.now().millisecondsSinceEpoch + 1, question: 'Stateful vs Stateless widget?', answer: 'Stateful widgets maintain state that can change; Stateless cannot.'),
      ]);
      await prefs.setString(storageKey, jsonEncode(_cards.map((c) => c.toJson()).toList()));
    }

    setState(() {
      _isLoading = false;
      _currentIndex = _cards.isNotEmpty ? 0 : -1;
      _showAnswer = false;
    });
  }

  Future<void> _saveCards() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = jsonEncode(_cards.map((c) => c.toJson()).toList());
    await prefs.setString(storageKey, raw);
  }

  void _nextCard() {
    if (_cards.isEmpty) return;
    setState(() {
      _currentIndex = (_currentIndex + 1) % _cards.length;
      _showAnswer = false;
    });
    _controller.reset();
  }

  void _previousCard() {
    if (_cards.isEmpty) return;
    setState(() {
      _currentIndex = (_currentIndex - 1) < 0 ? _cards.length - 1 : _currentIndex - 1;
      _showAnswer = false;
    });
    _controller.reset();
  }

  Future<void> _addOrEditCard({Flashcard? existing}) async {
    final isEdit = existing != null;
    final questionController = TextEditingController(text: existing?.question ?? '');
    final answerController = TextEditingController(text: existing?.answer ?? '');

    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(isEdit ? 'Edit Flashcard' : 'Add Flashcard'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: questionController,
                maxLines: null,
                decoration: const InputDecoration(labelText: 'Question'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: answerController,
                maxLines: null,
                decoration: const InputDecoration(labelText: 'Answer'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final q = questionController.text.trim();
              final a = answerController.text.trim();
              if (q.isEmpty || a.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Question and Answer cannot be empty')));
                return;
              }
              if (isEdit) {
                existing!.question = q;
                existing.answer = a;
              } else {
                final newCard = Flashcard(id: DateTime.now().millisecondsSinceEpoch, question: q, answer: a);
                _cards.add(newCard);
                _currentIndex = _cards.length - 1;
              }
              await _saveCards();
              setState(() {});
              Navigator.of(context).pop(true);
            },
            child: Text(isEdit ? 'Save' : 'Add'),
          ),
        ],
      ),
    );

    if (result == true) {
      setState(() {});
    }
  }

  Future<void> _deleteCurrentCard() async {
    if (_cards.isEmpty || _currentIndex < 0) return;
    final card = _cards[_currentIndex];
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete Flashcard'),
        content: Text('Are you sure you want to delete this flashcard?\n\n"${card.question}"'),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.of(c).pop(true), child: const Text('Delete')),
        ],
      ),
    );

    if (confirmed == true) {
      setState(() {
        _cards.removeAt(_currentIndex);
        if (_cards.isEmpty) {
          _currentIndex = -1;
        } else if (_currentIndex >= _cards.length) {
          _currentIndex = _cards.length - 1;
        }
        _showAnswer = false;
      });
      await _saveCards();
    }
  }

  Future<void> _resetAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Reset All Flashcards'),
        content: const Text('This will delete all flashcards and restore the sample cards. Continue?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.of(c).pop(true), child: const Text('Reset')),
        ],
      ),
    );

    if (confirmed == true) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(storageKey);
      await _loadCards();
    }
  }

  Widget _buildFlipCard(Flashcard card) {
    // We'll use AnimatedBuilder and RotationY transform for flip effect
    return GestureDetector(
      onTap: () async {
        if (_showAnswer) {
          setState(() => _showAnswer = false);
          await _controller.reverse();
        } else {
          setState(() => _showAnswer = true);
          await _controller.forward();
        }
      },
      child: Center(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            final angle = _controller.value * 3.1415926535897932; // 0..pi
            final isFront = _controller.value < 0.5;
            final displayText = isFront ? card.question : card.answer;
            final transform = Matrix4.identity()
              ..setEntry(3, 2, 0.001)
              ..rotateY(angle);

            return Transform(
              transform: transform,
              alignment: Alignment.center,
              child: Card(
                elevation: 8,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: Container(
                  width: MediaQuery.of(context).size.width * 0.86,
                  height: 380,
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('${_currentIndex + 1} / ${_cards.length}', style: const TextStyle(fontWeight: FontWeight.w600)),
                          IconButton(
                            onPressed: () async {
                              await _addOrEditCard(existing: card);
                            },
                            icon: const Icon(Icons.edit),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Expanded(
                        child: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(displayText, textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, height: 1.4)),
                              const SizedBox(height: 18),
                              ElevatedButton(onPressed: () async {
                                if (_showAnswer) {
                                  setState(() => _showAnswer = false);
                                  await _controller.reverse();
                                } else {
                                  setState(() => _showAnswer = true);
                                  await _controller.forward();
                                }
                              }, child: Text(_showAnswer ? 'Show Question' : 'Show Answer')),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          IconButton(onPressed: _previousCard, icon: const Icon(Icons.arrow_back)),
                          IconButton(onPressed: _deleteCurrentCard, icon: const Icon(Icons.delete, color: Colors.red)),
                          IconButton(onPressed: _nextCard, icon: const Icon(Icons.arrow_forward)),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _showAllCardsSheet() async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (c) => AnimatedPadding(
        padding: MediaQuery.of(context).viewInsets,
        duration: const Duration(milliseconds: 250),
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.6,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('All Flashcards', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    TextButton(onPressed: () => Navigator.of(c).pop(), child: const Text('Close')),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: _cards.isEmpty
                    ? const Center(child: Text('No cards'))
                    : ListView.separated(
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemCount: _cards.length,
                  itemBuilder: (context, index) {
                    final citem = _cards[index];
                    return ListTile(
                      title: Text(citem.question, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(citem.answer, maxLines: 1, overflow: TextOverflow.ellipsis),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit, size: 20),
                            onPressed: () async {
                              Navigator.of(context).pop();
                              await _addOrEditCard(existing: citem);
                            },
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete, size: 20, color: Colors.red),
                            onPressed: () async {
                              Navigator.of(context).pop();
                              setState(() {
                                _currentIndex = index;
                              });
                              await _deleteCurrentCard();
                            },
                          ),
                        ],
                      ),
                      onTap: () {
                        Navigator.of(context).pop();
                        setState(() {
                          _currentIndex = index;
                          _showAnswer = false;
                        });
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    if (_cards.isEmpty || _currentIndex < 0) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('No flashcards yet', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
              const SizedBox(height: 12),
              const Text('Tap the + button to add your first flashcard.'),
              const SizedBox(height: 18),
              ElevatedButton.icon(onPressed: () => _addOrEditCard(), icon: const Icon(Icons.add), label: const Text('Add Card')),
            ],
          ),
        ),
      );
    }

    final card = _cards[_currentIndex];

    return Column(
      children: [
        const SizedBox(height: 18),
        Expanded(child: _buildFlipCard(card)),
        const SizedBox(height: 18),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Flashcard Quiz'),
        actions: [
          // Theme toggle
          IconButton(
            onPressed: widget.onToggleTheme,
            icon: Icon(widget.isDark ? Icons.wb_sunny_outlined : Icons.dark_mode_outlined),
            tooltip: widget.isDark ? 'Switch to Light' : 'Switch to Dark',
          ),
          IconButton(onPressed: _resetAll, icon: const Icon(Icons.refresh), tooltip: 'Reset to sample'),
          IconButton(onPressed: _showAllCardsSheet, icon: const Icon(Icons.list), tooltip: 'All cards'),
        ],
      ),
      body: _buildBody(),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _addOrEditCard(),
        tooltip: 'Add card',
        child: const Icon(Icons.add),
      ),
    );
  }
}
