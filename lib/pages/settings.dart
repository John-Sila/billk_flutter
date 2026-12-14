import 'package:billkmotolinkltd/pages/settings/calendar_of_events.dart';
import 'package:flutter/material.dart';
import 'package:billkmotolinkltd/pages/settings/help_and_faq.dart';
import 'package:billkmotolinkltd/pages/settings/my_profile.dart';
import 'package:billkmotolinkltd/pages/settings/terms_and_conditions.dart';
import 'package:billkmotolinkltd/pages/settings/view_and_clear_app_data.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:billkmotolinkltd/theme/app_theme.dart';

class UserSettings extends StatefulWidget {
  const UserSettings({super.key});

  @override
  State<UserSettings> createState() => _UserSettingsState();
}

class _UserSettingsState extends State<UserSettings> {
  String? _appVersion;

  @override
  void initState() {
    super.initState();
    _loadAppVersion();
  }

  Future<void> _loadAppVersion() async {
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      final version = packageInfo.version; // e.g., "1.0.1"

      if (mounted) {
        setState(() {
          _appVersion = version;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _appVersion = 'unknown';
        });
      }
    }
  }
  Future<String> getCurrentAppVersion() async {
    WidgetsFlutterBinding.ensureInitialized(); // Required before runApp()
    final packageInfo = await PackageInfo.fromPlatform();
    return packageInfo.version; // e.g., "1.0.1"
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 20),
        children: [
          // Account Section
          _buildSectionHeader('Account'),
          _buildNavTile(
            context,
            Icons.person_outline,
            'My Profile',
            'Manage your account details',
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const MyProfile()),
            ),
          ),

          const SizedBox(height: 16),

          // Data & Storage
          _buildSectionHeader('Data & Storage'),
          _buildNavTile(
            context,
            Icons.storage,
            'Manage Storage',
            'View and clear app data',
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const ViewAndClearAppData()),
            ),
          ),
          const SizedBox(height: 16),

          // Support Section
          _buildSectionHeader('Support'),
          _buildNavTile(
            context,
            Icons.help_outline,
            'Help & FAQ',
            'Get help with common issues',
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const HelpAndFAQ()),
            ),
          ),
          _buildNavTile(
            context,
            Icons.format_list_bulleted,
            'Terms of Service',
            'Review our terms and conditions',
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const TermsAndConditions()),
            ),
          ),
          _buildNavTile(
            context,
            Icons.calendar_month,
            'Company Calendar',
            'View company events',
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const CalendarOfEvents()),
            ),
          ),
          _buildNavTile(
            context,
            Icons.info_outline,
            'About BILLK MOTOLINK LTD',
            'Version $_appVersion | Learn more about us',
            () {},
          ),

        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16, left: 4),
      child: Text(
        title,
        style: AppTheme.heading(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: Colors.grey.shade600,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _buildNavTile(
    BuildContext context,
    IconData icon,
    String title,
    String subtitle,
    VoidCallback onTap,
  ) {
    Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.teal.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: Colors.teal, size: 24),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.arrow_forward_ios, 
                   color: Colors.grey.shade400, size: 16),
            ],
          ),
        ),
      ),
    );
  }
}