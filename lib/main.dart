import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const TimerGameApp());
}

class TimerGameApp extends StatelessWidget {
  const TimerGameApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: TimerGamePage(),
    );
  }
}

class TimerGamePage extends StatefulWidget {
  const TimerGamePage({super.key});

  @override
  State<TimerGamePage> createState() => _TimerGamePageState();
}

class _TimerGamePageState extends State<TimerGamePage> {
  // ---------------- USER DATA ----------------
  String? nickname;

  int totalScore = 0;   // 누적 점수(계정/결제/랭킹 기반으로 확장)
  int totalPoint = 0;   // 누적 포인트(추후 이벤트/상품/결제용)
  int currentGameScore = 0; // 이번 도전(3회/5회)에서 얻은 점수

  Future<void> loadUserData() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      nickname = prefs.getString('nickname');
      totalScore = prefs.getInt('totalScore') ?? 0;
      totalPoint = prefs.getInt('totalPoint') ?? 0;
    });
  }

  Future<void> saveUserData() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('nickname', nickname ?? '');
    await prefs.setInt('totalScore', totalScore);
    await prefs.setInt('totalPoint', totalPoint);
  }

  Future<void> promptNickname() async {
    final controller = TextEditingController();

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('닉네임 설정'),
          content: TextField(
            controller: controller,
            autofocus: true,
            maxLength: 10,
            decoration: const InputDecoration(
              hintText: '닉네임을 입력하세요',
            ),
          ),
          actions: [
            ElevatedButton(
              onPressed: () async {
                final name = controller.text.trim();
                if (name.isEmpty) return;

                setState(() {
                  nickname = name;
                });

                await saveUserData();
                if (mounted) Navigator.of(dialogContext).pop();
              },
              child: const Text('확인'),
            ),
          ],
        );
      },
    );
  }

  // ---------------- GAME STATE ----------------
  Timer? _timer;
  double currentTime = 0.0;
  bool running = false;

  int targetSeconds = 3;
  int maxGames = 3;
  int remainingGames = 3;

  final List<double> records = [];

  String? gameMessage;
  Color gameMessageColor = Colors.white;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await loadUserData();
      if (nickname == null || nickname!.trim().isEmpty) {
        await promptNickname();
      }
    });
  }

  // ---------------- SCORE LOGIC ----------------
  int calcScore(double time) {
    final absDiff = (time - targetSeconds).abs();

    if (absDiff <= 0.005) return 1000;
    if (absDiff <= 0.01) return 300;
    if (absDiff <= 0.20) return 50;
    if (absDiff <= 0.50) return 20;
    if (absDiff <= 1.00) return 5;
    return 0;
  }

  // ---------------- GAME LOGIC ----------------
  void startStop() async {
    if (!running && remainingGames <= 0) {
      showSummaryAndRestartDialog();
      return;
    }

    if (running) {
      _timer?.cancel();
      running = false;

      records.add(currentTime);

      // 점수 반영
      final earned = calcScore(currentTime);
      currentGameScore += earned;
      totalScore += earned;
      // totalPoint += 추후 결제/이벤트 정책 생기면 바꾸면 됨)

      final (msg, color) = buildResultMessage(currentTime, earned);
      gameMessage = msg;
      gameMessageColor = color;

      setState(() {});
      await saveUserData();

      if (remainingGames == 0) {
        Future.delayed(const Duration(milliseconds: 150), () {
          if (mounted) showSummaryAndRestartDialog();
        });
      }
    } else {
      // 시작 전 닉네임 체크 (혹시 비어있으면 강제로 받기)
      if (nickname == null || nickname!.trim().isEmpty) {
        await promptNickname();
        if (nickname == null || nickname!.trim().isEmpty) return;
      }

      currentTime = 0;
      gameMessage = null;
      running = true;

      remainingGames--;

      _timer = Timer.periodic(const Duration(milliseconds: 10), (timer) {
        setState(() {
          currentTime += 0.01;
        });
      });

      setState(() {});
    }
  }

  (String, Color) buildResultMessage(double time, int earnedScore) {
    final diff = time - targetSeconds;
    final absDiff = diff.abs();

    // 응원문구(원본 톤 유지)
    String vibe;
    if (absDiff <= 0.01) {
      vibe = '😱 0.01초급… 이건 다시 해야 돼요!!';
    } else if (absDiff <= 0.05) {
      vibe = '🔥 거의 다 왔어요! 한 번만 더!';
    } else if (absDiff <= 0.10) {
      vibe = '🙂 감 잡았다! 다음엔 된다!';
    } else if (absDiff <= 0.20) {
      vibe = '💪 괜찮아요! 리듬만 조금 더!';
    } else {
      vibe = '😅 아직 여유가 있어요! 다시 도전~';
    }

    final scoreText = ' (+$earnedScore점)';

    if (absDiff <= 0.005) {
      return ('🎉 완벽! 정확히 ${targetSeconds}초급!$scoreText', Colors.greenAccent);
    }

    if (diff > 0) {
      return ('${absDiff.toStringAsFixed(2)}초 초과!  $vibe$scoreText', Colors.orangeAccent);
    } else {
      return ('${absDiff.toStringAsFixed(2)}초 부족!  $vibe$scoreText', Colors.orangeAccent);
    }
  }

  void resetGameKeepSettings() {
    setState(() {
      remainingGames = maxGames;
      currentTime = 0;
      running = false;
      gameMessage = null;
      records.clear();
      currentGameScore = 0; // ✅ 이번 도전 점수는 새로 시작
    });
  }

  Future<void> countdownThenReset() async {
    int count = 3;
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        Timer.periodic(const Duration(seconds: 1), (t) {
          if (!mounted) return;
          count--;
          if (count <= 0) {
            t.cancel();
            Navigator.of(dialogContext).pop();
          } else {
            (dialogContext as Element).markNeedsBuild();
          }
        });

        return StatefulBuilder(
          builder: (_, __) {
            return AlertDialog(
              title: const Text('다시 도전!'),
              content: Text(
                '$count',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 48, fontWeight: FontWeight.bold),
              ),
            );
          },
        );
      },
    );

    resetGameKeepSettings();
  }

  // ---------------- SETTINGS ----------------
  void openSettings() {
    int tempTarget = targetSeconds;
    int tempGames = maxGames;

    showDialog(
      context: context,
      builder: (_) {
        return StatefulBuilder(
          builder: (context, setModal) {
            Widget lockRow(String text) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    const Icon(Icons.lock, size: 16, color: Colors.grey),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(text, style: const TextStyle(color: Colors.grey)),
                    ),
                  ],
                ),
              );
            }

            return AlertDialog(
              title: const Text('설정'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('목표 시간 (초)'),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.remove),
                        onPressed: () {
                          if (tempTarget > 1) setModal(() => tempTarget--);
                        },
                      ),
                      Text(
                        '$tempTarget초',
                        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                      ),
                      IconButton(
                        icon: const Icon(Icons.add),
                        onPressed: () {
                          if (tempTarget < 10) setModal(() => tempTarget++);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text('게임 횟수'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 10,
                    children: [3, 5].map((cnt) {
                      return ChoiceChip(
                        label: Text('$cnt 회'),
                        selected: tempGames == cnt,
                        onSelected: (_) => setModal(() => tempGames = cnt),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 18),
                  const Divider(),
                  const SizedBox(height: 10),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text('프로 버전 기능(잠금)', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                  const SizedBox(height: 8),
                  lockRow('타이머 색상 변경'),
                  lockRow('연속 도전 모드(무한)'),
                  lockRow('친구 대결 / 랭킹'),
                  lockRow('광고 제거'),
                ],
              ),
              actions: [
                TextButton(
                  child: const Text('취소'),
                  onPressed: () => Navigator.pop(context),
                ),
                ElevatedButton(
                  child: const Text('확인'),
                  onPressed: () async {
                    setState(() {
                      targetSeconds = tempTarget;
                      maxGames = tempGames;
                      remainingGames = tempGames;
                      currentTime = 0;
                      running = false;
                      gameMessage = null;
                      records.clear();
                      currentGameScore = 0; // ✅ 설정 변경 시 새 도전 시작
                    });

                    Navigator.pop(context);

                    await showDialog(
                      context: this.context,
                      builder: (dialogContext) => AlertDialog(
                        title: const Text('설정 완료'),
                        content: Text('목표 ${targetSeconds}초 / ${maxGames}회로 설정합니다.'),
                        actions: [
                          ElevatedButton(
                            onPressed: () => Navigator.of(dialogContext).pop(),
                            child: const Text('확인'),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            );
          },
        );
      },
    );
  }

  // ---------------- SUMMARY DIALOG ----------------
  void showSummaryAndRestartDialog() {
    final title = '${targetSeconds}초를 잡아라  ${maxGames}회 도전결과';

    int? bestIndex;
    double bestDiff = double.infinity;

    for (int i = 0; i < records.length; i++) {
      final d = (records[i] - targetSeconds).abs();
      if (d < bestDiff) {
        bestDiff = d;
        bestIndex = i;
      }
    }

    String extraMsg = '';
    if (records.isNotEmpty) {
      if (bestDiff <= 0.01) {
        extraMsg = '😱 다 왔어! 진짜 0.01초급… 한 번만 더!';
      } else if (bestDiff <= 0.05) {
        extraMsg = '🔥 다 왔어요! 한 번만 더!';
      } else if (bestDiff <= 0.10) {
        extraMsg = '🙂 감 잡았어요! 다음 판 성공각!';
      } else {
        extraMsg = '💪 연습하면 무조건 됩니다! 다시 도전?';
      }
    }

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (nickname != null && nickname!.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  '$nickname 님',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
            Text(
              '🎯 도전 획득점수: $currentGameScore\n'
              '🏆 누적점수: $totalScore\n'
              '💰 누적포인트: $totalPoint',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),

            if (records.isEmpty) const Text('기록이 없습니다.'),
            if (records.isNotEmpty)
              ...records.asMap().entries.map((e) {
                final isBest = (bestIndex == e.key);
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Text(
                    '${e.key + 1}회. ${e.value.toStringAsFixed(2)}초${isBest ? "  ⭐ BEST" : ""}',
                    style: TextStyle(
                      fontWeight: isBest ? FontWeight.bold : FontWeight.normal,
                      color: isBest ? Colors.deepOrange : null,
                    ),
                  ),
                );
              }),
            const SizedBox(height: 10),
            Text(extraMsg),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('브라우저에서는 앱 종료가 불가해요. 탭을 닫아주세요!')),
              );
            },
            child: const Text('게임종료'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.of(dialogContext).pop();
              await countdownThenReset();
            },
            child: const Text('다시도전'),
          ),
        ],
      ),
    );
  }

  // ---------------- UI ----------------
  Widget gameCountIcons() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(maxGames, (i) {
        final alive = i < remainingGames;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Icon(
            alive ? Icons.favorite : Icons.favorite_border,
            color: alive ? Colors.redAccent : Colors.grey,
          ),
        );
      }),
    );
  }

  Widget startButton() {
    return GestureDetector(
      onTap: startStop,
      child: Container(
        width: 120,
        height: 120,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: running ? Colors.redAccent : Colors.greenAccent,
          boxShadow: const [
            BoxShadow(
              blurRadius: 10,
              offset: Offset(4, 4),
              color: Colors.black54,
            )
          ],
        ),
        alignment: Alignment.center,
        child: Text(
          running ? 'STOP' : 'START',
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF111111),
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: const Text('10초를 잡아라'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: openSettings,
          )
        ],
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              currentTime.toStringAsFixed(2),
              style: const TextStyle(
                fontSize: 64,
                color: Colors.orangeAccent,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text('목표: $targetSeconds초', style: const TextStyle(color: Colors.white70)),
            const SizedBox(height: 10),
            gameCountIcons(),
            const SizedBox(height: 30),
            startButton(),
            const SizedBox(height: 20),
            if (gameMessage != null)
              Text(
                gameMessage!,
                textAlign: TextAlign.center,
                style: TextStyle(color: gameMessageColor, fontSize: 18),
              ),
          ],
        ),
      ),
    );
  }
}