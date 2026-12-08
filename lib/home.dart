import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'login.dart';

const Color primary = Color(0xFF650914);
const Color darkPrimary = Color(0xFF43000B);
const Color accent = Color(0xFF9E1830);
const Color background = Color(0xFFF7EFE5);
const Color lightCard = Color(0xFFFFF8F0);
const Color gold = Color(0xFFE6B566);

class FirebaseEvent {
  final String id;
  final String title;
  final String category;
  final String date;
  final String time;
  final String venue;
  final String description;
  final int capacity;
  final int registeredCount;
  final int registrationFee;
  final String image;

  FirebaseEvent({
    required this.id,
    required this.title,
    required this.category,
    required this.date,
    required this.time,
    required this.venue,
    required this.description,
    required this.capacity,
    required this.registeredCount,
    required this.registrationFee,
    required this.image,
  });

  factory FirebaseEvent.fromFirestore(
      DocumentSnapshot<Map<String, dynamic>> doc,
      ) {
    final data = doc.data() ?? {};

    return FirebaseEvent(
      id: doc.id,
      title: data['title']?.toString() ?? '',
      category: data['category']?.toString() ?? '',
      date: data['date']?.toString() ?? '',
      time: data['time']?.toString() ?? '',
      venue: data['venue']?.toString() ?? '',
      description: data['description']?.toString() ?? '',
      capacity: (data['capacity'] as num?)?.toInt() ?? 0,
      registeredCount:
      (data['registeredCount'] as num?)?.toInt() ?? 0,
      registrationFee:
      (data['registrationFee'] as num?)?.toInt() ?? 500,
      image: data['image']?.toString() ?? '',
    );
  }
}


/// Displays an event's saved Firebase image URL or local asset path.
/// If an image is missing/unavailable, it shows a polished category-based fallback.
Widget _eventArtwork(FirebaseEvent event, {double height = 122}) {
  final source = event.image.trim();
  final category = event.category.toLowerCase();
  final defaultAsset = category.contains('music')
      ? 'assets/images/music_event.jpeg'
      : category.contains('sport')
      ? 'assets/images/sports_event.jpeg'
      : category.contains('cultural')
      ? 'assets/images/cultural_event.jpeg'
      : category.contains('tech')
      ? 'assets/images/technical_event.jpeg'
      : category.contains('academic')
      ? 'assets/images/academic_event.jpeg'
      : '';

  Widget iconFallback() => Container(
    height: height,
    width: double.infinity,
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        colors: [Color(0xFF2B0710), Color(0xFF650914), Color(0xFF9E1830)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
    ),
    child: Stack(
      fit: StackFit.expand,
      children: [
        Positioned(right: -18, top: -24, child: Icon(_eventCategoryArtworkIcon(event.category), size: height * 1.05, color: Colors.white.withValues(alpha: 0.07))),
        Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 62, height: 62,
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.12), shape: BoxShape.circle, border: Border.all(color: gold.withValues(alpha: 0.8))),
              child: Icon(_eventCategoryArtworkIcon(event.category), color: gold, size: 32),
            ),
            const SizedBox(height: 8),
            Text('${event.category.isEmpty ? 'UNIVERSITY' : event.category.toUpperCase()} EVENTS', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, letterSpacing: 1.1, fontSize: 11)),
          ]),
        ),
      ],
    ),
  );

  Widget localFallback() {
    if (defaultAsset.isEmpty) return iconFallback();
    return SizedBox(
      width: double.infinity,
      height: height,
      child: Image.asset(
        defaultAsset,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => iconFallback(),
      ),
    );
  }

  if (source.isEmpty) return localFallback();
  final isRemote = source.startsWith('https://') || source.startsWith('http://');
  return SizedBox(
    width: double.infinity,
    height: height,
    child: Image(
      image: isRemote ? NetworkImage(source) : AssetImage(source) as ImageProvider,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) => localFallback(),
    ),
  );
}

IconData _eventCategoryArtworkIcon(String category) {
  final value = category.toLowerCase();
  if (value.contains('sport')) return Icons.sports_soccer_rounded;
  if (value.contains('music')) return Icons.music_note_rounded;
  if (value.contains('cultural')) return Icons.theater_comedy_rounded;
  if (value.contains('tech')) return Icons.computer_rounded;
  if (value.contains('academic')) return Icons.school_rounded;
  if (value.contains('workshop')) return Icons.build_circle_rounded;
  return Icons.event_rounded;
}


class HomePage extends StatefulWidget {
  final String email;

