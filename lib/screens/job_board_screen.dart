import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import '../services/firebase_service.dart';
import '../widgets/job_card.dart';
import 'post_job_screen.dart';
import '../theme/app_theme.dart';
import '../config/app_config.dart';
import '../models/user_profile.dart';

class JobBoardScreen extends StatefulWidget {
  final String language;
  const JobBoardScreen({super.key, required this.language});

  @override
  State<JobBoardScreen> createState() => _JobBoardScreenState();
}

class _JobBoardScreenState extends State<JobBoardScreen> {
  FirebaseService? _firebaseService;
  final List<JobModel> _localJobs = [];
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  UserRole _userRole = UserRole.farmer;

  @override
  void initState() {
    super.initState();
    if (AppConfig.enableFirebaseJobs) {
      _firebaseService = FirebaseService();
    }
    _searchController.addListener(() {
      setState(() {
        _searchQuery = _searchController.text.toLowerCase();
      });
    });
    _loadUserRole();
  }

  Future<void> _loadUserRole() async {
    final role = await FirebaseService.getCurrentUserRole();
    if (mounted) {
      setState(() {
        _userRole = role;
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Widget _buildJobListView(List<JobModel> jobs) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
      children: [
        Card(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          elevation: 2,
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Jobs dashboard',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.natureGreen,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${jobs.length} active job(s) listed',
                  style: const TextStyle(
                    fontSize: 14,
                    color: Colors.grey,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4.0),
          child: TextField(
            controller: _searchController,
            decoration: InputDecoration(
              hintText: 'Search jobs, locations...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchController.clear();
                      },
                    )
                  : null,
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              contentPadding: const EdgeInsets.symmetric(vertical: 0),
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (jobs.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24.0),
            child: Text(
              'No jobs match your search.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey),
            ),
          ),
        ...jobs.map((job) => JobCard(job: job, language: widget.language)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('CropXpert Job Drive'),
        actions: [
          if (_userRole == UserRole.farmer || _userRole == UserRole.expert)
            IconButton(
              icon: const Icon(Icons.add),
              tooltip: 'Post a Job',
              onPressed: _openPostJob,
            ),
        ],
      ),
      body: !AppConfig.enableFirebaseJobs
          ? _buildLocalJobsBody()
          : StreamBuilder<List<JobModel>>(
        stream: (_firebaseService ?? FirebaseService()).getJobsStream(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(color: AppTheme.natureGreen),
            );
          }

          final jobs = snapshot.data ?? [];

          final filteredJobs = jobs.where((job) {
            if (_searchQuery.isEmpty) return true;
            return job.position.toLowerCase().contains(_searchQuery) ||
                   job.location.toLowerCase().contains(_searchQuery) ||
                   job.description.toLowerCase().contains(_searchQuery);
          }).toList();

          if (jobs.isEmpty) {
            return const Center(
              child: Text('No jobs available at the moment.'),
            );
          }

          return _buildJobListView(filteredJobs);
        },
      ),
      floatingActionButton: (_userRole == UserRole.farmer || _userRole == UserRole.expert)
          ? FloatingActionButton(
              onPressed: _openPostJob,
              child: const Icon(Icons.add),
            )
          : null,
    );
  }

  Widget _buildLocalJobsBody() {
    if (_localJobs.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24.0),
          child: Text(
            'No jobs added yet.\n\nUse the + button to add a job for this session.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final jobs = _localJobs.where((job) {
      if (_searchQuery.isEmpty) return true;
      return job.position.toLowerCase().contains(_searchQuery) ||
             job.location.toLowerCase().contains(_searchQuery) ||
             job.description.toLowerCase().contains(_searchQuery);
    }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
      children: [
        Card(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          elevation: 2,
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Jobs dashboard',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.natureGreen,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${jobs.length} active job(s) listed (local to this device).',
                  style: const TextStyle(
                    fontSize: 14,
                    color: Colors.grey,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        ...jobs.map((job) => JobCard(job: job, language: widget.language)),
      ],
    );
  }

  Future<void> _openPostJob() async {
    final result = await Navigator.push<JobModel>(
      context,
      MaterialPageRoute(builder: (_) => PostJobScreen(language: widget.language)),
    );

    if (!mounted) return;

    if (!AppConfig.enableFirebaseJobs && result != null) {
      setState(() {
        _localJobs.add(result);
      });
    }
  }
}
