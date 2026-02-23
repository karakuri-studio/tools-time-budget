import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';

void main() {
  runApp(const TimeBudgetApp());
}

// ==========================================
// データモデル
// ==========================================
class TimeCategory {
  String id;
  String name;
  bool isWaste;
  bool isInvestment;
  int colorValue;
  double weekdayHours;
  double holidayHours;

  TimeCategory({
    required this.id,
    required this.name,
    this.isWaste = false,
    this.isInvestment = false,
    required this.colorValue,
    this.weekdayHours = 0.0,
    this.holidayHours = 0.0,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'isWaste': isWaste,
    'isInvestment': isInvestment,
    'colorValue': colorValue,
    'weekdayHours': weekdayHours,
    'holidayHours': holidayHours,
  };

  factory TimeCategory.fromJson(Map<String, dynamic> json) => TimeCategory(
    id: json['id'],
    name: json['name'],
    isWaste: json['isWaste'] ?? false,
    isInvestment: json['isInvestment'] ?? false,
    colorValue: json['colorValue'],
    weekdayHours: (json['weekdayHours'] as num).toDouble(),
    holidayHours: (json['holidayHours'] as num).toDouble(),
  );
}

// ==========================================
// メインアプリケーション
// ==========================================
class TimeBudgetApp extends StatelessWidget {
  const TimeBudgetApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Time Budget',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF121212),
        fontFamily: 'Courier', // エンジニアライクなフォント
        useMaterial3: true,
        colorSchemeSeed: Colors.blueAccent,
      ),
      home: const TimeBudgetScreen(),
    );
  }
}

// ==========================================
// メイン画面
// ==========================================
class TimeBudgetScreen extends StatefulWidget {
  const TimeBudgetScreen({super.key});

  @override
  State<TimeBudgetScreen> createState() => _TimeBudgetScreenState();
}

class _TimeBudgetScreenState extends State<TimeBudgetScreen> {
  int _hourlyWage = 2000;
  bool _isHoliday = false;
  List<TimeCategory> _categories = [];

