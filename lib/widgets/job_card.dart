import 'package:flutter/material.dart';
import 'dart:io';
import '../screens/post_job_screen.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/firebase_service.dart';
import '../theme/app_theme.dart';
import '../services/translation_service.dart';

class JobCard extends StatelessWidget {
  final JobModel job;
  final String language;

  const JobCard({super.key, required this.job, required this.language});

  Future<void> _makePhoneCall(String phoneNumber) async {
    final Uri launchUri = Uri(scheme: 'tel', path: phoneNumber);
    if (await canLaunchUrl(launchUri)) {
      await launchUrl(launchUri);
    } else {
      print('Could not launch caller for $phoneNumber');
    }
  }

  Widget _buildPlaceholder() {
    return Container(
      height: 150,
      width: double.infinity,
      color: Colors.grey[200],
      child: const Icon(Icons.image_outlined, color: Colors.grey, size: 40),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (job.imageUrl != null && job.imageUrl!.isNotEmpty)
            ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(16),
              ),
              child: job.imageUrl!.startsWith('http')
                  ? Image.network(
                      job.imageUrl!,
                      height: 150,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => _buildPlaceholder(),
                    )
                  : Image.file(
                      File(job.imageUrl!),
                      height: 150,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => _buildPlaceholder(),
                    ),
            )
          else
            _buildPlaceholder(),
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            job.position,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.natureGreen,
                            ),
                          ),
                          if (RegExp(r'^\d+$').hasMatch(job.id))
                            Text(
                              TranslationService.translate(
                                'local_tag',
                                language,
                              ),
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.orange,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                        ],
                      ),
                    ),
                    Text(
                      '₹${job.dailyWage.toStringAsFixed(0)}${TranslationService.translate('per_day', language)}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.skyBlue,
                      ),
                    ),
                    if (job.uploaderId == FirebaseService.currentUserId)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(
                              Icons.edit_outlined,
                              color: Colors.blue,
                            ),
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => PostJobScreen(
                                  language: language,
                                  editingJob: job,
                                ),
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.delete_outline,
                              color: Colors.redAccent,
                            ),
                            onPressed: () =>
                                FirebaseService().deleteJob(job.id),
                          ),
                        ],
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Icons.location_on, size: 16, color: Colors.grey),
                    const SizedBox(width: 4),
                    Text(
                      job.location,
                      style: const TextStyle(color: Colors.grey, fontSize: 14),
                    ),
                  ],
                ),
                if (job.description.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    job.description,
                    style: const TextStyle(color: Colors.black87, fontSize: 14),
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _makePhoneCall(job.phoneNumber),
                        icon: const Icon(Icons.call),
                        label: Text(
                          TranslationService.translate('call_direct', language),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.skyBlue,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (job.uploaderId != FirebaseService.currentUserId)
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () async {
                            try {
                              await FirebaseService().applyForJob(job.id);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Applied successfully!')),
                                );
                              }
                            } catch (e) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(e.toString())),
                                );
                              }
                            }
                          },
                          icon: const Icon(Icons.check_circle_outline),
                          label: Text(job.applicants.contains(FirebaseService.currentUserId) ? 'Applied' : 'Apply'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: job.applicants.contains(FirebaseService.currentUserId) ? Colors.grey : AppTheme.natureGreen,
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ),
                    if (job.uploaderId == FirebaseService.currentUserId)
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('${job.applicants.length} applicant(s).')),
                              );
                            }
                          },
                          icon: const Icon(Icons.people),
                          label: Text('Applicants (${job.applicants.length})'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.orange,
                            foregroundColor: Colors.white,
                          ),
                        ),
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
}
