import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

const _kGeminiApiKey = 'AIzaSyAZUt92esCqjOODNAFYiMxikOubWG8UNq4';
const _kGeminiUrl =
    'https://generativelanguage.googleapis.com/v1/models/gemini-2.5-flash:generateContent?key=$_kGeminiApiKey';
const _kPrompt =
    'Listen to this audio (it may be in English, Hindi, or Bengali). '
    'Analyze the conversation and return a JSON object with this core structure:\n'
    '{\n'
    '  "summary": "Brief summary of the visit to be used as Remarks",\n'
    '  "analysis": {\n'
    '    "sentiment": "positive/negative/neutral",\n'
    '    "satisfaction_score": 1-10,\n'
    '    "sales_potential": "high/medium/low",\n'
    '    "retention_risk": "high/medium/low",\n'
    '    "issues": ["list of issues"],\n'
    '    "competitors": [{"name": "competitor name", "volume_mt": 123}],\n'
    '    "our_volume_mt": 123,\n'
    '    "opportunities": ["list of opportunities"],\n'
    '    "requirements": ["list of requirements"],\n'
    '    "recommended_actions": ["list of actions"],\n'
    '    "follow_up_days": number,\n'
    '    "management_attention": boolean\n'
    '  }\n'
    '}\n'
    'You are highly encouraged to add new key-value pairs inside the "analysis" '
    'object based on the context of the audio to capture any extra valuable data '
    'points. Provide ONLY the JSON output, no extra markdown or commentary.';

const _kBrand = Color(0xFFDD2026);
const _kWaveformBars = 28;

/// Self-contained helper that manages all voice-recording and AI-analysis state
/// for a visit-end remarks dialog.
///
/// The host [State] class holds one instance, creates it in [State.initState],
/// disposes it in [State.dispose], and reads its public properties when
/// building the visit-end API request.
class VoiceAnalysisHelper {
  // ── Injected dependencies ──────────────────────────────────────────────────
  final TextEditingController notesController;
  final VoidCallback onStateChanged;
  final VoidCallback onDialogStateChanged;
  final VoidCallback? onRemarksErrorCleared;
  final void Function(String? analysisJson) onAnalysisReady;
  BuildContext context;

  // ── Internal state ─────────────────────────────────────────────────────────
  bool _isRecording = false;
  bool _isProcessing = false;
  bool _analysisFailed = false;
  int _requestEpoch = 0;
  final AudioRecorder _recorder = AudioRecorder();
  String? _tempAudioFilePath;
  String? _audioAnalysisJson;
  StreamSubscription<Amplitude>? _amplitudeSubscription;
  final ValueNotifier<List<double>> _waveformBars =
      ValueNotifier(List.filled(_kWaveformBars, 0.0));

  // ── Public read-only accessors ─────────────────────────────────────────────
  bool get isRecording => _isRecording;
  bool get isProcessing => _isProcessing;
  bool get analysisFailed => _analysisFailed;
  bool get hasRecordedAudio => _tempAudioFilePath != null && !_isRecording;
  String? get tempAudioFilePath => _tempAudioFilePath;
  String? get audioAnalysisJson => _audioAnalysisJson;
  ValueNotifier<List<double>> get waveformBars => _waveformBars;

  // ── Constructor ────────────────────────────────────────────────────────────
  VoiceAnalysisHelper({
    required this.notesController,
    required this.onStateChanged,
    required this.onDialogStateChanged,
    required this.onAnalysisReady,
    required this.context,
    this.onRemarksErrorCleared,
  });

  // ── Lifecycle ──────────────────────────────────────────────────────────────
  void dispose() {
    _requestEpoch++;
    _amplitudeSubscription?.cancel();
    _recorder.dispose();
    _waveformBars.dispose();
  }

  /// Reset all voice state – call when the dialog is about to open.
  void reset() {
    _requestEpoch++;
    _isRecording = false;
    _isProcessing = false;
    _analysisFailed = false;
    _audioAnalysisJson = null;
    _tempAudioFilePath = null;
    _waveformBars.value = List.filled(_kWaveformBars, 0.0);
  }

