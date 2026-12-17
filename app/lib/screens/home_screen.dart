import 'package:material_ui/material_ui.dart';

import 'today_screen.dart';
import 'week_screen.dart';
import 'workouts_screen.dart';

// The tabs at the bottom of the app.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: switch (_tab) {
        0 => const TodayScreen(),
        1 => const WeekScreen(),
        _ => const WorkoutsScreen(),
      },
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (tab) => setState(() => _tab = tab),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.today), label: 'Hoje'),
          NavigationDestination(icon: Icon(Icons.view_week), label: 'Semana'),
          NavigationDestination(
            icon: Icon(Icons.fitness_center),
            label: 'Treinos',
          ),
        ],
      ),
    );
  }
}
