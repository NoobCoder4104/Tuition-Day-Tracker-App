import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const MyApp());
}

/* ================================================================
1. DATA MODEL: Tuition
================================================================
Handles the storage and business logic for each tuition.
*/

class Tuition {
  String name;
  Set<DateTime> dates; // Stores unique dates (normalized to midnight)

  Tuition({required this.name, Set<DateTime>? dates}) : dates = dates ?? {};

  // Business Logic: Derived Metrics
  int get totalDays => dates.length;
  int get stars => totalDays ~/ 12; // Integer division: 25 ~/ 12 = 2
  int get progress => totalDays % 12; // Modulo: 25 % 12 = 1

  // Color Logic: Determines if a date should be Red or Green
  Color getIconColor(DateTime date) {
    // 1. Normalize the incoming date
    final target = DateTime(date.year, date.month, date.day);

    // 2. Sort all attended dates chronologically using standard inline sorting
    List<DateTime> sortedDates = dates.toList();
    sortedDates.sort((a, b) => a.compareTo(b));

    // 3. Find where this specific date sits in history
    int index = sortedDates.indexOf(target);

    // 4. Calculate how many days are "Locked" in completed stars
    int lockedDaysCount = stars * 12;

    // 5. If the index is less than locked count, it's an old "Red" day.
    // Otherwise, it's a new "Green" day.
    return index < lockedDaysCount ? Colors.red : Colors.green;
  }

  // Serialization for Storage
  Map<String, dynamic> toJson() => {
    'name': name,
    'dates': dates.map((d) => d.toIso8601String()).toList(),
  };

  static Tuition fromJson(Map<String, dynamic> json) {
    return Tuition(
      name: json['name'],
      dates: (json['dates'] as List).map((e) => DateTime.parse(e)).toSet(),
    );
  }

  // Toggle Logic: Normalizes time to midnight so "contains" works perfectly
  void toggle(DateTime date) {
    final d = DateTime(date.year, date.month, date.day);
    if (dates.contains(d)) {
      dates.remove(d);
    } else {
      dates.add(d);
    }
  }
}

/* ================================================================
2. ROOT APP
================================================================
*/

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  bool isDarkMode = false;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Tuition Tracker',
      theme: isDarkMode ? ThemeData.dark() : ThemeData.light(),
      home: HomePage(
        isDarkMode: isDarkMode,
        toggleTheme: () => setState(() => isDarkMode = !isDarkMode),
      ),
    );
  }
}

/* ================================================================
3. HOME PAGE (Dashboard & Navigation)
================================================================
*/

