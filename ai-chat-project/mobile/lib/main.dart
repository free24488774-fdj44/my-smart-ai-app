import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

/// Replace this URL with your deployed Vercel backend URL.
const String apiBaseUrl = "https://YOUR-VERCEL-URL.vercel.app";

const int _maxImageBytes = 3 * 1024 * 1024; // 3 MB limit for Vercel serverless requests

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Color(0xFF0D0F14),
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  runApp(const AiChatApp());
}

class AiChatApp extends StatelessWidget {
  const AiChatApp({super.key});

  @override
  Widget build(BuildContext context) {
    const bgColor = Color(0xFF0D0F14);
    const surfaceColor = Color(0xFF151922);
    const accentColor = Color(0xFF4F7CFF);

    return MaterialApp(
      title: 'AI Chat',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.dark,
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: bgColor,
        colorScheme: const ColorScheme.dark(
          primary: accentColor,
          onPrimary: Colors.white,
          surface: surfaceColor,
          onSurface: Color(0xFFEAECEF),
          outline: Color(0xFF262D3D),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: surfaceColor,
          foregroundColor: Color(0xFFEAECEF),
          elevation: 0,
          scrolledUnderElevation: 0,
        ),
        snackBarTheme: SnackBarThemeData(
          backgroundColor: const Color(0xFF222836),
          contentTextStyle: const TextStyle(color: Color(0xFFEAECEF)),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      home: const ChatScreen(),
    );
  }
}

class ChatMessage {
  ChatMessage({
    required this.isUser,
    required this.text,
    this.imageBytes,
    this.isError = false,
  });

  final bool isUser;
  final String text;
  final Uint8List? imageBytes;
  final bool isError;
}

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _imagePicker = ImagePicker();
  final List<ChatMessage> _messages = [];

  Uint8List? _selectedImageBytes;
  String? _selectedImageMimeType;
  bool _isSending = false;
  bool? _isBackendHealthy;
  bool _isCheckingHealth = false;

  String get _cleanBaseUrl => apiBaseUrl.trim().replaceAll(RegExp(r'/+$'), '');

  bool get _isPlaceholderUrl => _cleanBaseUrl.contains('YOUR-VERCEL-URL');

  @override
  void initState() {
    super.initState();
    _textController.addListener(_onInputChanged);
    if (!_isPlaceholderUrl) {
      _checkHealth();
    }
  }

  @override
  void dispose() {
    _textController.removeListener(_onInputChanged);
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onInputChanged() {
    setState(() {});
  }

  bool get _canSend =>
      !_isSending &&
      (_textController.text.trim().isNotEmpty || _selectedImageBytes != null);

  String _guessMimeType(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.gif')) return 'image/gif';
    return 'image/jpeg';
  }

  Future<void> _checkHealth() async {
    if (_isCheckingHealth || _isPlaceholderUrl) return;
    setState(() => _isCheckingHealth = true);
    try {
      final response = await http
          .get(Uri.parse('$_cleanBaseUrl/health'))
          .timeout(const Duration(seconds: 8));
      if (!mounted) return;
      setState(() => _isBackendHealthy = response.statusCode == 200);
    } catch (_) {
      if (!mounted) return;
      setState(() => _isBackendHealthy = false);
    } finally {
      if (mounted) {
        setState(() => _isCheckingHealth = false);
      }
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? file = await _imagePicker.pickImage(
        source: source,
        imageQuality: 80,
        maxWidth: 1280,
        maxHeight: 1280,
      );
      if (file == null) return;

      final bytes = await file.readAsBytes();
      if (!mounted) return;

      if (bytes.length > _maxImageBytes) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Image is too large (max 3 MB). Please choose a smaller image.'),
          ),
        );
        return;
      }

