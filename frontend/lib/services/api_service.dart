import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class ApiService {
  // Change to your machine's IP if testing on a physical device (not localhost)
  static const String baseUrl = 'http://127.0.0.1:8000/api';

  Future<String> translateAudio(String filePath) async {
    var uri = Uri.parse('$baseUrl/translate-audio');
    var request = http.MultipartRequest('POST', uri);

    if (kIsWeb) {
      // On web, filePath is a blob URL — fetch the bytes, then attach
      final response = await http.get(Uri.parse(filePath));
      if (response.statusCode != 200) {
        throw Exception('Could not read recorded audio from browser');
      }
      request.files.add(http.MultipartFile.fromBytes(
        'file',
        response.bodyBytes,
        filename: 'recording.webm',
      ));
    } else {
      request.files.add(await http.MultipartFile.fromPath('file', filePath));
    }

    var streamedResponse = await request.send();
    if (streamedResponse.statusCode == 200) {
      var responseData = await streamedResponse.stream.bytesToString();
      var json = jsonDecode(responseData);
      return json['transcript'];
    } else {
      var errorData = await streamedResponse.stream.bytesToString();
      throw Exception('Failed to translate audio: $errorData');
    }
  }

  Future<String> rewriteTone(String text, String tone, {String? userOverride}) async {
    var response = await http.post(
      Uri.parse('$baseUrl/rewrite-tone'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'text': text,
        'tone': tone,
        'user_override': userOverride,
      }),
    );

    if (response.statusCode == 200) {
      var json = jsonDecode(response.body);
      return json['rewritten_text'];
    } else {
      throw Exception('Failed to rewrite tone: ${response.body}');
    }
  }

  Future<String> translateText(String text, String targetLanguage) async {
    var response = await http.post(
      Uri.parse('$baseUrl/translate-text'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'text': text,
        'target_language': targetLanguage,
      }),
    );

    if (response.statusCode == 200) {
      var json = jsonDecode(response.body);
      return json['translated_text'];
    } else {
      throw Exception('Failed to translate text: ${response.body}');
    }
  }
}
