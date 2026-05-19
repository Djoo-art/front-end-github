import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/language_provider.dart';
import '../providers/auth_provider.dart';
import '../models/domain_models.dart';

// ─────────────────────────────────────────────────────────────────────────────
//  OCEAN DESIGN TOKENS
// ─────────────────────────────────────────────────────────────────────────────
class _OceanColors {
  static const primaryBlue = Color(0xFF0369A1);
  static const cyanAccent = Color(0xFF06B6D4);
  static const tealAccent = Color(0xFF14B8A6);
  static const backgroundLight = Color(0xFFF0F9FF);
  static const surfaceWhite = Color(0xFFFFFFFF);
  static const mutedBlue = Color(0xFFE0F2FE);
  static const mutedBlueDarker = Color(0xFFBAE6FD);
  static const textPrimary = Color(0xFF0C4A6E);
  static const textSecondary = Color(0xFF0E7490);
  static const destructiveRed = Color(0xFFDC2626);
  static const destructiveLight = Color(0xFFFEF2F2);
  static const warningAmber = Color(0xFFF59E0B);
  static const warningLight = Color(0xFFFEF3C7);
}

// ─────────────────────────────────────────────────────────────────────────────
//  MOCK DATA (activity only — not profile)
// ─────────────────────────────────────────────────────────────────────────────
const _activityData = [
  {'month': 'Jan', 'datasets': 4, 'models': 2, 'analyses': 12},
  {'month': 'Feb', 'datasets': 6, 'models': 3, 'analyses': 18},
  {'month': 'Mar', 'datasets': 8, 'models': 5, 'analyses': 24},
  {'month': 'Apr', 'datasets': 12, 'models': 7, 'analyses': 32},
  {'month': 'May', 'datasets': 10, 'models': 6, 'analyses': 28},
  {'month': 'Jun', 'datasets': 14, 'models': 8, 'analyses': 36},
];

const _recentActivity = [
  {
    'time': 'Today, 10:45 AM',
    'action': 'Trained model "Random Forest Classifier v3"',
    'type': 'model',
  },
  {
    'time': 'Yesterday, 3:30 PM',
    'action': 'Uploaded dataset "Arctic Plankton Survey 2024"',
    'type': 'dataset',
  },
  {
    'time': '2 days ago, 11:20 AM',
    'action': 'Shared dataset "Mediterranean Phyto Data" publicly',
    'type': 'share',
  },
  {
    'time': '3 days ago, 9:15 AM',
    'action': 'Generated report "Species Distribution Analysis"',
    'type': 'report',
  },
];