  void _markAnalysisFailed() {
    _audioAnalysisJson = null;
    _analysisFailed = true;
    onAnalysisReady(null);
  }

  /// Stops an active recording without running AI analysis, preserving the
  /// recorded audio file so it can still be uploaded with manual remarks.
  Future<void> stopRecordingOnly() async {
    if (!_isRecording) return;
    _requestEpoch++;
    try {
      final path = await _recorder.stop();
      if (path != null && path.isNotEmpty) {
        _tempAudioFilePath = path;
      }
      _amplitudeSubscription?.cancel();
      _amplitudeSubscription = null;
      _waveformBars.value = List.filled(_kWaveformBars, 0.0);
    } catch (e) {
      debugPrint('VoiceAnalysisHelper – error stopping recording: $e');
    } finally {
      _isRecording = false;
      _isProcessing = false;
      onStateChanged();
      onDialogStateChanged();
    }
  }

  /// Skips waiting for the in-flight AI analysis while keeping the recorded
  /// audio file intact for manual remarks submission.
  void skipProcessing() {
    if (!_isProcessing) return;
    _requestEpoch++;
    _isProcessing = false;
    _audioAnalysisJson = null;
    _analysisFailed = _tempAudioFilePath != null;
    onAnalysisReady(null);
    onStateChanged();
    onDialogStateChanged();
  }

  /// Clears a previously recorded audio clip and any associated AI analysis.
  Future<void> clearRecordedAudio() async {
    _requestEpoch++;
    _isProcessing = false;
    _analysisFailed = false;
    _audioAnalysisJson = null;
    onAnalysisReady(null);
    await _deleteTempAudio();
    onStateChanged();
    onDialogStateChanged();
  }