      setState(() {
        _selectedImageBytes = bytes;
        _selectedImageMimeType = _guessMimeType(file.path);
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not pick image: $e')),
      );
    }
  }

  void _showImageSourceSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF1A1F2B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFF3A4358),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined, color: Color(0xFF4F7CFF)),
                title: const Text('Choose from Gallery'),
                onTap: () {
                  Navigator.pop(context);
                  _pickImage(ImageSource.gallery);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined, color: Color(0xFF4F7CFF)),
                title: const Text('Take a Photo'),
                onTap: () {
                  Navigator.pop(context);
                  _pickImage(ImageSource.camera);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _clearSelectedImage() {
    setState(() {
      _selectedImageBytes = null;
      _selectedImageMimeType = null;
    });
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _sendMessage([String? presetText]) async {
    final text = (presetText ?? _textController.text).trim();
    final imageBytes = presetText == null ? _selectedImageBytes : null;
    final imageMimeType = presetText == null ? _selectedImageMimeType : null;

    if (_isSending || (text.isEmpty && imageBytes == null)) return;

    if (presetText == null) {
      _textController.clear();
      _selectedImageBytes = null;
      _selectedImageMimeType = null;
    }

    setState(() {
      _messages.add(
        ChatMessage(
          isUser: true,
          text: text,
          imageBytes: imageBytes,
        ),
      );
      _isSending = true;
    });
    _scrollToBottom();

    if (_isPlaceholderUrl) {
      setState(() {
        _messages.add(
          ChatMessage(
            isUser: false,
            text:
                'Update apiBaseUrl in lib/main.dart with your deployed Vercel URL, then rebuild the app.',
            isError: true,
          ),
        );
        _isSending = false;
      });
      _scrollToBottom();
      return;
    }

    try {
      final body = <String, dynamic>{
        'message': text,
        if (imageBytes != null) 'image': base64Encode(imageBytes),
        if (imageBytes != null && imageMimeType != null)
          'image_mime_type': imageMimeType,
      };

      final response = await http
          .post(
            Uri.parse('$_cleanBaseUrl/chat'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 60));

      if (!mounted) return;

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body) as Map<String, dynamic>;
        final reply = (decoded['reply'] ?? '').toString().trim();
        setState(() {
          _isBackendHealthy = true;
          _messages.add(
            ChatMessage(
              isUser: false,
              text: reply.isEmpty ? 'Received an empty response.' : reply,
            ),
          );
        });
      } else {
        String errorDetail = 'Server returned ${response.statusCode}';
        try {
          final errJson = jsonDecode(response.body);
          if (errJson is Map && errJson['detail'] != null) {
            errorDetail = errJson['detail'].toString();
          }
        } catch (_) {}
        setState(() {
          _messages.add(
            ChatMessage(
              isUser: false,
              text: errorDetail,
              isError: true,
            ),
          );
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isBackendHealthy = false;
        _messages.add(
          ChatMessage(
            isUser: false,
            text: 'Connection error: $e',
            isError: true,
          ),
        );
      });
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
        _scrollToBottom();
      }
    }
  }

  void _clearChat() {
    setState(() => _messages.clear());
  }

  Widget _buildStatusPill() {
    Color dotColor;
    String label;

    if (_isPlaceholderUrl) {
      dotColor = const Color(0xFFF59E0B);
      label = 'URL not set';
    } else if (_isCheckingHealth) {
      dotColor = const Color(0xFF94A3B8);
      label = 'Checking';
    } else if (_isBackendHealthy == true) {
      dotColor = const Color(0xFF22C55E);
      label = 'Online';
    } else if (_isBackendHealthy == false) {
      dotColor = const Color(0xFFEF4444);
      label = 'Offline';
    } else {
      dotColor = const Color(0xFF64748B);
      label = 'Tap to test';
    }

    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: _isPlaceholderUrl ? null : _checkHealth,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xFF1F2533),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFF2C3548)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(fontSize: 11.5, color: Color(0xFFCBD5E1)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    const suggestions = [
      'Summarize quantum computing simply',
      'Write a quick Python hello world API',
      'Give me 3 healthy dinner ideas',
    ];

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: const Color(0xFF1A2235),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFF2B3854)),
              ),
              child: const Icon(
                Icons.auto_awesome,
                size: 30,
                color: Color(0xFF4F7CFF),
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Start a conversation',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: Color(0xFFEAECEF),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Ask a question or attach an image to analyze with Gemini.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: Color(0xFF8E9AAF)),
            ),
            const SizedBox(height: 24),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: suggestions
                  .map(
                    (prompt) => ActionChip(
                      label: Text(
                        prompt,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFFD1D7E3),
                        ),
                      ),
                      backgroundColor: const Color(0xFF171C27),
                      side: const BorderSide(color: Color(0xFF283044)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                      onPressed: () => _sendMessage(prompt),
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageBubble(ChatMessage message) {
    final isUser = message.isUser;
    final maxWidth = MediaQuery.of(context).size.width * 0.80;

    final Color bubbleColor;
    final Border? border;
    if (isUser) {
      bubbleColor = const Color(0xFF4F7CFF);
      border = null;
    } else if (message.isError) {
      bubbleColor = const Color(0xFF2B181C);
      border = Border.all(color: const Color(0xFF6B2A35));
    } else {
      bubbleColor = const Color(0xFF1A1F2B);
      border = Border.all(color: const Color(0xFF272F40));
    }

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: maxWidth),
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: bubbleColor,
          border: border,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(isUser ? 18 : 4),
            bottomRight: Radius.circular(isUser ? 4 : 18),
          ),
        ),
        child: Column(
          crossAxisAlignment:
              isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (message.imageBytes != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.memory(
                  message.imageBytes!,
                  fit: BoxFit.cover,
                  width: 220,
                  height: 180,
                ),
              ),
              if (message.text.isNotEmpty) const SizedBox(height: 8),
            ],
            if (message.text.isNotEmpty)
              SelectableText(
                message.text,
                style: TextStyle(
                  fontSize: 15,
                  height: 1.4,
                  color: message.isError
                      ? const Color(0xFFFCA5A5)
                      : Colors.white,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadingBubble() {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFF1A1F2B),
          border: Border.all(color: const Color(0xFF272F40)),
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(18),
            topRight: Radius.circular(18),
            bottomLeft: Radius.circular(4),
            bottomRight: Radius.circular(18),
          ),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 15,
              height: 15,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF4F7CFF)),
              ),
            ),
            SizedBox(width: 10),
            Text(
              'Thinking...',
              style: TextStyle(color: Color(0xFF9AA5B8), fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputBar() {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF151922),
        border: Border(top: BorderSide(color: Color(0xFF232938))),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_selectedImageBytes != null)
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 8),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.memory(
                          _selectedImageBytes!,
                          width: 72,
                          height: 72,
                          fit: BoxFit.cover,
                        ),
                      ),
                      Positioned(
                        top: -6,
                        right: -6,
                        child: GestureDetector(
                          onTap: _clearSelectedImage,
                          child: Container(
                            padding: const EdgeInsets.all(3),
                            decoration: const BoxDecoration(
                              color: Color(0xFF2B3245),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.close,
                              size: 14,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  IconButton(
                    tooltip: 'Attach image',
                    onPressed: _isSending ? null : _showImageSourceSheet,
                    icon: const Icon(Icons.image_outlined),
                    color: const Color(0xFF94A3B8),
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xFF1E2432),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      minimumSize: const Size(44, 44),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _textController,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _sendMessage(),
                      style: const TextStyle(color: Color(0xFFEAECEF), fontSize: 15),
                      decoration: InputDecoration(
                        hintText: _selectedImageBytes != null
                            ? 'Ask about this image...'
                            : 'Message Gemini...',
                        hintStyle: const TextStyle(color: Color(0xFF6B778D)),
                        filled: true,
                        fillColor: const Color(0xFF1E2432),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(
                            color: Color(0xFF4F7CFF),
                            width: 1.2,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Send message',
                    onPressed: _canSend ? () => _sendMessage() : null,
                    icon: const Icon(Icons.arrow_upward_rounded),
                    color: Colors.white,
                    disabledColor: const Color(0xFF5B657A),
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xFF4F7CFF),
                      disabledBackgroundColor: const Color(0xFF1E2432),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      minimumSize: const Size(44, 44),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: const Row(
          children: [
            Icon(Icons.auto_awesome, color: Color(0xFF4F7CFF), size: 22),
            SizedBox(width: 10),
            Text(
              'AI Chat',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: _buildStatusPill(),
          ),
          if (_messages.isNotEmpty)
            IconButton(
              tooltip: 'Clear chat',
              onPressed: _isSending ? null : _clearChat,
              icon: const Icon(Icons.delete_outline_rounded, size: 21),
              color: const Color(0xFF94A3B8),
            )
          else
            const SizedBox(width: 12),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: Color(0xFF232938)),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: _messages.isEmpty
                ? _buildEmptyState()
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    itemCount: _messages.length + (_isSending ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == _messages.length) {
                        return _buildLoadingBubble();
                      }
                      return _buildMessageBubble(_messages[index]);
                    },
                  ),
          ),
          _buildInputBar(),
        ],
      ),
    );
  }
}
