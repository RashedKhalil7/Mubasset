import 'package:flutter/material.dart';
import 'package:flutter/services.dart';





class AboutMubassetPage extends StatelessWidget {
  const AboutMubassetPage({super.key});

  static const Color green = Color(0xFF27875D);
  static const Color darkGreen = Color(0xFF176B48);
  static const Color lightGreen = Color(0xFFE8F4ED);
  static const Color textColor = Color(0xFF303532);

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Color(0xFFF7F8F7),
        statusBarIconBrightness: Brightness.dark,
        systemNavigationBarColor: Color(0xFFF7F8F7),
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(15, 8, 15, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Row(
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.maybePop(context),
                      child: const Icon(
                        Icons.arrow_back_ios,
                        size: 20,
                        color: Color(0xFF26312B),
                      ),
                    ),
                    const Expanded(
                      child: Center(
                        child: Text(
                          'About Mubasset',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF202722),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 20),
                  ],
                ),

                const SizedBox(height: 15),
// App information card
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFF292F2C),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Container(
                            height: 42,
                            width: 42,
                            decoration: const BoxDecoration(
                              color: Color(0xFF202623),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.smart_toy_outlined,
                              color: Colors.white,
                              size: 25,
                            ),
                          ),
                          const SizedBox(width: 11),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Mubasset',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                                SizedBox(height: 3),
                                Text(
                                  'Your AI study buddy for Grade 3',
                                  style: TextStyle(
                                    color: Color(0xFFB8C0BB),
                                    fontSize: 10,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          _darkTag('3rd Intermediate', true),
                          const SizedBox(width: 7),
                          _darkTag('Version 1.0.0', false),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                _sectionTitle('OUR MISSION'),

                const SizedBox(height: 6),

                // Mission
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(
                      color: const Color(0xFFE6EAE7),
                    ),
                  ),
                  child: const Text(
                    'Mubasset makes Grade 9 simple. Ask any '
                        'question, scan your textbook, and get clear '
                        'step-by-step answers aligned with the '
                        '3rd Intermediate curriculum.',
                    style: TextStyle(
                      fontSize: 10.5,
                      height: 1.4,
                      color: Color(0xFF515A54),
                    ),
                  ),
                ),

                const SizedBox(height: 10),
 // Statistics
                Row(
                  children: [
                    _statCard('6', 'Subjects'),
                    const SizedBox(width: 8),
                    _statCard('1,200+', 'Lessons'),
                    const SizedBox(width: 8),
                    _statCard('24/7', 'AI tutor'),
                  ],
                ),

                const SizedBox(height: 14),

                _sectionTitle('SUBJECTS COVERED'),

                const SizedBox(height: 7),

                // Subject chips
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: [
                    _subjectChip('Math'),
                    _subjectChip('Science'),
                    _subjectChip('Arabic'),
                    _subjectChip('English'),
                    _subjectChip('Islamic Studies'),
                    _subjectChip('Social Studies'),
                  ],
                ),

                const SizedBox(height: 15),

                // Settings / information list
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(
                      color: const Color(0xFFE5EAE6),
                    ),
                  ),
                  child: Column(
                    children: [
                      _menuItem(
                        Icons.shield_outlined,
                        'Privacy Policy',
                            () {},
                      ),
                      _menuDivider(),
                      _menuItem(
                        Icons.description_outlined,
                        'Terms of Use',
                            () {},
                      ),
                      _menuDivider(),
                      _menuItem(
                        Icons.star_border_rounded,
                        'Rate Mubasset',
                            () {},
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 13),

                // Footer
                const Center(
                  child: Column(
                    children: [
                      Text(
                        'Made for Grade 3 students',
                        style: TextStyle(
                          color: Color(0xFF929A95),
                          fontSize: 10,
                        ),
                      ),
                      SizedBox(height: 3),
                      Text(
                        '© 2026 Mubasset. All rights reserved.',
                        style: TextStyle(
                          color: Color(0xFFAEB5B0),
                          fontSize: 9,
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
  }

  // Section title
  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 9,
        fontWeight: FontWeight.w700,
        color: Color(0xFF89938C),
        letterSpacing: 0.2,
      ),
    );
  }
// Dark card tag
  Widget _darkTag(String text, bool active) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 9,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: active
            ? const Color(0xFF365B4C)
            : const Color(0xFF414844),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          if (active) ...[
            const Icon(
              Icons.circle,
              color: Color(0xFF57DCA0),
              size: 5,
            ),
            const SizedBox(width: 6),
          ],
          Text(
            text,
            style: TextStyle(
              color: active
                  ? const Color(0xFF8CE1B5)
                  : const Color(0xFFC3C9C5),
              fontSize: 9,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // Statistics card
  Widget _statCard(String number, String label) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: const Color(0xFFE5EAE6),
          ),
        ),
        child: Column(
          children: [
            Text(
              number,
              style: const TextStyle(
                color: green,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(
                color: Color(0xFF929A95),
                fontSize: 9,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Subject chip
  Widget _subjectChip(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 11,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: lightGreen,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: darkGreen,
          fontSize: 10,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  // Menu item
  Widget _menuItem(
      IconData icon,
      String title,
      VoidCallback onTap,
      ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: lightGreen,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Icon(
                icon,
                size: 16,
                color: darkGreen,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFF343B36),
                ),
              ),
            ),
            const Icon(
              Icons.chevron_right,
              size: 19,
              color: Color(0xFFA5AEA8),
            ),
          ],
        ),
      ),
    );
  }

  Widget _menuDivider() {
    return const Divider(
      height: 1,
      thickness: 0.7,
      color: Color(0xFFEDF0ED),
    );
  }
}