  // ── Core voice methods ─────────────────────────────────────────────────────
  Future<void> startRecording() async {
    final status = await Permission.microphone.request();
    if (status != PermissionStatus.granted) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Microphone permission required.')),
        );
      }
      return;
    }

    _requestEpoch++;
    _analysisFailed = false;
    _audioAnalysisJson = null;
    onAnalysisReady(null);
    await _deleteTempAudio();

    final tempDir = await getTemporaryDirectory();
    _tempAudioFilePath =
        '${tempDir.path}/remarks_voice_${DateTime.now().millisecondsSinceEpoch}.m4a';

    try {
      if (await _recorder.hasPermission()) {
        await _recorder.start(
          const RecordConfig(encoder: AudioEncoder.aacLc),
          path: _tempAudioFilePath!,
        );
        _isRecording = true;
        onStateChanged();
        onDialogStateChanged();

        _amplitudeSubscription = _recorder
            .onAmplitudeChanged(const Duration(milliseconds: 80))
            .listen((amp) {
          final normalized = ((amp.current + 60) / 60).clamp(0.0, 1.0);
          final bars = List<double>.from(_waveformBars.value);
          bars.removeAt(0);
          bars.add(normalized);
          _waveformBars.value = bars;
        });
      }
    } catch (e) {
      debugPrint('VoiceAnalysisHelper – error starting recording: $e');
      _isRecording = false;
      await _deleteTempAudio();
      onStateChanged();
      onDialogStateChanged();
    }
  }

  Future<void> stopAndProcess() async {
    if (!_isRecording) return;
    final epoch = ++_requestEpoch;
    final textAtStop = notesController.text;
    String? path;

    try {
      path = await _recorder.stop();
      if (path != null && path.isNotEmpty) {
        _tempAudioFilePath = path;
      }
      _isRecording = false;
      _isProcessing = true;
      _analysisFailed = false;
      _audioAnalysisJson = null;
      onAnalysisReady(null);
      _amplitudeSubscription?.cancel();
      _amplitudeSubscription = null;
      _waveformBars.value = List.filled(_kWaveformBars, 0.0);
      onStateChanged();
      onDialogStateChanged();
    } catch (e) {
      debugPrint('VoiceAnalysisHelper – error stopping recording: $e');
      _isRecording = false;
      _isProcessing = false;
      onStateChanged();
      onDialogStateChanged();
      return;
    }

    if (path == null) {
      _isProcessing = false;
      onStateChanged();
      onDialogStateChanged();
      return;
    }

    try {
      final audioBytes = await File(path).readAsBytes();
      if (epoch != _requestEpoch) return;

      final base64Audio = base64Encode(audioBytes);

      final body = jsonEncode({
        'contents': [
          {
            'parts': [
              {'text': _kPrompt},
              {
                'inline_data': {
                  'mime_type': 'audio/mp4',
                  'data': base64Audio,
                }
              }
            ]
          }
        ]
      });

      final response = await http
          .post(
            Uri.parse(_kGeminiUrl),
            headers: {'Content-Type': 'application/json'},
            body: body,
          )
          .timeout(const Duration(seconds: 25));

      if (epoch != _requestEpoch) return;
      debugPrint('Gemini status: ${response.statusCode}');

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        final hasApiError = decoded is! Map ||
            decoded['error'] != null ||
            decoded['success'] == false;

        final candidates = !hasApiError ? decoded['candidates'] : null;
        final firstCandidate =
            candidates is List && candidates.isNotEmpty ? candidates[0] : null;
        final content =
            firstCandidate is Map ? firstCandidate['content'] : null;
        final parts = content is Map ? content['parts'] : null;
        final firstPart = parts is List && parts.isNotEmpty ? parts[0] : null;
        final rawText = firstPart is Map ? firstPart['text'] : null;

        if (rawText != null && rawText is String && rawText.trim().isNotEmpty) {
          String clean = rawText.trim();
          if (clean.startsWith('```json')) {
            clean = clean.substring(7);
          } else if (clean.startsWith('```')) {
            clean = clean.substring(3);
          }
          if (clean.endsWith('```')) {
            clean = clean.substring(0, clean.length - 3);
          }
          clean = clean.trim();

          try {
            final parsed = jsonDecode(clean);
            if (parsed is Map &&
                parsed['success'] != false &&
                parsed['status'] != false &&
                parsed['error'] == null) {
              final rawSummary = parsed['summary']?.toString().trim() ?? '';
              final rawAnalysis = parsed['analysis'];
              final hasValidAnalysis =
                  rawAnalysis is Map && rawAnalysis.isNotEmpty;

              if (hasValidAnalysis) {
                _audioAnalysisJson = jsonEncode(rawAnalysis);
                onAnalysisReady(_audioAnalysisJson);
              } else {
                _audioAnalysisJson = null;
                onAnalysisReady(null);
              }

              if (rawSummary.isNotEmpty) {
                // Only auto-fill if the user has not typed manual remarks
                // while waiting for AI analysis.
                if (notesController.text == textAtStop) {
                  notesController.text = rawSummary;
                  onRemarksErrorCleared?.call();
                }
                _analysisFailed = false;
              } else if (!hasValidAnalysis) {
                _markAnalysisFailed();
              }
              debugPrint('Gemini analysis JSON: $_audioAnalysisJson');
            } else {
              _markAnalysisFailed();
            }
          } catch (e) {
            debugPrint('VoiceAnalysisHelper – JSON parse error: $e');
            // Do not overwrite manual remarks with raw unparsed AI output.
            _markAnalysisFailed();
          }
        } else {
          _markAnalysisFailed();
        }
      } else {
        debugPrint(
            'Gemini API error: ${response.statusCode} ${response.body}');
        _markAnalysisFailed();
      }
    } catch (e) {
      if (epoch != _requestEpoch) return;
      debugPrint('VoiceAnalysisHelper – error processing audio: $e');
      _markAnalysisFailed();
    } finally {
      if (epoch == _requestEpoch) {
        _isProcessing = false;
        onStateChanged();
        onDialogStateChanged();
      }
      // NOTE: _tempAudioFilePath is always kept so the caller can upload it
      // even when AI analysis fails or returns unsuccessful.
    }
  }

  Future<void> cancelRecording() async {
    if (!_isRecording) return;
    _requestEpoch++;
    try {
      await _recorder.stop();
      _amplitudeSubscription?.cancel();
      _amplitudeSubscription = null;
      _waveformBars.value = List.filled(_kWaveformBars, 0.0);
    } catch (e) {
      debugPrint('VoiceAnalysisHelper – error cancelling recording: $e');
    } finally {
      _isRecording = false;
      _isProcessing = false;
      _analysisFailed = false;
      _audioAnalysisJson = null;
      onAnalysisReady(null);
      onStateChanged();
      onDialogStateChanged();
      await _deleteTempAudio();
    }
  }

  /// Finalizes any in-progress recording or AI processing before submitting
  /// the visit-end form, keeping the recorded audio file intact.
  Future<void> prepareForSubmit() async {
    if (_isRecording) {
      await stopRecordingOnly();
    } else if (_isProcessing) {
      skipProcessing();
    }
  }

  /// Cancels any active recording or AI processing and removes any recorded
  /// temporary audio when the dialog is cancelled or dismissed without submitting.
  Future<void> discardOnCancel() async {
    if (_isRecording) {
      await cancelRecording();
    } else {
      await clearRecordedAudio();
    }
  }

  /// Attaches optional AI `analysis` JSON (when valid) and the recorded
  /// `remarks_audio` file (if present) to a `/visit-end` multipart request.
  Future<void> attachToRequest(http.MultipartRequest request) async {
    final analysis = _audioAnalysisJson?.trim();
    if (analysis != null && analysis.isNotEmpty && analysis != 'null') {
      request.fields['analysis'] = analysis;
      debugPrint('DEBUG: Ending visit with analysis: $analysis');
    }

    final audioPath = _tempAudioFilePath;
    debugPrint('DEBUG: _tempAudioFilePath = $audioPath');
    if (audioPath != null && audioPath.isNotEmpty) {
      final audioFile = File(audioPath);
      if (await audioFile.exists()) {
        request.files.add(await http.MultipartFile.fromPath(
          'remarks_audio',
          audioPath,
          contentType: MediaType('audio', 'm4a'),
          filename: 'remarks_audio.m4a',
        ));
        debugPrint('DEBUG: Audio file attached successfully');
      } else {
        debugPrint('DEBUG: Audio file does NOT exist at path: $audioPath');
      }
    }
  }

  Future<void> deleteTempAudio() => _deleteTempAudio();

  Future<void> _deleteTempAudio() async {
    if (_tempAudioFilePath != null) {
      try {
        final f = File(_tempAudioFilePath!);
        if (await f.exists()) await f.delete();
      } catch (_) {}
      _tempAudioFilePath = null;
    }
  }

  // ── Reusable UI builders ───────────────────────────────────────────────────

  /// Builds the "Visit Summary *   [Speak / Stop]" row.
  Widget buildVoiceRow({String label = 'Visit Summary'}) {
    return Row(
      children: [
        Container(
          width: 3,
          height: 14,
          decoration: BoxDecoration(
            color: _kBrand,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: Colors.grey[800],
          ),
        ),
        const SizedBox(width: 4),
        const Text(
          '*',
          style: TextStyle(
            color: _kBrand,
            fontSize: 14,
            fontWeight: FontWeight.bold,
          ),
        ),
        const Spacer(),
        if (_isProcessing)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: _kBrand,
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: skipProcessing,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    color: Colors.grey.shade100,
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: Text(
                    'Skip AI',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey[700],
                    ),
                  ),
                ),
              ),
            ],
          )
        else
          GestureDetector(
            onTap: _isRecording ? stopAndProcess : startRecording,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding:
                  const EdgeInsets.symmetric(horizontal: 14.0, vertical: 8.0),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                color: _isRecording
                    ? Colors.red.withOpacity(0.12)
                    : Colors.red.withOpacity(0.05),
                border: Border.all(
                  color: _isRecording
                      ? Colors.red.withOpacity(0.4)
                      : Colors.red.withOpacity(0.2),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _isRecording ? 'Stop' : 'Speak',
                    style: const TextStyle(
                      color: Colors.red,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(width: 6),
                  _isRecording
                      ? const Icon(Icons.stop_circle,
                          color: Colors.red, size: 20)
                      : const Icon(Icons.mic_none, color: Colors.red, size: 20),
                ],
              ),
            ),
          ),
      ],
    );
  }

  /// Builds the live waveform when recording, or a compact inline status banner
  /// showing processing / recorded / AI-fallback status inside the dialog.
  Widget buildWaveform() {
    if (_isRecording) {
      return Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 4, left: 4, right: 4),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Container(
            width: double.infinity,
            height: 48,
            color: Colors.red.withOpacity(0.06),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: ValueListenableBuilder<List<double>>(
              valueListenable: _waveformBars,
              builder: (_, bars, __) =>
                  CustomPaint(painter: VoiceWaveformPainter(bars)),
            ),
          ),
        ),
      );
    }

    if (_isProcessing) {
      return Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.blue.shade50,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.blue.shade200),
        ),
        child: Row(
          children: [
            Icon(Icons.auto_awesome, size: 16, color: Colors.blue.shade700),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Analyzing voice… You can still type remarks manually below.',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.blue.shade800,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (_tempAudioFilePath != null) {
      final bool isFailed = _analysisFailed;
      final bool hasAnalysis =
          _audioAnalysisJson != null && _audioAnalysisJson!.isNotEmpty;
      final Color bgColor = isFailed
          ? Colors.amber.shade50
          : (hasAnalysis ? Colors.green.shade50 : Colors.blue.shade50);
      final Color borderColor = isFailed
          ? Colors.amber.shade300
          : (hasAnalysis ? Colors.green.shade200 : Colors.blue.shade200);
      final Color textColor = isFailed
          ? Colors.amber.shade900
          : (hasAnalysis ? Colors.green.shade800 : Colors.blue.shade800);
      final IconData icon = isFailed
          ? Icons.mic_rounded
          : (hasAnalysis ? Icons.check_circle_outline : Icons.mic_rounded);
      final String message = isFailed
          ? 'Voice recorded. AI analysis failed — enter remarks manually below.'
          : (hasAnalysis
              ? 'Voice recorded & analyzed. You can edit remarks below.'
              : 'Voice recorded and will be attached with your remarks.');

      return Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            Icon(icon, size: 16, color: textColor),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  fontSize: 12,
                  color: textColor,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            GestureDetector(
              onTap: clearRecordedAudio,
              child: Padding(
                padding: const EdgeInsets.only(left: 6),
                child: Icon(Icons.close, size: 16, color: textColor),
              ),
            ),
          ],
        ),
      );
    }

    return const SizedBox.shrink();
  }
}

// ─────────────────── Voice Waveform Painter ──────────────────────────────────
class VoiceWaveformPainter extends CustomPainter {
  final List<double> bars;
  const VoiceWaveformPainter(this.bars);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = _kBrand
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.fill;

    final barWidth = (size.width - (bars.length - 1) * 2.5) / bars.length;
    final midY = size.height / 2;

    for (int i = 0; i < bars.length; i++) {
      final x = i * (barWidth + 2.5);
      final barH = (bars[i] * (size.height - 6)).clamp(4.0, size.height - 2);
      final opacity = 0.35 + (i / bars.length) * 0.65;
      paint.color = _kBrand.withOpacity(opacity);

      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(x + barWidth / 2, midY),
            width: barWidth,
            height: barH,
          ),
          const Radius.circular(3),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(VoiceWaveformPainter old) => true;
}
