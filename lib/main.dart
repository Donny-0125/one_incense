import 'dart:async';
import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const MaterialApp(
    home: OneIncenseApp(), debugShowCheckedModeBanner: false));

class OneIncenseApp extends StatefulWidget {
  const OneIncenseApp({super.key});
  @override
  State<OneIncenseApp> createState() => _OneIncenseAppState();
}

class _OneIncenseAppState extends State<OneIncenseApp>
    with SingleTickerProviderStateMixin {
  // --- 邏輯變數 ---
  bool isPomodoroMode = true;
  static const int pomodoroSeconds = 1500; // 25分鐘
  int currentSeconds = pomodoroSeconds;
  Timer? timer;
  bool isRunning = false;
  final double maxHeigth = 300.0;

  // --- 統計數據 ---
  int totalSticks = 0;
  int totalTimeInSeconds = 0;
  int totalMerits = 0;

  // --- 音訊處理 ---
  final AudioPlayer _bellPlayer = AudioPlayer();
  final AudioPlayer _bgmPlayer = AudioPlayer(); // 統一背景音播放器
  String? _selectedBgm;

  late AnimationController _breathingController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _loadData();
    // ✨ 回歸設定：將播放器設為循環模式
    _bgmPlayer.setReleaseMode(ReleaseMode.loop);

    _breathingController = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 2000));
    _pulseAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _breathingController, curve: Curves.easeInOut),
    );
  }

  // 讀取紀錄
  Future<void> _loadData() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      totalSticks = prefs.getInt('total_sticks') ?? 0;
      totalTimeInSeconds = prefs.getInt('total_time') ?? 0;
      totalMerits = prefs.getInt('total_merits') ?? 0;
      currentSeconds = isPomodoroMode ? pomodoroSeconds : 0;
    });
  }

  // 儲存紀錄
  Future<void> _saveData(
      int sticksToAdd, int secondsToAdd, int meritsToAdd) async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      totalSticks += sticksToAdd;
      totalTimeInSeconds += secondsToAdd;
      totalMerits += meritsToAdd;
      prefs.setInt('total_sticks', totalSticks);
      prefs.setInt('total_time', totalTimeInSeconds);
      prefs.setInt('total_merits', totalMerits);
    });
  }

  // ✨ 回歸設定：標準播放/停止邏輯
  Future<void> _handleBgm(bool shouldPlay) async {
    if (shouldPlay && _selectedBgm != null) {
      await _bgmPlayer.play(AssetSource(_selectedBgm!));
    } else {
      await _bgmPlayer.stop();
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    _breathingController.dispose();
    _bellPlayer.dispose();
    _bgmPlayer.dispose();
    super.dispose();
  }

  void _finishSession() {
    _handleBgm(false);
    _bellPlayer.stop();
    _bellPlayer.play(AssetSource('bell.mp3'));

    int secondsGained = isPomodoroMode ? pomodoroSeconds : currentSeconds;

    // 計算功德：若選木魚，則 1 秒 1 次
    int sessionMerits = (_selectedBgm == 'muyu.mp3') ? secondsGained : 0;

    _saveData(1, secondsGained, sessionMerits);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("修行圓滿",
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.w300)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text("本次專注：${_formatCurrentTime(secondsGained)}",
                textAlign: TextAlign.center),
            const SizedBox(height: 10),
            if (sessionMerits > 0)
              Text(
                "木魚為您積累了 $sessionMerits 次功德敲擊。",
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: Colors.brown, fontWeight: FontWeight.bold),
              ),
            const SizedBox(height: 10),
            Text("已累計燃香 $totalSticks 炷",
                style: const TextStyle(fontSize: 12, color: Colors.black38)),
          ],
        ),
        actions: [
          Center(
            child: TextButton(
              onPressed: () {
                Navigator.pop(context);
                setState(() =>
                    currentSeconds = isPomodoroMode ? pomodoroSeconds : 0);
              },
              child: const Text("確認",
                  style: TextStyle(color: Colors.brown, fontSize: 18)),
            ),
          ),
        ],
      ),
    );
  }

  void toggleTimer() {
    if (isRunning) {
      timer?.cancel();
      _breathingController.stop();
      _handleBgm(false);
      setState(() => isRunning = false);
      if (!isPomodoroMode && currentSeconds > 0)
        _finishSession();
      else
        setState(() => currentSeconds = isPomodoroMode ? pomodoroSeconds : 0);
    } else {
      setState(() => isRunning = true);
      _breathingController.repeat(reverse: true);
      _handleBgm(true);
      timer = Timer.periodic(const Duration(seconds: 1), (t) {
        setState(() {
          if (isPomodoroMode) {
            if (currentSeconds > 0)
              currentSeconds--;
            else {
              t.cancel();
              isRunning = false;
              _breathingController.stop();
              _finishSession();
            }
          } else {
            currentSeconds++;
          }
        });
      });
    }
  }

  String _formatTotalTime(int total) {
    int h = total ~/ 3600;
    int m = (total % 3600) ~/ 60;
    return "${h}h ${m}m";
  }

  String _formatCurrentTime(int total) =>
      "${(total ~/ 60).toString().padLeft(2, '0')}:${(total % 60).toString().padLeft(2, '0')}";

  @override
  Widget build(BuildContext context) {
    double incenseHeight = isPomodoroMode
        ? (currentSeconds / pomodoroSeconds) * maxHeigth
        : maxHeigth;

    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFA),
      body: SafeArea(
        child: Column(
          children: [
            // 上方儀表板
            Container(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildStatItem("累計燃香", "$totalSticks 炷"),
                  _buildStatItem("累計功德", "$totalMerits 次"),
                  _buildStatItem("總專注", _formatTotalTime(totalTimeInSeconds)),
                ],
              ),
            ),
            const Divider(height: 1, indent: 20, endIndent: 20),

            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Column(
                children: [
                  ToggleButtons(
                    borderRadius: BorderRadius.circular(25),
                    selectedColor: Colors.white,
                    fillColor: const Color(0xFF3E2723),
                    constraints:
                        const BoxConstraints(minHeight: 35, minWidth: 90),
                    isSelected: [isPomodoroMode, !isPomodoroMode],
                    onPressed: isRunning
                        ? null
                        : (i) => setState(() {
                              isPomodoroMode = i == 0;
                              currentSeconds =
                                  isPomodoroMode ? pomodoroSeconds : 0;
                            }),
                    children: const [Text("番茄鐘"), Text("正計時")],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _buildBgmIcon(null, Icons.volume_off, "靜音"),
                      _buildBgmIcon('rain.mp3', Icons.cloud_queue, "細雨"),
                      _buildBgmIcon('wind.mp3', Icons.air, "微風"),
                      _buildBgmIcon(
                          'muyu.mp3', Icons.radio_button_checked, "木魚"),
                    ],
                  ),
                ],
              ),
            ),

            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    height: maxHeigth + 30,
                    child: Stack(
                      alignment: Alignment.bottomCenter,
                      children: [
                        Container(
                          width: 5,
                          height: incenseHeight,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(2),
                            gradient: const LinearGradient(
                                colors: [Color(0xFF704214), Color(0xFF4B2C0F)]),
                          ),
                        ),
                        if (isRunning)
                          Positioned(
                            bottom: incenseHeight - 6,
                            child: AnimatedBuilder(
                              animation: _pulseAnimation,
                              builder: (c, _) {
                                double val = _pulseAnimation.value;
                                return Container(
                                  width: 12,
                                  height: 12,
                                  decoration: BoxDecoration(
                                    color: Colors.deepOrange
                                        .withAlpha((180 + (val * 75)).toInt()),
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                          color: Colors.orangeAccent.withAlpha(
                                              (100 + (val * 100)).toInt()),
                                          blurRadius: 10 + (val * 25),
                                          spreadRadius: 1 + (val * 3))
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 30),
                  Text(_formatCurrentTime(currentSeconds),
                      style: const TextStyle(
                          color: Colors.black87,
                          fontSize: 64,
                          fontWeight: FontWeight.w200,
                          letterSpacing: 5)),
                  const SizedBox(height: 30),
                  ElevatedButton(
                    onPressed: toggleTimer,
                    style: ElevatedButton.styleFrom(
                      backgroundColor:
                          isRunning ? Colors.red[900] : const Color(0xFF3E2723),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 50, vertical: 15),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(30)),
                    ),
                    child: Text(isRunning
                        ? (isPomodoroMode ? "中斷修行" : "結束並結算")
                        : "點 火 燃 香"),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBgmIcon(String? bgm, IconData icon, String label) {
    bool isSelected = _selectedBgm == bgm;
    return IconButton(
      icon: Icon(icon,
          color: isSelected ? const Color(0xFF3E2723) : Colors.black26),
      onPressed: isRunning ? null : () => setState(() => _selectedBgm = bgm),
    );
  }

  Widget _buildStatItem(String l, String v) => Column(children: [
        Text(l,
            style: const TextStyle(
                color: Colors.black38, fontSize: 11, letterSpacing: 0.5)),
        const SizedBox(height: 4),
        Text(v,
            style: const TextStyle(
                color: Colors.black87,
                fontSize: 15,
                fontWeight: FontWeight.bold))
      ]);
}
