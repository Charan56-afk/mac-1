import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_application_1/services/messaging_service.dart';

class CineShareSheet extends StatefulWidget {
  final Map<String, dynamic>? sharedItem;

  const CineShareSheet({super.key, this.sharedItem});

  static void show(BuildContext context, {Map<String, dynamic>? sharedItem}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CineShareSheet(sharedItem: sharedItem),
    );
  }

  @override
  State<CineShareSheet> createState() => _CineShareSheetState();
}

class _CineShareSheetState extends State<CineShareSheet> {
  final TextEditingController _searchController = TextEditingController();
  final MessagingService _messagingService = MessagingService();
  
  List<Map<String, dynamic>> _users = [];
  bool _isLoading = true;
  final Set<String> _sentUserIds = {};

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  Future<void> _loadUsers([String query = '']) async {
    setState(() => _isLoading = true);
    final users = await _messagingService.searchUsers(query);
    if (mounted) {
      setState(() {
        _users = users;
        _isLoading = false;
      });
    }
  }

  Future<void> _sendToUser(String recipientId) async {
    setState(() {
      _sentUserIds.add(recipientId);
    });

    await _messagingService.sendMessage(
      senderId: 'current_user',
      recipientId: recipientId,
      text: widget.sharedItem != null
          ? 'Check this out on CineSocial! 🎬'
          : 'Hey! Check this out on CineSocial!',
      sharedItem: widget.sharedItem,
    );

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Sent to chat! 🚀',
            style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          backgroundColor: const Color(0xFF00F0FF).withValues(alpha: 0.9),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.sharedItem;
    final String title = item?['title'] ?? item?['content'] ?? 'CineSocial Share';
    final String? image = item?['image'] ?? item?['poster'];
    final String itemType = (item?['itemType'] ?? 'item').toString().toUpperCase();

    return Container(
      height: MediaQuery.of(context).size.height * 0.72,
      decoration: const BoxDecoration(
        color: Color(0xFF0F0F16),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: Color(0xFF00F0FF), width: 1.5)),
      ),
      child: Column(
        children: [
          // Drag handle indicator
          const SizedBox(height: 12),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 12),

          // Shared Item Header Card
          if (item != null)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white12),
              ),
              child: Row(
                children: [
                  if (image != null && image.isNotEmpty)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: CachedNetworkImage(
                        imageUrl: image,
                        width: 45,
                        height: 55,
                        fit: BoxFit.cover,
                        errorWidget: (_, _, _) => Container(
                          width: 45,
                          height: 55,
                          color: Colors.white10,
                          child: const Icon(Icons.movie, color: Colors.white38),
                        ),
                      ),
                    )
                  else
                    Container(
                      width: 45,
                      height: 55,
                      decoration: BoxDecoration(
                        color: const Color(0xFF00F0FF).withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.share_rounded, color: Color(0xFF00F0FF)),
                    ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFF00F0FF).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            itemType,
                            style: GoogleFonts.outfit(
                              color: const Color(0xFF00F0FF),
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.outfit(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

          // Search Field
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: TextField(
              controller: _searchController,
              onChanged: (val) => _loadUsers(val),
              style: GoogleFonts.outfit(color: Colors.white, fontSize: 13),
              decoration: InputDecoration(
                hintText: 'Search friends to send...',
                hintStyle: GoogleFonts.outfit(color: Colors.white38, fontSize: 13),
                prefixIcon: const Icon(Icons.search_rounded, color: Colors.white38, size: 18),
                filled: true,
                fillColor: Colors.white.withValues(alpha: 0.06),
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),

          // User List
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: Color(0xFF00F0FF)))
                : _users.isEmpty
                    ? Center(
                        child: Text(
                          'No users found',
                          style: GoogleFonts.outfit(color: Colors.white38),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                        itemCount: _users.length,
                        itemBuilder: (context, index) {
                          final u = _users[index];
                          final uId = u['_id'] ?? index.toString();
                          final bool isSent = _sentUserIds.contains(uId);

                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 20,
                                  backgroundImage: NetworkImage(
                                    u['avatar'] ??
                                        'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=150',
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        u['name'] ?? 'User',
                                        style: GoogleFonts.outfit(
                                          color: Colors.white,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      Text(
                                        '@${u['username'] ?? 'user'}',
                                        style: GoogleFonts.outfit(
                                          color: Colors.white38,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),

                                // Send Button
                                ElevatedButton(
                                  onPressed: isSent ? null : () => _sendToUser(uId),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: isSent
                                        ? Colors.white12
                                        : const Color(0xFF00F0FF),
                                    foregroundColor:
                                        isSent ? Colors.white54 : Colors.black,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 8,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    elevation: 0,
                                  ),
                                  child: Text(
                                    isSent ? 'Sent ✓' : 'Send',
                                    style: GoogleFonts.outfit(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
          ),

          const Divider(color: Colors.white10, height: 1),

          // External Quick Share Bar (Copy Link & WhatsApp)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildExternalAction(
                  icon: Icons.link_rounded,
                  label: 'Copy Link',
                  color: const Color(0xFF00F0FF),
                  onTap: () {
                    final shareId = item?['id']?.toString() ?? item?['_id']?.toString() ?? '';
                    final type = (item?['itemType'] ?? 'movie').toString().toLowerCase();
                    final link = shareId.isNotEmpty
                        ? 'https://cinesocial.app/$type/$shareId'
                        : 'https://cinesocial.app';
                    Clipboard.setData(ClipboardData(
                      text: 'Check out "$title" on CineSocial! 🎬\n$link',
                    ));
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Deep link copied to clipboard! 📋',
                            style: GoogleFonts.outfit(color: Colors.white)),
                        backgroundColor: const Color(0xFF00F0FF),
                      ),
                    );
                  },
                ),
                _buildExternalAction(
                  icon: Icons.share_rounded,
                  label: 'WhatsApp',
                  color: const Color(0xFF25D366),
                  onTap: () async {
                    final shareId = item?['id']?.toString() ?? item?['_id']?.toString() ?? '';
                    final type = (item?['itemType'] ?? 'movie').toString().toLowerCase();
                    final link = shareId.isNotEmpty
                        ? 'https://cinesocial.app/$type/$shareId'
                        : 'https://cinesocial.app';
                    final msg = Uri.encodeComponent('Check out "$title" on CineSocial! 🎬\n$link');
                    final whatsappUri = Uri.parse('https://wa.me/?text=$msg');
                    if (await canLaunchUrl(whatsappUri)) {
                      await launchUrl(whatsappUri, mode: LaunchMode.externalApplication);
                    }
                    if (context.mounted) Navigator.pop(context);
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExternalAction({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 8),
            Text(
              label,
              style: GoogleFonts.outfit(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
