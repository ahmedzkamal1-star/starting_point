import 'dart:ui' as ui;
import 'package:one_pixel/core/services/notification_service.dart';
import 'dart:io';
import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/core/services/storage_service.dart';
import 'package:one_pixel/core/services/admin_service.dart';
import '../../courses/models/course_model.dart';
import '../../courses/models/targeting_node_model.dart';
import '../../courses/services/targeting_service.dart';
import '../widgets/manual_exam_dialog.dart';
import '../widgets/invite_code_dialog.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../common/loading_overlay.dart';
import 'package:one_pixel/core/widgets/premium_dialogs.dart';
import '../../common/pdf_view_screen.dart';
import '../../courses/widgets/secure_video_player.dart';
import 'package:one_pixel/core/utils/route_transitions.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';
import 'package:one_pixel/core/widgets/error_boundary.dart';
import 'package:one_pixel/core/providers/upload_provider.dart';
import 'package:one_pixel/core/widgets/background_upload_overlay.dart';
import 'package:intl/intl.dart'; // ✅ لدعم تنسيق التاريخ
import '../../student/course_details_screen.dart'; // ✅ لدعم المعاينة


class AdminAddCourseScreen extends ConsumerStatefulWidget {
  final CourseModel? courseToEdit;
  const AdminAddCourseScreen({super.key, this.courseToEdit});

  @override
  ConsumerState<AdminAddCourseScreen> createState() => _AdminAddCourseScreenState();
}