  final List<TimeCategory> _defaultCategories = [
    TimeCategory(
      id: '1',
      name: '睡眠',
      colorValue: Colors.blueAccent.value,
      weekdayHours: 7.0,
      holidayHours: 9.0,
    ),
    TimeCategory(
      id: '2',
      name: '仕事/学校',
      colorValue: Colors.greenAccent.value,
      weekdayHours: 8.0,
      holidayHours: 0.0,
    ),
    TimeCategory(
      id: '3',
      name: '生活/家事',
      colorValue: Colors.grey.value,
      weekdayHours: 3.0,
      holidayHours: 3.0,
    ),
    TimeCategory(
      id: '4',
      name: '自分磨き',
      isInvestment: true,
      colorValue: Colors.orangeAccent.value,
      weekdayHours: 1.0,
      holidayHours: 2.0,
    ),
    TimeCategory(
      id: '5',
      name: '娯楽',
      colorValue: Colors.purpleAccent.value,
      weekdayHours: 2.0,
      holidayHours: 5.0,
    ),
    TimeCategory(
      id: '6',
      name: '浪費',
      isWaste: true,
      colorValue: Colors.redAccent.value,
      weekdayHours: 3.0,
      holidayHours: 5.0,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _hourlyWage = prefs.getInt('hourlyWage') ?? 2000;
      final String? categoriesJson = prefs.getString('categories_data');
      if (categoriesJson != null) {
        final List<dynamic> decoded = jsonDecode(categoriesJson);
        _categories = decoded.map((e) => TimeCategory.fromJson(e)).toList();
      } else {
        _categories = List.from(_defaultCategories);
      }
    });
  }

  Future<void> _saveData() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('hourlyWage', _hourlyWage);
    final String encoded = jsonEncode(
      _categories.map((e) => e.toJson()).toList(),
    );
    await prefs.setString('categories_data', encoded);
  }

  void _updateAllocation(TimeCategory category, double delta) {
    setState(() {
      double current = _isHoliday
          ? category.holidayHours
          : category.weekdayHours;
      // 0.0未満にはならないように制限
      double newVal = (current + delta);
      if (newVal < 0) newVal = 0;

      if (_isHoliday) {
        category.holidayHours = newVal;
      } else {
        category.weekdayHours = newVal;
      }
    });
    _saveData();
  }

  // ■■■ 年間シミュレーション ■■■
  void _showYearlyReport() {
    const int weekdays = 245;
    const int holidays = 120;

    double calcYearlyHours(bool Function(TimeCategory) test) {
      double w = _categories
          .where(test)
          .fold(0, (sum, c) => sum + c.weekdayHours);
      double h = _categories
          .where(test)
          .fold(0, (sum, c) => sum + c.holidayHours);
      return (w * weekdays) + (h * holidays);
    }

    final totalWasteHours = calcYearlyHours((c) => c.isWaste);
    final totalInvestHours = calcYearlyHours((c) => c.isInvestment);
    final totalLoss = (totalWasteHours * _hourlyWage).toInt();
    final totalGain = (totalInvestHours * _hourlyWage).toInt();
    final balance = totalGain - totalLoss;

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1E1E),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "年間シミュレーション",
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const Divider(height: 30, color: Colors.white24),

            _buildReportItem(
              "投資による資産価値",
              "+ ¥${_fmt(totalGain)}",
              Colors.lightBlueAccent,
              "${totalInvestHours.toInt()}h",
            ),
            const SizedBox(height: 20),

            _buildReportItem(
              "浪費による損失額",
              "- ¥${_fmt(totalLoss)}",
              Colors.redAccent,
              "${totalWasteHours.toInt()}h",
            ),
            const Divider(height: 40, color: Colors.white24),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  "年間純利:",
                  style: TextStyle(fontSize: 16, color: Colors.white),
                ),
                Text(
                  "${balance >= 0 ? '+' : '-'} ¥${_fmt(balance.abs())}",
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: balance >= 0 ? Colors.greenAccent : Colors.redAccent,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 40),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blueAccent,
                ),
                onPressed: () => Navigator.pop(context),
                child: const Text(
                  "閉じる",
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  String _fmt(int val) => NumberFormat("#,###").format(val);

  Widget _buildReportItem(
    String label,
    String value,
    Color color,
    String hours,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.grey, fontSize: 12)),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              value,
              style: TextStyle(
                color: color,
                fontSize: 26,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(hours, style: const TextStyle(color: Colors.white54)),
          ],
        ),
      ],
    );
  }

  // ■■■ 時給設定ダイアログ ■■■
  void _showWageDialog() {
    TextEditingController controller = TextEditingController(
      text: _hourlyWage.toString(),
    );
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: Colors.grey[900],
          title: const Text("時給設定", style: TextStyle(color: Colors.white)),
          content: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            style: const TextStyle(color: Colors.white),
            decoration: const InputDecoration(
              labelText: "時給 (円)",
              labelStyle: TextStyle(color: Colors.grey),
              enabledBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: Colors.grey),
              ),
              focusedBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: Colors.blueAccent),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("キャンセル", style: TextStyle(color: Colors.grey)),
            ),
            TextButton(
              onPressed: () {
                setState(() {
                  _hourlyWage = int.tryParse(controller.text) ?? 2000;
                });
                _saveData();
                Navigator.pop(context);
              },
              child: const Text(
                "保存",
                style: TextStyle(color: Colors.blueAccent),
              ),
            ),
          ],
        );
      },
    );
  }

  // ■■■ カテゴリ編集ダイアログ ■■■
  void _showEditCategoryDialog({TimeCategory? category}) {
    bool isNew = category == null;
    final tempCat =
        category ??
        TimeCategory(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          name: '',
          colorValue:
              Colors.primaries[Random().nextInt(Colors.primaries.length)].value,
        );

    final nameController = TextEditingController(text: tempCat.name);
    bool isWaste = tempCat.isWaste;
    bool isInvestment = tempCat.isInvestment;
    int selectedColor = tempCat.colorValue;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocalState) => AlertDialog(
          backgroundColor: Colors.grey[900],
          title: Text(
            isNew ? "新規項目" : "編集",
            style: const TextStyle(color: Colors.white),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: "項目名",
                    labelStyle: TextStyle(color: Colors.grey),
                    enabledBorder: UnderlineInputBorder(
                      borderSide: BorderSide(color: Colors.grey),
                    ),
                    focusedBorder: UnderlineInputBorder(
                      borderSide: BorderSide(color: Colors.blueAccent),
                    ),
                  ),
                  autofocus: isNew,
                ),
                const SizedBox(height: 20),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    "カラー選択",
                    style: TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: Colors.primaries
                      .take(15)
                      .map(
                        (c) => GestureDetector(
                          onTap: () =>
                              setLocalState(() => selectedColor = c.value),
                          child: CircleAvatar(
                            backgroundColor: c,
                            radius: 16,
                            child: selectedColor == c.value
                                ? const Icon(
                                    Icons.check,
                                    size: 18,
                                    color: Colors.white,
                                  )
                                : null,
                          ),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 20),
                SwitchListTile(
                  title: const Text(
                    "自己投資",
                    style: TextStyle(
                      color: Colors.lightBlueAccent,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  subtitle: const Text(
                    "将来の資産になる時間",
                    style: TextStyle(color: Colors.grey, fontSize: 10),
                  ),
                  value: isInvestment,
                  activeColor: Colors.lightBlueAccent,
                  onChanged: (v) => setLocalState(() {
                    isInvestment = v;
                    if (v) isWaste = false;
                  }),
                ),
                SwitchListTile(
                  title: const Text(
                    "浪費",
                    style: TextStyle(
                      color: Colors.redAccent,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  subtitle: const Text(
                    "損失額に計上されます",
                    style: TextStyle(color: Colors.grey, fontSize: 10),
                  ),
                  value: isWaste,
                  activeColor: Colors.redAccent,
                  onChanged: (v) => setLocalState(() {
                    isWaste = v;
                    if (v) isInvestment = false;
                  }),
                ),
              ],
            ),
          ),
          actions: [
            if (!isNew)
              TextButton(
                onPressed: () {
                  setState(
                    () => _categories.removeWhere((c) => c.id == tempCat.id),
                  );
                  _saveData();
                  Navigator.pop(context);
                },
                child: const Text(
                  "削除",
                  style: TextStyle(color: Colors.redAccent),
                ),
              ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("キャンセル", style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blueAccent,
              ),
              onPressed: () {
                if (nameController.text.isEmpty) return;
                setState(() {
                  tempCat.name = nameController.text;
                  tempCat.isWaste = isWaste;
                  tempCat.isInvestment = isInvestment;
                  tempCat.colorValue = selectedColor;
                  if (isNew) _categories.add(tempCat);
                });
                _saveData();
                Navigator.pop(context);
              },
              child: const Text("保存", style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // 時間計算
    double total = _categories.fold(
      0,
      (sum, c) => sum + (_isHoliday ? c.holidayHours : c.weekdayHours),
    );
    double waste = _categories
        .where((c) => c.isWaste)
        .fold(
          0,
          (sum, c) => sum + (_isHoliday ? c.holidayHours : c.weekdayHours),
        );
    double invest = _categories
        .where((c) => c.isInvestment)
        .fold(
          0,
          (sum, c) => sum + (_isHoliday ? c.holidayHours : c.weekdayHours),
        );

    bool isOver = total > 24.0;
    double remaining = 24.0 - total;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'TIME BUDGET',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(
              Icons.analytics_outlined,
              color: Colors.orangeAccent,
            ),
            onPressed: _showYearlyReport,
            tooltip: '年間シミュレーション',
          ),
          IconButton(
            icon: const Icon(Icons.paid_outlined, color: Colors.greenAccent),
            onPressed: _showWageDialog,
            tooltip: '時給設定',
          ),
        ],
      ),
      body: Column(
        children: [
          // ■ モード切替トグル
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildModeButton("平日", false),
                const SizedBox(width: 15),
                _buildModeButton("休日", true),
              ],
            ),
          ),

          // ■ サマリーパネル
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF1E1E1E),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isOver ? Colors.redAccent : Colors.white10,
                width: 1.5,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildSimpleStat(
                  "今日の損失",
                  "¥${_fmt((waste * _hourlyWage).toInt())}",
                  Colors.redAccent,
                ),
                Container(
                  width: 1,
                  height: 40,
                  color: Colors.grey[800],
                ), // 区切り線
                _buildSimpleStat(
                  "今日の投資",
                  "¥${_fmt((invest * _hourlyWage).toInt())}",
                  Colors.lightBlueAccent,
                ),
                Container(
                  width: 1,
                  height: 40,
                  color: Colors.grey[800],
                ), // 区切り線
                _buildSimpleStat(
                  "残り時間",
                  "${remaining > 0 ? remaining.toStringAsFixed(1) : 0.0}h",
                  isOver ? Colors.redAccent : Colors.greenAccent,
                ),
              ],
            ),
          ),

          // ■ 円グラフ領域
          SizedBox(
            height: 220,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (_categories.isNotEmpty)
                  PieChart(
                    PieChartData(
                      sectionsSpace: 2,
                      centerSpaceRadius: 55,
                      sections: _categories
                          .where(
                            (c) =>
                                (_isHoliday ? c.holidayHours : c.weekdayHours) >
                                0,
                          )
                          .map((c) {
                            double val = _isHoliday
                                ? c.holidayHours
                                : c.weekdayHours;
                            return PieChartSectionData(
                              color: Color(c.colorValue),
                              value: val,
                              title: "${c.name}\n${val}h",
                              radius: 65,
                              titleStyle: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                                shadows: [
                                  Shadow(color: Colors.black, blurRadius: 2),
                                ],
                              ),
                            );
                          })
                          .toList(),
                    ),
                    swapAnimationDuration: const Duration(milliseconds: 500),
                  ),
                // 中央のテキスト
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      isOver ? "OVER 24h" : "TOTAL",
                      style: TextStyle(
                        color: isOver ? Colors.redAccent : Colors.grey,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      "${total.toStringAsFixed(1)}h",
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: isOver
                            ? Colors.redAccent
                            : (total == 24.0
                                  ? Colors.greenAccent
                                  : Colors.white),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 10),

          // ■ カテゴリリスト
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.only(left: 16, right: 16, bottom: 80),
              itemCount: _categories.length,
              itemBuilder: (context, index) {
                final cat = _categories[index];
                final hours = _isHoliday ? cat.holidayHours : cat.weekdayHours;

                return Card(
                  color: const Color(0xFF1E1E1E),
                  margin: const EdgeInsets.only(bottom: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    onTap: () => _showEditCategoryDialog(category: cat),
                    leading: CircleAvatar(
                      backgroundColor: Color(cat.colorValue),
                      radius: 10,
                    ),
                    title: Text(
                      cat.name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    subtitle: Row(
                      children: [
                        if (cat.isInvestment)
                          const _Badge(
                            label: "投資",
                            color: Colors.lightBlueAccent,
                          ),
                        if (cat.isWaste)
                          const _Badge(label: "浪費", color: Colors.redAccent),
                      ],
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(
                            Icons.remove_circle_outline,
                            color: Colors.grey,
                          ),
                          onPressed: () => _updateAllocation(cat, -0.5),
                        ),
                        SizedBox(
                          width: 45,
                          child: Text(
                            "${hours.toStringAsFixed(1)}h",
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.add_circle_outline,
                            color: Colors.white,
                          ),
                          onPressed: () => _updateAllocation(cat, 0.5),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showEditCategoryDialog(),
        backgroundColor: Colors.blueAccent,
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }

  // --- UI Helper Components ---

  Widget _buildModeButton(String label, bool forHoliday) {
    bool isSelected = _isHoliday == forHoliday;
    return GestureDetector(
      onTap: () => setState(() => _isHoliday = forHoliday),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : const Color(0xFF1E1E1E),
          borderRadius: BorderRadius.circular(25),
          border: isSelected ? null : Border.all(color: Colors.grey[800]!),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.black : Colors.grey,
            fontWeight: FontWeight.bold,
            fontSize: 14,
          ),
        ),
      ),
    );
  }

  Widget _buildSimpleStat(String label, String value, Color color) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: const TextStyle(fontSize: 10, color: Colors.grey)),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
      ],
    );
  }
}

class _Badge extends StatelessWidget {
  final String label;
  final Color color;
  const _Badge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(right: 6, top: 4),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withOpacity(0.5)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 9,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
