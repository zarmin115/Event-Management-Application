// cSpell:ignore Evercrest EVERCREST

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'login.dart';

/// Evercrest University - Admin Panel
///
/// Firestore collections:
/// students       -> student profiles
/// events         -> university events
/// registrations  -> event registrations and cancellation requests
///
/// Registration workflow:
/// Student registers -> Pending Approval -> Admin Approves -> Confirmed
/// Student requests cancellation -> Cancellation Pending
/// -> Admin Approves -> Cancelled
class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  // ---------------------------------------------------------
  // COLORS
  // ---------------------------------------------------------

  static const Color maroon = Color(0xFF5B1720);
  static const Color darkMaroon = Color(0xFF3C0C0C);
  static const Color cream = Color(0xFFF1DDD8);
  static const Color lightCream = Color(0xFFF8F3F0);
  static const Color rose = Color(0xFFC98278);
  static const Color softRose = Color(0xFFE8B4A8);
  static const Color textDark = Color(0xFF301419);
  static const Color mutedText = Color(0xFF806A6E);
  static const Color green = Color(0xFF2E7D52);
  static const Color orange = Color(0xFFC77719);
  static const Color blue = Color(0xFF3C68A8);

  // ---------------------------------------------------------
  // FIREBASE
  // ---------------------------------------------------------

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  final TextEditingController _searchController =
  TextEditingController();

  // ---------------------------------------------------------
  // VARIABLES
  // ---------------------------------------------------------

  int _selectedPage = 0;

  String _search = '';

  bool _loading = true;

  String? _error;

  List<QueryDocumentSnapshot<Map<String, dynamic>>> _students = [];

  List<QueryDocumentSnapshot<Map<String, dynamic>>> _events = [];

  List<QueryDocumentSnapshot<Map<String, dynamic>>> _registrations = [];

  // ---------------------------------------------------------
  // INIT
  // ---------------------------------------------------------

  @override
  void initState() {
    super.initState();

    _searchController.addListener(() {
      setState(() {
        _search =
            _searchController.text.trim().toLowerCase();
      });
    });

    _loadData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------
  // LOAD DATA
  // ---------------------------------------------------------

  Future<void> _loadData() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final results = await Future.wait([
        _db.collection('students').get(),
        _db.collection('events').get(),
        _db.collection('registrations').get(),
      ]);

      if (!mounted) {
        return;
      }

      setState(() {
        _students = results[0]
            .docs
            .cast<QueryDocumentSnapshot<Map<String, dynamic>>>();

        _events = results[1]
            .docs
            .cast<QueryDocumentSnapshot<Map<String, dynamic>>>();

        _registrations = results[2]
            .docs
            .cast<QueryDocumentSnapshot<Map<String, dynamic>>>();

        _loading = false;
      });
    } catch (e) {
      debugPrint('ADMIN LOAD ERROR: $e');

      if (!mounted) {
        return;
      }

      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  // ---------------------------------------------------------
  // LOGOUT
  // ---------------------------------------------------------

  Future<void> _logout() async {
    await FirebaseAuth.instance.signOut();

    if (!mounted) {
      return;
    }

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder: (context) => const LoginPage(),
      ),
          (route) => false,
    );
  }

  // ---------------------------------------------------------
  // MESSAGE
  // ---------------------------------------------------------

  void _message(
      String text, {
        bool success = false,
      }) {
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context)
        .hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              success
                  ? Icons.check_circle_rounded
                  : Icons.info_rounded,
              color: Colors.white,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(text),
            ),
          ],
        ),
        backgroundColor:
        success ? green : darkMaroon,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(18),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
    );
  }

  // ---------------------------------------------------------
  // HELPERS
  // ---------------------------------------------------------

  String _value(
      QueryDocumentSnapshot<Map<String, dynamic>> doc,
      String key,
      ) {
    return (doc.data()[key] ?? '').toString();
  }

  int _intValue(
      QueryDocumentSnapshot<Map<String, dynamic>> doc,
      String key,
      ) {
    final value = doc.data()[key];

    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(
      (value ?? '0').toString(),
    ) ??
        0;
  }

  QueryDocumentSnapshot<Map<String, dynamic>>? _student(
      String id,
      ) {
    for (final student in _students) {
      if (student.id == id) {
        return student;
      }
    }

    return null;
  }

  QueryDocumentSnapshot<Map<String, dynamic>>? _event(
      String id,
      ) {
    for (final event in _events) {
      if (event.id == id) {
        return event;
      }
    }

    return null;
  }

  String _studentId(
      Map<String, dynamic> data,
      ) {
    return (
        data['studentUid'] ??
            data['studentId'] ??
            data['uid'] ??
            ''
    ).toString();
  }

  String _registrationStatus(
      QueryDocumentSnapshot<Map<String, dynamic>> doc,
      ) {
    final status = _value(doc, 'status');

    if (status.isEmpty) {
      return 'Pending Approval';
    }

    return status;
  }

  // ---------------------------------------------------------
  // PENDING REGISTRATIONS
  // ---------------------------------------------------------

  bool _isRegistrationPending(
      QueryDocumentSnapshot<Map<String, dynamic>> doc,
      ) {
    final data = doc.data();

    final status =
    _registrationStatus(doc).toLowerCase();

    final cancellation =
        data['cancellationRequested'] == true ||
            status.contains('cancellation pending') ||
            status.contains('pending cancellation');

    return !cancellation &&
        (status.contains('pending') ||
            status.contains('approval'));
  }

  // ---------------------------------------------------------
  // PENDING CANCELLATIONS
  // ---------------------------------------------------------

  bool _isCancellationPending(
      QueryDocumentSnapshot<Map<String, dynamic>> doc,
      ) {
    final data = doc.data();

    final status =
    _registrationStatus(doc).toLowerCase();

    return data['cancelRequested'] == true ||
        data['cancellationRequested'] == true ||
        status.contains('cancellation requested') ||
        status.contains('cancellation pending') ||
        status.contains('pending cancellation');
  }

  List<QueryDocumentSnapshot<Map<String, dynamic>>>
  get _pendingRegistrations {
    return _registrations
        .where(_isRegistrationPending)
        .toList();
  }

  List<QueryDocumentSnapshot<Map<String, dynamic>>>
  get _pendingCancellations {
    return _registrations
        .where(_isCancellationPending)
        .toList();
  }

  List<QueryDocumentSnapshot<Map<String, dynamic>>>
  get _completed {
    return _registrations.where((doc) {
      final status =
      _registrationStatus(doc).toLowerCase();

      final data = doc.data();
      final role = (data['registrationRole'] ?? '').toString().toLowerCase();
      final participationConfirmed = data['participationConfirmed'] == true;
      final certificateIssued = data['certificateIssued'] == true;
      final eligibleStatus = status.contains('confirmed') ||
          status.contains('complete') || status.contains('certified');
      return certificateIssued || participationConfirmed ||
          status.contains('complete') || status.contains('certified') ||
          (role == 'participant' && eligibleStatus);
    }).toList();
  }

  // ---------------------------------------------------------
  // GMAIL NOTIFICATIONS (uses the existing Node.js server)
  // ---------------------------------------------------------

  // Flutter Web/Windows and the local email server are running on
  // the same computer. If testing on a physical phone, use the PC's
  // LAN IP address instead of localhost.
  static const String _notificationServer = 'http://localhost:3000';

  Future<bool> _postEmailNotification(
      String endpoint,
      Map<String, dynamic> body,
      ) async {
    try {
      final auth = FirebaseAuth.instance;
      User? user = auth.currentUser;

      // Wait briefly for Firebase Web to restore the signed-in session.
      if (user == null) {
        try {
          user = await auth
              .idTokenChanges()
              .firstWhere((candidate) => candidate != null)
              .timeout(const Duration(seconds: 8));
        } catch (e) {
          debugPrint('EMAIL NOTIFICATION: Firebase session unavailable: $e');
        }
      }

      if (user == null) {
        debugPrint(
          'EMAIL NOTIFICATION: no signed-in Firebase user. '
              'Check that login succeeded in the same Firebase project/app.',
        );
        return false;
      }

      final token = await user.getIdToken(true);
      if (token == null || token.isEmpty) {
        debugPrint('EMAIL NOTIFICATION: Firebase ID token is missing.');
        return false;
      }
      debugPrint('EMAIL NOTIFICATION: using Firebase UID ${user.uid}.');

      final response = await http
          .post(
        Uri.parse('$_notificationServer$endpoint'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode(body),
      )
          .timeout(const Duration(seconds: 25));

      final responseBody = response.body.trim();
      if (responseBody.startsWith('<')) {
        debugPrint(
          'EMAIL NOTIFICATION FAILED: $endpoint returned HTML instead of JSON. '
              'HTTP ${response.statusCode}; check that this route exists in '
              'email_backend/server.js. Response: '
              '${responseBody.substring(0, responseBody.length > 180 ? 180 : responseBody.length)}',
        );
        return false;
      }

      dynamic decoded;
      try {
        decoded = responseBody.isNotEmpty
            ? jsonDecode(responseBody)
            : <String, dynamic>{};
      } on FormatException catch (e) {
        debugPrint(
          'EMAIL NOTIFICATION FAILED: invalid JSON from $endpoint '
              '(HTTP ${response.statusCode}): $e; body=$responseBody',
        );
        return false;
      }

      final ok = response.statusCode >= 200 &&
          response.statusCode < 300 &&
          decoded is Map &&
          decoded['success'] == true;

      if (!ok) {
        debugPrint(
          'EMAIL NOTIFICATION FAILED: HTTP ${response.statusCode} '
              '$endpoint $decoded',
        );
      } else {
        debugPrint('EMAIL NOTIFICATION SENT: $endpoint $decoded');
      }
      return ok;
    } catch (e) {
      debugPrint('EMAIL NOTIFICATION ERROR ($endpoint): $e');
      return false;
    }
  }

  Future<bool> _sendRegistrationEmail(
      String registrationId, {String? notificationType}
      ) {
    return _postEmailNotification(
      '/send-registration-notification',
      {
        'registrationId': registrationId,
        if (notificationType != null) 'notificationType': notificationType,
      },
    );
  }

  Future<bool> _sendParticipationEmail(String registrationId) {
    return _postEmailNotification(
      '/send-participation-notification',
      {'registrationId': registrationId},
    );
  }

  Future<bool> _sendEventAnnouncement(String eventId) {
    return _postEmailNotification(
      '/send-event-notification',
      {'eventId': eventId},
    );
  }

  // ---------------------------------------------------------
  // REGISTRATION APPROVAL
  // ---------------------------------------------------------

  Future<void> _approveRegistration(String id) async {
    try {
      await _db.collection('registrations').doc(id).update({
        'status': 'Confirmed',
        'approvedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      final emailSent = await _sendRegistrationEmail(id);
      await _loadData();

      _message(
        emailSent
            ? 'Registration approved and Gmail notification sent.'
            : 'Registration approved, but Gmail notification was not sent. Check the email server.',
        success: true,
      );
    } catch (e) {
      debugPrint('APPROVE REGISTRATION ERROR: $e');
      _message('Could not approve registration. Please try again.');
    }
  }

  // ---------------------------------------------------------
  // REGISTRATION REJECTION
  // ---------------------------------------------------------

  Future<void> _rejectRegistration(String id) async {
    try {
      await _db.collection('registrations').doc(id).update({
        'status': 'Rejected',
        'rejectedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      final emailSent = await _sendRegistrationEmail(id);
      await _loadData();

      _message(
        emailSent
            ? 'Registration rejected and Gmail notification sent.'
            : 'Registration rejected, but Gmail notification was not sent. Check the email server.',
        success: true,
      );
    } catch (e) {
      debugPrint('REJECT REGISTRATION ERROR: $e');
      _message('Could not reject registration. Please try again.');
    }
  }

  // ---------------------------------------------------------
  // CANCELLATION APPROVAL
  // ---------------------------------------------------------

  Future<void> _approveCancellation(String id) async {
    try {
      await _db.collection('registrations').doc(id).update({
        'status': 'Cancelled',
        'cancellationRequested': false,
        'cancellationApprovedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      final emailSent = await _sendRegistrationEmail(id);
      await _loadData();

      _message(
        emailSent
            ? 'Cancellation approved and Gmail notification sent.'
            : 'Cancellation approved, but Gmail notification was not sent. Check the email server.',
        success: true,
      );
    } catch (e) {
      debugPrint('APPROVE CANCELLATION ERROR: $e');
      _message('Could not approve cancellation. Please try again.');
    }
  }

  // ---------------------------------------------------------
  // CANCELLATION REJECTION
  // ---------------------------------------------------------

  Future<void> _rejectCancellation(String id) async {
    try {
      await _db.collection('registrations').doc(id).update({
        'status': 'Confirmed',
        'cancellationRequested': false,
        'cancellationRejectedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Keep the registration Confirmed, but send a distinct cancellation-decision email.
      final emailSent = await _sendRegistrationEmail(
        id, notificationType: 'cancellation_rejected',
      );
      await _loadData();

      _message(
        emailSent
            ? 'Cancellation rejected and Gmail notification sent.'
            : 'Cancellation rejected, but Gmail notification was not sent. Check the email server.',
        success: true,
      );
    } catch (e) {
      debugPrint('REJECT CANCELLATION ERROR: $e');
      _message('Could not reject cancellation. Please try again.');
    }
  }

  // ---------------------------------------------------------
  // DELETE STUDENT
  // ---------------------------------------------------------

  Future<void> _deleteStudent(
      String id,
      ) async {
    final ok = await _confirm(
      'Delete Student?',
      'This will permanently remove the student profile from Firestore.',
    );

    if (!ok) {
      return;
    }

    try {
      await _db
          .collection('students')
          .doc(id)
          .delete();

      await _loadData();

      _message(
        'Student deleted successfully.',
        success: true,
      );
    } catch (e) {
      _message(
        'Unable to delete student.',
      );
    }
  }

  // ---------------------------------------------------------
  // SAVE STUDENT
  // ---------------------------------------------------------

  Future<void> _saveStudent({
    String? id,
    required Map<String, dynamic> data,
  }) async {
    try {
      if (id == null) {
        await _db.collection('students').add({
          ...data,
          'createdAt':
          FieldValue.serverTimestamp(),
        });

        _message(
          'Student added successfully.',
          success: true,
        );
      } else {
        await _db
            .collection('students')
            .doc(id)
            .update({
          ...data,
          'updatedAt':
          FieldValue.serverTimestamp(),
        });

        _message(
          'Student updated successfully.',
          success: true,
        );
      }

      await _loadData();
    } catch (e) {
      debugPrint(
        'STUDENT SAVE ERROR: $e',
      );

      _message(
        'Unable to save student.',
      );
    }
  }

  // ---------------------------------------------------------
  // DELETE EVENT
  // ---------------------------------------------------------

  Future<void> _deleteEvent(
      String id,
      ) async {
    final ok = await _confirm(
      'Delete Event?',
      'This will permanently remove the event from Firestore.',
    );

    if (!ok) {
      return;
    }

    try {
      await _db
          .collection('events')
          .doc(id)
          .delete();

      await _loadData();

      _message(
        'Event deleted successfully.',
        success: true,
      );
    } catch (e) {
      _message(
        'Unable to delete event.',
      );
    }
  }

  // ---------------------------------------------------------
  // SAVE EVENT
  // ---------------------------------------------------------

  Future<void> _saveEvent({
    String? id,
    required Map<String, dynamic> data,
  }) async {
    try {
      if (id == null) {
        final created = await _db.collection('events').add({
          ...data,
          'createdAt': FieldValue.serverTimestamp(),
        });

        // The backend sends a new-event email to students with valid
        // email addresses. The event is saved even if email delivery fails.
        final emailSent = await _sendEventAnnouncement(created.id);
        _message(
          emailSent
              ? 'Event created and Gmail announcement sent to students.'
              : 'Event created, but Gmail announcement was not sent. Check the email server.',
          success: true,
        );
      } else {
        await _db.collection('events').doc(id).update({
          ...data,
          'updatedAt': FieldValue.serverTimestamp(),
        });

        _message('Event updated successfully.', success: true);
      }

      await _loadData();
    } catch (e) {
      debugPrint('EVENT SAVE ERROR: $e');
      _message('Unable to save event.');
    }
  }

  // ---------------------------------------------------------
  // CONFIRM DIALOG
  // ---------------------------------------------------------

  Future<bool> _confirm(
      String title,
      String body,
      ) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: lightCream,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            title,
            style: const TextStyle(
              color: darkMaroon,
              fontWeight: FontWeight.w800,
            ),
          ),
          content: Text(
            body,
            style: const TextStyle(
              color: mutedText,
              height: 1.5,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context, false);
              },
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: maroon,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                Navigator.pop(context, true);
              },
              child: const Text('Confirm'),
            ),
          ],
        );
      },
    );

    return result == true;
  }

  // ---------------------------------------------------------
  // MAIN BUILD
  // ---------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: lightCream,
      body: Row(
        children: [
          _buildSidebar(),
          Expanded(
            child: _buildContent(),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------
  // SIDEBAR
  // ---------------------------------------------------------

  Widget _buildSidebar() {
    final items = <Map<String, dynamic>>[
      {
        'icon': Icons.dashboard_rounded,
        'title': 'Dashboard',
      },
      {
        'icon': Icons.people_alt_rounded,
        'title': 'Students',
      },
      {
        'icon': Icons.event_rounded,
        'title': 'Events',
      },
      {
        'icon': Icons.assignment_rounded,
        'title': 'Registrations',
      },
      {
        'icon': Icons.payments_rounded,
        'title': 'Payments',
      },
      {
        'icon': Icons.cancel_rounded,
        'title': 'Cancellations',
      },
      {
        'icon': Icons.workspace_premium_rounded,
        'title': 'Certificates',
      },
    ];

    return Container(
      width: 260,
      decoration: BoxDecoration(
        color: darkMaroon,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 25,
            offset: const Offset(5, 0),
          ),
        ],
      ),
      child: Column(
        children: [
          const SizedBox(height: 30),

          Padding(
            padding:
            const EdgeInsets.symmetric(horizontal: 24),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: softRose,
                    borderRadius:
                    BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.school_rounded,
                    color: darkMaroon,
                    size: 25,
                  ),
                ),
                const SizedBox(width: 13),
                const Expanded(
                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    children: [
                      Text(
                        'EVERCREST',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.2,
                        ),
                      ),
                      Text(
                        'UNIVERSITY',
                        style: TextStyle(
                          color: softRose,
                          fontSize: 9,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 2.1,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 42),

          const Padding(
            padding:
            EdgeInsets.symmetric(horizontal: 25),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'MAIN MENU',
                style: TextStyle(
                  color: softRose,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.5,
                ),
              ),
            ),
          ),

          const SizedBox(height: 12),

          // Keep the menu scrollable so the sidebar does not overflow
          // vertically on shorter laptop/browser windows.
          Expanded(
            child: ListView.builder(
              padding: EdgeInsets.zero,
              itemCount: items.length,
              itemBuilder: (context, index) {
                return _sidebarItem(
                  items[index]['icon'] as IconData,
                  items[index]['title'] as String,
                  index,
                );
              },
            ),
          ),

          Container(
            margin:
            const EdgeInsets.fromLTRB(18, 0, 18, 14),
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color:
              Colors.white.withValues(alpha: 0.07),
              borderRadius:
              BorderRadius.circular(18),
              border: Border.all(
                color:
                softRose.withValues(alpha: 0.12),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: rose,
                  ),
                  child: const Icon(
                    Icons.admin_panel_settings_rounded,
                    color: Colors.white,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 11),
                const Expanded(
                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Administrator',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'System Admin',
                        style: TextStyle(
                          color: softRose,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          Padding(
            padding:
            const EdgeInsets.fromLTRB(18, 0, 18, 25),
            child: InkWell(
              onTap: _logout,
              borderRadius:
              BorderRadius.circular(14),
              child: Container(
                padding:
                const EdgeInsets.symmetric(
                  vertical: 12,
                  horizontal: 14,
                ),
                decoration: BoxDecoration(
                  color: Colors.white
                      .withValues(alpha: 0.06),
                  borderRadius:
                  BorderRadius.circular(14),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.logout_rounded,
                      color: softRose,
                      size: 18,
                    ),
                    SizedBox(width: 10),
                    Text(
                      'Logout',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------
  // SIDEBAR ITEM
  // ---------------------------------------------------------

  Widget _sidebarItem(
      IconData icon,
      String title,
      int index,
      ) {
    final selected = _selectedPage == index;

    return Padding(
      padding:
      const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 3,
      ),
      child: InkWell(
        onTap: () {
          setState(() {
            _selectedPage = index;
          });
        },
        borderRadius:
        BorderRadius.circular(14),
        child: AnimatedContainer(
          duration:
          const Duration(milliseconds: 180),
          padding:
          const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 13,
          ),
          decoration: BoxDecoration(
            color: selected
                ? const Color(0xFF63302D)
                : Colors.transparent,
            borderRadius:
            BorderRadius.circular(14),
            border: selected
                ? Border.all(
              color:
              softRose.withValues(alpha: 0.38),
            )
                : null,
          ),
          child: Row(
            children: [
              Icon(
                icon,
                color: selected
                    ? Colors.white
                    : Colors.white70,
                size: 19,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: selected
                        ? Colors.white
                        : Colors.white70,
                    fontSize: 11.5,
                    fontWeight: selected
                        ? FontWeight.w800
                        : FontWeight.w500,
                  ),
                ),
              ),
              if (index == 4 &&
                  _pendingCancellations.isNotEmpty)
                _countBadge(
                  _pendingCancellations.length,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _countBadge(int number) {
    return Container(
      padding:
      const EdgeInsets.symmetric(
        horizontal: 7,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: rose,
        borderRadius:
        BorderRadius.circular(20),
      ),
      child: Text(
        '$number',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 8,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  // ---------------------------------------------------------
  // CONTENT
  // ---------------------------------------------------------

  Widget _buildContent() {
    // Keep this title list aligned with the seven sidebar pages (indexes 0-6).
    final titles = [
      'Dashboard',
      'Student Management',
      'Event Management',
      'Registration Approvals',
      'Payment Summary',
      'Cancellation Requests',
      'Certificates',
    ];

    return Column(
      children: [
        _header(titles[_selectedPage]),
        Expanded(
          child: _loading
              ? const Center(
            child: CircularProgressIndicator(
              color: maroon,
            ),
          )
              : _error != null
              ? _errorView()
              : _page(),
        ),
      ],
    );
  }

  // ---------------------------------------------------------
  // HEADER
  // ---------------------------------------------------------

  Widget _header(String title) {
    return Container(
      height: 82,
      padding:
      const EdgeInsets.symmetric(horizontal: 32),
      decoration:
      const BoxDecoration(
        color: Colors.white,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: textDark,
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                const Text(
                  'Evercrest University • Administration Panel',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: mutedText,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 16),

          SizedBox(
            width: 230,
            height: 42,
            child: TextField(
              controller: _searchController,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Search students, events...',
                hintStyle: const TextStyle(
                  color: mutedText,
                  fontSize: 11,
                ),
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: maroon,
                  size: 19,
                ),
                filled: true,
                fillColor: lightCream,
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(13),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),

          const SizedBox(width: 10),

          IconButton(
            onPressed: _loadData,
            tooltip: 'Refresh',
            icon: const Icon(
              Icons.refresh_rounded,
              color: maroon,
            ),
          ),

          const SizedBox(width: 7),

          Container(
            width: 42,
            height: 42,
            decoration:
            const BoxDecoration(
              color: maroon,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.person_rounded,
              color: Colors.white,
              size: 21,
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------
  // PAGE SELECTOR
  // ---------------------------------------------------------

  Widget _page() {
    switch (_selectedPage) {
      case 1:
        return _studentsPage();

      case 2:
        return _eventsPage();

      case 3:
        return _registrationsPage();

      case 4:
        return _paymentsPage();

      case 5:
        return _cancellationsPage();

      case 6:
        return _certificatesPage();

      default:
        return _dashboardPage();
    }
  }

  // ---------------------------------------------------------
  // ERROR VIEW
  // ---------------------------------------------------------

  Widget _errorView() {
    return Center(
      child: Container(
        width: 520,
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius:
          BorderRadius.circular(22),
          border:
          Border.all(color: cream),
        ),
        child: Column(
          mainAxisSize:
          MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              color: maroon,
              size: 48,
            ),
            const SizedBox(height: 14),
            const Text(
              'Data could not be loaded',
              style: TextStyle(
                color: darkMaroon,
                fontSize: 19,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _error ?? 'Unknown Firebase error',
              textAlign: TextAlign.center,
              maxLines: 5,
              overflow:
              TextOverflow.ellipsis,
              style: const TextStyle(
                color: mutedText,
                fontSize: 11,
              ),
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: _loadData,
              icon: const Icon(
                Icons.refresh_rounded,
              ),
              label:
              const Text('Try Again'),
              style:
              ElevatedButton.styleFrom(
                backgroundColor: maroon,
                foregroundColor:
                Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------
  // DASHBOARD
  // ---------------------------------------------------------

  Widget _dashboardPage() {
    return SingleChildScrollView(
      padding:
      const EdgeInsets.fromLTRB(
        32,
        28,
        32,
        35,
      ),
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          _welcomeBanner(),

          const SizedBox(height: 25),

          const Text(
            'Overview',
            style: TextStyle(
              color: textDark,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),

          const SizedBox(height: 13),

          Wrap(
            spacing: 14,
            runSpacing: 14,
            children: [
              _statCard(
                'Total Students',
                '${_students.length}',
                Icons.people_alt_rounded,
                blue,
              ),
              _statCard(
                'Total Events',
                '${_events.length}',
                Icons.event_rounded,
                maroon,
              ),
              _statCard(
                'Pending Registrations',
                '${_pendingRegistrations.length}',
                Icons.how_to_reg_rounded,
                orange,
              ),
              _statCard(
                'Cancellation Requests',
                '${_pendingCancellations.length}',
                Icons.cancel_rounded,
                Colors.red.shade700,
              ),
            ],
          ),

          const SizedBox(height: 28),

          LayoutBuilder(
            builder: (context, constraints) {
              final pendingCard = _dashboardListCard(
                'Pending Approvals',
                Icons.pending_actions_rounded,
                _pendingRegistrations,
                false,
              );
              final cancellationCard = _dashboardListCard(
                'Cancellation Requests',
                Icons.cancel_schedule_send_rounded,
                _pendingCancellations,
                true,
              );
              if (constraints.maxWidth < 850) {
                return Column(
                  children: [
                    pendingCard,
                    const SizedBox(height: 16),
                    cancellationCard,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: pendingCard),
                  const SizedBox(width: 18),
                  Expanded(child: cancellationCard),
                ],
              );
            },
          ),

          const SizedBox(height: 25),

          const Text(
            'Management',
            style: TextStyle(
              color: textDark,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),

          const SizedBox(height: 13),

          Wrap(
            spacing: 14,
            runSpacing: 14,
            children: [
              _managementCard(
                Icons.people_rounded,
                'Students',
                '${_students.length} records',
                    () {
                  setState(() {
                    _selectedPage = 1;
                  });
                },
              ),
              _managementCard(
                Icons.event_rounded,
                'Events',
                '${_events.length} events',
                    () {
                  setState(() {
                    _selectedPage = 2;
                  });
                },
              ),
              _managementCard(
                Icons.assignment_rounded,
                'Registrations',
                '${_pendingRegistrations.length} pending',
                    () {
                  setState(() {
                    _selectedPage = 3;
                  });
                },
              ),
              _managementCard(
                Icons.payments_rounded,
                'Payments',
                '${_registrations.length} records',
                    () {
                  setState(() {
                    _selectedPage = 4;
                  });
                },
              ),
              _managementCard(
                Icons.cancel_rounded,
                'Cancellations',
                '${_pendingCancellations.length} requests',
                    () {
                  setState(() {
                    _selectedPage = 5;
                  });
                },
              ),
            ],
          ),

          const SizedBox(height: 25),

          _footer(),
        ],
      ),
    );
  }

  // ---------------------------------------------------------
  // WELCOME BANNER
  // ---------------------------------------------------------

  Widget _welcomeBanner() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            darkMaroon,
            maroon,
          ],
        ),
        borderRadius:
        BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color:
              softRose.withValues(alpha: 0.38),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.school_rounded,
              color: softRose,
              size: 30,
            ),
          ),

          const SizedBox(width: 17),

          const Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  'Welcome, Administrator',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'Manage Evercrest University students, events and participation approvals from one place.',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 11.5,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),

          Container(
            padding:
            const EdgeInsets.symmetric(
              horizontal: 13,
              vertical: 8,
            ),
            decoration: BoxDecoration(
              color:
              Colors.white.withValues(alpha: 0.08),
              borderRadius:
              BorderRadius.circular(12),
            ),
            child: const Row(
              children: [
                Icon(
                  Icons.verified_user_rounded,
                  color: softRose,
                  size: 16,
                ),
                SizedBox(width: 7),
                Text(
                  'ADMIN',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------
  // STAT CARD
  // ---------------------------------------------------------

  Widget _statCard(
      String title,
      String value,
      IconData icon,
      Color color,
      ) {
    return Container(
      width: 220,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
        BorderRadius.circular(18),
        border:
        Border.all(color: cream),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color:
              color.withValues(alpha: 0.08),
              borderRadius:
              BorderRadius.circular(13),
            ),
            child: Icon(
              icon,
              color: color,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow:
                  TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: mutedText,
                    fontSize: 10.5,
                    height: 1.25,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: TextStyle(
                    color: color,
                    fontSize: 23,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------
  // MANAGEMENT CARD
  // ---------------------------------------------------------

  Widget _managementCard(
      IconData icon,
      String title,
      String subtitle,
      VoidCallback onTap,
      ) {
    return InkWell(
      onTap: onTap,
      borderRadius:
      BorderRadius.circular(18),
      child: Container(
        width: 220,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius:
          BorderRadius.circular(18),
          border:
          Border.all(color: cream),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color:
                maroon.withValues(alpha: 0.08),
                borderRadius:
                BorderRadius.circular(12),
              ),
              child: Icon(
                icon,
                color: maroon,
                size: 21,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: textDark,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: mutedText,
                      fontSize: 9,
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

  // ---------------------------------------------------------
  // DASHBOARD LIST CARD
  // ---------------------------------------------------------

  Widget _dashboardListCard(
      String title,
      IconData icon,
      List<QueryDocumentSnapshot<Map<String, dynamic>>>
      list,
      bool cancellation,
      ) {
    final visible = list.where((doc) {
      if (_search.isEmpty) {
        return true;
      }

      final student =
      _student(_studentId(doc.data()));

      final event =
      _event(_value(doc, 'eventId'));

      final studentName =
      _value(student ?? doc, 'name')
          .toLowerCase();

      final eventTitle =
      _value(event ?? doc, 'title')
          .toLowerCase();

      return studentName.contains(_search) ||
          eventTitle.contains(_search);
    }).take(5).toList();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
        BorderRadius.circular(20),
        border:
        Border.all(color: cream),
      ),
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color:
                  maroon.withValues(alpha: 0.08),
                  borderRadius:
                  BorderRadius.circular(11),
                ),
                child: Icon(
                  icon,
                  color: maroon,
                  size: 19,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: textDark,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                '${list.length}',
                style: const TextStyle(
                  color: maroon,
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          if (visible.isEmpty)
            _emptyMini(
              'No pending requests',
              Icons.check_circle_outline_rounded,
            )
          else
            ...visible.map((doc) {
              final studentId =
              _studentId(doc.data());

              final student =
              _student(studentId);

              final eventId =
              _value(doc, 'eventId');

              final event =
              _event(eventId);

              return _requestRow(
                doc,
                student,
                event,
                cancellation,
              );
            }),
        ],
      ),
    );
  }

  // ---------------------------------------------------------
  // REQUEST ROW
  // ---------------------------------------------------------

  Widget _requestRow(
      QueryDocumentSnapshot<Map<String, dynamic>> doc,
      QueryDocumentSnapshot<Map<String, dynamic>>? student,
      QueryDocumentSnapshot<Map<String, dynamic>>? event,
      bool cancellation,
      ) {
    final studentName = _value(student ?? doc, 'name');
    final eventTitle = _value(event ?? doc, 'title');
    final pendingColor = cancellation ? orange : const Color(0xFFB66A08);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: lightCream,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: cream.withValues(alpha: 0.9)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: maroon.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  cancellation ? Icons.cancel_outlined : Icons.person_outline_rounded,
                  color: maroon,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      studentName.isEmpty ? 'Unknown Student' : studentName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: textDark,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      eventTitle.isEmpty ? 'Unknown Event' : eventTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: mutedText, fontSize: 9.5),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: pendingColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  cancellation ? 'CANCELLATION PENDING' : 'PENDING',
                  style: TextStyle(
                    color: pendingColor,
                    fontSize: 8,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 7,
            runSpacing: 6,
            alignment: WrapAlignment.end,
            children: [
              _textAction('View', maroon, () {
                if (cancellation) {
                  _showCancellationDetails(doc);
                } else {
                  _showRegistrationDetails(doc);
                }
              }),
              _textAction(
                'Approve',
                green,
                    () => cancellation
                    ? _approveCancellation(doc.id)
                    : _approveRegistration(doc.id),
              ),
              _textAction(
                'Reject',
                Colors.red.shade700,
                    () => cancellation
                    ? _rejectCancellation(doc.id)
                    : _rejectRegistration(doc.id),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------
  // STUDENTS PAGE
  // ---------------------------------------------------------

  Widget _studentsPage() {
    final list = _students.where((doc) {
      if (_search.isEmpty) {
        return true;
      }

      final name =
      _value(doc, 'name').toLowerCase();

      final enrollment =
      _value(doc, 'enrollmentNo')
          .toLowerCase();

      final email =
      _value(doc, 'email')
          .toLowerCase();

      return name.contains(_search) ||
          enrollment.contains(_search) ||
          email.contains(_search);
    }).toList();

    return Column(
      children: [
        _pageToolbar(
          'Students',
          'Add, edit and manage university student records.',
          Icons.people_alt_rounded,
          'Add Student',
          _showStudentDialog,
        ),

        _searchBox(
          'Search by name, enrollment or email',
        ),

        Expanded(
          child: list.isEmpty
              ? _emptyPage(
            Icons.people_outline_rounded,
            'No students found',
            'Add a student to get started.',
          )
              : ListView.separated(
            padding:
            const EdgeInsets.fromLTRB(
              32,
              4,
              32,
              30,
            ),
            itemCount: list.length,
            separatorBuilder:
                (context, index) {
              return const SizedBox(
                height: 9,
              );
            },
            itemBuilder:
                (context, index) {
              return _studentTile(
                list[index],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _studentTile(
      QueryDocumentSnapshot<Map<String, dynamic>> doc,
      ) {
    return _dataCard(
      leading:
      Icons.person_rounded,
      title:
      _value(doc, 'name').isEmpty
          ? 'Unknown Student'
          : _value(doc, 'name'),
      subtitle:
      _value(doc, 'email'),
      details: [
        'Enrollment: ${_value(doc, 'enrollmentNo')}',
        'Phone: ${_value(doc, 'phone')}',
        'Department: ${_value(doc, 'department')}',
        'Semester: ${_value(doc, 'semester')}',
      ],
      actions: [
        _iconAction(
          Icons.edit_rounded,
          'Edit',
              () {
            _showStudentDialog(
              doc: doc,
            );
          },
        ),
        _iconAction(
          Icons.delete_outline_rounded,
          'Delete',
              () {
            _deleteStudent(doc.id);
          },
          danger: true,
        ),
      ],
    );
  }

  // ---------------------------------------------------------
  // EVENTS PAGE
  // ---------------------------------------------------------

  Widget _eventsPage() {
    final list = _events.where((doc) {
      if (_search.isEmpty) {
        return true;
      }

      final title =
      _value(doc, 'title').toLowerCase();

      final category =
      _value(doc, 'category')
          .toLowerCase();

      final venue =
      _value(doc, 'venue')
          .toLowerCase();

      return title.contains(_search) ||
          category.contains(_search) ||
          venue.contains(_search);
    }).toList();

    return Column(
      children: [
        _pageToolbar(
          'Events',
          'Create and manage Evercrest University events.',
          Icons.event_rounded,
          'Create Event',
          _showEventDialog,
        ),

        _searchBox(
          'Search by event name, category or venue',
        ),

        Expanded(
          child: list.isEmpty
              ? _emptyPage(
            Icons.event_busy_rounded,
            'No events found',
            'Create your first university event.',
          )
              : ListView.separated(
            padding:
            const EdgeInsets.fromLTRB(
              32,
              4,
              32,
              30,
            ),
            itemCount: list.length,
            separatorBuilder:
                (context, index) {
              return const SizedBox(
                height: 9,
              );
            },
            itemBuilder:
                (context, index) {
              return _eventTile(
                list[index],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _eventTile(
      QueryDocumentSnapshot<Map<String, dynamic>> doc,
      ) {
    final category =
    _value(doc, 'category');

    return _dataCard(
      leading:
      _eventIcon(category),
      title:
      _value(doc, 'title').isEmpty
          ? 'Untitled Event'
          : _value(doc, 'title'),
      subtitle:
      category.isEmpty
          ? 'University Event'
          : category,
      details: [
        'Date: ${_value(doc, 'date')}',
        'Time: ${_value(doc, 'time')}',
        'Venue: ${_value(doc, 'venue')}',
        'Capacity: ${_intValue(doc, 'capacity')}',
        'Registration Fee: ₹${_intValue(doc, 'registrationFee') == 0 ? 500 : _intValue(doc, 'registrationFee')}',
      ],
      actions: [
        _iconAction(
          Icons.edit_rounded,
          'Edit',
              () {
            _showEventDialog(
              doc: doc,
            );
          },
        ),
        _iconAction(
          Icons.delete_outline_rounded,
          'Delete',
              () {
            _deleteEvent(doc.id);
          },
          danger: true,
        ),
      ],
    );
  }

  IconData _eventIcon(String category) {
    final value =
    category.toLowerCase();

    if (value.contains('sport')) {
      return Icons.sports_soccer_rounded;
    }

    if (value.contains('workshop')) {
      return Icons.build_circle_rounded;
    }

    if (value.contains('seminar')) {
      return Icons.co_present_rounded;
    }

    if (value.contains('cultural')) {
      return Icons.theater_comedy_rounded;
    }

    if (value.contains('music')) {
      return Icons.music_note_rounded;
    }

    if (value.contains('tech')) {
      return Icons.computer_rounded;
    }

    return Icons.event_rounded;
  }

  // ---------------------------------------------------------
  // PAYMENT HELPERS
  // ---------------------------------------------------------

  String _paymentMethod(
      QueryDocumentSnapshot<Map<String, dynamic>> doc,
      ) {
    final method = _value(doc, 'paymentMethod').trim();

    if (method.isEmpty) {
      return 'Not recorded';
    }

    return method;
  }

  String _paymentStatus(
      QueryDocumentSnapshot<Map<String, dynamic>> doc,
      ) {
    final status = _value(doc, 'paymentStatus').trim();

    if (status.isEmpty) {
      return 'Not recorded';
    }

    return status;
  }

  String _paymentAmount(
      QueryDocumentSnapshot<Map<String, dynamic>> doc,
      ) {
    final data = doc.data();
    final rawAmount =
        data['paymentAmount'] ?? data['amount'] ?? data['fee'] ?? 0;

    if (rawAmount is num) {
      return '₹${rawAmount.toInt()}';
    }

    final amount = int.tryParse(rawAmount.toString());

    if (amount != null) {
      return '₹$amount';
    }

    final text = rawAmount.toString().trim();

    if (text.isEmpty || text == '0') {
      return '₹0';
    }

    return text.startsWith('₹') ? text : '₹$text';
  }

  // ---------------------------------------------------------
  // PAYMENTS PAGE
  // ---------------------------------------------------------

  Widget _paymentsPage() {
    final list = _registrations.where((doc) {
      if (_search.isEmpty) {
        return true;
      }

      final student = _student(_studentId(doc.data()));
      final event = _event(_value(doc, 'eventId'));

      final studentName =
      _value(student ?? doc, 'name').toLowerCase();
      final enrollment =
      _value(student ?? doc, 'enrollmentNo').toLowerCase();
      final eventTitle =
      _value(event ?? doc, 'title').toLowerCase();
      final method = _paymentMethod(doc).toLowerCase();
      final status = _paymentStatus(doc).toLowerCase();

      return studentName.contains(_search) ||
          enrollment.contains(_search) ||
          eventTitle.contains(_search) ||
          method.contains(_search) ||
          status.contains(_search);
    }).toList();

    // This academic demo records selected methods and estimated amounts.
    // Label them as demo/recorded totals instead of implying real money was collected.
    int totalRecordedAmount = 0;
    int recordedPaymentCount = 0;
    int gpayCount = 0;
    int cashCount = 0;
    int otherMethodCount = 0;

    for (final doc in _registrations) {
      final data = doc.data();
      final method = _paymentMethod(doc).trim().toLowerCase();

      if (method.contains('gpay') || method.contains('google pay')) {
        gpayCount++;
      } else if (method.contains('cash')) {
        cashCount++;
      } else if (method.isNotEmpty && method != 'not recorded') {
        otherMethodCount++;
      }

      // Count a registration in the demo payment summary when a method was selected.
      if (method.isNotEmpty && method != 'not recorded') {
        recordedPaymentCount++;
        final rawAmount = data['paymentAmount'] ?? data['amount'] ?? data['fee'] ?? 0;
        if (rawAmount is num) {
          totalRecordedAmount += rawAmount.toInt();
        } else {
          totalRecordedAmount += int.tryParse(rawAmount.toString().replaceAll('₹', '').trim()) ?? 0;
        }
      }
    }

    return Column(
      children: [
        _pageToolbar(
          'Payments',
          'View who paid, for which event, payment method and amount.',
          Icons.payments_rounded,
          null,
          null,
        ),

        Padding(
          padding: const EdgeInsets.fromLTRB(32, 0, 32, 12),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final cardWidth = (constraints.maxWidth - 40) / 5;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  SizedBox(width: cardWidth, child: _paymentSummaryCard(
                    Icons.receipt_long_rounded,
                    '$recordedPaymentCount',
                    'Total Payments (Demo)',
                  )),
                  SizedBox(width: cardWidth, child: _paymentSummaryCard(
                    Icons.currency_rupee_rounded,
                    '₹$totalRecordedAmount',
                    'Recorded Amount (Demo)',
                  )),
                  SizedBox(width: cardWidth, child: _paymentSummaryCard(
                    Icons.account_balance_wallet_rounded,
                    '$gpayCount',
                    'GPay',
                  )),
                  SizedBox(width: cardWidth, child: _paymentSummaryCard(
                    Icons.payments_outlined,
                    '$cashCount',
                    'Cash on Hand',
                  )),
                  SizedBox(width: cardWidth, child: _paymentSummaryCard(
                    Icons.credit_card_rounded,
                    '$otherMethodCount',
                    'Other Method',
                  )),
                ],
              );
            },
          ),
        ),

        _searchBox(
          'Search by student, enrollment, event or payment method',
        ),

        Expanded(
          child: list.isEmpty
              ? _emptyPage(
            Icons.payments_outlined,
            'No payment records found',
            'Payment details will appear here after students register.',
          )
              : ListView.separated(
            padding: const EdgeInsets.fromLTRB(32, 4, 32, 30),
            itemCount: list.length,
            separatorBuilder: (context, index) {
              return const SizedBox(height: 9);
            },
            itemBuilder: (context, index) {
              return _paymentTile(list[index]);
            },
          ),
        ),
      ],
    );
  }

  Widget _paymentSummaryCard(
      IconData icon,
      String value,
      String label,
      ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cream),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: maroon.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: maroon, size: 18),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: textDark,
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: mutedText,
                    fontSize: 8.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _paymentTile(
      QueryDocumentSnapshot<Map<String, dynamic>> doc,
      ) {
    final student = _student(_studentId(doc.data()));
    final event = _event(_value(doc, 'eventId'));
    final studentName = _value(student ?? doc, 'name');
    final eventTitle = _value(event ?? doc, 'title');
    final method = _paymentMethod(doc);
    final status = _paymentStatus(doc);
    final amount = _paymentAmount(doc);

    return _dataCard(
      leading: Icons.payments_rounded,
      title: studentName.isEmpty ? 'Unknown Student' : studentName,
      subtitle: eventTitle.isEmpty ? 'University Event' : eventTitle,
      details: [
        'Enrollment: ${_value(student ?? doc, 'enrollmentNo')}',
        'Amount: $amount',
        'Method: $method',
        'Payment Status: $status',
        'Registered: ${_value(doc, 'registrationDate')}',
      ],
      actions: [
        _textAction(
          'View Payment',
          maroon,
              () {
            _showPaymentDetails(doc);
          },
        ),
      ],
      badge: _statusBadge(status),
    );
  }

  Future<void> _showPaymentDetails(
      QueryDocumentSnapshot<Map<String, dynamic>> doc,
      ) async {
    final student = _student(_studentId(doc.data()));
    final event = _event(_value(doc, 'eventId'));

    await showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: lightCream,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: const Text(
            'Payment Details',
            style: TextStyle(
              color: darkMaroon,
              fontWeight: FontWeight.w800,
            ),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _detailLine(
                  Icons.person_rounded,
                  'Student',
                  _value(student ?? doc, 'name'),
                ),
                _detailLine(
                  Icons.badge_outlined,
                  'Enrollment',
                  _value(student ?? doc, 'enrollmentNo'),
                ),
                _detailLine(
                  Icons.event_rounded,
                  'Event',
                  _value(event ?? doc, 'title'),
                ),
                _detailLine(
                  Icons.currency_rupee_rounded,
                  'Payment Amount',
                  _paymentAmount(doc),
                ),
                _detailLine(
                  Icons.account_balance_wallet_rounded,
                  'Payment Method',
                  _paymentMethod(doc),
                ),
                _detailLine(
                  Icons.verified_rounded,
                  'Payment Status',
                  _paymentStatus(doc),
                ),
                _detailLine(
                  Icons.assignment_turned_in_rounded,
                  'Registration Status',
                  _registrationStatus(doc),
                ),
                _detailLine(
                  Icons.calendar_today_rounded,
                  'Registered On',
                  _value(doc, 'registrationDate'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  // ---------------------------------------------------------
  // REGISTRATION PAGE
  // ---------------------------------------------------------

  Widget _registrationsPage() {
    final list =
        _pendingRegistrations;

    return Column(
      children: [
        _pageToolbar(
          'Registration Approvals',
          'Approve or reject new event registration requests.',
          Icons.assignment_turned_in_rounded,
          null,
          null,
        ),

        _searchBox(
          'Search by student or event',
        ),

        Expanded(
          child: list.isEmpty
              ? _emptyPage(
            Icons.check_circle_outline_rounded,
            'No pending registrations',
            'All registration requests have been processed.',
          )
              : ListView.separated(
            padding:
            const EdgeInsets.fromLTRB(
              32,
              4,
              32,
              30,
            ),
            itemCount: list.length,
            separatorBuilder:
                (context, index) {
              return const SizedBox(
                height: 9,
              );
            },
            itemBuilder:
                (context, index) {
              return _registrationTile(
                list[index],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _registrationTile(
      QueryDocumentSnapshot<Map<String, dynamic>> doc,
      ) {
    final student =
    _student(_studentId(doc.data()));

    final event =
    _event(_value(doc, 'eventId'));

    return _dataCard(
      leading:
      Icons.assignment_turned_in_rounded,
      title:
      _value(student ?? doc, 'name').isEmpty
          ? 'Unknown Student'
          : _value(student ?? doc, 'name'),
      subtitle:
      _value(event ?? doc, 'title'),
      details: [
        'Enrollment: ${_value(student ?? doc, 'enrollmentNo')}',
        'Registered: ${_value(doc, 'registrationDate')}',
        'Payment: ${_paymentAmount(doc)} • ${_paymentMethod(doc)}',
        'Status: ${_registrationStatus(doc)}',
      ],
      actions: [
        _textAction(
          'Approve',
          green,
              () {
            _approveRegistration(
              doc.id,
            );
          },
        ),
        _textAction(
          'Reject',
          Colors.red.shade700,
              () {
            _rejectRegistration(
              doc.id,
            );
          },
        ),
      ],
      badge:
      _statusBadge(
        _registrationStatus(doc),
      ),
    );
  }

  // ---------------------------------------------------------
  // CANCELLATION PAGE
  // ---------------------------------------------------------

  Widget _cancellationsPage() {
    final list =
        _pendingCancellations;

    return Column(
      children: [
        _pageToolbar(
          'Cancellation Requests',
          'Approve or reject student cancellation requests.',
          Icons.cancel_schedule_send_rounded,
          null,
          null,
        ),

        _searchBox(
          'Search by student or event',
        ),

        Expanded(
          child: list.isEmpty
              ? _emptyPage(
            Icons.check_circle_outline_rounded,
            'No cancellation requests',
            'There are no pending cancellation requests.',
          )
              : ListView.separated(
            padding:
            const EdgeInsets.fromLTRB(
              32,
              4,
              32,
              30,
            ),
            itemCount: list.length,
            separatorBuilder:
                (context, index) {
              return const SizedBox(
                height: 9,
              );
            },
            itemBuilder:
                (context, index) {
              return _cancellationTile(
                list[index],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _cancellationTile(
      QueryDocumentSnapshot<Map<String, dynamic>> doc,
      ) {
    final student =
    _student(_studentId(doc.data()));

    final event =
    _event(_value(doc, 'eventId'));

    return _dataCard(
      leading:
      Icons.cancel_schedule_send_rounded,
      title:
      _value(student ?? doc, 'name'),
      subtitle:
      _value(event ?? doc, 'title'),
      details: [
        'Enrollment: ${_value(student ?? doc, 'enrollmentNo')}',
        'Status: ${_registrationStatus(doc)}',
      ],
      actions: [
        _textAction(
          'Approve',
          green,
              () {
            _approveCancellation(
              doc.id,
            );
          },
        ),
        _textAction(
          'Reject',
          Colors.red.shade700,
              () {
            _rejectCancellation(
              doc.id,
            );
          },
        ),
      ],
      badge:
      _statusBadge(
        'Cancellation Pending',
      ),
    );
  }

  // ---------------------------------------------------------
  // CERTIFICATES
  // ---------------------------------------------------------

  Widget _certificatesPage() {
    return Column(
      children: [
        _pageToolbar(
          'Certificates',
          'Review participation, verify student details and generate official PDF certificates.',
          Icons.workspace_premium_rounded,
          null,
          null,
        ),
        Expanded(
          child: _completed.isEmpty
              ? _emptyPage(
            Icons.workspace_premium_outlined,
            'No certificate records yet',
            'Once a student registration is recorded, confirm their participation here.',
          )
              : ListView.separated(
            padding: const EdgeInsets.fromLTRB(28, 8, 28, 30),
            itemCount: _completed.length,
            separatorBuilder: (_, __) => const SizedBox(height: 16),
            itemBuilder: (context, index) {
              final doc = _completed[index];
              final data = doc.data();
              final student = _student(_studentId(data));
              final event = _event(_value(doc, 'eventId'));
              final studentName = _value(student ?? doc, 'name').trim();
              final eventTitle = _value(event ?? doc, 'title').trim();
              final participated = data['participationConfirmed'] == true;
              final issued = data['certificateIssued'] == true;

              return Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: const Color(0xFFE7D2C9)),
                  boxShadow: [
                    BoxShadow(
                      color: darkMaroon.withValues(alpha: 0.07),
                      blurRadius: 18,
                      offset: const Offset(0, 7),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [darkMaroon, maroon, Color(0xFF7A343B)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.vertical(top: Radius.circular(21)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: softRose.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(15),
                              border: Border.all(color: softRose.withValues(alpha: 0.6)),
                            ),
                            child: const Icon(
                              Icons.workspace_premium_rounded,
                              color: Color(0xFFFFDFA0),
                              size: 27,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'EVEREST UNIVERSITY',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1.1,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  studentName.isEmpty ? 'Student participation record' : studentName,
                                  style: const TextStyle(
                                    color: Color(0xFFF5DCD4),
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                            decoration: BoxDecoration(
                              color: participated
                                  ? const Color(0xFFDCFCE7)
                                  : const Color(0xFFFFEDD5),
                              borderRadius: BorderRadius.circular(30),
                            ),
                            child: Text(
                              participated ? 'VERIFIED' : 'PENDING',
                              style: TextStyle(
                                color: participated ? const Color(0xFF166534) : const Color(0xFF9A3412),
                                fontSize: 9,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            eventTitle.isEmpty ? 'University Event' : eventTitle,
                            style: const TextStyle(
                              color: textDark,
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 5),
                          const Text(
                            'CERTIFICATE OF PARTICIPATION',
                            style: TextStyle(
                              color: Color(0xFF9B762C),
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.1,
                            ),
                          ),
                          const SizedBox(height: 17),
                          Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: [
                              _certificateInfo(
                                Icons.badge_outlined,
                                'Enrollment No.',
                                _value(student ?? doc, 'enrollmentNo'),
                              ),
                              _certificateInfo(
                                Icons.school_outlined,
                                'Department / Semester',
                                '${_value(student ?? doc, 'department').isEmpty ? 'Not recorded' : _value(student ?? doc, 'department')} • ${_value(student ?? doc, 'semester').isEmpty ? '—' : _value(student ?? doc, 'semester')}',
                              ),
                              _certificateInfo(
                                Icons.email_outlined,
                                'Student Email',
                                _value(student ?? doc, 'email').isEmpty
                                    ? _value(doc, 'studentEmail')
                                    : _value(student ?? doc, 'email'),
                              ),
                              _certificateInfo(
                                Icons.calendar_month_rounded,
                                'Event Date',
                                _value(event ?? doc, 'date'),
                              ),
                              _certificateInfo(
                                Icons.schedule_rounded,
                                'Event Time',
                                _value(event ?? doc, 'time'),
                              ),
                              _certificateInfo(
                                Icons.location_on_outlined,
                                'Venue',
                                _value(event ?? doc, 'venue'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          Container(
                            padding: const EdgeInsets.all(13),
                            decoration: BoxDecoration(
                              color: lightCream,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  participated ? Icons.verified_rounded : Icons.info_outline_rounded,
                                  color: participated ? green : orange,
                                  size: 21,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    participated
                                        ? (issued
                                        ? 'Participation confirmed. Certificate is ready to generate or download.'
                                        : 'Participation confirmed. You can generate the certificate now.')
                                        : 'Confirm actual participation before issuing the certificate.',
                                    style: const TextStyle(
                                      color: textDark,
                                      fontSize: 11,
                                      height: 1.4,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          Wrap(
                            spacing: 9,
                            runSpacing: 9,
                            children: [
                              _textAction(
                                'Mark Participated',
                                green,
                                    () => _setParticipation(doc, true),
                              ),
                              _textAction(
                                'Not Participated',
                                orange,
                                    () => _setParticipation(doc, false),
                              ),
                              if (participated)
                                _textAction(
                                  'Generate PDF Certificate',
                                  maroon,
                                      () => _downloadParticipationCertificate(doc),
                                ),
                              _textAction(
                                'View Full Record',
                                blue,
                                    () => _showCertificateDetails(doc),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _certificateInfo(IconData icon, String label, String value) {
    final displayValue = value.trim().isEmpty ? 'Not recorded' : value.trim();
    return Container(
      width: 220,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBF8),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: const Color(0xFFEEDFD8)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: maroon),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: mutedText,
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  displayValue,
                  style: const TextStyle(
                    color: textDark,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------
  // PAGE TOOLBAR
  // ---------------------------------------------------------

  Widget _pageToolbar(
      String title,
      String subtitle,
      IconData icon,
      String? button,
      VoidCallback? onPressed,
      ) {
    return Container(
      padding:
      const EdgeInsets.fromLTRB(
        32,
        24,
        32,
        14,
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color:
              maroon.withValues(alpha: 0.08),
              borderRadius:
              BorderRadius.circular(14),
            ),
            child: Icon(
              icon,
              color: maroon,
              size: 23,
            ),
          ),

          const SizedBox(width: 13),

          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: textDark,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: mutedText,
                    fontSize: 10.5,
                  ),
                ),
              ],
            ),
          ),

          if (button != null)
            ElevatedButton.icon(
              onPressed: onPressed,
              icon: const Icon(
                Icons.add_rounded,
                size: 18,
              ),
              label: Text(button),
              style:
              ElevatedButton.styleFrom(
                backgroundColor: maroon,
                foregroundColor:
                Colors.white,
                padding:
                const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                shape:
                RoundedRectangleBorder(
                  borderRadius:
                  BorderRadius.circular(12),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------
  // SEARCH
  // ---------------------------------------------------------

  Widget _searchBox(String hint) {
    return Padding(
      padding:
      const EdgeInsets.fromLTRB(
        32,
        0,
        32,
        14,
      ),
      child: TextField(
        controller:
        _searchController,
        decoration:
        InputDecoration(
          hintText: hint,
          prefixIcon:
          const Icon(
            Icons.search_rounded,
            color: mutedText,
          ),
          suffixIcon:
          _search.isEmpty
              ? null
              : IconButton(
            onPressed:
            _searchController.clear,
            icon:
            const Icon(
              Icons.close_rounded,
            ),
          ),
          filled: true,
          fillColor:
          Colors.white,
          contentPadding:
          const EdgeInsets.symmetric(
            vertical: 12,
          ),
          border:
          OutlineInputBorder(
            borderRadius:
            BorderRadius.circular(13),
            borderSide:
            BorderSide.none,
          ),
          enabledBorder:
          OutlineInputBorder(
            borderRadius:
            BorderRadius.circular(13),
            borderSide:
            BorderSide(color: cream),
          ),
          focusedBorder:
          OutlineInputBorder(
            borderRadius:
            BorderRadius.circular(13),
            borderSide:
            const BorderSide(
              color: softRose,
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------
  // DATA CARD
  // ---------------------------------------------------------

  Widget _dataCard({
    required IconData leading,
    required String title,
    required String subtitle,
    required List<String> details,
    required List<Widget> actions,
    Widget? badge,
  }) {
    return Container(
      padding:
      const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
        BorderRadius.circular(18),
        border:
        Border.all(color: cream),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color:
              maroon.withValues(alpha: 0.08),
              borderRadius:
              BorderRadius.circular(13),
            ),
            child: Icon(
              leading,
              color: maroon,
              size: 21,
            ),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow:
                        TextOverflow.ellipsis,
                        style:
                        const TextStyle(
                          color: textDark,
                          fontSize: 12.5,
                          fontWeight:
                          FontWeight.w800,
                        ),
                      ),
                    ),
                    if (badge != null) ...[
                      const SizedBox(width: 8),
                      badge,
                    ],
                  ],
                ),

                const SizedBox(height: 3),

                Text(
                  subtitle,
                  maxLines: 1,
                  overflow:
                  TextOverflow.ellipsis,
                  style:
                  const TextStyle(
                    color: mutedText,
                    fontSize: 9.5,
                    fontWeight:
                    FontWeight.w600,
                  ),
                ),

                const SizedBox(height: 5),

                Wrap(
                  spacing: 13,
                  runSpacing: 3,
                  children:
                  details
                      .where(
                        (item) =>
                    item.trim().isNotEmpty,
                  )
                      .take(3)
                      .map(
                        (item) {
                      return Text(
                        item,
                        maxLines: 1,
                        overflow:
                        TextOverflow.ellipsis,
                        style:
                        const TextStyle(
                          color: mutedText,
                          fontSize: 8.5,
                        ),
                      );
                    },
                  )
                      .toList(),
                ),
              ],
            ),
          ),

          const SizedBox(width: 12),

          Row(
            mainAxisSize:
            MainAxisSize.min,
            children: actions,
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------
  // ICON ACTION
  // ---------------------------------------------------------

  Widget _iconAction(
      IconData icon,
      String tooltip,
      VoidCallback onTap, {
        bool danger = false,
      }) {
    return IconButton(
      onPressed: onTap,
      tooltip: tooltip,
      icon: Icon(
        icon,
        color: danger
            ? Colors.red.shade700
            : maroon,
        size: 18,
      ),
    );
  }

  // ---------------------------------------------------------
  // TEXT ACTION
  // ---------------------------------------------------------

  Widget _textAction(
      String text,
      Color color,
      VoidCallback onTap,
      ) {
    return Padding(
      padding:
      const EdgeInsets.only(left: 5),
      child: OutlinedButton(
        onPressed: onTap,
        style:
        OutlinedButton.styleFrom(
          foregroundColor: color,
          side: BorderSide(
            color:
            color.withValues(alpha: 0.5),
          ),
          padding:
          const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 9,
          ),
          minimumSize:
          const Size(0, 36),
          shape:
          RoundedRectangleBorder(
            borderRadius:
            BorderRadius.circular(10),
          ),
        ),
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 9,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------
  // STATUS BADGE
  // ---------------------------------------------------------

  Widget _statusBadge(String status) {
    final value =
    status.toLowerCase();

    Color color = orange;

    if (value.contains('confirm')) {
      color = green;
    } else if (value.contains('cancel') ||
        value.contains('reject')) {
      color = Colors.red.shade700;
    } else if (value.contains('complete') ||
        value.contains('certified')) {
      color = blue;
    }

    return Container(
      padding:
      const EdgeInsets.symmetric(
        horizontal: 7,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color:
        color.withValues(alpha: 0.09),
        borderRadius:
        BorderRadius.circular(20),
      ),
      child: Text(
        status,
        style: TextStyle(
          color: color,
          fontSize: 7.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  // ---------------------------------------------------------
  // EMPTY PAGE
  // ---------------------------------------------------------

  Widget _emptyPage(
      IconData icon,
      String title,
      String subtitle,
      ) {
    return Center(
      child: Column(
        mainAxisAlignment:
        MainAxisAlignment.center,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color:
              maroon.withValues(alpha: 0.07),
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              color: maroon,
              size: 29,
            ),
          ),

          const SizedBox(height: 13),

          Text(
            title,
            style: const TextStyle(
              color: textDark,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),

          const SizedBox(height: 5),

          Text(
            subtitle,
            style: const TextStyle(
              color: mutedText,
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------
  // EMPTY MINI
  // ---------------------------------------------------------

  Widget _emptyMini(
      String text,
      IconData icon,
      ) {
    return Padding(
      padding:
      const EdgeInsets.symmetric(
        vertical: 18,
      ),
      child: Row(
        mainAxisAlignment:
        MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            color: green,
            size: 17,
          ),
          const SizedBox(width: 7),
          Text(
            text,
            style: const TextStyle(
              color: mutedText,
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------
  // FOOTER
  // ---------------------------------------------------------

  Widget _footer() {
    return Container(
      width: double.infinity,
      padding:
      const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: darkMaroon,
        borderRadius:
        BorderRadius.circular(19),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.school_rounded,
            color: softRose,
            size: 24,
          ),

          const SizedBox(width: 10),

          const Expanded(
            child: Text(
              'Evercrest University • Administration System',
              style: TextStyle(
                color: Colors.white,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),

          const Text(
            'Secure • Organized • Connected',
            style: TextStyle(
              color: softRose,
              fontSize: 9,
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------
  // STUDENT DIALOG
  // ---------------------------------------------------------

  Future<void> _showStudentDialog({
    QueryDocumentSnapshot<
        Map<String, dynamic>>?
    doc,
  }) async {
    final data = doc?.data() ?? {};

    final name =
    TextEditingController(
      text: (data['name'] ?? '').toString(),
    );

    final enrollment =
    TextEditingController(
      text:
      (data['enrollmentNo'] ?? '')
          .toString(),
    );

    final email =
    TextEditingController(
      text: (data['email'] ?? '').toString(),
    );

    final phone =
    TextEditingController(
      text: (data['phone'] ?? '').toString(),
    );

    String selectedDepartment =
    (data['department'] ?? '').toString();
    String selectedSemester =
    (data['semester'] ?? '').toString();

    const departmentOptions = <String>[
      'Computer Applications',
      'Computer Science',
      'Information Technology',
      'Commerce',
      'Management',
      'Other',
    ];
    const semesterOptions = <String>[
      '1', '2', '3', '4', '5', '6', '7', '8',
    ];

    final formKey =
    GlobalKey<FormState>();

    await showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: lightCream,
          shape:
          RoundedRectangleBorder(
            borderRadius:
            BorderRadius.circular(22),
          ),
          title: Text(
            doc == null
                ? 'Add Student'
                : 'Edit Student',
            style: const TextStyle(
              color: darkMaroon,
              fontWeight: FontWeight.w800,
            ),
          ),
          content: SizedBox(
            width: 500,
            child: Form(
              key: formKey,
              child:
              SingleChildScrollView(
                child: Column(
                  children: [
                    _field(
                      name,
                      'Full Name',
                      Icons.person_outline_rounded,
                    ),
                    _field(
                      enrollment,
                      'Enrollment Number',
                      Icons.badge_outlined,
                    ),
                    _field(
                      email,
                      'Email',
                      Icons.email_outlined,
                      type:
                      TextInputType.emailAddress,
                    ),
                    _field(
                      phone,
                      'Phone',
                      Icons.phone_outlined,
                      type:
                      TextInputType.phone,
                    ),
                    DropdownButtonFormField<String>(
                      value: selectedDepartment.isNotEmpty &&
                          !departmentOptions.contains(selectedDepartment)
                          ? selectedDepartment
                          : (selectedDepartment.isEmpty
                          ? null
                          : selectedDepartment),
                      decoration: const InputDecoration(
                        labelText: 'Department',
                        prefixIcon: Icon(Icons.account_balance_outlined),
                        border: OutlineInputBorder(),
                      ),
                      items: <String>{
                        ...departmentOptions,
                        if (selectedDepartment.isNotEmpty) selectedDepartment,
                      }.map((item) => DropdownMenuItem<String>(
                        value: item,
                        child: Text(item),
                      )).toList(),
                      onChanged: (value) {
                        if (value != null) selectedDepartment = value;
                      },
                      validator: (value) => value == null || value.isEmpty
                          ? 'Please select a department'
                          : null,
                    ),
                    const SizedBox(height: 11),
                    DropdownButtonFormField<String>(
                      value: selectedSemester.isEmpty ? null : selectedSemester,
                      decoration: const InputDecoration(
                        labelText: 'Semester',
                        prefixIcon: Icon(Icons.school_outlined),
                        border: OutlineInputBorder(),
                      ),
                      items: <String>{
                        ...semesterOptions,
                        if (selectedSemester.isNotEmpty) selectedSemester,
                      }.map((item) => DropdownMenuItem<String>(
                        value: item,
                        child: Text(item.startsWith('Semester ')
                            ? item
                            : 'Semester $item'),
                      )).toList(),
                      onChanged: (value) {
                        if (value != null) selectedSemester = value;
                      },
                      validator: (value) => value == null || value.isEmpty
                          ? 'Please select a semester'
                          : null,
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
              },
              child:
              const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                if (!formKey.currentState!
                    .validate()) {
                  return;
                }

                Navigator.pop(context);

                _saveStudent(
                  id: doc?.id,
                  data: {
                    'name':
                    name.text.trim(),
                    'enrollmentNo':
                    enrollment.text.trim(),
                    'email':
                    email.text.trim(),
                    'phone':
                    phone.text.trim(),
                    'department': selectedDepartment,
                    'semester': selectedSemester,
                  },
                );
              },
              style:
              ElevatedButton.styleFrom(
                backgroundColor: maroon,
                foregroundColor:
                Colors.white,
              ),
              child: Text(
                doc == null
                    ? 'Add Student'
                    : 'Save Changes',
              ),
            ),
          ],
        );
      },
    );

    final controllers =
    <TextEditingController>[
      name,
      enrollment,
      email,
      phone,
    ];

    for (final controller
    in controllers) {
      controller.dispose();
    }
  }

  // ---------------------------------------------------------
  // FORM FIELD
  // ---------------------------------------------------------

  Widget _field(
      TextEditingController controller,
      String label,
      IconData icon, {
        TextInputType? type,
      }) {
    return Padding(
      padding:
      const EdgeInsets.only(
        bottom: 11,
      ),
      child: TextFormField(
        controller: controller,
        keyboardType: type,
        validator: (value) {
          if (value == null ||
              value.trim().isEmpty) {
            return 'Required';
          }

          return null;
        },
        decoration:
        InputDecoration(
          labelText: label,
          prefixIcon: Icon(
            icon,
            size: 19,
            color: maroon,
          ),
          filled: true,
          fillColor: Colors.white,
          border:
          OutlineInputBorder(
            borderRadius:
            BorderRadius.circular(12),
            borderSide:
            BorderSide.none,
          ),
          enabledBorder:
          OutlineInputBorder(
            borderRadius:
            BorderRadius.circular(12),
            borderSide:
            BorderSide(color: cream),
          ),
          focusedBorder:
          OutlineInputBorder(
            borderRadius:
            BorderRadius.circular(12),
            borderSide:
            const BorderSide(
              color: softRose,
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------
  // EVENT DIALOG
  // ---------------------------------------------------------

  Future<void> _showEventDialog({
    QueryDocumentSnapshot<
        Map<String, dynamic>>?
    doc,
  }) async {
    final data = doc?.data() ?? {};

    final title =
    TextEditingController(
      text:
      (data['title'] ?? '').toString(),
    );

    String selectedCategory =
    (data['category'] ?? '').toString();
    const categoryOptions = <String>[
      'Academic', 'Cultural', 'Music', 'Sports', 'Technical',
    ];

    final date =
    TextEditingController(
      text:
      (data['date'] ?? '').toString(),
    );

    final time =
    TextEditingController(
      text:
      (data['time'] ?? '').toString(),
    );

    final venue =
    TextEditingController(
      text:
      ((data['venue'] ??
          data['location']) ??
          '')
          .toString(),
    );

    final capacity =
    TextEditingController(
      text:
      (data['capacity'] ?? '')
          .toString(),
    );

    final registrationFee =
    TextEditingController(
      text:
      (data['registrationFee'] ?? 500)
          .toString(),
    );

    final description =
    TextEditingController(
      text:
      (data['description'] ?? '')
          .toString(),
    );

    final formKey =
    GlobalKey<FormState>();

    await showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: lightCream,
          shape:
          RoundedRectangleBorder(
            borderRadius:
            BorderRadius.circular(22),
          ),
          title: Text(
            doc == null
                ? 'Create Event'
                : 'Edit Event',
            style: const TextStyle(
              color: darkMaroon,
              fontWeight: FontWeight.w800,
            ),
          ),
          content: SizedBox(
            width: 500,
            child: Form(
              key: formKey,
              child:
              SingleChildScrollView(
                child: Column(
                  children: [
                    _field(
                      title,
                      'Event Title',
                      Icons.event_outlined,
                    ),
                    DropdownButtonFormField<String>(
                      value: selectedCategory.isEmpty ? null : selectedCategory,
                      decoration: const InputDecoration(
                        labelText: 'Category',
                        prefixIcon: Icon(Icons.category_outlined),
                        border: OutlineInputBorder(),
                      ),
                      items: <String>{
                        ...categoryOptions,
                        if (selectedCategory.isNotEmpty) selectedCategory,
                      }.map((item) => DropdownMenuItem<String>(
                        value: item,
                        child: Text(item),
                      )).toList(),
                      onChanged: (value) {
                        if (value != null) selectedCategory = value;
                      },
                      validator: (value) => value == null || value.isEmpty
                          ? 'Please select an event category'
                          : null,
                    ),
                    _field(
                      date,
                      'Date',
                      Icons.calendar_today_outlined,
                    ),
                    _field(
                      time,
                      'Time',
                      Icons.access_time_outlined,
                    ),
                    _field(
                      venue,
                      'Venue',
                      Icons.location_on_outlined,
                    ),
                    _field(
                      capacity,
                      'Capacity',
                      Icons.people_outline,
                      type:
                      TextInputType.number,
                    ),
                    _field(
                      registrationFee,
                      'Registration Fee (₹)',
                      Icons.currency_rupee_rounded,
                      type:
                      TextInputType.number,
                    ),
                    _field(
                      description,
                      'Description',
                      Icons.description_outlined,
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
              },
              child:
              const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                if (!formKey.currentState!
                    .validate()) {
                  return;
                }

                Navigator.pop(context);

                _saveEvent(
                  id: doc?.id,
                  data: {
                    'title':
                    title.text.trim(),
                    'category': selectedCategory,
                    'date':
                    date.text.trim(),
                    'time':
                    time.text.trim(),
                    'venue':
                    venue.text.trim(),
                    'location':
                    venue.text.trim(),
                    'capacity':
                    int.tryParse(
                      capacity.text
                          .trim(),
                    ) ??
                        0,
                    'registrationFee':
                    int.tryParse(
                      registrationFee.text
                          .trim(),
                    ) ??
                        500,
                    'description':
                    description.text.trim(),
                  },
                );
              },
              style:
              ElevatedButton.styleFrom(
                backgroundColor: maroon,
                foregroundColor:
                Colors.white,
              ),
              child: Text(
                doc == null
                    ? 'Create Event'
                    : 'Save Changes',
              ),
            ),
          ],
        );
      },
    );

    final controllers =
    <TextEditingController>[
      title,
      date,
      time,
      venue,
      capacity,
      registrationFee,
      description,
    ];

    for (final controller
    in controllers) {
      controller.dispose();
    }
  }

  // ---------------------------------------------------------
  // REGISTRATION DETAILS
  // ---------------------------------------------------------

  Future<void> _showRegistrationDetails(
      QueryDocumentSnapshot<
          Map<String, dynamic>>
      doc,
      ) async {
    final student =
    _student(
      _studentId(doc.data()),
    );

    final event =
    _event(
      _value(doc, 'eventId'),
    );

    await showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: lightCream,
          shape:
          RoundedRectangleBorder(
            borderRadius:
            BorderRadius.circular(22),
          ),
          title: const Text(
            'Registration Details',
            style: TextStyle(
              color: darkMaroon,
              fontWeight: FontWeight.w800,
            ),
          ),
          content: Column(
            mainAxisSize:
            MainAxisSize.min,
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [
              _detailLine(
                Icons.person_rounded,
                'Student',
                _value(
                  student ?? doc,
                  'name',
                ),
              ),
              _detailLine(
                Icons.badge_outlined,
                'Enrollment',
                _value(
                  student ?? doc,
                  'enrollmentNo',
                ),
              ),
              _detailLine(
                Icons.event_rounded,
                'Event',
                _value(
                  event ?? doc,
                  'title',
                ),
              ),
              _detailLine(
                Icons.payments_rounded,
                'Payment',
                '${_paymentAmount(doc)} • ${_paymentMethod(doc)}',
              ),
              _detailLine(
                Icons.verified_rounded,
                'Payment Status',
                _paymentStatus(doc),
              ),
              _detailLine(
                Icons.fact_check_rounded,
                'Status',
                _registrationStatus(
                  doc,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
              },
              child:
              const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  // ---------------------------------------------------------
  // CANCELLATION DETAILS
  // ---------------------------------------------------------

  Future<void> _showCancellationDetails(
      QueryDocumentSnapshot<
          Map<String, dynamic>>
      doc,
      ) async {
    final student =
    _student(
      _studentId(doc.data()),
    );

    final event =
    _event(
      _value(doc, 'eventId'),
    );

    await showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: lightCream,
          shape:
          RoundedRectangleBorder(
            borderRadius:
            BorderRadius.circular(22),
          ),
          title: const Text(
            'Cancellation Request',
            style: TextStyle(
              color: darkMaroon,
              fontWeight: FontWeight.w800,
            ),
          ),
          content: Column(
            mainAxisSize:
            MainAxisSize.min,
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [
              _detailLine(
                Icons.person_rounded,
                'Student',
                _value(
                  student ?? doc,
                  'name',
                ),
              ),
              _detailLine(
                Icons.badge_outlined,
                'Enrollment',
                _value(
                  student ?? doc,
                  'enrollmentNo',
                ),
              ),
              _detailLine(
                Icons.event_rounded,
                'Event',
                _value(
                  event ?? doc,
                  'title',
                ),
              ),
              _detailLine(
                Icons.cancel_outlined,
                'Status',
                'Cancellation Pending',
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
              },
              child:
              const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  // ---------------------------------------------------------
  // PARTICIPATION CONFIRMATION + PDF CERTIFICATE
  // ---------------------------------------------------------

  Future<void> _setParticipation(
      QueryDocumentSnapshot<Map<String, dynamic>> doc,
      bool participated,
      ) async {
    try {
      await _db.collection('registrations').doc(doc.id).update({
        'participationConfirmed': participated,
        'certificateEligible': participated,
        'certificateIssued': participated,
        'participationConfirmedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      final emailSent = participated
          ? await _sendParticipationEmail(doc.id)
          : true;
      await _loadData();
      _message(
        !participated
            ? 'Participation marked as No. Certificate access disabled.'
            : emailSent
            ? 'Participation confirmed. Certificate-ready email sent to the student.'
            : 'Participation confirmed, but certificate email failed. Check the email server log.',
        success: true,
      );
    } catch (e) {
      debugPrint('PARTICIPATION UPDATE ERROR: $e');
      _message('Could not update participation. Please try again.');
    }
  }

  pw.Widget _certificateDetail(String label, String value, PdfColor headingColor, PdfColor valueColor) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(label, maxLines: 1, style: pw.TextStyle(
          fontSize: 8.2, fontWeight: pw.FontWeight.bold,
          letterSpacing: 0.85, color: headingColor,
        )),
        pw.SizedBox(height: 4),
        pw.Text(value.isEmpty ? 'Not recorded' : value,
            maxLines: 2, style: pw.TextStyle(
              fontSize: 11, color: valueColor,
              font: pw.Font.timesBold(),
            )),
      ],
    );
  }

  Future<void> _downloadParticipationCertificate(
      QueryDocumentSnapshot<Map<String, dynamic>> doc,
      ) async {
    final data = doc.data();
    if (data['participationConfirmed'] != true ||
        data['certificateEligible'] != true) {
      _message('Confirm participation before generating a certificate.');
      return;
    }

    final student = _student(_studentId(data));
    final event = _event(_value(doc, 'eventId'));

    String studentField(String key, [String fallback = 'Not recorded']) {
      final value = _value(student ?? doc, key).trim();
      return value.isEmpty ? fallback : value;
    }

    String eventField(String key, [String fallback = 'Not specified']) {
      final value = _value(event ?? doc, key).trim();
      return value.isEmpty ? fallback : value;
    }

    final studentName = studentField('name', 'Student');
    final enrollment = studentField('enrollmentNo');
    final email = studentField('email', _value(doc, 'studentEmail').trim().isEmpty
        ? 'Not recorded'
        : _value(doc, 'studentEmail').trim());
    final phone = studentField('phone');
    final department = studentField('department');
    final semester = studentField('semester');
    final eventTitle = eventField('title', 'University Event');
    final eventCategory = eventField('category', 'University Event');
    final eventDate = eventField('date');
    final eventTime = eventField('time');
    final eventVenue = eventField('venue');
    final eventDescription = eventField(
      'description',
      _value(event ?? doc, 'details').trim().isEmpty
          ? 'Participation in a university-organised event.'
          : _value(event ?? doc, 'details').trim(),
    );

    // Certificate-only redesign: reference-inspired landscape certificate.
    // The rest of the admin dashboard and certificate eligibility flow remain unchanged.
    const maroonPdf = PdfColor.fromInt(0xFF3A0610);
    const rosePdf = PdfColor.fromInt(0xFFB76E68);
    const goldPdf = PdfColor.fromInt(0xFFC6A15B);
    const creamPdf = PdfColor.fromInt(0xFFFFFBF5);
    const paleRosePdf = PdfColor.fromInt(0xFFF3E0DC);
    const inkPdf = PdfColor.fromInt(0xFF332326);
    const mutedPdf = PdfColor.fromInt(0xFF76666A);
    const cardPdf = PdfColor.fromInt(0xFFFFF7F2);
    const linePdf = PdfColor.fromInt(0xFFE6D2CC);

    final issuedDate = DateTime.now();
    final issuedDateText = '${issuedDate.day.toString().padLeft(2, '0')}/'
        '${issuedDate.month.toString().padLeft(2, '0')}/${issuedDate.year}';
    final certificate = pw.Document();
    certificate.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(16),
        build: (context) => pw.Container(
          decoration: pw.BoxDecoration(
            color: creamPdf,
            border: pw.Border.all(color: maroonPdf, width: 3),
          ),
          padding: const pw.EdgeInsets.all(5),
          child: pw.Container(
            decoration: pw.BoxDecoration(
              color: creamPdf,
              border: pw.Border.all(color: goldPdf, width: 1.4),
            ),
            child: pw.Stack(
              children: [
                pw.Positioned(left: 0, right: 0, top: 0,
                    child: pw.Container(height: 58, color: paleRosePdf)),
                pw.Positioned(left: 0, right: 0, bottom: 0,
                    child: pw.Container(height: 55, color: paleRosePdf)),
                pw.Positioned(left: 0, right: 0, top: 56,
                    child: pw.Container(height: 2, color: goldPdf)),
                pw.Positioned(left: 0, right: 0, bottom: 53,
                    child: pw.Container(height: 2, color: goldPdf)),
                pw.Padding(
                  padding: const pw.EdgeInsets.fromLTRB(30, 18, 30, 18),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                    children: [
                      // Header: graduation-cap emblem instead of the EU initials badge.
                      pw.Row(
                        crossAxisAlignment: pw.CrossAxisAlignment.center,
                        children: [
                          pw.Container(
                            width: 52, height: 52,
                            decoration: pw.BoxDecoration(
                              shape: pw.BoxShape.circle,
                              color: maroonPdf,
                              border: pw.Border.all(color: goldPdf, width: 2),
                            ),
                            child: pw.Center(
                              child: pw.Stack(
                                alignment: pw.Alignment.center,
                                children: [
                                  // Recognisable graduation mortarboard with a broad top and cap band.
                                  pw.Positioned(
                                    top: 12,
                                    child: pw.Transform.rotate(
                                      angle: 0.12,
                                      child: pw.Container(width: 28, height: 13, color: goldPdf),
                                    ),
                                  ),
                                  pw.Positioned(
                                    top: 23,
                                    child: pw.Container(
                                      width: 23, height: 8,
                                      decoration: pw.BoxDecoration(
                                        color: creamPdf,
                                        borderRadius: pw.BorderRadius.circular(2),
                                      ),
                                    ),
                                  ),
                                  pw.Positioned(
                                    right: 7, top: 19,
                                    child: pw.Container(width: 1.5, height: 11, color: goldPdf),
                                  ),
                                  pw.Positioned(
                                    right: 5, top: 28,
                                    child: pw.Container(width: 4, height: 4,
                                        decoration: const pw.BoxDecoration(
                                            color: goldPdf, shape: pw.BoxShape.circle)),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          pw.SizedBox(width: 12),
                          pw.Expanded(
                            child: pw.Column(
                              crossAxisAlignment: pw.CrossAxisAlignment.start,
                              children: [
                                pw.Text('EVERCREST UNIVERSITY', style: pw.TextStyle(
                                  color: maroonPdf, fontSize: 25,
                                  fontWeight: pw.FontWeight.bold, letterSpacing: 1.25,
                                )),
                                pw.SizedBox(height: 3),
                                pw.Text('EVENT MANAGEMENT SYSTEM', style: pw.TextStyle(
                                  color: mutedPdf, fontSize: 8.5, letterSpacing: 2.0,
                                )),
                              ],
                            ),
                          ),
                          pw.Container(
                            padding: const pw.EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                            decoration: pw.BoxDecoration(
                              border: pw.Border.all(color: rosePdf, width: 1),
                              borderRadius: pw.BorderRadius.circular(15),
                            ),
                            child: pw.Text('OFFICIAL CERTIFICATE', style: pw.TextStyle(
                              color: maroonPdf, fontSize: 7.5,
                              fontWeight: pw.FontWeight.bold, letterSpacing: 0.6,
                            )),
                          ),
                        ],
                      ),
                      pw.SizedBox(height: 14),
                      pw.Center(child: pw.Text('Certificate of Participation',
                          textAlign: pw.TextAlign.center,
                          style: pw.TextStyle(font: pw.Font.timesItalic(), fontSize: 32,
                              color: maroonPdf))),
                      pw.SizedBox(height: 1),
                      pw.Center(child: pw.Text('This is proudly presented to',
                          style: pw.TextStyle(font: pw.Font.timesItalic(), fontSize: 10.5,
                              color: mutedPdf))),
                      pw.SizedBox(height: 1),
                      pw.Center(child: pw.Text(studentName,
                          textAlign: pw.TextAlign.center,
                          maxLines: 1,
                          style: pw.TextStyle(font: pw.Font.timesItalic(), fontSize: 30,
                              color: maroonPdf))),
                      pw.SizedBox(height: 3),
                      pw.Center(child: pw.Container(width: 330, height: 1.2, color: rosePdf)),
                      pw.SizedBox(height: 4),
                      pw.Center(child: pw.Text('for successfully participating in',
                          style: pw.TextStyle(font: pw.Font.timesItalic(), fontSize: 10.5,
                              color: inkPdf))),
                      pw.SizedBox(height: 2),
                      pw.Center(child: pw.Text(eventTitle,
                          textAlign: pw.TextAlign.center, maxLines: 1,
                          style: pw.TextStyle(fontSize: 19, fontWeight: pw.FontWeight.bold,
                              color: maroonPdf, letterSpacing: 0.35))),
                      pw.SizedBox(height: 7),
                      // Student details in their own full-width section.
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        decoration: pw.BoxDecoration(
                          color: cardPdf,
                          border: pw.Border.all(color: linePdf, width: 0.9),
                          borderRadius: pw.BorderRadius.circular(7),
                        ),
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Row(children: [
                              pw.Container(width: 3, height: 13, color: maroonPdf),
                              pw.SizedBox(width: 7),
                              pw.Text('STUDENT DETAILS', style: pw.TextStyle(
                                  fontSize: 9, fontWeight: pw.FontWeight.bold,
                                  color: maroonPdf, letterSpacing: 1.15)),
                            ]),
                            pw.SizedBox(height: 10),
                            pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                              pw.Expanded(child: _certificateDetail('ENROLLMENT NO.', enrollment, maroonPdf, inkPdf)),
                              pw.SizedBox(width: 10),
                              pw.Expanded(child: _certificateDetail('DEPARTMENT', department, maroonPdf, inkPdf)),
                              pw.SizedBox(width: 10),
                              pw.Expanded(child: _certificateDetail('SEMESTER', semester, maroonPdf, inkPdf)),
                            ]),
                            pw.SizedBox(height: 10),
                            pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                              pw.Expanded(flex: 3, child: _certificateDetail('EMAIL', email, maroonPdf, inkPdf)),
                              if (phone.trim().isNotEmpty && phone != 'Not specified') ...[
                                pw.SizedBox(width: 10),
                                pw.Expanded(flex: 2, child: _certificateDetail('PHONE', phone, maroonPdf, inkPdf)),
                              ],
                            ]),
                          ],
                        ),
                      ),
                      pw.SizedBox(height: 9),
                      // Event details sit directly below student details, as requested.
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        decoration: pw.BoxDecoration(
                          color: cardPdf,
                          border: pw.Border.all(color: linePdf, width: 0.9),
                          borderRadius: pw.BorderRadius.circular(7),
                        ),
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Row(children: [
                              pw.Container(width: 3, height: 13, color: rosePdf),
                              pw.SizedBox(width: 7),
                              pw.Text('EVENT DETAILS', style: pw.TextStyle(
                                  fontSize: 9, fontWeight: pw.FontWeight.bold,
                                  color: maroonPdf, letterSpacing: 1.15)),
                            ]),
                            pw.SizedBox(height: 7),
                            pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                              pw.Expanded(child: _certificateDetail('CATEGORY', eventCategory, maroonPdf, inkPdf)),
                              pw.SizedBox(width: 10),
                              pw.Expanded(child: _certificateDetail('DATE', eventDate, maroonPdf, inkPdf)),
                              pw.SizedBox(width: 10),
                              pw.Expanded(child: _certificateDetail('TIME', eventTime, maroonPdf, inkPdf)),
                              pw.SizedBox(width: 10),
                              pw.Expanded(flex: 2, child: _certificateDetail('VENUE', eventVenue, maroonPdf, inkPdf)),
                            ]),
                          ],
                        ),
                      ),
                      pw.SizedBox(height: 22),
                      pw.Row(
                        crossAxisAlignment: pw.CrossAxisAlignment.end,
                        children: [
                          pw.Expanded(child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              pw.Text('Issued by Evercrest University', style: pw.TextStyle(
                                  fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: maroonPdf)),
                              pw.SizedBox(height: 3),
                              pw.Text('Issue Date: $issuedDateText',
                                  style: const pw.TextStyle(fontSize: 8, color: mutedPdf)),
                            ],
                          )),
                          pw.SizedBox(width: 28),
                          pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.center,
                            children: [
                              pw.Text('Zarmin', style: pw.TextStyle(
                                  font: pw.Font.timesItalic(), fontSize: 20, color: maroonPdf)),
                              pw.Container(width: 145, height: 1, color: maroonPdf),
                              pw.SizedBox(height: 3),
                              pw.Text('AUTHORISED SIGNATURE', style: pw.TextStyle(
                                  fontSize: 7, fontWeight: pw.FontWeight.bold,
                                  color: maroonPdf, letterSpacing: 0.7)),
                              pw.Text('EVERCREST UNIVERSITY', style: pw.TextStyle(
                                  fontSize: 6.5, color: mutedPdf, letterSpacing: 0.5)),
                            ],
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

    try {
      await Printing.layoutPdf(
        onLayout: (_) async => certificate.save(),
        name: 'Evercrest_Participation_Certificate_${doc.id}.pdf',
      );
    } catch (e) {
      debugPrint('CERTIFICATE PDF ERROR: $e');
      _message('Could not open the certificate PDF. Please try again.');
    }
  }

  // ---------------------------------------------------------
  // CERTIFICATE DETAILS
  // ---------------------------------------------------------

  Future<void> _showCertificateDetails(
      QueryDocumentSnapshot<Map<String, dynamic>> doc,
      ) async {
    final student = _student(_studentId(doc.data()));
    final event = _event(_value(doc, 'eventId'));

    await showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: lightCream,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          title: const Text(
            'Full Participation Record',
            style: TextStyle(
              color: darkMaroon,
              fontWeight: FontWeight.w900,
              fontSize: 20,
            ),
          ),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [darkMaroon, maroon, Color(0xFF7A343B)],
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'EVEREST UNIVERSITY',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          _value(student ?? doc, 'name').isEmpty
                              ? 'Student'
                              : _value(student ?? doc, 'name'),
                          style: const TextStyle(
                            color: Color(0xFFFFE6DB),
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        const Text(
                          'CERTIFICATE ELIGIBILITY RECORD',
                          style: TextStyle(
                            color: Color(0xFFF0C9B9),
                            fontSize: 9,
                            letterSpacing: 1,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text('STUDENT DETAILS', style: TextStyle(
                    color: maroon, fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1,
                  )),
                  const SizedBox(height: 10),
                  _detailLine(Icons.person_rounded, 'Full Name', _value(student ?? doc, 'name')),
                  _detailLine(Icons.badge_outlined, 'Enrollment Number', _value(student ?? doc, 'enrollmentNo')),
                  _detailLine(Icons.email_outlined, 'Email', _value(student ?? doc, 'email').isEmpty
                      ? _value(doc, 'studentEmail')
                      : _value(student ?? doc, 'email')),
                  _detailLine(Icons.phone_outlined, 'Phone', _value(student ?? doc, 'phone')),
                  _detailLine(Icons.school_outlined, 'Department', _value(student ?? doc, 'department')),
                  _detailLine(Icons.menu_book_rounded, 'Semester', _value(student ?? doc, 'semester')),
                  const Divider(height: 24),
                  const Text('EVENT DETAILS', style: TextStyle(
                    color: maroon, fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1,
                  )),
                  const SizedBox(height: 10),
                  _detailLine(Icons.event_rounded, 'Event Name', _value(event ?? doc, 'title')),
                  _detailLine(Icons.category_outlined, 'Category', _value(event ?? doc, 'category')),
                  _detailLine(Icons.calendar_month_rounded, 'Date', _value(event ?? doc, 'date')),
                  _detailLine(Icons.schedule_rounded, 'Time', _value(event ?? doc, 'time')),
                  _detailLine(Icons.location_on_outlined, 'Venue', _value(event ?? doc, 'venue')),
                  _detailLine(Icons.notes_rounded, 'Description', _value(event ?? doc, 'description').isEmpty
                      ? _value(event ?? doc, 'details')
                      : _value(event ?? doc, 'description')),
                  const Divider(height: 24),
                  _detailLine(Icons.fact_check_rounded, 'Registration Status', _registrationStatus(doc)),
                  _detailLine(Icons.verified_rounded, 'Participation Confirmed',
                      doc.data()['participationConfirmed'] == true ? 'Yes' : 'No'),
                  _detailLine(Icons.workspace_premium_rounded, 'Certificate Issued',
                      doc.data()['certificateIssued'] == true ? 'Yes' : 'No'),
                  _detailLine(Icons.payments_rounded, 'Payment',
                      '${_paymentAmount(doc)} • ${_paymentMethod(doc)}'),
                  _detailLine(Icons.verified_user_rounded, 'Payment Status', _paymentStatus(doc)),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Close'),
            ),
            if (doc.data()['participationConfirmed'] == true)
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(dialogContext);
                  _downloadParticipationCertificate(doc);
                },
                icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
                label: const Text('Generate PDF'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: maroon,
                  foregroundColor: Colors.white,
                ),
              ),
          ],
        );
      },
    );
  }

  // ---------------------------------------------------------
  // DETAIL LINE
  // ---------------------------------------------------------

  Widget _detailLine(
      IconData icon,
      String label,
      String value,
      ) {
    return Padding(
      padding:
      const EdgeInsets.only(
        bottom: 12,
      ),
      child: Row(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            color: maroon,
            size: 18,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style:
                  const TextStyle(
                    color: mutedText,
                    fontSize: 9,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value.isEmpty
                      ? '—'
                      : value,
                  style:
                  const TextStyle(
                    color: textDark,
                    fontSize: 11,
                    fontWeight:
                    FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}