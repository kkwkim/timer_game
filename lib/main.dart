import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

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
  Timer? _timer;
  double currentTime = 0.0;
  bool running = false;

  int targetSeconds = 3;
  int maxGames = 3;
  int remainingGames = 3;

  final List<double> records = [];

  String? gameMessage;
  Color gameMessageColor = Colors.white;

  // ---------------- GAME LOGIC ----------------

  void startStop() {
    if (!running && remainingGames <= 0) {
      showSummaryAndRestartDialog();
      return;
    }

    if (running) {
      _timer?.cancel();
      running = false;

      records.add(currentTime);

      final (msg, color) = buildResultMessage(currentTime);
      gameMessage = msg;
      gameMessageColor = color;

      setState(() {});

      if (remainingGames == 0) {
        Future.delayed(const Duration(milliseconds: 150), () {
          if (mounted) showSummaryAndRestartDialog();
        });
      }
    } else {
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

  (String, Color) buildResultMessage(double time) {
    final diff = time - targetSeconds;
    final absDiff = diff.abs();

    // 성공 판정: 정말 정확하게 (±0.005 이내)
    if (absDiff < 0.005) {
      return ('🎉 완벽! 정확히 ${targetSeconds}초!', Colors.greenAccent);
    }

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

    if (diff > 0) {
      return ('${absDiff.toStringAsFixed(2)}초 초과!  $vibe', Colors.orangeAccent);
    } else {
      return ('${absDiff.toStringAsFixed(2)}초 부족!  $vibe', Colors.orangeAccent);
    }
  }

  void resetGameKeepSettings() {
    setState(() {
      remainingGames = maxGames;
      currentTime = 0;
      running = false;
      gameMessage = null;
      records.clear();
    });
  }

  Future<void> countdownThenReset() async {
    // 카운트다운 팝업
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
            Navigator.of(dialogContext).pop(); // ✅ 여기서 dialogContext로 닫기
          } else {
            // 강제로 다시 그리게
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
                    });

                    Navigator.pop(context); // 설정창 닫기

                    // ✅ 설정 완료 팝업(버그 수정: dialogContext로 닫기)
                    await showDialog(
                      context: this.context,
                      builder: (dialogContext) => AlertDialog(
                        title: const Text('설정 완료'),
                        content: Text('목표 ${targetSeconds}초 / ${maxGames}회로 설정합니다.'),
                        actions: [
                          ElevatedButton(
                            onPressed: () => Navigator.of(dialogContext).pop(), // ✅ 핵심 수정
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
        extraMsg = '😱 최고기록이 0.01초급… 이건 다시 해야 돼요!';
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
            if (records.isEmpty) const Text('기록이 없습니다.'),
            if (records.isNotEmpty)
              ...records.asMap().entries.map((e) {
                final isBest = (bestIndex == e.key);
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Text(
                    '${e.key + 1}. ${e.value.toStringAsFixed(2)}초${isBest ? "  ⭐ BEST" : ""}',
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
              await countdownThenReset(); // ✅ 다시도전 = 카운트다운 후 리셋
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
            Text('목표: $targetSeconds초',
                style: const TextStyle(color: Colors.white70)),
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