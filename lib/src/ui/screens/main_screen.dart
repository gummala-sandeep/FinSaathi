import 'package:finsaathi/src/ui/screens/transactions/add_edit_transaction_screen_with_ocr.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';
import 'dashboard/dashboard_screen.dart';
import 'transactions/transaction_list_screen.dart';
import 'profile/profile_screen.dart';
import 'settings/settings_screen.dart';
import '../../providers/auth_provider.dart' as app_auth;

/// Main screen with sidebar navigation drawer.
/// 
/// This screen serves as the container for the main app with:
/// - Dashboard (Home)
/// - Transactions
/// - Profile
/// - Logout
/// 
/// Users navigate using the sidebar drawer.
class MainScreen extends StatefulWidget {
  const MainScreen({Key? key}) : super(key: key);

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _currentIndex = 0;

  // List of screens to display
  final List<Widget> _screens = const [
    DashboardScreen(),
    TransactionListScreen(),
  ];

  // Navigate to a specific screen
  void _navigateToScreen(int index) {
    setState(() {
      _currentIndex = index;
    });
    Navigator.of(context).pop(); // Close drawer
  }

  // Navigate to add transaction screen
  void _navigateToAddTransaction() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => const AddEditTransactionScreen(),
      ),
    );
  }

  // Navigate to profile screen
  void _navigateToProfile() {
    Navigator.of(context).pop(); // Close drawer
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => const ProfileScreen(),
      ),
    );
  }

  // Navigate to settings screen
  void _navigateToSettings() {
    Navigator.of(context).pop(); // Close drawer
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => const SettingsScreen(),
      ),
    );
  }

  // Handle logout
  void _handleLogout() {
    Navigator.of(context).pop(); // Close drawer
    
    showDialog(
      context: context,
      builder: (context) {
        bool isLoggingOut = false;
        
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: const Text('Logout'),
              content: const Text('Are you sure you want to logout?'),
              actions: [
                TextButton(
                  onPressed: isLoggingOut ? null : () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: isLoggingOut
                      ? null
                      : () async {
                          setState(() {
                            isLoggingOut = true;
                          });
                          
                          // Perform logout
                          try {
                            await context.read<app_auth.AuthProvider>().signOut();
                            // Close dialog before navigation
                            if (context.mounted) {
                              Navigator.of(context).pop();
                            }
                            // Navigation will be handled automatically by AuthWrapper
                            // which listens to Firebase auth state changes
                          } catch (e) {
                            setState(() {
                              isLoggingOut = false;
                            });
                            
                            // Show error if logout fails
                            if (context.mounted) {
                              Navigator.of(context).pop(); // Close dialog
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Logout failed: ${e.toString()}'),
                                  backgroundColor: Colors.red,
                                ),
                              );
                            }
                          }
                        },
                  style: TextButton.styleFrom(foregroundColor: Colors.red),
                  child: isLoggingOut
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.red),
                          ),
                        )
                      : const Text('Logout'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    
    return Scaffold(
      drawer: Drawer(
        child: Column(
          children: [
            // Drawer Header
            UserAccountsDrawerHeader(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Theme.of(context).primaryColor,
                    Theme.of(context).primaryColor.withOpacity(0.8),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              currentAccountPicture: CircleAvatar(
                backgroundColor: Colors.white,
                child: Icon(
                  Icons.person,
                  size: 40,
                  color: Theme.of(context).primaryColor,
                ),
              ),
              accountName: Text(
                user?.displayName ?? 'FinSaathi User',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              accountEmail: Text(
                user?.email ?? 'user@example.com',
                style: const TextStyle(fontSize: 14),
              ),
            ),

            // Navigation Items
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  // Home / Dashboard
                  ListTile(
                    leading: Icon(
                      _currentIndex == 0 ? Icons.home : Icons.home_outlined,
                      color: _currentIndex == 0 
                          ? Theme.of(context).primaryColor 
                          : Colors.grey[700],
                    ),
                    title: Text(
                      'Home',
                      style: TextStyle(
                        fontWeight: _currentIndex == 0 
                            ? FontWeight.w600 
                            : FontWeight.normal,
                        color: _currentIndex == 0 
                            ? Theme.of(context).primaryColor 
                            : Colors.grey[800],
                      ),
                    ),
                    selected: _currentIndex == 0,
                    selectedTileColor: Theme.of(context).primaryColor.withOpacity(0.1),
                    onTap: () => _navigateToScreen(0),
                  ),

                  // Transactions
                  ListTile(
                    leading: Icon(
                      _currentIndex == 1 
                          ? Icons.receipt_long 
                          : Icons.receipt_long_outlined,
                      color: _currentIndex == 1 
                          ? Theme.of(context).primaryColor 
                          : Colors.grey[700],
                    ),
                    title: Text(
                      'Transactions',
                      style: TextStyle(
                        fontWeight: _currentIndex == 1 
                            ? FontWeight.w600 
                            : FontWeight.normal,
                        color: _currentIndex == 1 
                            ? Theme.of(context).primaryColor 
                            : Colors.grey[800],
                      ),
                    ),
                    selected: _currentIndex == 1,
                    selectedTileColor: Theme.of(context).primaryColor.withOpacity(0.1),
                    onTap: () => _navigateToScreen(1),
                  ),

                  const Divider(),

                  // Profile
                  ListTile(
                    leading: Icon(Icons.person_outline, color: Colors.grey[700]),
                    title: Text(
                      'Profile',
                      style: TextStyle(color: Colors.grey[800]),
                    ),
                    onTap: _navigateToProfile,
                  ),

                  // Settings
                  ListTile(
                    leading: Icon(Icons.settings_outlined, color: Colors.grey[700]),
                    title: Text(
                      'Settings',
                      style: TextStyle(color: Colors.grey[800]),
                    ),
                    onTap: _navigateToSettings,
                  ),
                ],
              ),
            ),

            // Logout at bottom
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.logout, color: Colors.red),
              title: const Text(
                'Logout',
                style: TextStyle(
                  color: Colors.red,
                  fontWeight: FontWeight.w500,
                ),
              ),
              onTap: _handleLogout,
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
      appBar: AppBar(
        title: Text(
          _currentIndex == 0 ? 'Home' : 'Transactions',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: IndexedStack(
        index: _currentIndex,
        children: _screens,
      ),
      floatingActionButton: _currentIndex == 1
          ? FloatingActionButton.extended(
              onPressed: _navigateToAddTransaction,
              icon: const Icon(Icons.add),
              label: const Text('Add Transaction'),
            )
          : null,
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        type: BottomNavigationBarType.fixed,
        selectedItemColor: Theme.of(context).primaryColor,
        unselectedItemColor: Colors.grey,
        selectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600),
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.receipt_long_outlined),
            activeIcon: Icon(Icons.receipt_long),
            label: 'Transactions',
          ),
        ],
      ),
    );
  }
}
