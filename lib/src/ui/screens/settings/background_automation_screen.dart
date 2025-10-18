import 'package:flutter/material.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import '../../../services/background_service.dart';
import '../../../services/permission_service.dart';

/// Screen to manage background automation settings
class BackgroundAutomationScreen extends StatefulWidget {
  const BackgroundAutomationScreen({Key? key}) : super(key: key);

  @override
  State<BackgroundAutomationScreen> createState() =>
      _BackgroundAutomationScreenState();
}

class _BackgroundAutomationScreenState
    extends State<BackgroundAutomationScreen> {
  bool _isServiceRunning = false;
  bool _isLoading = true;
  Map<String, bool> _permissions = {};
  int _pendingTransactionsCount = 0;

  @override
  void initState() {
    super.initState();
    _loadStatus();
    _listenToServiceUpdates();
  }

  Future<void> _loadStatus() async {
    setState(() => _isLoading = true);

    try {
      final serviceRunning =
          await BackgroundTransactionService.isServiceRunning();
      final permissions = await PermissionService.getPermissionStatus();
      final pendingTransactions =
          await BackgroundTransactionService.getPendingTransactions();

      setState(() {
        _isServiceRunning = serviceRunning;
        _permissions = permissions;
        _pendingTransactionsCount = pendingTransactions.length;
        _isLoading = false;
      });
    } catch (e) {
      print('Error loading status: $e');
      setState(() => _isLoading = false);
    }
  }

  void _listenToServiceUpdates() {
    FlutterBackgroundService().on('update').listen((event) {
      if (event?['action'] == 'new_transaction') {
        setState(() {
          _pendingTransactionsCount++;
        });
      }
    });
  }

  Future<void> _requestPermissions() async {
    final granted = await PermissionService.requestAllPermissions(context);

    if (granted) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('All permissions granted!'),
            backgroundColor: Colors.green,
          ),
        );
      }
      await _loadStatus();
    }
  }

  Future<void> _startService() async {
    final allPermissions = await PermissionService.checkAllPermissions();

    if (!allPermissions) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please grant all permissions first'),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    try {
      await BackgroundTransactionService.initialize();
      await _loadStatus();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Background service started'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to start service: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _stopService() async {
    try {
      await BackgroundTransactionService.stopService();
      await Future.delayed(const Duration(seconds: 1));
      await _loadStatus();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Background service stopped'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to stop service: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _viewPendingTransactions() async {
    final transactions =
        await BackgroundTransactionService.getPendingTransactions();

    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        maxChildSize: 0.9,
        minChildSize: 0.5,
        expand: false,
        builder: (context, scrollController) => Container(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              const Text(
                'Pending Transactions',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: transactions.isEmpty
                    ? const Center(
                        child: Text('No pending transactions'),
                      )
                    : ListView.builder(
                        controller: scrollController,
                        itemCount: transactions.length,
                        itemBuilder: (context, index) {
                          final txn = transactions[index];
                          return Card(
                            child: ListTile(
                              leading: Icon(
                                txn['type'] == 'credit'
                                    ? Icons.arrow_downward
                                    : Icons.arrow_upward,
                                color: txn['type'] == 'credit'
                                    ? Colors.green
                                    : Colors.red,
                              ),
                              title: Text(
                                '₹${txn['amount']?.toStringAsFixed(2) ?? '0.00'}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              subtitle: Text(
                                '${txn['source']} • ${txn['type']}',
                              ),
                              trailing: Text(
                                _formatTimestamp(txn['timestamp']),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatTimestamp(dynamic timestamp) {
    try {
      if (timestamp is int) {
        final date = DateTime.fromMillisecondsSinceEpoch(timestamp);
        return '${date.hour}:${date.minute.toString().padLeft(2, '0')}';
      }
      return '';
    } catch (e) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Background Automation',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadStatus,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // Service Status Card
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                _isServiceRunning
                                    ? Icons.check_circle
                                    : Icons.cancel,
                                color: _isServiceRunning
                                    ? Colors.green
                                    : Colors.grey,
                                size: 32,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _isServiceRunning
                                          ? 'Service Running'
                                          : 'Service Stopped',
                                      style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      _isServiceRunning
                                          ? 'Monitoring SMS & notifications'
                                          : 'Start service to enable monitoring',
                                      style: TextStyle(
                                        color: Colors.grey[600],
                                        fontSize: 14,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Switch(
                                value: _isServiceRunning,
                                onChanged: (value) {
                                  if (value) {
                                    _startService();
                                  } else {
                                    _stopService();
                                  }
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Permissions Section
                  const Text(
                    'Permissions',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _buildPermissionTile(
                    icon: Icons.sms,
                    title: 'SMS Access',
                    subtitle: 'Read banking SMS for transactions',
                    granted: _permissions['sms'] ?? false,
                  ),
                  _buildPermissionTile(
                    icon: Icons.notifications,
                    title: 'Notifications',
                    subtitle: 'Show notification on transaction',
                    granted: _permissions['notification'] ?? false,
                  ),
                  _buildPermissionTile(
                    icon: Icons.notifications_active,
                    title: 'Notification Listener',
                    subtitle: 'Monitor UPI app notifications (REQUIRED)',
                    granted: _permissions['notificationListener'] ?? false,
                    isImportant: true,
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: _requestPermissions,
                    icon: const Icon(Icons.security),
                    label: const Text('Grant Permissions'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Statistics Section
                  const Text(
                    'Statistics',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.pending_actions),
                      title: const Text('Pending Transactions'),
                      subtitle: const Text('Waiting to be processed'),
                      trailing: Chip(
                        label: Text('$_pendingTransactionsCount'),
                        backgroundColor: _pendingTransactionsCount > 0
                            ? Colors.orange[100]
                            : Colors.grey[200],
                      ),
                      onTap: _viewPendingTransactions,
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Information Section
                  Card(
                    color: Colors.blue[50],
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: const [
                              Icon(Icons.info_outline, color: Colors.blue),
                              SizedBox(width: 8),
                              Text(
                                'How it works',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.blue,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            '• Automatically detects transactions from banking SMS\n'
                            '• Monitors UPI app notifications (PhonePe, GPay, etc.)\n'
                            '• Runs 24/7 in the background\n'
                            '• All data stays on your device\n'
                            '• Minimal battery usage',
                            style: TextStyle(
                              color: Colors.blue[900],
                              height: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildPermissionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool granted,
    bool isImportant = false,
  }) {
    return Card(
      color: isImportant && !granted ? Colors.orange[50] : null,
      child: ListTile(
        leading: Icon(
          icon,
          color: granted ? Colors.green : (isImportant ? Colors.orange : Colors.grey),
        ),
        title: Text(
          title,
          style: TextStyle(
            fontWeight: isImportant && !granted ? FontWeight.bold : null,
          ),
        ),
        subtitle: Text(subtitle),
        trailing: Icon(
          granted ? Icons.check_circle : Icons.cancel,
          color: granted ? Colors.green : (isImportant ? Colors.orange : Colors.grey),
        ),
      ),
    );
  }
}