  const HomePage({
    super.key,
    required this.email,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final FirebaseAuth auth = FirebaseAuth.instance;
  final FirebaseFirestore firestore = FirebaseFirestore.instance;
  final TextEditingController searchController = TextEditingController();

  int selectedBottomIndex = 0;
  String selectedCategory = 'All';
  String searchText = '';

  bool isLoading = true;
  bool isRegistering = false;
  bool isUploadingProfilePhoto = false;

  List<FirebaseEvent> events = [];
  Map<String, dynamic>? studentData;

  final Set<String> savedEventIds = {};
  final Set<String> interestedEventIds = {};
  final Set<String> registeredEventIds = {};
  final Map<String, String> registrationStatuses = {};
  final Map<String, String> registrationIds = {};
  final Map<String, String> registrationPaymentMethods = {};
  final Map<String, String> registrationRoles = {};
  final Map<String, bool> registrationCertificates = {};

  final List<String> categories = [
    'All',
    'Music',
    'Academic',
    'Sports',
    'Cultural',
    'Technical',
  ];

  @override
  void initState() {
    super.initState();
    _loadEverything();

  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Future<void> _loadEverything() async {
    try {
      await _loadStudent();
      await _loadEvents();
      await _loadStudentEventData();

      if (!mounted) return;

      setState(() {
        isLoading = false;
      });
    } catch (e) {
      debugPrint('Dashboard loading error: $e');

      if (!mounted) return;

      setState(() {
        isLoading = false;
      });

      _showMessage('Unable to load dashboard data.');
    }
  }

  Future<void> _loadStudent() async {
    final user = auth.currentUser;
    if (user == null) return;

    final snapshot =
    await firestore.collection('students').doc(user.uid).get();

    if (snapshot.exists) {
      studentData = snapshot.data();
    }
  }

  Future<void> _loadEvents() async {
    final snapshot = await firestore.collection('events').get();

    if (snapshot.docs.isEmpty) {
      await _seedEvents();
    }

    // Add this one-time certificate-testing event even when events already
    // exist in Firestore (the normal seed list runs only for an empty collection).
    await _ensureCertificateTestEvent();
    await _ensure2027Events();

    final updatedSnapshot =
    await firestore.collection('events').get();

    events = updatedSnapshot.docs
        .map(FirebaseEvent.fromFirestore)
        .toList();
  }

  Future<void> _loadStudentEventData() async {
    final user = auth.currentUser;
    if (user == null) return;

    final savedSnapshot = await firestore
        .collection('students')
        .doc(user.uid)
        .collection('savedEvents')
        .get();

    final interestedSnapshot = await firestore
        .collection('students')
        .doc(user.uid)
        .collection('interestedEvents')
        .get();

    final registrationSnapshot = await firestore
        .collection('registrations')
        .where('studentUid', isEqualTo: user.uid)
        .get();

    savedEventIds
      ..clear()
      ..addAll(savedSnapshot.docs.map((doc) => doc.id));

    interestedEventIds
      ..clear()
      ..addAll(interestedSnapshot.docs.map((doc) => doc.id));

    registeredEventIds.clear();
    registrationStatuses.clear();
    registrationIds.clear();
    registrationPaymentMethods.clear();
    registrationRoles.clear();
    registrationCertificates.clear();

    for (final doc in registrationSnapshot.docs) {
      final data = doc.data();
      final eventId = data['eventId']?.toString() ?? '';
      if (eventId.isEmpty) continue;

      registeredEventIds.add(eventId);
      registrationIds[eventId] = doc.id;
      registrationStatuses[eventId] =
          data['status']?.toString() ?? 'Pending Approval';
      registrationPaymentMethods[eventId] = data['paymentMethod']?.toString() ?? 'Not recorded';
      registrationRoles[eventId] = data['registrationRole']?.toString() ?? 'Audience';
      registrationCertificates[eventId] = data['participationConfirmed'] == true && data['certificateEligible'] == true;
    }
  }

  Future<void> _ensureCertificateTestEvent() async {
    const testTitle = 'Certificate Test Event';

    final existing = await firestore
        .collection('events')
        .where('title', isEqualTo: testTitle)
        .limit(1)
        .get();

    if (existing.docs.isNotEmpty) return;

    await firestore.collection('events').add({
      'title': testTitle,
      'category': 'Academic',
      'date': '22 October 2026',
      'time': '11:00 AM',
      'venue': 'Seminar Hall',
      'description':
      'A test event for checking the university participation certificate workflow.',
      'capacity': 100,
      'registeredCount': 0,
      'registrationFee': 0,
      'image': 'assets/images/academic_event.jpeg',
      'createdAt': FieldValue.serverTimestamp(),
      'isCertificateTestEvent': true,
    });
  }

  Future<void> _ensure2027Events() async {
    final eventData = <Map<String, dynamic>>[
      {
        'title': 'New Year Cultural Celebration',
        'category': 'Cultural',
        'date': '10 January 2027',
        'time': '5:00 PM',
        'venue': 'Main Auditorium',
        'description': 'Celebrate the new year with student performances, music and cultural activities.',
        'capacity': 500,
        'registeredCount': 0,
        'registrationFee': 0,
        'image': 'assets/images/cultural_event.jpeg',
      },
      {
        'title': 'Inter College Sports Meet',
        'category': 'Sports',
        'date': '24 January 2027',
        'time': '9:00 AM',
        'venue': 'University Ground',
        'description': 'A university sports meet featuring team and individual competitions.',
        'capacity': 300,
        'registeredCount': 0,
        'registrationFee': 100,
        'image': 'assets/images/sports_event.jpeg',
      },
      {
        'title': 'Republic Day Celebration',
        'category': 'Cultural',
        'date': '26 January 2027',
        'time': '8:30 AM',
        'venue': 'Main Auditorium',
        'description': 'Join the university community for a special Republic Day programme.',
        'capacity': 600,
        'registeredCount': 0,
        'registrationFee': 0,
        'image': 'assets/images/cultural_event.jpeg',
      },
      {
        'title': 'Annual Coding Challenge 2027',
        'category': 'Technical',
        'date': '6 February 2027',
        'time': '10:00 AM',
        'venue': 'Computer Lab',
        'description': 'Show your programming skills by solving interesting coding problems.',
        'capacity': 120,
        'registeredCount': 0,
        'registrationFee': 50,
        'image': 'assets/images/technical_event.jpeg',
      },
      {
        'title': 'AI and Innovation Workshop',
        'category': 'Technical',
        'date': '20 February 2027',
        'time': '11:00 AM',
        'venue': 'Innovation Centre',
        'description': 'Explore artificial intelligence, new ideas and practical technology applications.',
        'capacity': 150,
        'registeredCount': 0,
        'registrationFee': 100,
        'image': 'assets/images/technical_event.jpeg',
      },
      {
        'title': 'Research and Project Expo 2027',
        'category': 'Academic',
        'date': '6 March 2027',
        'time': '10:00 AM',
        'venue': 'Seminar Hall',
        'description': 'Students present their research, creative ideas and academic projects.',
        'capacity': 250,
        'registeredCount': 0,
        'registrationFee': 0,
        'image': 'assets/images/academic_event.jpeg',
      },
      {
        'title': 'Battle of Bands 2027',
        'category': 'Music',
        'date': '20 March 2027',
        'time': '5:30 PM',
        'venue': 'Open Air Theatre',
        'description': 'University bands perform live and compete in a celebration of music.',
        'capacity': 350,
        'registeredCount': 0,
        'registrationFee': 150,
        'image': 'assets/images/music_event.jpeg',
      },
      {
        'title': 'Annual Debate Competition',
        'category': 'Academic',
        'date': '3 April 2027',
        'time': '11:00 AM',
        'venue': 'Main Auditorium',
        'description': 'Share ideas and build communication skills in an inter-department debate.',
        'capacity': 200,
        'registeredCount': 0,
        'registrationFee': 0,
        'image': 'assets/images/academic_event.jpeg',
      },
      {
        'title': 'University Dance Festival',
        'category': 'Cultural',
        'date': '17 April 2027',
        'time': '6:00 PM',
        'venue': 'Main Auditorium',
        'description': 'Enjoy energetic group and solo dance performances by university students.',
        'capacity': 450,
        'registeredCount': 0,
        'registrationFee': 100,
        'image': 'assets/images/cultural_event.jpeg',
      },
      {
        'title': 'Web Development Workshop 2027',
        'category': 'Technical',
        'date': '8 May 2027',
        'time': '10:00 AM',
        'venue': 'Computer Lab',
        'description': 'Learn the fundamentals of building modern and responsive websites.',
        'capacity': 100,
        'registeredCount': 0,
        'registrationFee': 50,
        'image': 'assets/images/technical_event.jpeg',
      },
      {
        'title': 'University Music Night 2027',
        'category': 'Music',
        'date': '22 May 2027',
        'time': '6:00 PM',
        'venue': 'Main Auditorium',
        'description': 'An evening of live music, student artists and entertainment.',
        'capacity': 500,
        'registeredCount': 0,
        'registrationFee': 200,
        'image': 'assets/images/music_event.jpeg',
      },
    ];

    final collection = firestore.collection('events');
    final batch = firestore.batch();
    var addedCount = 0;

    for (final data in eventData) {
      final existing = await collection
          .where('title', isEqualTo: data['title'])
          .limit(1)
          .get();
      if (existing.docs.isNotEmpty) continue;

      final ref = collection.doc();
      batch.set(ref, {
        ...data,
        'createdAt': FieldValue.serverTimestamp(),
      });
      addedCount++;
    }

    if (addedCount > 0) {
      await batch.commit();
    }
  }

  Future<void> _seedEvents() async {
    final eventData = <Map<String, dynamic>>[
      {
        'title': 'University Music Night',
        'category': 'Music',
        'date': '10 October 2026',
        'time': '6:00 PM',
        'venue': 'Main Auditorium',
        'description':
        'An exciting evening of live music, performances and student artists.',
        'capacity': 500,
        'registeredCount': 0,
        'image': 'assets/images/music_event.jpeg',
      },
      {
        'title': 'Battle of Bands',
        'category': 'Music',
        'date': '15 October 2026',
        'time': '5:30 PM',
        'venue': 'Open Air Theatre',
        'description':
        'Student bands compete and showcase their musical talent.',
        'capacity': 300,
        'registeredCount': 0,
        'image': 'assets/images/music_event.jpeg',
      },
      {
        'title': 'Acoustic Evening',
        'category': 'Music',
        'date': '20 October 2026',
        'time': '6:30 PM',
        'venue': 'Cultural Hall',
        'description':
        'A relaxing acoustic music evening featuring university students.',
        'capacity': 250,
        'registeredCount': 0,
        'image': 'assets/images/music_event.jpeg',
      },
      {
        'title': 'Singing Competition',
        'category': 'Music',
        'date': '25 October 2026',
        'time': '4:00 PM',
        'venue': 'Music Hall',
        'description':
        'A solo singing competition for talented students.',
        'capacity': 200,
        'registeredCount': 0,
        'image': 'assets/images/music_event.jpeg',
      },
      {
        'title': 'DJ Night',
        'category': 'Music',
        'date': '30 October 2026',
        'time': '7:00 PM',
        'venue': 'University Ground',
        'description':
        'Enjoy an energetic DJ night with music and entertainment.',
        'capacity': 600,
        'registeredCount': 0,
        'image': 'assets/images/music_event.jpeg',
      },
      {
        'title': 'Classical Music Evening',
        'category': 'Music',
        'date': '5 November 2026',
        'time': '6:00 PM',
        'venue': 'Main Auditorium',
        'description': 'A beautiful evening celebrating classical music.',
        'capacity': 350,
        'registeredCount': 0,
        'image': 'assets/images/music_event.jpeg',
      },
      {
        'title': 'Indie Music Fest',
        'category': 'Music',
        'date': '12 November 2026',
        'time': '5:00 PM',
        'venue': 'Open Air Theatre',
        'description':
        'Discover independent student musicians and performers.',
        'capacity': 400,
        'registeredCount': 0,
        'image': 'assets/images/music_event.jpeg',
      },
      {
        'title': 'Research Paper Presentation',
        'category': 'Academic',
        'date': '12 October 2026',
        'time': '10:00 AM',
        'venue': 'Seminar Hall',
        'description':
        'Students present their research and academic findings.',
        'capacity': 250,
        'registeredCount': 0,
        'image': 'assets/images/academic_event.jpeg',
      },
      {
        'title': 'Academic Quiz',
        'category': 'Academic',
        'date': '18 October 2026',
        'time': '11:00 AM',
        'venue': 'Room A-101',
        'description': 'An inter-department academic quiz competition.',
        'capacity': 150,
        'registeredCount': 0,
        'image': 'assets/images/academic_event.jpeg',
      },
      {
        'title': 'Career Guidance Seminar',
        'category': 'Academic',
        'date': '22 October 2026',
        'time': '2:00 PM',
        'venue': 'Seminar Hall',
        'description':
        'Experts guide students about career opportunities and skills.',
        'capacity': 300,
        'registeredCount': 0,
        'image': 'assets/images/academic_event.jpeg',
      },
      {
        'title': 'Coding Challenge',
        'category': 'Academic',
        'date': '28 October 2026',
        'time': '10:00 AM',
        'venue': 'Computer Lab',
        'description':
        'Solve programming problems and test your coding skills.',
        'capacity': 100,
        'registeredCount': 0,
        'image': 'assets/images/academic_event.jpeg',
      },
      {
        'title': 'Debate Competition',
        'category': 'Academic',
        'date': '2 November 2026',
        'time': '11:00 AM',
        'venue': 'Main Auditorium',
        'description':
        'An inter-college debate competition on current topics.',
        'capacity': 200,
        'registeredCount': 0,
        'image': 'assets/images/academic_event.jpeg',
      },
      {
        'title': 'Guest Lecture Series',
        'category': 'Academic',
        'date': '8 November 2026',
        'time': '12:00 PM',
        'venue': 'Seminar Hall',
        'description':
        'Industry professionals share knowledge and experience.',
        'capacity': 300,
        'registeredCount': 0,
        'image': 'assets/images/academic_event.jpeg',
      },
      {
        'title': 'Innovation Showcase',
        'category': 'Academic',
        'date': '15 November 2026',
        'time': '10:30 AM',
        'venue': 'Innovation Centre',
        'description':
        'Students showcase innovative academic projects.',
        'capacity': 250,
        'registeredCount': 0,
        'image': 'assets/images/academic_event.jpeg',
      },
      {
        'title': 'Inter College Cricket',
        'category': 'Sports',
        'date': '14 October 2026',
        'time': '9:00 AM',
        'venue': 'University Ground',
        'description':
        'Inter-college cricket tournament for student teams.',
        'capacity': 200,
        'registeredCount': 0,
        'image': 'assets/images/sports_event.jpeg',
      },
      {
        'title': 'Football Championship',
        'category': 'Sports',
        'date': '19 October 2026',
        'time': '8:00 AM',
        'venue': 'Sports Ground',
        'description':
        'University football championship between student teams.',
        'capacity': 200,
        'registeredCount': 0,
        'image': 'assets/images/sports_event.jpeg',
      },
      {
        'title': 'Basketball Tournament',
        'category': 'Sports',
        'date': '24 October 2026',
        'time': '9:00 AM',
        'venue': 'Basketball Court',
        'description':
        'Competitive basketball tournament for university students.',
        'capacity': 150,
        'registeredCount': 0,
        'image': 'assets/images/sports_event.jpeg',
      },
      {
        'title': 'Badminton Championship',
        'category': 'Sports',
        'date': '29 October 2026',
        'time': '10:00 AM',
        'venue': 'Indoor Sports Hall',
        'description': 'Singles and doubles badminton championship.',
        'capacity': 100,
        'registeredCount': 0,
        'image': 'assets/images/sports_event.jpeg',
      },
      {
        'title': 'Table Tennis Tournament',
        'category': 'Sports',
        'date': '4 November 2026',
        'time': '10:00 AM',
        'venue': 'Indoor Sports Hall',
        'description': 'Table tennis competition for students.',
        'capacity': 100,
        'registeredCount': 0,
        'image': 'assets/images/sports_event.jpeg',
      },
      {
        'title': 'Chess Championship',
        'category': 'Sports',
        'date': '10 November 2026',
        'time': '11:00 AM',
        'venue': 'Activity Room',
        'description':
        'Test your strategy and skills in the university chess championship.',
        'capacity': 80,
        'registeredCount': 0,
        'image': 'assets/images/sports_event.jpeg',
      },
      {
        'title': 'Athletics Meet',
        'category': 'Sports',
        'date': '18 November 2026',
        'time': '8:00 AM',
        'venue': 'University Ground',
        'description': 'Track and field events for university students.',
        'capacity': 250,
        'registeredCount': 0,
        'image': 'assets/images/sports_event.jpeg',
      },
      {
        'title': 'Cultural Fest',
        'category': 'Cultural',
        'date': '16 October 2026',
        'time': '5:00 PM',
        'venue': 'Main Auditorium',
        'description':
        'Celebrate culture through dance, music, art and performances.',
        'capacity': 500,
        'registeredCount': 0,
        'image': 'assets/images/cultural_event.jpeg',
      },
      {
        'title': 'Traditional Dance Night',
        'category': 'Cultural',
        'date': '21 October 2026',
        'time': '6:00 PM',
        'venue': 'Open Air Theatre',
        'description':
        'A colourful evening featuring traditional dance performances.',
        'capacity': 350,
        'registeredCount': 0,
        'image': 'assets/images/cultural_event.jpeg',
      },
      {
        'title': 'Fashion Show',
        'category': 'Cultural',
        'date': '27 October 2026',
        'time': '6:30 PM',
        'venue': 'Main Auditorium',
        'description':
        'Students showcase creative fashion and cultural styles.',
        'capacity': 400,
        'registeredCount': 0,
        'image': 'assets/images/cultural_event.jpeg',
      },
      {
        'title': 'Art Exhibition',
        'category': 'Cultural',
        'date': '1 November 2026',
        'time': '11:00 AM',
        'venue': 'Art Gallery',
        'description':
        'Explore artwork created by talented university students.',
        'capacity': 300,
        'registeredCount': 0,
        'image': 'assets/images/cultural_event.jpeg',
      },
      {
        'title': 'Drama Competition',
        'category': 'Cultural',
        'date': '7 November 2026',
        'time': '5:00 PM',
        'venue': 'Drama Hall',
        'description':
        'Student teams compete through creative theatrical performances.',
        'capacity': 250,
        'registeredCount': 0,
        'image': 'assets/images/cultural_event.jpeg',
      },
      {
        'title': 'Poetry Evening',
        'category': 'Cultural',
        'date': '13 November 2026',
        'time': '5:30 PM',
        'venue': 'Literary Hall',
        'description':
        'An evening dedicated to poetry and creative expression.',
        'capacity': 150,
        'registeredCount': 0,
        'image': 'assets/images/cultural_event.jpeg',
      },
      {
        'title': 'Heritage Celebration',
        'category': 'Cultural',
        'date': '20 November 2026',
        'time': '4:00 PM',
        'venue': 'University Ground',
        'description':
        'Celebrate different traditions and cultural heritage.',
        'capacity': 400,
        'registeredCount': 0,
        'image': 'assets/images/cultural_event.jpeg',
      },
      {
        'title': 'Tech Innovation Summit',
        'category': 'Technical',
        'date': '17 October 2026',
        'time': '10:00 AM',
        'venue': 'Innovation Centre',
        'description': 'Explore new technologies and innovative ideas.',
        'capacity': 300,
        'registeredCount': 0,
        'image': 'assets/images/technical_event.jpeg',
      },
      {
        'title': 'Hackathon 2026',
        'category': 'Technical',
        'date': '23 October 2026',
        'time': '9:00 AM',
        'venue': 'Computer Lab',
        'description':
        'Build innovative solutions during this coding hackathon.',
        'capacity': 100,
        'registeredCount': 0,
        'image': 'assets/images/technical_event.jpeg',
      },
      {
        'title': 'AI Workshop',
        'category': 'Technical',
        'date': '31 October 2026',
        'time': '11:00 AM',
        'venue': 'Computer Lab',
        'description':
        'Learn about artificial intelligence and its applications.',
        'capacity': 150,
        'registeredCount': 0,
        'image': 'assets/images/technical_event.jpeg',
      },
      {
        'title': 'Cyber Security Seminar',
        'category': 'Technical',
        'date': '6 November 2026',
        'time': '12:00 PM',
        'venue': 'Seminar Hall',
        'description':
        'Understand modern cybersecurity concepts and practices.',
        'capacity': 250,
        'registeredCount': 0,
        'image': 'assets/images/technical_event.jpeg',
      },
      {
        'title': 'Web Development Workshop',
        'category': 'Technical',
        'date': '11 November 2026',
        'time': '10:00 AM',
        'venue': 'Computer Lab',
        'description': 'Learn modern web development techniques.',
        'capacity': 100,
        'registeredCount': 0,
        'image': 'assets/images/technical_event.jpeg',
      },
      {
        'title': 'Robotics Challenge',
        'category': 'Technical',
        'date': '16 November 2026',
        'time': '9:30 AM',
        'venue': 'Innovation Centre',
        'description':
        'Students demonstrate robotics projects and compete in challenges.',
        'capacity': 100,
        'registeredCount': 0,
        'image': 'assets/images/technical_event.jpeg',
      },
      {
        'title': 'App Development Contest',
        'category': 'Technical',
        'date': '22 November 2026',
        'time': '10:00 AM',
        'venue': 'Computer Lab',
        'description':
        'Create and present innovative mobile applications.',
        'capacity': 100,
        'registeredCount': 0,
        'image': 'assets/images/technical_event.jpeg',
      },
    ];

    final batch = firestore.batch();

    for (final data in eventData) {
      final ref = firestore.collection('events').doc();
      batch.set(
        ref,
        {
          ...data,
          'createdAt': FieldValue.serverTimestamp(),
        },
      );
    }

    await batch.commit();
  }

  DateTime? _parseEventDate(String value) {
    final match = RegExp(r'^(\d{1,2})\s+([A-Za-z]+)\s+(\d{4})$').firstMatch(value.trim());
    if (match == null) return null;

    const months = {
      'january': 1,
      'february': 2,
      'march': 3,
      'april': 4,
      'may': 5,
      'june': 6,
      'july': 7,
      'august': 8,
      'september': 9,
      'october': 10,
      'november': 11,
      'december': 12,
    };

    final day = int.tryParse(match.group(1) ?? '');
    final month = months[(match.group(2) ?? '').toLowerCase()];
    final year = int.tryParse(match.group(3) ?? '');

    if (day == null || month == null || year == null) return null;
    return DateTime(year, month, day);
  }

  // Registration closes automatically when the event date has passed.
  // The event day itself remains open for registration.
  bool _isPastEventDate(String value) {
    final eventDate = _parseEventDate(value);
    if (eventDate == null) return false;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return eventDate.isBefore(today);
  }

  List<FirebaseEvent> get upcomingEvents {
    final now = DateTime.now();

    final list = events.where((event) {
      final date = _parseEventDate(event.date);
      return date == null || !date.isBefore(DateTime(now.year, now.month, now.day));
    }).toList();

    list.sort((a, b) {
      final aDate = _parseEventDate(a.date);
      final bDate = _parseEventDate(b.date);
      if (aDate == null && bDate == null) return 0;
      if (aDate == null) return 1;
      if (bDate == null) return -1;
      return aDate.compareTo(bDate);
    });

    return list;
  }

  List<FirebaseEvent> get filteredEvents {
    final query = searchText.trim().toLowerCase();
    final source = upcomingEvents;

    final matches = source.where((event) {
      final categoryMatches = selectedCategory == 'All' ||
          event.category == selectedCategory;

      final searchMatches = query.isEmpty ||
          event.title.toLowerCase().contains(query) ||
          event.category.toLowerCase().contains(query) ||
          event.venue.toLowerCase().contains(query) ||
          event.date.toLowerCase().contains(query) ||
          event.description.toLowerCase().contains(query);

      return categoryMatches && searchMatches;
    }).toList();

    if (query.isEmpty) {
      return matches.take(5).toList();
    }

    return matches;
  }

  List<FirebaseEvent> get savedEvents => events
      .where((event) => savedEventIds.contains(event.id))
      .toList();

  List<FirebaseEvent> get registeredEvents => events
      .where((event) => registeredEventIds.contains(event.id))
      .toList();

  Future<void> _toggleSaved(FirebaseEvent event) async {
    final user = auth.currentUser;
    if (user == null) return;

    final ref = firestore
        .collection('students')
        .doc(user.uid)
        .collection('savedEvents')
        .doc(event.id);

    try {
      if (savedEventIds.contains(event.id)) {
        await ref.delete();
        if (!mounted) return;
        setState(() => savedEventIds.remove(event.id));
        _showMessage('Removed from Saved Events.');
      } else {
        await ref.set({
          'eventId': event.id,
          'eventTitle': event.title,
          'savedAt': FieldValue.serverTimestamp(),
        });
        if (!mounted) return;
        setState(() => savedEventIds.add(event.id));
        _showMessage('Event saved successfully.');
      }
    } catch (e) {
      _showMessage('Unable to update saved event.');
    }
  }

  Future<void> _toggleInterested(FirebaseEvent event) async {
    final user = auth.currentUser;
    if (user == null) return;

    final ref = firestore
        .collection('students')
        .doc(user.uid)
        .collection('interestedEvents')
        .doc(event.id);

    try {
      if (interestedEventIds.contains(event.id)) {
        await ref.delete();
        if (!mounted) return;
        setState(() => interestedEventIds.remove(event.id));
        _showMessage('Removed from Interested Events.');
      } else {
        await ref.set({
          'eventId': event.id,
          'eventTitle': event.title,
          'interestedAt': FieldValue.serverTimestamp(),
        });
        if (!mounted) return;
        setState(() => interestedEventIds.add(event.id));
        _showMessage('Added to Interested Events.');
      }
    } catch (e) {
      _showMessage('Unable to update interest.');
    }
  }

  Future<void> _completeRegistration(FirebaseEvent event, String paymentMethod, String registrationRole) async {
    final user = auth.currentUser;
    if (user == null) {
      _showMessage('Please login first.');
      return;
    }

    if (registeredEventIds.contains(event.id)) {
      _showMessage('You are already registered for this event.');
      return;
    }

    if (_isPastEventDate(event.date)) {
      _showMessage('Registration is closed. This event date has already passed.');
      return;
    }

    if (isRegistering) return;

    setState(() => isRegistering = true);

    try {
      final existing = await firestore
          .collection('registrations')
          .where('studentUid', isEqualTo: user.uid)
          .where('eventId', isEqualTo: event.id)
          .limit(1)
          .get();

      if (existing.docs.isNotEmpty) {
        if (!mounted) return;
        setState(() {
          registeredEventIds.add(event.id);
          isRegistering = false;
        });
        _showMessage('You are already registered for this event.');
        return;
      }

      final eventRef = firestore.collection('events').doc(event.id);
      final registrationRef =
      firestore.collection('registrations').doc();

      await firestore.runTransaction((transaction) async {
        final eventSnapshot = await transaction.get(eventRef);

        if (!eventSnapshot.exists) {
          throw Exception('Event not found');
        }

        final data = eventSnapshot.data() ?? {};

        final latestEventDate = data['date']?.toString() ?? event.date;
        if (_isPastEventDate(latestEventDate)) {
          throw Exception('Event registration closed');
        }

        final registered =
            (data['registeredCount'] as num?)?.toInt() ?? 0;
        final capacity =
            (data['capacity'] as num?)?.toInt() ?? 0;

        if (registered >= capacity) {
          throw Exception('Event full');
        }

        transaction.update(eventRef, {
          'registeredCount': registered + 1,
        });

        transaction.set(registrationRef, {
          'studentUid': user.uid,
          'studentEmail': user.email ?? widget.email,
          'eventId': event.id,
          'eventTitle': event.title,
          'category': event.category,
          'date': event.date,
          'time': event.time,
          'venue': event.venue,
          'registrationDate': FieldValue.serverTimestamp(),
          'status': 'Pending Approval',
          'interested': interestedEventIds.contains(event.id),
          'registrationRole': registrationRole,
          'participationConfirmed': false,
          'certificateEligible': false,
          'certificateIssued': false,
          'paymentMethod': paymentMethod,
          'paymentAmount': event.registrationFee,
          'paymentStatus': paymentMethod == 'Cash on Hand'
              ? 'Pay at Event'
              : 'Demo only - not charged',
        });
      });

      if (!mounted) return;

      setState(() {
        registeredEventIds.add(event.id);
        registrationIds[event.id] = registrationRef.id;
        registrationStatuses[event.id] = 'Pending Approval';
        registrationPaymentMethods[event.id] = paymentMethod;
        registrationRoles[event.id] = registrationRole;
        isRegistering = false;
      });

      _showMessage('Registration submitted successfully. Waiting for admin approval.');
    } catch (e) {
      if (!mounted) return;

      setState(() => isRegistering = false);

      if (e.toString().contains('Event full')) {
        _showMessage('This event is already full.');
      } else if (e.toString().contains('Event registration closed')) {
        _showMessage('Registration is closed. This event date has already passed.');
      } else {
        _showMessage('Unable to register for event.');
      }
    }
  }

  Future<void> _showDemoZeroPaymentQr() async {
    const demoQrData =
        'EVEREST_UNIVERSITY_EVENT_DEMO|AMOUNT=0|NO_PAYMENT|EVENT_MANAGEMENT';

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: const Text(
            '₹0 Demo QR',
            style: TextStyle(fontWeight: FontWeight.w900, color: darkPrimary),
          ),
          content: SizedBox(
            width: 300,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: primary.withValues(alpha: 0.10)),
                    boxShadow: [
                      BoxShadow(
                        color: primary.withValues(alpha: 0.10),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: QrImageView(
                    data: demoQrData,
                    size: 220,
                    eyeStyle: const QrEyeStyle(
                      eyeShape: QrEyeShape.square,
                      color: darkPrimary,
                    ),
                    dataModuleStyle: const QrDataModuleStyle(
                      dataModuleShape: QrDataModuleShape.square,
                      color: darkPrimary,
                    ),
                    backgroundColor: Colors.white,
                  ),
                ),
                const SizedBox(height: 15),
                const Text(
                  'Presentation QR only • ₹0 demo amount • No real payment is processed.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.black54, fontSize: 12, height: 1.4),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('CLOSE'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _registerForEvent(FirebaseEvent event) async {
    final user = auth.currentUser;
    if (user == null) {
      _showMessage('Please login first.');
      return;
    }

    if (registeredEventIds.contains(event.id)) {
      _showMessage('You are already registered for this event.');
      return;
    }

    if (_isPastEventDate(event.date)) {
      _showMessage('Registration is closed. This event date has already passed.');
      return;
    }

    if (event.registeredCount >= event.capacity) {
      _showMessage('This event is already full.');
      return;
    }

    String selectedRole = 'Audience';
    final registrationRole = await showDialog<String>(
      context: context,
      builder: (roleContext) {
        String choice = selectedRole;
        return StatefulBuilder(
          builder: (context, setRoleState) => AlertDialog(
            backgroundColor: lightCard,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            title: const Text('How would you like to attend?',
                style: TextStyle(color: darkPrimary, fontWeight: FontWeight.w900)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Choose your role for this event. Certificates are considered only after the admin confirms actual participation.',
                    style: TextStyle(color: Colors.black54, height: 1.4)),
                const SizedBox(height: 14),
                ...[
                  ('Participant', Icons.workspace_premium_rounded, 'Take part in the event activities'),
                  ('Audience', Icons.groups_rounded, 'Attend and watch the event'),
                ].map((option) {
                  final selected = choice == option.$1;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(15),
                      onTap: () => setRoleState(() => choice = option.$1),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: selected ? primary.withValues(alpha: 0.08) : Colors.white,
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(color: selected ? primary : const Color(0xFFE8D7CF), width: selected ? 1.7 : 1),
                        ),
                        child: Row(children: [
                          Icon(option.$2, color: primary, size: 28),
                          const SizedBox(width: 12),
                          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(option.$1, style: const TextStyle(fontWeight: FontWeight.w800, color: darkPrimary)),
                            const SizedBox(height: 3),
                            Text(option.$3, style: const TextStyle(fontSize: 12, color: Colors.black54)),
                          ])),
                          Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off,
                              color: selected ? primary : Colors.black38),
                        ]),
                      ),
                    ),
                  );
                }),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(roleContext), child: const Text('CANCEL')),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: primary, foregroundColor: Colors.white),
                onPressed: () => Navigator.pop(roleContext, choice),
                child: const Text('CONTINUE'),
              ),
            ],
          ),
        );
      },
    );
    if (!mounted || registrationRole == null) return;

    String selectedPayment = 'Cash on Hand';
    String selectedPaymentCategory = 'At Event';
    String selectedBank = '';
    final upiIdController = TextEditingController();
    final cardNameController = TextEditingController();
    final cardLastFourController = TextEditingController();
    final cardExpiryController = TextEditingController();
    final bankHolderController = TextEditingController();
    final walletPhoneController = TextEditingController();
    final gatewayEmailController = TextEditingController();

    final paymentMethod = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final categories = <String, IconData>{
              'At Event': Icons.payments_rounded,
              'UPI': Icons.account_balance_wallet_rounded,
              'Cards': Icons.credit_card_rounded,
              'Net Banking': Icons.account_balance_rounded,
              'Wallets': Icons.wallet_rounded,
              'Razorpay': Icons.shield_rounded,
            };

            final methodsByCategory = <String, List<Map<String, dynamic>>>{
              'At Event': [
                {'title': 'Cash on Hand', 'icon': Icons.payments_rounded, 'subtitle': 'Pay in person at the university event desk'},
              ],
              'UPI': [
                {'title': 'Google Pay', 'icon': Icons.g_mobiledata_rounded, 'subtitle': 'Pay using GPay / UPI'},
                {'title': 'PhonePe', 'icon': Icons.phone_android_rounded, 'subtitle': 'Pay using PhonePe / UPI'},
                {'title': 'Paytm UPI', 'icon': Icons.account_balance_wallet_rounded, 'subtitle': 'Pay using Paytm UPI'},
                {'title': 'Other UPI ID', 'icon': Icons.alternate_email_rounded, 'subtitle': 'Enter any supported UPI ID'},
              ],
              'Cards': [
                {'title': 'Credit Card', 'icon': Icons.credit_card_rounded, 'subtitle': 'Visa, Mastercard and supported cards'},
                {'title': 'Debit Card', 'icon': Icons.credit_card_rounded, 'subtitle': 'Use your debit card securely'},
              ],
              'Net Banking': [
                {'title': 'Net Banking', 'icon': Icons.account_balance_rounded, 'subtitle': 'Select your supported bank'},
              ],
              'Wallets': [
                {'title': 'Supported Wallet', 'icon': Icons.wallet_rounded, 'subtitle': 'Choose a supported wallet'},
              ],
              'Razorpay': [
                {'title': 'Razorpay Checkout', 'icon': Icons.verified_user_rounded, 'subtitle': 'Razorpay option; live charges require merchant keys and secure server integration'},
              ],
            };

            final methods = methodsByCategory[selectedPaymentCategory]!;

            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
              titlePadding: const EdgeInsets.fromLTRB(22, 22, 22, 8),
              contentPadding: const EdgeInsets.fromLTRB(22, 8, 22, 8),
              actionsPadding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
              title: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [darkPrimary, accent]),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Icon(Icons.payments_rounded, color: Colors.white),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Choose Payment Method',
                      style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: darkPrimary),
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: 430,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          event.title,
                          style: const TextStyle(color: Colors.black54, fontSize: 13),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Registration Fee: ₹${event.registrationFee}',
                          style: const TextStyle(
                            color: primary,
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      const SizedBox(height: 15),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: categories.entries.map((entry) {
                            final selected = selectedPaymentCategory == entry.key;
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                selected: selected,
                                avatar: Icon(
                                  entry.value,
                                  size: 17,
                                  color: selected ? Colors.white : primary,
                                ),
                                label: Text(entry.key),
                                selectedColor: primary,
                                backgroundColor: background,
                                labelStyle: TextStyle(
                                  color: selected ? Colors.white : darkPrimary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  side: BorderSide(
                                    color: selected ? primary : Colors.black12,
                                  ),
                                ),
                                onSelected: (_) {
                                  setDialogState(() {
                                    selectedPaymentCategory = entry.key;
                                    selectedPayment =
                                    methodsByCategory[entry.key]!.first['title'] as String;
                                  });
                                },
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      ...methods.map((method) {
                        final title = method['title'] as String;
                        final selected = selectedPayment == title;

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 9),
                          child: _HoverGlow(
                            borderRadius: BorderRadius.circular(15),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(15),
                              onTap: () => setDialogState(() => selectedPayment = title),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                padding: const EdgeInsets.all(13),
                                decoration: BoxDecoration(
                                  color: selected ? primary.withValues(alpha: 0.07) : Colors.white,
                                  borderRadius: BorderRadius.circular(15),
                                  border: Border.all(
                                    color: selected ? primary : primary.withValues(alpha: 0.10),
                                    width: selected ? 1.6 : 1,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: (selected ? primary : darkPrimary).withValues(
                                        alpha: selected ? 0.16 : 0.055,
                                      ),
                                      blurRadius: selected ? 16 : 9,
                                      offset: Offset(0, selected ? 6 : 3),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 42,
                                      height: 42,
                                      decoration: BoxDecoration(
                                        color: selected ? primary.withValues(alpha: 0.12) : background,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Icon(method['icon'] as IconData, color: primary),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            title,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                              color: darkPrimary,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            method['subtitle'] as String,
                                            style: const TextStyle(fontSize: 11, color: Colors.black54),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Icon(
                                      selected ? Icons.radio_button_checked : Icons.radio_button_off,
                                      color: selected ? primary : Colors.black26,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                      if (selectedPaymentCategory == 'UPI') ...[
                        const SizedBox(height: 8),
                        TextField(
                          controller: upiIdController,
                          keyboardType: TextInputType.emailAddress,
                          decoration: InputDecoration(
                            labelText: 'UPI ID',
                            hintText: 'example@upi',
                            prefixIcon: const Icon(Icons.alternate_email_rounded, color: accent),
                            filled: true,
                            fillColor: const Color(0xFFFFF4F5),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(13)),
                            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: accent.withValues(alpha: 0.22))),
                          ),
                        ),
                        const SizedBox(height: 5),
                        const Align(alignment: Alignment.centerLeft, child: Text('Demo only: this ID is not charged or sent to a payment service.', style: TextStyle(fontSize: 11, color: Colors.black54))),
                      ],
                      if (selectedPaymentCategory == 'Cards') ...[
                        const SizedBox(height: 8),
                        TextField(
                          controller: cardNameController,
                          textCapitalization: TextCapitalization.words,
                          decoration: InputDecoration(
                            labelText: 'Name on card',
                            prefixIcon: const Icon(Icons.person_outline_rounded, color: accent),
                            filled: true,
                            fillColor: const Color(0xFFFFF4F5),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(13)),
                            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: accent.withValues(alpha: 0.22))),
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: cardLastFourController,
                          keyboardType: TextInputType.number,
                          maxLength: 4,
                          decoration: InputDecoration(
                            labelText: 'Last 4 digits only',
                            hintText: '1234',
                            prefixIcon: const Icon(Icons.credit_card_rounded, color: accent),
                            counterText: '',
                            filled: true,
                            fillColor: const Color(0xFFFFF4F5),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(13)),
                            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: accent.withValues(alpha: 0.22))),
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: cardExpiryController,
                          keyboardType: TextInputType.datetime,
                          maxLength: 5,
                          decoration: InputDecoration(
                            labelText: 'Expiry month/year (demo)',
                            hintText: 'MM/YY',
                            prefixIcon: const Icon(Icons.calendar_month_rounded, color: accent),
                            counterText: '',
                            filled: true,
                            fillColor: const Color(0xFFFFF4F5),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(13)),
                            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: accent.withValues(alpha: 0.22))),
                          ),
                        ),
                        const SizedBox(height: 5),
                        const Align(alignment: Alignment.centerLeft, child: Text('Demo only: use sample details. Never enter a full card number, CVV or PIN.', style: TextStyle(fontSize: 11, color: Colors.black54))),
                      ],
                      if (selectedPaymentCategory == 'Wallets') ...[
                        const SizedBox(height: 8),
                        TextField(
                          controller: walletPhoneController,
                          keyboardType: TextInputType.phone,
                          maxLength: 10,
                          decoration: InputDecoration(
                            labelText: 'Demo wallet mobile number',
                            hintText: '10-digit sample number',
                            prefixIcon: const Icon(Icons.phone_android_rounded, color: accent),
                            counterText: '',
                            filled: true,
                            fillColor: const Color(0xFFFFF4F5),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(13)),
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text('Use a sample number only. No wallet is contacted.', style: TextStyle(fontSize: 11, color: Colors.black54)),
                      ],
                      if (selectedPaymentCategory == 'Razorpay') ...[
                        const SizedBox(height: 8),
                        TextField(
                          controller: gatewayEmailController,
                          keyboardType: TextInputType.emailAddress,
                          decoration: InputDecoration(
                            labelText: 'Demo receipt email',
                            hintText: 'student@example.com',
                            prefixIcon: const Icon(Icons.email_outlined, color: accent),
                            filled: true,
                            fillColor: const Color(0xFFFFF4F5),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(13)),
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text('Demo form only. This is not connected to Razorpay.', style: TextStyle(fontSize: 11, color: Colors.black54)),
                      ],
                      if (selectedPaymentCategory == 'Net Banking') ...[
                        const SizedBox(height: 8),
                        TextField(
                          controller: bankHolderController,
                          textCapitalization: TextCapitalization.words,
                          decoration: InputDecoration(
                            labelText: 'Account holder name (demo)',
                            prefixIcon: const Icon(Icons.person_outline_rounded, color: accent),
                            filled: true,
                            fillColor: const Color(0xFFFFF4F5),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(13)),
                            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: accent.withValues(alpha: 0.22))),
                          ),
                        ),
                        const SizedBox(height: 10),
                        DropdownButtonFormField<String>(
                          initialValue: selectedBank.isEmpty ? null : selectedBank,
                          decoration: InputDecoration(
                            labelText: 'Select bank',
                            prefixIcon: const Icon(Icons.account_balance_rounded, color: accent),
                            filled: true,
                            fillColor: const Color(0xFFFFF4F5),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(13)),
                            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: accent.withValues(alpha: 0.22))),
                          ),
                          items: const ['SBI', 'HDFC Bank', 'ICICI Bank', 'Axis Bank', 'Bank of Baroda', 'Other'].map((bank) => DropdownMenuItem(value: bank, child: Text(bank))).toList(),
                          onChanged: (value) => setDialogState(() => selectedBank = value ?? ''),
                        ),
                      ],
                      const SizedBox(height: 8),
                      InkWell(
                        onTap: _showDemoZeroPaymentQr,
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(13),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.07),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: accent.withValues(alpha: 0.22)),
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.qr_code_2_rounded, color: accent, size: 28),
                              SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('View ₹0 Demo QR', style: TextStyle(fontWeight: FontWeight.w800, color: darkPrimary)),
                                    SizedBox(height: 3),
                                    Text('For presentation/testing only', style: TextStyle(fontSize: 11, color: Colors.black54)),
                                  ],
                                ),
                              ),
                              Icon(Icons.arrow_forward_ios_rounded, size: 14, color: accent),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: Colors.blue.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.info_outline_rounded, size: 18, color: primary),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Demo checkout only. No money is collected and no real payment is processed. Live payments require gateway keys and secure server-side order creation.',
                                style: TextStyle(fontSize: 11, color: Colors.black54, height: 1.35),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('CANCEL'),
                ),
                ElevatedButton.icon(
                  onPressed: () {
                    if (selectedPaymentCategory == 'UPI' && !RegExp(r'^[A-Za-z0-9._-]+@[A-Za-z0-9.-]+$').hasMatch(upiIdController.text.trim())) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter a valid demo UPI ID, for example name@upi.')));
                      return;
                    }
                    if (selectedPaymentCategory == 'Cards') {
                      final expiry = RegExp(r'^(0[1-9]|1[0-2])/(\d{2})$').firstMatch(cardExpiryController.text.trim());
                      final nameValid = RegExp(r"^[A-Za-z][A-Za-z .'-]{1,49}$").hasMatch(cardNameController.text.trim());
                      final lastFourValid = RegExp(r'^\d{4}$').hasMatch(cardLastFourController.text.trim());
                      var expiryValid = expiry != null;
                      if (expiry != null) {
                        final month = int.parse(expiry.group(1)!);
                        final year = 2000 + int.parse(expiry.group(2)!);
                        final now = DateTime.now();
                        expiryValid = year > now.year || (year == now.year && month >= now.month);
                      }
                      if (!nameValid || !lastFourValid || !expiryValid) {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter a valid cardholder name, exactly 4 sample digits and a current/future expiry in MM/YY format.')));
                        return;
                      }
                    }
                    if (selectedPaymentCategory == 'Net Banking' && (selectedBank.isEmpty || bankHolderController.text.trim().isEmpty)) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter the demo account-holder name and select a bank.')));
                      return;
                    }
                    if (selectedPaymentCategory == 'Wallets' && !RegExp(r'^\d{10}$').hasMatch(walletPhoneController.text.trim())) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter a 10-digit sample mobile number.')));
                      return;
                    }
                    if (selectedPaymentCategory == 'Razorpay' && !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(gatewayEmailController.text.trim())) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter a demo email address.')));
                      return;
                    }
                    // Keep entered payment identifiers in the dialog only. The app is
                    // a demo and must not save financial identifiers to Firestore.
                    final paymentSummary = selectedPaymentCategory == 'Net Banking'
                        ? '$selectedPayment • $selectedBank'
                        : selectedPayment;
                    Navigator.pop(dialogContext, paymentSummary);
                  },
                  icon: const Icon(Icons.check_circle_outline, size: 18),
                  label: const Text('Continue'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
            );
          },
        );
      },
    );

    upiIdController.dispose();
    cardNameController.dispose();
    cardLastFourController.dispose();
    cardExpiryController.dispose();
    bankHolderController.dispose();
    walletPhoneController.dispose();
    gatewayEmailController.dispose();
    if (paymentMethod == null) return;

    if (paymentMethod != 'Cash on Hand') {
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (successContext) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 76, height: 76,
                decoration: const BoxDecoration(color: Color(0xFFE4F7E9), shape: BoxShape.circle),
                child: const Icon(Icons.check_circle_rounded, color: Color(0xFF218447), size: 52),
              ),
              const SizedBox(height: 16),
              const Text('Payment Successful', textAlign: TextAlign.center, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: darkPrimary)),
              const SizedBox(height: 8),
              const Text('This is a simulated payment for project demonstration. No money was charged and no financial details were saved.', textAlign: TextAlign.center, style: TextStyle(color: Colors.black54, height: 1.4)),
              const SizedBox(height: 18),
              SizedBox(width: double.infinity, child: ElevatedButton(onPressed: () => Navigator.pop(successContext), style: ElevatedButton.styleFrom(backgroundColor: primary, foregroundColor: Colors.white), child: const Text('CONTINUE'))),
            ],
          ),
        ),
      );
    }
    await _completeRegistration(event, paymentMethod, registrationRole);
  }

  String _statusMessage(String status, String eventTitle) {
    switch (status.toLowerCase()) {
      case 'confirmed':
        return 'Your registration for $eventTitle has been approved. You are confirmed for the event.';
      case 'pass generated':
      case 'qr issued':
      case 'pass generated / qr issued':
        return 'Your pass/QR for $eventTitle is ready.';
      case 'checked-in':
        return 'You have been checked in for $eventTitle.';
      case 'cancelled':
      case 'cancelled/refunded':
        return 'Your registration for $eventTitle has been cancelled by admin.';
      case 'completed':
      case 'certified':
        return '$eventTitle is completed. Your certificate status has been updated.';
      case 'cancellation approved':
        return 'Your cancellation request for $eventTitle has been approved.';
      case 'cancellation rejected':
        return 'Your cancellation request for $eventTitle was rejected. Your registration remains active.';
      default:
        return 'Your registration for $eventTitle is waiting for admin approval.';
    }
  }

  Future<void> _requestCancellation(FirebaseEvent event) async {
    final user = auth.currentUser;
    final registrationId = registrationIds[event.id];
    if (user == null || registrationId == null) return;

    final currentStatus = registrationStatuses[event.id] ?? 'Pending Approval';
    if (currentStatus.toLowerCase().contains('cancel')) {
      _showMessage('A cancellation request has already been submitted.');
      return;
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Request Cancellation'),
        content: Text('Send a cancellation request for ${event.title}? Admin approval is required.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('NO')),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: ElevatedButton.styleFrom(backgroundColor: primary, foregroundColor: Colors.white),
            child: const Text('REQUEST'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await firestore.collection('registrations').doc(registrationId).update({
        'status': 'Cancellation Requested',
        'cancelRequested': true,
        'cancelRequestedAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;
      setState(() => registrationStatuses[event.id] = 'Cancellation Requested');
      _showMessage('Cancellation request sent to admin.');
    } catch (e) {
      _showMessage('Unable to send cancellation request.');
    }
  }

  void _showNotifications() {
    final notificationEvents = registeredEvents;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: SizedBox(
            height: MediaQuery.of(sheetContext).size.height * 0.72,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 14, 12),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text('Notifications', style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold, color: darkPrimary)),
                      ),
                      IconButton(onPressed: () => Navigator.pop(sheetContext), icon: const Icon(Icons.close)),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: notificationEvents.isEmpty
                      ? _emptyState(Icons.notifications_none_rounded, 'No Notifications', 'Your registration updates will appear here.')
                      : ListView.separated(
                    padding: const EdgeInsets.all(18),
                    itemCount: notificationEvents.length,
                    separatorBuilder: (context, index) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final event = notificationEvents[index];
                      final status = registrationStatuses[event.id] ?? 'Pending Approval';
                      final isPositive = ['confirmed', 'pass generated', 'qr issued', 'checked-in', 'completed', 'certified'].any((x) => status.toLowerCase().contains(x));
                      return Container(
                        padding: const EdgeInsets.all(15),
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(17), border: Border.all(color: primary.withValues(alpha: 0.08))),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 42, height: 42,
                              decoration: BoxDecoration(color: (isPositive ? Colors.green : accent).withValues(alpha: 0.10), borderRadius: BorderRadius.circular(13)),
                              child: Icon(isPositive ? Icons.notifications_active_rounded : Icons.hourglass_top_rounded, color: isPositive ? Colors.green.shade700 : accent),
                            ),
                            const SizedBox(width: 12),
                            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(event.title, style: const TextStyle(fontWeight: FontWeight.bold, color: darkPrimary)),
                              const SizedBox(height: 5),
                              Text(_statusMessage(status, event.title), style: const TextStyle(fontSize: 13, height: 1.4, color: Colors.black54)),
                              const SizedBox(height: 8),
                              _statusChip(status),
                            ])),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _statusChip(String status) {
    final lower = status.toLowerCase();
    final positive = lower.contains('confirmed') || lower.contains('pass') || lower.contains('qr') || lower.contains('checked') || lower.contains('completed') || lower.contains('certified');
    final pending = lower.contains('pending') || lower.contains('requested');
    final color = positive ? Colors.green.shade700 : pending ? Colors.orange.shade800 : Colors.red.shade700;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(20)),
      child: Text(status, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: color)),
    );
  }

  Future<void> _pickProfilePhoto() async {
    final user = auth.currentUser;
    if (user == null) {
      _showMessage('Please log in again to update your profile photo.');
      return;
    }

    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 82,
        maxWidth: 1200,
      );
      if (picked == null) return;
      if (!mounted) return;
      setState(() => isUploadingProfilePhoto = true);

      final bytes = await picked.readAsBytes();
      final rawExtension = picked.name.contains('.')
          ? picked.name.split('.').last.toLowerCase()
          : 'jpg';
      final extension = rawExtension == 'jpeg' ? 'jpg' : rawExtension;
      final safeExtension = ['jpg', 'png', 'webp'].contains(extension)
          ? extension
          : 'jpg';
      final contentType = safeExtension == 'png'
          ? 'image/png'
          : safeExtension == 'webp'
          ? 'image/webp'
          : 'image/jpeg';
      final ref = FirebaseStorage.instance
          .ref()
          .child('profile_photos/${user.uid}_${DateTime.now().millisecondsSinceEpoch}.$safeExtension');
      await ref.putData(
        bytes,
        SettableMetadata(contentType: contentType),
      );
      final photoUrl = await ref.getDownloadURL();
      await firestore.collection('students').doc(user.uid).set({
        'photoUrl': photoUrl,
        'photoUpdatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (!mounted) return;
      setState(() {
        studentData = {...?studentData, 'photoUrl': photoUrl};
        isUploadingProfilePhoto = false;
      });
      _showMessage('Profile photo updated successfully.');
    } catch (e) {
      if (!mounted) return;
      setState(() => isUploadingProfilePhoto = false);
      _showMessage('Could not upload photo. Check Firebase Storage setup and try again.');
    }
  }

  Widget _profileInitialAvatar() {
    return Container(
      color: Colors.white.withValues(alpha: 0.13),
      alignment: Alignment.center,
      child: Text(
        _initials(),
        style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w900),
      ),
    );
  }

  String _initials() {
    final name = studentData?['name']?.toString().trim();

    if (name == null || name.isEmpty) return 'S';

    final parts = name.split(RegExp(r'\s+'));

    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }

    return '${parts.first.substring(0, 1)}'
        '${parts.last.substring(0, 1)}'
        .toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: darkPrimary,
        foregroundColor: Colors.white,
        elevation: 0,
        titleSpacing: 16,
        title: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: gold,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white.withValues(alpha: 0.75)),
              ),
              clipBehavior: Clip.antiAlias,
              child: Image.asset(
                'assets/images/evercrest_hero_1.png',
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => const Icon(
                  Icons.account_balance_rounded,
                  color: darkPrimary,
                  size: 21,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: gold.withValues(alpha: 0.9), width: 1.2),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.12),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: ShaderMask(
                  shaderCallback: (bounds) => const LinearGradient(
                    colors: [Color(0xFF43000B), Color(0xFF9E1830), Color(0xFFB88635)],
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  ).createShader(bounds),
                  child: Text(
                    'Everest University',
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.cormorantGaramond(
                      color: Colors.white,
                      fontSize: 52,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 0.25,
                      height: 1.1,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        actions: [
          Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
                onPressed: _showNotifications,
                icon: const Icon(Icons.notifications_none_rounded),
                tooltip: 'Notifications',
              ),
              if (registeredEvents.isNotEmpty)
                Positioned(
                  right: 8,
                  top: 8,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: gold,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
          IconButton(
            onPressed: _loadEverything,
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: isLoading
          ? const Center(
        child: CircularProgressIndicator(color: primary),
      )
          : IndexedStack(
        index: selectedBottomIndex,
        children: [
          _buildHome(),
          _buildMyEvents(),
          _buildSaved(),
          _buildProfile(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedBottomIndex,
        onDestinationSelected: (index) {
          setState(() => selectedBottomIndex = index);
        },
        indicatorColor: primary.withValues(alpha: 0.12),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home, color: primary),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.event_outlined),
            selectedIcon: Icon(Icons.event, color: primary),
            label: 'My Events',
          ),
          NavigationDestination(
            icon: Icon(Icons.favorite_border),
            selectedIcon: Icon(Icons.favorite, color: primary),
            label: 'Saved',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person, color: primary),
            label: 'Profile',
          ),
        ],
      ),
    );
  }

  Widget _buildHome() {
    final visibleEvents = filteredEvents;

    return RefreshIndicator(
      color: primary,
      onRefresh: _loadEverything,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: Container(
          width: double.infinity,
          decoration: const BoxDecoration(color: background),
          child: Container(
            color: background,
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 30),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 8),
                _buildSearch(),
                const SizedBox(height: 28),
                Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Explore by Category', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: darkPrimary)),
                          SizedBox(height: 4),
                          Text('Choose a category and discover upcoming events', style: TextStyle(color: Colors.black54)),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () => setState(() {
                        selectedCategory = 'All';
                        searchController.clear();
                        searchText = '';
                      }),
                      child: const Text('View All', style: TextStyle(color: primary, fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _buildCategoryCards(),
                const SizedBox(height: 30),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [darkPrimary, primary, accent], begin: Alignment.topLeft, end: Alignment.bottomRight),
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: [BoxShadow(color: primary.withValues(alpha: 0.18), blurRadius: 24, offset: const Offset(0, 9))],
                  ),
                  child: Row(
                    children: [
                      Container(width: 52, height: 52, decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.13), shape: BoxShape.circle), child: const Icon(Icons.auto_awesome_rounded, color: gold, size: 27)),
                      const SizedBox(width: 14),
                      const Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('Discover Something New', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                          SizedBox(height: 4),
                          Text('Find events that match your interests.', style: TextStyle(color: Colors.white70, fontSize: 13)),
                        ]),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 30),
                Row(
                  children: [
                    Expanded(child: Text(selectedCategory == 'All' ? 'Upcoming Events' : '$selectedCategory Events', style: GoogleFonts.cormorantGaramond(fontSize: 27, fontWeight: FontWeight.w900, color: darkPrimary))),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.86), borderRadius: BorderRadius.circular(20), border: Border.all(color: primary.withValues(alpha: 0.08))),
                      child: Text(searchText.trim().isEmpty ? 'Next ${visibleEvents.length}' : '${visibleEvents.length} found', style: const TextStyle(color: primary, fontSize: 12, fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
                const SizedBox(height: 15),
                visibleEvents.isEmpty
                    ? _emptyState(Icons.event_busy_outlined, 'No Events Found', 'Try another category or search term.')
                    : _buildEventGrid(visibleEvents),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openCategory(String category) {
    final categoryEvents = events.where((event) => event.category == category).toList();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CategoryEventsPage(
          category: category,
          events: categoryEvents,
          savedEventIds: savedEventIds,
          interestedEventIds: interestedEventIds,
          registeredEventIds: registeredEventIds,
          registrationStatuses: registrationStatuses,
          onSave: (event) async { await _toggleSaved(event); },
          onInterested: (event) async { await _toggleInterested(event); },
          onRegister: (event) async { await _registerForEvent(event); },
          onDetails: (event) => _showEventDetails(event),
        ),
      ),
    );
  }

  Widget _buildCategoryCards() {
    final categoryData = [
      {
        'name': 'Music',
        'image': 'assets/images/music_event.jpeg',
        'icon': Icons.music_note,
        'subtitle': 'Concerts • DJ • Singing',
      },
      {
        'name': 'Academic',
        'image': 'assets/images/academic_event.jpeg',
        'icon': Icons.school,
        'subtitle': 'Seminars • Quiz • Research',
      },
      {
        'name': 'Sports',
        'image': 'assets/images/sports_event.jpeg',
        'icon': Icons.sports_soccer,
        'subtitle': 'Matches • Tournaments',
      },
      {
        'name': 'Cultural',
        'image': 'assets/images/cultural_event.jpeg',
        'icon': Icons.theater_comedy,
        'subtitle': 'Dance • Art • Drama',
      },
      {
        'name': 'Technical',
        'image': 'assets/images/technical_event.jpeg',
        'icon': Icons.computer,
        'subtitle': 'Hackathons • Workshops',
      },
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        int columns = 1;

        if (constraints.maxWidth >= 1100) {
          columns = 3;
        } else if (constraints.maxWidth >= 850) {
          columns = 2;
        }

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: categoryData.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 14,
            mainAxisSpacing: 14,
            childAspectRatio: columns == 3 ? 1.18 : 1.02,
          ),
          itemBuilder: (context, index) {
            final item = categoryData[index];
            final category = item['name'] as String;

            return _categoryCard(
              name: category,
              image: item['image'] as String,
              icon: item['icon'] as IconData,
              subtitle: item['subtitle'] as String,
            );
          },
        );
      },
    );
  }

  Widget _categoryCard({
    required String name,
    required String image,
    required IconData icon,
    required String subtitle,
  }) {
    final selected = selectedCategory == name;

    return _HoverGlow(
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _openCategory(name),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected
                  ? accent
                  : Colors.white.withValues(alpha: 0.8),
              width: selected ? 2 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.10),
                blurRadius: 10,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(19),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Container(
                  color: const Color(0xFF4A0C18),
                  alignment: Alignment.center,
                  child: Image.asset(
                    image,
                    fit: BoxFit.contain,
                    width: double.infinity,
                    height: double.infinity,
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        decoration: const BoxDecoration(gradient: LinearGradient(colors: [darkPrimary, primary, accent], begin: Alignment.topLeft, end: Alignment.bottomRight)),
                        child: Stack(fit: StackFit.expand, children: [
                          Positioned(right: -12, top: -12, child: Icon(icon, size: 115, color: Colors.white.withValues(alpha: 0.08))),
                          Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                            Icon(icon, color: gold, size: 48),
                            const SizedBox(height: 8),
                            Text('$name EVENTS', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, letterSpacing: 1.2)),
                          ])),
                        ]),
                      );
                    },
                  ),
                ),
                Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Color(0xE6000000),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  top: 14,
                  left: 14,
                  child: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.90),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      icon,
                      color: primary,
                      size: 22,
                    ),
                  ),
                ),
                if (selected)
                  Positioned(
                    top: 14,
                    right: 14,
                    child: Container(
                      padding: const EdgeInsets.all(7),
                      decoration: const BoxDecoration(
                        color: accent,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.check,
                        color: Colors.white,
                        size: 17,
                      ),
                    ),
                  ),
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 15,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 21,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Text(
                            'Explore $name',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const Spacer(),
                          Container(
                            width: 29,
                            height: 29,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.18),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.arrow_forward,
                              color: Colors.white,
                              size: 16,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }



  Widget _buildSearch() {
    return TextField(
      controller: searchController,
      textInputAction: TextInputAction.search,
      autocorrect: false,
      onChanged: (value) {
        setState(() => searchText = value);
      },
      decoration: InputDecoration(
        hintText: 'Search events, categories or venues...',
        prefixIcon: Container(
          margin: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: primary.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(Icons.search_rounded, color: accent),
        ),
        suffixIcon: searchText.isEmpty
            ? null
            : IconButton(
          onPressed: () {
            searchController.clear();
            setState(() => searchText = '');
          },
          icon: const Icon(Icons.clear),
        ),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  Widget _buildEventGrid(List<FirebaseEvent> list) {
    return LayoutBuilder(
      builder: (context, constraints) {
        int columns = 1;

        if (constraints.maxWidth >= 850) {
          columns = 3;
        } else if (constraints.maxWidth >= 560) {
          columns = 2;
        }

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: list.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 14,
            mainAxisSpacing: 14,
            mainAxisExtent: columns == 1 ? 365 : columns == 2 ? 360 : 350,
          ),
          itemBuilder: (context, index) {
            return _eventCard(list[index]);
          },
        );
      },
    );
  }

  Widget _eventCard(FirebaseEvent event) {
    final saved = savedEventIds.contains(event.id);
    final interested = interestedEventIds.contains(event.id);
    final available = event.capacity - event.registeredCount;
    final status = registrationStatuses[event.id] ?? 'Pending Approval';
    return _HoverGlow(
      borderRadius: BorderRadius.circular(22),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () => _showEventDetails(event),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              color: Colors.white,
              border: Border.all(color: const Color(0xFFE8D7CF), width: 1.0),
              boxShadow: [BoxShadow(color: darkPrimary.withValues(alpha: 0.16), blurRadius: 16, offset: const Offset(0, 6))],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 108,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _eventArtwork(event, height: 108),
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0x10000000), Color(0x99000000)],
                          ),
                        ),
                      ),
                      Positioned(
                        left: 12,
                        bottom: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: darkPrimary.withValues(alpha: 0.88),
                            borderRadius: BorderRadius.circular(30),
                            border: Border.all(color: gold.withValues(alpha: 0.65)),
                          ),
                          child: Text(
                            event.category.isEmpty ? 'EVENT' : event.category.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              letterSpacing: 0.8,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        right: 10,
                        top: 10,
                        child: Material(
                          color: Colors.white.withValues(alpha: 0.94),
                          shape: const CircleBorder(),
                          child: IconButton(
                            constraints: const BoxConstraints.tightFor(width: 38, height: 38),
                            padding: EdgeInsets.zero,
                            visualDensity: VisualDensity.compact,
                            tooltip: saved ? 'Remove from saved' : 'Save event',
                            onPressed: () => _toggleSaved(event),
                            icon: Icon(
                              saved ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                              color: accent,
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                      if (interested)
                        const Positioned(
                          top: 12,
                          left: 12,
                          child: Icon(Icons.star_rounded, color: gold, size: 22),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 9, 14, 9),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          event.title.isEmpty ? 'University Event' : event.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            height: 1.15,
                            fontWeight: FontWeight.w900,
                            color: darkPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        _infoRow(Icons.calendar_today_outlined, event.date.isEmpty ? 'Date to be announced' : event.date),
                        const SizedBox(height: 4),
                        _infoRow(Icons.access_time_outlined, event.time.isEmpty ? 'Time to be announced' : event.time),
                        const SizedBox(height: 4),
                        _infoRow(Icons.location_on_outlined, event.venue.isEmpty ? 'Venue to be announced' : event.venue),
                        const Spacer(),
                        Row(
                          children: [
                            if (selectedBottomIndex == 1 && registeredEventIds.contains(event.id)) ...[
                              Expanded(child: _statusChip(status)),
                              if (!status.toLowerCase().contains('cancel') &&
                                  !status.toLowerCase().contains('completed') &&
                                  !status.toLowerCase().contains('checked in'))
                                IconButton(
                                  tooltip: 'Request cancellation',
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () => _requestCancellation(event),
                                  icon: Icon(Icons.event_busy_rounded, color: Colors.red.shade700, size: 19),
                                ),
                            ] else ...[
                              Flexible(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFFDFA0),
                                    borderRadius: BorderRadius.circular(9),
                                  ),
                                  child: Text(
                                    available <= 10 ? '$available seats left' : '$available seats available',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: available <= 10 ? const Color(0xFF9E1B32) : const Color(0xFF246B45),
                                    ),
                                  ),
                                ),
                              ),
                              const Spacer(),
                              Container(
                                width: 30,
                                height: 30,
                                decoration: const BoxDecoration(color: Color(0xFFFFDFA0), shape: BoxShape.circle),
                                child: const Icon(Icons.arrow_forward_rounded, size: 16, color: Color(0xFF4A0C18)),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }


  Widget _infoRow(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 15, color: primary),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              color: Colors.black,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMyEvents() {
    return RefreshIndicator(
      color: primary,
      onRefresh: _loadEverything,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        child: Container(
          width: double.infinity,
          constraints: BoxConstraints(minHeight: MediaQuery.of(context).size.height),
          padding: const EdgeInsets.all(20),
          decoration: const BoxDecoration(
            color: Color(0xFF43000B),
            image: DecorationImage(
              image: AssetImage('assets/images/evercrest_hero_2.png'),
              fit: BoxFit.cover,
              alignment: Alignment.center,
              filterQuality: FilterQuality.high,
            ),
          ),
          child: Container(
            color: const Color(0xFFF7EFE5).withValues(alpha: 0.08),
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 8),
                Text(
                  'My Events',
                  style: GoogleFonts.cormorantGaramond(
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    shadows: const [Shadow(color: Color(0x99000000), blurRadius: 8, offset: Offset(0, 2))],
                  ),
                ),
                const SizedBox(height: 5),
                const Text(
                  'Events you have registered for',
                  style: TextStyle(color: Colors.black54),
                ),
                const SizedBox(height: 25),
                registeredEvents.isEmpty
                    ? _emptyState(
                  Icons.event_available_outlined,
                  'No Registered Events',
                  'You have not registered for any events yet.',
                )
                    : Column(
                  children: [
                    _buildEventGrid(registeredEvents),
                    const SizedBox(height: 16),
                    ...registeredEvents.map((event) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFFFFF8F0), Color(0xFFF3D8A0)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: gold, width: 1.4),
                          boxShadow: [BoxShadow(color: darkPrimary.withValues(alpha: 0.12), blurRadius: 16, offset: const Offset(0, 6))],
                        ),
                        child: ListTile(
                          leading: const CircleAvatar(
                            backgroundColor: darkPrimary,
                            child: Icon(Icons.confirmation_number_rounded, color: gold),
                          ),
                          title: Text(
                            event.title,
                            style: const TextStyle(color: darkPrimary, fontWeight: FontWeight.w900),
                          ),
                          subtitle: Text(
                            'Registration ID: ${registrationIds[event.id] ?? 'Pending'} • ${registrationRoles[event.id] ?? 'Audience'}',
                            style: const TextStyle(fontSize: 11, color: Color(0xFF6D4A3D)),
                          ),
                          trailing: Wrap(spacing: 6, children: [
                            if (registrationCertificates[event.id] == true)
                              IconButton(
                                tooltip: 'Download participation certificate',
                                onPressed: () => _downloadParticipationCertificate(event),
                                icon: const Icon(Icons.workspace_premium_rounded, color: Color(0xFF218447)),
                              ),
                            IconButton(tooltip: 'Payment receipt', onPressed: () => _showPaymentReceipt(event), icon: const Icon(Icons.receipt_long_rounded, color: gold)),
                            ElevatedButton.icon(
                              onPressed: () => _showEntryPass(event),
                              icon: const Icon(Icons.qr_code_2_rounded, size: 18),
                              label: const Text('VIEW PASS'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: darkPrimary,
                                foregroundColor: gold,
                                elevation: 2,
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  side: const BorderSide(color: gold, width: 1.2),
                                ),
                              ),
                            ),
                          ]),
                        ),
                      ),
                    )),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _downloadParticipationCertificate(FirebaseEvent event) async {
    final registrationId = registrationIds[event.id];
    if (registrationId == null || registrationCertificates[event.id] != true) {
      _showMessage('Certificate is available only after the admin confirms your participation.');
      return;
    }

    final studentName = studentData?['name']?.toString().trim().isNotEmpty == true
        ? studentData!['name'].toString().trim()
        : 'Student';
    final enrollment = studentData?['enrollmentNo']?.toString() ?? 'Not available';
    final certificate = pw.Document();
    certificate.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(32),
        build: (context) => pw.Container(
          padding: const pw.EdgeInsets.all(28),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColor.fromHex('#650914'), width: 4),
            borderRadius: pw.BorderRadius.circular(12),
          ),
          child: pw.Column(
            mainAxisAlignment: pw.MainAxisAlignment.center,
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Text('EVEREST UNIVERSITY', style: pw.TextStyle(fontSize: 26, fontWeight: pw.FontWeight.bold, color: PdfColor.fromHex('#650914'))),
              pw.SizedBox(height: 8),
              pw.Text('CERTIFICATE OF PARTICIPATION', style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold, color: PdfColor.fromHex('#A77A27'))),
              pw.SizedBox(height: 24),
              pw.Text('This certificate is proudly presented to', style: const pw.TextStyle(fontSize: 13)),
              pw.SizedBox(height: 10),
              pw.Text(studentName, textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 27, fontWeight: pw.FontWeight.bold, color: PdfColor.fromHex('#3C0C0C'))),
              pw.SizedBox(height: 8),
              pw.Text('Enrollment No: $enrollment', style: const pw.TextStyle(fontSize: 12)),
              pw.SizedBox(height: 14),
              pw.Text('for participating in', style: const pw.TextStyle(fontSize: 13)),
              pw.SizedBox(height: 6),
              pw.Text(event.title, textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 8),
              pw.Text('Event Date: ${event.date.isEmpty ? 'Not specified' : event.date}', style: const pw.TextStyle(fontSize: 12)),
              pw.Spacer(),
              pw.Divider(color: PdfColor.fromHex('#D9B66F')),
              pw.Text('Everest University • Official Participation Record', style: const pw.TextStyle(fontSize: 10)),
            ],
          ),
        ),
      ),
    );

    await Printing.layoutPdf(
      onLayout: (_) async => certificate.save(),
      name: 'Everest_Participation_Certificate_$registrationId.pdf',
    );
  }

  Future<void> _showEntryPass(FirebaseEvent event) async {
    final registrationId = registrationIds[event.id];
    if (registrationId == null || registrationId.isEmpty) {
      _showMessage('Registration details are not available yet. Refresh and try again.');
      return;
    }
    final studentName = studentData?['name']?.toString().trim().isNotEmpty == true
        ? studentData!['name'].toString().trim() : 'Student';
    final email = studentData?['email']?.toString() ?? auth.currentUser?.email ?? widget.email;
    final enrollment = studentData?['enrollmentNo']?.toString() ?? 'Not available';
    final status = registrationStatuses[event.id] ?? 'Pending Approval';
    final role = registrationRoles[event.id] ?? 'Audience';
    final paymentStatus = event.registrationFee == 0
        ? 'No Fee'
        : (registrationPaymentMethods[event.id] == 'Cash on Hand'
        ? 'Pay at Event'
        : 'Demo only - not charged');
    final qrPayload = 'EVEREST-ENTRY|REG=$registrationId|EVENT=${event.id}|STUDENT=${auth.currentUser?.uid ?? ''}';
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: gold,
        insetPadding: const EdgeInsets.all(18),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
          side: const BorderSide(color: Color(0xFF8D6728), width: 1.4),
        ),
        child: Container(
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFFFE8A8), Color(0xFFC89B43), Color(0xFFFFF1C9)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(27),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440, maxHeight: 760),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(22),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Container(width: double.infinity, padding: const EdgeInsets.all(16),
                    decoration: const BoxDecoration(gradient: LinearGradient(colors: [darkPrimary, primary]), borderRadius: BorderRadius.all(Radius.circular(16))),
                    child: const Column(children: [
                      Icon(Icons.account_balance_rounded, color: gold, size: 32), SizedBox(height: 7),
                      Text('EVEREST UNIVERSITY', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900, letterSpacing: 1)),
                      Text('OFFICIAL EVENT ENTRY PASS', style: TextStyle(color: gold, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.2)),
                    ])),
                const SizedBox(height: 18),
                Text(event.title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: darkPrimary)),
                const SizedBox(height: 12),
                QrImageView(data: qrPayload, size: 174, backgroundColor: Colors.white),
                const SizedBox(height: 12),
                _passDetail('Student Name', studentName),
                _passDetail('Enrollment No.', enrollment),
                _passDetail('Email', email),
                _passDetail('Event Date', event.date),
                _passDetail('Event Time', event.time),
                _passDetail('Venue', event.venue),
                _passDetail('Registration ID', registrationId),
                _passDetail('Registration Role', role),
                _passDetail('Registration Status', status),
                _passDetail('Payment Amount', '₹${event.registrationFee}'),
                _passDetail('Payment Status', paymentStatus),
                const SizedBox(height: 10),
                const Text('Please present this pass at the event entrance. Entry is subject to registration approval and organiser verification.', textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: Colors.black54, height: 1.35)),
                const SizedBox(height: 16),
                Row(children: [
                  Expanded(child: OutlinedButton.icon(onPressed: () => Navigator.pop(dialogContext), icon: const Icon(Icons.close), label: const Text('CLOSE'))),
                  const SizedBox(width: 8),
                  Expanded(child: ElevatedButton.icon(onPressed: () { Navigator.pop(dialogContext); _downloadEntryPass(event, registrationId, studentName, email, enrollment, status, paymentStatus, qrPayload); }, icon: const Icon(Icons.download_rounded), label: const Text('SAVE PASS'), style: ElevatedButton.styleFrom(backgroundColor: primary, foregroundColor: Colors.white))),
                ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _downloadEntryPass(FirebaseEvent event, String registrationId, String studentName, String email, String enrollment, String status, String paymentStatus, String qrPayload) async {
    final doc = pw.Document();
    doc.addPage(pw.Page(pageFormat: PdfPageFormat.a4, margin: const pw.EdgeInsets.all(32), build: (context) => pw.Center(child: pw.Container(
      padding: const pw.EdgeInsets.all(24), decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColor.fromHex('#E6B566'), width: 3), borderRadius: pw.BorderRadius.circular(14)),
      child: pw.Column(mainAxisSize: pw.MainAxisSize.min, crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
        pw.Container(color: PdfColor.fromHex('#43000B'), padding: const pw.EdgeInsets.all(18), child: pw.Column(children: [pw.Text('EVEREST UNIVERSITY', style: pw.TextStyle(color: PdfColors.white, fontSize: 20, fontWeight: pw.FontWeight.bold)), pw.SizedBox(height: 5), pw.Text('OFFICIAL EVENT ENTRY PASS', style: pw.TextStyle(color: PdfColor.fromHex('#E6B566'), fontSize: 11, letterSpacing: 1.2))])),
        pw.SizedBox(height: 20), pw.Center(child: pw.Text(event.title, textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold, color: PdfColor.fromHex('#43000B')))), pw.SizedBox(height: 12),
        pw.Center(child: pw.BarcodeWidget(barcode: pw.Barcode.qrCode(), data: qrPayload, width: 125, height: 125)), pw.SizedBox(height: 12),
        ...[
          ['Student Name', studentName], ['Enrollment Number', enrollment], ['Email', email], ['Event Date', event.date], ['Time', event.time], ['Venue', event.venue], ['Registration ID', registrationId], ['Registration Status', status], ['Payment Amount', 'INR ${event.registrationFee}'], ['Payment Status', paymentStatus]
        ].map((item) => pw.Padding(padding: const pw.EdgeInsets.symmetric(vertical: 5), child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [pw.SizedBox(width: 145, child: pw.Text(item[0], style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10))), pw.Expanded(child: pw.Text(item[1], style: const pw.TextStyle(fontSize: 10)))]))),
        pw.SizedBox(height: 14), pw.Center(child: pw.Text('Please present this pass at the event entrance.', style: const pw.TextStyle(fontSize: 10))),
      ]),
    ))));
    await Printing.layoutPdf(onLayout: (_) async => doc.save(), name: 'Everest_Entry_Pass_$registrationId.pdf');
  }

  Future<void> _showPaymentReceipt(FirebaseEvent event) async {
    final registrationId = registrationIds[event.id];
    if (registrationId == null || registrationId.isEmpty) { _showMessage('Receipt is not available yet.'); return; }
    final studentName = studentData?['name']?.toString().trim().isNotEmpty == true ? studentData!['name'].toString().trim() : 'Student';
    final email = studentData?['email']?.toString() ?? auth.currentUser?.email ?? widget.email;
    final enrollment = studentData?['enrollmentNo']?.toString() ?? 'Not available';
    final method = registrationPaymentMethods[event.id] ?? 'Not recorded';
    final status = event.registrationFee == 0 ? 'No Fee' : 'Successful';
    final receiptId = 'EVR-${registrationId.substring(0, registrationId.length < 8 ? registrationId.length : 8).toUpperCase()}';
    await showDialog<void>(context: context, builder: (dialogContext) => Dialog(backgroundColor: lightCard, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)), child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420), child: Padding(padding: const EdgeInsets.all(22), child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Icon(Icons.receipt_long_rounded, color: primary, size: 42), const SizedBox(height: 8),
      const Text('EVEREST UNIVERSITY', style: TextStyle(color: darkPrimary, fontSize: 18, fontWeight: FontWeight.w900, letterSpacing: 1)),
      const Text('PAYMENT RECEIPT', style: TextStyle(color: primary, fontSize: 13, fontWeight: FontWeight.w800, letterSpacing: 1.5)),
      const Divider(height: 26), Text(event.title, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: darkPrimary)),
      const SizedBox(height: 12), _passDetail('Receipt No.', receiptId), _passDetail('Registration ID', registrationId), _passDetail('Student Name', studentName), _passDetail('Enrollment No.', enrollment), _passDetail('Email', email), _passDetail('Event Date', event.date), _passDetail('Payment Method', method), _passDetail('Amount', '₹${event.registrationFee}'), _passDetail('Payment Status', status),
      const SizedBox(height: 12), Container(width: double.infinity, padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: const Color(0xFFE8F3E9), borderRadius: BorderRadius.circular(12)), child: Text(status == 'Successful' ? 'PAYMENT SUCCESSFUL' : status.toUpperCase(), textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF246B36), fontWeight: FontWeight.w900))),
      const SizedBox(height: 14), Row(children: [Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('CLOSE'))), const SizedBox(width: 8), Expanded(child: ElevatedButton.icon(onPressed: () { Navigator.pop(dialogContext); _downloadReceipt(event, registrationId, receiptId, studentName, email, enrollment, method, status); }, icon: const Icon(Icons.download_rounded), label: const Text('SAVE PDF'), style: ElevatedButton.styleFrom(backgroundColor: primary, foregroundColor: Colors.white)))]),
    ])))));
  }

  Future<void> _downloadReceipt(FirebaseEvent event, String registrationId, String receiptId, String studentName, String email, String enrollment, String method, String status) async {
    final doc = pw.Document();
    doc.addPage(pw.Page(pageFormat: PdfPageFormat.a4, margin: const pw.EdgeInsets.all(40), build: (context) => pw.Center(child: pw.Container(width: double.infinity, padding: const pw.EdgeInsets.all(28), decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColor.fromHex('#E6B566'), width: 2), borderRadius: pw.BorderRadius.circular(12)), child: pw.Column(mainAxisSize: pw.MainAxisSize.min, crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
      pw.Container(color: PdfColor.fromHex('#43000B'), padding: const pw.EdgeInsets.all(18), child: pw.Column(children: [pw.Text('EVEREST UNIVERSITY', style: pw.TextStyle(color: PdfColors.white, fontSize: 20, fontWeight: pw.FontWeight.bold)), pw.SizedBox(height: 5), pw.Text('PAYMENT RECEIPT', style: pw.TextStyle(color: PdfColor.fromHex('#E6B566'), fontSize: 12, fontWeight: pw.FontWeight.bold))])),
      pw.SizedBox(height: 24), pw.Center(child: pw.Text(event.title, textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold, color: PdfColor.fromHex('#43000B')))), pw.SizedBox(height: 20),
      ...[['Receipt Number', receiptId], ['Registration ID', registrationId], ['Student Name', studentName], ['Enrollment Number', enrollment], ['Email', email], ['Event Date', event.date], ['Event Time', event.time], ['Venue', event.venue], ['Payment Method', method], ['Amount Paid', 'INR ${event.registrationFee}'], ['Payment Status', status]].map((item) => pw.Container(padding: const pw.EdgeInsets.symmetric(vertical: 8), decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey300))), child: pw.Row(children: [pw.SizedBox(width: 150, child: pw.Text(item[0], style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11))), pw.Expanded(child: pw.Text(item[1], style: const pw.TextStyle(fontSize: 11)))]))),
      pw.SizedBox(height: 24), pw.Center(child: pw.Text('Thank you for registering with Everest University.', style: const pw.TextStyle(fontSize: 10))),
    ])))));
    await Printing.layoutPdf(onLayout: (_) async => doc.save(), name: 'Everest_Receipt_$receiptId.pdf');
  }

  Widget _passDetail(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(width: 112, child: Text(label, style: const TextStyle(color: Colors.black54, fontSize: 11))),
      const Text(':  ', style: TextStyle(color: darkPrimary, fontWeight: FontWeight.bold)),
      Expanded(child: Text(value, style: const TextStyle(color: darkPrimary, fontSize: 11, fontWeight: FontWeight.w700))),
    ]),
  );

  Widget _buildSaved() {
    return RefreshIndicator(
      color: primary,
      onRefresh: _loadEverything,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        child: Container(
          width: double.infinity,
          constraints: BoxConstraints(minHeight: MediaQuery.of(context).size.height),
          padding: const EdgeInsets.all(20),
          decoration: const BoxDecoration(
            color: Color(0xFF43000B),
            image: DecorationImage(
              image: AssetImage('assets/images/evercrest_hero_1.png'),
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
              filterQuality: FilterQuality.high,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 8),
              Text(
                'Saved Events',
                style: GoogleFonts.cormorantGaramond(
                  fontSize: 32,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                  shadows: const [Shadow(color: Color(0x99000000), blurRadius: 8, offset: Offset(0, 2))],
                ),
              ),
              const SizedBox(height: 5),
              const Text(
                'Events you want to remember',
                style: TextStyle(color: Colors.black54),
              ),
              const SizedBox(height: 25),
              savedEvents.isEmpty
                  ? _emptyState(
                Icons.favorite_border,
                'No Saved Events',
                'Save events to find them here later.',
              )
                  : _buildEventGrid(savedEvents),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProfile() {
    final name = studentData?['name']?.toString().trim() ?? 'Student';
    final email = studentData?['email']?.toString() ?? widget.email;
    final enrollment =
        studentData?['enrollmentNo']?.toString() ?? 'Not available';
    final phone = studentData?['phone']?.toString() ?? 'Not available';
    final department =
        studentData?['department']?.toString() ?? 'Not available';
    final semester = studentData?['semester']?.toString() ?? 'Not available';

    return SingleChildScrollView(
      padding: EdgeInsets.zero,
      child: Container(
        width: double.infinity,
        constraints: BoxConstraints(minHeight: MediaQuery.of(context).size.height),
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 30),
        decoration: const BoxDecoration(
          color: Color(0xFF43000B),
          image: DecorationImage(
            image: AssetImage('assets/images/evercrest_hero_1.png'),
            fit: BoxFit.cover,
            alignment: Alignment.topCenter,
            filterQuality: FilterQuality.high,
          ),
        ),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF43000B).withValues(alpha: 0.10),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 8),
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'My Profile',
                        style: GoogleFonts.cormorantGaramond(
                          fontSize: 33,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          shadows: const [
                            Shadow(color: Color(0xB3000000), blurRadius: 9, offset: Offset(0, 2)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 5),
                      const Text(
                        'Manage and view your university account details',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          shadows: [
                            Shadow(
                              color: const Color.fromRGBO(0, 0, 0, 0.65),
                              blurRadius: 6,
                              offset: Offset(0, 1),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),
                      Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF8F0),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: accent.withValues(alpha: 0.16),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: primary.withValues(alpha: 0.10),
                              blurRadius: 28,
                              offset: const Offset(0, 12),
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.fromLTRB(24, 28, 24, 25),
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [darkPrimary, primary, accent],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                borderRadius: BorderRadius.vertical(
                                  top: Radius.circular(28),
                                ),
                              ),
                              child: Column(
                                children: [
                                  Stack(
                                    alignment: Alignment.bottomRight,
                                    children: [
                                      GestureDetector(
                                        onTap: isUploadingProfilePhoto ? null : _pickProfilePhoto,
                                        child: Container(
                                          width: 108,
                                          height: 108,
                                          padding: const EdgeInsets.all(3),
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            border: Border.all(color: gold, width: 2.5),
                                            boxShadow: [
                                              BoxShadow(
                                                color: Colors.black.withValues(alpha: 0.16),
                                                blurRadius: 18,
                                                offset: const Offset(0, 7),
                                              ),
                                            ],
                                          ),
                                          child: ClipOval(
                                            child: (studentData?['photoUrl']?.toString().isNotEmpty ?? false)
                                                ? Image.network(
                                              studentData!['photoUrl'].toString(),
                                              fit: BoxFit.cover,
                                              errorBuilder: (context, error, stackTrace) => _profileInitialAvatar(),
                                            )
                                                : _profileInitialAvatar(),
                                          ),
                                        ),
                                      ),
                                      Container(
                                        width: 34,
                                        height: 34,
                                        decoration: BoxDecoration(
                                          color: gold,
                                          shape: BoxShape.circle,
                                          border: Border.all(color: darkPrimary, width: 2),
                                        ),
                                        child: isUploadingProfilePhoto
                                            ? const Padding(
                                          padding: EdgeInsets.all(8),
                                          child: CircularProgressIndicator(strokeWidth: 2, color: darkPrimary),
                                        )
                                            : IconButton(
                                          padding: EdgeInsets.zero,
                                          tooltip: 'Choose profile photo from gallery',
                                          onPressed: _pickProfilePhoto,
                                          icon: const Icon(Icons.camera_alt_rounded, size: 17, color: darkPrimary),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 15),
                                  Text(
                                    name,
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 27,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.2,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    email,
                                    textAlign: TextAlign.center,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 13,
                                    ),
                                  ),
                                  const SizedBox(height: 13),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 13,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(30),
                                    ),
                                    child: const Text(
                                      'VERIFIED STUDENT',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 1,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(22),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Personal Information',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                      color: darkPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 13),
                                  LayoutBuilder(
                                    builder: (context, constraints) {
                                      final twoColumns = false;
                                      final items = [
                                        [
                                          Icons.badge_outlined,
                                          'Enrollment Number',
                                          enrollment
                                        ],
                                        [Icons.phone_outlined, 'Phone Number', phone],
                                        [
                                          Icons.school_outlined,
                                          'Department',
                                          department
                                        ],
                                        [
                                          Icons.calendar_month_outlined,
                                          'Semester',
                                          semester
                                        ],
                                      ];

                                      return Wrap(
                                        spacing: 12,
                                        runSpacing: 12,
                                        children: items.map((item) {
                                          final width = twoColumns
                                              ? (constraints.maxWidth - 12) / 2
                                              : constraints.maxWidth;
                                          return SizedBox(
                                            width: width,
                                            child: _profileDetailTile(
                                              item[0] as IconData,
                                              item[1] as String,
                                              item[2] as String,
                                            ),
                                          );
                                        }).toList(),
                                      );
                                    },
                                  ),
                                  const SizedBox(height: 18),
                                  Container(
                                    padding: const EdgeInsets.all(13),
                                    decoration: BoxDecoration(
                                      color: background,
                                      borderRadius: BorderRadius.circular(15),
                                    ),
                                    child: const Row(
                                      children: [
                                        Icon(
                                          Icons.security_rounded,
                                          color: primary,
                                          size: 21,
                                        ),
                                        SizedBox(width: 10),
                                        Expanded(
                                          child: Text(
                                            'Your account is securely connected with the university event system.',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: darkPrimary,
                                              height: 1.35,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 18),
                                  SizedBox(
                                    width: double.infinity,
                                    height: 53,
                                    child: ElevatedButton.icon(
                                      onPressed: _logout,
                                      icon: const Icon(Icons.logout_rounded),
                                      label: const Text(
                                        'LOGOUT',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.5,
                                        ),
                                      ),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: primary,
                                        foregroundColor: Colors.white,
                                        elevation: 0,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(15),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _profileDetailTile(IconData icon, String title, String value) {
    return _HoverGlow(
      borderRadius: BorderRadius.circular(15),
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: background.withValues(alpha: 0.75),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: primary.withValues(alpha: 0.07)),
          boxShadow: [
            BoxShadow(
              color: darkPrimary.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: primary.withValues(alpha: 0.09),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, color: primary, size: 20),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: Colors.black54),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    value,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: darkPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyState(
      IconData icon,
      String title,
      String subtitle,
      ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(40),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Icon(icon, size: 55, color: Colors.black38),
          const SizedBox(height: 15),
          Text(
            title,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.bold,
              color: darkPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.black54),
          ),
        ],
      ),
    );
  }

  void _showEventDetails(FirebaseEvent event) {
    final saved = savedEventIds.contains(event.id);
    final interested = interestedEventIds.contains(event.id);
    final registered = registeredEventIds.contains(event.id);

    showDialog(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: 650,
              maxHeight: 720,
            ),
            child: Container(
              decoration: BoxDecoration(
                color: lightCard,
                borderRadius: BorderRadius.circular(25),
              ),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: 120,
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [darkPrimary, primary],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(25),
                        ),
                      ),
                      child: Center(
                        child: Container(
                          width: 62,
                          height: 62,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.13),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            _categoryIcon(event.category),
                            color: Colors.white,
                            size: 32,
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(22),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(
                                  event.title,
                                  style: const TextStyle(
                                    fontSize: 25,
                                    fontWeight: FontWeight.bold,
                                    color: darkPrimary,
                                  ),
                                ),
                              ),
                              IconButton(
                                onPressed: () {
                                  _toggleSaved(event);
                                  Navigator.pop(dialogContext);
                                },
                                icon: Icon(
                                  saved
                                      ? Icons.favorite
                                      : Icons.favorite_border,
                                  color: accent,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: primary.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              event.category,
                              style: const TextStyle(
                                color: primary,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          _detailRow(
                            Icons.calendar_today_outlined,
                            event.date,
                          ),
                          _detailRow(
                            Icons.access_time_outlined,
                            event.time,
                          ),
                          _detailRow(
                            Icons.location_on_outlined,
                            event.venue,
                          ),
                          _detailRow(
                            Icons.people_outline,
                            'Capacity: ${event.capacity}',
                          ),
                          _detailRow(
                            Icons.event_available_outlined,
                            '${event.capacity - event.registeredCount} seats available',
                          ),
                          const SizedBox(height: 18),
                          const Text(
                            'About Event',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: darkPrimary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            event.description,
                            style: const TextStyle(
                              fontSize: 15,
                              height: 1.5,
                            ),
                          ),
                          const SizedBox(height: 20),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                Navigator.pop(dialogContext);
                                await _toggleInterested(event);
                              },
                              icon: Icon(
                                interested
                                    ? Icons.star
                                    : Icons.star_border,
                              ),
                              label: Text(
                                interested
                                    ? 'INTERESTED'
                                    : "I'M INTERESTED",
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: primary,
                                side: const BorderSide(color: primary),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 15,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            height: 52,
                            child: ElevatedButton(
                              onPressed:
                              registered ||
                                  _isPastEventDate(event.date) ||
                                  event.registeredCount >=
                                      event.capacity
                                  ? null
                                  : () async {
                                Navigator.pop(dialogContext);
                                await _registerForEvent(event);
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: primary,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              child: Text(
                                registered
                                    ? 'REGISTERED'
                                    : _isPastEventDate(event.date)
                                    ? 'REGISTRATION CLOSED'
                                    : event.registeredCount >=
                                    event.capacity
                                    ? 'EVENT FULL'
                                    : 'REGISTER NOW',
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.center,
                            child: TextButton(
                              onPressed: () {
                                Navigator.pop(dialogContext);
                              },
                              child: const Text('CLOSE'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  IconData _categoryIcon(String category) {
    switch (category) {
      case 'Music':
        return Icons.music_note;
      case 'Academic':
        return Icons.school;
      case 'Sports':
        return Icons.sports_soccer;
      case 'Cultural':
        return Icons.theater_comedy;
      case 'Technical':
        return Icons.computer;
      default:
        return Icons.event;
    }
  }

  Widget _detailRow(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _logout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Logout'),
          content: const Text(
            'Are you sure you want to logout?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('CANCEL'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: primary,
                foregroundColor: Colors.white,
              ),
              child: const Text('LOGOUT'),
            ),
          ],
        );
      },
    );

    if (shouldLogout != true) return;

    await auth.signOut();

    if (!mounted) return;

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder: (context) => const LoginPage(),
      ),
          (route) => false,
    );
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }
}

class _HoverGlow extends StatefulWidget {
  final Widget child;
  final BorderRadius borderRadius;

  const _HoverGlow({
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(20)),
  });

  @override
  State<_HoverGlow> createState() => _HoverGlowState();
}

class _HoverGlowState extends State<_HoverGlow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        transform: Matrix4.translationValues(0, _hovered ? -3 : 0, 0),
        decoration: BoxDecoration(
          borderRadius: widget.borderRadius,
          boxShadow: [
            BoxShadow(
              color: (_hovered ? accent : darkPrimary).withValues(
                alpha: _hovered ? 0.24 : 0.09,
              ),
              blurRadius: _hovered ? 26 : 12,
              spreadRadius: _hovered ? 1 : 0,
              offset: Offset(0, _hovered ? 10 : 4),
            ),
          ],
        ),
        child: widget.child,
      ),
    );
  }
}

class CategoryEventsPage extends StatefulWidget {
  final String category;
  final List<FirebaseEvent> events;
  final Set<String> savedEventIds;
  final Set<String> interestedEventIds;
  final Set<String> registeredEventIds;
  final Map<String, String> registrationStatuses;
  final Future<void> Function(FirebaseEvent) onSave;
  final Future<void> Function(FirebaseEvent) onInterested;
  final Future<void> Function(FirebaseEvent) onRegister;
  final void Function(FirebaseEvent) onDetails;

  const CategoryEventsPage({
    super.key,
    required this.category,
    required this.events,
    required this.savedEventIds,
    required this.interestedEventIds,
    required this.registeredEventIds,
    required this.registrationStatuses,
    required this.onSave,
    required this.onInterested,
    required this.onRegister,
    required this.onDetails,
  });

  @override
  State<CategoryEventsPage> createState() => _CategoryEventsPageState();
}

class _CategoryEventsPageState extends State<CategoryEventsPage> {
  final TextEditingController searchController = TextEditingController();
  String query = '';

  List<FirebaseEvent> get visibleEvents {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return widget.events;
    return widget.events.where((event) =>
    event.title.toLowerCase().contains(q) ||
        event.venue.toLowerCase().contains(q) ||
        event.date.toLowerCase().contains(q) ||
        event.description.toLowerCase().contains(q),
    ).toList();
  }

  IconData get categoryIcon {
    switch (widget.category) {
      case 'Music': return Icons.music_note_rounded;
      case 'Academic': return Icons.school_rounded;
      case 'Sports': return Icons.sports_soccer_rounded;
      case 'Cultural': return Icons.theater_comedy_rounded;
      case 'Technical': return Icons.computer_rounded;
      default: return Icons.event_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: darkPrimary,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          '${widget.category} Events',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 1050
              ? 3
              : constraints.maxWidth >= 650
              ? 2
              : 1;

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 30),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [darkPrimary, primary],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: primary.withValues(alpha: 0.15),
                        blurRadius: 22,
                        offset: const Offset(0, 9),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 62,
                        height: 62,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.13),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Icon(categoryIcon, color: Colors.white, size: 31),
                      ),
                      const SizedBox(width: 15),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${widget.category} Events',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 24,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              '${widget.events.length} upcoming events • Explore and register',
                              style: const TextStyle(color: Colors.white70, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: searchController,
                  onChanged: (value) => setState(() => query = value),
                  decoration: InputDecoration(
                    hintText: 'Search ${widget.category.toLowerCase()} events...',
                    prefixIcon: const Icon(Icons.search_rounded, color: accent),
                    suffixIcon: query.isEmpty
                        ? null
                        : IconButton(
                      onPressed: () {
                        searchController.clear();
                        setState(() => query = '');
                      },
                      icon: const Icon(Icons.clear_rounded),
                    ),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: primary.withValues(alpha: 0.08)),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Upcoming ${widget.category}',
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          color: darkPrimary,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                      decoration: BoxDecoration(
                        color: primary.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '${visibleEvents.length}',
                        style: const TextStyle(color: primary, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (visibleEvents.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(35),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 14,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: const Column(
                      children: [
                        Icon(Icons.search_off_rounded, size: 50, color: Colors.black38),
                        SizedBox(height: 12),
                        Text(
                          'No events found',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: darkPrimary,
                          ),
                        ),
                        SizedBox(height: 5),
                        Text(
                          'Try a different event name or venue.',
                          style: TextStyle(color: Colors.black54),
                        ),
                      ],
                    ),
                  )
                else
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: visibleEvents.length,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      crossAxisSpacing: 16,
                      mainAxisSpacing: 16,
                      mainAxisExtent: columns == 1 ? 375 : 365,
                    ),
                    itemBuilder: (context, index) => _categoryEventCard(visibleEvents[index]),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _categoryEventCard(FirebaseEvent event) {
    final available = event.capacity - event.registeredCount;
    final saved = widget.savedEventIds.contains(event.id);
    final interested = widget.interestedEventIds.contains(event.id);
    final registered = widget.registeredEventIds.contains(event.id);
    final status = widget.registrationStatuses[event.id];

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: primary.withValues(alpha: 0.08)),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.11),
            blurRadius: 22,
            offset: const Offset(0, 9),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.035),
            blurRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 112,
            child: Stack(
              fit: StackFit.expand,
              children: [
                _eventArtwork(event, height: 112),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x12000000), Color(0x99000000)],
                    ),
                  ),
                ),
                Positioned(
                  left: 14,
                  bottom: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: darkPrimary.withValues(alpha: 0.88),
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(color: gold.withValues(alpha: 0.65)),
                    ),
                    child: Text(
                      event.category.toUpperCase(),
                      style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 0.8),
                    ),
                  ),
                ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: Material(
                    color: Colors.white.withValues(alpha: 0.94),
                    shape: const CircleBorder(),
                    child: IconButton(
                      constraints: const BoxConstraints.tightFor(width: 38, height: 38),
                      padding: EdgeInsets.zero,
                      tooltip: saved ? 'Remove from saved' : 'Save event',
                      onPressed: () async {
                        await widget.onSave(event);
                        if (mounted) setState(() {});
                      },
                      icon: Icon(saved ? Icons.favorite_rounded : Icons.favorite_border_rounded, color: accent, size: 20),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(15, 14, 15, 13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    event.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                      color: darkPrimary,
                    ),
                  ),
                  const SizedBox(height: 9),
                  Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    children: [
                      _miniInfo(Icons.calendar_today_rounded, event.date),
                      _miniInfo(Icons.access_time_rounded, event.time),
                      _miniInfo(Icons.location_on_rounded, event.venue),
                    ],
                  ),
                  const SizedBox(height: 9),
                  Text(
                    event.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.black54, height: 1.35, fontSize: 12),
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      _availabilityChip(available),
                      if (registered && status != null) ...[
                        const SizedBox(width: 6),
                        Flexible(child: _statusChipLocal(status)),
                      ],
                    ],
                  ),
                  const SizedBox(height: 9),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => widget.onDetails(event),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: primary,
                            side: const BorderSide(color: primary),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          child: const Text('DETAILS', style: TextStyle(fontWeight: FontWeight.w800)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: registered || available <= 0
                              ? null
                              : () async {
                            await widget.onRegister(event);
                            if (mounted) setState(() {});
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            elevation: 0,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          child: Text(
                            registered ? 'REGISTERED' : available <= 0 ? 'FULL' : 'REGISTER',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        await widget.onInterested(event);
                        if (mounted) setState(() {});
                      },
                      icon: Icon(
                        interested ? Icons.star_rounded : Icons.star_border_rounded,
                        size: 18,
                      ),
                      label: Text(interested ? 'INTERESTED' : 'MARK INTERESTED'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: interested ? accent : primary,
                        side: BorderSide(color: interested ? accent : primary),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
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

  Widget _miniInfo(IconData icon, String text) => Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7), decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(10)), child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 14, color: primary), const SizedBox(width: 5), Text(text, style: const TextStyle(fontSize: 11, color: darkPrimary, fontWeight: FontWeight.w600))]));

  Widget _availabilityChip(int available) { final color = available <= 10 ? Colors.red.shade700 : Colors.green.shade700; return Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6), decoration: BoxDecoration(color: color.withValues(alpha: 0.09), borderRadius: BorderRadius.circular(20)), child: Text(available <= 10 ? '$available seats left' : '$available seats available', style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.bold))); }

  Widget _statusChipLocal(String status) { final lower=status.toLowerCase(); final positive=lower.contains('confirmed')||lower.contains('pass')||lower.contains('qr')||lower.contains('completed'); final color=positive?Colors.green.shade700:Colors.orange.shade800; return Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6), decoration: BoxDecoration(color: color.withValues(alpha:0.09), borderRadius: BorderRadius.circular(20)), child: Text(status, style: TextStyle(fontSize:11,color:color,fontWeight:FontWeight.bold))); }

  @override
  void dispose() { searchController.dispose(); super.dispose(); }
}