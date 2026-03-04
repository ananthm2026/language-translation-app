import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:record/record.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import '../services/api_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ApiService _apiService = ApiService();
  final AudioRecorder _audioRecorder = AudioRecorder();

  bool _isRecording = false;
  String? _audioPath;

  String _englishText = "";
  String _rewrittenText = "";
  String _targetLanguageTranslation = "";

  String _selectedTone = 'Email Formal';

  final List<String> _tones = [
    'Email Formal',
    'Email Casual',
    'Slack',
    'LinkedIn',
    'User Override'
  ];

  String _selectedTargetLanguage = 'hi-IN';
  final Map<String, String> _targetLanguages = {
    'Hindi': 'hi-IN',
    'Bengali': 'bn-IN',
    'Tamil': 'ta-IN',
    'Telugu': 'te-IN',
    'Malayalam': 'ml-IN',
    'Marathi': 'mr-IN',
    'Gujarati': 'gu-IN',
    'Kannada': 'kn-IN',
    'Punjabi': 'pa-IN',
    'Odia': 'or-IN',
  };

  final TextEditingController _englishInputController = TextEditingController();
  final TextEditingController _customToneController = TextEditingController();

  @override
  void dispose() {
    _audioRecorder.dispose();
    _englishInputController.dispose();
    _customToneController.dispose();
    super.dispose();
  }

  Future<void> _startRecording() async {
    try {
      // On web, permission_handler is not available — record handles it internally
      bool hasPermission;
      if (kIsWeb) {
        hasPermission = await _audioRecorder.hasPermission();
      } else {
        hasPermission = await Permission.microphone.request().isGranted;
      }

      if (!hasPermission) {
        _showError("Microphone permission denied.");
        return;
      }

      if (kIsWeb) {
        // Web: record without a file path (streams internally)
        await _audioRecorder.start(
          const RecordConfig(encoder: AudioEncoder.opus),
          path: '',
        );
      } else {
        final directory = await getApplicationDocumentsDirectory();
        _audioPath = '${directory.path}/recording.m4a';
        await _audioRecorder.start(
          const RecordConfig(encoder: AudioEncoder.aacLc),
          path: _audioPath!,
        );
      }

      setState(() {
        _isRecording = true;
        _englishText = "";
        _rewrittenText = "";
      });
    } catch (e) {
      _showError("Failed to start recording: $e");
    }
  }

  Future<void> _stopRecording() async {
    try {
      if (kIsWeb) {
        // On web, use stopAndGetData() to get audio bytes
        final path = await _audioRecorder.stop();
        setState(() {
          _isRecording = false;
          _audioPath = path;
        });
        if (_audioPath != null && _audioPath!.isNotEmpty) {
          await _translateAudio(_audioPath!);
        }
      } else {
        final path = await _audioRecorder.stop();
        setState(() {
          _isRecording = false;
          _audioPath = path;
        });
        if (_audioPath != null) {
          await _translateAudio(_audioPath!);
        }
      }
    } catch (e) {
      _showError("Failed to stop recording: $e");
    }
  }

  Future<void> _translateAudio(String filePath) async {
    try {
      if (!mounted) return;
      _showLoading("Translating audio...");
      String englishTranslation = await _apiService.translateAudio(filePath);
      if (!mounted) return;
      Navigator.of(context).pop();
      setState(() {
        _englishText = englishTranslation;
        _englishInputController.text = englishTranslation;
      });
      await _rewriteTone();
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context).pop();
      _showError("Audio Translation Error: $e");
    }
  }

  Future<void> _rewriteTone() async {
    if (_englishText.isEmpty) return;
    try {
      if (!mounted) return;
      _showLoading("Rewriting tone...");
      String userOverride = _selectedTone == 'User Override' ? _customToneController.text : '';
      String rewritten = await _apiService.rewriteTone(
        _englishText,
        _selectedTone,
        userOverride: userOverride.isNotEmpty ? userOverride : null,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      setState(() {
        _rewrittenText = rewritten;
      });
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context).pop();
      _showError("Tone Rewrite Error: $e");
    }
  }

  Future<void> _translateToNative() async {
    if (_englishInputController.text.isEmpty) return;
    try {
      if (!mounted) return;
      _showLoading("Translating to Native Language...");
      String nativeOutput = await _apiService.translateText(
        _englishInputController.text,
        _selectedTargetLanguage,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      setState(() {
        _targetLanguageTranslation = nativeOutput;
      });
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context).pop();
      _showError("Native Translation Error: $e");
    }
  }

  void _showLoading(String message) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        content: Row(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(width: 20),
            Text(message),
          ],
        ),
      ),
    );
  }

  void _showError(String error) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(error), backgroundColor: Colors.red),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Voice Translation App')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Section 1: Record Local Audio -> English
            _buildSectionHeader('1. Record Audio (Local to English)'),
            if (kIsWeb)
              Card(
                color: Colors.amber.shade50,
                child: const Padding(
                  padding: EdgeInsets.all(12.0),
                  child: Text(
                    '🌐 Web Mode: Click the mic button. Your browser will ask for microphone permission — please allow it.',
                    style: TextStyle(fontSize: 13),
                  ),
                ),
              ),
            const SizedBox(height: 10),
            Center(
              child: ElevatedButton(
                onPressed: _isRecording ? _stopRecording : _startRecording,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _isRecording ? Colors.red : Colors.blue,
                  padding: const EdgeInsets.all(20),
                  shape: const CircleBorder(),
                ),
                child: Icon(
                  _isRecording ? Icons.stop : Icons.mic,
                  color: Colors.white,
                  size: 32,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Center(
              child: Text(
                _isRecording ? "🔴 Recording... Tap to stop" : "Tap mic to record in local language",
              ),
            ),
            if (_englishText.isNotEmpty) ...[
              const SizedBox(height: 20),
              _buildOutputBox("Translated English:", _englishText),
            ],

            const Divider(height: 40),

            // Section 2: Tone Restyling
            _buildSectionHeader('2. Apply Tone Style'),
            DropdownButtonFormField<String>(
              initialValue: _selectedTone,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
              items: _tones.map((String value) {
                return DropdownMenuItem<String>(
                  value: value,
                  child: Text(value),
                );
              }).toList(),
              onChanged: (newValue) {
                setState(() {
                  _selectedTone = newValue!;
                });
                if (_englishText.isNotEmpty) _rewriteTone();
              },
            ),
            if (_selectedTone == 'User Override') ...[
              const SizedBox(height: 10),
              TextField(
                controller: _customToneController,
                decoration: const InputDecoration(
                  labelText: 'Describe your custom tone',
                  border: OutlineInputBorder(),
                  hintText: 'e.g. Formal but with bullet points',
                ),
              ),
              const SizedBox(height: 10),
              ElevatedButton.icon(
                onPressed: _rewriteTone,
                icon: const Icon(Icons.auto_fix_high),
                label: const Text("Apply Custom Tone"),
              ),
            ],
            if (_rewrittenText.isNotEmpty) ...[
              const SizedBox(height: 20),
              _buildOutputBox("Styled Text:", _rewrittenText),
            ],

            const Divider(height: 40),

            // Section 3: English text to Native Language
            _buildSectionHeader('3. English → Native Language'),
            const Text("Select Target Language:", style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: _selectedTargetLanguage,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
              items: _targetLanguages.entries.map((entry) {
                return DropdownMenuItem<String>(
                  value: entry.value,
                  child: Text(entry.key),
                );
              }).toList(),
              onChanged: (newValue) {
                setState(() {
                  _selectedTargetLanguage = newValue!;
                });
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _englishInputController,
              decoration: const InputDecoration(
                labelText: 'Enter English Text',
                border: OutlineInputBorder(),
                hintText: 'Type or paste English text here...',
              ),
              maxLines: 3,
            ),
            const SizedBox(height: 10),
            ElevatedButton.icon(
              onPressed: _translateToNative,
              icon: const Icon(Icons.translate),
              label: const Text('Translate to Native'),
            ),
            if (_targetLanguageTranslation.isNotEmpty) ...[
              const SizedBox(height: 20),
              _buildOutputBox("Native Translation:", _targetLanguageTranslation),
            ],

            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Text(
        title,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _buildOutputBox(String label, String content) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
        const SizedBox(height: 5),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.blue.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.blue.withValues(alpha: 0.3)),
          ),
          child: SelectableText(content, style: const TextStyle(fontSize: 16)),
        ),
      ],
    );
  }
}