class _AdminAddCourseScreenState extends ConsumerState<AdminAddCourseScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _formKey = GlobalKey<FormState>();
  final _storageService = StorageService();
  bool _isLoading = false;
  bool _isSavingNow = false; // ✅ منع الـ Race Condition في الحفظ
  String _uploadStatus = '';
  final Set<String> _uploadingItems = {}; // ✅ منع الـ Race Condition في الرفع
  bool _isDirty = false;
  Timer? _autoSaveTimer;
  bool _isPickerActive = false; // ✅ منع فتح أكثر من مدير ملفات في وقت واحد
  String? _activeCourseId;
  String? _lastAddedWeekId; // ✅ تتبع آخر أسبوع مضاف لفتحه تلقائياً

  final _titleController = TextEditingController();
  final _shortDescController = TextEditingController();
  final _longDescController = TextEditingController();
  final _coverUrlController = TextEditingController();
  final _introVideoUrlController = TextEditingController();

  final _stageController = TextEditingController(text: 'الثانوي');
  final _yearController = TextEditingController(text: 'الصف الثالث الثانوي');
  final _subjectController = TextEditingController(text: 'رياضيات');
  final _levelController = TextEditingController(text: 'مقدمة');

  final List<String> _stages = ['ابتدائي', 'إعدادي', 'ثانوي', 'جامعة'];
  final List<String> _subjects = ['رياضيات', 'فيزياء', 'كيمياء', 'لغة عربية', 'إنجليزية', 'أحياء', 'جيولوجيا', 'تاريخ', 'جغرافيا', 'فلسفة', 'برمجة', 'غير ذلك'];
  
  List<String> get _yearsForStage {
    switch (_stageController.text) {
      case 'ابتدائي':
        return ['الصف الأول', 'الصف الثاني', 'الصف الثالث', 'الصف الرابع', 'الصف الخامس', 'الصف السادس'];
      case 'إعدادي':
        return ['الصف الأول الإعدادي', 'الصف الثاني الإعدادي', 'الصف الثالث الإعدادي'];
      case 'ثانوي':
        return ['الصف الأول الثانوي', 'الصف الثاني الثانوي', 'الصف الثالث الثانوي'];
      case 'جامعة':
        return ['الفرقة الأولى', 'الفرقة الثانية', 'الفرقة الثالثة', 'الفرقة الرابعة', 'دراسات عليا'];
      default:
        return ['اختر المرحلة أولاً'];
    }
  }

  bool _isFree = false;
  final _priceController = TextEditingController();
  final _discountPercentController = TextEditingController();
  final _discountedPriceController = TextEditingController();
  final _doctorNameController = TextEditingController();

  List<TargetingNode> _allTargetNodes = [];
  List<String> _selectedTargetNodeIds = [];
  final _targetAgeMinController = TextEditingController();
  final _targetAgeMaxController = TextEditingController();

  Future<void> _loadTargetNodes() async {
    final nodes = await TargetingService().getFullTree();
    if (mounted) {
      setState(() {
        _allTargetNodes = nodes;
      });
    }
  }

  bool _isSequential = false;
  late bool _isPublished;
  bool _isPrivate = false;
  List<CourseWeek> _weeks = [];
  DateTime? _lastKnownUpdatedAt;

  @override
  void initState() {
    super.initState();
    _loadTargetNodes();
    final String? userEmail = Supabase.instance.client.auth.currentUser?.email?.toLowerCase();
    final bool isMasterAdmin = userEmail != null && (userEmail == 'ahmedzkamal1@gmail.com' || userEmail.endsWith('@startingpoint.com'));
    
    _isPublished = isMasterAdmin; 
    _tabController = TabController(length: 4, vsync: this); 
    if (widget.courseToEdit != null) {
      _activeCourseId = widget.courseToEdit!.id;
      final c = widget.courseToEdit!;
      _lastKnownUpdatedAt = c.updatedAt;
      _titleController.text = c.title;
      _shortDescController.text = c.shortDescription;
      _longDescController.text = c.longDescription ?? '';
      _coverUrlController.text = c.coverImageUrl ?? '';
      _introVideoUrlController.text = c.introVideoUrl ?? '';
      _stageController.text = c.stage;
      _yearController.text = c.year;
      _subjectController.text = c.subject;
      _levelController.text = c.level;
      _selectedTargetNodeIds = List.from(c.targetNodeIds);
      _targetAgeMinController.text = c.targetAgeMin?.toString() ?? '';
      _targetAgeMaxController.text = c.targetAgeMax?.toString() ?? '';
      _isFree = c.isFree;
      _isPublished = c.isPublished;
      _isPrivate = c.isPrivate;
      _priceController.text = c.price.toString();
      _discountPercentController.text = (c.discountPercent).toString();
      _discountedPriceController.text = (c.discountedPrice ?? c.price).toString();
      _doctorNameController.text = c.teacherName ?? ''; 
      _weeks = List.from(c.weeks);
    }
    
    _priceController.addListener(_calculateDiscountFromPercent);
    _discountPercentController.addListener(_calculateDiscountFromPercent);
    _discountedPriceController.addListener(_calculateDiscountFromPercent);

    _autoSaveTimer = Timer.periodic(const Duration(seconds: 30), (timer) {
      if (!mounted) { timer.cancel(); return; }
      // ✅ لا نحفظ آلياً إذا كان هناك رفع في الخلفية أو جاري الحفظ لتجنب الـ Race Condition
      if (_isDirty && !_isLoading && !_isSavingNow && _uploadingItems.isEmpty) {
        _saveCourse(isAutoSave: true, forceSilent: true).catchError((_) {});
      }
    });
  }

  bool _isCalculating = false;

  void _calculateDiscountFromPercent() {
    if (_isFree || _priceController.text.isEmpty) return;
    
    final price = double.tryParse(_priceController.text) ?? 0;
    final percent = double.tryParse(_discountPercentController.text) ?? 0;
    
    // استخدام ValueNotifier أو التحقق من القيمة الحالية لتجنب الحلقات اللانهائية
    if (price > 0 && percent > 0) {
      final discounted = price - (price * (percent / 100));
      final discountedStr = discounted.toStringAsFixed(2);
      if (_discountedPriceController.text != discountedStr) {
        _discountedPriceController.value = TextEditingValue(
          text: discountedStr,
          selection: _discountedPriceController.selection,
        );
      }
    } else {
       if (_discountedPriceController.text != price.toStringAsFixed(2)) {
         _discountedPriceController.text = price.toStringAsFixed(2);
       }
    }
    
    _isDirty = true;
  }

  @override
  void dispose() {
    _autoSaveTimer?.cancel();
    _tabController.dispose();
    _titleController.dispose();
    _shortDescController.dispose();
    _longDescController.dispose();
    _coverUrlController.dispose();
    _introVideoUrlController.dispose();
    _stageController.dispose();
    _yearController.dispose();
    _subjectController.dispose();
    _levelController.dispose();
    _priceController.removeListener(_calculateDiscountFromPercent);
    _discountPercentController.removeListener(_calculateDiscountFromPercent);
    _discountedPriceController.removeListener(_calculateDiscountFromPercent);
    
    _priceController.dispose();
    _discountPercentController.dispose();
    _discountedPriceController.dispose();
    _doctorNameController.dispose();
    super.dispose();
  }

  void _showEditWeekTitleDialog(int index, String currentTitle) {
    final controller = TextEditingController(text: currentTitle);
    showDialog(
      context: context,
      builder: (context) => Directionality(
        textDirection: ui.TextDirection.rtl,
        child: AlertDialog(
          title: const Text('تعديل عنوان الأسبوع 📝'),
          content: TextField(controller: controller, decoration: const InputDecoration(hintText: 'مثال: الأسبوع الأول')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
            ElevatedButton(
              onPressed: _isLoading ? null : () { 
                if (controller.text.trim().isNotEmpty) { 
                  setState(() { 
                    _weeks[index] = _weeks[index].copyWith(title: controller.text.trim()); 
                    _isDirty = true; 
                  }); 
                  Navigator.pop(context); 
                } 
              }, 
              child: const Text('حفظ')
            ),
          ],
        ),
      ),
    );
  }

  void _showSchedulingDialog(int weekIdx) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _weeks[weekIdx].availableAt ?? DateTime.now(),
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(primary: AppTheme.primaryColor),
        ),
        child: child!,
      ),
    );
    if (picked != null) {
      final TimeOfDay? time = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(_weeks[weekIdx].availableAt ?? DateTime.now()),
      );
      if (time != null && mounted) {
        setState(() {
          _weeks[weekIdx] = _weeks[weekIdx].copyWith(
            availableAt: DateTime(picked.year, picked.month, picked.day, time.hour, time.minute),
          );
          _isDirty = true;
        });
      }
    }
  }


  void _showEditItemTitleDialog(int weekIdx, int itemIdx, String currentTitle) {
    final controller = TextEditingController(text: currentTitle);
    showDialog(
      context: context,
      builder: (context) => Directionality(
        textDirection: ui.TextDirection.rtl,
        child: AlertDialog(
          title: const Text('تسمية المحتوى 🏷️'),
          content: TextField(
            controller: controller, 
            autofocus: true,
            decoration: const InputDecoration(hintText: 'مثال: شرح الدرس الأول / ملزمة المراجعة'),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
            ElevatedButton(
              onPressed: () { 
                if (controller.text.trim().isNotEmpty) { 
                  setState(() { 
                    _weeks[weekIdx].items[itemIdx] = _weeks[weekIdx].items[itemIdx].copyWith(title: controller.text.trim()); 
                    _isDirty = true; 
                  }); 
                  Navigator.pop(context); 
                } 
              }, 
              child: const Text('حفظ')
            ),
          ],
        ),
      ),
    );
  }

  void _addWeek() {
    final controller = TextEditingController(text: 'الأسبوع ${(_weeks.length + 1)}');
    showDialog(
      context: context,
      builder: (context) => Directionality(
        textDirection: ui.TextDirection.rtl,
        child: AlertDialog(
          title: const Text('إضافة أسبوع جديد 📅'),
          content: TextField(controller: controller, decoration: const InputDecoration(hintText: 'عنوان الأسبوع')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
            ElevatedButton(
              onPressed: _isLoading ? null : () { 
                if (controller.text.trim().isNotEmpty) { 
                  setState(() { 
                    final newId = const Uuid().v4();
                    _weeks.add(CourseWeek(id: newId, title: controller.text.trim(), items: [])); 
                    _lastAddedWeekId = newId; // ✅ تمييزه للفتح التلقائي
                    _isDirty = true; 
                  }); 
                  Navigator.pop(context); 
                } 
              }, 
              child: const Text('إضافة')
            ),
          ],
        ),
      ),
    );
  }

  void _addItem(int weekIndex, CourseItemType type) {
    String defaultTitle;
    switch (type) {
      case CourseItemType.video: defaultTitle = 'فيديو جديد'; break;
      case CourseItemType.pdf: defaultTitle = 'ملف جديد'; break;
      case CourseItemType.exam: defaultTitle = 'اختبار جديد'; break;
      case CourseItemType.homework: defaultTitle = 'واجب جديد'; break;
      case CourseItemType.live_session: defaultTitle = 'بث مباشر جديد'; break;
      case CourseItemType.audio: defaultTitle = 'مقطع صوتي جديد'; break;
      case CourseItemType.external_link: defaultTitle = 'رابط خارجي'; break;
      case CourseItemType.article: defaultTitle = 'مقال جديد'; break;
      case CourseItemType.quiz: defaultTitle = 'اختبار قصير جديد'; break;
    }
    setState(() {
      _weeks[weekIndex].items.add(CourseItem(id: const Uuid().v4(), title: defaultTitle, type: type, url: ''));
      _isDirty = true;
    });
    // فتح حوار التسمية فوراً بعد الإضافة لتسهيل تجربة المستخدم
    Future.delayed(const Duration(milliseconds: 100), () {
      _showEditItemTitleDialog(weekIndex, _weeks[weekIndex].items.length - 1, defaultTitle);
    });
  }

  // --- Content Management Logic ---

  void _moveItem(int weekIdx, int itemIdx, int direction) {
    setState(() {
      final items = _weeks[weekIdx].items;
      final newIdx = itemIdx + direction;
      if (newIdx >= 0 && newIdx < items.length) {
        final item = items.removeAt(itemIdx);
        items.insert(newIdx, item);
        _isDirty = true;
      }
    });
  }

  void _moveItemToWeek(int fromWeekIdx, int itemIdx, int toWeekIdx) {
    if (fromWeekIdx == toWeekIdx) return;
    setState(() {
      final item = _weeks[fromWeekIdx].items.removeAt(itemIdx);
      _weeks[toWeekIdx].items.add(item);
      _isDirty = true;
    });
    showSuccessSnackBar(context, 'تم نقل المحتوى إلى ${_weeks[toWeekIdx].title} 🚚');
  }

  void _moveWeek(int index, int direction) {
    setState(() {
      final newIdx = index + direction;
      if (newIdx >= 0 && newIdx < _weeks.length) {
        final week = _weeks.removeAt(index);
        _weeks.insert(newIdx, week);
        _isDirty = true;
      }
    });
  }

  void _showMoveItemDialog(int weekIdx, int itemIdx) {
    showDialog(
      context: context,
      builder: (context) => Directionality(
        textDirection: ui.TextDirection.rtl,
        child: AlertDialog(
          title: const Text('نقل إلى محاضرة/أسبوع آخر 🚚'),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: _weeks.length,
              itemBuilder: (context, i) {
                return ListTile(
                  leading: const Icon(Icons.folder_open_rounded, color: AppTheme.primaryColor),
                  title: Text(_weeks[i].title),
                  selected: i == weekIdx,
                  onTap: () {
                    Navigator.pop(context);
                    _moveItemToWeek(weekIdx, itemIdx, i);
                  },
                );
              },
            ),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء'))],
        ),
      ),
    );
  }


  Future<void> _pickFile(int weekIndex, int itemIndex) async {
    if (_isPickerActive) return;
    
    final itemId = _weeks[weekIndex].items[itemIndex].id;
    if (_uploadingItems.contains(itemId)) {
      showInfoSnackBar(context, 'جاري رفع هذا الملف بالفعل... ⏳');
      return;
    }
    
    try {
      final item = _weeks[weekIndex].items[itemIndex];
      final isVideo = item.type == CourseItemType.video;
      final isPdf = item.type == CourseItemType.pdf;
      final isAudio = item.type == CourseItemType.audio;
      
      setState(() { 
        _isPickerActive = true;
      });
      
      String? fileName;
      File? fileObject;

      if (isVideo) {
        final picker = ImagePicker();
        final XFile? video = await picker.pickVideo(source: ImageSource.gallery);
        if (video != null) { 
          fileName = video.name; 
          // ✅ تحسين: نمرر ملفاً بدلاً من bytes لتوفير الذاكرة
          fileObject = File(video.path); 
        }
      } else {
        final result = await FilePicker.platform.pickFiles(
          type: isPdf ? FileType.custom : (isAudio ? FileType.audio : FileType.any), 
          allowedExtensions: isPdf ? ['pdf'] : (isAudio ? ['mp3', 'm4a', 'wav'] : null), 
          allowMultiple: false, 
          withData: false // ✅ لا نحتاج لتحميل البيانات في الذاكرة
        );
        if (result != null && result.files.isNotEmpty && result.files.single.path != null) { 
          fileName = result.files.single.name; 
          fileObject = File(result.files.single.path!); 
        }
      }
      
      setState(() => _isPickerActive = false);

      if (fileName != null && fileObject != null) {
        if (isVideo) {
          // للمعاينة نحتاج bytes فقط إذا كنا سنعرضه، لكن للرفع نستخدم الملف
          // final confirm = await _showPreviewDialog(fileName, await fileObject.readAsBytes(), isLocal: true);
          // if (confirm != true) return;
        }

        _uploadingItems.add(itemId); 
        if (_activeCourseId == null) await _saveCourse(isAutoSave: true, forceSilent: true);
        if (_activeCourseId == null) throw Exception('يرجى كتابة عنوان الكورس وحفظه أولاً.');

        // 🚀 الرفع في الخلفية
        final String fileExtension = fileName.split('.').last;
        final String bucket = isVideo ? 'video' : (isAudio ? 'audio' : 'courses');
        final String uniquePath = '$bucket/courses/$_activeCourseId/${const Uuid().v4()}.$fileExtension';
        
        final taskId = const Uuid().v4();
        ref.read(uploadProvider.notifier).addTask(UploadTask(id: taskId, title: 'رفع: $fileName'));

        // تنفيذ الرفع دون انتظار حجب الواجهة
        _storageService.uploadFile(
          fileObject, 
          uniquePath, 
          onProgress: (p) => ref.read(uploadProvider.notifier).updateProgress(taskId, p),
        ).then((downloadUrl) async {
          if (!mounted) return;
          if (downloadUrl != null) {
            setState(() { 
              // ✅ البحث عن العنصر بالـ ID بدلاً من الـ index لتجنب الـ Race Condition
              for (var week in _weeks) {
                final idx = week.items.indexWhere((i) => i.id == itemId);
                if (idx != -1) {
                  String finalTitle = week.items[idx].title;
                  if (finalTitle == 'فيديو جديد' || finalTitle == 'ملف جديد' || finalTitle == 'جديد' || finalTitle == 'درس صوتي جديد') {
                    finalTitle = fileName!.split('.').first.replaceAll('_', ' ').replaceAll('-', ' ');
                  }
                  week.items[idx] = week.items[idx].copyWith(
                    url: downloadUrl,
                    title: finalTitle,
                  ); 
                  break;
                }
              }
              _isDirty = true; 
            });
            ref.read(uploadProvider.notifier).completeTask(taskId);
            await _saveCourse(isAutoSave: true, forceSilent: true);
          }
        }).catchError((e) {
          if (mounted) {
            ref.read(uploadProvider.notifier).failTask(taskId, e.toString());
            PremiumDialogs.showError(context, 'فشل الرفع في الخلفية: $e');
          }
        }).whenComplete(() {
          if (mounted) {
            setState(() => _uploadingItems.remove(itemId));
          }
        });

        showSuccessSnackBar(context, 'بدأ الرفع في الخلفية... يمكنك متابعة العمل 🚀');
      }
    } catch (e) { 
      if (mounted) PremiumDialogs.showError(context, 'خطأ: $e'); 
    } finally {
      setState(() { _isPickerActive = false; });
    }
  }

  void _showManualExamCreator(int weekIndex, int itemIndex) {
    showDialog(
      context: context, 
      builder: (context) => ManualExamDialog(
        onSaved: (quizId) { 
          if (!mounted) return;
          setState(() { 
            _weeks[weekIndex].items[itemIndex] = _weeks[weekIndex].items[itemIndex].copyWith(url: quizId, quizId: quizId); 
            _isDirty = true; 
          }); 
          _saveCourse(isAutoSave: true); 
        }
      )
    );
  }

  Future<void> _pickAndUploadCover() async {
    if (_isPickerActive) return;
    try {
      setState(() => _isPickerActive = true);
      final picker = ImagePicker();
      final XFile? image = await picker.pickImage(
        source: ImageSource.gallery, 
        imageQuality: 95,
        maxWidth: 1920,
      );
      setState(() => _isPickerActive = false);
      
      if (image != null) {
        // ✅ إضافة خاصية القص اليدوي لضمان ظهور الجزء الصحيح من الصورة
        final croppedFile = await _cropImage(image.path);
        if (croppedFile == null) return; // المستخدم ألغى القص

        setState(() { _isLoading = true; _uploadStatus = 'رفع الغلاف... 🖼️'; });
        // ✅ توجيه الأغلفة لمجلد covers داخل حاوية courses
        final downloadUrl = await _storageService.uploadFile(
          File(croppedFile.path), 
          'courses/covers/${const Uuid().v4()}.${image.name.split('.').last}'
        );
        if (downloadUrl != null && mounted) { setState(() { _coverUrlController.text = downloadUrl; _isDirty = true; }); await _saveCourse(isAutoSave: true, forceSilent: true); }
      }
    } catch (e) { PremiumDialogs.showError(context, 'فشل الرفع: $e'); }
    finally { setState(() { _isLoading = false; _uploadStatus = ''; _isPickerActive = false; }); }
  }

  Future<XFile?> _cropImage(String path) async {
    final croppedFile = await ImageCropper().cropImage(
      sourcePath: path,
      aspectRatio: const CropAspectRatio(ratioX: 16, ratioY: 9),
      compressQuality: 95,
      maxWidth: 1920,
      maxHeight: 1080,
      uiSettings: [
        AndroidUiSettings(
          toolbarTitle: 'قص غلاف الكورس 🖼️',
          toolbarColor: AppTheme.primaryColor,
          toolbarWidgetColor: Colors.white,
          initAspectRatio: CropAspectRatioPreset.ratio16x9,
          lockAspectRatio: true,
          hideBottomControls: false,
        ),
        IOSUiSettings(
          title: 'قص غلاف الكورس 🖼️',
          aspectRatioLockEnabled: true,
        ),
      ],
    );
    return croppedFile != null ? XFile(croppedFile.path) : null;
  }

  Future<void> _pickAndUploadIntroVideo() async {
    if (_isPickerActive) return;
    try {
      setState(() => _isPickerActive = true);
      final picker = ImagePicker();
      final XFile? video = await picker.pickVideo(source: ImageSource.gallery);
      setState(() => _isPickerActive = false);
      if (video != null) {
        setState(() { _isLoading = true; _uploadStatus = 'رفع فيديو المقدمة... 🚀'; });
        // ✅ استخدام حاوية video لفيديو المقدمة
        final downloadUrl = await _storageService.uploadFile(
          File(video.path), 
          'video/courses/intros/${const Uuid().v4()}.${video.name.split('.').last}'
        );
        if (downloadUrl != null) { 
          setState(() { 
            _introVideoUrlController.text = downloadUrl; 
            _isDirty = true; 
          }); 
          await _saveCourse(isAutoSave: true, forceSilent: true); 
        }
      }
    } catch (e) { 
      if (mounted) PremiumDialogs.showError(context, 'فشل الرفع: $e'); 
    }
    finally { if (mounted) setState(() { _isLoading = false; _uploadStatus = ''; _isPickerActive = false; }); }
  }

  Future<void> _saveCourse({bool isAutoSave = false, bool forceSilent = false}) async {
    if (_isSavingNow) return; // ✅ منع الحفظ المتكرر
    if (_isLoading && !isAutoSave) return;
    if (!forceSilent && !(_formKey.currentState?.validate() ?? false)) return;
    
    // ✅ Optimistic Concurrency Control: التحقق مما إذا كان الكورس قد تم تعديله من جهاز آخر
    if (_activeCourseId != null) {
      try {
        final response = await Supabase.instance.client
            .from('courses')
            .select('updated_at')
            .eq('id', _activeCourseId!)
            .maybeSingle();
            
        if (response != null && response['updated_at'] != null) {
          final dbUpdatedAt = DateTime.parse(response['updated_at'] as String);
          if (_lastKnownUpdatedAt != null) {
            // نتحقق إذا كان السيرفر أحدث من التوقيت المحلي بأكثر من ثانية (لتعويض الفروق البسيطة في أجزاء الثانية)
            if (dbUpdatedAt.isAfter(_lastKnownUpdatedAt!.add(const Duration(seconds: 1)))) {
              if (isAutoSave) {
                // إذا كان حفظ آلي، نوقفه بصمت أو يمكننا إيقاف المؤقت
                debugPrint('⚠️ Auto-save blocked: Course was updated externally.');
                return;
              } else {
                // إذا كان حفظ يدوي، ننبه المستخدم بشدة
                setState(() => _isLoading = false);
                if (mounted) {
                  PremiumDialogs.showError(
                    context, 
                    'تنبيه: تم تعديل هذا الكورس من جهاز آخر!\nلا يمكننا حفظ تعديلاتك حتى لا يتم مسح التعديلات الخارجية. يرجى حفظ بياناتك محلياً ثم إعادة تحميل الشاشة.'
                  );
                }
                return;
              }
            }
          }
        }
      } catch (e) {
        debugPrint('Concurrency check failed: $e');
      }
    }

    setState(() { 
      _isLoading = true; 
      _isSavingNow = true;
    });
    try {
      final nowUtc = DateTime.now().toUtc();
      final data = {
        'title': _titleController.text.trim(),
        'short_description': _shortDescController.text.trim(),
        'long_description': _longDescController.text.trim(),
        'cover_image_url': _coverUrlController.text.trim(),
        'intro_video_url': _introVideoUrlController.text.trim(),
        'teacher_name': _doctorNameController.text.trim(), // ✅ ضمان حفظ اسم المدرس
        'stage': _stageController.text.trim(),
        'year': _yearController.text.trim(),
        'subject': _subjectController.text.trim(),
        'level': _levelController.text.trim(),
        'target_node_ids': _selectedTargetNodeIds,
        'target_age_min': int.tryParse(_targetAgeMinController.text.trim()),
        'target_age_max': int.tryParse(_targetAgeMaxController.text.trim()),
        'is_free': _isFree,
        'price': double.tryParse(_priceController.text.trim()) ?? 0.0,
        'discount_percent': double.tryParse(_discountPercentController.text.trim()) ?? 0.0,
        'discounted_price': double.tryParse(_discountedPriceController.text.trim()) ?? 0.0,
        'weeks': _weeks.map((w) => w.toMap()).toList(),
        'is_published': _isPublished,
        'is_private': _isPrivate,
        'status': _isPublished ? 'published' : 'pending', // ✅ مزامنة الحالة مع خيار النشر
        'updated_at': nowUtc.toIso8601String(),
      };

      if (_activeCourseId != null) { 
        await Supabase.instance.client.from('courses').update(data).eq('id', _activeCourseId!); 
        _lastKnownUpdatedAt = nowUtc; // تحديث التوقيت بعد الحفظ الناجح
        
        // 🚀 إرسال إشعارات للطلاب إذا كان الكورس منشوراً وتمت الإضافة يدوياً (ليس حفظاً آلياً)
        if (!isAutoSave && _isPublished) {
          // ملاحظة: يفضل نقل هذا المنطق إلى Edge Function (Supabase Webhook) لتجنب الضغط على العميل
          _sendUpdateNotifications(data['title'] as String);
        }

        if (!isAutoSave) {
          AdminService().logAction(
            action: 'تعديل كورس ✏️',
            details: {'course_id': _activeCourseId, 'title': data['title']},
          );
        }
      }
      else { 
        final id = const Uuid().v4(); 
        await Supabase.instance.client.from('courses').insert({
          'id': id, 
          ...data, 
          'teacher_id': Supabase.instance.client.auth.currentUser?.id, // يُعين فقط عند الإنشاء أول مرة
          'created_at': DateTime.now().toUtc().toIso8601String()
        }); 
        if (!isAutoSave) {
          AdminService().logAction(
            action: 'إنشاء كورس جديد 🎓',
            details: {'course_id': id, 'title': data['title']},
          );
        }
        setState(() => _activeCourseId = id); 
      }

      setState(() { _isDirty = false; });
      if (!isAutoSave && !forceSilent && mounted) { 
        PremiumDialogs.showSuccess(context, 'تم الحفظ بنجاح! ✨'); 
      }
    } catch (e) { 
      if (!isAutoSave && mounted) PremiumDialogs.showError(context, 'خطأ: $e'); 
    }
    finally { 
      if (mounted) {
        setState(() { 
          _isLoading = false; 
          _isSavingNow = false;
        }); 
      }
    }
  }

  Future<void> _sendUpdateNotifications(String courseTitle) async {
    try {
      final subscribers = await Supabase.instance.client
          .from('user_courses')
          .select('user_id')
          .eq('course_id', _activeCourseId!);
      
      // نرسل الإشعارات بشكل متوازي لتجنب الانتظار الطويل
      await Future.wait(subscribers.map((sub) => NotificationService.sendNotification(
        userId: sub['user_id'],
        title: 'تحديث في كورس: $courseTitle 📚',
        body: 'تمت إضافة محتوى جديد أو دروس جديدة. اطلع عليها الآن!',
        type: 'lesson',
      )));
    } catch (e) {
      debugPrint('Failed to send notifications: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ErrorBoundary(
      child: Directionality(
        textDirection: ui.TextDirection.rtl,
        child: Scaffold(
          backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF1F5F9),
        appBar: AppBar(
          title: Text(widget.courseToEdit == null ? 'إضافة كورس جديد 🎓' : 'تعديل الكورس ✏️', 
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded),
            onPressed: () => Navigator.pop(context),
          ),
        actions: [
          if (_isDirty) 
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 4),
              child: Tooltip(
                message: 'تعديلات غير محفوظة',
                child: Icon(Icons.info_outline_rounded, color: Colors.orange, size: 20),
              ),
            ),
          IconButton(
            icon: const Icon(Icons.remove_red_eye_rounded, color: Colors.blue, size: 22),
            onPressed: () => _previewAsStudent(context),
            tooltip: 'معاينة كطالب 👁️',
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
            child: ElevatedButton(
              onPressed: _isLoading ? null : () => _saveCourse(isAutoSave: false),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('حفظ', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13)),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(60),
          child: Container(
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            decoration: BoxDecoration(
              color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03),
              borderRadius: BorderRadius.circular(15),
            ),
            child: TabBar(
              controller: _tabController,
              indicator: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: AppTheme.primaryColor,
                boxShadow: [BoxShadow(color: AppTheme.primaryColor.withValues(alpha: 0.3), blurRadius: 10, offset: const Offset(0, 4))],
              ),
              indicatorSize: TabBarIndicatorSize.tab,
              labelColor: Colors.white,
              unselectedLabelColor: isDark ? Colors.white38 : Colors.black45,
              labelStyle: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
              unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              tabs: const [
                Tab(text: 'العامة'),
                Tab(text: 'التسعير'),
                Tab(text: 'المحتوى'),
                Tab(text: 'النشر'),
              ],
            ),
          ),
        ),
      ),
        body: LoadingOverlay(
          isLoading: _isLoading,
          status: _uploadStatus,
          child: Stack(
            children: [
              Form(
                key: _formKey,
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildInfoTab(isDark),
                    _buildPricingTab(isDark),
                    _buildContentTab(isDark),
                    _buildPublishingTab(isDark),
                  ],
                ),
              ),
              const BackgroundUploadOverlay(),
            ],
          ),
        ),
      ),
    ));
  }

  Widget _buildInfoTab(bool isDark) => SingleChildScrollView(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
    physics: const BouncingScrollPhysics(),
    child: Column(
      children: [
        _buildSection(isDark, 'الهوية البصرية والمظهر 🎨', Column(
          children: [
            _buildImagePicker(isDark),
            const SizedBox(height: 24),
            _buildField(_titleController, 'اسم الكورس التعليمي', Icons.title_rounded, isDark),
            const SizedBox(height: 16),
            _buildField(_shortDescController, 'وصف جذاب ومختصر (يظهر في القائمة)', Icons.bolt_rounded, isDark),
            const SizedBox(height: 16),
            _buildField(_longDescController, 'شرح تفصيلي للمادة العلمية', Icons.description_rounded, isDark, maxLines: 5),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(child: _buildField(_introVideoUrlController, 'رابط فيديو المقدمة (اختياري)', Icons.play_circle_fill_rounded, isDark)),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.cloud_upload_rounded, color: AppTheme.primaryColor),
                  onPressed: _pickAndUploadIntroVideo,
                  tooltip: 'رفع فيديو مقدمة',
                ),
                if (_introVideoUrlController.text.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.visibility_rounded, color: Colors.green),
                    onPressed: () => _previewVideo(CourseItem(id: 'intro', title: 'فيديو المقدمة', type: CourseItemType.video, url: _introVideoUrlController.text)),
                    tooltip: 'معاينة فيديو المقدمة',
                  ),
              ],
            ),
          ],
        )),
        const SizedBox(height: 24),
        _buildSection(isDark, 'تصنيف المادة العلمية 📚', Column(
          children: [
             _buildField(_doctorNameController, 'اسم المدرس / المحاضر', Icons.person_rounded, isDark),
             const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(child: _buildSmartDropdownField(controller: _stageController, label: 'المرحلة', icon: Icons.school_rounded, items: _stages, isDark: isDark, onChanged: () => setState(() {}))),
                  const SizedBox(width: 12),
                  Expanded(child: _buildSmartDropdownField(controller: _yearController, label: 'السنة الدراسية', icon: Icons.calendar_today_rounded, items: _yearsForStage, isDark: isDark)),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(child: _buildSmartDropdownField(controller: _subjectController, label: 'المادة', icon: Icons.book_rounded, items: _subjects, isDark: isDark)),
                  const SizedBox(width: 12),
                  Expanded(child: _buildField(_levelController, 'المستوى/الفصل', Icons.layers_rounded, isDark)),
                ],
              ),
          ],
        )),
        const SizedBox(height: 24),
        _buildSection(isDark, 'الفئة المستهدفة الدقيقة والسن 🎯', Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'حدد الفئات المستهدفة من شجرة التصنيف (يمكنك اختيار أكثر من فئة):',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.grey),
            ),
            const SizedBox(height: 12),
            _buildTargetingNodesPicker(isDark),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _buildField(
                    _targetAgeMinController,
                    'الحد الأدنى للسن (سنوات)',
                    Icons.child_care_rounded,
                    isDark,
                    isNumber: true,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildField(
                    _targetAgeMaxController,
                    'الحد الأقصى للسن (سنوات)',
                    Icons.escalator_warning_rounded,
                    isDark,
                    isNumber: true,
                  ),
                ),
              ],
            ),
          ],
        )),
      ],
    ),
  );

  Widget _buildPricingTab(bool isDark) => SingleChildScrollView(
    padding: const EdgeInsets.all(16),
    child: _buildSection(isDark, 'إعدادات التسعير والاشتراك 💸', Column(
      children: [
        SwitchListTile.adaptive(
          title: const Text('كورس مجاني بالكامل', style: TextStyle(fontWeight: FontWeight.bold)),
          subtitle: const Text('سيتمكن جميع الطلاب من الدخول دون دفع'),
          value: _isFree,
          onChanged: (v) => setState(() { _isFree = v; _isDirty = true; }),
          activeColor: Colors.green,
        ),
        if (!_isFree) ...[
          const Divider(),
          const SizedBox(height: 16),
          _buildField(_priceController, 'سعر الكورس (EGP)', Icons.payments_rounded, isDark, isNumber: true),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _buildField(_discountPercentController, 'نسبة الخصم (%)', Icons.percent_rounded, isDark, isNumber: true)),
              const SizedBox(width: 12),
              Expanded(child: _buildField(_discountedPriceController, 'السعر بعد الخصم', Icons.sell_rounded, isDark, isNumber: true, enabled: false)),
            ],
          ),
        ],
      ],
    )),
  );

  Widget _buildPublishingTab(bool isDark) => SingleChildScrollView(
    padding: const EdgeInsets.all(16),
    child: Column(
      children: [
        _buildSection(isDark, 'حالة النشر والظهور 👁️', Column(
          children: [
            SwitchListTile.adaptive(
              title: const Text('نشر الكورس', style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: const Text('يظهر الكورس للطلاب في المتجر'),
              value: _isPublished,
              onChanged: (v) => setState(() { _isPublished = v; _isDirty = true; }),
            ),
            const Divider(),
            SwitchListTile.adaptive(
              title: const Text('كورس خاص (مخفي)', style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: const Text('لا يظهر في البحث، يتطلب رابط مباشر أو إضافة يدوية'),
              value: _isPrivate,
              onChanged: (v) => setState(() { _isPrivate = v; _isDirty = true; }),
              activeColor: Colors.orange,
            ),
             const Divider(),
            SwitchListTile.adaptive(
              title: const Text('دراسة متسلسلة', style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: const Text('يجب إنهاء الدرس الحالي لفتح التالي'),
              value: _isSequential,
              onChanged: (v) => setState(() { _isSequential = v; _isDirty = true; }),
              activeColor: Colors.purple,
            ),
          ],
        )),
      ],
    ),
  );

  Widget _buildImagePicker(bool isDark) {
    return GestureDetector(
      onTap: _pickAndUploadCover,
      child: Container(
        width: double.infinity,
        height: 240,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark 
              ? [AppTheme.surfaceDark, AppTheme.backgroundDark]
              : [const Color(0xFFF8FAFC), Colors.white],
          ),
          border: Border.all(
            color: _coverUrlController.text.isNotEmpty ? AppTheme.primaryColor.withValues(alpha: 0.3) : (isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
            width: 2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.05),
              blurRadius: 20,
              offset: const Offset(0, 10),
            )
          ],
          image: _coverUrlController.text.isNotEmpty 
              ? DecorationImage(
                  image: NetworkImage(_coverUrlController.text), 
                  fit: BoxFit.cover,
                ) 
              : null,
        ),
        child: Stack(
          children: [
            if (_coverUrlController.text.isEmpty)
              Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryColor.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.add_photo_alternate_rounded, size: 48, color: AppTheme.primaryColor),
                    ),
                    const SizedBox(height: 16),
                    const Text('اضغط لرفع غلاف الكورس 🖼️', style: TextStyle(color: AppTheme.primaryColor, fontWeight: FontWeight.w900, fontSize: 16)),
                    const SizedBox(height: 4),
                    Text('المقاس المفضل 16:9 للحصول على أفضل جودة', style: TextStyle(color: Colors.grey.withValues(alpha: 0.8), fontSize: 11)),
                  ],
                ),
              )
            else
              Positioned(
                bottom: 16,
                right: 16,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.black87,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.edit_rounded, color: Colors.white, size: 16),
                      SizedBox(width: 8),
                      Text('تغيير الغلاف', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ).animate().scale(duration: 400.ms, curve: Curves.easeOutBack),
    );
  }
  
  Widget _buildContentTab(bool isDark) {
    return Column(
      children: [
        Container(
          width: double.infinity,
          margin: const EdgeInsets.all(12),
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [AppTheme.primaryColor, AppTheme.primaryColor.withValues(alpha: 0.5)]),
            borderRadius: BorderRadius.circular(24),
            boxShadow: [BoxShadow(color: AppTheme.primaryColor.withValues(alpha: 0.3), blurRadius: 20, offset: const Offset(0, 10))],
          ),
          child: ElevatedButton.icon(
            onPressed: _addWeek, 
            icon: const Icon(Icons.add_circle_outline_rounded, size: 24), 
            label: const Text('إضافة أسبوع أو وحدة جديدة 🗓️', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)), 
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(double.infinity, 64), 
              backgroundColor: isDark ? AppTheme.surfaceDark : Colors.white,
              foregroundColor: AppTheme.primaryColor,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            ),
          ),
        ),
        Expanded(
          child: _weeks.isEmpty 
            ? _buildEmptyState(isDark)
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                physics: const BouncingScrollPhysics(),
                itemCount: _weeks.length, 
                itemBuilder: (context, i) => _buildWeekCard(i, _weeks[i], isDark)
                    .animate()
                    .fadeIn(duration: 400.ms, delay: (i * 100).ms)
                    .slideY(begin: 0.1, curve: Curves.easeOutQuad),
              ),
        ),
        _buildStorageInsights(isDark),
      ],
    );
  }

  Widget _buildStorageInsights(bool isDark) {
    int totalFiles = _weeks.fold(0, (sum, w) => sum + w.items.where((i) => i.url != null && i.url!.isNotEmpty).length);
    int pendingFiles = _weeks.fold(0, (sum, w) => sum + w.items.where((i) => i.url == null || i.url!.isEmpty).length);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? AppTheme.surfaceDark : Colors.white,
        border: Border(top: BorderSide(color: isDark ? Colors.white10 : Colors.black12)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            _insightItem(Icons.folder_zip_rounded, '$totalFiles ملفات نشطة', Colors.blue, isDark),
            const SizedBox(width: 20),
            _insightItem(Icons.pending_actions_rounded, '$pendingFiles بانتظار الرفع', Colors.orange, isDark),
            const Spacer(),
            Text('نظام المراجعة الذكي نشط ✨', style: TextStyle(fontSize: 10, color: Colors.grey.withValues(alpha: 0.6), fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  Widget _insightItem(IconData icon, String label, Color color, bool isDark) {
    return Row(
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 8),
        Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: isDark ? Colors.white70 : Colors.black87)),
      ],
    );
  }


  Widget _buildEmptyState(bool isDark) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(color: AppTheme.primaryColor.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(32)),
              child: Icon(Icons.auto_stories_rounded, size: 80, color: AppTheme.primaryColor.withValues(alpha: 0.3)),
            ),
            const SizedBox(height: 32),
            Text('المنهج الدراسي فارغ 📖', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: isDark ? Colors.white70 : Colors.black87)),
            const SizedBox(height: 12),
            const Text('ابدأ ببناء رحلة الطالب التعليمية وتقسيم المنهج إلى وحدات وأسابيع الآن.', 
              textAlign: TextAlign.center, style: TextStyle(color: Colors.grey, height: 1.6, fontSize: 13)),
          ],
        ),
      ),
    );
  }

  Widget _buildWeekCard(int weekIdx, CourseWeek week, bool isDark) {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: isDark ? AppTheme.surfaceDark.withValues(alpha: 0.5) : Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(
          color: isDark ? Colors.white.withValues(alpha: 0.05) : AppTheme.primaryColor.withValues(alpha: 0.1),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.04),
            blurRadius: 20,
            offset: const Offset(0, 10),
          )
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            key: PageStorageKey(week.id), // ✅ حفظ حالة الفتح/الإغلاق عند الـ Rebuild
            initiallyExpanded: week.id == _lastAddedWeekId || (weekIdx == 0 && _weeks.length == 1),
            backgroundColor: Colors.transparent,
            collapsedBackgroundColor: Colors.transparent,
            tilePadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            title: Text(
              week.title,
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18, letterSpacing: -0.5),
            ),
            leading: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [AppTheme.primaryColor.withValues(alpha: 0.2), AppTheme.primaryColor.withValues(alpha: 0.05)]),
                borderRadius: BorderRadius.circular(15),
              ),
              child: const Icon(Icons.calendar_view_week_rounded, color: AppTheme.primaryColor, size: 24),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (week.availableAt != null)
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Tooltip(
                      message: 'مجدول للفتح في: ${DateFormat('yyyy/MM/dd HH:mm').format(week.availableAt!)}',
                      child: const Icon(Icons.timer_outlined, size: 16, color: Colors.orange),
                    ),
                  ),
                _circularActionBtn(Icons.edit_note_rounded, Colors.blue, () => _showEditWeekTitleDialog(weekIdx, week.title)),
                const SizedBox(width: 8),
                PopupMenuButton<int>(
                  icon: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: Colors.grey.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
                    child: const Icon(Icons.more_vert_rounded, size: 18, color: Colors.grey),
                  ),
                  onSelected: (val) {
                    if (val == 0) _moveWeek(weekIdx, -1);
                    if (val == 1) _moveWeek(weekIdx, 1);
                    if (val == 2) _confirmDeleteWeek(weekIdx);
                    if (val == 3) _showSchedulingDialog(weekIdx);
                  },
                  itemBuilder: (context) => [
                    PopupMenuItem(value: 0, enabled: weekIdx > 0, child: const Row(children: [Icon(Icons.arrow_upward_rounded, size: 18), SizedBox(width: 10), Text('نقل للأعلى')])),
                    PopupMenuItem(value: 1, enabled: weekIdx < _weeks.length - 1, child: const Row(children: [Icon(Icons.arrow_downward_rounded, size: 18), SizedBox(width: 10), Text('نقل للأسفل')])),
                    const PopupMenuItem(value: 3, child: Row(children: [Icon(Icons.schedule_rounded, size: 18, color: Colors.orange), SizedBox(width: 10), Text('جدولة الفتح')])),
                    const PopupMenuItem(value: 2, child: Row(children: [Icon(Icons.delete_forever_rounded, size: 18, color: Colors.red), SizedBox(width: 10), Text('حذف المحاضرة', style: TextStyle(color: Colors.red))])),
                  ],
                ),
                const SizedBox(width: 12),
                const Icon(Icons.expand_more_rounded),
              ],
            ),
            children: [
              Container(
                width: double.infinity,
                height: 1,
                color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03),
              ),
              if (week.items.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 32),
                  child: Text('لا توجد دروس مضافة لهذا الأسبوع بعد ⌛', 
                    style: TextStyle(color: Colors.grey.withValues(alpha: 0.5), fontSize: 12, fontWeight: FontWeight.bold)),
                )
              else
                ListView.separated(
                  key: PageStorageKey('list_${week.id}'), // ✅ منع تداخل PageStorage مع ExpansionTile
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  itemCount: week.items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, itemIdx) => _buildItemTile(weekIdx, itemIdx, week.items[itemIdx], isDark),
                ),
              _buildAddItemActions(weekIdx, isDark),
            ],
          ),
        ),
      ),
    );
  }

  Widget _circularActionBtn(IconData icon, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: color, size: 18),
      ),
    );
  }

  Widget _buildItemTile(int weekIdx, int itemIdx, CourseItem item, bool isDark) {
    bool isUploading = _uploadingItems.contains(item.id);
    IconData icon; Color color;
    switch (item.type) {
      case CourseItemType.video: icon = Icons.play_circle_fill_rounded; color = Colors.redAccent; break;
      case CourseItemType.pdf: icon = Icons.picture_as_pdf_rounded; color = Colors.orangeAccent; break;
      case CourseItemType.exam: icon = Icons.quiz_rounded; color = Colors.blueAccent; break;
      case CourseItemType.homework: icon = Icons.home_work_rounded; color = Colors.greenAccent; break;
      case CourseItemType.live_session: icon = Icons.videocam_rounded; color = Colors.deepPurpleAccent; break;
      case CourseItemType.audio: icon = Icons.audiotrack_rounded; color = Colors.purpleAccent; break;
      case CourseItemType.external_link: icon = Icons.link_rounded; color = Colors.teal; break;
      case CourseItemType.article: icon = Icons.article_rounded; color = Colors.indigoAccent; break;
      case CourseItemType.quiz: icon = Icons.assignment_rounded; color = Colors.lightBlue; break;
    }

    return Container(
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.03) : Colors.grey.shade50,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.03)),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), // تقليل البادينج
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: color, size: 22),
        ),
        title: Text(
          item.title, 
          maxLines: 1, // جعل الاسم في سطر واحد
          overflow: TextOverflow.ellipsis, // وضع نقاط إذا كان الاسم طويلاً
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
        ),
        subtitle: isUploading 
          ? const Padding(
              padding: EdgeInsets.only(top: 4),
              child: LinearProgressIndicator(minHeight: 2), // شريط تحميل أنحف
            )
          : Row(
              children: [
                Icon(
                  item.url == null || item.url!.isEmpty ? Icons.info_outline_rounded : Icons.check_circle_rounded,
                  size: 10,
                  color: (item.url == null || item.url!.isEmpty) ? Colors.orange : Colors.green,
                ),
                const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      item.url == null || item.url!.isEmpty ? 'بانتظار الرفع' : 'جاهز للطلاب', 
                      style: TextStyle(
                        fontSize: 10, 
                        color: (item.url == null || item.url!.isEmpty) ? Colors.orange : Colors.green,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (item.canDownload) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                      decoration: BoxDecoration(
                        color: Colors.green.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: Colors.green.withValues(alpha: 0.2)),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.download_done_rounded, size: 8, color: Colors.green),
                          SizedBox(width: 2),
                          Text('تحميل متاح', style: TextStyle(color: Colors.green, fontSize: 8, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ],
              ],
            ),
        trailing: Wrap( // استخدام Wrap بدلاً من Row لمنع الـ Overflow
          spacing: 4,
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (item.url != null && item.url!.isNotEmpty)
              _smallActionCircle(Icons.remove_red_eye_rounded, Colors.blue, () => _previewItem(item)),
            _smallActionCircle(
              item.url == null || item.url!.isEmpty ? Icons.cloud_upload_rounded : Icons.link_rounded, 
              AppTheme.primaryColor, 
              isUploading ? null : () => _showUrlOrFileSourceDialog(weekIdx, itemIdx)
            ),
            _moreActionsBtn(weekIdx, itemIdx, item, isDark),
          ],
        ),
      ),
    ).animate().fadeIn().slideX(begin: 0.1);
  }

  void _showUrlOrFileSourceDialog(int weekIdx, int itemIdx) {
    final item = _weeks[weekIdx].items[itemIdx];
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('إضافة محتوى 📂', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
            const SizedBox(height: 24),
            if (item.type == CourseItemType.exam || item.type == CourseItemType.quiz) ...[
              ListTile(
                leading: const Icon(Icons.quiz_rounded, color: Colors.blueAccent),
                title: const Text('إنشاء أسئلة الاختبار يدوياً داخل المنصة', style: TextStyle(fontWeight: FontWeight.bold)),
                onTap: () {
                  Navigator.pop(context);
                  _showManualExamCreator(weekIdx, itemIdx);
                },
              ),
              const Divider(),
            ],
            ListTile(
              leading: const Icon(Icons.upload_file_rounded, color: AppTheme.primaryColor),
              title: const Text('رفع ملف من الجهاز', style: TextStyle(fontWeight: FontWeight.bold)),
              onTap: () {
                Navigator.pop(context);
                _pickFile(weekIdx, itemIdx);
              },
            ),
            ListTile(
              leading: const Icon(Icons.link_rounded, color: Colors.teal),
              title: const Text('إدخال رابط يدوي (YouTube/Drive/Link)', style: TextStyle(fontWeight: FontWeight.bold)),
              onTap: () {
                Navigator.pop(context);
                _showManualUrlDialog(weekIdx, itemIdx);
              },
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  void _showManualUrlDialog(int weekIdx, int itemIdx) {
    final controller = TextEditingController(text: _weeks[weekIdx].items[itemIdx].url);
    showDialog(
      context: context,
      builder: (context) => Directionality(
        textDirection: ui.TextDirection.rtl,
        child: AlertDialog(
          title: const Text('إدخال رابط المحتوى 🔗'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('ضع رابط الفيديو أو الملف هنا (يدعم YouTube, Drive, Mux, Cloudinary)', 
                style: TextStyle(fontSize: 12, color: Colors.grey)),
              const SizedBox(height: 16),
              TextField(
                controller: controller,
                decoration: const InputDecoration(
                  hintText: 'https://...',
                  border: OutlineInputBorder(),
                ),
                maxLines: 2,
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
            ElevatedButton(
              onPressed: () {
                setState(() {
                  _weeks[weekIdx].items[itemIdx] = _weeks[weekIdx].items[itemIdx].copyWith(url: controller.text.trim());
                  _isDirty = true;
                });
                Navigator.pop(context);
                _saveCourse(isAutoSave: true, forceSilent: true);
              },
              child: const Text('حفظ الرابط'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAddItemActions(int weekIdx, bool isDark) {
    return Container(
      margin: const EdgeInsets.all(20),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withOpacity(0.02) : Colors.grey.shade100.withOpacity(0.5),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.02)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('إضافة محتوى سريع لهذا الدرس ➕', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: Colors.grey)),
          const SizedBox(height: 20),
          Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _toolbarBtn(Icons.video_call_rounded, 'فيديو', Colors.redAccent, () => _addItem(weekIdx, CourseItemType.video)),
                  _toolbarBtn(Icons.file_present_rounded, 'ملف PDF', Colors.orangeAccent, () => _addItem(weekIdx, CourseItemType.pdf)),
                  _toolbarBtn(Icons.assignment_rounded, 'اختبار', Colors.blueAccent, () => _addItem(weekIdx, CourseItemType.exam)),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _toolbarBtn(Icons.audiotrack_rounded, 'صوت', Colors.purpleAccent, () => _addItem(weekIdx, CourseItemType.audio)),
                  _toolbarBtn(Icons.link_rounded, 'رابط', Colors.teal, () => _addItem(weekIdx, CourseItemType.external_link)),
                  _toolbarBtn(Icons.home_work_rounded, 'واجب', Colors.greenAccent, () => _addItem(weekIdx, CourseItemType.homework)),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _toolbarBtn(Icons.videocam_rounded, 'بث مباشر', Colors.deepPurpleAccent, () => _addItem(weekIdx, CourseItemType.live_session)),
                  _toolbarBtn(Icons.article_rounded, 'مقال', Colors.indigoAccent, () => _addItem(weekIdx, CourseItemType.article)),
                  _toolbarBtn(Icons.quiz_rounded, 'اختبار قصير', Colors.lightBlue, () => _addItem(weekIdx, CourseItemType.quiz)),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _toolbarBtn(IconData icon, String label, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        width: 80, // ✅ تحديد عرض ثابت بدلاً من Expanded داخل ScrollView أفقي
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [color.withOpacity(0.2), color.withOpacity(0.05)],
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: color.withOpacity(0.2), width: 1.5),
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(height: 8),
            Text(label, 
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900)),
          ],
        ),
      ),
    );
  }

  void _previewItem(CourseItem item) {
    if (item.type == CourseItemType.video) {
      _previewVideo(item);
    } else if (item.type == CourseItemType.pdf) {
      _previewPdf(item);
    }
  }

  void _confirmDeleteWeek(int index) async {
    final confirm = await PremiumDialogs.showAction(context, 'حذف الأسبوع؟ 🗑️', 'سيتم حذف "${_weeks[index].title}" ومحتوياته.');
    if (confirm == true) setState(() { _weeks.removeAt(index); _isDirty = true; });
  }

  void _previewVideo(CourseItem item) {
    if (item.url == null || item.url!.isEmpty) return;

    showDialog(
      context: context,
      builder: (context) => Directionality(
        textDirection: ui.TextDirection.rtl,
        child: Center(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 24),
            constraints: const BoxConstraints(maxWidth: 600), // تحديد عرض أقصى للمعاينة
            decoration: BoxDecoration(
              color: Colors.black,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white10),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.5), blurRadius: 20)],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Row(
                    children: [
                      const Icon(Icons.preview_rounded, color: Colors.blue, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          item.title,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, color: Colors.white54),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  child: SecureVideoPlayer(
                    videoId: item.id,
                    playbackId: item.url!,
                    studentName: 'معاينة الإدارة',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _previewPdf(CourseItem item) {
    if (item.url == null || item.url!.isEmpty) return;
    Navigator.push(context, AppTransitions.fadeScaleRoute(PdfViewScreen(pdfUrl: item.url!, title: item.title)));
  }

  // --- Helper Methods ---

  Widget _buildSection(bool isDark, String title, Widget child) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          child: Text(title, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: AppTheme.primaryColor)),
        ),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 20),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: isDark ? AppTheme.surfaceDark : Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
          ),
          child: child,
        ),
        const SizedBox(height: 20),
      ],
    );
  }

  void _previewAsStudent(BuildContext context) {
    // إنشاء موديل مؤقت بناءً على البيانات الحالية في الشاشة للمعاينة
    final tempCourse = CourseModel(
      id: _activeCourseId ?? 'preview',
      title: _titleController.text.trim().isEmpty ? 'معاينة كورس جديد' : _titleController.text.trim(),
      shortDescription: _shortDescController.text.trim(),
      longDescription: _longDescController.text.trim(),
      coverImageUrl: _coverUrlController.text.trim(),
      introVideoUrl: _introVideoUrlController.text.trim(),
      stage: _stageController.text.trim(),
      year: _yearController.text.trim(),
      subject: _subjectController.text.trim(),
      level: _levelController.text.trim(),
      isFree: _isFree,
      price: double.tryParse(_priceController.text.trim()) ?? 0.0,
      discountedPrice: double.tryParse(_discountedPriceController.text.trim()),
      paymentSystem: 'one_time',
      hasFreeTrial: false,
      isSequential: _isSequential,
      minProgress: 0.0,
      audienceType: 'public',
      enrolledCount: 0,
      isPublished: _isPublished,
      isPrivate: _isPrivate,
      weeks: _weeks,
      createdAt: DateTime.now(),
      teacherName: _doctorNameController.text.trim().isEmpty ? 'المدرس المعتمد' : _doctorNameController.text.trim(),
    );

    Navigator.push(
      context,
      AppTransitions.fadeScaleRoute(CourseDetailsScreen(course: tempCourse, heroTag: 'preview_${tempCourse.id}')),
    );
  }

  Widget _buildField(TextEditingController controller, String label, IconData icon, bool isDark, {int maxLines = 1, bool isNumber = false, bool enabled = true}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: controller,
        maxLines: maxLines,
        enabled: enabled,
        keyboardType: isNumber ? TextInputType.number : TextInputType.text,
        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: enabled ? null : Colors.grey),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: TextStyle(color: isDark ? Colors.white38 : Colors.black45, fontSize: 13),
          prefixIcon: Icon(icon, size: 20, color: AppTheme.primaryColor.withValues(alpha: enabled ? 1 : 0.5)),
          filled: true,
          fillColor: isDark ? Colors.white.withValues(alpha: 0.03) : Colors.black.withValues(alpha: 0.02),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: const BorderSide(color: AppTheme.primaryColor, width: 1.5)),
          contentPadding: const EdgeInsets.all(18),
        ),
      ),
    );
  }

  Widget _buildSmartDropdownField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required List<String> items,
    required bool isDark,
    VoidCallback? onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: DropdownButtonFormField<String>(
        isExpanded: true,
        value: items.contains(controller.text) ? controller.text : null,
        onChanged: (v) {
          if (v != null) {
            controller.text = v;
            if (onChanged != null) onChanged();
            setState(() { _isDirty = true; });
          }
        },
        items: items.map((e) => DropdownMenuItem(value: e, child: Text(e, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)))).toList(),
        style: TextStyle(color: isDark ? Colors.white : Colors.black87, fontWeight: FontWeight.bold),
        dropdownColor: isDark ? AppTheme.surfaceDark : Colors.white,
        decoration: InputDecoration(
          labelText: label,
          labelStyle: TextStyle(color: isDark ? Colors.white38 : Colors.black45, fontSize: 12),
          prefixIcon: Icon(icon, size: 18, color: AppTheme.primaryColor),
          filled: true,
          fillColor: isDark ? Colors.white.withValues(alpha: 0.03) : Colors.black.withValues(alpha: 0.02),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        ),
      ),
    );
  }

  Widget _smallActionCircle(IconData icon, Color color, VoidCallback? onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.1), shape: BoxShape.circle),
        child: Icon(icon, color: color, size: 16),
      ),
    );
  }

  Widget _moreActionsBtn(int weekIdx, int itemIdx, CourseItem item, bool isDark) {
    return PopupMenuButton<int>(
      icon: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(color: Colors.grey.withValues(alpha: 0.1), shape: BoxShape.circle),
        child: const Icon(Icons.more_vert_rounded, color: Colors.grey, size: 16),
      ),
      onSelected: (val) {
        if (val == 0) _moveItem(weekIdx, itemIdx, -1);
        if (val == 1) _moveItem(weekIdx, itemIdx, 1);
        if (val == 2) _showMoveItemDialog(weekIdx, itemIdx);
        if (val == 4) _showEditItemTitleDialog(weekIdx, itemIdx, item.title);
        if (val == 3) setState(() { _weeks[weekIdx].items.removeAt(itemIdx); _isDirty = true; });
        if (val == 5) setState(() { _weeks[weekIdx].items[itemIdx] = item.copyWith(canDownload: !item.canDownload); _isDirty = true; });
      },
      itemBuilder: (context) => [
        PopupMenuItem(value: 5, child: Row(children: [Icon(item.canDownload ? Icons.download_done_rounded : Icons.download_for_offline_rounded, size: 18, color: item.canDownload ? Colors.green : Colors.grey), const SizedBox(width: 10), Text(item.canDownload ? 'التحميل مسموح' : 'التحميل ممنوع')])),
        PopupMenuItem(value: 0, enabled: itemIdx > 0, child: const Row(children: [Icon(Icons.arrow_upward_rounded, size: 18), SizedBox(width: 10), Text('تحريك للأعلى')])),
        PopupMenuItem(value: 1, enabled: itemIdx < _weeks[weekIdx].items.length - 1, child: const Row(children: [Icon(Icons.arrow_downward_rounded, size: 18), SizedBox(width: 10), Text('تحريك للأسفل')])),
        const PopupMenuItem(value: 2, child: Row(children: [Icon(Icons.move_down_rounded, size: 18, color: Colors.blue), SizedBox(width: 10), Text('نقل لمحاضرة أخرى')])),
        const PopupMenuItem(value: 4, child: Row(children: [Icon(Icons.edit_note_rounded, size: 18, color: Colors.orange), SizedBox(width: 10), Text('تعديل الاسم')])),
        const PopupMenuItem(value: 3, child: Row(children: [Icon(Icons.delete_outline_rounded, size: 18, color: Colors.red), SizedBox(width: 10), Text('حذف', style: TextStyle(color: Colors.red))])),
      ],
    );
  }

  Future<bool?> _showPreviewDialog(String name, Uint8List bytes, {bool isLocal = false}) async {
    return true; 
  }

  Widget _buildTargetingNodesPicker(bool isDark) {
    final selectedNodes = _allTargetNodes.where((n) => _selectedTargetNodeIds.contains(n.id)).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (selectedNodes.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? Colors.white.withValues(alpha: 0.02) : Colors.black.withValues(alpha: 0.02),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: isDark ? Colors.white10 : Colors.black12),
            ),
            child: const Row(
              children: [
                Icon(Icons.info_outline, color: Colors.orange, size: 20),
                SizedBox(width: 8),
                Expanded(
                  child: Text('لم يتم تحديد فئات مستهدفة مخصصة. هذا الكورس سيكون عاماً لجميع الطلاب.', style: TextStyle(fontSize: 12, color: Colors.grey)),
                ),
              ],
            ),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: selectedNodes.map((node) {
              String displayName = node.name;
              if (node.parentId != null) {
                final parent = _allTargetNodes.firstWhere((n) => n.id == node.parentId, orElse: () => node);
                if (parent != node) {
                  displayName = '${parent.name} ➔ ${node.name}';
                }
              }
              return Chip(
                label: Text(displayName, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                backgroundColor: AppTheme.primaryColor.withValues(alpha: 0.1),
                side: const BorderSide(color: AppTheme.primaryColor),
                deleteIcon: const Icon(Icons.close, size: 16, color: Colors.red),
                onDeleted: () {
                  setState(() {
                    _selectedTargetNodeIds.remove(node.id);
                    _isDirty = true;
                  });
                },
              );
            }).toList(),
          ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => _showTargetNodesSelectionDialog(isDark),
          icon: const Icon(Icons.add_circle_outline, size: 18),
          label: const Text('إضافة / تعديل الفئات المستهدفة'),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppTheme.primaryColor,
            side: const BorderSide(color: AppTheme.primaryColor),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      ],
    );
  }

  void _showTargetNodesSelectionDialog(bool isDark) {
    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            List<Widget> buildDialogTree(String? parentId, int depth) {
              final children = _allTargetNodes.where((n) => n.parentId == parentId).toList();
              children.sort((a, b) => a.displayOrder.compareTo(b.displayOrder));

              return children.map((node) {
                final hasChildren = _allTargetNodes.any((n) => n.parentId == node.id);
                final isSelected = _selectedTargetNodeIds.contains(node.id);

                return Padding(
                  padding: EdgeInsets.only(right: depth * 16.0),
                  child: Column(
                    children: [
                      CheckboxListTile(
                        controlAffinity: ListTileControlAffinity.leading,
                        title: Text(
                          node.name,
                          style: TextStyle(
                            fontWeight: depth == 0 ? FontWeight.bold : FontWeight.normal,
                            fontSize: depth == 0 ? 15 : 14,
                            color: Colors.white,
                          ),
                        ),
                        subtitle: (node.nameEn != null && node.nameEn!.isNotEmpty)
                            ? Text(node.nameEn!, style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 11))
                            : null,
                        value: isSelected,
                        activeColor: AppTheme.primaryColor,
                        onChanged: (val) {
                          setDialogState(() {
                            if (val == true) {
                              _selectedTargetNodeIds.add(node.id);
                            } else {
                              _selectedTargetNodeIds.remove(node.id);
                            }
                            _isDirty = true;
                          });
                          setState(() {});
                        },
                      ),
                      if (hasChildren) ...buildDialogTree(node.id, depth + 1),
                    ],
                  ),
                );
              }).toList();
            }

            final rootNodes = _allTargetNodes.where((n) => n.parentId == null).toList();

            return Directionality(
              textDirection: ui.TextDirection.rtl,
              child: AlertDialog(
                backgroundColor: AppTheme.surfaceDark,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                title: const Text(
                  'اختر الفئات المستهدفة 🎯',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                ),
                content: SizedBox(
                  width: double.maxFinite,
                  height: MediaQuery.of(context).size.height * 0.6,
                  child: rootNodes.isEmpty
                      ? const Center(child: Text('لا توجد فئات تصنيف مضافة بعد.', style: TextStyle(color: Colors.white54)))
                      : ListView(
                          children: buildDialogTree(null, 0),
                        ),
                ),
                actions: [
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryColor,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () => Navigator.pop(context),
                    child: const Text('تم', style: TextStyle(color: Colors.white)),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

