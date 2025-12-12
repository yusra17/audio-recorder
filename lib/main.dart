import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_sound/flutter_sound.dart';
import 'package:path_provider/path_provider.dart';
import 'package:just_audio/just_audio.dart';
import 'package:permission_handler/permission_handler.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Audio Recorder & Player',
      theme: ThemeData(primarySwatch: Colors.blue),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final FlutterSoundRecorder _recorder = FlutterSoundRecorder();
  final AudioPlayer _player = AudioPlayer();
  bool isRecording = false;
  String? recordedFilePath;
  List<String> recordings = [];
  String? playingFile;

  @override
  void initState() {
    super.initState();
    _setup();
  }

  Future<void> _setup() async {
    await _requestPermissions();
    await _initRecorder();
    await _loadRecordings();
  }

  Future<void> _requestPermissions() async {
    if (!await Permission.microphone.isGranted) {
      await Permission.microphone.request();
    }
    if (!await Permission.storage.isGranted) {
      await Permission.storage.request();
    }

    if (await Permission.microphone.isGranted &&
        await Permission.storage.isGranted) {
      // Ready
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Microphone & Storage permissions are required!'),
        ),
      );
    }
  }

  Future<void> _initRecorder() async {
    await _recorder.openRecorder();
    _recorder.setSubscriptionDuration(const Duration(milliseconds: 500));
  }

  Future<String> _getFilePath() async {
    final dir = await getApplicationDocumentsDirectory();
    return '${dir.path}/audio_${DateTime.now().millisecondsSinceEpoch}.aac';
  }

  void _startRecording() async {
    recordedFilePath = await _getFilePath();
    await _recorder.startRecorder(
      toFile: recordedFilePath,
      codec: Codec.aacADTS,
    );
    setState(() => isRecording = true);
  }

  void _stopRecording() async {
    await _recorder.stopRecorder();
    setState(() {
      isRecording = false;
      if (recordedFilePath != null) recordings.add(recordedFilePath!);
    });
  }

  void _playOrPause(String path) async {
    try {
      if (playingFile == path && _player.playing) {
        await _player.pause();
      } else {
        await _player.setFilePath(path);
        _player.play();
        setState(() {
          playingFile = path;
        });
        _player.playerStateStream.listen((state) {
          if (state.processingState == ProcessingState.completed) {
            setState(() {
              playingFile = null;
            });
          }
        });
      }
    } catch (e) {
      print('Error playing audio: $e');
    }
  }

  void _deleteRecording(String path) async {
    final file = File(path);
    if (await file.exists()) {
      await file.delete();
      _loadRecordings();
      if (playingFile == path) {
        _player.stop();
        playingFile = null;
      }
    }
  }

  Future<void> _loadRecordings() async {
    final dir = await getApplicationDocumentsDirectory();
    final files = dir.listSync();
    setState(() {
      recordings = files
          .whereType<File>()
          .where((f) => f.path.endsWith('.aac'))
          .map((f) => f.path)
          .toList();
    });
  }

  @override
  void dispose() {
    _recorder.closeRecorder();
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Audio Recorder & Player')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(double.infinity, 50),
              ),
              icon: Icon(isRecording ? Icons.stop : Icons.mic),
              label: Text(
                isRecording ? 'Stop Recording' : 'Start Recording',
                style: const TextStyle(fontSize: 18),
              ),
              onPressed: isRecording ? _stopRecording : _startRecording,
            ),
            const SizedBox(height: 20),
            const Text(
              'Recordings:',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: recordings.isEmpty
                  ? const Center(child: Text('No recordings yet'))
                  : ListView.builder(
                      itemCount: recordings.length,
                      itemBuilder: (context, index) {
                        final path = recordings[index];
                        final name = path.split('/').last;
                        final isPlaying =
                            playingFile == path && _player.playing;
                        return Card(
                          child: ListTile(
                            title: Text(name),
                            leading: IconButton(
                              icon: Icon(
                                isPlaying ? Icons.pause : Icons.play_arrow,
                              ),
                              onPressed: () => _playOrPause(path),
                            ),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete, color: Colors.red),
                              onPressed: () => _deleteRecording(path),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
