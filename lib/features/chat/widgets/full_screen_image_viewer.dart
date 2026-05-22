import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';

class FullScreenImageViewer extends StatelessWidget {
  final String imageUrl;
  final String? tag;

  const FullScreenImageViewer({
    super.key,
    required this.imageUrl,
    this.tag,
  });

  @override
  Widget build(BuildContext context) {
    // استخدام imageUrl كـ tag افتراضي لمنع التعارض
    final String heroTag = tag ?? imageUrl;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // عرض الصورة مع إمكانية الزووم والتحريك
          Center(
            child: Hero(
              tag: heroTag,
              child: InteractiveViewer(
                panEnabled: true,
                boundaryMargin: const EdgeInsets.all(20),
                minScale: 0.5,
                maxScale: 5.0,
                child: CachedNetworkImage(
                  imageUrl: imageUrl,
                  placeholder: (context, url) => const SizedBox(
                    width: 40,
                    height: 40,
                    child: Center(
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    ),
                  ),
                  errorWidget: (context, url, error) => const Icon(Icons.error, color: Colors.red),
                  fit: BoxFit.contain,
                  width: double.infinity,
                  height: double.infinity,
                ),
              ),
            ),
          ),

          // الأزرار العلوية (إغلاق، مشاركة، تحميل)
          Positioned(
            top: MediaQuery.of(context).padding.top + 10,
            left: 10,
            right: 10,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // زر الإغلاق
                _buildCircleBtn(
                  icon: Icons.close_rounded,
                  onTap: () => Navigator.pop(context),
                ),
                
                Row(
                  children: [
                    // زر المشاركة
                    _buildCircleBtn(
                      icon: Icons.share_rounded,
                      onTap: () => Share.share(imageUrl, subject: 'مشاركة صورة من نُقطة البداية'),
                    ),
                    const SizedBox(width: 12),
                    // زر الفتح في المتصفح (للتحميل)
                    _buildCircleBtn(
                      icon: Icons.open_in_browser_rounded,
                      onTap: () async {
                        final uri = Uri.parse(imageUrl);
                        if (await canLaunchUrl(uri)) {
                          await launchUrl(uri, mode: LaunchMode.externalApplication);
                        } else {
                          if (context.mounted) {
                            showErrorSnackBar(context, 'لا يمكن فتح الرابط حالياً');
                          }
                        }
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCircleBtn({required IconData icon, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(25),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.4),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: Colors.white, size: 24),
      ),
    );
  }
}
