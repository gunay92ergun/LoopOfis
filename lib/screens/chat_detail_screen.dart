import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../providers/app_state.dart';
import '../models/models.dart';
import '../services/image_service.dart';
import 'package:url_launcher/url_launcher.dart';

class ChatDetailScreen extends StatefulWidget {
  final String? projectId; // null means General Company Chat (or DM if receiverId is not null)
  final String? receiverId; // If not null, it's a DM chat
  final String projectTitle;

  const ChatDetailScreen({
    super.key,
    required this.projectId,
    this.receiverId,
    required this.projectTitle,
  });

  @override
  State<ChatDetailScreen> createState() => _ChatDetailScreenState();
}

class _ChatDetailScreenState extends State<ChatDetailScreen> {
  final TextEditingController _msgController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _isUploading = false;
  double _uploadProgress = 0.0;
  late AppState _appState;

  @override
  void initState() {
    super.initState();
    _appState = Provider.of<AppState>(context, listen: false);
    if (widget.receiverId != null) {
      _appState.setDmChatActive(widget.receiverId!, true);
    }
    if (widget.projectId != null) {
      _appState.setProjectChatActive(widget.projectId!, true);
    }
  }

  @override
  void dispose() {
    _msgController.dispose();
    _scrollController.dispose();
    if (widget.receiverId != null) {
      _appState.setDmChatActive(widget.receiverId!, false);
    }
    if (widget.projectId != null) {
      _appState.setProjectChatActive(widget.projectId!, false);
    }
    super.dispose();
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  // --- Attach Image Flow (compress image to JPG) ---
  Future<void> _attachImage(ImageSource source) async {
    final XFile? picked = await ImageService.pickImage(source);
    if (picked == null) return;

    setState(() {
      _isUploading = true;
      _uploadProgress = 0.2;
    });

    try {
      // 1. Compress image to JPG format
      final jpgBytes = await ImageService.compressImageToJpg(picked, quality: 75);
      if (jpgBytes == null) throw Exception("Resim sıkıştırılamadı.");

      setState(() => _uploadProgress = 0.5);

      // 2. Upload file bytes to Supabase Storage
      final appState = Provider.of<AppState>(context, listen: false);
      final publicUrl = await appState.uploadAttachment(
        fileName: "${picked.name.split('.').first}.jpg",
        fileBytes: jpgBytes,
        contentType: "image/jpeg",
      );

      if (publicUrl == null) throw Exception("Dosya sunucuya yüklenemedi.");

      setState(() => _uploadProgress = 0.9);

      // 3. Save message link in DB
      await appState.sendMessage(
        projectId: widget.projectId,
        receiverId: widget.receiverId,
        fileUrl: publicUrl,
        fileName: "${picked.name.split('.').first}.jpg",
        fileType: "image/jpeg",
        fileSize: jpgBytes.lengthInBytes,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception:', '').trim()),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isUploading = false;
          _uploadProgress = 0.0;
        });
      }
    }
  }

  // --- Attach General File Flow (max 5MB check) ---
  Future<void> _attachFile() async {
    try {
      final FilePickerResult? result = await FilePicker.platform.pickFiles(
        withData: true, // Need data bytes for web/multi-platform
      );
      if (result == null) return;

      final file = result.files.first;

      // Read file bytes
      Uint8List? fileBytes = file.bytes;
      if (fileBytes == null && file.path != null) {
        fileBytes = await File(file.path!).readAsBytes();
      }

      if (fileBytes == null) throw Exception("Dosya okunamadı.");

      // Check 5MB size limit
      const int maxSizeBytes = 5 * 1024 * 1024;
      if (fileBytes.lengthInBytes > maxSizeBytes) {
        throw Exception("Dosya boyutu 5MB sınırını aşamaz.");
      }

      setState(() {
        _isUploading = true;
        _uploadProgress = 0.4;
      });

      String contentType = 'application/octet-stream';
      if (file.extension != null) {
        switch (file.extension!.toLowerCase()) {
          case 'pdf': contentType = 'application/pdf'; break;
          case 'png': contentType = 'image/png'; break;
          case 'jpg':
          case 'jpeg': contentType = 'image/jpeg'; break;
          case 'gif': contentType = 'image/gif'; break;
          case 'txt': contentType = 'text/plain'; break;
          case 'doc': contentType = 'application/msword'; break;
          case 'docx': contentType = 'application/vnd.openxmlformats-officedocument.wordprocessingml.document'; break;
          case 'xls': contentType = 'application/vnd.ms-excel'; break;
          case 'xlsx': contentType = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'; break;
          case 'mp4': contentType = 'video/mp4'; break;
        }
      }

      final appState = Provider.of<AppState>(context, listen: false);
      final publicUrl = await appState.uploadAttachment(
        fileName: file.name,
        fileBytes: fileBytes,
        contentType: contentType,
      );

      if (publicUrl == null) throw Exception("Dosya sunucuya yüklenemedi.");

      setState(() => _uploadProgress = 0.8);

      await appState.sendMessage(
        projectId: widget.projectId,
        receiverId: widget.receiverId,
        fileUrl: publicUrl,
        fileName: file.name,
        fileType: file.extension != null ? "file/${file.extension}" : "file/generic",
        fileSize: fileBytes.lengthInBytes,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception:', '').trim()),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isUploading = false;
          _uploadProgress = 0.0;
        });
      }
    }
  }

  // --- Send Text Message ---
  Future<void> _sendTextMessage() async {
    final text = _msgController.text.trim();
    if (text.isEmpty) return;

    _msgController.clear();
    final appState = Provider.of<AppState>(context, listen: false);
    await appState.sendMessage(
      projectId: widget.projectId,
      receiverId: widget.receiverId,
      text: text,
    );
    _scrollToBottom();
  }

  // --- Media Options Bottom Sheet ---
  void _showAttachmentOptions() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
      ),
      builder: (context) {
        final theme = Theme.of(context);
        return Container(
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined),
                title: const Text('Fotoğraf Çek'),
                onTap: () {
                  Navigator.pop(context);
                  _attachImage(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(Icons.image_outlined),
                title: const Text('Galeriden Resim Seç'),
                onTap: () {
                  Navigator.pop(context);
                  _attachImage(ImageSource.gallery);
                },
              ),
              ListTile(
                leading: const Icon(Icons.attach_file_outlined),
                title: const Text('Belge / Dosya Paylaş (Maks. 5MB)'),
                onTap: () {
                  Navigator.pop(context);
                  _attachFile();
                },
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = Provider.of<AppState>(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(widget.projectTitle, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 2),
            Text(
              widget.projectId == null ? "Şirket içi genel kanal" : "Proje sohbeti",
              style: TextStyle(fontSize: 11, color: theme.colorScheme.primary.withOpacity(0.8)),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          // Uploading progress banner
          if (_isUploading)
            LinearProgressIndicator(
              value: _uploadProgress,
              backgroundColor: theme.colorScheme.primary.withOpacity(0.1),
              color: theme.colorScheme.primary,
            ),

          // Message Stream
          Expanded(
            child: StreamBuilder<List<Message>>(
              stream: appState.getMessageStream(
                projectId: widget.projectId,
                receiverId: widget.receiverId,
              ),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (snapshot.hasError) {
                  return Center(child: Text("Hata oluştu: ${snapshot.error}"));
                }

                final messagesList = snapshot.data ?? [];

                if (messagesList.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.chat_bubble_outline_rounded, size: 48, color: theme.colorScheme.primary.withOpacity(0.3)),
                        const SizedBox(height: 12),
                        const Text('Sohbeti başlatmak için ilk mesajı yazın.', style: TextStyle(color: Colors.grey)),
                      ],
                    ),
                  );
                }

                // Auto-scroll on content updates
                WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());

                return ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(16),
                  itemCount: messagesList.length,
                  itemBuilder: (context, index) {
                    final message = messagesList[index];
                    final isMe = message.senderId == appState.currentProfile?.id;

                    return _buildMessageBubble(message, isMe);
                  },
                );
              },
            ),
          ),

          // Message Input row
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF111E25) : Colors.white,
              border: Border(
                top: BorderSide(
                  color: theme.colorScheme.primary.withOpacity(0.08),
                  width: 1,
                ),
              ),
            ),
            child: SafeArea(
              child: Row(
                children: [
                  // Attachment Icon Button
                  IconButton(
                    onPressed: _showAttachmentOptions,
                    icon: const Icon(Icons.add_circle_outline_rounded, size: 26),
                    color: theme.colorScheme.primary,
                    tooltip: 'Dosya Ekle',
                  ),
                  const SizedBox(width: 8),
                  // Styled Pill Textfield Container
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1C2C35) : Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: theme.colorScheme.primary.withOpacity(0.05),
                          width: 1,
                        ),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _msgController,
                              textInputAction: TextInputAction.send,
                              onSubmitted: (_) => _sendTextMessage(),
                              style: const TextStyle(fontSize: 14),
                              decoration: const InputDecoration(
                                hintText: 'Mesajınızı yazın...',
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                contentPadding: EdgeInsets.symmetric(vertical: 10),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  // Send Button
                  Container(
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: theme.colorScheme.primary.withOpacity(0.2),
                          blurRadius: 6,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: IconButton(
                      onPressed: _sendTextMessage,
                      icon: const Icon(Icons.send_rounded, size: 18),
                      color: Colors.white,
                      tooltip: 'Gönder',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageBubble(Message message, bool isMe) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final bubbleBgColor = isMe
        ? theme.colorScheme.primary
        : (isDark ? const Color(0xFF1C2C35) : const Color(0xFFF2F4F7));

    final textColor = isMe
        ? Colors.white
        : (isDark ? Colors.white.withOpacity(0.95) : const Color(0xFF1D2939));

    final timeColor = isMe
        ? Colors.white.withOpacity(0.7)
        : (isDark ? Colors.white54 : Colors.grey.shade600);

    final avatarText = message.senderName.isNotEmpty ? message.senderName[0].toUpperCase() : 'U';

    Widget bubbleContent = Container(
      decoration: BoxDecoration(
        color: bubbleBgColor,
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(16),
          topRight: const Radius.circular(16),
          bottomLeft: isMe ? const Radius.circular(16) : const Radius.circular(4),
          bottomRight: isMe ? const Radius.circular(4) : const Radius.circular(16),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!isMe) ...[
            Text(
              message.senderName,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 12,
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: 4),
          ],
          
          // Text Content
          if (message.text != null && message.text!.isNotEmpty)
            Text(
              message.text!,
              style: TextStyle(color: textColor, fontSize: 14, height: 1.3),
            ),

          // Image Content
          if (message.isImage) ...[
            if (message.text != null && message.text!.isNotEmpty)
              const SizedBox(height: 8),
            GestureDetector(
              onTap: () async {
                final url = Uri.parse(message.fileUrl!);
                try {
                  await launchUrl(url, mode: LaunchMode.externalApplication);
                } catch (e) {
                  debugPrint("Could not launch $url: $e");
                }
              },
              child: Container(
                constraints: const BoxConstraints(
                  maxWidth: 220,
                  maxHeight: 160,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(
                    message.fileUrl!,
                    fit: BoxFit.cover,
                    loadingBuilder: (context, child, loadingProgress) {
                      if (loadingProgress == null) return child;
                      return Container(
                        height: 150,
                        width: 150,
                        color: Colors.black.withOpacity(0.03),
                        child: const Center(child: CircularProgressIndicator()),
                      );
                    },
                    errorBuilder: (context, error, stackTrace) {
                      return const Padding(
                        padding: EdgeInsets.all(8.0),
                        child: Row(
                          children: [
                            Icon(Icons.broken_image_outlined, color: Colors.redAccent),
                            SizedBox(width: 8),
                            Text("Resim yüklenemedi", style: TextStyle(color: Colors.redAccent, fontSize: 12)),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ],

          // Document Attachment Content
          if (message.isFile) ...[
            if (message.text != null && message.text!.isNotEmpty)
              const SizedBox(height: 8),
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () async {
                  final url = Uri.parse(message.fileUrl!);
                  try {
                    await launchUrl(url, mode: LaunchMode.externalApplication);
                  } catch (e) {
                    debugPrint("Could not launch $url: $e");
                  }
                },
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.insert_drive_file, color: Colors.orange, size: 24),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              message.fileName ?? 'Belge',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: textColor, fontSize: 13, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              message.fileSize != null 
                                  ? "${(message.fileSize! / (1024 * 1024)).toStringAsFixed(2)} MB"
                                  : "Bilinmeyen boyut",
                              style: TextStyle(color: timeColor, fontSize: 10),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Icon(Icons.open_in_new, color: timeColor.withOpacity(0.6), size: 18),
                    ],
                  ),
                ),
              ),
            ),
          ],

          const SizedBox(height: 6),
          
          // Time details
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                "${message.createdAt.hour.toString().padLeft(2, '0')}:${message.createdAt.minute.toString().padLeft(2, '0')}",
                style: TextStyle(fontSize: 10, color: timeColor),
              ),
            ],
          ),
        ],
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isMe) ...[
            CircleAvatar(
              radius: 16,
              backgroundColor: theme.colorScheme.primary.withOpacity(0.1),
              child: Text(
                avatarText,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Container(
              constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.72),
              child: bubbleContent,
            ),
          ),
          if (isMe) const SizedBox(width: 8),
        ],
      ),
    ).animate().fadeIn(duration: 250.ms).slideY(begin: 0.05, end: 0);
  }
}