// ─────────────────────────────────────────────────────────────────────────────
//  ENTRY POINT
// ─────────────────────────────────────────────────────────────────────────────
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isEditing = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final lang = Provider.of<LanguageProvider>(context);
    final chercheur = auth.currentChercheur;

    // ── Unauthenticated guard ──────────────────────────────────────────────
    if (chercheur == null) {
      return Scaffold(
        backgroundColor: _OceanColors.backgroundLight,
        body: Padding(
          padding: const EdgeInsets.all(32),
          child: Container(
            decoration: BoxDecoration(
              color: _OceanColors.warningLight,
              border: Border.all(color: _OceanColors.warningAmber),
              borderRadius: BorderRadius.circular(10),
            ),
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.warning_amber,
                  color: _OceanColors.warningAmber,
                  size: 18,
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Text(
                      'Sign in required',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF92400E),
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'You need to be signed in to access your profile.',
                      style: TextStyle(color: Color(0xFF92400E)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: _OceanColors.backgroundLight,
      body: Column(
        children: [
          // ── Hero card ────────────────────────────────────────────────────
          _ProfileHeroCard(
            chercheur: chercheur,
            isEditing: _isEditing,
            onToggleEdit: () => setState(() => _isEditing = !_isEditing),
          ),

          // ── Tab bar ──────────────────────────────────────────────────────
          Container(
            color: _OceanColors.backgroundLight,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
            child: Container(
              decoration: BoxDecoration(
                color: _OceanColors.mutedBlue,
                borderRadius: BorderRadius.circular(8),
              ),
              child: TabBar(
                controller: _tabController,
                indicator: BoxDecoration(
                  color: _OceanColors.primaryBlue,
                  borderRadius: BorderRadius.circular(6),
                ),
                indicatorSize: TabBarIndicatorSize.tab,
                labelColor: Colors.white,
                unselectedLabelColor: _OceanColors.textSecondary,
                labelStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
                unselectedLabelStyle: const TextStyle(fontSize: 13),
                tabs: const [
                  Tab(icon: Icon(Icons.bar_chart, size: 16), text: 'Overview'),
                  Tab(icon: Icon(Icons.settings, size: 16), text: 'Account'),
                  Tab(
                    icon: Icon(Icons.language, size: 16),
                    text: 'Preferences',
                  ),
                  Tab(
                    icon: Icon(Icons.storage, size: 16),
                    text: 'Data & Storage',
                  ),
                ],
              ),
            ),
          ),

          // ── Tab views ────────────────────────────────────────────────────
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _OverviewTab(
                  chercheur: chercheur,
                  isEditing: _isEditing,
                  onSaved: () => setState(() => _isEditing = false),
                ),
                _AccountSettingsTab(chercheur: chercheur, lang: lang),
                const _PreferencesTab(),
                const _DataStorageTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  HERO CARD
// ─────────────────────────────────────────────────────────────────────────────
class _ProfileHeroCard extends StatelessWidget {
  final Chercheur chercheur;
  final bool isEditing;
  final VoidCallback onToggleEdit;
  const _ProfileHeroCard({
    required this.chercheur,
    required this.isEditing,
    required this.onToggleEdit,
  });

  @override
  Widget build(BuildContext context) {
    final name = chercheur.name.isNotEmpty ? chercheur.name : '—';
    final role = chercheur.researchArea.isNotEmpty
        ? chercheur.researchArea
        : 'Marine Researcher';
    final institution = chercheur.institution.isNotEmpty
        ? chercheur.institution
        : 'Research Institution';
    final initials = name[0].toUpperCase();

    return Card(
      margin: const EdgeInsets.fromLTRB(24, 24, 24, 0),
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: _OceanColors.mutedBlueDarker),
        borderRadius: BorderRadius.circular(10),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              // Banner
              Container(
                height: 128,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [_OceanColors.primaryBlue, _OceanColors.cyanAccent],
                  ),
                ),
              ),
              // Avatar (half outside banner)
              Positioned(
                bottom: -64,
                left: 24,
                child: Stack(
                  children: [
                    Container(
                      width: 128,
                      height: 128,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white,
                        border: Border.all(color: Colors.white, width: 4),
                        boxShadow: const [
                          BoxShadow(blurRadius: 8, color: Color(0x26000000)),
                        ],
                      ),
                      child: CircleAvatar(
                        backgroundColor: _OceanColors.mutedBlue,
                        child: Text(
                          initials,
                          style: const TextStyle(
                            color: _OceanColors.primaryBlue,
                            fontSize: 48,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    // Camera FAB
                    Positioned(
                      bottom: 4,
                      right: 4,
                      child: Semantics(
                        label: 'Change profile photo',
                        child: InkWell(
                          onTap: () =>
                              _showToast(context, 'Photo picker coming soon'),
                          child: CircleAvatar(
                            radius: 16,
                            backgroundColor: _OceanColors.primaryBlue,
                            child: const Icon(
                              Icons.camera_alt,
                              size: 16,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          // User info row
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 80, 24, 24),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: _OceanColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        role,
                        style: const TextStyle(
                          color: _OceanColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(
                            Icons.business,
                            size: 16,
                            color: _OceanColors.textSecondary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            institution,
                            style: const TextStyle(
                              color: _OceanColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 16,
                        runSpacing: 8,
                        children: [
                          _MetaChip(
                            icon: Icons.mail,
                            label: chercheur.email,
                            trailing: const Icon(
                              Icons.check_circle,
                              size: 14,
                              color: _OceanColors.tealAccent,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                // Edit button
                ElevatedButton.icon(
                  onPressed: onToggleEdit,
                  icon: Icon(isEditing ? Icons.close : Icons.edit, size: 16),
                  label: Text(isEditing ? 'Cancel' : 'Edit Profile'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _OceanColors.primaryBlue,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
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

// ─────────────────────────────────────────────────────────────────────────────
//  OVERVIEW TAB
// ─────────────────────────────────────────────────────────────────────────────
class _OverviewTab extends StatelessWidget {
  final Chercheur chercheur;
  final bool isEditing;
  final VoidCallback onSaved;
  const _OverviewTab({
    required this.chercheur,
    required this.isEditing,
    required this.onSaved,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
      children: [
        // Research Profile card
        _OceanCard(
          icon: Icons.person,
          title: 'Research Profile',
          child: AnimatedCrossFade(
            duration: const Duration(milliseconds: 250),
            crossFadeState: isEditing
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            firstChild: _ResearchProfileView(chercheur: chercheur),
            secondChild: _ResearchProfileEdit(
              chercheur: chercheur,
              onSaved: onSaved,
            ),
          ),
        ),
        const SizedBox(height: 24),

        // Activity Dashboard
        _OceanCard(
          icon: Icons.bar_chart,
          title: 'Your OceanXplain Activity',
          subtitle: 'Overview of your research activity on the platform',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _StatsGrid(),
              const SizedBox(height: 24),
              const _SubSectionTitle('Activity Over Last 6 Months'),
              const SizedBox(height: 16),
              _ActivityBarChart(),
              const SizedBox(height: 16),
              _MostUsedFeaturesPanel(),
            ],
          ),
        ),
        const SizedBox(height: 24),

        // Recent Activity Timeline
        _OceanCard(
          icon: Icons.calendar_today,
          title: 'Recent Activity',
          child: Column(
            children: [
              _ActivityTimeline(),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: () =>
                    _showToast(context, 'Activity log coming soon'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 44),
                  side: const BorderSide(color: _OceanColors.mutedBlueDarker),
                  foregroundColor: _OceanColors.textSecondary,
                ),
                child: const Text('View Full Activity Log'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  RESEARCH PROFILE — VIEW MODE (real data)
// ─────────────────────────────────────────────────────────────────────────────
class _ResearchProfileView extends StatelessWidget {
  final Chercheur chercheur;
  const _ResearchProfileView({required this.chercheur});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SubSectionTitle('Research Area'),
        const SizedBox(height: 8),
        chercheur.researchArea.isNotEmpty
            ? _OceanBadge(label: chercheur.researchArea)
            : const Text(
                '—',
                style: TextStyle(color: _OceanColors.textSecondary),
              ),
        const SizedBox(height: 16),
        const _SubSectionTitle('Institution'),
        const SizedBox(height: 8),
        Text(
          chercheur.institution.isNotEmpty ? chercheur.institution : '—',
          style: const TextStyle(color: _OceanColors.textSecondary),
        ),
        const SizedBox(height: 16),
        const _SubSectionTitle('Email'),
        const SizedBox(height: 8),
        Row(
          children: [
            Text(
              chercheur.email,
              style: const TextStyle(color: _OceanColors.textSecondary),
            ),
            const SizedBox(width: 4),
            const Icon(
              Icons.check_circle,
              size: 16,
              color: _OceanColors.tealAccent,
            ),
          ],
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  RESEARCH PROFILE — EDIT MODE (wired to backend)
// ─────────────────────────────────────────────────────────────────────────────
class _ResearchProfileEdit extends StatefulWidget {
  final Chercheur chercheur;
  final VoidCallback onSaved;
  const _ResearchProfileEdit({required this.chercheur, required this.onSaved});

  @override
  State<_ResearchProfileEdit> createState() => _ResearchProfileEditState();
}

class _ResearchProfileEditState extends State<_ResearchProfileEdit> {
  late final TextEditingController _institutionCtrl;
  late final TextEditingController _researchAreaCtrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _institutionCtrl = TextEditingController(
      text: widget.chercheur.institution,
    );
    _researchAreaCtrl = TextEditingController(
      text: widget.chercheur.researchArea,
    );
  }

  @override
  void dispose() {
    _institutionCtrl.dispose();
    _researchAreaCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final auth = Provider.of<AuthProvider>(context, listen: false);
      final error = await auth.updateProfile(
        institution: _institutionCtrl.text,
        researchArea: _researchAreaCtrl.text,
      );

      if (mounted) {
        if (error == null) {
          _showToast(context, 'Profile updated successfully!');
          widget.onSaved();
        } else {
          _showToast(context, 'Error: $error');
        }
      }
    } catch (e) {
      if (mounted) {
        _showToast(context, 'Error updating profile: $e');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _OceanFormField(
          label: 'Institution',
          controller: _institutionCtrl,
          placeholder: 'e.g. IFREMER, MIT, CNRS',
        ),
        const SizedBox(height: 16),
        _OceanFormField(
          label: 'Research Area',
          controller: _researchAreaCtrl,
          placeholder: 'e.g. Marine Biodiversity',
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _saving ? null : _save,
            style: ElevatedButton.styleFrom(
              backgroundColor: _OceanColors.primaryBlue,
              foregroundColor: Colors.white,
              minimumSize: const Size(double.infinity, 44),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text('Save Changes'),
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  STATS GRID
// ─────────────────────────────────────────────────────────────────────────────
class _StatsGridItem {
  final IconData icon;
  final String value;
  final String label;
  const _StatsGridItem({
    required this.icon,
    required this.value,
    required this.label,
  });
}

class _StatsGrid extends StatelessWidget {
  static const _stats = [
    _StatsGridItem(icon: Icons.storage, value: '24', label: 'Datasets'),
    _StatsGridItem(icon: Icons.psychology, value: '12', label: 'Models'),
    _StatsGridItem(icon: Icons.show_chart, value: '156', label: 'Analyses'),
    _StatsGridItem(icon: Icons.description, value: '8', label: 'Reports'),
    _StatsGridItem(icon: Icons.share, value: '6', label: 'Public Shares'),
  ];

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    if (w >= 1024) {
      return Row(
        children: _stats
            .asMap()
            .entries
            .map(
              (e) => Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    right: e.key < _stats.length - 1 ? 8 : 0,
                  ),
                  child: _StatTile(
                    icon: e.value.icon,
                    value: e.value.value,
                    label: e.value.label,
                  ),
                ),
              ),
            )
            .toList(),
      );
    }
    return GridView.count(
      crossAxisCount: w >= 600 ? 3 : 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 1.4,
      children: _stats
          .map((s) => _StatTile(icon: s.icon, value: s.value, label: s.label))
          .toList(),
    );
  }
}

class _StatTile extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  const _StatTile({
    required this.icon,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _OceanColors.backgroundLight,
        border: Border.all(color: _OceanColors.mutedBlueDarker),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 32, color: _OceanColors.primaryBlue),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: _OceanColors.textPrimary,
            ),
          ),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: _OceanColors.textSecondary,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  ACTIVITY BAR CHART
// ─────────────────────────────────────────────────────────────────────────────
class _ActivityBarChart extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    const maxVal = 36.0;
    return Column(
      children: [
        SizedBox(
          height: 160,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: _activityData.map((d) {
              final datasets = (d['datasets'] as int) / maxVal;
              final models = (d['models'] as int) / maxVal;
              final analyses = (d['analyses'] as int) / maxVal;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          _Bar(
                            fraction: datasets,
                            color: _OceanColors.primaryBlue,
                            maxH: 140,
                          ),
                          const SizedBox(width: 1),
                          _Bar(
                            fraction: models,
                            color: _OceanColors.cyanAccent,
                            maxH: 140,
                          ),
                          const SizedBox(width: 1),
                          _Bar(
                            fraction: analyses,
                            color: _OceanColors.tealAccent,
                            maxH: 140,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        d['month'] as String,
                        style: const TextStyle(
                          fontSize: 10,
                          color: _OceanColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: const [
            _LegendDot(color: _OceanColors.primaryBlue, label: 'Datasets'),
            SizedBox(width: 16),
            _LegendDot(color: _OceanColors.cyanAccent, label: 'Models'),
            SizedBox(width: 16),
            _LegendDot(color: _OceanColors.tealAccent, label: 'Analyses'),
          ],
        ),
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  final double fraction;
  final Color color;
  final double maxH;
  const _Bar({required this.fraction, required this.color, required this.maxH});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        height: (fraction * maxH).clamp(2.0, maxH),
        decoration: BoxDecoration(
          color: color,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            color: _OceanColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  MOST USED FEATURES
// ─────────────────────────────────────────────────────────────────────────────
class _MostUsedFeaturesPanel extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _OceanColors.backgroundLight,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Most Used Features',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: _OceanColors.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          _FeatureRow(
            label: '1. Data Preprocessing',
            count: '156 times',
            color: _OceanColors.tealAccent,
          ),
          const SizedBox(height: 8),
          _FeatureRow(
            label: '2. Model Training',
            count: '89 times',
            color: _OceanColors.cyanAccent,
          ),
          const SizedBox(height: 8),
          _FeatureRow(
            label: '3. Explainability (XAI)',
            count: '67 times',
            color: _OceanColors.primaryBlue,
          ),
        ],
      ),
    );
  }
}

class _FeatureRow extends StatelessWidget {
  final String label;
  final String count;
  final Color color;
  const _FeatureRow({
    required this.label,
    required this.count,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(color: _OceanColors.textPrimary)),
        _CountBadge(label: count, color: color),
      ],
    );
  }
}

class _CountBadge extends StatelessWidget {
  final String label;
  final Color color;
  const _CountBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: const TextStyle(color: Colors.white, fontSize: 11),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  ACTIVITY TIMELINE
// ─────────────────────────────────────────────────────────────────────────────
class _ActivityTimeline extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      children: List.generate(_recentActivity.length, (i) {
        final item = _recentActivity[i];
        final isLast = i == _recentActivity.length - 1;
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                children: [
                  if (i != 0)
                    Expanded(
                      child: Container(
                        width: 2,
                        color: _OceanColors.mutedBlueDarker,
                      ),
                    ),
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: _OceanColors.primaryBlue,
                      shape: BoxShape.circle,
                    ),
                  ),
                  if (!isLast)
                    Expanded(
                      child: Container(
                        width: 2,
                        color: _OceanColors.mutedBlueDarker,
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item['time']!,
                        style: const TextStyle(
                          fontSize: 11,
                          color: _OceanColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item['action']!,
                        style: const TextStyle(
                          fontWeight: FontWeight.w500,
                          color: _OceanColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  ACCOUNT SETTINGS TAB (wired to backend)
// ─────────────────────────────────────────────────────────────────────────────
class _AccountSettingsTab extends StatefulWidget {
  final Chercheur chercheur;
  final LanguageProvider lang;
  const _AccountSettingsTab({required this.chercheur, required this.lang});

  @override
  State<_AccountSettingsTab> createState() => _AccountSettingsTabState();
}

class _AccountSettingsTabState extends State<_AccountSettingsTab> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _institutionCtrl;
  late final TextEditingController _roleCtrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.chercheur.name);
    _emailCtrl = TextEditingController(text: widget.chercheur.email);
    _institutionCtrl = TextEditingController(
      text: widget.chercheur.institution,
    );
    _roleCtrl = TextEditingController(text: widget.chercheur.researchArea);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _institutionCtrl.dispose();
    _roleCtrl.dispose();
    super.dispose();
  }

  // ── Save personal information ──────────────────────────────────────────────
  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final auth = Provider.of<AuthProvider>(context, listen: false);
      // Sends name, institution, research_area to PUT /users/profile
      final error = await auth.updateProfile(
        name: _nameCtrl.text.trim(),
        institution: _institutionCtrl.text.trim(),
        researchArea: _roleCtrl.text.trim(),
      );
      if (mounted) {
        if (error == null) {
          _showToast(context, 'Profile updated successfully!');
        } else {
          _showToast(context, 'Error: $error');
        }
      }
    } catch (e) {
      if (mounted) _showToast(context, 'Error updating profile: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // ── Change password dialog ─────────────────────────────────────────────────
  Future<void> _showChangePasswordDialog() async {
    final currentCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    bool showCurrent = false;
    bool showNew = false;
    bool showConfirm = false;
    bool saving = false;
    String? dialogError;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (dialogCtx, setDialogState) {
            Future<void> submit() async {
              final current = currentCtrl.text.trim();
              final newPwd = newCtrl.text;
              final confirm = confirmCtrl.text;

              if (current.isEmpty || newPwd.isEmpty || confirm.isEmpty) {
                setDialogState(() => dialogError = 'All fields are required.');
                return;
              }
              if (newPwd.length < 8) {
                setDialogState(
                  () => dialogError =
                      'New password must be at least 8 characters.',
                );
                return;
              }
              if (newPwd != confirm) {
                setDialogState(
                  () => dialogError = 'New passwords do not match.',
                );
                return;
              }

              setDialogState(() {
                saving = true;
                dialogError = null;
              });
              try {
                final auth = Provider.of<AuthProvider>(
                  context, // ← outer context, not dialogCtx
                  listen: false,
                );
                // Calls PUT /users/profile/password
                final error = await auth.changePassword(
                  currentPassword: current,
                  newPassword: newPwd,
                );
                if (!dialogCtx.mounted) return;
                if (error == null) {
                  Navigator.of(dialogCtx).pop();
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: const Row(
                            children: [
                              Icon(
                                Icons.check_circle,
                                color: Colors.white,
                                size: 20,
                              ),
                              SizedBox(width: 10),
                              Text(
                                'Password changed successfully!',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          backgroundColor: const Color(0xFF2E7D32),
                          behavior: SnackBarBehavior.floating,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          duration: const Duration(seconds: 3),
                          margin: const EdgeInsets.all(16),
                        ),
                      );
                    }
                  });
                } else {
                  setDialogState(() {
                    dialogError = error;
                    saving = false;
                  });
                }
              } catch (e) {
                if (dialogCtx.mounted) {
                  setDialogState(() {
                    dialogError = e.toString();
                    saving = false;
                  });
                }
              }
            }

            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              title: const Text(
                'Change Password',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: _OceanColors.textPrimary,
                ),
              ),
              content: SizedBox(
                width: 360,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (dialogError != null) ...[
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: _OceanColors.destructiveLight,
                          border: Border.all(
                            color: _OceanColors.destructiveRed,
                          ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.error_outline,
                              color: _OceanColors.destructiveRed,
                              size: 16,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                dialogError!,
                                style: const TextStyle(
                                  color: _OceanColors.destructiveRed,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    _PasswordField(
                      label: 'Current Password',
                      controller: currentCtrl,
                      visible: showCurrent,
                      onToggle: () =>
                          setDialogState(() => showCurrent = !showCurrent),
                    ),
                    const SizedBox(height: 12),
                    _PasswordField(
                      label: 'New Password',
                      controller: newCtrl,
                      visible: showNew,
                      onToggle: () => setDialogState(() => showNew = !showNew),
                    ),
                    const SizedBox(height: 12),
                    _PasswordField(
                      label: 'Confirm New Password',
                      controller: confirmCtrl,
                      visible: showConfirm,
                      onToggle: () =>
                          setDialogState(() => showConfirm = !showConfirm),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: saving
                      ? null
                      : () => Navigator.of(dialogCtx).pop(),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: saving ? null : submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _OceanColors.primaryBlue,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: saving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Update Password'),
                ),
              ],
            );
          },
        );
      },
    );

    currentCtrl.dispose();
    newCtrl.dispose();
    confirmCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 600;

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
      children: [
        // Personal Information
        _OceanCard(
          icon: Icons.person,
          title: 'Personal Information',
          child: Column(
            children: [
              isWide
                  ? Row(
                      children: [
                        Expanded(
                          child: _OceanFormField(
                            label: 'Full Name',
                            controller: _nameCtrl,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: _OceanFormField(
                            label: 'Email',
                            controller: _emailCtrl,
                            keyboardType: TextInputType.emailAddress,
                          ),
                        ),
                      ],
                    )
                  : Column(
                      children: [
                        _OceanFormField(
                          label: 'Full Name',
                          controller: _nameCtrl,
                        ),
                        const SizedBox(height: 16),
                        _OceanFormField(
                          label: 'Email',
                          controller: _emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                        ),
                      ],
                    ),
              const SizedBox(height: 16),
              isWide
                  ? Row(
                      children: [
                        Expanded(
                          child: _OceanFormField(
                            label: 'Institution',
                            controller: _institutionCtrl,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: _OceanFormField(
                            label: 'Research Area / Title',
                            controller: _roleCtrl,
                          ),
                        ),
                      ],
                    )
                  : Column(
                      children: [
                        _OceanFormField(
                          label: 'Institution',
                          controller: _institutionCtrl,
                        ),
                        const SizedBox(height: 16),
                        _OceanFormField(
                          label: 'Research Area / Title',
                          controller: _roleCtrl,
                        ),
                      ],
                    ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _saving ? null : _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _OceanColors.primaryBlue,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(200, 44),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Save Changes'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        // Security
        _OceanCard(
          icon: Icons.shield,
          title: 'Security',
          child: Column(
            children: [
              _SecuritySettingsRow(
                title: 'Password',
                subtitle: '••••••••',
                actionLabel: 'Change',
                onTap: _showChangePasswordDialog,
              ),
              Divider(height: 1, color: _OceanColors.mutedBlue),
              _SecuritySettingsRow(
                title: 'Two-Factor Authentication',
                subtitle: 'Disabled',
                actionLabel: 'Enable',
                onTap: () => _showToast(context, 'Not available in prototype'),
              ),
              Divider(height: 1, color: _OceanColors.mutedBlue),
              _SecuritySettingsRow(
                title: 'Active Sessions',
                subtitle: '1 device',
                actionLabel: 'Manage',
                onTap: () => _showToast(context, 'Not available in prototype'),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _OceanColors.mutedBlue,
                  border: Border.all(color: _OceanColors.primaryBlue),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: const [
                    Icon(
                      Icons.check_circle,
                      color: _OceanColors.primaryBlue,
                      size: 16,
                    ),
                    SizedBox(width: 8),
                    Text(
                      'Your account is secured',
                      style: TextStyle(color: _OceanColors.textPrimary),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  PASSWORD FIELD (used inside change-password dialog)
// ─────────────────────────────────────────────────────────────────────────────
class _PasswordField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final bool visible;
  final VoidCallback onToggle;

  const _PasswordField({
    required this.label,
    required this.controller,
    required this.visible,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 12,
            color: _OceanColors.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          obscureText: !visible,
          maxLines: 1,
          decoration: InputDecoration(
            isDense: true,
            contentPadding: const EdgeInsets.all(12),
            suffixIcon: IconButton(
              icon: Icon(
                visible ? Icons.visibility_off : Icons.visibility,
                size: 18,
                color: _OceanColors.textSecondary,
              ),
              onPressed: onToggle,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: _OceanColors.mutedBlueDarker),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: _OceanColors.mutedBlueDarker),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(
                color: _OceanColors.primaryBlue,
                width: 2,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  SECURITY SETTINGS ROW
// ─────────────────────────────────────────────────────────────────────────────
class _SecuritySettingsRow extends StatelessWidget {
  final String title;
  final String subtitle;
  final String actionLabel;
  final VoidCallback onTap;
  const _SecuritySettingsRow({
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w500,
                  color: _OceanColors.textPrimary,
                ),
              ),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 12,
                  color: _OceanColors.textSecondary,
                ),
              ),
            ],
          ),
          OutlinedButton(
            onPressed: onTap,
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: _OceanColors.mutedBlueDarker),
              foregroundColor: _OceanColors.textSecondary,
              minimumSize: const Size(80, 36),
            ),
            child: Text(actionLabel),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  PREFERENCES TAB
// ─────────────────────────────────────────────────────────────────────────────
class _PreferencesTab extends StatefulWidget {
  const _PreferencesTab();

  @override
  State<_PreferencesTab> createState() => _PreferencesTabState();
}

class _PreferencesTabState extends State<_PreferencesTab> {
  String _language = 'en';
  String _profileVisibility = 'private';
  bool _showInDirectory = true;
  bool _allowMessages = true;
  bool _showEmail = false;
  bool _emailNotifications = true;
  bool _newDatasets = true;
  bool _modelComplete = true;
  bool _weeklySummary = true;
  bool _saving = false;

  Future<void> _save() async {
    setState(() => _saving = true);
    await Future.delayed(const Duration(milliseconds: 800));
    setState(() => _saving = false);
    if (mounted) _showToast(context, 'Preferences saved successfully!');
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
      children: [
        // Language & Region
        _OceanCard(
          icon: Icons.language,
          title: 'Language & Region',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Interface Language',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                  color: _OceanColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              _OceanDropdown<String>(
                value: _language,
                items: const [
                  DropdownMenuItem(
                    value: 'en',
                    child: Row(
                      children: [
                        Text('🇬🇧'),
                        SizedBox(width: 8),
                        Text('English'),
                      ],
                    ),
                  ),
                  DropdownMenuItem(
                    value: 'fr',
                    child: Row(
                      children: [
                        Text('🇫🇷'),
                        SizedBox(width: 8),
                        Text('Français'),
                      ],
                    ),
                  ),
                ],
                onChanged: (v) => setState(() => _language = v!),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        // Privacy & Visibility
        _OceanCard(
          icon: Icons.group,
          title: 'Privacy & Visibility',
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const _RowLabel(
                    'Profile Visibility',
                    'Control who can see your profile',
                  ),
                  _OceanDropdown<String>(
                    value: _profileVisibility,
                    items: const [
                      DropdownMenuItem(value: 'public', child: Text('Public')),
                      DropdownMenuItem(
                        value: 'private',
                        child: Text('Private'),
                      ),
                    ],
                    onChanged: (v) => setState(() => _profileVisibility = v!),
                  ),
                ],
              ),
              Divider(height: 16, color: _OceanColors.mutedBlue),
              _OceanSwitchRow(
                title: 'Show in Directory',
                subtitle: 'Appear in researcher directory',
                value: _showInDirectory,
                onChanged: (v) => setState(() => _showInDirectory = v),
              ),
              Divider(height: 16, color: _OceanColors.mutedBlue),
              _OceanSwitchRow(
                title: 'Allow Messages',
                subtitle: 'Receive messages from other users',
                value: _allowMessages,
                onChanged: (v) => setState(() => _allowMessages = v),
              ),
              Divider(height: 16, color: _OceanColors.mutedBlue),
              _OceanSwitchRow(
                title: 'Show Email',
                subtitle: 'Display email on public profile',
                value: _showEmail,
                onChanged: (v) => setState(() => _showEmail = v),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _saving ? null : _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _OceanColors.primaryBlue,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(double.infinity, 44),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Save Preferences'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        // Notifications
        _OceanCard(
          icon: Icons.notifications,
          title: 'Notifications',
          child: Column(
            children: [
              _OceanSwitchRow(
                title: 'Email Notifications',
                subtitle: 'Receive updates via email',
                value: _emailNotifications,
                onChanged: (v) => setState(() => _emailNotifications = v),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeInOut,
                child: _emailNotifications
                    ? Container(
                        margin: const EdgeInsets.only(left: 24, top: 4),
                        decoration: const BoxDecoration(
                          border: Border(
                            left: BorderSide(
                              color: _OceanColors.mutedBlueDarker,
                              width: 2,
                            ),
                          ),
                        ),
                        padding: const EdgeInsets.only(
                          left: 16,
                          top: 8,
                          bottom: 8,
                        ),
                        child: Column(
                          children: [
                            _OceanSwitchRow(
                              title: 'New community datasets',
                              subtitle: '',
                              value: _newDatasets,
                              onChanged: (v) =>
                                  setState(() => _newDatasets = v),
                            ),
                            _OceanSwitchRow(
                              title: 'Model training complete',
                              subtitle: '',
                              value: _modelComplete,
                              onChanged: (v) =>
                                  setState(() => _modelComplete = v),
                            ),
                            _OceanSwitchRow(
                              title: 'Weekly summary',
                              subtitle: '',
                              value: _weeklySummary,
                              onChanged: (v) =>
                                  setState(() => _weeklySummary = v),
                            ),
                          ],
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _saving ? null : _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _OceanColors.primaryBlue,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(double.infinity, 44),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: const Text('Save Preferences'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  DATA & STORAGE TAB
// ─────────────────────────────────────────────────────────────────────────────
class _DataStorageTab extends StatelessWidget {
  const _DataStorageTab();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
      children: [
        // Storage Usage
        _OceanCard(
          icon: Icons.storage,
          title: 'Storage Usage',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '3.2 GB / 10 GB (32%)',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: _OceanColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: const LinearProgressIndicator(
                  value: 0.32,
                  minHeight: 8,
                  backgroundColor: _OceanColors.mutedBlue,
                  valueColor: AlwaysStoppedAnimation(_OceanColors.primaryBlue),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Breakdown',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: _OceanColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              const _BreakdownRow(label: 'Datasets', value: '2.1 GB (65%)'),
              const _BreakdownRow(
                label: 'Trained Models',
                value: '0.9 GB (28%)',
              ),
              const _BreakdownRow(label: 'Reports', value: '0.2 GB (7%)'),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: () => _showToast(context, 'Preparing export…'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 44),
                  side: const BorderSide(color: _OceanColors.mutedBlueDarker),
                  foregroundColor: _OceanColors.textSecondary,
                ),
                child: const Text('Export All Data'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => _showToast(context, 'Cleaning up…'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 44),
                  side: const BorderSide(color: _OceanColors.mutedBlueDarker),
                  foregroundColor: _OceanColors.textSecondary,
                ),
                child: const Text('Clean Up Unused Data'),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _OceanColors.mutedBlue,
                  border: Border.all(color: _OceanColors.primaryBlue),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: const [
                    Icon(
                      Icons.trending_up,
                      color: _OceanColors.primaryBlue,
                      size: 16,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: 'Upgrade Storage',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: _OceanColors.textPrimary,
                              ),
                            ),
                            TextSpan(
                              text: ' — Get 50 GB for premium users',
                              style: TextStyle(color: _OceanColors.textPrimary),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        // Danger Zone
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            border: Border.all(color: _OceanColors.destructiveRed, width: 1.5),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: const [
                  Icon(
                    Icons.warning,
                    color: _OceanColors.destructiveRed,
                    size: 20,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'Danger Zone',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: _OceanColors.destructiveRed,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Irreversible actions — proceed with caution',
                style: TextStyle(
                  color: _OceanColors.textSecondary,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 12),
              _DangerRow(
                title: 'Export Account Data',
                titleColor: _OceanColors.textPrimary,
                subtitle: 'Download all your data in portable format',
                actionLabel: 'Request Export',
                actionBorderColor: _OceanColors.mutedBlueDarker,
                actionForegroundColor: _OceanColors.textSecondary,
                onTap: () => _showToast(context, 'Preparing export…'),
              ),
              Divider(height: 16, color: const Color(0xFFFEE2E2)),
              _DangerRow(
                title: 'Delete Account Permanently',
                titleColor: _OceanColors.destructiveRed,
                subtitle: '⚠️ This action cannot be undone',
                actionLabel: 'Delete Account',
                actionBorderColor: _OceanColors.destructiveRed,
                actionForegroundColor: _OceanColors.destructiveRed,
                onTap: () => _showDeleteDialog(context),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _BreakdownRow extends StatelessWidget {
  final String label;
  final String value;
  const _BreakdownRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              color: _OceanColors.textSecondary,
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: _OceanColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _DangerRow extends StatelessWidget {
  final String title;
  final Color titleColor;
  final String subtitle;
  final String actionLabel;
  final Color actionBorderColor;
  final Color actionForegroundColor;
  final VoidCallback onTap;
  const _DangerRow({
    required this.title,
    required this.titleColor,
    required this.subtitle,
    required this.actionLabel,
    required this.actionBorderColor,
    required this.actionForegroundColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    color: titleColor,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: _OceanColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          OutlinedButton(
            onPressed: onTap,
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: actionBorderColor),
              foregroundColor: actionForegroundColor,
              minimumSize: const Size(80, 44),
            ),
            child: Text(actionLabel),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  DELETE DIALOG
// ─────────────────────────────────────────────────────────────────────────────
void _showDeleteDialog(BuildContext context) {
  final ctrl = TextEditingController();
  showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) {
        final confirmed = ctrl.text.trim() == 'DELETE';
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          title: const Text(
            'Delete Account',
            style: TextStyle(
              color: _OceanColors.destructiveRed,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'This action is permanent and cannot be undone. All your data will be permanently deleted.',
                style: TextStyle(
                  color: _OceanColors.textSecondary,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _OceanColors.destructiveLight,
                  border: Border.all(color: _OceanColors.destructiveRed),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: const [
                    Icon(
                      Icons.warning,
                      color: _OceanColors.destructiveRed,
                      size: 16,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'You will lose all datasets, trained models, reports, and account data.',
                        style: TextStyle(
                          color: _OceanColors.destructiveRed,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Type DELETE to confirm',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _OceanColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: ctrl,
                onChanged: (_) => setS(() {}),
                decoration: InputDecoration(
                  hintText: 'DELETE',
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(
                      color: _OceanColors.mutedBlueDarker,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(
                      color: _OceanColors.destructiveRed,
                      width: 2,
                    ),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text(
                'Cancel',
                style: TextStyle(color: _OceanColors.textSecondary),
              ),
            ),
            Semantics(
              enabled: confirmed,
              child: ElevatedButton(
                onPressed: confirmed
                    ? () {
                        Navigator.pop(ctx);
                        _showToast(
                          context,
                          'Account deletion is not available in prototype mode',
                        );
                      }
                    : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _OceanColors.destructiveRed,
                  disabledBackgroundColor: _OceanColors.destructiveRed
                      .withOpacity(0.4),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: const Text('Delete Permanently'),
              ),
            ),
          ],
        );
      },
    ),
  );
}

// ─────────────────────────────────────────────────────────────────────────────
//  SHARED / REUSABLE WIDGETS
// ─────────────────────────────────────────────────────────────────────────────

/// Ocean-styled card with icon + title header
class _OceanCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget child;
  const _OceanCard({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _OceanColors.surfaceWhite,
        border: Border.all(color: _OceanColors.mutedBlueDarker),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: _OceanColors.textPrimary),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: _OceanColors.textPrimary,
                ),
              ),
            ],
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(
              subtitle!,
              style: const TextStyle(
                fontSize: 13,
                color: _OceanColors.textSecondary,
              ),
            ),
          ],
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

/// Ocean badge pill
class _OceanBadge extends StatelessWidget {
  final String label;
  const _OceanBadge({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: _OceanColors.mutedBlue,
        border: Border.all(color: _OceanColors.mutedBlueDarker),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: const TextStyle(color: _OceanColors.primaryBlue, fontSize: 13),
      ),
    );
  }
}

/// Meta chip: icon + label (+ optional trailing widget)
class _MetaChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Widget? trailing;
  const _MetaChip({required this.icon, required this.label, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: _OceanColors.textSecondary),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            color: _OceanColors.textSecondary,
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 4), trailing!],
      ],
    );
  }
}

/// Sub-section title inside a card
class _SubSectionTitle extends StatelessWidget {
  final String text;
  const _SubSectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontWeight: FontWeight.w600,
        color: _OceanColors.textPrimary,
      ),
    );
  }
}

/// Ocean-styled text form field
class _OceanFormField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final String? placeholder;
  final TextInputType? keyboardType;
  const _OceanFormField({
    required this.label,
    required this.controller,
    this.placeholder,
    this.keyboardType,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 12,
            color: _OceanColors.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          maxLines: 1,
          decoration: InputDecoration(
            hintText: placeholder,
            isDense: true,
            contentPadding: const EdgeInsets.all(12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: _OceanColors.mutedBlueDarker),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: _OceanColors.mutedBlueDarker),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(
                color: _OceanColors.primaryBlue,
                width: 2,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Ocean switch row
class _OceanSwitchRow extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  const _OceanSwitchRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(child: _RowLabel(title, subtitle)),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: _OceanColors.primaryBlue,
          ),
        ],
      ),
    );
  }
}

class _RowLabel extends StatelessWidget {
  final String title;
  final String subtitle;
  const _RowLabel(this.title, this.subtitle);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.w500,
            color: _OceanColors.textPrimary,
          ),
        ),
        if (subtitle.isNotEmpty)
          Text(
            subtitle,
            style: const TextStyle(
              fontSize: 12,
              color: _OceanColors.textSecondary,
            ),
          ),
      ],
    );
  }
}

/// Generic ocean-styled dropdown
class _OceanDropdown<T> extends StatelessWidget {
  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;
  const _OceanDropdown({
    required this.value,
    required this.items,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<T>(
      initialValue: value,
      items: items,
      onChanged: onChanged,
      decoration: InputDecoration(
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 10,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: _OceanColors.mutedBlueDarker),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: _OceanColors.mutedBlueDarker),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(
            color: _OceanColors.primaryBlue,
            width: 2,
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  HELPERS
// ─────────────────────────────────────────────────────────────────────────────
void _showToast(BuildContext context, String msg) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(msg, style: const TextStyle(fontSize: 13)),
      backgroundColor: _OceanColors.primaryBlue,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      duration: const Duration(seconds: 2),
    ),
  );
}