class HomePage extends StatefulWidget {
  final bool isDarkMode;
  final VoidCallback toggleTheme;
  const HomePage({
    super.key,
    required this.isDarkMode,
    required this.toggleTheme,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _currentIndex = 0;
  List<Tuition> tuitions = [];
  final nameController = TextEditingController();
  final notesController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  // --- Storage Implementation ---

  Future<void> _saveData() async {
    final prefs = await SharedPreferences.getInstance();
    final data = tuitions.map((t) => t.toJson()).toList();
    await prefs.setString('tuition_data', jsonEncode(data));
    await prefs.setString('user_notes', notesController.text);
  }

  Future<void> _loadData() async {
    final prefs = await SharedPreferences.getInstance();
    final data = prefs.getString('tuition_data');
    final savedNotes = prefs.getString('user_notes');

    if (data != null) {
      final List decoded = jsonDecode(data);
      setState(() {
        tuitions = decoded.map((e) => Tuition.fromJson(e)).toList();
        notesController.text = savedNotes ?? "";
      });
    }
  }

  // --- Helper Methods ---

  void _addTuition() {
    if (nameController.text.trim().isEmpty) return;
    setState(() {
      tuitions.add(Tuition(name: nameController.text.trim()));
      nameController.clear();
      _currentIndex = 0; // Go back to dashboard
    });
    _saveData();
  }

  // Shows Edit and Delete choices on Long Press
  void _showOptionsBottomSheet(int index) {
    final tuition = tuitions[index];

    showModalBottomSheet(
      context: context,
      builder: (context) {
        return SafeArea(
          child: Wrap(
            children: [
              ListTile(
                title: Text(
                  tuition.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                dense: true,
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.edit, color: Colors.blue),
                title: const Text('Rename Tuition'),
                onTap: () {
                  Navigator.pop(context);
                  _showEditDialog(index);
                },
              ),
              ListTile(
                leading: const Icon(Icons.delete, color: Colors.red),
                title: const Text('Delete Tuition'),
                onTap: () {
                  Navigator.pop(context);
                  _showDeleteConfirmDialog(index);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  // Dialog for Renaming a Tuition
  void _showEditDialog(int index) {
    final editController = TextEditingController(text: tuitions[index].name);

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text("Rename Tuition"),
          content: TextField(
            controller: editController,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              labelText: "New Name",
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Cancel"),
            ),
            TextButton(
              onPressed: () {
                if (editController.text.trim().isNotEmpty) {
                  setState(() {
                    tuitions[index].name = editController.text.trim();
                  });
                  _saveData();
                }
                Navigator.pop(context);
              },
              child: const Text("Save"),
            ),
          ],
        );
      },
    );
  }

  // Dialog for Confirming Deletion
  void _showDeleteConfirmDialog(int index) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text("Delete Tuition?"),
          content: Text(
            "Are you sure you want to delete \"${tuitions[index].name}\"? This action will erase all its attendance records permanently.",
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Cancel"),
            ),
            TextButton(
              onPressed: () {
                setState(() {
                  tuitions.removeAt(index);
                });
                _saveData();
                Navigator.pop(context);
              },
              child: const Text("Delete", style: TextStyle(color: Colors.red)),
            ),
          ],
        );
      },
    );
  }

  int get totalStars => tuitions.fold(0, (sum, item) => sum + item.stars);
  int get totalDays => tuitions.fold(0, (sum, item) => sum + item.totalDays);

  // --- UI Components ---

  @override
  Widget build(BuildContext context) {
    final pages = [
      _buildDashboard(),
      _buildAddTuitionPage(),
      _buildEarningsPage(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text("Tuition Tracker"),
        actions: [
          IconButton(
            icon: Icon(widget.isDarkMode ? Icons.light_mode : Icons.dark_mode),
            onPressed: widget.toggleTheme,
          ),
        ],
      ),
      body: pages[_currentIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (val) => setState(() => _currentIndex = val),
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.dashboard),
            label: "Dashboard",
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.add_circle_outline),
            label: "Add",
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.account_balance_wallet),
            label: "Summary",
          ),
        ],
      ),
    );
  }

  Widget _buildDashboard() {
    return Column(
      children: [
        _buildTopStats(),
        Expanded(
          child: tuitions.isEmpty
              ? const Center(child: Text("No tuitions added yet."))
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  itemCount: tuitions.length,
                  itemBuilder: (context, i) {
                    final t = tuitions[i];
                    return Card(
                      elevation: 2,
                      margin: const EdgeInsets.symmetric(vertical: 6),
                      child: ListTile(
                        title: Text(
                          t.name,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(
                          "Days: ${t.totalDays} | ⭐ ${t.stars} (Next: ${t.progress}/12)",
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () async {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => CalendarPage(tuition: t),
                            ),
                          );
                          _saveData();
                          setState(() {}); // Refresh stats
                        },
                        onLongPress: () => _showOptionsBottomSheet(
                          i,
                        ), // Triggers the bottom menu options
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildTopStats() {
    return Container(
      padding: const EdgeInsets.all(20),
      margin: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Theme.of(context).primaryColor.withOpacity(0.1),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _statItem("Tuitions", "${tuitions.length}"),
          _statItem("Total Days", "$totalDays"),
          _statItem("Total Stars", "⭐ $totalStars"),
        ],
      ),
    );
  }

  Widget _statItem(String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
      ],
    );
  }

  Widget _buildAddTuitionPage() {
    return Padding(
      padding: const EdgeInsets.all(20.0),
      child: Column(
        children: [
          TextField(
            controller: nameController,
            decoration: const InputDecoration(
              labelText: "Tuition Name",
              hintText: "e.g. Kotowali Tuition",
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: _addTuition,
              child: const Text("Create Tuition"),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEarningsPage() {
    return Padding(
      padding: const EdgeInsets.all(20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Financial Notes",
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: TextField(
              controller: notesController,
              maxLines: 10,
              onChanged: (val) => _saveData(),
              decoration: const InputDecoration(
                hintText: "Write your payment details or notes here...",
                border: OutlineInputBorder(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/* ================================================================
4. CALENDAR PAGE (The Core Visual Logic)
================================================================
*/

class CalendarPage extends StatefulWidget {
  final Tuition tuition;
  const CalendarPage({super.key, required this.tuition});

  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  DateTime _viewDate = DateTime.now();

  @override
  Widget build(BuildContext context) {
    final daysInMonth = DateUtils.getDaysInMonth(
      _viewDate.year,
      _viewDate.month,
    );
    final monthName = _getMonthName(_viewDate.month);

    return Scaffold(
      appBar: AppBar(title: Text(widget.tuition.name), centerTitle: true),
      body: Column(
        children: [
          // Month Selector
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => setState(
                    () => _viewDate = DateTime(
                      _viewDate.year,
                      _viewDate.month - 1,
                    ),
                  ),
                ),
                Text(
                  "$monthName ${_viewDate.year}",
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right),
                  onPressed: () => setState(
                    () => _viewDate = DateTime(
                      _viewDate.year,
                      _viewDate.month + 1,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Weekly Labels
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: ["S", "M", "T", "W", "T", "F", "S"]
                .map(
                  (e) => SizedBox(
                    width: 40,
                    child: Center(
                      child: Text(
                        e,
                        style: const TextStyle(color: Colors.grey),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),

          const Divider(),

          // Calendar Grid
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.all(10),
              itemCount: daysInMonth,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
              ),
              itemBuilder: (context, index) {
                final day = index + 1;
                final date = DateTime(_viewDate.year, _viewDate.month, day);
                final isSelected = widget.tuition.dates.contains(date);

                // Fetch dynamic color based on the 12-day milestone logic
                final iconColor = isSelected
                    ? widget.tuition.getIconColor(date)
                    : null;

                return GestureDetector(
                  onTap: () => setState(() => widget.tuition.toggle(date)),
                  child: Container(
                    decoration: BoxDecoration(
                      color: iconColor?.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isSelected
                            ? iconColor!
                            : Colors.grey.withOpacity(0.3),
                        width: isSelected ? 2 : 1,
                      ),
                    ),
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            "$day",
                            style: TextStyle(
                              fontWeight: isSelected
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                              fontSize: 16,
                            ),
                          ),
                          if (isSelected)
                            Icon(
                              Icons.check_circle,
                              size: 16,
                              color: iconColor,
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          // Bottom Summary
          Container(
            padding: const EdgeInsets.all(20),
            width: double.infinity,
            color: Colors.grey.withOpacity(0.1),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _miniStat("Total", "${widget.tuition.totalDays}"),
                _miniStat("Stars", "⭐ ${widget.tuition.stars}"),
                _miniStat("Current Cycle", "${widget.tuition.progress}/12"),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniStat(String label, String val) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(val, style: const TextStyle(fontWeight: FontWeight.bold)),
        Text(label, style: const TextStyle(fontSize: 10, color: Colors.grey)),
      ],
    );
  }

  String _getMonthName(int month) {
    const names = [
      "",
      "Jan",
      "Feb",
      "Mar",
      "Apr",
      "May",
      "Jun",
      "Jul",
      "Aug",
      "Sep",
      "Oct",
      "Nov",
      "Dec",
    ];
    return names[month];
  }
}
